/* video.h - video HDMI 60 fps, khong cho NVDLA (vong 2, 2026-11-18; vong 3 2026-11-19: nhan lop + ten mode).
 * S2MM ghi vong tron 3 bo dem; MM2S doc CUNG 3 bo dem do (park). video_tick() goi thuong xuyen (< 16 ms/lan):
 * moi khi S2MM ghi xong 1 khung -> (neu duoc yeu cau) chep khung cho tien xu ly -> ve de lop phu (khung + nhan
 * "person 0.72" + ten mode goc tren-trai) -> chuyen MM2S sang khung do. Khong chep ca khung, khong them IP vao PL. */
#ifndef VIDEO_H
#define VIDEO_H
#include <stdint.h>

#define VIDEO_MAXBOX 32
#define VIDEO_THICK  3
#define VIDEO_TXT    24

typedef struct {
	int x0, y0, x1, y1;            /* pixel trong khung FRAME_W x FRAME_H */
	uint8_t r, g, b;               /* mau khung + nen nhan */
	char txt[VIDEO_TXT];           /* nhan (ASCII), "" = khong nhan */
} video_box_t;

void video_init(void);                                /* VDMA + ngat (thay vdma_init) */
void video_tick(void);
void video_set_boxes(const video_box_t *b, int n);
#define VIDEO_OSD_LINES 3
#define VIDEO_OSD_LEN   80
void video_set_osd(int line, const char *s);           /* dong OSD goc tren-trai (0..2; "" = an) */
void video_request_capture(uint8_t *dst);              /* khung xong ke tiep se duoc chep vao dst */
int video_capture_done(void);
uint32_t video_frames(void);                           /* so khung MOI da dua ra HDMI (tinh fps) */
uint32_t video_in_frames(void);                        /* so khung S2MM nhan */
uint32_t video_dropped(void);                          /* so khung vao bi bo (khong kip phat) */
/* ve lop phu hien tai len khung f. dma=1: f la bo dem VDMA (invalidate/flush tung doan); 0: bo nho thuong (luu BMP) */
void video_draw_overlay(uint8_t *f, int dma);
/* mau theo lop (bang 20 mau, lop >= 20 lap lai) */
void video_class_color(int cls, uint8_t *r, uint8_t *g, uint8_t *b);

#endif
