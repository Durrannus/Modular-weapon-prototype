/* THE LAND HELPER (version 142): the slow half of the land's painter, in C.
 *
 * Darren, 22 December 2026: "the loading seemed off also in general, when i walk around was still waiting on things
 * loading like last time". One 16 x 16 tile piece of land took the painter about half a second (up to a second in the
 * snow) in GDScript, because it works out every one of 640 x 640 pixels by itself. This file does the same sums,
 * step for step, about twenty times as fast.
 *
 * It is a copy of scripts/highlands/painted_land.gd `_land` (steps 1 to 6 of `paint`), of its `_put`, of
 * scripts/highlands/land_painter.gd `_light`, and of scripts/highlands/granite_paint.gd `_stone`. The GDScript is still there and is used when this helper's file is
 * missing; tests/highlands_helper.gd paints the same chunks both ways and every byte must be the same. So: CHANGE
 * BOTH OR NEITHER, then run build.sh here, which also writes this file's fingerprint into
 * scripts/highlands/land_helper.gd (a helper of another version is never used).
 *
 * How it is called: ClassDB.class_call_static("AldervastLand", "land", [job]) with one Array of packed arrays, read
 * and written in place. No state is kept, so any number of painting threads may call it at once.
 */
#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "gdextension_interface.h"

#ifndef LAND_ID
#define LAND_ID 0
#endif

#if defined(_WIN32)
#define EXPORT __declspec(dllexport)
#else
#define EXPORT __attribute__((visibility("default")))
#endif

/* The painter's own numbers (painted_land.gd). */
enum {
	T = 40, CH = 16, PX = CH * T, PL = 80, PB = 140, RW = PX + PL * 2, RH = PX + PL + PB, TPL = 4, TPB = 6,
	TW = CH + TPL * 2, TH = CH + TPL + TPB, RTW = RW / T, RTH = (RH + T - 1) / T, FACE_H = 64, RTOP = 62, LIP = 8,
	SIDE_IN = 5, SIDE_WOB = 8, SIDE_MOST = 12, SIDE_BACK = 4, SIDE_THIN = 28,
	FOOT = 12, SHADE = 7, ORE_UP = 110, TOP_A = 254, RIM_D = 40, RIM_A = 253, TOP_LOW = 200, FACE_MOST = 120,
	N = RW * RH, NT = TW * TH, PO = PL / T
};
static const int BLACK[3] = { 7, 6, 9 };

static inline int64_t mini(int64_t a, int64_t b) { return a < b ? a : b; }
static inline int64_t maxi(int64_t a, int64_t b) { return a > b ? a : b; }
static inline int64_t clampi(int64_t v, int64_t lo, int64_t hi) { return v < lo ? lo : (v > hi ? hi : v); }
static inline double minf(double a, double b) { return a < b ? a : b; }
static inline double maxf(double a, double b) { return a > b ? a : b; }
static inline double clampf(double v, double lo, double hi) { return v < lo ? lo : (v > hi ? hi : v); }
static inline double lerpf(double a, double b, double w) { return a + (b - a) * w; }
static inline int64_t roundi(double v) { return (int64_t)round(v); }
static inline int64_t posmod(int64_t a, int64_t b) { int64_t v = a % b; return ((v < 0 && b > 0) || (v > 0 && b < 0)) ? v + b : v; }
static inline int64_t floordiv(int64_t a, int64_t b) { return (int64_t)floor((double)a / (double)b); }

static inline int64_t hsh(int64_t a, int64_t b, int64_t c) {
	int64_t h = (int64_t)((uint64_t)a * 73856093u) ^ (int64_t)((uint64_t)b * 19349663u) ^ (int64_t)((uint64_t)c * 83492791u);
	h = (int64_t)((uint64_t)(h ^ (h >> 13)) * 1274126177u);
	return (h ^ (h >> 16)) & 0x7fffffff;
}

/* ---- Godot's side ------------------------------------------------------------------------------------------- */

static GDExtensionClassLibraryPtr library;
static GDExtensionInterfaceArrayOperatorIndexConst array_at;
static GDExtensionInterfacePackedByteArrayOperatorIndex bytes_w;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst bytes_r;
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst floats_r;
static GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst doubles_r;
static GDExtensionInterfacePackedInt64ArrayOperatorIndexConst ints_r;
static GDExtensionInterfaceVariantGetType type_of;
static GDExtensionVariantGetInternalPtrFunc in_array, in_bytes, in_floats, in_doubles, in_ints;
static GDExtensionVariantFromTypeConstructorFunc int_variant;

/* One packed array of a job. A wrong kind in a place gives NULL (and the caller gives up: the GDScript paints then). */
static const uint8_t *rd(const void *job, int i) {
	GDExtensionVariantPtr v = array_at(job, i);
	return type_of(v) == GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY ? bytes_r(in_bytes(v), 0) : NULL;
}
static uint8_t *wr(const void *job, int i) {
	GDExtensionVariantPtr v = array_at(job, i);
	return type_of(v) == GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY ? bytes_w(in_bytes(v), 0) : NULL;
}
static const float *fl(const void *job, int i) {
	GDExtensionVariantPtr v = array_at(job, i);
	return type_of(v) == GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY ? floats_r(in_floats(v), 0) : NULL;
}
static const double *db(const void *job, int i) {
	GDExtensionVariantPtr v = array_at(job, i);
	return type_of(v) == GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY ? doubles_r(in_doubles(v), 0) : NULL;
}
static const int64_t *in(const void *job, int i) {
	GDExtensionVariantPtr v = array_at(job, i);
	return type_of(v) == GDEXTENSION_VARIANT_TYPE_PACKED_INT64_ARRAY ? ints_r(in_ints(v), 0) : NULL;
}

/* ---- The painter -------------------------------------------------------------------------------------------- */

static void blur(const uint8_t *mask, const float *w, int gi, int gj, float *out, float *hx) {
	for (int b = 0; b < 5; b++) {
		int row = (gj + b - 2) * TW + gi - 2;
		double m0 = mask[row], m1 = mask[row + 1], m2 = mask[row + 2], m3 = mask[row + 3], m4 = mask[row + 4];
		for (int u = 0; u < T; u++) {
			const float *o = w + u * 5;
			hx[b * T + u] = (float)(m0 * (double)o[0] + m1 * (double)o[1] + m2 * (double)o[2] + m3 * (double)o[3] + m4 * (double)o[4]);
		}
	}
	for (int v = 0; v < T; v++) {
		const float *o = w + v * 5;
		double w0 = o[0], w1 = o[1], w2 = o[2], w3 = o[3], w4 = o[4];
		for (int u = 0; u < T; u++)
			out[v * T + u] = (float)((double)hx[u] * w0 + (double)hx[T + u] * w1 + (double)hx[2 * T + u] * w2 + (double)hx[3 * T + u] * w3 + (double)hx[4 * T + u] * w4);
	}
}

static int around(const uint8_t *mask, int gi, int gj) {
	int n = 0;
	for (int b = -2; b <= 2; b++) {
		int row = (gj + b) * TW + gi;
		for (int a = -2; a <= 2; a++)
			n += mask[row + a];
	}
	return n;
}

/* 3b. A face's side against rock, uneven (painted_land.gd `_uneven_sides`). */
static void uneven_sides(int32_t (*ends)[4], int n, const uint8_t *O, uint8_t *F, uint8_t *D, uint8_t *SDA, const uint8_t *TDA, const uint8_t *nC, int64_t ox, int64_t oy) {
	for (int e = 0; e < n; e++) {
		int from = ends[e][0], step = ends[e][1], wide = ends[e][2];
		int64_t wx = ox - PL + from % RW, wy = oy - PL + from / RW;
		int64_t ni = (((wy & 511) << 9) | (wx & 511)) * 3 + 1;
		int cut = (int)maxi(SIDE_THIN - wide, 0) / ends[e][3] + (int)clampi(SIDE_IN + ((int)nC[ni] - 128) * SIDE_WOB / 128, 0, SIDE_MOST);
		cut += (int)(hsh(wx, wy >> 2, 167) & 3);
		cut = (int)mini(mini(cut, wide), maxi(TDA[from] - LIP, 0));
		int room = 0, x = from % RW - step;
		while (room < cut + SIDE_BACK && x >= 0 && x < RW && O[from - (room + 1) * step] == 0) {
			room++;
			x -= step;
		}
		cut = (int)mini(cut, maxi(room - SIDE_BACK, 0));
		for (int k = 0; k < mini(cut + LIP, wide); k++) {
			int q = from + k * step;
			if (F[q] == 1 && k < cut) {
				F[q] = 2;
				D[q] = 1;
			} else if (F[q] == 1)
				SDA[q] = (uint8_t)mini(SDA[q], k - cut);
		}
	}
}

