/* main.c - HDMI IN -> nhan dien nguoi (NVDLA, Tiny-YOLOv2) -> ve khung -> HDMI OUT. Bare-metal, Cortex-A9.
 * NVDLA 5, 2026-11-17; (tiep) 2026-11-18: nap mo hinh tu the SD, luu ket qua ra the. Xem ../HUONG_DAN_VITIS.md.
 *   0) Nap mo hinh (nvdla_model.c): the SD nvdla/ (mac dinh) | nhung ELF | DDR qua JTAG.
 *   1) Tu kiem: chay NVDLA voi input mau -> CRC tung lop + output phai khop golden.
 *   2) Vong lap (vong 2, 2026-11-18): video 60 fps doc lap (video.c: MM2S doc lai bo dem S2MM, ve de khung nhan dien
 *      moi nhat). Song song: NVDLA chay khung N trong luc CPU chep + tien xu ly khung N+1 (nvdla_poll tung buoc).
 *   Vong 3-4 (2026-11-19): khung + nhan lop + diem, OSD 3 dong (mo hinh | nhan | hieu nang). Video bang ngat VDMA
 *   (video.c, het chop). 'm'/BTN1 = mo hinh MODEL1 -> MODEL2 -> TAT, 'l'/BTN2 = nhan 1 -> 2 -> 3 -> ca 3 (mode.c),
 *   'r'/BTN0 = reset he thong (SLCR), 's' = luu khung, 't' = tu kiem. Khong co doi tuong moi: giu khung cu 0,5 s.
 */
#include <stdio.h>
#include <string.h>

#include "config.h"
#include "mode.h"
#include "nvdla_model.h"
#include "nvdla_play.h"
#include "sd_io.h"
#include "vdma.h"
#include "video.h"
#include "yolo.h"

#include "xil_cache.h"
#include "xil_exception.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "dongho.h"     /* dh_now, DH_HZ (thay xtime_l.h/xiltimer.h) */
#include "xuartps_hw.h"

#ifdef CHO_KHOI_DONG
#define TIMEOUT_MS 60000u            /* debug JTAG: dump bo dem co the dung CPU ~20 s */
#else
#define TIMEOUT_MS 5000u
#endif

static uint32_t ms_since(uint64_t t0)
{
	uint64_t t;
	t = dh_now();
	return (uint32_t)((t - t0) * 1000u / DH_HZ);
}

static int self_test(void)
{
	uint64_t t0;
	int r;
	uint32_t crc;
	if (model_reload_test_input() != 0)
		return -10;
	t0 = dh_now();
	r = nvdla_run(1, TIMEOUT_MS);
	crc = nvdla_crc32((const volatile uint8_t *)(uintptr_t)g_model.out_addr, g_model.out_len);
	if (r == 0 && crc != g_model.out_crc)
		r = 1;
	xil_printf("Tu kiem NVDLA (input mau): %s, %u ms, CRC output %08x (golden %08x)\r\n",
		   r == 0 ? "PASS" : "FAIL", ms_since(t0), crc, g_model.out_crc);
	return r;
}

/* ---- nut bam (vong 3): UART 'm' = doi mode, 'r' = reset he thong, 's' = luu khung, 't' = tu kiem.
 * BTN1 = doi mode, BTN0 = reset he thong khi XSA co AXI GPIO nut: dat BTN_GPIO_BASE (+ BTN_ACTIVE_LOW neu nut
 * tich cuc muc thap) trong config.h theo XSA cua NVDLA 3. GPIO_DATA kenh 1: bit0 = BTN0, bit1 = BTN1, bit2 = BTN2. */
static uint64_t t_start;                          /* bo qua phim 3 s dau: xsdb/JTAG ket noi co the de byte rac vao RX */

static int key_uart(void)
{
	int k;
	if (!XUartPs_IsReceiveData(STDIN_BASEADDRESS))
		return 0;
	k = XUartPs_RecvByte(STDIN_BASEADDRESS);
	return (dh_now() - t_start < 3u * (uint64_t)DH_HZ) ? 0 : k;
}

