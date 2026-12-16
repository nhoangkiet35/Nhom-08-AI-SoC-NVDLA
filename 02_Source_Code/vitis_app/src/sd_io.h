/* sd_io.h - doc/ghi the SD (xilffs, FAT32) cho app NVDLA bare-metal. NVDLA 5 (tiep), 2026-11-17. */
#ifndef SD_IO_H
#define SD_IO_H
#include <stdint.h>

int sd_mount(void);                                       /* 0 = OK (goi nhieu lan khong sao) */
/* doc ca file vao dst (toi da max byte); *n = so byte. File lon hon max -> loi. 0 = OK. */
int sd_read_file(const char *path, void *dst, uint32_t max, uint32_t *n);
/* luu khung RGB 24 bit thanh nvdla/ketqua/kNNNN.bmp (+ ten tra ve trong name, >= 32 byte). 0 = OK. */
int sd_save_bmp(const uint8_t *frame, int w, int h, int stride, int off_r, int off_g, int off_b, char *name);
/* them 1 dong vao nvdla/ketqua/log.txt. 0 = OK. */
int sd_log(const char *line);

#endif
