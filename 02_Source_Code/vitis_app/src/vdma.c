/* vdma.c - AXI VDMA bang thanh ghi (giong lab 7.1 cua anh), NVDLA 5 2026-11-17; vong 4 2026-11-19: ngat FrmCnt.
 * S2MM (HDMI IN -> DDR) va MM2S (DDR -> HDMI OUT) deu o che do PARK tren CUNG FB_COUNT bo dem; bo dem nao ghi/phat
 * do video.c chon trong ngat (xem video.c). Thanh ghi theo PG020: MM2S_VDMACR 0x00, MM2S_SR 0x04, PARK_PTR 0x28,
 *   S2MM_VDMACR 0x30, S2MM_SR 0x34, MM2S VSIZE/HSIZE/STRIDE/ADDR 0x50/0x54/0x58/0x5C.., S2MM 0xA0/0xA4/0xA8/0xAC..
 * CR = RS(bit0) | FrmCnt_IrqEn(bit12) | IRQFrameCount=1 (bit23:16): moi khung xong -> SR bit12 + ngat. */
#include "vdma.h"
#include "config.h"
#include "xil_io.h"

#define R(o) (VDMA_BASE + (o))
#define CR_RUN_IRQ 0x00011001u

static volatile uint32_t park;                      /* ban sao PARK_PTR: [4:0] RdFrmPtrRef (MM2S), [12:8] WrFrmPtrRef */

void vdma_init(uint32_t s2mm_first, uint32_t mm2s_first)
{
	Xil_Out32(R(0x00), 0x4);                        /* reset 2 kenh */
	Xil_Out32(R(0x30), 0x4);
	while (Xil_In32(R(0x00)) & 0x4)
		;
	while (Xil_In32(R(0x30)) & 0x4)
		;
	park = ((s2mm_first & 0x1Fu) << 8) | (mm2s_first & 0x1Fu);
	Xil_Out32(R(0x28), park);

	Xil_Out32(R(0x30), CR_RUN_IRQ);                 /* S2MM */
	for (uint32_t i = 0; i < FB_COUNT; i++)
		Xil_Out32(R(0xAC + 4 * i), FB_IN_BASE + i * FB_SLOT);
	Xil_Out32(R(0xA8), FRAME_STRIDE);
	Xil_Out32(R(0xA4), FRAME_STRIDE);
	Xil_Out32(R(0xA0), FRAME_H);

	Xil_Out32(R(0x00), CR_RUN_IRQ);                 /* MM2S doc thang cac bo dem vao */
	for (uint32_t i = 0; i < FB_COUNT; i++)
		Xil_Out32(R(0x5C + 4 * i), FB_IN_BASE + i * FB_SLOT);
	Xil_Out32(R(0x58), FRAME_STRIDE);
	Xil_Out32(R(0x54), FRAME_STRIDE);
	Xil_Out32(R(0x50), FRAME_H);
}

static int ack(uint32_t sr)
{
	if (!(Xil_In32(R(sr)) & 0x1000u))
		return 0;
	Xil_Out32(R(sr), 0x1000u);                      /* W1C FrmCnt */
	return 1;
}

int vdma_s2mm_frame_done(void) { return ack(0x34); }
int vdma_mm2s_frame_done(void) { return ack(0x04); }

/* hai ham duoi: goi khi da tat ngat (hoac trong ngat) - cung sua ban sao park */
void vdma_s2mm_target(uint32_t i)
{
	park = (park & ~0x1F00u) | ((i & 0x1Fu) << 8);
	Xil_Out32(R(0x28), park);
}

void vdma_out_show(uint32_t i)
{
	park = (park & ~0x1Fu) | (i & 0x1Fu);
	Xil_Out32(R(0x28), park);
}

uint8_t *vdma_in_buf(uint32_t i) { return (uint8_t *)(uintptr_t)(FB_IN_BASE + i * FB_SLOT); }

uint32_t vdma_status(void)
{
	return (Xil_In32(R(0x04)) & 0xFFFFu) | (Xil_In32(R(0x34)) << 16);   /* MM2S_SR | S2MM_SR<<16 */
}
