/* yolo.c - xem yolo.h. Khong dung malloc (bang he so + bo dem trung gian tinh). */
#include "yolo.h"

#include <math.h>
#include <string.h>

const char *const yolo_coco_names[80] = {
	"person",
	"bicycle",
	"car",
	"motorbike",
	"aeroplane",
	"bus",
	"train",
	"truck",
	"boat",
	"traffic light",
	"fire hydrant",
	"stop sign",
	"parking meter",
	"bench",
	"bird",
	"cat",
	"dog",
	"horse",
	"sheep",
	"cow",
	"elephant",
	"bear",
	"zebra",
	"giraffe",
	"backpack",
	"umbrella",
	"handbag",
	"tie",
	"suitcase",
	"frisbee",
	"skis",
	"snowboard",
	"sports ball",
	"kite",
	"baseball bat",
	"baseball glove",
	"skateboard",
	"surfboard",
	"tennis racket",
	"bottle",
	"wine glass",
	"cup",
	"fork",
	"knife",
	"spoon",
	"bowl",
	"banana",
	"apple",
	"sandwich",
	"orange",
	"broccoli",
	"carrot",
	"hot dog",
	"pizza",
	"donut",
	"cake",
	"chair",
	"sofa",
	"pottedplant",
	"bed",
	"diningtable",
	"toilet",
	"tvmonitor",
	"laptop",
	"mouse",
	"remote",
	"keyboard",
	"cell phone",
	"microwave",
	"oven",
	"toaster",
	"sink",
	"refrigerator",
	"book",
	"clock",
	"vase",
	"scissors",
	"teddy bear",
	"hair drier",
	"toothbrush",
};

const char *const yolo_voc_names[20] = {
	"aeroplane", "bicycle", "bird", "boat", "bottle", "bus", "car", "cat", "chair", "cow",
	"diningtable", "dog", "horse", "motorbike", "person", "pottedplant", "sheep", "sofa", "train", "tvmonitor"};

/* ---------------- resize kieu Pillow (Resample.c), so hoc 22 bit */
#define PREC 22
#define MAX_IN 1920
#define MAX_K  32
#define MAX_OUT 640

typedef struct {
	int in_size, out_size, ksize;
	int16_t xmin[MAX_IN], xmax[MAX_IN];
	int32_t kk[MAX_OUT * MAX_K];
} coeffs_t;

static coeffs_t ch, cv;                                   /* ngang (out IN_W), doc (out IN_H) */
static uint8_t tmp_h[MAX_IN * MAX_OUT * 3];              /* sau luot ngang: h x IN_W x RGB */

/* tham so mo hinh mac dinh (calib_320x160.json, region.json); che do the SD lay tu header regprog.bin */
const yolo_param_t yolo_default_params = {
	320, 160, 10, 5, 5, 20, 8, 14, 0.007874015748031496f, 0.2106380612831416f,
	{1.08f, 1.19f, 3.42f, 4.41f, 6.63f, 11.38f, 9.42f, 5.11f, 16.62f, 10.52f}};
static yolo_param_t P = {320, 160, 10, 5, 5, 20, 8, 14, 0.007874015748031496f, 0.2106380612831416f,
	{1.08f, 1.19f, 3.42f, 4.41f, 6.63f, 11.38f, 9.42f, 5.11f, 16.62f, 10.52f}};
#define IN_SCALE  P.in_scale
#define OUT_SCALE P.out_scale
#define GRID_W    P.grid_w
#define GRID_H    P.grid_h
#define NUM_A     P.num_a
#define NUM_C     P.num_c
#define ATOM      8
#define IN_W      P.in_w
#define IN_H      P.in_h
#define anchors   P.anchors

#define MAX_CAND  (YOLO_MAX_A * 64 * 64)
#define MAX_C     128

int yolo_set_params(const yolo_param_t *p)
{
	if (p->in_w < 1 || p->in_w > MAX_OUT || p->in_h < 1 || p->in_h > MAX_OUT || p->num_a < 1 || p->num_a > YOLO_MAX_A ||
	    p->num_c < 1 || p->num_c > MAX_C || p->grid_w * p->grid_h > 64 * 64 || p->atom != ATOM)
		return -1;
	P = *p;
	ch.in_size = cv.in_size = 0;          /* tinh lai bang he so */
	return 0;
}

static double bil(double x)
{
	if (x < 0.0)
		x = -x;
	return x < 1.0 ? 1.0 - x : 0.0;
}

