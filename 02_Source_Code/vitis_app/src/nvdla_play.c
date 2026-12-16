/* nvdla_play.c - phat lai trace firmware NVDLA (NVDLA 5, 2026-11-17).
 *
 * g_model.cmd (regprog.bin tren the SD / nvdla_prog.h, sinh boi tools/tao_chuong_trinh.py) = chuoi lenh firmware KMD that da chay tren x86 (fw_sim):
 *   W a v : ghi thanh ghi CSB      P a v : cho thanh ghi = v (CBUF flush)
 *   I m   : cho bit ngat m (op xong) C a n crc : kiem CRC vung DDR (tu kiem)
 * Trace nay da PASS 15/15 lop khop bit tren RTL (TB xsim). Them 2 diem cho phan cung that:
 *  1) Bit ngat: giu mat na "seen" (doc INTR_STATUS truoc moi lan xoa W1C) -> khong mat bit khi 2 op xong cung luc,
 *     va xoa bit vua cho (W1C) -> khong de bit cu lam op sau tuong da xong.
 *  2) Ping-pong: CONV/SDP co 13 op (le) -> sau 1 lan chay con tro consumer cua phan cung o nhom 1.
 *     Truoc moi lan chay doc bit CONSUMER (S_POINTER[16]) cua CDMA/SDP/PDP; neu = 1 thi dao nhom:
 *     bit0 cua S_POINTER va cap bit ngat (0<->1, 4<->5, 16<->17, 18<->19, 20<->21).
 */
#include "nvdla_play.h"
#include "nvdla_model.h"
#include "config.h"

#include "xil_io.h"
#include "xil_cache.h"
#include "xil_mmu.h"
#include "xil_printf.h"
#include "dongho.h"     /* dh_now, DH_HZ (thay xtime_l.h/xiltimer.h) */

#define REG(a)              (NVDLA_CSB_BASE + (a))
#define GLB_INTR_STATUS     0x100cu
#define CDMA_S_POINTER      0x3004u
#define SDP_S_POINTER       0x9004u
#define PDP_S_POINTER       0xb004u

/* ho khoi theo dia chi thanh ghi (moi khoi 4 KB) */
enum { F_NONE, F_CONV, F_SDP, F_PDP };
static int family(uint32_t a)
{
	switch (a >> 12) {
	case 0x3: case 0x4: case 0x5: case 0x6: case 0x7: return F_CONV;   /* CDMA CSC CMAC_A CMAC_B CACC */
	case 0x8: case 0x9: return F_SDP;                                    /* SDP_RDMA SDP */
	case 0xa: case 0xb: return F_PDP;                                    /* PDP_RDMA PDP */
	default: return F_NONE;
	}
}

static uint32_t swap_bits(uint32_t v, int i, int j)
{
	uint32_t bi = (v >> i) & 1u, bj = (v >> j) & 1u;
	v &= ~((1u << i) | (1u << j));
	return v | (bi << j) | (bj << i);
}

static int flip[4];

static uint32_t map_intr(uint32_t m)
{
	if (flip[F_SDP])
		m = swap_bits(m, 0, 1);
	if (flip[F_PDP])
		m = swap_bits(m, 4, 5);
	if (flip[F_CONV]) {
		m = swap_bits(m, 16, 17);
		m = swap_bits(m, 18, 19);
		m = swap_bits(m, 20, 21);
	}
	return m;
}

uint32_t nvdla_crc32(const volatile uint8_t *p, uint32_t n) { return crc32_buf(p, n); }

void nvdla_init(void)
{
	/* anh DDR da duoc FSBL/JTAG nap; day het ra DDR roi tat cache vung nay (moi section 1 MB) */
	static const uint32_t rg[2][2] = {{NVDLA_REGION_BASE, NVDLA_REGION_SIZE}, {NVDLA2_REGION_BASE, NVDLA2_REGION_SIZE}};
	for (int k = 0; k < 2; k++) {
		Xil_DCacheFlushRange(rg[k][0], rg[k][1]);
		for (uint32_t a = rg[k][0]; a < rg[k][0] + rg[k][1]; a += 0x100000u)
			Xil_SetTlbAttributes(a, NORM_NONCACHE);
	}
	xil_printf("NVDLA HW_VERSION = 0x%08x (mong doi 0x00303031)\r\n", Xil_In32(REG(0x1000)));
}