static uint32_t btn_edges(void)                    /* bit i = 1: BTNi vua duoc nhan (suon len, chong doi ~20 ms) */
{
#if defined(BTN_GPIO_BASE)
	static uint32_t last;
	static int first = 1;
	static uint64_t t_last;
	uint32_t v = Xil_In32(BTN_GPIO_BASE) & 7u, e;
#if defined(BTN_ACTIVE_LOW) && BTN_ACTIVE_LOW
	v ^= 7u;
#endif
	if (first) {                                   /* nut dang giu luc khoi dong khong tinh la nhan */
		first = 0;
		last = v;
		return 0;
	}
	if (dh_now() - t_last < DH_HZ / 50u)
		return 0;
	e = v & ~last;
	if (v != last)
		t_last = dh_now();
	last = v;
	return e;
#else
	return 0;
#endif
}

/* reset toan he thong bang SLCR (nhu nut SRST): BootROM chay lai theo jumper boot -> SD: FSBL nap lai bit + app */
static int nap_jtag;                              /* app nap qua JTAG (jtag_chay.tcl ghi dau JTAG_MARK_ADDR) */
static volatile int pl_rst_req;                   /* JTAG: reset PL o dau vong lap chinh */

/* BTN0 / 'r': boot tu the SD (SLCR BOOT_MODE[2:0] = 5) -> reset toan he thong, BootROM nap lai tu the.
 * Chay qua JTAG -> PSS_RST se roi vao che do JTAG va mat app -> chi reset PL (pl_reset) roi khoi tao lai. */
static void sys_reset(void)
{
	if (nap_jtag || (Xil_In32(0xF800025Cu) & 7u) != 5u) {
		pl_rst_req = 1;
		return;
	}
	xil_printf("\r\n*** RESET HE THONG (SLCR PSS_RST_CTRL) ***\r\n");
	while (!(Xil_In32(STDOUT_BASEADDRESS + XUARTPS_SR_OFFSET) & XUARTPS_SR_TXEMPTY))
		;
	Xil_Out32(0xF8000008u, 0xDF0Du);               /* SLCR_UNLOCK */
	Xil_Out32(0xF8000200u, 1u);                    /* PSS_RST_CTRL.SOFT_RST */
	for (;;)
		;
}

static void pl_reset(void)
{
	uint64_t t0;
	xil_printf("\r\n*** RESET PL (che do JTAG: FPGA_RST_CTRL) + khoi tao lai ***\r\n");
	Xil_ExceptionDisable();
	Xil_Out32(VDMA_BASE + 0x00u, 0u);              /* dung 2 kenh VDMA (RS = 0), cho Halted */
	Xil_Out32(VDMA_BASE + 0x30u, 0u);
	t0 = dh_now();
	while ((!(Xil_In32(VDMA_BASE + 0x04u) & 1u) || !(Xil_In32(VDMA_BASE + 0x34u) & 1u)) && dh_now() - t0 < DH_HZ / 10u)
		;
	Xil_Out32(0xF8000008u, 0xDF0Du);               /* SLCR_UNLOCK */
	Xil_Out32(0xF8000240u, 1u);                    /* FPGA_RST_CTRL: FPGA0_OUT_RST = 1 (toan PL) */
	t0 = dh_now();
	while (dh_now() - t0 < DH_HZ / 1000u)
		;
	Xil_Out32(0xF8000240u, 0u);
	Xil_Out32(0xF8000004u, 0x767Bu);               /* SLCR_LOCK */
	t0 = dh_now();
	while (dh_now() - t0 < DH_HZ / 100u)
		;
	nvdla_init();
	video_init();                                  /* VDMA + ngat lai tu dau */
}

