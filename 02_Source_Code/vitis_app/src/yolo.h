/* yolo.h - tien xu ly khung hinh -> input NVDLA, giai ma Tiny-YOLOv2 VOC + NMS, ve khung.
 * Port C tu pynq_linux/app/src/{yolo,image_io}.cpp (tien xu ly da khop bit golden tren board Linux). */
#ifndef YOLO_H
#define YOLO_H
#include <stdint.h>
#include "nvdla_model.h"      /* yolo_param_t */

#define YOLO_MAXDET 64

typedef struct {
	int cls;
	float prob;
	float x0, y0, x1, y1;          /* 0..1 theo khung goc */
} yolo_det_t;

extern const char *const yolo_voc_names[20];
extern const char *const yolo_coco_names[80];
extern const yolo_param_t yolo_default_params;      /* Tiny-YOLOv2 VOC 320x160 */
int yolo_set_params(const yolo_param_t *p);
extern void (*yolo_row_hook)(void);              /* goi dinh ky trong luc tien xu ly (NULL = khong) */         /* 0 = OK; mac dinh = yolo_default_params */

/* Khung RGB 24 bit (stride byte, vi tri byte R/G/B) -> resize kieu PIL bilinear ve in_w x in_h
 * -> int8 ncxhwx (atom 8) tai dst (line stride in_w*8, 1 surface). */
void yolo_pack_input(const uint8_t *frame, int w, int h, int stride, int off_r, int off_g, int off_b,
		     volatile uint8_t *dst);

/* Output NVDLA lop cuoi (int8 ncxhwx, num_a*(5+num_c) kenh, grid_h x grid_w) -> khung sau NMS. Tra ve so khung. */
int yolo_decode(const volatile uint8_t *out, float thresh, float nms, yolo_det_t *det, int maxdet,
		const int *lop, int nlop);   /* lop/nlop: chi xet cac lop nay, diem tung lop (NULL = lop cao nhat moi o) */

void yolo_draw_rect(uint8_t *frame, int w, int h, int stride, int x0, int y0, int x1, int y1,
		    int off_r, int off_g, int off_b, uint8_t r, uint8_t g, uint8_t b, int thick);

#endif
