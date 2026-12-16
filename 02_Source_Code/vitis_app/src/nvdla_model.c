/* nvdla_model.c - nap "mo hinh" NVDLA (xem nvdla_model.h). NVDLA 5 (tiep), 2026-11-17. */
#include <stdio.h>
#include <string.h>

#include "nvdla_model.h"
#include "sd_io.h"
#include "config.h"

#include "xil_cache.h"
#include "xil_printf.h"
#include "yolo.h"

nvdla_model_t g_model;
nvdla_model_t g_models[MODEL_MAX];
int g_model_ok[MODEL_MAX];
static int sel;                                   /* mo hinh dang nap / dang chay */

#define TEST_IN_MAX (1u * 1024u * 1024u)
static uint8_t test_copy[MODEL_MAX][TEST_IN_MAX]; /* ban sao input mau tung mo hinh, de tu kiem lai luc nao cung duoc */
static uint32_t test_len[MODEL_MAX];

/* ---------------- CRC32 (IEEE, giong zlib/binascii.crc32), bang 1 KB cho nhanh */
static uint32_t crc_tab[256];
uint32_t crc32_buf(const volatile uint8_t *p, uint32_t n)
{
	uint32_t c = 0xffffffffu;
	if (!crc_tab[1])
		for (uint32_t i = 0; i < 256; i++) {
			uint32_t v = i;
			for (int k = 0; k < 8; k++)
				v = (v >> 1) ^ (0xedb88320u & (0u - (v & 1u)));
			crc_tab[i] = v;
		}
	while (n--)
		c = crc_tab[(c ^ *p++) & 0xffu] ^ (c >> 8);
	return ~c;
}

static float as_f(uint32_t w)
{
	float f;
	memcpy(&f, &w, 4);
	return f;
}

static int in_rg(uint32_t a, uint32_t n, uint32_t b, uint32_t sz) { return a >= b && n <= sz && a - b <= sz - n; }
static int region_ok(uint32_t a, uint32_t n)
{
	return in_rg(a, n, NVDLA_REGION_BASE, NVDLA_REGION_SIZE) || in_rg(a, n, NVDLA2_REGION_BASE, NVDLA2_REGION_SIZE);
}

