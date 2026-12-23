/* Drawn-looking fire: a 2D gas simulation whose heat keeps sharp, curling edges.
 *   flame2d KIND SEED FRAMES OUT.raw     KIND: burst (goes up from the ground), blaze (burns standing), ball (in the air)
 * Writes FRAMES pictures of N x N floats: the heat, top row first. bake.py makes fire.png of them. */
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define N 232
#define SUB 4
#define AT(f, x, y) f[(y) * N + (x)]
static float u[N * N], v[N * N], t[N * N], a[N * N], b[N * N], c[N * N], p[N * N], d[N * N], w[N * N];

static unsigned state = 1;
static float rnd(void) { state = state * 1664525u + 1013904223u; return (state >> 8) / 16777216.0f; }
static float clampf(float x, float lo, float hi) { return x < lo ? lo : x > hi ? hi : x; }
static float smooth(float lo, float hi, float x) { x = clampf((x - lo) / (hi - lo), 0, 1); return x * x * (3 - 2 * x); }

/* Smooth noise in x and time, for sources that flicker. */
static float table[4096];
static float noise(float x, float y) {
	int i = (int)floorf(x), j = (int)floorf(y);
	float f = x - i, g = y - j;
	f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g);
#define H(a, b) table[(((a) & 63) * 64 + ((b) & 63))]
	return (H(i, j) * (1 - f) + H(i + 1, j) * f) * (1 - g) + (H(i, j + 1) * (1 - f) + H(i + 1, j + 1) * f) * g;
}

static float look(const float *f, float x, float y) {
	x = clampf(x, 0, N - 1.001f); y = clampf(y, 0, N - 1.001f);
	int i = (int)x, j = (int)y;
	float s = x - i, r = y - j;
	return (AT(f, i, j) * (1 - s) + AT(f, i + 1, j) * s) * (1 - r) + (AT(f, i, j + 1) * (1 - s) + AT(f, i + 1, j + 1) * s) * r;
}

/* MacCormack: carried forward and back again, the error taken off, held within its neighbors. */
static void carry(float *f, const float *uu, const float *vv, float dt) {
#pragma omp parallel for
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) AT(a, x, y) = look(f, x - dt * AT(uu, x, y), y - dt * AT(vv, x, y));
#pragma omp parallel for
	for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
		float back = look(a, x + dt * AT(uu, x, y), y + dt * AT(vv, x, y));
		float value = AT(a, x, y) + 0.5f * (AT(f, x, y) - back);
		float px = clampf(x - dt * AT(uu, x, y), 0, N - 1.001f), py = clampf(y - dt * AT(vv, x, y), 0, N - 1.001f);
		int i = (int)px, j = (int)py;
		float q[4] = {AT(f, i, j), AT(f, i + 1, j), AT(f, i, j + 1), AT(f, i + 1, j + 1)};
		float lo = q[0], hi = q[0];
		for (int k = 1; k < 4; k++) { if (q[k] < lo) lo = q[k]; if (q[k] > hi) hi = q[k]; }
		AT(b, x, y) = clampf(value, lo, hi);
	}
	memcpy(f, b, sizeof b);
}

static void project(int floor_there) {
#pragma omp parallel for
	for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++)
		AT(d, x, y) = 0.5f * (AT(u, x + 1, y) - AT(u, x - 1, y) + AT(v, x, y + 1) - AT(v, x, y - 1));
	/* Red-black over-relaxation, starting from the last pressure. */
	for (int turn = 0; turn < 70; turn++) for (int color = 0; color < 2; color++) {
#pragma omp parallel for
		for (int y = 1; y < N - 1; y++) for (int x = 1 + ((y + color) & 1); x < N - 1; x += 2) {
			float below = floor_there && y == 1 ? AT(p, x, y) : AT(p, x, y - 1);
			float want = 0.25f * (AT(p, x - 1, y) + AT(p, x + 1, y) + below + AT(p, x, y + 1) - AT(d, x, y));
			AT(p, x, y) += 1.85f * (want - AT(p, x, y));
		}
	}
#pragma omp parallel for
	for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++) {
		AT(u, x, y) -= 0.5f * (AT(p, x + 1, y) - AT(p, x - 1, y));
		AT(v, x, y) -= 0.5f * (AT(p, x, y + 1) - (floor_there && y == 1 ? AT(p, x, y) : AT(p, x, y - 1)));
	}
	if (floor_there) for (int x = 0; x < N; x++) { AT(v, x, 0) = 0; if (AT(v, x, 1) < 0) AT(v, x, 1) = 0; }
}

static void curl(float strength) {
#pragma omp parallel for
	for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++)
		AT(w, x, y) = 0.5f * (AT(v, x + 1, y) - AT(v, x - 1, y) - AT(u, x, y + 1) + AT(u, x, y - 1));
#pragma omp parallel for
	for (int y = 2; y < N - 2; y++) for (int x = 2; x < N - 2; x++) {
		float gx = fabsf(AT(w, x + 1, y)) - fabsf(AT(w, x - 1, y)), gy = fabsf(AT(w, x, y + 1)) - fabsf(AT(w, x, y - 1));
		float size = sqrtf(gx * gx + gy * gy) + 1e-5f;
		AT(u, x, y) += strength * gy / size * AT(w, x, y);
		AT(v, x, y) -= strength * gx / size * AT(w, x, y);
	}
}