static int precompute(coeffs_t *c, int in_size, int out_size)
{
	double scale = (double)in_size / out_size, fs = scale < 1.0 ? 1.0 : scale, support = fs;
	double k[MAX_K];
	if (c->in_size == in_size && c->out_size == out_size)
		return 0;
	c->ksize = (int)ceil(support) * 2 + 1;
	if (c->ksize > MAX_K || out_size > MAX_IN)
		return -1;
	for (int xx = 0; xx < out_size; xx++) {
		double center = (xx + 0.5) * scale, ww = 0.0, ss = 1.0 / fs;
		int xmin = (int)(center - support + 0.5), xmax;
		if (xmin < 0)
			xmin = 0;
		xmax = (int)(center + support + 0.5);
		if (xmax > in_size)
			xmax = in_size;
		xmax -= xmin;
		for (int x = 0; x < xmax; x++) {
			k[x] = bil((x + xmin - center + 0.5) * ss);
			ww += k[x];
		}
		for (int x = 0; x < c->ksize; x++) {
			double v = (x < xmax && ww != 0.0) ? k[x] / ww : 0.0;
			c->kk[xx * c->ksize + x] = (int32_t)(v < 0 ? trunc(v * (1 << PREC) - 0.5) : trunc(v * (1 << PREC) + 0.5));
		}
		c->xmin[xx] = (int16_t)xmin;
		c->xmax[xx] = (int16_t)xmax;
	}
	c->in_size = in_size;
	c->out_size = out_size;
	return 0;
}

/* So hoc 32 bit (he so bilinear >= 0, tong = 2^22 -> 255*2^22 + 2^21 < 2^31): ket qua giong het ban int64 cu. */
static inline uint8_t clip8(int32_t s)
{
	int32_t v = s >> PREC;
	return (uint8_t)(v < 0 ? 0 : (v > 255 ? 255 : v));
}

void (*yolo_row_hook)(void);                   /* goi sau moi dong (video_tick/nvdla_poll); NULL = khong */

void yolo_pack_input(const uint8_t *frame, int w, int h, int stride, int off_r, int off_g, int off_b,
		     volatile uint8_t *dst)
{
	const uint32_t ls = IN_W * ATOM;
	static int8_t qlut[256];
	static float qlut_scale;

	if (w > MAX_IN || h > MAX_IN || precompute(&ch, w, IN_W) || precompute(&cv, h, IN_H))
		return;
	if (qlut_scale != IN_SCALE) {          /* bang luong tu hoa: nhu numpy float32 (u8/255)/scale, lam tron chan */
		for (int u = 0; u < 256; u++) {
			float q = nearbyintf(((float)u / 255.0f) / IN_SCALE);
			q = q < -128.0f ? -128.0f : (q > 127.0f ? 127.0f : q);
			qlut[u] = (int8_t)q;
		}
		qlut_scale = IN_SCALE;
	}
	/* luot ngang (Pillow lam ngang truoc), 3 kenh cung luc */
	for (int y = 0; y < h; y++) {
		const uint8_t *row = frame + (uint32_t)y * stride;
		uint8_t *o = &tmp_h[(uint32_t)y * IN_W * 3];
		for (int xx = 0; xx < IN_W; xx++) {
			const int32_t *k = &ch.kk[xx * ch.ksize];
			const uint8_t *p = row + ch.xmin[xx] * 3;
			int xmax = ch.xmax[xx];
			int32_t s0 = 1 << (PREC - 1), s1 = s0, s2 = s0;
			for (int x = 0; x < xmax; x++, p += 3) {
				s0 += p[0] * k[x];
				s1 += p[1] * k[x];
				s2 += p[2] * k[x];
			}
			{
				uint8_t v[3] = {clip8(s0), clip8(s1), clip8(s2)};   /* theo byte trong DDR */
				o[xx * 3 + 0] = v[off_r];
				o[xx * 3 + 1] = v[off_g];
				o[xx * 3 + 2] = v[off_b];
			}
		}
		if (yolo_row_hook && (y & 7) == 7)
			yolo_row_hook();
	}
	/* luot doc + luong tu hoa + xep ncxhwx */
	for (int yy = 0; yy < IN_H; yy++) {
		const int32_t *k = &cv.kk[yy * cv.ksize];
		int ymin = cv.xmin[yy], ymax = cv.xmax[yy];
		volatile uint8_t *d = dst + (uint32_t)yy * ls;
		for (int x = 0; x < IN_W; x++) {
			const uint8_t *p = &tmp_h[((uint32_t)ymin * IN_W + x) * 3];
			int32_t s0 = 1 << (PREC - 1), s1 = s0, s2 = s0;
			for (int y = 0; y < ymax; y++, p += IN_W * 3) {
				s0 += p[0] * k[y];
				s1 += p[1] * k[y];
				s2 += p[2] * k[y];
			}
			d[x * ATOM + 0] = (uint8_t)qlut[clip8(s0)];
			d[x * ATOM + 1] = (uint8_t)qlut[clip8(s1)];
			d[x * ATOM + 2] = (uint8_t)qlut[clip8(s2)];
			for (int a = 3; a < ATOM; a++)
				d[x * ATOM + a] = 0;
		}
		if (yolo_row_hook)
			yolo_row_hook();
	}
}

/* ---------------- giai ma */
static inline float sigm(float v) { return 1.0f / (1.0f + expf(-v)); }

