/* video.c - video 60 fps khong cho NVDLA (vong 2, NVDLA 5 (tiep) 2026-11-18; vong 3 2026-11-19 nhan lop + OSD). Xem video.h.
 * Chu (nhan, OSD) duoc render SAN thanh anh pixel khi noi dung doi (video_set_boxes / video_set_osd);
 * moi khung video chi chep cac dong anh do vao bo dem -> it ton CPU (giu 60 fps + thoi gian tien xu ly). */
#include <string.h>

#include "video.h"
#include "vdma.h"
#include "config.h"
#include "font8x16.h"

#include "xil_cache.h"
#include "xil_io.h"
#include "xil_printf.h"
#include "xil_exception.h"
#include "xinterrupt_wrap.h"

#define TXT_SCALE ((FRAME_H >= 1000u) ? 2 : 1)             /* 1080p: chu 16x32 pixel */
#define TXT_HPX   ((FONT_H + 2) * TXT_SCALE)                /* chieu cao o chu (vien 1 pixel font) */
#define LBL_MAXW  (((VIDEO_TXT - 1) * FONT_W + 2) * TXT_SCALE)
#define OSD_MAXW  (((VIDEO_OSD_LEN - 1) * FONT_W + 2) * TXT_SCALE)

static video_box_t boxes[VIDEO_MAXBOX];
static int nbox;
static uint8_t lbl_img[VIDEO_MAXBOX][TXT_HPX][LBL_MAXW * 3];
static int lbl_w[VIDEO_MAXBOX];
static char osd[VIDEO_OSD_LINES][VIDEO_OSD_LEN];
static uint8_t osd_img[VIDEO_OSD_LINES][TXT_HPX][OSD_MAXW * 3];
static int osd_w[VIDEO_OSD_LINES];
/* trang thai bo dem (doi trong ngat VDMA hoac khi tat ngat) */
enum { B_FREE, B_WR, B_READY, B_CPU, B_SHOW, B_RETIRE, B_HELD };
static volatile uint8_t st[FB_COUNT];
static int held = -1;                                   /* >= 5 bo dem: khung giu rieng de chep dan */
static uint32_t held_off;
static volatile int w_cur, w_nxt, ready = -1, shown = -1, retiring = -1;
static volatile uint32_t n_in, n_drop, nframes;
static uint8_t *cap_dst;
static volatile int cap_req, cap_done;

static const uint8_t black[3] = {0, 0, 0}, white[3] = {255, 255, 255};

/* render chuoi s (toi da maxw pixel) vao img (TXT_HPX dong, moi dong maxw*3 byte). Tra ve be rong pixel (0 = rong). */
static int render_text(const char *s, const uint8_t *fg, const uint8_t *bg, uint8_t *img, int maxw)
{
	const int sc = TXT_SCALE;
	int n = (int)strlen(s), w;
	if (n > (maxw / sc - 2) / FONT_W)
		n = (maxw / sc - 2) / FONT_W;
	if (n <= 0)
		return 0;
	w = (n * FONT_W + 2) * sc;
	for (int py = 0; py < TXT_HPX; py++) {
		uint8_t *row = img + (uint32_t)py * (uint32_t)maxw * 3u;
		int gy = py / sc - 1;
		for (int px = 0; px < w; px++) {
			int gx = px / sc - 1, on = 0;
			if (gy >= 0 && gy < FONT_H && gx >= 0 && gx < n * FONT_W) {
				unsigned c = (unsigned char)s[gx / FONT_W];
				if (c >= 32u && c < 127u)
					on = (font8x16[c - 32u][gy] >> (7 - (gx & 7))) & 1;
			}
			memcpy(&row[px * 3], on ? fg : bg, 3);
		}
	}
	return w;
}

void video_set_boxes(const video_box_t *b, int n)
{
	if (n > VIDEO_MAXBOX)
		n = VIDEO_MAXBOX;
	memcpy(boxes, b, (size_t)n * sizeof(*b));
	for (int i = 0; i < n; i++) {
		const uint8_t bg[3] = {b[i].r, b[i].g, b[i].b};
		int lum = (b[i].r * 3 + b[i].g * 6 + b[i].b) / 10;
		lbl_w[i] = render_text(b[i].txt, lum > 110 ? black : white, bg, &lbl_img[i][0][0], LBL_MAXW);
	}
	nbox = n;
}