static int rim_lit(const uint8_t *O, const uint8_t *F, int i) {
	if (F[i - 1] == 0 && F[i + 1] == 0 && F[i - 2] == 0 && F[i + 2] == 0)
		return 1;
	if (F[i + RW] == 1 || F[i + 2 * RW] == 1)
		return 1;
	for (int dy = -2; dy <= 2; dy++) {
		int n = 2 - abs(dy);
		for (int dx = -n; dx <= n; dx++)
			if (O[i + dy * RW + dx] == 1)
				return 1;
	}
	return 0;
}

/* Everything one chunk needs while it is worked out: too much for a thread's stack. */
typedef struct {
	uint8_t RK[NT], NR[NT], MY[NT], MF[NT], MO[NT], MS[NT], MC[NT], MT[NT], MW[NT];
	uint8_t CA[RTW * RTH], TC[RTW * RTH];
	float buf[T * T], bufs[T * T], other[T * T], scree[T * T], hx[T * 5];
	int32_t RUN[N], UPA[N], FOOTA[N];
	uint8_t F[N], TDA[N], SDA[N], D[N], G[N];
	int32_t ends[RH * (RW / 14 + 1) * 2][4];
	float FC[N], FT[N], WA[N];
} Work;

/* The job's places (land_helper.gd `_job` lays them out in this order). */
enum { J_INTS, J_NUMS, J_KG, J_DP, J_NA, J_NB, J_NC, J_GRASS_A, J_GRASS_B, J_GRASS_C, J_EARTH, J_FLOOR, J_FACE, J_FOOT,
	J_TOP_G, J_TOP_C, J_TOP_T, J_GREY_L, J_ORE0, J_ORE1, J_WATER,
	J_SNOW, J_TOP_S, J_BAY, J_KK, J_W15, J_W20, J_W12, J_W10, J_W8, J_TUFT, J_WEAR, J_SLUSH, J_OUT, J_FL, J_SN, J_O, J_FY0, J_GLOW, J_ALL };
/* The whole numbers, and the others. */
enum { I_OX, I_OY, I_X0, I_SNOWY, I_POND, I_BLACK_LAID, I_WATER, I_ROCK, I_TIN, I_COPPER, I_PATH, I_YARD, I_FLOOR, I_SCREE, I_ALL };
/* After them: how many boxes base building lays (build_paint.gd `squares`), then x, y, w, h and 1 open or 0 rock each. */
enum { A_OPEN, A_HVAR, A_ORE, A_FLOOR, A_RAG, A_SCREE, A_WOB, A_REACH, A_DITHER, A_WORN, A_WATER_WOB,
	A_WAY_T, A_WAY_K, A_WAY_LO, A_WAY_LO2, A_WAY_MID, A_WAY_FROM, A_WAY_RUT,
	A_SNOW_LO, A_SNOW_MID, A_SNOW_FROM, A_ALL };

/* The worn way (painted_land.gd `_way`), one tile of it. */
static void way(const float *f_, const uint8_t *O, uint8_t *FL, const uint8_t *SN, uint8_t *out, int64_t ox, int64_t oy, int tx, int ty,
		const uint8_t *earth, const uint8_t *tuft, const uint8_t *wear, const uint8_t *slush, const float *bay, const double *A) {
	static const double TONE[9] = { 1.0, 0.80, 0.88, 0.96, 1.04, 1.11, 1.17, 1.22, 1.22 };
	const double t = A[A_WAY_T], k = A[A_WAY_K], a_lo = A[A_WAY_LO], a_lo2 = A[A_WAY_LO2], a_mid = A[A_WAY_MID], a_from = A[A_WAY_FROM];
	const int ruts = A[A_WAY_RUT] > 0.5;
	const double s_lo = A[A_SNOW_LO], s_mid = A[A_SNOW_MID], s_from = A[A_SNOW_FROM];
	for (int v = 0; v < T; v++) {
		int y = ty * T + v;
		int64_t wy = oy + y;
		int ri = (y + PL) * RW + PL + tx * T;
		for (int u = 0; u < T; u++) {
			double f = f_[v * T + u];
			if (f < 0.01 || O[ri + u] == 0)
				continue;
			int x = tx * T + u;
			int64_t wx = ox + x;
			int64_t q3 = (((wy & 511) << 9) | (wx & 511)) * 4;
			double lo = ((double)wear[q3] + (double)wear[(((((wy * 5) >> 3) + 97) & 511) << 9 | ((((wx * 5) >> 3) + 31) & 511)) * 4]) / 510.0;
			double lo2 = (double)wear[q3 + 1] / 255.0;
			double g = minf(1.0, f * 2.2);
			int i = y * PX + x;
			const int in_snow = SN && SN[i] == 1;
			double base = f * 1.18 + (lo - 0.5) * (in_snow ? s_lo : a_lo) * g;
			double mid = 0.0;
			if (f > 0.80)
				mid = clampf((f - 0.80) / 0.12, 0.0, 1.0) * clampf((lo2 - (in_snow ? s_from : a_from)) * 6.0, 0.0, 1.0) * (in_snow ? s_mid : a_mid);
			uint8_t *o = out + i * 4;
			double b = bay[((wy & 3) << 2) | (wx & 3)];
			if (in_snow) {
				double ws = base + (lo2 - 0.5) * 0.14 * g - mid * 0.45;
				double l = (double)slush[q3 + 3] / 255.0 - 0.5;
				double up = (double)slush[((((wy - 1) & 511) << 9) | (wx & 511)) * 4 + 3] / 255.0 - 0.5;
				if (ws > 0.80 + l * 0.44) {
					double m = ws > 0.80 + up * 0.44 ? 1.0 : 0.8;
					FL[i] = 1;
					o[0] = (uint8_t)(int64_t)(((double)earth[q3] * 0.66 + 14.0) * m);
					o[1] = (uint8_t)(int64_t)(((double)earth[q3 + 1] * 0.71 + 15.0) * m);
					o[2] = (uint8_t)(int64_t)(((double)earth[q3 + 2] * 0.80 + 17.0) * m);
				} else if (ws > 0.44 + l * 0.52) {
					double m = ws > 0.44 + up * 0.52 ? 1.0 : 0.9;
					FL[i] = 1;
					o[0] = (uint8_t)(int64_t)(((double)slush[q3] * 0.62 + (double)o[0] * 0.334) * m);
					o[1] = (uint8_t)(int64_t)(((double)slush[q3 + 1] * 0.62 + (double)o[1] * 0.342) * m);
					o[2] = (uint8_t)(int64_t)(((double)slush[q3 + 2] * 0.62 + (double)o[2] * 0.353) * m);
				} else {
					double n = floor(clampf((ws - 0.12) / 0.4, 0.0, 1.0) * 4.0 + b) / 4.0;
					o[0] = (uint8_t)(int64_t)((double)o[0] * (1.0 - 0.17 * n));
					o[1] = (uint8_t)(int64_t)((double)o[1] * (1.0 - 0.14 * n));
					o[2] = (uint8_t)(int64_t)((double)o[2] * (1.0 - 0.09 * n));
				}
				continue;
			}
			double w = base + (lo2 - 0.5) * a_lo2 * g - mid;
			if (w <= 0.05)
				continue;
			double p = (double)tuft[q3 + 3] / 255.0;
			if (w > t + (p - 0.5) * k) {
				double m = w > t + ((double)wear[q3 + 2] / 255.0 - 0.5) * k ? 1.0 : 0.74;
				FL[i] = 1;
				if (ruts && f > 0.62 && f < 0.95 && lo > 0.46 + 0.16 * p) {
					double r = (f - 0.80 + (lo2 - 0.5) * 0.06) / minf(0.045, (lo - 0.46) * 0.28);
					if (r > -1.0 && r < 1.0)
						m *= r > 0.1 ? 0.76 : 0.86;
					else if (r <= -1.0 && r > -1.7)
						m *= 1.08;
				}
				for (int c = 0; c < 3; c++) {
					int64_t e = (int64_t)((double)earth[q3 + c] * m);
					o[c] = (uint8_t)(e < 255 ? e : 255);
				}
				continue;
			}
			double n = floor(clampf((w - 0.02) / (t + 0.10), 0.0, 1.0) * 5.0 + b) / 5.0 * 0.5;
			double m = 1.0 - 0.1 * n;
			if (tuft[q3] > 0 && (w - t + 0.95 * k) / (0.45 * k) > b)
				m *= TONE[tuft[q3] / 30];
			static const double WORN_TO[3] = { 124.0, 115.0, 76.0 };
			for (int c = 0; c < 3; c++) {
				int64_t e = (int64_t)(((double)o[c] * (1.0 - n) + WORN_TO[c] * n) * m);
				o[c] = (uint8_t)(e < 255 ? e : 255);
			}
		}
	}
}