static int cur_mh;                                /* 0..MO_HINH_SO-1 = mo hinh, MO_HINH_SO = TAT */
static int cur_nhan = NHAN_SO;                    /* 0..2 = 1 nhan, NHAN_SO = ca 3 */
static char osd_l[VIDEO_OSD_LEN];

static int nvdla_bat(void) { return cur_mh < MO_HINH_SO && mo_hinh[cur_mh].co; }

static void show_mode(void)
{
	char t[VIDEO_OSD_LEN];
	video_box_t none = {0};
	video_set_boxes(&none, 0);                     /* doi mo hinh/nhan: xoa khung cu ngay */
	if (cur_mh >= MO_HINH_SO) {
		video_set_osd(0, "MODEL: TAT (chi video, NVDLA nghi)");
		video_set_osd(1, "");
	} else {
		const mo_hinh_t *m = &mo_hinh[cur_mh];
		snprintf(t, sizeof t, "%s | NVDLA nv_small %uMHz", m->ten, NVDLA_MHZ);
		video_set_osd(0, t);
		if (!m->co)
			snprintf(t, sizeof t, "LABEL: - (mo hinh chua co, NVDLA nghi)");
		else if (cur_nhan < NHAN_SO)
			snprintf(t, sizeof t, "LABEL %d/3: %s", cur_nhan + 1, m->ten_nhan[cur_nhan]);
		else
			snprintf(t, sizeof t, "LABEL all: %s + %s + %s", m->ten_nhan[0], m->ten_nhan[1], m->ten_nhan[2]);
		video_set_osd(1, t);
	}
	xil_printf("== mo hinh %d, nhan %d ==\r\n", cur_mh + 1, cur_nhan + 1);
}

/* lop c co duoc hien khong (theo nhan dang chon cua mo hinh dang chay) */
static int lop_hien(int c)
{
	const mo_hinh_t *m = &mo_hinh[cur_mh];
	if (cur_mh >= MO_HINH_SO)
		return 0;
	if (cur_nhan < NHAN_SO)
		return c == m->lop[cur_nhan];
	for (int i = 0; i < NHAN_SO; i++)
		if (c == m->lop[i])
			return 1;
	return 0;
}

/* doc phim + nut: doi mode / reset; tra ve phim UART con lai ('s', 't') */
static int poll_input(void)
{
	int k = key_uart();
	uint32_t e = btn_edges();
	if ((e & 1u) || k == 'r' || k == 'R')
		sys_reset();
	if ((e & 2u) || k == 'm' || k == 'M') {          /* BTN1: mo hinh */
		cur_mh = (cur_mh + 1) % (MO_HINH_SO + 1);
		cur_nhan = NHAN_SO;
		show_mode();
		return 0;
	}
	if ((e & 4u) || k == 'l' || k == 'L') {          /* BTN2: nhan */
		cur_nhan = (cur_nhan + 1) % (NHAN_SO + 1);
		show_mode();
		return 0;
	}
	return k;
}

/* ---- viec nen: giu video 60 fps + day NVDLA chay; goi thuong xuyen (moi vai ms) */
static uint8_t cap[FRAME_BYTES] __attribute__((aligned(64)));        /* khung chep cho tien xu ly */
static uint8_t stage[2u * 1024u * 1024u] __attribute__((aligned(64))); /* input NVDLA khung ke tiep */
static volatile int nv_r;
static uint64_t nv_t0;
static uint32_t nv_ms;

static volatile int pend_key;                     /* phim UART cho vong lap chinh ('s', 't') */

static void bg_poll(void)
{
	int k = poll_input();                          /* nut/phim doi mode, reset: phan hoi ngay ca khi NVDLA dang chay */
	if (k)
		pend_key = k;
	video_tick();
	if (nvdla_busy()) {
		nv_r = nvdla_poll();
		if (nv_r != 0)
			nv_ms = (uint32_t)((dh_now() - nv_t0) * 1000u / DH_HZ);
	}
}

