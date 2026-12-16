/* sd_io.c - xem sd_io.h. Can BSP co thu vien xilffs (use_lfn = 1 de doc ten dai nhu test_input.bin). */
#include <string.h>
#include <stdio.h>

#include "sd_io.h"
#include "ff.h"
#include "xil_printf.h"

static FATFS fs;
static int mounted;
static uint8_t row_buf[1920 * 3 + 4] __attribute__((aligned(64)));

int sd_mount(void)
{
	FRESULT r;
	if (mounted)
		return 0;
	r = f_mount(&fs, "0:/", 1);
	if (r != FR_OK) {
		xil_printf("LOI the SD: f_mount = %d (khong co the / khong phai FAT32?)\r\n", r);
		return -100 - r;
	}
	mounted = 1;
	return 0;
}

int sd_read_file(const char *path, void *dst, uint32_t max, uint32_t *n)
{
	FIL f;
	UINT got = 0;
	FRESULT r;
	FSIZE_t sz;

	*n = 0;
	if (sd_mount())
		return -100;
	r = f_open(&f, path, FA_READ);
	if (r != FR_OK) {
		xil_printf("LOI the SD: khong mo duoc %s (f_open = %d)\r\n", path, r);
		return -200 - r;
	}
	sz = f_size(&f);
	if (sz > max) {
		xil_printf("LOI the SD: %s %u byte, toi da %u\r\n", path, (unsigned)sz, max);
		f_close(&f);
		return -300;
	}
	r = f_read(&f, dst, (UINT)sz, &got);
	f_close(&f);
	if (r != FR_OK || got != sz) {
		xil_printf("LOI the SD: doc %s duoc %u/%u byte (f_read = %d)\r\n", path, (unsigned)got, (unsigned)sz, r);
		return -400 - r;
	}
	*n = got;
	return 0;
}

static void put16(uint8_t *p, uint32_t v) { p[0] = v; p[1] = v >> 8; }
static void put32(uint8_t *p, uint32_t v) { put16(p, v); put16(p + 2, v >> 16); }

int sd_save_bmp(const uint8_t *frame, int w, int h, int stride, int off_r, int off_g, int off_b, char *name)
{
	static unsigned idx;
	uint32_t rowb = ((uint32_t)w * 3u + 3u) & ~3u;
	uint8_t hd[54] = {'B', 'M'};
	FIL f;
	UINT bw;
	FRESULT r;

	if (sd_mount() || w > 1920)
		return -1;
	f_mkdir("nvdla/ketqua");
	for (;;) {                      /* ten moi chua co tren the */
		FILINFO fi;
		sprintf(name, "nvdla/ketqua/k%04u.bmp", idx++);
		if (f_stat(name, &fi) != FR_OK || idx > 9999)
			break;
	}
	r = f_open(&f, name, FA_WRITE | FA_CREATE_ALWAYS);
	if (r != FR_OK) {
		xil_printf("LOI ghi the: f_open %s = %d\r\n", name, r);
		return -2;
	}
	put32(hd + 2, 54u + rowb * (uint32_t)h);
	put32(hd + 10, 54);
	put32(hd + 14, 40);
	put32(hd + 18, (uint32_t)w);
	put32(hd + 22, (uint32_t)h);
	put16(hd + 26, 1);
	put16(hd + 28, 24);
	put32(hd + 34, rowb * (uint32_t)h);
	r = f_write(&f, hd, 54, &bw);
	for (int y = h - 1; y >= 0 && r == FR_OK; y--) {        /* BMP: dong duoi truoc, pixel B,G,R */
		const uint8_t *s = frame + (uint32_t)y * stride;
		memset(row_buf, 0, rowb);
		for (int x = 0; x < w; x++) {
			row_buf[3 * x + 0] = s[3 * x + off_b];
			row_buf[3 * x + 1] = s[3 * x + off_g];
			row_buf[3 * x + 2] = s[3 * x + off_r];
		}
		r = f_write(&f, row_buf, rowb, &bw);
	}
	f_close(&f);
	if (r != FR_OK) {
		xil_printf("LOI ghi the: f_write %s = %d (the day / khoa ghi?)\r\n", name, r);
		return -3;
	}
	return 0;
}

int sd_log(const char *line)
{
	FIL f;
	UINT bw;
	if (sd_mount())
		return -1;
	f_mkdir("nvdla/ketqua");
	if (f_open(&f, "nvdla/ketqua/log.txt", FA_WRITE | FA_OPEN_APPEND) != FR_OK)
		return -2;
	f_write(&f, line, strlen(line), &bw);
	f_write(&f, "\r\n", 2, &bw);
	f_close(&f);
	return 0;
}
