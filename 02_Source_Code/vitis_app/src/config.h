/* config.h - dia chi / kich thuoc cho app bare-metal HDMI -> NVDLA -> HDMI (NVDLA 5, 2026-11-17).
 * Doi chieu XSA cuoi cua NVDLA 3 (tiep): neu xparameters.h co dinh nghia that thi dung dinh nghia do. */
#ifndef CONFIG_H
#define CONFIG_H

#include "xparameters.h"

/* ---- NVDLA (CSB qua AXI APB Bridge tren M_AXI_GP0) */
#define NVDLA_CSB_BASE      0x40000000u

/* ---- AXI VDMA (HDMI IN -> S2MM, MM2S -> HDMI OUT) */
#if defined(XPAR_AXI_VDMA_0_BASEADDR)
#define VDMA_BASE           XPAR_AXI_VDMA_0_BASEADDR
#elif defined(XPAR_XAXIVDMA_0_BASEADDR)
#define VDMA_BASE           XPAR_XAXIVDMA_0_BASEADDR
#else
#define VDMA_BASE           0x43000000u      /* SUA theo Address Editor neu khong co trong xparameters.h */
#endif

/* ---- debug HDMI (chi XSA v2 1080p, NVDLA 3 2026-11-19; XSA 720p KHONG co -> doc se treo bus) */
#if FRAME_W >= 1920u
#define VTC_DET_BASE        0x43C10000u      /* v_tc_det: CTRL 0x0 = 0x9, DET_ACTIVE_SIZE 0x20 = (V<<16)|H */
#define GPIO_STAT_BASE      0x41200000u      /* axi_gpio_stat: [0] pixclk lock [1] pLocked [2/3] vid_in ovf/udf
                                                [4] vid_out lock [5/6] vid_out ovf/udf [7] clk_wiz lock */
#endif

/* ---- khung hinh (720p theo thiet ke cua NVDLA 3 (tiep)); 24 bit/pixel nhu lab 7.1 */
/* doi do phan giai khi build: tao_vitis.py --define FRAME_W=1920u --define FRAME_H=1080u (phai khop XSA) */
#ifndef FRAME_W
#define FRAME_W             1280u
#endif
#ifndef FRAME_H
#define FRAME_H             720u
#endif
#define FRAME_BPP           3u
#define FRAME_STRIDE        (FRAME_W * FRAME_BPP)
#define FRAME_BYTES         (FRAME_STRIDE * FRAME_H)
/* vi tri byte cua R/G/B trong 1 pixel trong DDR. AXIS video Xilinx/Digilent dvi2rgb: [23:16]=R [15:8]=B [7:0]=G
 * -> byte0 = G, byte1 = B, byte2 = R. Neu mau bi sai (nguoi mau xanh...) thi doi 3 dong nay. */
#define PIX_R               2u
#define PIX_G               0u
#define PIX_B               1u

/* ---- ban do DDR chung (512 MB; MAIN chot 2026-11-17)
 * 0x0010_0000 - 0x07FF_FFFF : ELF (code, data, bss, stack, heap)     -> lscript: ps7_ddr_0 LENGTH 0x07F00000
 * 0x0800_0000 - 0x0BFF_FFFF : bo dem VDMA: 3 bo dem, S2MM ghi + MM2S doc lai (vong 2), 4 MB/bo (720p) hoac
 *                             8 MB/bo (1080p: 6,2 MB/khung -> 0x0800/0x0880/0x0900_0000). FB_OUT khong con dung.
 * 0x1000_0000 - 0x11FF_FFFF : anh NVDLA (weights + input + output, 29 MB) -> lscript: .nvdla_img > nvdla_ddr
 *                             noncache (MMU), NVDLA doc/ghi qua HP0
 * 0x1200_0000 -             : du phong
 * KHONG dat VDMA o XPAR_PS7_DDR_0_BASEADDRESS nhu lab cu (trung vung code). */
#define NVDLA_REGION_BASE   0x10000000u
#define NVDLA_REGION_SIZE   0x02000000u
/* nut bam (XSA vong 3: axi_gpio_btn 0x4121_0000, 4 bit vao BTN0..3, PYNQ-Z2 tich cuc muc CAO) */
#if defined(XPAR_AXI_GPIO_BTN_BASEADDR)
#define BTN_GPIO_BASE       XPAR_AXI_GPIO_BTN_BASEADDR
#endif
/* dau "nap qua JTAG": jtag_chay.tcl ghi JTAG_MARK vao day truoc khi chay (vung DDR du phong) -> BTN0 chi reset PL */
#define JTAG_MARK_ADDR      0x0BFFFFF0u
#define JTAG_MARK           0x4A544147u      /* "JTAG" */
#define NVDLA2_REGION_BASE  0x0C000000u      /* mo hinh 2 (COCO, 23 MB), noncache */
#define NVDLA2_REGION_SIZE  0x02000000u
#define FB_REGION_BASE      0x08000000u
#define FB_REGION_SIZE      0x04000000u
#define FB_SLOT             (FRAME_BYTES <= 0x400000u ? 0x400000u : 0x800000u)  /* 720p 2,76 MB; 1080p 6,2 MB */
/* so bo dem = so frame store cua VDMA trong XSA (toi da 8 trong vung 64 MB). 3: het chop nhung doi khi lap khung;
 * >= 5: du 60 fps (xem video.c). */
#if defined(XPAR_AXI_VDMA_0_NUM_FSTORES)
#define FB_COUNT            (XPAR_AXI_VDMA_0_NUM_FSTORES > 8u ? 8u : XPAR_AXI_VDMA_0_NUM_FSTORES)
#else
#define FB_COUNT            3u
#endif
#define FB_IN_BASE          FB_REGION_BASE

/* ---- YOLO */
#define YOLO_THRESH         0.3f
#define YOLO_NMS            0.45f
#define NVDLA_MHZ           71u              /* chi de hien OSD (XSA v2: 71,43 MHz) */

#endif