/* The ore of the tile a face hangs from (painted_land.gd `_ore_of`). */
static int ore_of(const uint8_t *KG, const uint8_t *RK, const int64_t *I, int ftp, int rx) {
	int gj = (ftp - 1) / T + TPL - PO, gi = rx / T + TPL - PO;
	if (RK[gj * TW + gi] == 0) {
		int side = rx % T < T / 2 ? -1 : 1;
		if (RK[(gj - 1) * TW + gi] == 1)
			gj--;
		else if (RK[gj * TW + gi + side] == 1)
			gi += side;
		else if (RK[(gj - 1) * TW + gi + side] == 1) {
			gj--;
			gi += side;
		}
	}
	int kind = KG[gj * TW + gi];
	return kind == I[I_COPPER] || kind == I[I_TIN] ? kind : 0;
}

static int64_t land(const void *job) {
	const int64_t *I = in(job, J_INTS);
	const double *A = db(job, J_NUMS);
	const uint8_t *KG = rd(job, J_KG), *nA = rd(job, J_NA), *nB = rd(job, J_NB), *nC = rd(job, J_NC);
	const uint8_t *grass[3] = { rd(job, J_GRASS_A), rd(job, J_GRASS_B), rd(job, J_GRASS_C) };
	const uint8_t *earth = rd(job, J_EARTH), *floor_ = rd(job, J_FLOOR), *fc = rd(job, J_FACE), *foot = rd(job, J_FOOT);
	const uint8_t *top_g = rd(job, J_TOP_G), *top_c = rd(job, J_TOP_C), *top_t = rd(job, J_TOP_T), *gl = rd(job, J_GREY_L);
	const uint8_t *ore_face[2] = { rd(job, J_ORE0), rd(job, J_ORE1) };
	const uint8_t *tuft = rd(job, J_TUFT), *wear = rd(job, J_WEAR), *slush = rd(job, J_SLUSH);
	const float *bay = fl(job, J_BAY), *KK = fl(job, J_KK);
	const float *w15 = fl(job, J_W15), *w20 = fl(job, J_W20), *w12 = fl(job, J_W12), *w10 = fl(job, J_W10), *w8 = fl(job, J_W8);
	uint8_t *out = wr(job, J_OUT), *FL = wr(job, J_FL), *O = wr(job, J_O), *FY0 = wr(job, J_FY0), *GLOW = wr(job, J_GLOW);
	if (!I || !A || !KG || !nA || !nB || !nC || !earth || !floor_ || !fc || !foot || !top_g || !top_c || !top_t || !gl || !bay || !KK ||
			!w15 || !w20 || !tuft || !wear || !slush || !w12 || !w10 || !w8 || !out || !FL || !O || !FY0 || !GLOW)
		return -1;
	for (int i = 0; i < 4; i++)
		if ((i < 2 && !ore_face[i]) || (i < 3 && !grass[i]))
			return -1;
	const int64_t ox = I[I_OX], oy = I[I_OY];
	const int snowy = (int)I[I_SNOWY], pond = (int)I[I_POND], black_laid = (int)I[I_BLACK_LAID];
	const float *DP = NULL;
	const uint8_t *snow = NULL, *top_s = top_g, *water = NULL;
	uint8_t *SN = NULL;
	if (snowy) {
		DP = fl(job, J_DP);
		snow = rd(job, J_SNOW);
		top_s = rd(job, J_TOP_S);
		SN = wr(job, J_SN);
		if (!DP || !snow || !top_s || !SN)
			return -1;
	}
	if (pond) {
		water = rd(job, J_WATER);
		if (!water)
			return -1;
	}
	Work *W = (Work *)calloc(1, sizeof(Work));
	if (!W)
		return -1;
	uint8_t *RK = W->RK, *CA = W->CA, *TC = W->TC, *F = W->F, *TDA = W->TDA, *SDA = W->SDA, *D = W->D, *G = W->G;
	int32_t *RUN = W->RUN, *UPA = W->UPA, *FOOTA = W->FOOTA;
	float *buf = W->buf, *hx = W->hx;
	int n_ore = 0, n_water = 0;
	for (int g = 0; g < NT; g++) {
		int k = KG[g];
		int r = k == I[I_ROCK] || k == I[I_TIN] || k == I[I_COPPER];
		RK[g] = r;
		W->NR[g] = !r;
		W->MY[g] = k == I[I_YARD] || k == I[I_PATH];     /* (the ways and the yard are one worn ground) */
		W->MF[g] = k == I[I_FLOOR];
		W->MO[g] = !r && k != I[I_FLOOR];
		W->MS[g] = k == I[I_SCREE];
		W->MC[g] = k == I[I_COPPER];
		W->MT[g] = k == I[I_TIN];
		if (k == I[I_WATER]) {
			W->MW[g] = 1;
			n_water++;
		}
		if (k == I[I_COPPER] || k == I[I_TIN])
			n_ore++;
	}
	/* 1. Open ground or rock, the edges chipped off the tile grid. */
	for (int rty = 0; rty < RTH; rty++)
		for (int rtx = 0; rtx < RTW; rtx++) {
			int gi = rtx + TPL - PO, gj = rty + TPL - PO;
			int c = around(W->NR, gi, gj);
			CA[rty * RTW + rtx] = c;
			if (c == 0)
				continue;
			int py0 = rty * T, px0 = rtx * T, rows = (int)mini(T, RH - py0);
			if (c == 25) {
				for (int v = 0; v < rows; v++)
					memset(O + (py0 + v) * RW + px0, 1, T);
				continue;
			}
			blur(W->NR, w15, gi, gj, buf, hx);
			for (int v = 0; v < rows; v++) {
				int r = (py0 + v) * RW + px0;
				int64_t wy = (oy - PL + py0 + v) & 511;
				for (int u = 0; u < T; u++) {
					int64_t ni = ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3;
					if ((double)buf[v * T + u] + (double)((int)nA[ni] - 128) * A[A_OPEN] > 0.5)
						O[r + u] = 1;
				}
			}
		}
	for (int64_t n = 0; n < I[I_ALL]; n++) {
		const int64_t *b = I + I_ALL + 1 + n * 5;
		int64_t xa = maxi(b[0], 0), xb = mini(b[0] + b[2], RW), yb = mini(b[1] + b[3], RH);
		for (int64_t y = maxi(b[1], 0); y < yb && xa < xb; y++)
			memset(O + y * RW + xa, (int)b[4], (size_t)(xb - xa));
	}
	/* The tiles' classes: 1 open, 2 deep rock, 0 pixel by pixel. */
	int64_t up_most = FACE_H + roundi(128.0 * A[A_HVAR]);
	for (int rty = 0; rty < RTH; rty++)
		for (int rtx = 0; rtx < RTW; rtx++) {
			int c = CA[rty * RTW + rtx];
			if (c == 25)
				TC[rty * RTW + rtx] = 1;
			else if (c == 0 && up_most <= 2 * T) {
				int deep = 1;
				for (int b = (int)maxi(rty - 2, 0); b < mini(rty + 5, RTH) && deep; b++)
					for (int a = (int)maxi(rtx - 2, 0); a < mini(rtx + 3, RTW); a++)
						if (CA[b * RTW + a] > 0) {
							deep = 0;
							break;
						}
				if (deep)
					TC[rty * RTW + rtx] = 2;
			}
		}
	/* 2. Down each column, then up it. */
	memset(FY0, 255, N);
	for (int i = 0; i < N; i++)
		FOOTA[i] = -1;
	for (int x = 0; x < RW; x++) {
		int rtx = x / T, run = 0, f = -1, i = x;
		for (int rty = 0; rty < RTH; rty++) {
			int rows = (int)mini(T, RH - rty * T), tc = TC[rty * RTW + rtx];
			if (tc == 1) {
				run = 0;
				if (f == -2)
					f = rows - 1;
				else if (f >= 0)
					f = (int)mini(f + rows, 254);
				i += rows * RW;
				continue;
			}
			if (tc == 2) {
				run += rows;
				f = -2;
				i += rows * RW;
				continue;
			}
			for (int v = 0; v < rows; v++) {
				if (O[i] == 0) {
					run++;
					RUN[i] = run;
					f = -2;
				} else {
					run = 0;
					if (f == -2)
						f = 0;
					else if (f >= 0)
						f = (int)mini(f + 1, 254);
					if (f >= 0)
						FY0[i] = f;
				}
				i += RW;
			}
		}
		int up = 0, ft = -1;
		for (int rty = RTH - 1; rty >= 0; rty--) {
			int rows = (int)mini(T, RH - rty * T), tc = TC[rty * RTW + rtx];
			if (tc == 1) {
				up = 0;
				ft = rty * T;
				continue;
			}
			if (tc == 2) {
				if (ft >= 0)
					up += rows;
				continue;
			}
			i = (rty * T + rows - 1) * RW + x;
			for (int y = rty * T + rows - 1; y > rty * T - 1; y--) {
				if (O[i] == 1) {
					up = 0;
					ft = y;
				} else if (ft >= 0) {
					up++;
					UPA[i] = up;
					FOOTA[i] = ft;
					if (up <= up_most) {
						int64_t wx = (ox - PL + x) & 511, wy = (oy - PL + y) & 511;
						int64_t hv = roundi((double)((int)nA[((wy << 9) | wx) * 3 + 1] - 128) * A[A_HVAR]);
						int64_t hcol = mini(FACE_H + hv, RUN[(ft - 1) * RW + x] - 12);
						if (up <= hcol) {
							F[i] = 1;
							TDA[i] = (uint8_t)mini(hcol - up, 255);
						}
					}
				}
				i -= RW;
			}
		}
	}
	memset(SDA, 255, N);
	int n_ends = 0;
	for (int y = 0; y < RH; y++) {
		int r = y * RW, trow = (y / T) * RTW, x = 0;
		while (x < RW) {
			if (x % T == 0 && TC[trow + x / T] != 0) {
				x += T;
				continue;
			}
			if (F[r + x] == 0) {
				x++;
				continue;
			}
			int s = x;
			while (x < RW && F[r + x] == 1)
				x++;
			if (x - s < 14) {
				memset(F + r + s, 0, x - s);
				continue;
			}
			int on_l = s > 0 && O[r + s - 1] == 0, on_r = x < RW && O[r + x] == 0;
			for (int side = 0; side < 2; side++) {
				if (!(side == 0 ? on_l : on_r))
					continue;
				int32_t *e = W->ends[n_ends++];
				e[0] = side == 0 ? r + s : r + x - 1;
				e[1] = side == 0 ? 1 : -1;
				e[2] = x - s;
				e[3] = on_l && on_r ? 2 : 1;
				for (int sd = 0; sd < LIP; sd++) {
					int q = side == 0 ? s + sd : x - 1 - sd, td = TDA[r + q];
					if (td < LIP && (LIP - td) * (LIP - td) + (LIP - sd) * (LIP - sd) > LIP * LIP)
						F[r + q] = 0;
				}
			}
		}
	}
	/* 3. How far each rock pixel is from open ground or a face (D), and each face pixel from the ground (G). */
	memset(D, 255, N);
	memset(G, 255, N);
	for (int rty = 0; rty < RTH; rty++) {
		int rows = (int)mini(T, RH - rty * T);
		for (int rtx = 0; rtx < RTW; rtx++) {
			int tc = TC[rty * RTW + rtx];
			if (tc == 2)
				continue;
			int base = rty * T * RW + rtx * T;
			if (tc == 1) {
				int last = base + (rows - 1) * RW;
				memset(D + base, 0, T);
				memset(G + base, 0, T);
				memset(D + last, 0, T);
				memset(G + last, 0, T);
				for (int v = 0; v < rows; v++) {
					int r = base + v * RW;
					D[r] = 0;
					G[r] = 0;
					D[r + T - 1] = 0;
					G[r + T - 1] = 0;
				}
				continue;
			}
			for (int v = 0; v < rows; v++) {
				int r = base + v * RW;
				for (int u = 0; u < T; u++) {
					if (O[r + u] == 1) {
						D[r + u] = 0;
						G[r + u] = 0;
					} else if (F[r + u] == 1)
						D[r + u] = 0;
				}
			}
		}
	}
	for (int y = RH - 1; y >= 0; y--) {
		int r = y * RW, trow = (y / T) * RTW;
		for (int rtx = RTW - 1; rtx >= 0; rtx--) {
			if (TC[trow + rtx] != 0)
				continue;
			for (int x = rtx * T + T - 1; x > rtx * T - 1; x--) {
				int i = r + x, v = D[i];
				if (v == 0) {
					if (F[i] == 1) {
						int g = 255;
						if (x < RW - 1)
							g = (int)mini(g, G[i + 1] + 1);
						if (y < RH - 1)
							g = (int)mini(g, G[i + RW] + 1);
						G[i] = g;
					}
					continue;
				}
				if (x < RW - 1)
					v = (int)mini(v, D[i + 1] + 1);
				if (y < RH - 1)
					v = (int)mini(v, D[i + RW] + 1);
				D[i] = (uint8_t)mini(v, 255);
			}
		}
	}
	for (int y = 0; y < RH; y++) {
		int r = y * RW, trow = (y / T) * RTW;
		for (int rtx = 0; rtx < RTW; rtx++) {
			if (TC[trow + rtx] != 0)
				continue;
			for (int x = rtx * T; x < rtx * T + T; x++) {
				int i = r + x, v = D[i];
				if (v == 0) {
					if (F[i] == 1) {
						int g = G[i];
						if (x > 0)
							g = (int)mini(g, G[i - 1] + 1);
						if (y > 0)
							g = (int)mini(g, G[i - RW] + 1);
						G[i] = g;
					}
					continue;
				}
				if (x > 0)
					v = (int)mini(v, D[i - 1] + 1);
				if (y > 0)
					v = (int)mini(v, D[i - RW] + 1);
				D[i] = (uint8_t)mini(v, 255);
			}
		}
	}
	uneven_sides(W->ends, n_ends, O, F, D, SDA, TDA, nC, ox, oy);
	/* 4. Where the rock is copper or tin, for its top. */
	float *FC = W->FC, *FT = W->FT;
	if (n_ore > 0)
		for (int which = 0; which < 2; which++) {
			const uint8_t *mask = which == 0 ? W->MC : W->MT;
			float *fld = which == 0 ? FC : FT;
			for (int rty = 0; rty < RTH; rty++)
				for (int rtx = 0; rtx < RTW; rtx++) {
					int gi = rtx + TPL - PO, gj = rty + TPL - PO;
					if (around(mask, gi, gj) == 0)
						continue;
					blur(mask, w8, gi, gj, buf, hx);
					int py0 = rty * T, px0 = rtx * T;
					for (int v = 0; v < mini(T, RH - py0); v++) {
						int r = (py0 + v) * RW + px0;
						int64_t wy = (oy - PL + py0 + v) & 511;
						for (int u = 0; u < T; u++)
							if (O[r + u] == 0) {
								int64_t ni = ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3 + 2;
								fld[r + u] = (float)((double)buf[v * T + u] + (double)((int)nB[ni] - 128) * A[A_ORE]);
							}
					}
				}
		}
	/* 5. The ground: the grass paintings, each a 512 px cell of the world, and the black of the deep tiles. */
	int64_t c0x = (int64_t)floor((double)(ox + 100) / 512.0), c1x = (int64_t)floor((double)(ox + PX - 1 + 100) / 512.0);
	int64_t c0y = (int64_t)floor((double)(oy + 60) / 512.0), c1y = (int64_t)floor((double)(oy + PX - 1 + 60) / 512.0);
	for (int64_t gy = c0y; gy <= c1y; gy++)
		for (int64_t gx = c0x; gx <= c1x; gx++) {
			const uint8_t *g = grass[posmod(gx * 7 + gy * 13 + posmod(gx * gy, 5), 3)];
			int64_t ax = maxi(gx * 512 - 100, ox), bx = mini(gx * 512 - 100 + 512, ox + PX);
			int64_t ay = maxi(gy * 512 - 60, oy), by = mini(gy * 512 - 60 + 512, oy + PX);
			if (bx <= ax || by <= ay)
				continue;
			int64_t sx = posmod(ax + 100, 512), sy = posmod(ay + 60, 512);
			for (int64_t y = ay; y < by; y++)
				memcpy(out + ((y - oy) * PX + ax - ox) * 4, g + ((sy + y - ay) * 512 + sx) * 4, (size_t)(bx - ax) * 4);
		}
	if (black_laid) {
		/* (as Image.fill_rect lays Color8(BLACK, TOP_A)) */
		uint8_t ink[4];
		const int want[4] = { BLACK[0], BLACK[1], BLACK[2], TOP_A };
		for (int c = 0; c < 4; c++) {
			float v = (float)want[c] / 255.0f;
			ink[c] = (uint8_t)clampf((double)v * 255.0, 0, 255);
		}
		for (int cty = 0; cty < CH; cty++)
			for (int ctx = 0; ctx < CH; ctx++)
				if (TC[(cty + PO) * RTW + ctx + PO] == 2)
					for (int v = 0; v < T; v++) {
						uint8_t *o = out + ((cty * T + v) * PX + ctx * T) * 4;
						for (int u = 0; u < T; u++, o += 4)
							memcpy(o, ink, 4);
					}
	}
	if (snowy)
		for (int py = 0; py < PX; py++) {
			int j = py / T;
			double fy = ((double)(py % T) + 0.5) / T;
			int64_t wy = oy + py;
			for (int px = 0; px < PX; px++) {
				int k = j * (CH + 1) + px / T;
				double fx = ((double)(px % T) + 0.5) / T;
				double v = lerpf(lerpf(DP[k], DP[k + 1], fx), lerpf(DP[k + CH + 1], DP[k + CH + 2], fx), fy);
				if (v + (double)(hsh((ox + px) >> 1, wy >> 1, 41) & 63) * 0.0006 - 0.02 > 0.0) {
					SN[py * PX + px] = 1;
					int64_t s = ((((wy + 60) & 511) << 9) | ((ox + px + 100) & 511)) * 4;
					memcpy(out + (py * PX + px) * 4, snow + s, 3);
				}
			}
		}
	/* Paths and the yard, dug floor, scree. */
	float *bufs = W->bufs, *other = W->other, *scree = W->scree;
	for (int ty = 0; ty < CH; ty++)
		for (int tx = 0; tx < CH; tx++) {
			int gi = tx + TPL, gj = ty + TPL;
			int near_p = around(W->MY, gi, gj) > 0, near_f = around(W->MF, gi, gj) > 0, near_s = around(W->MS, gi, gj) > 0;
			if (!(near_p || near_f || near_s))
				continue;
			if (near_p) {
				blur(W->MY, w20, gi, gj, buf, hx);
				way(buf, O, FL, snowy ? SN : NULL, out, ox, oy, tx, ty, earth, tuft, wear, slush, bay, A);
			}
			if (near_f) {
				blur(W->MF, w10, gi, gj, bufs, hx);
				blur(W->MO, w10, gi, gj, other, hx);
			}
			if (near_s)
				blur(W->MS, w10, gi, gj, scree, hx);
			for (int v = 0; v < T; v++) {
				int y = ty * T + v;
				int64_t wy = oy + y;
				int ri = (y + PL) * RW + PL + tx * T;
				for (int u = 0; u < T; u++) {
					if (O[ri + u] == 0)
						continue;
					int x = tx * T + u;
					int64_t wx = ox + x;
					double b = bay[((wy & 3) << 2) | (wx & 3)];
					int64_t ni = (((wy & 511) << 9) | (wx & 511)) * 3;
					uint8_t *o = out + (y * PX + x) * 4;
					const uint8_t *e = earth + ((((wy + 211) & 511) << 9) | ((wx + 37) & 511)) * 4;
					int sn = snowy && SN[y * PX + x] == 1;
					int path = 0, flr = 0;
					if (near_p)
						path = FL[y * PX + x] == 1;
					if (near_f) {
						double ot = other[v * T + u];
						double by = clampf(minf(ot, bufs[v * T + u]) * 4.0, 0.0, 1.0);
						double fv = (double)bufs[v * T + u] + (double)((int)nB[ni] - 128) * A[A_FLOOR] * (1.0 - by) + (double)((int)nA[ni + 2] - 128) * A[A_RAG] * by + (b - 0.5) * lerpf(0.06, A[A_DITHER], by) - ot;
						if (fv > 0.0) {
							flr = 1;
							FL[y * PX + x] = 2;
							memcpy(o, floor_ + (e - earth), 3);
						} else if (fv > -A[A_WORN] && b < 0.5 && !path && !sn)
							for (int c = 0; c < 3; c++)
								o[c] = (uint8_t)(int64_t)(o[c] * 0.9);
					}
					if (near_s && !flr && !path && b < 0.6 && !sn && (double)scree[v * T + u] + (double)((int)nB[ni + 1] - 128) * A[A_SCREE] > 0.5)
						for (int c = 0; c < 3; c++)
							o[c] = (uint8_t)(int64_t)(o[c] * 0.88);
				}
			}
		}
	/* 5b. The pond. */
	if (pond && n_water > 0) {
		float *WA = W->WA;
		for (int rty = 0; rty < RTH; rty++)
			for (int rtx = 0; rtx < RTW; rtx++) {
				int gi = rtx + TPL - PO, gj = rty + TPL - PO;
				if (around(W->MW, gi, gj) == 0)
					continue;
				blur(W->MW, w12, gi, gj, buf, hx);
				int py0 = rty * T, px0 = rtx * T;
				for (int v = 0; v < mini(T, RH - py0); v++) {
					int r = (py0 + v) * RW + px0;
					int64_t wy = (oy - PL + py0 + v) & 511;
					for (int u = 0; u < T; u++) {
						int64_t ni = ((wy << 9) | ((ox - PL + px0 + u) & 511)) * 3;
						WA[r + u] = (float)((double)buf[v * T + u] + (double)((int)nA[ni] - 128) / 127.0 * A[A_WATER_WOB] + (double)((int)nB[ni + 1] - 128) / 127.0 * 0.05);
					}
				}
			}
		for (int y = 0; y < PX; y++) {
			int64_t wy = oy + y;
			for (int x = 0; x < PX; x++) {
				int i = (y + PL) * RW + x + PL;
				double a = WA[i];
				if (a <= 0.36 || O[i] == 0)
					continue;
				int64_t wx = ox + x;
				double b = bay[((wy & 3) << 2) | (wx & 3)];
				uint8_t *o = out + (y * PX + x) * 4;
				int64_t e = ((((wy + 211) & 511) << 9) | ((wx + 37) & 511)) * 4;
				if (a > 0.5) {
					FL[y * PX + x] = 3;
					int cr = water[e], cg = water[e + 1], cb = water[e + 2];
					if (a < 0.525) {
						cr += 44;
						cg += 58;
						cb += 48;
					} else if (a < 0.57 + (b - 0.5) * 0.05) {
						cr += 20;
						cg += 30;
						cb += 26;
					}
					double k = (double)WA[i - 4 * RW] <= 0.5 ? 0.62 : 1.0;
					o[0] = (uint8_t)mini((int64_t)((double)cr * k), 255);
					o[1] = (uint8_t)mini((int64_t)((double)cg * k), 255);
					o[2] = (uint8_t)mini((int64_t)((double)cb * k), 255);
				} else if (a > 0.41) {
					if (FL[y * PX + x] == 0)
						for (int c = 0; c < 3; c++)
							o[c] = (uint8_t)(int64_t)((double)earth[e + c] * 0.6);
				} else if (b < 0.5)
					for (int c = 0; c < 3; c++)
						o[c] = (uint8_t)(int64_t)(o[c] * 0.86);
			}
		}
	}
	/* 6. The rock over the ground. */
	int64_t glowing = 0;
	for (int y = 0; y < PX; y++) {
		int ry = y + PL, trow = (ry / T) * RTW + PO;
		int64_t wy = oy + y;
		for (int ctx = 0; ctx < CH; ctx++) {
			int tc = TC[trow + ctx];
			if (tc == 1 || (tc == 2 && black_laid))
				continue;
			for (int x = ctx * T; x < ctx * T + T; x++) {
				int rx = x + PL, i = ry * RW + rx;
				int64_t wx = ox + x;
				int bi = (int)(((wy & 3) << 2) | (wx & 3));
				double b = bay[bi];
				uint8_t *o = out + (y * PX + x) * 4;
				int sn = snowy && SN[y * PX + x] == 1;
				if (O[i] == 1) {
					int f = FY0[i];
					if (f < 12 && sn)
						continue;
					if (f < FOOT) {
						if (FL[y * PX + x] < 2 && b > (double)f / (double)FOOT)
							memcpy(o, foot + (f * 512 + ((wx + 300) & 511)) * 4, 3);
						if (f < SHADE) {
							double k = 0.72 + 0.04 * (double)f;
							for (int c = 0; c < 3; c++)
								o[c] = (uint8_t)(int64_t)(o[c] * k);
						}
					}
					continue;
				}
				int64_t ti = (((wy + 133) & 511) << 9) | ((wx + 71) & 511);
				if (F[i] == 1) {
					int row = (int)clampi(FACE_H - UPA[i], 0, FACE_H - 1);
					const uint8_t *s = fc + (row * 512 + ((wx + 300) & 511)) * 4;
					int64_t cr = s[0], cg = s[1], cb = s[2];
					int lip_ore = -1, ftp = FOOTA[i];
					if (n_ore > 0) {
						int wob = (int)clampi(rx + roundi((double)((int)nC[(((wy & 511) << 9) | (wx & 511)) * 3] - 128) * A[A_WOB]), 0, RW - 1);
						int kind = ore_of(KG, RK, I, ftp, wob);
						if (kind != 0) {
							int copper = kind == I[I_COPPER];
							lip_ore = copper ? 1 : 2;
							int on_floor = ftp - PL < PX && FL[mini(ftp - PL, PX - 1) * PX + x] == 2;
							if (row < FACE_H - FOOT || on_floor || !(cg > cb + 12 && cg >= cr - 4)) {
								const uint8_t *pc = ore_face[lip_ore - 1] + (row * 512 + ((wx + 300) & 511)) * 4;
								cr = pc[0];
								cg = pc[1];
								cb = pc[2];
							}
							GLOW[y * PX + x] = copper ? 2 : 1;
							glowing++;
						}
					}
					int td = TDA[i], sd = SDA[i];
					double in_lip = td;
					if (sd < LIP)
						in_lip = td >= LIP ? (double)sd : maxf((double)LIP - sqrt((double)((LIP - td) * (LIP - td) + (LIP - sd) * (LIP - sd))), 0.0);
					if (in_lip < (double)LIP) {
						double k = 0.55 + floor(clampf(in_lip / (double)LIP + (b - 0.5) * 0.14, 0.0, 1.0) * 4.0) / 4.0 * 0.45;
						const uint8_t *tp = sn ? top_s : (lip_ore < 0 ? top_g : (lip_ore == 1 ? top_c : top_t));
						cr = (int64_t)((double)cr * k + (double)tp[ti * 4] * (1.0 - k));
						cg = (int64_t)((double)cg * k + (double)tp[ti * 4 + 1] * (1.0 - k));
						cb = (int64_t)((double)cb * k + (double)tp[ti * 4 + 2] * (1.0 - k));
					}
					int fy = ftp - PL;
					if (lip_ore < 0 && fy < PX && FL[fy * PX + x] == 2 && cr > cb + 40) {
						int64_t gr = (int64_t)((double)(cr + cg + cb) / 3.0 * 0.8);
						cr = gr;
						cg = gr;
						cb = gr;
					}
					if (sn) {
						double wob = (double)((int)nC[(((wy & 511) << 9) | (wx & 511)) * 3] - 128) / 127.0 * 2.5;
						const uint8_t *sq = snow + ((((wy + 60) & 511) << 9) | ((wx + 100) & 511)) * 4;
						int up = UPA[i];
						if ((double)td < 5.0 + wob || (double)up <= 4.0 + wob * 1.2) {
							cr = sq[0];
							cg = sq[1];
							cb = sq[2];
						} else if ((double)td < 6.0 + wob) {
							cr = (int64_t)((double)cr * 0.7);
							cg = (int64_t)((double)cg * 0.7);
							cb = (int64_t)((double)cb * 0.7);
						} else if ((double)td < 16.0 + wob * 2.4 && (hsh(wx >> 1, wy >> 1, 93) & 255) > 185) {
							cr = (int64_t)((double)sq[0] * 0.9);
							cg = (int64_t)((double)sq[1] * 0.9);
							cb = (int64_t)((double)sq[2] * 0.9);
						}
					}
					o[0] = (uint8_t)cr;
					o[1] = (uint8_t)cg;
					o[2] = (uint8_t)cb;
					o[3] = (uint8_t)clampi(mini(UPA[i], G[i]), 1, FACE_MOST);
					continue;
				}
				int d = D[i];
				o[3] = d > RIM_D ? TOP_A : RIM_A - (d - 1);
				if (d > RTOP) {
					o[0] = BLACK[0];
					o[1] = BLACK[1];
					o[2] = BLACK[2];
					continue;
				}
				const uint8_t *tp = sn ? top_s : top_g;
				if (n_ore > 0) {
					double thr = 0.40 + (b - 0.5) * 0.08 + (0.5 - (double)gl[ti] / 255.0) * 0.30;
					double vc = FC[i], vt = FT[i];
					int ftp = FOOTA[i];
					if (ftp > 0) {
						int64_t ni = (((wy & 511) << 9) | (wx & 511)) * 3;
						if (UPA[i] <= ORE_UP + roundi((double)((int)nC[ni + 1] - 128) * A[A_REACH])) {
							int64_t wob = clampi(rx + roundi((double)((int)nC[ni] - 128) * A[A_WOB]), 0, RW - 1);
							int kind = ore_of(KG, RK, I, ftp, (int)wob);
							if (kind != 0 && kind == I[I_COPPER]) {
								vc = 1.0;
								vt = 0.0;
							} else if (kind != 0) {
								vt = 1.0;
								vc = 0.0;
							}
						}
					}
					if (vc > thr)
						tp = top_c;
					if (vt > thr)
						tp = top_t;
					if (sn)
						tp = top_s;
				}
				double k = KK[d * 16 + bi];
				double cr = (double)tp[ti * 4] * k + (double)BLACK[0] * (1.0 - k);
				double cg = (double)tp[ti * 4 + 1] * k + (double)BLACK[1] * (1.0 - k);
				double cb = (double)tp[ti * 4 + 2] * k + (double)BLACK[2] * (1.0 - k);
				if (d <= 2 && rim_lit(O, F, i)) {
					cr = cr * 1.22 + 6.0;
					cg = cg * 1.22 + 6.0;
					cb = cb * 1.22 + 6.0;
				}
				o[0] = (uint8_t)mini((int64_t)cr, 255);
				o[1] = (uint8_t)mini((int64_t)cg, 255);
				o[2] = (uint8_t)mini((int64_t)cb, 255);
			}
		}
	}
	free(W);
	return glowing;
}

