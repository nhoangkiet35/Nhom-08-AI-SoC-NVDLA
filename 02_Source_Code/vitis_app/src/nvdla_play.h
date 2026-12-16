/* nvdla_play.h - phat lai "chuong trinh thanh ghi" (trace firmware) tren NVDLA, khong can Linux/KMD. */
#ifndef NVDLA_PLAY_H
#define NVDLA_PLAY_H
#include <stdint.h>

/* Goi 1 lan luc khoi dong: flush + dat vung anh NVDLA (0x1000_0000, 32 MB) thanh noncache. */
void nvdla_init(void);

/* Chay ca mang 1 lan (input da nam tai NVDLA_IN_ADDR).
 * check_crc = 1: kiem CRC 15 lop voi golden (CHI dung voi anh mau person nhung san trong anh DDR).
 * Tra ve 0 = OK, <0 = loi/het gio, >0 = so lop sai CRC. */
int nvdla_run(int check_crc, uint32_t timeout_ms);

/* Chay tung buoc (de CPU lam viec khac trong luc NVDLA chay):
 * nvdla_begin() roi goi nvdla_poll() thua; poll tra ve 0 = dang chay, 1 = xong, 2 = xong nhung sai CRC, <0 = loi. */
void nvdla_begin(int check_crc, uint32_t timeout_ms);
int nvdla_poll(void);
int nvdla_busy(void);

uint32_t nvdla_crc32(const volatile uint8_t *p, uint32_t n);

#endif
