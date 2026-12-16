/* mode.c - bang mo hinh. Xem mode.h. */
#include "mode.h"

mo_hinh_t mo_hinh[MO_HINH_SO] = {          /* co: main dat theo g_model_ok[] sau khi nap */
	/* VOC: person 14, car 6, dog 11 (nguoi / xe / dong vat - de thu bang anh tren laptop) */
	{"MODEL1 Tiny-YOLOv2 VOC 320x160 INT8", 1, {14, 6, 11}, {"person", "car", "dog"}, 0.30f, 0.45f, 16},
	{"MODEL2 Tiny-YOLOv2 COCO 320x160 INT8", 0, {0, 2, 16}, {"person", "car", "dog"}, 0.45f, 0.35f, 8},
	/* COCO: person 0, car 2, dog 16. Nguong cao hon VOC: yolov2-tiny COCO cho nhieu khung phu/rong hon
	 * (giai ma da doi chieu FP32 cua NVDLA 2 tren person.jpg: trung box + diem). */
};