/* A blob of dressing (painted_land.gd `_put`): [ints: rx, ry, the blob's middle x and y in its picture, px, py, ox, oy],
 * the picture, bay, out, O, FL. */
static int64_t put(const void *job) {
	const int64_t *I = in(job, 0);
	const uint8_t *src = rd(job, 1), *O, *FL;
	const float *bay = fl(job, 2);
	uint8_t *out = wr(job, 3);
	O = rd(job, 4);
	FL = rd(job, 5);
	if (!I || !src || !bay || !out || !O || !FL)
		return -1;
	int64_t rx = I[0], ry = I[1], c0 = I[2], c1 = I[3], px = I[4], py = I[5], ox = I[6], oy = I[7];
	for (int64_t yy = -ry; yy < ry; yy++) {
		int64_t y = py + yy;
		if (y < 0 || y >= PX)
			continue;
		for (int64_t xx = -rx; xx < rx; xx++) {
			int64_t x = px + xx;
			if (x < 0 || x >= PX)
				continue;
			double q = sqrt(pow((double)xx / (double)rx, 2.0) + pow((double)yy / (double)ry, 2.0));
			if (q >= 1.0)
				continue;
			if (q >= 0.62 && (double)bay[(((y + oy) & 3) << 2) | ((x + ox) & 3)] <= (q - 0.62) / 0.38)
				continue;
			if (O[(y + PL) * RW + x + PL] == 0 || FL[y * PX + x] != 0)
				continue;
			memcpy(out + (y * PX + x) * 4, src + ((c1 + yy) * 256 + c0 + xx) * 4, 3);
		}
	}
	return 0;
}