void video_set_osd(int line, const char *s)
{
	if (line < 0 || line >= VIDEO_OSD_LINES || strncmp(osd[line], s, VIDEO_OSD_LEN - 1) == 0)
		return;
	strncpy(osd[line], s, VIDEO_OSD_LEN - 1);
	osd[line][VIDEO_OSD_LEN - 1] = 0;
	osd_w[line] = render_text(osd[line], white, black, &osd_img[line][0][0], OSD_MAXW);
}

void video_request_capture(uint8_t *dst)
{
	cap_dst = dst;
	cap_done = 0;
	cap_req = 1;
}

int video_capture_done(void) { return cap_done; }
uint32_t video_frames(void) { return nframes; }
uint32_t video_in_frames(void) { return n_in; }
uint32_t video_dropped(void) { return n_drop; }

void video_class_color(int cls, uint8_t *r, uint8_t *g, uint8_t *b)
{
	static const uint8_t pal[20][3] = {           /* VOC: person (14) = do */
		{255, 128, 0}, {0, 255, 255}, {255, 255, 0}, {0, 128, 255}, {255, 0, 255},
		{128, 255, 0}, {0, 255, 128}, {255, 160, 160}, {160, 160, 255}, {255, 200, 0},
		{0, 200, 0}, {200, 100, 255}, {255, 255, 255}, {0, 160, 160}, {255, 0, 0},
		{100, 255, 100}, {200, 200, 0}, {255, 100, 180}, {0, 100, 255}, {180, 255, 255}};
	const uint8_t *c = pal[(cls < 0 ? 0 : cls) % 20];
	*r = c[0];
	*g = c[1];
	*b = c[2];
}

/* ghi n pixel bat dau (x,y). col: 1 mau (step 0) hoac mang mau tung pixel (step 3).
 * dma: bo dem VDMA co cache -> invalidate truoc (bo du lieu cu trong cache), ghi, flush */
static void hrow(uint8_t *f, int x, int y, int n, const uint8_t *col, int step, int dma)
{
	uint8_t *p = f + (uint32_t)y * FRAME_STRIDE + (uint32_t)x * FRAME_BPP;
	uint32_t len = (uint32_t)n * FRAME_BPP;
	if (dma)
		Xil_DCacheInvalidateRange((INTPTR)p, len);
	if (step == 3 && PIX_R == 2u && PIX_G == 0u && PIX_B == 1u) {   /* anh chu da o dang R,G,B -> doi thu tu byte */
		for (int i = 0; i < n; i++, p += 3, col += 3) {
			p[0] = col[1];
			p[1] = col[2];
			p[2] = col[0];
		}
	} else {
		for (int i = 0; i < n; i++, p += FRAME_BPP, col += step) {
			p[PIX_R] = col[0];
			p[PIX_G] = col[1];
			p[PIX_B] = col[2];
		}
	}
	if (dma)
		Xil_DCacheFlushRange((INTPTR)(p - len), len);
}

static int clampi(int v, int lo, int hi) { return v < lo ? lo : (v > hi ? hi : v); }

static void draw_box(uint8_t *f, const video_box_t *b, int dma)
{
	const int t = VIDEO_THICK;
	const uint8_t col[3] = {b->r, b->g, b->b};
	int x0 = clampi(b->x0, 0, FRAME_W - 1), x1 = clampi(b->x1, 0, FRAME_W - 1);
	int y0 = clampi(b->y0, 0, FRAME_H - 1), y1 = clampi(b->y1, 0, FRAME_H - 1);
	int w = x1 - x0 + 1;
	if (w <= 0 || y1 < y0)
		return;
	for (int i = 0; i < t; i++) {                         /* canh tren / duoi */
		if (y0 + i <= y1)
			hrow(f, x0, y0 + i, w, col, 0, dma);
		if (y1 - i >= y0)
			hrow(f, x0, y1 - i, w, col, 0, dma);
	}
	for (int y = y0 + t; y <= y1 - t; y++) {              /* canh trai / phai */
		hrow(f, x0, y, w < t ? w : t, col, 0, dma);
		if (x1 - t + 1 > x0 + t)
			hrow(f, x1 - t + 1, y, t, col, 0, dma);
	}
}

