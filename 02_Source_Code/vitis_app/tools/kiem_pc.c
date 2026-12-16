/* kiem_pc.c - kiem yolo.c tren PC (gcc x86): tien xu ly vs input.bin golden, giai ma expected.bin.
 * gcc -O2 -I../src kiem_pc.c ../src/yolo.c -lm -o kiem_pc && ./kiem_pc person.ppm input.bin expected.bin */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "yolo.h"
static unsigned char *rd(const char *p, long *n) { FILE *f = fopen(p, "rb"); if (!f) return 0; fseek(f, 0, 2); *n = ftell(f);
	fseek(f, 0, 0); unsigned char *b = malloc(*n); if (fread(b, 1, *n, f) != (size_t)*n) return 0; fclose(f); return b; }
int main(int c, char **v)
{
	long n, ni, no; int w, h, mx, hd = 0; unsigned char *ppm = rd(v[1], &n), *ref = rd(v[2], &ni), *out = rd(v[3], &no);
	sscanf((char *)ppm, "P6 %d %d %d%n", &w, &h, &mx, &hd); hd++;
	static unsigned char mine[409600]; yolo_det_t d[64];
	yolo_pack_input(ppm + hd, w, h, w * 3, 0, 1, 2, mine);
	long diff = 0; for (long i = 0; i < ni; i++) diff += mine[i] != ref[i];
	printf("anh %dx%d: tien xu ly C lech %ld/%ld byte -> %s\n", w, h, diff, ni, diff ? "KHAC" : "KHOP BIT");
	int k = yolo_decode(out, 0.3f, 0.45f, d, 64, NULL, 0);
	for (int i = 0; i < k; i++) printf("%-10s %.4f [%.4f %.4f %.4f %.4f]\n", yolo_voc_names[d[i].cls], d[i].prob, d[i].x0, d[i].y0, d[i].x1, d[i].y1);
	return 0;
}