/* ---- The lamps' light (land_painter.gd `_light`, the painted look) ------------------------------------------- */

enum { PAD_MOST = 8 };
typedef struct {
	const uint8_t *K;
	int KW, PAD, FLOOR_, WATER_, ROCK_, TIN_, COPPER_;
} Tiles;

static inline int rocky(const Tiles *t, int k) { return k == t->ROCK_ || k == t->TIN_ || k == t->COPPER_; }
static inline float len2(double x, double y) { float a = (float)x, b = (float)y; return sqrtf(a * a + b * b); }

static double edge_d(const Tiles *t, int i, int gx, int gy, int open, double most) {
	double d = most, x0 = gx, y0 = gy, x1 = T - 1 - gx, y1 = T - 1 - gy;
	const int step[8] = { -1, 1, -t->KW, t->KW, -t->KW - 1, -t->KW + 1, t->KW - 1, t->KW + 1 };
	for (int n = 0; n < 8; n++) {
		int k = t->K[i + step[n]];
		int hit = open ? (k != t->FLOOR_ && k != t->WATER_ && !rocky(t, k)) : k == t->FLOOR_;
		if (!hit)
			continue;
		switch (n) {
			case 0: d = minf(d, x0); break;
			case 1: d = minf(d, x1); break;
			case 2: d = minf(d, y0); break;
			case 3: d = minf(d, y1); break;
			case 4: d = minf(d, len2(x0, y0)); break;
			case 5: d = minf(d, len2(x1, y0)); break;
			case 6: d = minf(d, len2(x0, y1)); break;
			case 7: d = minf(d, len2(x1, y1)); break;
		}
	}
	return d;
}

