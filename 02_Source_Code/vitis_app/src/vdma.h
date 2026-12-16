#ifndef VDMA_H
#define VDMA_H
#include <stdint.h>
void vdma_init(uint32_t s2mm_first, uint32_t mm2s_first);  /* chay 2 kenh, park, bat ngat FrmCnt */
int vdma_s2mm_frame_done(void);           /* 1 = S2MM vua ghi xong 1 khung (xoa co) */
int vdma_mm2s_frame_done(void);           /* 1 = MM2S vua phat xong 1 khung (xoa co) */
void vdma_s2mm_target(uint32_t i);        /* S2MM park: khung bat dau ke tiep ghi vao bo dem i */
void vdma_out_show(uint32_t i);           /* MM2S park: khung bat dau ke tiep phat bo dem i */
uint8_t *vdma_in_buf(uint32_t i);
uint32_t vdma_status(void);               /* MM2S_SR[15:0] | S2MM_SR[31:16] (bit loi: 4..7, 14) */
#endif