/* ---- chay tung buoc: nvdla_begin() roi goi nvdla_poll() thua (moi vai tram us) trong luc CPU lam viec khac.
 * nvdla_poll() chay het cac lenh khong phai cho; gap lenh cho (P/I) chua xong thi tra ve ngay. */
static struct {
	uint32_t pc, seen;
	int check, bad, busy;
	uint64_t t0, tmo;
} st;

void nvdla_begin(int check_crc, uint32_t timeout_ms)
{
	st.pc = 0;
	st.seen = 0;
	st.bad = 0;
	st.check = check_crc;
	st.busy = 1;
	st.tmo = DH_HZ / 1000u * timeout_ms;
	flip[F_CONV] = (Xil_In32(REG(CDMA_S_POINTER)) >> 16) & 1u;
	flip[F_SDP] = (Xil_In32(REG(SDP_S_POINTER)) >> 16) & 1u;
	flip[F_PDP] = (Xil_In32(REG(PDP_S_POINTER)) >> 16) & 1u;
	st.t0 = dh_now();
}

int nvdla_busy(void) { return st.busy; }

int nvdla_poll(void)
{
	if (!st.busy)
		return 1;
	while (st.pc < g_model.ncmd) {
		const nv_cmd_t *c = &g_model.cmd[st.pc];
		switch (c->op) {
		case NV_OP_W: {
			uint32_t v = c->b;
			int f = family(c->a);
			if (c->a == GLB_INTR_STATUS) {
				st.seen |= Xil_In32(REG(GLB_INTR_STATUS));
				v = map_intr(v);
			} else if (c->a == 0x1004u) {            /* GLB_S_INTR_MASK */
				v = map_intr(v);
			} else if ((c->a & 0xfffu) == 0x004u && f != F_NONE && flip[f]) {
				v ^= 1u;                             /* S_POINTER: PRODUCER */
			}
			Xil_Out32(REG(c->a), v);
			break;
		}
		case NV_OP_P:
			if (Xil_In32(REG(c->a)) != c->b) {
				if (dh_now() - st.t0 > st.tmo) {
					xil_printf("NVDLA: het gio cho thanh ghi 0x%x (lenh %u)\r\n", c->a, st.pc);
					st.busy = 0;
					return -1;
				}
				return 0;
			}
			break;
		case NV_OP_I: {
			uint32_t m = map_intr(c->b);
			if (!((st.seen |= Xil_In32(REG(GLB_INTR_STATUS))) & m)) {
				if (dh_now() - st.t0 > st.tmo) {
					xil_printf("NVDLA: het gio cho ngat 0x%x (lenh %u, status 0x%x)\r\n", m, st.pc,
						   Xil_In32(REG(GLB_INTR_STATUS)));
					st.busy = 0;
					return -2;
				}
				return 0;
			}
			st.seen &= ~m;
			Xil_Out32(REG(GLB_INTR_STATUS), m);       /* W1C bit vua dung */
			break;
		}
		case NV_OP_C:
			if (st.check) {
				uint32_t crc = nvdla_crc32((const volatile uint8_t *)(uintptr_t)c->a, c->b);
				if (crc != c->c) {
					xil_printf("  CRC SAI @0x%08x len %u: %08x (golden %08x)\r\n", c->a, c->b, crc, c->c);
					st.bad++;
				}
			}
			break;
		}
		st.pc++;
	}
	st.busy = 0;
	return st.bad ? 2 : 1;
}

/* chay het 1 lan (cho tu kiem): 0 = OK, <0 loi/het gio, >0 so lop sai CRC */
int nvdla_run(int check_crc, uint32_t timeout_ms)
{
	int r;
	nvdla_begin(check_crc, timeout_ms);
	while ((r = nvdla_poll()) == 0)
		;
	return r < 0 ? r : st.bad;
}