int yolo_decode(const volatile uint8_t *out, float thresh, float nms, yolo_det_t *det, int maxdet,
		const int *lop, int nlop)
{
	const uint32_t ls = GRID_W * ATOM, ss = ls * GRID_H;
	static yolo_det_t cand[MAX_CAND];
	int n = 0, nk = 0;
	float cls[MAX_C];

#define VAL(c, r, col) ((float)(int8_t)out[(uint32_t)((c) / ATOM) * ss + (uint32_t)(r) * ls + (uint32_t)(col) * ATOM + ((c) % ATOM)] * OUT_SCALE)
	for (int a = 0; a < NUM_A; a++) {
		int base = a * (5 + NUM_C);
		for (int r = 0; r < GRID_H; r++)
			for (int col = 0; col < GRID_W; col++) {
				float mx = -1e30f, sum = 0.0f, obj, pr;
				int best = 0;
				for (int k = 0; k < NUM_C; k++) {
					cls[k] = VAL(base + 5 + k, r, col);
					if (cls[k] > mx)
						mx = cls[k];
				}
				for (int k = 0; k < NUM_C; k++) {
					cls[k] = expf(cls[k] - mx);
					sum += cls[k];
				}
				for (int k = 1; k < NUM_C; k++)
					if (cls[k] > cls[best])
						best = k;
				obj = sigm(VAL(base + 4, r, col));
				/* vong 4: xet TUNG lop can hien (nhu darknet), khong chi lop cao nhat -> "dog" khong mat khi
				 * mo hinh cho "cat" nhinh hon. lop == NULL: moi lop (lop cao nhat cua o). */
				for (int li = 0; li < (lop ? nlop : 1); li++) {
					int kk = lop ? lop[li] : best;
					if (kk < 0 || kk >= NUM_C)
						continue;
					pr = obj * cls[kk] / sum;
					if (pr < thresh || n >= MAX_CAND)
						continue;
					float x = (col + sigm(VAL(base + 0, r, col))) / GRID_W;
					float y = (r + sigm(VAL(base + 1, r, col))) / GRID_H;
					float w = expf(VAL(base + 2, r, col)) * anchors[2 * a] / GRID_W;
					float h = expf(VAL(base + 3, r, col)) * anchors[2 * a + 1] / GRID_H;
					yolo_det_t d = {kk, pr, x - w / 2, y - h / 2, x + w / 2, y + h / 2};
					/* chen giu thu tu giam dan (on dinh nhu std::stable_sort) */
					int p = n;
					while (p > 0 && cand[p - 1].prob < pr) {
						cand[p] = cand[p - 1];
						p--;
					}
					cand[p] = d;
					n++;
				}
			}
	}
#undef VAL
	for (int i = 0; i < n && nk < maxdet; i++) {
		const yolo_det_t *b = &cand[i];
		int ok = 1;
		for (int j = 0; j < nk; j++) {
			const yolo_det_t *q = &det[j];
			float ix, iy, u;
			if (q->cls != b->cls)
				continue;
			ix = fmaxf(0.0f, fminf(b->x1, q->x1) - fmaxf(b->x0, q->x0));
			iy = fmaxf(0.0f, fminf(b->y1, q->y1) - fmaxf(b->y0, q->y0));
			u = (b->x1 - b->x0) * (b->y1 - b->y0) + (q->x1 - q->x0) * (q->y1 - q->y0) - ix * iy;
			{               /* vong 4: them luat "nam trong": giao / dien tich khung nho > 0,8 -> cung 1 vat */
				float aa = (b->x1 - b->x0) * (b->y1 - b->y0), ab = (q->x1 - q->x0) * (q->y1 - q->y0);
				float mn = aa < ab ? aa : ab;
				if (mn > 0 && ix * iy / mn > 0.8f) {
					ok = 0;
					break;
				}
			}
			if (u > 0 && ix * iy / u > nms) {
				ok = 0;
				break;
			}
		}
		if (ok)
			det[nk++] = *b;
	}
	return nk;
}

/* ---------------- ve */
static void px(uint8_t *f, int stride, int x, int y, const int *off, const uint8_t *col)
{
	uint8_t *p = f + (uint32_t)y * stride + (uint32_t)x * 3;
	p[off[0]] = col[0];
	p[off[1]] = col[1];
	p[off[2]] = col[2];
}

void yolo_draw_rect(uint8_t *frame, int w, int h, int stride, int x0, int y0, int x1, int y1,
		    int off_r, int off_g, int off_b, uint8_t r, uint8_t g, uint8_t b, int thick)
{
	const int off[3] = {off_r, off_g, off_b};
	const uint8_t col[3] = {r, g, b};
#define CL(v, m) ((v) < 0 ? 0 : ((v) > (m) ? (m) : (v)))
	x0 = CL(x0, w - 1); x1 = CL(x1, w - 1); y0 = CL(y0, h - 1); y1 = CL(y1, h - 1);
	for (int t = 0; t < thick; t++) {
		int ya = CL(y0 + t, h - 1), yb = CL(y1 - t, 0 + (h - 1)), xa = CL(x0 + t, w - 1), xb = CL(x1 - t, w - 1);
		if (yb < 0)
			yb = 0;
		for (int x = x0; x <= x1; x++) {
			px(frame, stride, x, ya, off, col);
			px(frame, stride, x, yb, off, col);
		}
		for (int y = y0; y <= y1; y++) {
			px(frame, stride, xa, y, off, col);
			px(frame, stride, xb, y, off, col);
		}
	}
#undef CL
}