/* ---- debug HDMI (XSA v2 1080p): VTC detector + GPIO trang thai */
static uint32_t hdmi_stat(void)
{
#ifdef GPIO_STAT_BASE
	return Xil_In32(GPIO_STAT_BASE) & 0xFFu;
#else
	return 0xFFFFFFFFu;
#endif
}

static void hdmi_diag(void)
{
#ifdef VTC_DET_BASE
	uint32_t st = hdmi_stat(), sz;
	uint64_t t0;
	if (Xil_In32(VTC_DET_BASE + 0x0) != 0x9u) {      /* lan dau: bat VTC roi cho do (sau do khong cho -> khong chan video) */
		Xil_Out32(VTC_DET_BASE + 0x0, 0x9u);          /* SW_ENABLE | DET_ENABLE */
		t0 = dh_now();
		while (ms_since(t0) < 100u)
			;
	}
	sz = Xil_In32(VTC_DET_BASE + 0x20);
	xil_printf("HDMI IN: VTC do duoc %ux%u (app %ux%u)%s | GPIO %02x: pixclk_lock %u, pLocked %u, vid_in ovf/udf %u/%u, "
		   "vid_out lock %u ovf/udf %u/%u, clk_wiz %u\r\n", sz & 0xFFFFu, sz >> 16, FRAME_W, FRAME_H,
		   ((sz & 0xFFFFu) == FRAME_W && (sz >> 16) == FRAME_H) ? "" : " -> KHAC! laptop xuat sai do phan giai",
		   st, st & 1u, (st >> 1) & 1u, (st >> 2) & 1u, (st >> 3) & 1u, (st >> 4) & 1u, (st >> 5) & 1u, (st >> 6) & 1u,
		   (st >> 7) & 1u);
#endif
}

/* luu khung trong cap + lop phu hien tai (khung, nhan, ten mode) ra the: nvdla/ketqua/kNNNN.bmp + log.txt */
static void save_frame(uint32_t det_no, int np)
{
	char name[40], line[160];
	uint64_t t1;
	video_draw_overlay(cap, 0);
	t1 = dh_now();
	if (sd_save_bmp(cap, FRAME_W, FRAME_H, FRAME_STRIDE, PIX_R, PIX_G, PIX_B, name) == 0) {
		sprintf(line, "lan %u [mh %d nhan %d]: %d khung, NVDLA %u ms -> %s", (unsigned)det_no, cur_mh + 1,
			cur_nhan + 1, np, (unsigned)nv_ms, name);
		sd_log(line);
		xil_printf("Da luu %s (%u ms; video dung trong luc ghi the)\r\n", name, ms_since(t1));
	}
}

static void halt(const char *why)
{
	xil_printf("\r\n*** DUNG: %s ***\r\n", why);
	for (;;)
		;
}