/* The numbers of the light, in the order land_painter.gd lays them out. */
enum { L_LAMP_FADE, L_LAMP_EDGE, L_FLOOR_EDGE, L_FACE_FULL, L_FACE_FADE, L_RIM_FADE, L_RIM_LIGHT, L_RIM, L_FADE, L_LAMP_FULL,
	L_SOFT, L_GAIN, L_WARM = L_GAIN + 4, L_ADD = L_WARM + 12, L_LAMPS = L_ADD + 12 };

static double ground_share(const Tiles *t, const double *A, int64_t x, int64_t y) {
	int tx = (int)clampi(floordiv(x, T) + t->PAD, 1, t->KW - 2), ty = (int)clampi(floordiv(y, T) + t->PAD, 1, t->KW - 2);
	int gx = (int)posmod(x, T), gy = (int)posmod(y, T), i = ty * t->KW + tx, k = t->K[i];
	if (k == t->WATER_)
		return 0.0;
	int open = k != t->FLOOR_ && !rocky(t, k);
	double by_floor = k == t->FLOOR_ ? 1.0 : 1.0 - edge_d(t, i, gx, gy, 0, A[L_RIM_FADE]) / A[L_RIM_FADE];
	double by_open = open ? 1.0 : 1.0 - edge_d(t, i, gx, gy, 1, A[L_FLOOR_EDGE]) / A[L_FLOOR_EDGE];
	return by_floor * (1.0 - (1.0 - A[L_LAMP_EDGE]) * by_open);
}

