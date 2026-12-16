/* nvdla_model.h - "mo hinh" NVDLA cho app bare-metal: chuong trinh thanh ghi + dia chi in/out + tham so YOLO.
 * NVDLA 5 (tiep), 2026-11-17.
 *
 * Nguon mo hinh (macro NVDLA_NGUON, dat trong Vitis: USER_COMPILE_DEFINITIONS):
 *   0 = THE SD (mac dinh): doc nvdla/regprog.bin + nvdla/dram.bin + nvdla/test_input.bin + nvdla/golden_crc.txt
 *       bang xilffs. Doi mo hinh = chep file moi vao the, KHONG build lai app.
 *   1 = NHUNG: chuong trinh tu nvdla_prog.h, anh DDR .incbin trong ELF (nvdla_img.S, ELF ~30 MB, can lscript nvdla_ddr).
 *   2 = DDR (JTAG): xsdb nap san dram.bin -> 0x1000_0000 va regprog.bin -> NVDLA_REGPROG_DDR truoc khi chay.
 *
 * Dinh dang regprog.bin (little endian, moi o 32 bit; sinh boi tools/tao_chuong_trinh.py):
 *   header RP_HDR_WORDS o (chi so RP_*), roi n_cmds x {op, a, b, c}, roi CRC32 cua tat ca byte phia truoc.
 */
#ifndef NVDLA_MODEL_H
#define NVDLA_MODEL_H
#include <stdint.h>

#ifndef NVDLA_NGUON
#define NVDLA_NGUON 0
#endif

#define RP_MAGIC        0x5052564Eu      /* "NVRP" */
#define RP_VERSION      1u
#define RP_HDR_WORDS    64u
#define RP_MAX_CMDS     16384u
#define NVDLA_REGPROG_DDR 0x11F00000u    /* che do 2: vung 1 MB cuoi cua vung NVDLA */

enum {
	RP_MAGIC_W = 0, RP_VER, RP_HDRW, RP_NCMD,
	RP_DRAM_BASE, RP_DRAM_SIZE, RP_DRAM_CRC,
	RP_IN_ADDR, RP_IN_LS, RP_IN_SS, RP_IN_LEN,
	RP_OUT_ADDR, RP_OUT_LEN, RP_OUT_LS, RP_OUT_SS, RP_OUT_CRC,
	RP_Y_IN_W = 16, RP_Y_IN_H, RP_Y_GRID_W, RP_Y_GRID_H, RP_Y_NUM_A, RP_Y_NUM_C,
	RP_Y_IN_SCALE, RP_Y_OUT_SCALE,            /* float (bit IEEE754) */
	RP_Y_ANCHORS = 24,                         /* 16 float = toi da 8 anchor (w,h) */
	RP_Y_ATOM = 40, RP_Y_TARGET_CLS,           /* atom C (8), lop can ve (14 = person, 0xFFFFFFFF = moi lop) */
};

enum { NV_OP_W = 0, NV_OP_P = 1, NV_OP_I = 2, NV_OP_C = 3 };
typedef struct { uint32_t op, a, b, c; } nv_cmd_t;

#define YOLO_MAX_A 8
typedef struct {
	int in_w, in_h, grid_w, grid_h, num_a, num_c, atom, target_cls;
	float in_scale, out_scale;
	float anchors[2 * YOLO_MAX_A];
} yolo_param_t;

typedef struct {
	const nv_cmd_t *cmd;
	uint32_t ncmd;
	uint32_t dram_base, dram_size, dram_crc;
	uint32_t in_addr, in_ls, in_ss, in_len;
	uint32_t out_addr, out_len, out_ls, out_ss, out_crc;
	yolo_param_t y;
} nvdla_model_t;

extern nvdla_model_t g_model;                 /* mo hinh DANG CHAY (ban sao cua g_models[i]) */

/* Nhieu mo hinh cung nam trong DDR (vong 4, 2026-11-19): mo hinh 1 (VOC) vung 0x1000_0000, mo hinh 2 (COCO)
 * vung NVDLA2_REGION 0x0C00_0000 (config.h). Mo hinh 2 tuy chon: the SD thu muc nvdla2/ (che do 0) hoac
 * nhung ELF khi build co src/nvdla2_regprog.bin + src/nvdla2_dram.bin (che do 1, macro NVDLA_MO_HINH2). */
#define MODEL_MAX 2
extern nvdla_model_t g_models[MODEL_MAX];
extern int g_model_ok[MODEL_MAX];
int model_load_all(void);                     /* mo hinh 1 bat buoc (tra ve <0 neu loi), mo hinh 2 neu co */
int model_select(int i);                      /* g_model = g_models[i] + yolo_set_params; 0 = OK (NVDLA phai dang nghi) */

/* Kiem + giai ma regprog.bin trong bo nho (len byte) -> g_model. cmd tro thang vao buf (buf phai con song).
 * Tra ve 0 = OK; <0 = loi (da in ly do qua UART). */
int model_parse_regprog(const uint8_t *buf, uint32_t len);

/* Nap mo hinh theo NVDLA_NGUON (the SD / nhung / DDR). Tra ve 0 = OK. */
int model_load(void);

/* Chep lai input mau vao NVDLA_IN (de tu kiem lai sau khi HDMI da ghi de). 0 = OK, <0 = khong co. */
int model_reload_test_input(void);

uint32_t crc32_buf(const volatile uint8_t *p, uint32_t n);

#endif