int main(void)
{
	static yolo_det_t det[YOLO_MAXDET];
	static video_box_t vb[VIDEO_MAXBOX];
	static char line[160];
	uint32_t det_no = 0;
	const yolo_param_t *y = &g_model.y;

	t_start = dh_now();
	Xil_DCacheInvalidateRange(JTAG_MARK_ADDR, 32u);
	nap_jtag = (Xil_In32(JTAG_MARK_ADDR) == JTAG_MARK);   /* doc roi xoa: chi co hieu luc cho lan nap nay */
	Xil_Out32(JTAG_MARK_ADDR, 0u);
	Xil_DCacheFlushRange(JTAG_MARK_ADDR, 32u);
#ifdef CHO_KHOI_DONG                                /* debug JTAG: cho N s de kip mo UART tren PC */
	while (dh_now() - t_start < (uint64_t)CHO_KHOI_DONG * DH_HZ)
		;
	t_start = dh_now();
#endif
	while (XUartPs_IsReceiveData(STDIN_BASEADDRESS))  /* xa byte rac trong RX */
		(void)XUartPs_RecvByte(STDIN_BASEADDRESS);
	xil_printf("\r\n== NVDLA HDMI demo (Tiny-YOLOv2, nguon mo hinh %d: 0=the SD 1=nhung 2=DDR) ==\r\n", NVDLA_NGUON);
	if (model_load_all() != 0)
		halt("khong nap duoc mo hinh 1 hoac tham so YOLO vuot gioi han (xem LOI phia tren)");
	nvdla_init();
	for (int i = MODEL_MAX - 1; i >= 0; i--) {      /* tu kiem tung mo hinh, ket thuc o mo hinh 1 */
		if (i < MO_HINH_SO)
			mo_hinh[i].co = g_model_ok[i];
		if (!g_model_ok[i] || model_select(i) != 0)
			continue;
		xil_printf("-- mo hinh %d:\r\n", i + 1);
		if (self_test() != 0)
			xil_printf("CANH BAO: mo hinh %d tu kiem lan 1 FAIL - ket qua nhan dien se sai\r\n", i + 1);
		if (self_test() != 0)     /* lan 2: kiem dao nhom ping-pong (CONV/SDP 13 op) */
			xil_printf("CANH BAO: mo hinh %d tu kiem lan 2 FAIL -> loi dao nhom ping-pong\r\n", i + 1);
	}
#ifdef NVDLA_CHI_TU_KIEM
	/* thu som tren XSA chi co NVDLA (khong VDMA): them lan 3, roi dung, khong dung VDMA */
	self_test();
	{
		uint64_t t0 = dh_now();
		int r = nvdla_run(0, TIMEOUT_MS);         /* khong tinh CRC tung lop -> thoi gian NVDLA thuan */
		uint32_t crc = nvdla_crc32((const volatile uint8_t *)(uintptr_t)g_model.out_addr, g_model.out_len);
		xil_printf("NVDLA khong CRC tung lop: r=%d, %u ms, CRC output %08x\r\n", r, ms_since(t0), crc);
	}
	halt("NVDLA_CHI_TU_KIEM: xong tu kiem, khong chay HDMI");
#endif

	hdmi_diag();
	video_init();
	yolo_row_hook = bg_poll;
	show_mode();
	xil_printf("VDMA %ux%u, %u bo dem @0x%08x, ngat FrmCnt (S2MM ghi, CPU ve, MM2S phat - khong dung chung).\r\n"
		   "Phim: m = mo hinh (BTN1), l = nhan (BTN2), r = reset (BTN0), s = luu khung ra the, t = tu kiem\r\n",
		   FRAME_W, FRAME_H, FB_COUNT, FB_IN_BASE);

	for (;;) {
		static int primed;                     /* stage dang chua input khung ke tiep */
		static int act = 0;                    /* mo hinh dang nap vao g_model (model_select) */
		static uint64_t t_hit;                 /* lan cuoi co doi tuong (giu khung cu 0,5 s) */
		static uint64_t i_t;
		static uint32_t i_f;
		uint64_t t0, t1;
		uint32_t f0, d0, t_in, t_pre, t_post, t_cyc, fps10;
		int n, np = 0, k, save, in_log;

		bg_poll();
		if (pl_rst_req) {                      /* NVDLA dang nghi o day */
			pl_rst_req = 0;
			pl_reset();
			primed = 0;
			show_mode();
			continue;
		}
		k = pend_key;
		pend_key = 0;
		save = (k == 's' || k == 'S');
		if (!nvdla_bat()) {                    /* TAT hoac mo hinh chua co: chi video, NVDLA nghi */
			if (primed) {
				video_set_boxes(vb, 0);
				primed = 0;
				i_t = dh_now();
				i_f = video_frames();
				video_set_osd(2, "video -- fps | NVDLA nghi");
			}
			if (dh_now() - i_t >= DH_HZ) {
				uint32_t ms = ms_since(i_t), f10 = (video_frames() - i_f) * 10000u / (ms ? ms : 1);
				snprintf(osd_l, sizeof osd_l, "video %u.%u fps | NVDLA nghi", (unsigned)(f10 / 10), (unsigned)(f10 % 10));
				video_set_osd(2, osd_l);
				i_t = dh_now();
				i_f = video_frames();
			}
			if (save) {
				video_request_capture(cap);
				while (!video_capture_done())
					bg_poll();
				save_frame(det_no, 0);
			}
			continue;
		}
		if (cur_mh != act) {                   /* doi mo hinh: chi luc NVDLA nghi (dau vong); tien xu ly lai */
			if (model_select(cur_mh) != 0)
				continue;
			act = cur_mh;
			primed = 0;
		}
		if (k == 't' || k == 'T')
			self_test();
		if (!primed) {                         /* khung dau (hoac sau khi TAT): chep + tien xu ly vao stage */
			video_request_capture(cap);
			while (!video_capture_done())
				bg_poll();
			yolo_pack_input(cap, FRAME_W, FRAME_H, FRAME_STRIDE, PIX_R, PIX_G, PIX_B, stage);
			primed = 1;
		}
		t0 = dh_now();
		f0 = video_frames();
		d0 = video_dropped();
		/* 1) dua input khung N vao NVDLA (vung noncache) roi cho NVDLA chay, khong cho */
		memcpy((void *)(uintptr_t)g_model.in_addr, stage, g_model.in_len);
		t_in = ms_since(t0);
		nv_r = 0;
		nv_t0 = dh_now();
		nvdla_begin(0, TIMEOUT_MS);
		/* 2) trong luc NVDLA chay: lay khung N+1 va tien xu ly (bg_poll giu video + NVDLA chay) */
		video_request_capture(cap);
		while (!video_capture_done())
			bg_poll();
		t1 = dh_now();
		yolo_pack_input(cap, FRAME_W, FRAME_H, FRAME_STRIDE, PIX_R, PIX_G, PIX_B, stage);
		t_pre = ms_since(t1);
		/* 3) cho NVDLA xong khung N (video van chay) */
		while (nvdla_busy())
			bg_poll();
		if (nv_r < 0) {
#ifdef CHO_KHOI_DONG
			halt("NVDLA loi/het gio - nap lai bitstream");
#else
			xil_printf("NVDLA loi/het gio -> khoi dong lai he thong\r\n");
			sys_reset();                   /* the SD: reset he thong; JTAG: reset PL o dau vong */
			continue;
#endif
		}
		if (!nvdla_bat() || cur_mh != act)     /* vua TAT / doi mo hinh trong luc cho: bo ket qua */
			continue;
		/* 4) giai ma -> loc theo nhan dang chon -> khung + nhan ve de len moi khung video */
		t1 = dh_now();
		n = yolo_decode((const volatile uint8_t *)(uintptr_t)g_model.out_addr, mo_hinh[cur_mh].nguong, mo_hinh[cur_mh].nms,
				det, YOLO_MAXDET, cur_nhan < NHAN_SO ? &mo_hinh[cur_mh].lop[cur_nhan] : mo_hinh[cur_mh].lop,
				cur_nhan < NHAN_SO ? 1 : NHAN_SO);
		for (int i = 1; i < n; i++) {          /* sap diem giam dan -> max_box lay khung tot nhat */
			yolo_det_t t = det[i];
			int j = i - 1;
			while (j >= 0 && det[j].prob < t.prob) {
				det[j + 1] = det[j];
				j--;
			}
			det[j + 1] = t;
		}
		for (int i = 0; i < n; i++) {
			const yolo_det_t *d = &det[i];
			int x0 = (int)(d->x0 * FRAME_W), y0 = (int)(d->y0 * FRAME_H);
			int x1 = (int)(d->x1 * FRAME_W), y1 = (int)(d->y1 * FRAME_H);
			int p = (int)(d->prob * 100.0f + 0.5f);
			const char *nm = (y->num_c == 20) ? yolo_voc_names[d->cls] : (y->num_c == 80) ? yolo_coco_names[d->cls] : "lop";
			if (!lop_hien(d->cls))
				continue;
			if (p > 100)
				p = 100;
			if (np < VIDEO_MAXBOX && np < mo_hinh[cur_mh].max_box) {
				video_box_t *b = &vb[np++];
				b->x0 = x0; b->y0 = y0; b->x1 = x1; b->y1 = y1;
				{                              /* mau theo nhan (giong nhau o moi mo hinh): do / xanh / vang */
					static const uint8_t mau[NHAN_SO][3] = {{255, 0, 0}, {0, 160, 255}, {255, 220, 0}};
					int k = 0;
					while (k < NHAN_SO - 1 && mo_hinh[cur_mh].lop[k] != d->cls)
						k++;
					b->r = mau[k][0];
					b->g = mau[k][1];
					b->b = mau[k][2];
				}
				if (y->num_c == 20 || y->num_c == 80)
					snprintf(b->txt, VIDEO_TXT, "%s %d.%02d", nm, p / 100, p % 100);
				else
					snprintf(b->txt, VIDEO_TXT, "lop%d %d.%02d", d->cls, p / 100, p % 100);
			}
			if (save) {
				sprintf(line, "lan %u: %s(%d) %d%% [%d %d %d %d]", (unsigned)det_no, nm, d->cls, p, x0, y0, x1, y1);
				sd_log(line);
			}
		}
		/* co ket qua moi -> ghi de ngay; khong co -> giu khung cu them 0,5 s roi moi xoa */
		if (np > 0) {
			video_set_boxes(vb, np);
			t_hit = dh_now();
		} else if (dh_now() - t_hit >= DH_HZ / 2u) {
			video_set_boxes(vb, 0);
		}
		t_post = ms_since(t1);
		t_cyc = ms_since(t0);
		fps10 = t_cyc ? (video_frames() - f0) * 10000u / t_cyc : 0;
		{       /* UART 115200 baud ~22 ms/dong chan video -> chi in moi 8 lan hoac khi so doi tuong doi */
			static int np_prev = -1;
			in_log = ((det_no & 7u) == 0u) || np != np_prev;
			np_prev = np;
		}
		for (int i = 0; in_log && i < np; i++)
			xil_printf("  %s [%d %d %d %d]\r\n", vb[i].txt, vb[i].x0, vb[i].y0, vb[i].x1, vb[i].y1);
		if (in_log)
		xil_printf("lan %u [mh %d nhan %d]: %d khung | NVDLA %u ms, tien xu ly %u ms, nap input %u ms, giai ma %u ms, "
			   "chu ky %u ms | video %u.%u fps, bo %u khung | VDMA SR %08x GPIO %02x\r\n",
			   det_no, cur_mh + 1, cur_nhan + 1, np, nv_ms, t_pre, t_in, t_post, t_cyc, fps10 / 10, fps10 % 10,
			   video_dropped() - d0, vdma_status(), hdmi_stat() & 0xFFu);
		{
			uint32_t r100 = t_cyc ? 100000u / t_cyc : 0;  /* lan/s x100 */
			snprintf(osd_l, sizeof osd_l, "video %u.%u fps | NVDLA %u ms | chu ky %u ms (%u.%u/s) | %d doi tuong",
				 (unsigned)(fps10 / 10), (unsigned)(fps10 % 10), (unsigned)nv_ms, (unsigned)t_cyc,
				 (unsigned)(r100 / 100), (unsigned)(r100 % 100 / 10), np);
			video_set_osd(2, osd_l);
		}
		if ((det_no & 15u) == 15u)
			hdmi_diag();
		if (save)             /* luu khung N+1 (dang trong cap, stage da tien xu ly xong) kem lop phu moi nhat */
			save_frame(det_no, np);
		det_no++;
	}
	return 0;
}