int model_parse_regprog(const uint8_t *buf, uint32_t len)
{
	const uint32_t *w = (const uint32_t *)buf;
	nvdla_model_t *m = &g_model;
	uint32_t n, need, crc;

	if (len < RP_HDR_WORDS * 4u + 4u || w[RP_MAGIC_W] != RP_MAGIC) {
		xil_printf("LOI regprog: sai magic/kich thuoc (%u byte) - khong phai file regprog.bin\r\n", len);
		return -1;
	}
	if (w[RP_VER] != RP_VERSION || w[RP_HDRW] != RP_HDR_WORDS) {
		xil_printf("LOI regprog: phien ban %u / header %u o (app can %u / %u) - chay lai tao_chuong_trinh.py\r\n",
			   w[RP_VER], w[RP_HDRW], RP_VERSION, RP_HDR_WORDS);
		return -2;
	}
	n = w[RP_NCMD];
	need = (RP_HDR_WORDS + 4u * n + 1u) * 4u;
	if (n == 0 || n > RP_MAX_CMDS || len != need) {
		xil_printf("LOI regprog: %u lenh, file %u byte, can %u byte\r\n", n, len, need);
		return -3;
	}
	crc = crc32_buf(buf, len - 4u);
	if (crc != w[need / 4u - 1u]) {
		xil_printf("LOI regprog: CRC file %08x, tinh duoc %08x - file hong, chep lai\r\n", w[need / 4u - 1u], crc);
		return -4;
	}
	m->cmd = (const nv_cmd_t *)(w + RP_HDR_WORDS);
	m->ncmd = n;
	m->dram_base = w[RP_DRAM_BASE];  m->dram_size = w[RP_DRAM_SIZE]; m->dram_crc = w[RP_DRAM_CRC];
	m->in_addr = w[RP_IN_ADDR];      m->in_ls = w[RP_IN_LS];         m->in_ss = w[RP_IN_SS];   m->in_len = w[RP_IN_LEN];
	m->out_addr = w[RP_OUT_ADDR];    m->out_len = w[RP_OUT_LEN];     m->out_ls = w[RP_OUT_LS]; m->out_ss = w[RP_OUT_SS];
	m->out_crc = w[RP_OUT_CRC];
	m->y.in_w = (int)w[RP_Y_IN_W];   m->y.in_h = (int)w[RP_Y_IN_H];
	m->y.grid_w = (int)w[RP_Y_GRID_W]; m->y.grid_h = (int)w[RP_Y_GRID_H];
	m->y.num_a = (int)w[RP_Y_NUM_A]; m->y.num_c = (int)w[RP_Y_NUM_C];
	m->y.in_scale = as_f(w[RP_Y_IN_SCALE]); m->y.out_scale = as_f(w[RP_Y_OUT_SCALE]);
	for (int i = 0; i < 2 * YOLO_MAX_A; i++)
		m->y.anchors[i] = as_f(w[RP_Y_ANCHORS + i]);
	m->y.atom = (int)w[RP_Y_ATOM];
	m->y.target_cls = (int)w[RP_Y_TARGET_CLS];

	if ((m->dram_base != NVDLA_REGION_BASE && m->dram_base != NVDLA2_REGION_BASE) || !region_ok(m->dram_base, m->dram_size) ||
	    !region_ok(m->in_addr, m->in_len) || !region_ok(m->out_addr, m->out_len) || m->in_len > TEST_IN_MAX) {
		xil_printf("LOI regprog: dia chi ngoai vung NVDLA 0x%08x+0x%x (dram 0x%08x+0x%x in 0x%08x out 0x%08x)\r\n",
			   NVDLA_REGION_BASE, NVDLA_REGION_SIZE, m->dram_base, m->dram_size, m->in_addr, m->out_addr);
		return -5;
	}
	if (m->y.num_a < 1 || m->y.num_a > YOLO_MAX_A || m->y.atom != 8 || m->y.num_c < 1) {
		xil_printf("LOI regprog: tham so YOLO la (anchor %d, lop %d, atom %d)\r\n", m->y.num_a, m->y.num_c, m->y.atom);
		return -6;
	}
	return 0;
}

static void keep_test_copy(void)
{
	test_len[sel] = g_model.in_len;
	memcpy(test_copy[sel], (const void *)(uintptr_t)g_model.in_addr, test_len[sel]);
}

int model_reload_test_input(void)
{
	if (!test_len[sel])
		return -1;
	memcpy((void *)(uintptr_t)g_model.in_addr, test_copy[sel], test_len[sel]);
	Xil_DCacheFlushRange(g_model.in_addr, test_len[sel]);
	return 0;
}

static void print_model(const char *src)
{
	const nvdla_model_t *m = &g_model;
	xil_printf("Mo hinh (%s): %u lenh, dram 0x%08x %u byte, in @0x%08x %u B, out @0x%08x %u B, golden %08x\r\n",
		   src, m->ncmd, m->dram_base, m->dram_size, m->in_addr, m->in_len, m->out_addr, m->out_len, m->out_crc);
	xil_printf("  YOLO %dx%d, luoi %dx%d, %d anchor, %d lop, ve lop %d\r\n", m->y.in_w, m->y.in_h, m->y.grid_w,
		   m->y.grid_h, m->y.num_a, m->y.num_c, m->y.target_cls);
}

#if NVDLA_NGUON != 1
static int check_dram(void)
{
	uint32_t crc = crc32_buf((const uint8_t *)(uintptr_t)g_model.dram_base, g_model.dram_size);
	if (crc != g_model.dram_crc) {
		xil_printf("LOI dram.bin: CRC %08x, regprog ghi %08x - dram.bin va regprog.bin khong cung 1 lan sinh\r\n",
			   crc, g_model.dram_crc);
		return -20;
	}
	return 0;
}
#endif