/* chep anh chu (w pixel, TXT_HPX dong, stride maxw*3) toi (x,y); tu dich vao trong man hinh */
static void blit(uint8_t *f, int x, int y, const uint8_t *img, int w, int maxw, int dma)
{
	if (w <= 0)
		return;
	x = clampi(x, 0, (int)FRAME_W - w);
	y = clampi(y, 0, (int)FRAME_H - TXT_HPX);
	for (int r = 0; r < TXT_HPX; r++)
		hrow(f, x, y + r, w, img + (uint32_t)r * (uint32_t)maxw * 3u, 3, dma);
}

void video_draw_overlay(uint8_t *f, int dma)
{
	for (int i = 0; i < nbox; i++) {
		const video_box_t *b = &boxes[i];
		int ty = b->y0 - TXT_HPX;
		draw_box(f, b, dma);
		if (ty < 0)
			ty = b->y0 + VIDEO_THICK;                       /* sat mep tren: dat nhan ben trong khung */
		blit(f, b->x0, ty, &lbl_img[i][0][0], lbl_w[i], LBL_MAXW, dma);
	}
	for (int i = 0; i < VIDEO_OSD_LINES; i++)
		blit(f, 8 * TXT_SCALE, 8 * TXT_SCALE + i * TXT_HPX, &osd_img[i][0][0], osd_w[i], OSD_MAXW, dma);
}

/* Ngat VDMA (S2MM va MM2S cung goi ham nay). Nguyen tac chong chop: KHONG bo dem nao vua bi S2MM ghi vua
 * duoc CPU ve hoac MM2S phat. Do tren board (2026-11-19): VDMA CHOT bo dem cua khung k+1 ngay luc khung k xong,
 * TRUOC khi ngat kip chay -> WrFrmPtrRef phai dat truoc 2 khung: trong ngat cuoi khung k, khung k+1 da chot vao
 * w_nxt (dat o ngat truoc), ta chon bo dem cho khung k+2. (Ban dau dat truoc 1 khung -> khung moi de len bo dem
 * dang ve/phat = chop: OSD con, khung doi tuong mat.) */
static void vdma_isr(void *ref)
{
	(void)ref;
	if (vdma_mm2s_frame_done() && retiring >= 0) {     /* MM2S da sang khung moi -> bo dem cu that su roi */
		st[retiring] = B_FREE;
		retiring = -1;
	}
	if (vdma_s2mm_frame_done()) {
		int done = w_cur, nx = -1;
		n_in++;
		w_cur = w_nxt;                              /* khung k+1 dang ghi vao day (da chot) */
		if (done != w_cur) {                        /* khung k khong bi ghi tiep -> giao CPU */
			if (ready >= 0) {                       /* khung READY cu chua ai lay -> bo, lay khung moi hon */
				st[ready] = B_FREE;
				n_drop++;
			}
			st[done] = B_READY;
			ready = done;
		} else {
			n_drop++;                               /* khung k bi khung k+1 ghi de */
		}
		st[w_cur] = B_WR;
		for (int i = 0; i < (int)FB_COUNT; i++)
			if (st[i] == B_FREE) {
				nx = i;
				break;
			}
		if (nx < 0)                                 /* het bo dem trong: khung k+2 ghi lai bo dem k+1 */
			nx = w_cur;
		st[nx] = B_WR;
		w_nxt = nx;
		vdma_s2mm_target((uint32_t)nx);
	}
}

