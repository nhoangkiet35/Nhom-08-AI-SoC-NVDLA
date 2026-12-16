/* mode.h - bang mo hinh + nhan (vong 4, NVDLA 5 2026-11-19).
 * Phim 'm' / BTN1: doi mo hinh vong tron MODEL1 -> MODEL2 -> TAT (chi video, NVDLA nghi).
 * Phim 'l' / BTN2: doi nhan trong mo hinh dang chay: nhan1 -> nhan2 -> nhan3 -> ca 3.
 * Them mo hinh: dien 1 dong trong mode.c (ten, co = 1 khi da nap duoc, 3 lop tieu bieu). Mo hinh 2 (NVDLA 2 chon)
 * con "chua co": can them thu muc mo hinh rieng tren the + vung DDR + trace + ham giai ma rieng (nvdla_model/yolo). */
#ifndef MODE_H
#define MODE_H

#define MO_HINH_SO   2             /* so mo hinh trong bang */
#define NHAN_SO      3             /* so nhan tieu bieu moi mo hinh */

typedef struct {
	const char *ten;           /* hien OSD (ASCII) */
	int co;                    /* 1 = mo hinh co trong app (nap duoc), 0 = chua co */
	int lop[NHAN_SO];          /* chi so lop cua 3 nhan tieu bieu */
	const char *ten_nhan[NHAN_SO];
	float nguong, nms;         /* nguong diem (obj x lop) va IoU NMS rieng tung mo hinh */
	int max_box;               /* so khung toi da hien (lay diem cao nhat) */
} mo_hinh_t;

extern mo_hinh_t mo_hinh[MO_HINH_SO];

#endif