#if NVDLA_NGUON == 1
/* ---------------- 1: nhung trong ELF */
#include "nvdla_prog.h"
#include "yolo.h"
extern const uint8_t nvdla_dram_image[];
static nv_cmd_t cmd_copy[NVDLA_PROG_LEN];

int model_load(void)
{
	nvdla_model_t *m = &g_model;
	if ((uintptr_t)nvdla_dram_image != NVDLA_DRAM_BASE) {
		xil_printf("LOI: .nvdla_img o 0x%08x, phai o 0x%08x (sua lscript.ld)\r\n",
			   (unsigned)(uintptr_t)nvdla_dram_image, NVDLA_DRAM_BASE);
		return -10;
	}
	for (uint32_t i = 0; i < NVDLA_PROG_LEN; i++) {
		cmd_copy[i].op = nvdla_prog[i].op;
		cmd_copy[i].a = nvdla_prog[i].a;
		cmd_copy[i].b = nvdla_prog[i].b;
		cmd_copy[i].c = nvdla_prog[i].c;
	}
	m->cmd = cmd_copy;
	m->ncmd = NVDLA_PROG_LEN;
	m->dram_base = NVDLA_DRAM_BASE; m->dram_size = NVDLA_DRAM_SIZE; m->dram_crc = 0;
	m->in_addr = NVDLA_IN_ADDR; m->in_ls = NVDLA_IN_LS; m->in_ss = NVDLA_IN_SS; m->in_len = NVDLA_IN_LEN;
	m->out_addr = NVDLA_OUT_ADDR; m->out_len = NVDLA_OUT_LEN; m->out_ls = NVDLA_OUT_LS; m->out_ss = NVDLA_OUT_SS;
	m->out_crc = NVDLA_OUT_CRC_PERSON;
	m->y = yolo_default_params;
	keep_test_copy();
	print_model("nhung trong ELF");
	return 0;
}

static int model2_load(void)
{
#ifdef NVDLA_MO_HINH2
	extern const uint8_t nvdla2_regprog[], nvdla2_regprog_end[], nvdla2_dram_image[];
	int r = model_parse_regprog(nvdla2_regprog, (uint32_t)(nvdla2_regprog_end - nvdla2_regprog));
	if (r != 0)
		return r;
	if ((uintptr_t)nvdla2_dram_image != g_model.dram_base) {
		xil_printf("LOI: .nvdla_img2 o 0x%08x, regprog can 0x%08x (sua lscript.ld)\r\n",
			   (unsigned)(uintptr_t)nvdla2_dram_image, g_model.dram_base);
		return -10;
	}
	keep_test_copy();
	print_model("mo hinh 2, nhung trong ELF");
	return 0;
#else
	return -1;
#endif
}

#elif NVDLA_NGUON == 2
/* ---------------- 2: JTAG da nap dram.bin + regprog.bin vao DDR */
int model_load(void)
{
	const uint32_t *w = (const uint32_t *)NVDLA_REGPROG_DDR;
	uint32_t len = (RP_HDR_WORDS + 4u * w[RP_NCMD] + 1u) * 4u;
	int r;
	Xil_DCacheInvalidateRange(NVDLA_REGPROG_DDR, 0x100000u);
	if (w[RP_NCMD] > RP_MAX_CMDS)
		len = 0;
	if ((r = model_parse_regprog((const uint8_t *)w, len)) != 0) {
		xil_printf("  (che do DDR: xsdb phai 'dow -data regprog.bin 0x%08x')\r\n", NVDLA_REGPROG_DDR);
		return r;
	}
	if (g_model.dram_base + g_model.dram_size > NVDLA_REGPROG_DDR) {
		xil_printf("LOI: dram.bin (%u byte) de len vung regprog 0x%08x\r\n", g_model.dram_size, NVDLA_REGPROG_DDR);
		return -11;
	}
	Xil_DCacheInvalidateRange(g_model.dram_base, g_model.dram_size);
	if ((r = check_dram()) != 0)
		return r;
	keep_test_copy();
	print_model("DDR, nap qua JTAG");
	return 0;
}