int main(int count, char **args) {
	const char *kind = args[1];
	state = 77 + 7919 * atoi(args[2]);
	int frames = atoi(args[3]);
	FILE *out = fopen(args[4], "wb");
	for (int i = 0; i < 4096; i++) table[i] = rnd();
	int burst = !strcmp(kind, "burst"), blaze = !strcmp(kind, "blaze"), ball = !strcmp(kind, "ball");
	float shift = rnd() * 40;
	int grounded = !ball;
	float lift = burst ? 0.09f : blaze ? 0.085f : 0.03f;
	float cool = burst ? 0.0062f : blaze ? 0.0082f : 0.0088f;
	float lean = (rnd() - 0.5f) * 0.5f;
	for (int step = 0; step < frames * SUB; step++) {
		float k = step / (float)(frames * SUB);
		float when = step / (float)SUB;
#pragma omp parallel for
		for (int y = 0; y < N; y++) for (int x = 0; x < N; x++) {
			float px = (x - N * 0.5f) / (N * 0.5f), py = y / (N * 0.5f);
			float n = noise(px * 7 + shift, when * 0.22f + py * 3), m = noise(px * 17 + shift * 3, when * 0.4f + py * 8);
			float add = 0, pu = 0, pv = 0;
			if (burst) {
				/* A jet up the middle, and fire thrown out along the ground that goes on burning a while. */
				float jet = smooth(1.0f, 0.45f, hypotf((px - lean * 0.12f) / 0.2f, py / 0.27f) + 0.35f * (0.5f - n)) * smooth(0.26f, 0.12f, k);
				add = jet * (0.75f + 0.6f * n);
				pv = jet * (3.0f + 1.4f * n) * smooth(0.2f, 0.0f, k);
				pu = jet * lean * 1.5f + jet * sinf(when * 0.55f + shift) * 0.9f;
				float wide = 0.2f + 0.42f * smooth(0.0f, 0.3f, k);
				float base = smooth(1.0f, 0.6f, hypotf(px / wide, py / 0.14f)) * smooth(0.62f, 0.4f, k) * smooth(0.28f, 0.62f, n * 0.75f + m * 0.35f);
				add = add > base * 0.95f ? add : base * 0.95f;
				pu += base * (px > 0 ? 1 : -1) * 1.6f * smooth(0.3f, 0.05f, k);
			} else if (blaze) {
				float wide = 0.27f * smooth(0.0f, 0.12f, k) * (1 - 0.45f * smooth(0.45f, 0.7f, k)) + 0.03f;
				float base = smooth(1.0f, 0.45f, hypotf((px + 0.05f * sinf(when * 0.3f + shift)) / wide, py / (0.06f + 0.16f * smooth(0.0f, 0.15f, k)))) * smooth(0.7f, 0.5f, k) * smooth(0.25f, 0.62f, n * 0.75f + m * 0.4f);
				add = base;
				pv = base * 1.9f;
				pu = base * (noise(when * 0.16f + shift, 5.5f) - 0.5f) * 2.8f;
			} else {
				float qy = py - 1.0f, r = sqrtf(px * px + qy * qy), turn = atan2f(qy, px);
				float lobes = noise(turn * 2.2f + 9 + shift, 3.0f) * 0.65f + noise(turn * 5.0f + 20 + shift, 7.0f) * 0.35f;
				float body = smooth(0.42f, 0.2f, r / (0.55f + 0.85f * lobes)) * smooth(0.2f, 0.06f, k);
				add = body;
				pu = body * px / (r + 0.05f) * (1.0f + 3.6f * lobes) * smooth(0.14f, 0.0f, k);
				pv = body * qy / (r + 0.05f) * (1.0f + 3.6f * lobes) * smooth(0.14f, 0.0f, k);
			}
			if (add > AT(t, x, y)) AT(t, x, y) += (add - AT(t, x, y)) * 0.55f;
			/* Air that is never still: it bends every tongue its own way. */
			pu += (noise(px * 2.6f + shift * 1.7f, py * 2.4f - when * 0.11f + 11) - 0.5f) * (ball ? 0.5f : burst ? 0.8f : 1.15f) * (AT(t, x, y) > 0.05f);
			AT(u, x, y) += pu * 0.22f;
			AT(v, x, y) += pv * 0.22f + lift * AT(t, x, y);
		}
		curl(burst ? 0.2f : 0.17f);
		project(grounded);
		/* The pressure does not see waves of two cells: they are smoothed away before they show as stripes. */
		for (int pass = 0; pass < 2; pass++) {
			float *f = pass ? v : u;
			memcpy(b, f, sizeof b);
#pragma omp parallel for
			for (int y = 1; y < N - 1; y++) for (int x = 1; x < N - 1; x++)
				AT(f, x, y) = 0.8f * AT(b, x, y) + 0.05f * (AT(b, x - 1, y) + AT(b, x + 1, y) + AT(b, x, y - 1) + AT(b, x, y + 1));
		}
		static float ou[N * N], ov[N * N];
		memcpy(ou, u, sizeof u); memcpy(ov, v, sizeof v);
		carry(u, ou, ov, 1); carry(v, ou, ov, 1); carry(t, ou, ov, 1);
		float fast = cool * (0.7f + 1.1f * smooth(0.45f, 1.0f, k));
#pragma omp parallel for
		for (int i = 0; i < N * N; i++) {
			t[i] = t[i] - fast * (0.55f + 0.9f * t[i]);
			if (t[i] < 0) t[i] = 0;
			u[i] *= 0.994f; v[i] *= 0.994f;
		}
		/* No film of heat is left clinging to the ground. */
		if (grounded) for (int y = 0; y < 6; y++) for (int x = 0; x < N; x++) if (AT(t, x, y) > AT(t, x, 6)) AT(t, x, y) += 0.35f * (AT(t, x, 6) - AT(t, x, y));
		if (step % SUB == SUB - 1) for (int y = N - 1; y >= 0; y--) fwrite(&AT(t, 0, y), 4, N, out);
	}
	fclose(out);
	return 0;
}