static const int BAYER[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };

/* [ints: ox, oy, KW, PAD, steps, lamps, FLOOR, WATER, ROCK, TIN, COPPER, FACE_FOOT], [numbers], K, the picture, FL. */
static int64_t light(const void *job) {
	const int64_t *I = in(job, 0);
	const double *A = db(job, 1);
	const uint8_t *K = rd(job, 2), *FL = rd(job, 4);
	uint8_t *out = wr(job, 3);
	if (!I || !A || !K || !FL || !out)
		return -1;
	const int64_t ox = I[0], oy = I[1];
	const Tiles t = { K, (int)I[2], (int)I[3], (int)I[6], (int)I[7], (int)I[8], (int)I[9], (int)I[10] };
	const double rim = A[L_RIM], full = A[L_LAMP_FULL], fade = A[L_FADE];
	const double steps = (double)maxi(I[4], 1), soft = clampf(A[L_SOFT], 0.0, 2.0);
	float *level = (float *)calloc(PX * PX, sizeof(float));
	if (!level)
		return -1;
	int any = 0;
	for (int64_t n = 0; n < I[5]; n++) {
		int64_t lx = (int64_t)A[L_LAMPS + n * 3], ly = (int64_t)A[L_LAMPS + n * 3 + 1];
		double r = A[L_LAMPS + n * 3 + 2];
		int64_t rx = (int64_t)(r * rim) + 1, ry = (int64_t)(r * rim / 1.3) + 1;
		for (int64_t y = maxi(ly - ry, 0); y < mini(ly + ry + 1, PX); y++)
			for (int64_t x = maxi(lx - rx, 0); x < mini(lx + rx + 1, PX); x++) {
				double dd = (double)len2((double)(x - lx), (double)(y - ly) * 1.3) / r;
				if (dd >= rim)
					continue;
				double c = pow(clampf((rim - dd) / (rim - full), 0.0, 1.0), fade);
				double th = 0.5 + (((double)BAYER[posmod(x + ox, 4) + posmod(y + oy, 4) * 4] + 0.5) / 16.0 - 0.5) * soft;
				double lv = clampf(floor(c * steps + th), 0.0, steps) / steps;
				if (lv > (double)level[y * PX + x]) {
					level[y * PX + x] = (float)lv;
					any = 1;
				}
			}
	}
	if (!any) {
		free(level);
		return 0;
	}
	for (int y = 0; y < PX; y++)
		for (int x = 0; x < PX; x++) {
			double lv = (double)level[y * PX + x] * 3.0;
			if (lv <= 0.0)
				continue;
			int i = (y / T + t.PAD) * t.KW + x / T + t.PAD, k = K[i];
			double share = 1.0;
			int softer = 0;
			uint8_t *o = out + (y * PX + x) * 4;
			int a8 = o[3], ground = FL[y * PX + x];
			if (a8 >= TOP_LOW && a8 < 255) {
				int depth = a8 <= RIM_A && a8 > RIM_A - RIM_D ? RIM_A - a8 + 1 : 0;
				if (depth == 0)
					continue;
				double from = k == t.FLOOR_ ? 0.0 : edge_d(&t, i, x % T, y % T, 0, A[L_RIM_FADE]);
				share = A[L_RIM_LIGHT] * (1.0 - (double)(depth - 1) / (double)RIM_D) * (1.0 - from / A[L_RIM_FADE]);
				softer = 1;
			} else if (a8 > 0 && a8 < TOP_LOW) {
				share = clampf(1.0 - ((double)a8 - A[L_FACE_FULL]) / (A[L_FACE_FADE] - A[L_FACE_FULL]), 0.0, 1.0) * ground_share(&t, A, x, y + a8 + I[11]);
				softer = 1;
			} else if (ground == 2 && rocky(&t, k)) {
				share = lerpf(A[L_LAMP_EDGE], 1.0, clampf(edge_d(&t, i, x % T, y % T, 1, A[L_FLOOR_EDGE]) / A[L_FLOOR_EDGE], 0.0, 1.0));
			} else if (k == t.FLOOR_) {
				share = lerpf(A[L_LAMP_EDGE], 1.0, clampf(edge_d(&t, i, x % T, y % T, 1, A[L_FLOOR_EDGE]) / A[L_FLOOR_EDGE], 0.0, 1.0));
				if (ground != 2)
					share = minf(share, 0.7);
			} else if (rocky(&t, k)) {
				share = ground_share(&t, A, x, y);
			} else if (k == t.WATER_) {
				continue;
			} else
				share = A[L_LAMP_EDGE] * (1.0 - edge_d(&t, i, x % T, y % T, 0, A[L_LAMP_FADE]) / A[L_LAMP_FADE]);
			if (share <= 0.0)
				continue;
			int lo = (int)mini((int64_t)lv, 2);
			double f = lv - (double)lo;
			double gain = lerpf(A[L_GAIN + lo], A[L_GAIN + lo + 1], f);
			float warm[3], add[3];
			for (int c = 0; c < 3; c++) {
				float w0 = (float)A[L_WARM + lo * 3 + c], w1 = (float)A[L_WARM + lo * 3 + 3 + c];
				float a0 = (float)A[L_ADD + lo * 3 + c], a1 = (float)A[L_ADD + lo * 3 + 3 + c];
				warm[c] = w0 + (w1 - w0) * (float)f;
				add[c] = (a0 + (a1 - a0) * (float)f) / 255.0f;
			}
			if (softer) {
				gain = 1.0 + (gain - 1.0) * 0.42;
				for (int c = 0; c < 3; c++) {
					warm[c] = 1.0f + (warm[c] - 1.0f) * 0.5f;
					add[c] *= 0.4f;
				}
			}
			if (share < 1.0) {
				gain = 1.0 + (gain - 1.0) * share;
				for (int c = 0; c < 3; c++) {
					warm[c] = 1.0f + (warm[c] - 1.0f) * (float)share;
					add[c] *= (float)share;
				}
			}
			for (int c = 0; c < 3; c++) {
				float was = (float)((double)o[c] / 255.0);
				float now = (float)minf((double)was * gain * (double)warm[c] + (double)add[c], 1.0);
				o[c] = (uint8_t)clampf((double)now * 255.0, 0, 255);
			}
		}
	free(level);
	return 1;
}

/* Granite's stone in place of grey rock's (granite_paint.gd `_stone`). The job: whole numbers (ox, oy, snowy), numbers
 * (the wobble), then G and R (which tiles from one before the chunk are granite, and rock: GW x GH), the picture, the
 * open-or-rock mask, the dug floor, the snow, the grey face, the three tops (grey, copper, tin), the wobble's noise, and
 * granite's own wall and top. */