void video_init(void)
{
	for (int i = 0; i < (int)FB_COUNT; i++)
		st[i] = B_FREE;
	ready = retiring = held = -1;                       /* goi lai sau reset PL: xoa het trang thai */
	cap_req = cap_done = 0;
	w_cur = w_nxt = 0;
	st[0] = B_WR;
	shown = (int)FB_COUNT - 1;                       /* luc dau MM2S phat bo dem cuoi (chua co gi) */
	st[shown] = B_SHOW;
#ifdef VTC_DET_BASE
	{                                                   /* VDMA chi reset xong khi co video vao -> cho, bao ro */
		uint32_t n = 0;
		Xil_Out32(VTC_DET_BASE, 0x9u);
		while ((Xil_In32(VTC_DET_BASE + 0x20) & 0xFFFFu) == 0u) {
			if (Xil_In32(VTC_DET_BASE) != 0x9u)         /* VTC bi reset khi clock HDMI vao khoa lai -> bat lai */
				Xil_Out32(VTC_DET_BASE, 0x9u);
			if ((n++ % 2000000u) == 0u)
				xil_printf("Cho HDMI IN: laptop chua xuat hinh (Win+P > Duplicate, 1920x1080 60Hz)...\r\n");
		}
	}
#endif
	vdma_init(0, (uint32_t)shown);
#if defined(XPAR_AXI_VDMA_0_INTERRUPTS) && defined(XPAR_AXI_VDMA_0_INTERRUPTS_1)
	XSetupInterruptSystem(NULL, (void *)vdma_isr, XPAR_AXI_VDMA_0_INTERRUPTS, XPAR_AXI_VDMA_0_INTERRUPT_PARENT,
			      XINTERRUPT_DEFAULT_PRIORITY);
	XSetupInterruptSystem(NULL, (void *)vdma_isr, XPAR_AXI_VDMA_0_INTERRUPTS_1, XPAR_AXI_VDMA_0_INTERRUPT_PARENT,
			      XINTERRUPT_DEFAULT_PRIORITY);
	Xil_ExceptionEnable();
#endif
}

/* goi thuong xuyen tu vong lap: lay khung READY moi nhat -> (chep cho tien xu ly) -> ve lop phu -> MM2S phat */
void video_tick(void)
{
	int take;
	uint8_t *buf;

	Xil_ExceptionDisable();
	vdma_isr(NULL);                                     /* du phong neu ngat khong toi (vd XSA khong noi ngat) */
	take = -1;
#if FB_COUNT >= 5
	if (cap_req && held < 0 && ready >= 0) {            /* giu khung READY rieng cho tien xu ly (khong phat) */
		held = ready;
		ready = -1;
		st[held] = B_HELD;
		held_off = 0;
		cap_req = 0;
	}
#endif
	if (retiring < 0 && ready >= 0) {                   /* moi khung MM2S chi doi bo dem 1 lan */
		take = ready;
		ready = -1;
		st[take] = B_CPU;
	}
	Xil_ExceptionEnable();
#if FB_COUNT >= 5
	if (held >= 0) {                                    /* chep 1 khuc 256 KB moi lan -> van phat khung deu */
		uint8_t *hb = vdma_in_buf((uint32_t)held);
		uint32_t n = FRAME_BYTES - held_off < 0x40000u ? FRAME_BYTES - held_off : 0x40000u;
		Xil_DCacheInvalidateRange((INTPTR)(hb + held_off), n);
		memcpy(cap_dst + held_off, hb + held_off, n);
		held_off += n;
		if (held_off >= FRAME_BYTES) {
			Xil_ExceptionDisable();
			st[held] = B_FREE;
			held = -1;
			Xil_ExceptionEnable();
			cap_done = 1;
		}
	}
#endif
	if (take < 0)
		return;
	buf = vdma_in_buf((uint32_t)take);
	if (cap_req && FB_COUNT < 5) {                                      /* chep cho tien xu ly TRUOC khi ve lop phu; tung khuc 256 KB
							     * de khong tat ngat lau (Xil_DCache*Range tat ngat ca luc) */
		for (uint32_t o = 0; o < FRAME_BYTES; o += 0x40000u) {
			uint32_t n = FRAME_BYTES - o < 0x40000u ? FRAME_BYTES - o : 0x40000u;
			Xil_DCacheInvalidateRange((INTPTR)(buf + o), n);
			memcpy(cap_dst + o, buf + o, n);
		}
		cap_req = 0;
		cap_done = 1;
	}
	video_draw_overlay(buf, 1);
	Xil_ExceptionDisable();
	vdma_isr(NULL);                                     /* xu ly co MM2S xong khung dang cho truoc khi doi bo dem */
	vdma_out_show((uint32_t)take);                      /* MM2S phat bo dem nay tu khung sau */
	if (shown >= 0) {
		st[shown] = B_RETIRE;
		retiring = shown;
	}
	shown = take;
	st[take] = B_SHOW;
	nframes++;
	Xil_ExceptionEnable();
}