static int model2_load(void) { return -1; }      /* che do JTAG: chi 1 mo hinh */

#else
/* ---------------- 0: the SD (xilffs) */
#define RP_FILE_MAX ((RP_HDR_WORDS + 4u * RP_MAX_CMDS + 1u) * 4u)
static uint8_t rp_buf[MODEL_MAX][RP_FILE_MAX] __attribute__((aligned(64)));   /* cmd tro thang vao day */

static int sd_load_dir(const char *dir, int quiet)
{
	uint32_t n;
	int r;
	char txt[128], f[48];

	if ((r = sd_mount()) != 0)
		return r;
	sprintf(f, "%s/regprog.bin", dir);
	if ((r = sd_read_file(f, rp_buf[sel], RP_FILE_MAX, &n)) != 0) {
		(void)quiet;
		return r;
	}
	if ((r = model_parse_regprog(rp_buf[sel], n)) != 0)
		return r;
	sprintf(f, "%s/dram.bin", dir);
	if ((r = sd_read_file(f, (void *)(uintptr_t)g_model.dram_base, g_model.dram_base == NVDLA2_REGION_BASE ?
			      NVDLA2_REGION_SIZE : NVDLA_REGION_SIZE, &n)) != 0)
		return r;
	if (n != g_model.dram_size) {
		xil_printf("LOI %s: %u byte, regprog ghi %u byte\r\n", f, n, g_model.dram_size);
		return -21;
	}
	if ((r = check_dram()) != 0)
		return r;
	sprintf(f, "%s/test_input.bin", dir);
	if ((r = sd_read_file(f, (void *)(uintptr_t)g_model.in_addr, g_model.in_len, &n)) != 0)
		return r;
	if (n != g_model.in_len) {
		xil_printf("LOI %s: %u byte, can %u\r\n", f, n, g_model.in_len);
		return -22;
	}
	Xil_DCacheFlushRange(g_model.in_addr, g_model.in_len);
	keep_test_copy();
	/* golden_crc.txt: so hex dau tien = CRC output cua anh mau (thieu file thi dung so trong regprog) */
	sprintf(f, "%s/golden_crc.txt", dir);
	if (sd_read_file(f, txt, sizeof(txt) - 1, &n) == 0) {
		uint32_t g = 0;
		int nd = 0;
		txt[n] = 0;
		for (char *p = txt; *p && nd < 8; p++) {
			int v = (*p >= '0' && *p <= '9') ? *p - '0' : (*p >= 'a' && *p <= 'f') ? *p - 'a' + 10
				: (*p >= 'A' && *p <= 'F') ? *p - 'A' + 10 : -1;
			if (v < 0) {
				if (nd)
					break;
				continue;
			}
			g = (g << 4) | (uint32_t)v;
			nd++;
		}
		if (nd == 8 && g != g_model.out_crc)
			xil_printf("CANH BAO: golden_crc.txt %08x khac regprog %08x - dung golden_crc.txt\r\n", g, g_model.out_crc);
		if (nd == 8)
			g_model.out_crc = g;
	}
	sprintf(f, "the SD, thu muc %s/", dir);
	print_model(f);
	return 0;
}

int model_load(void) { return sd_load_dir("nvdla", 0); }
static int model2_load(void) { return sd_load_dir("nvdla2", 1); }
#endif

/* ---------------- nhieu mo hinh */
int model_load_all(void)
{
	int r;
	sel = 0;
	if ((r = model_load()) != 0)
		return r;
	g_models[0] = g_model;
	g_model_ok[0] = 1;
	sel = 1;
	if (model2_load() == 0) {
		g_models[1] = g_model;
		g_model_ok[1] = 1;
	} else {
		xil_printf("Mo hinh 2: khong co (bo qua)\r\n");
	}
	return model_select(0);
}

int model_select(int i)
{
	if (i < 0 || i >= MODEL_MAX || !g_model_ok[i])
		return -1;
	sel = i;
	g_model = g_models[i];
	return yolo_set_params(&g_model.y);
}