enum { GW = CH + 2, GH = CH + 6 };
static int64_t granite(const void *job) {
	const int64_t *I = in(job, 0);
	const double *A = db(job, 1);
	const uint8_t *G = rd(job, 2), *R = rd(job, 3), *O = rd(job, 5), *FL = rd(job, 6), *SN = NULL;
	uint8_t *out = wr(job, 4);
	const uint8_t *grey_face = rd(job, 8), *grey = rd(job, 9), *copper_top = rd(job, 10), *tin_top = rd(job, 11), *nC = rd(job, 12);
	const uint8_t *wall = rd(job, 13), *top = rd(job, 14);
	if (!I || !A || !G || !R || !out || !O || !FL || !grey_face || !grey || !copper_top || !tin_top || !nC || !wall || !top)
		return -1;
	const int64_t ox = I[0], oy = I[1];
	if (I[2]) {
		SN = rd(job, 7);
		if (!SN)
			return -1;
	}
	const double a_wob = A[0], DARK = 7.0;
	for (int ty = 0; ty < CH; ty++)
		for (int tx = 0; tx < CH; tx++) {
			int c = (ty + 1) * GW + tx + 1, near = 0;
			for (int j = -1; j < 4; j++)
				for (int i = -1; i < 2; i++)
					near |= G[c + j * GW + i];
			if (!near || (!R[c] && !R[c + GW] && !R[c - GW])) /* (the last: a foot that hangs in from the rock over it) */
				continue;
			for (int u = 0; u < T; u++) {
				int64_t x = tx * T + u, rx = x + PL, bottom = (ty + 1) * T + PL, foot = -1, last = mini(bottom + ORE_UP, RH);
				for (int64_t ry = bottom; ry < last; ry++)
					if (O[ry * RW + rx] == 1) {
						foot = ry;
						break;
					}
				for (int v = T - 1; v >= 0; v--) {
					int64_t y = ty * T + v, ry = y + PL;
					if (O[ry * RW + rx] == 1) {
						foot = ry;
						continue;
					}
					int64_t p = y * PX + x;
					uint8_t *o = out + p * 4;
					int a = o[3], cr = o[0], cg = o[1], cb = o[2], is_top = a >= TOP_LOW;
					if (a == 255 || a == 0 || (is_top && cr + cg + cb <= 24) || (SN && SN[p] == 1))
						continue;
					int64_t wx = ox + x, wy = oy + y, ni = (((wy & 511) << 9) | (wx & 511)) * 3;
					int64_t wob = roundi((double)(nC[ni] - 128) * a_wob);
					int64_t up = foot >= 0 ? foot - ry : ORE_UP + 1;
					int64_t gx = clampi(x + wob + T, 0, GW * T - 1) / T, gy = 0;
					if (up <= (is_top ? ORE_UP - 14 + roundi((double)(nC[ni + 1] - 128) * 0.1) : ORE_UP)) {
						gy = clampi((foot - 1 - PL) / T + 1, 0, GH - 1);
						if (!R[gy * GW + gx]) {
							gx = tx + 1;
							if (!R[gy * GW + gx])
								gy = maxi(gy - 1, 0);
						}
					} else
						gy = clampi(y + roundi((double)(nC[ni + 1] - 128) * a_wob) + T, 0, GH * T - 1) / T;
					if (G[gy * GW + gx] == 0)
						continue;
					if (is_top) {
						int64_t ti = ((((wy + 133) & 511) << 9) | ((wx + 71) & 511)) * 4;
						double now = (double)(cr + cg + cb) / 3.0 - DARK;
						double was = (double)(grey[ti] + grey[ti + 1] + grey[ti + 2]) / 3.0 - DARK;
						if (cr > cb + 10) {
							double t2 = (double)(tin_top[ti] + tin_top[ti + 1] + tin_top[ti + 2]) / 3.0 - DARK;
							double t3 = (double)(copper_top[ti] + copper_top[ti + 1] + copper_top[ti + 2]) / 3.0 - DARK;
							was = fabs(now - t2) < fabs(now - t3) ? t2 : t3;
						}
						double k = clampf(now / maxf(was, 4.0), 0.0, 1.25);
						for (int n = 0; n < 3; n++)
							o[n] = (uint8_t)mini((int64_t)((double)top[ti + n] * k + DARK * maxf(1.0 - k, 0.0)), 255);
					} else {
						int64_t row = clampi(FACE_H - up, 0, FACE_H - 1), s = (row * 512 + ((wx + 300) & 511)) * 4;
						int gone = foot - PL < PX && foot >= PL && FL[(foot - PL) * PX + x] == 2;
						if (row >= FACE_H - FOOT && !gone && cg > cb + 12 && cg >= cr - 4)
							continue;
						double was = maxf((double)(grey_face[s] + grey_face[s + 1] + grey_face[s + 2]), 24.0);
						double k = row > 6 ? 1.0 : clampf((double)(cr + cg + cb) / was, 0.45, 1.15);
						double nr = (double)wall[s] * k, ng = (double)wall[s + 1] * k, nb = (double)wall[s + 2] * k;
						if (gone && ng > nb + 12.0) {
							nr = nb * 0.9;
							ng = nb * 0.92;
						}
						o[0] = (uint8_t)(int64_t)nr;
						o[1] = (uint8_t)(int64_t)ng;
						o[2] = (uint8_t)(int64_t)nb;
					}
				}
			}
		}
	return 1;
}

/* ---- What Godot sees ---------------------------------------------------------------------------------------- */

typedef int64_t (*Work1)(const void *);

static void call_job(void *what, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *err) {
	(void)self;
	int64_t got = -1;
	if (n == 1 && type_of(args[0]) == GDEXTENSION_VARIANT_TYPE_ARRAY)
		got = ((Work1)what)(in_array((GDExtensionVariantPtr)args[0]));
	int_variant(r, &got);
	err->error = GDEXTENSION_CALL_OK;
}

static void call_id(void *what, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *args, GDExtensionInt n, GDExtensionVariantPtr r, GDExtensionCallError *err) {
	(void)what; (void)self; (void)args; (void)n;
	int64_t got = LAND_ID;
	int_variant(r, &got);
	err->error = GDEXTENSION_CALL_OK;
}

static void ptr_none(void *what, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *args, GDExtensionTypePtr r) {
	(void)what; (void)self; (void)args;
	*(int64_t *)r = -1;
}

static void free_none(void *data, GDExtensionClassInstancePtr self) { (void)data; (void)self; }

static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionInterfaceStringNewWithLatin1Chars string_new;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 add_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod add_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass drop_class;

/* (A StringName and a String are one pointer wide; static ones are never freed.) */
static void *n_class, *n_parent, *n_none, *n_job, *s_none;

static void method(const char *name, Work1 work, GDExtensionClassMethodCall call, int args) {
	void *n = NULL;
	name_new(&n, name, 1);
	GDExtensionPropertyInfo back = { GDEXTENSION_VARIANT_TYPE_INT, &n_none, &n_none, 0, &s_none, 6 };
	GDExtensionPropertyInfo arg = { GDEXTENSION_VARIANT_TYPE_ARRAY, &n_job, &n_none, 0, &s_none, 6 };
	GDExtensionClassMethodArgumentMetadata meta = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	GDExtensionClassMethodInfo m = { 0 };
	m.name = &n;
	m.method_userdata = (void *)work;
	m.call_func = call;
	m.ptrcall_func = ptr_none;
	m.method_flags = GDEXTENSION_METHOD_FLAG_NORMAL | GDEXTENSION_METHOD_FLAG_STATIC;
	m.has_return_value = 1;
	m.return_value_info = &back;
	m.argument_count = args;
	m.arguments_info = &arg;
	m.arguments_metadata = &meta;
	add_method(library, &n_class, &m);
}

static void start(void *data, GDExtensionInitializationLevel level) {
	(void)data;
	if (level != GDEXTENSION_INITIALIZATION_SCENE)
		return;
	name_new(&n_class, "AldervastLand", 1);
	name_new(&n_parent, "Object", 1);
	name_new(&n_none, "", 1);
	name_new(&n_job, "job", 1);
	string_new(&s_none, "");
	GDExtensionClassCreationInfo6 c = { 0 };
	c.is_abstract = 1;
	c.is_exposed = 1;
	c.free_instance_func = free_none;
	add_class(library, &n_class, &n_parent, &c);
	method("id", NULL, call_id, 0);
	method("land", land, call_job, 1);
	method("put", put, call_job, 1);
	method("light", light, call_job, 1);
	method("granite", granite, call_job, 1);
}

static void stop(void *data, GDExtensionInitializationLevel level) {
	(void)data;
	if (level == GDEXTENSION_INITIALIZATION_SCENE)
		drop_class(library, &n_class);
}

EXPORT GDExtensionBool aldervast_land(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr lib, GDExtensionInitialization *init) {
	library = lib;
	array_at = (GDExtensionInterfaceArrayOperatorIndexConst)get("array_operator_index_const");
	bytes_w = (GDExtensionInterfacePackedByteArrayOperatorIndex)get("packed_byte_array_operator_index");
	bytes_r = (GDExtensionInterfacePackedByteArrayOperatorIndexConst)get("packed_byte_array_operator_index_const");
	floats_r = (GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst)get("packed_float32_array_operator_index_const");
	doubles_r = (GDExtensionInterfacePackedFloat64ArrayOperatorIndexConst)get("packed_float64_array_operator_index_const");
	ints_r = (GDExtensionInterfacePackedInt64ArrayOperatorIndexConst)get("packed_int64_array_operator_index_const");
	type_of = (GDExtensionInterfaceVariantGetType)get("variant_get_type");
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	string_new = (GDExtensionInterfaceStringNewWithLatin1Chars)get("string_new_with_latin1_chars");
	add_class = (GDExtensionInterfaceClassdbRegisterExtensionClass6)get("classdb_register_extension_class6");
	add_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	drop_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	GDExtensionInterfaceGetVariantGetInternalPtrFunc inner = (GDExtensionInterfaceGetVariantGetInternalPtrFunc)get("variant_get_ptr_internal_getter");
	GDExtensionInterfaceGetVariantFromTypeConstructor from = (GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor");
	if (!array_at || !bytes_w || !bytes_r || !floats_r || !doubles_r || !ints_r || !type_of || !name_new || !string_new || !add_class || !add_method || !drop_class || !inner || !from)
		return 0;
	in_array = inner(GDEXTENSION_VARIANT_TYPE_ARRAY);
	in_bytes = inner(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	in_floats = inner(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);
	in_doubles = inner(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT64_ARRAY);
	in_ints = inner(GDEXTENSION_VARIANT_TYPE_PACKED_INT64_ARRAY);
	int_variant = from(GDEXTENSION_VARIANT_TYPE_INT);
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->initialize = start;
	init->deinitialize = stop;
	return 1;
}
