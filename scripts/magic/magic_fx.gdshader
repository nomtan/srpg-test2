shader_type spatial;
// Pieces of the staff's spells (magic_fx.gd): hand-drawn looking solid white shapes with a glow in the element's
// color. Every shape is a rough signed distance in quad units (the quad spans -1..1, negative inside), so the
// white fill, its tinted rim and the glow all come from one number; shapes thin out and break up as `progress`
// runs 0 -> 1 instead of fading.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;

const int ORB = 0;      // wobbling ball. param: x radius
const int BOLT = 1;     // lightning along +Y, top to bottom. param: x width, y sway, z kinks, w branches
const int BURST = 2;    // spiky star. param: x rays, y core radius, z ray width, w evenness (0 ragged, 1 even)
const int RING = 3;     // brushed ring growing outward. param: x start radius, y end radius, z thickness, w gaps
const int STAR = 4;     // four-point star. param: x width
const int CRESCENT = 5; // moon blade. param: x offset of the bite, y its radius
const int COLUMN = 6;   // ragged column rising from the quad's bottom. param: x width, y raggedness
const int SHARD = 7;    // crystal standing on the quad's bottom. param: x width, y facet lean
const int ROCK = 8;     // chipped boulder. param: x radius
const int FLAME = 9;    // tongue of flame standing on the quad's bottom. param: x width
const int CROWN = 10;   // splash crown standing on the quad's bottom. param: x width, y height
const int CIRCLE = 11;  // magic circle
const int CROSS = 12;   // healing plus. param: x arm width
const int SWIRL = 13;   // spiral arms. param: x arms, y twist, z thickness
const int CRACK = 14;   // jagged cracks out of the middle. param: x count, y width
const int SLIVER = 15;  // tapered streak along +Y. param: x width

uniform int mode = 0;
// 0 as placed, 1 faces the camera, 2 turns about Y only.
uniform int billboard = 0;
uniform float progress = 0.0;
uniform float seed = 0.0;
uniform float opacity = 1.0;
uniform float glow_size = 0.12;
uniform float spin = 0.0;
// Meters the piece is drawn nearer the camera, so ground pieces clear bumps and grass.
uniform float lift = 0.1;
uniform vec4 param = vec4(0.0);
uniform vec3 glow_color : source_color = vec3(0.1, 0.4, 1.0);
uniform vec3 edge_color : source_color = vec3(0.7, 0.9, 1.0);

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	mat4 size = mat4(vec4(s.x, 0.0, 0.0, 0.0), vec4(0.0, s.y, 0.0, 0.0), vec4(0.0, 0.0, s.z, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	mat4 to_view = MODELVIEW_MATRIX;
	if (billboard == 1) {
		to_view = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]) * size;
	} else if (billboard == 2) {
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 side = normalize(cross(up, INV_VIEW_MATRIX[2].xyz));
		to_view = VIEW_MATRIX * mat4(vec4(side, 0.0), vec4(up, 0.0), vec4(cross(side, up), 0.0), MODEL_MATRIX[3]) * size;
	}
	// Slid along its own view ray: the same place on screen, only nearer in depth.
	vec3 at = (to_view * vec4(VERTEX, 1.0)).xyz;
	float away = length(at);
	at *= max(away - lift, away * 0.5) / away;
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}

float hash(float n) {
	return fract(sin(n * 127.1 + 11.7) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Straight lines between random heights: angular, like a pen stroke.
float jag(float x, float s) {
	float i = floor(x);
	return mix(hash(i + s), hash(i + 1.0 + s), x - i) * 2.0 - 1.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

vec2 turn(vec2 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
}

// A spike from the origin along +X: `len` long, `w` half as wide at its root, pinched toward the tip.
float spike(vec2 p, float len, float w) {
	float k = clamp(p.x / len, 0.0, 1.0);
	float body = abs(p.y) - w * (1.0 - k) * (1.0 - 0.45 * k);
	return max(body, max(p.x - len, -p.x - w * 0.5));
}

float stroke(vec2 p, vec2 a, vec2 b, float wa, float wb) {
	vec2 ab = b - a;
	float k = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * k) - mix(wa, wb, k);
}

float bolt(vec2 p, float width, float sway, float kinks, float branches, float t) {
	// Drawn down from the top at once, then thinned from both ends.
	float head = 1.0 - 2.0 * clamp(t / 0.12, 0.0, 1.0);
	float d = 10.0;
	float n = max(kinks, 2.0);
	float thin = 1.0 - smoothstep(0.35, 1.0, t);
	for (int i = 0; i < 14; i++) {
		float fi = float(i);
		if (fi >= n) break;
		float ya = 0.94 - 1.88 * fi / n;
		float yb = 0.94 - 1.88 * (fi + 1.0) / n;
		if (yb < head - 0.2) break;
		vec2 a = vec2((hash(fi + seed) * 2.0 - 1.0) * sway * smoothstep(0.0, 0.25, (fi) / n) * smoothstep(0.0, 0.2, 1.0 - fi / n), ya);
		vec2 b = vec2((hash(fi + 1.0 + seed) * 2.0 - 1.0) * sway * smoothstep(0.0, 0.25, (fi + 1.0) / n) * smoothstep(0.0, 0.2, 1.0 - (fi + 1.0) / n), yb);
		float wa = width * (0.35 + 0.9 * hash(fi + seed + 40.0)) * thin;
		float wb = width * (0.2 + 0.5 * hash(fi + seed + 60.0)) * thin;
		d = min(d, stroke(p, a, b, wa, wb));
		// Branches leave the kinks downward to either side.
		if (hash(fi + seed + 80.0) < branches && fi > 0.5) {
			float to = hash(fi + seed + 90.0) < 0.5 ? -1.0 : 1.0;
			vec2 m = a + vec2(to * (0.12 + 0.2 * hash(fi + seed + 95.0)), -0.1);
			vec2 e = m + vec2(to * 0.12 * hash(fi + seed + 97.0), -0.16);
			d = min(d, stroke(p, a, m, wa * 0.7, wa * 0.55));
			d = min(d, stroke(p, m, e, wa * 0.55, 0.0));
		}
	}
	return d + (1.0 - step(0.02, thin)) * 10.0;
}

float burst(vec2 p, float t) {
	float open = 1.0 - pow(1.0 - clamp(t / 0.35, 0.0, 1.0), 3.0);
	float shut = smoothstep(0.35, 1.0, t);
	float d = length(p) - param.y * open * (1.0 - shut);
	int count = int(param.x);
	for (int i = 0; i < 24; i++) {
		if (i >= count) break;
		float fi = float(i);
		float a = 6.2831853 * (fi + (hash(fi + seed) - 0.5) * (1.0 - param.w)) / param.x + seed;
		float len = mix(0.35 + 0.6 * hash(fi + seed + 20.0), 0.92 - 0.35 * mod(fi, 2.0), param.w) * mix(0.35, 1.0, open);
		// Rays let go of the middle as they thin out.
		vec2 q = turn(p, a) - vec2(shut * len * 0.7, 0.0);
		d = min(d, spike(q, max(len * (1.0 - shut * 0.7), 0.001), param.z * (0.6 + 0.8 * hash(fi + seed + 30.0)) * (1.0 - shut)));
	}
	return d;
}

float ring(vec2 p, float t) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float grow = 1.0 - pow(1.0 - t, 3.0);
	float radius = mix(param.x, param.y, grow);
	// Knots of a whole number of turns, so the ring closes without a seam.
	float knots = 22.0;
	float i = floor(a * knots);
	float f = fract(a * knots);
	float rough = mix(hash(i + seed), hash(mod(i + 1.0, knots) + seed), f);
	float slow = noise(vec2(cos(a * 6.2831853), sin(a * 6.2831853)) * 1.3 + seed);
	float thick = param.z * (0.35 + 1.1 * rough) * (1.0 - 0.75 * t) - param.w * smoothstep(0.42, 0.75, slow) * 0.12 - smoothstep(0.55, 1.0, t) * param.z * 1.3 * slow;
	return abs(r - radius - (rough - 0.5) * param.z * 0.5) - thick;
}

float shard(vec2 p, float t) {
	// Shoots up out of the ground, stands, then crumbles from the tip.
	float rise = clamp(t / 0.14, 0.0, 1.0);
	float top = mix(-1.0, 0.94, rise * (2.0 - rise));
	float gone = smoothstep(0.7, 1.0, t);
	float h = clamp((p.y + 1.0) / max(top + 1.0, 0.01), 0.0, 1.0);
	float half_width = param.x * (h < 0.62 ? mix(0.62, 1.0, h / 0.62) : (1.0 - h) / 0.38);
	float d = max(abs(p.x - h * param.y * 0.4) - half_width, p.y - top) * 0.8;
	d = max(d, -p.y - 1.0);
	return d + gone * (0.25 * noise(p * 7.0 + seed) + 0.12 * h + 0.05);
}

float rock(vec2 p, float t) {
	float d = -1.0;
	for (int i = 0; i < 8; i++) {
		float fi = float(i);
		float a = 6.2831853 * (fi + 0.55 * hash(fi + seed)) / 8.0;
		d = max(d, dot(p, vec2(cos(a), sin(a))) - param.x * (0.72 + 0.28 * hash(fi + seed + 9.0)));
	}
	return d + smoothstep(0.65, 1.0, t) * param.x * 1.1;
}

float flame(vec2 p, float t) {
	float y = (p.y + 1.0) * 0.5;
	float grow = smoothstep(0.0, 0.22, t);
	float gone = smoothstep(0.45, 1.0, t);
	float top = 0.96 * grow;
	// The tongue leans and flickers upward; its foot lets go of the ground as it dies.
	float h = y / max(top, 0.01);
	float x = p.x + (noise(vec2(y * 2.6 - t * 5.0, seed)) - 0.5) * 0.7 * y;
	float w = param.x * sin(3.14159265 * pow(clamp(h, 0.0, 1.0), 0.62)) * (1.0 - 0.55 * h) * 1.35;
	w += param.x * 0.4 * (1.0 - h) * (1.0 - gone);
	float bite = (noise(vec2(p.x * 5.0 + seed, y * 6.0 - t * 9.0)) - 0.35) * 0.22 * (0.3 + h);
	float d = max((abs(x) - w) * 0.75 + bite * grow, (y - top) * 1.2);
	return max(d + gone * (0.35 - 0.2 * h), gone * 0.7 - y);
}

float column(vec2 p, float t) {
	float y = (p.y + 1.0) * 0.5;
	float rise = smoothstep(0.0, 0.18, t);
	float gone = smoothstep(0.4, 1.0, t);
	// Streaks of different heights side by side, wide at the foot.
	float streak = noise(vec2(p.x * 11.0 + seed, y * 1.5 - t * 4.0));
	float top = rise * (0.97 - 0.75 * param.y * noise(vec2(p.x * 9.0 + seed * 3.0, t * 3.0)));
	float foot = 0.5 * exp(-y * 9.0) + 0.12 * exp(-y * 3.0);
	float w = param.x * (1.0 - 0.45 * y) * (1.0 - gone) + param.x * foot * (1.0 - gone * 0.6);
	float d = abs(p.x + jag(y * 9.0 - t * 7.0, seed) * 0.07 * param.y) - w;
	d = max(d, (y - top) * 0.8);
	// A rounded foot, so it stands on the ground like a pool rather than a cut edge.
	d = max(d, 0.05 + 0.09 * pow(p.x / param.x, 2.0) - 2.0 * y);
	return max(d, (streak - mix(1.1, 0.42, max(gone, y * param.y))) * 0.2);
}

float crown(vec2 p, float t) {
	float y = p.y + 1.0;
	float up = sin(3.14159265 * pow(clamp(t, 0.0, 1.0), 0.55));
	float spread = param.x * (0.45 + 0.55 * sqrt(t));
	float d = 10.0;
	// Jets leaning out to both sides, the outer ones lower.
	for (int i = 0; i < 9; i++) {
		float k = float(i) / 4.0 - 1.0;
		float hgt = param.y * up * (1.0 - 0.45 * abs(k)) * (0.65 + 0.5 * hash(float(i) + seed));
		vec2 foot = vec2(k * spread * 0.62, 0.0);
		vec2 tip = vec2(k * spread * 1.05 + (hash(float(i) + seed + 5.0) - 0.5) * 0.1, hgt);
		d = min(d, stroke(vec2(p.x, y), foot, tip, 0.1 * (1.0 - t), 0.012));
		// A bead thrown off each tip.
		d = min(d, length(vec2(p.x, y) - tip * vec2(1.06, 1.12) - vec2(0.0, 0.04)) - 0.035 * (1.0 - t));
	}
	float base = abs(y - 0.05 - 0.05 * jag(p.x * 7.0, seed)) - 0.07 * (1.0 - t);
	d = min(d, max(base, abs(p.x) - spread * 0.75));
	return max(d, 0.03 + 0.3 * p.x * p.x - y);
}

float circle(vec2 p, float t) {
	float open = 1.0 - pow(1.0 - clamp(t / 0.3, 0.0, 1.0), 3.0);
	p /= max(open, 0.05);
	float r = length(p);
	float thin = 1.0 - smoothstep(0.7, 1.0, t);
	float d = abs(r - 0.9) - 0.016 * thin;
	d = min(d, abs(r - 0.8) - 0.007 * thin);
	d = min(d, abs(r - 0.36) - 0.01 * thin);
	// Two triangles turned against each other.
	for (int i = 0; i < 2; i++) {
		vec2 q = turn(p, spin * 0.6 + float(i) * 3.14159265);
		float tri = -1.0;
		for (int k = 0; k < 3; k++) {
			float a = 2.0943951 * float(k);
			tri = max(tri, dot(q, vec2(cos(a), sin(a))));
		}
		d = min(d, abs(tri - 0.4) - 0.008 * thin);
	}
	// Runes: short strokes between the outer rings.
	float a = atan(p.y, p.x) - spin;
	float slot = a / 6.2831853 * 24.0;
	float id = floor(slot);
	float at = (fract(slot) - 0.5) * 6.2831853 / 24.0 * r;
	float rune = max(abs(at) - 0.012 - 0.03 * step(0.55, hash(id)), abs(r - 0.85) - 0.028);
	d = min(d, rune + (1.0 - thin) * 0.05);
	return d * open + step(0.99, t);
}

float swirl(vec2 p, float t) {
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float arms = param.x;
	float s = fract((a / 6.2831853) * arms + log(max(r, 0.02)) * param.y + seed) - 0.5;
	float across = abs(s) * 6.2831853 * r / arms * 0.75;
	float open = smoothstep(0.0, 0.25, t);
	float gone = smoothstep(0.55, 1.0, t);
	float rough = noise(vec2(a * 3.0, r * 8.0) + seed);
	float w = param.z * r * (1.0 - smoothstep(0.55, 0.95 * open + 0.02, r)) * (0.5 + rough) * (1.0 - gone);
	return max(across - w, r - 0.95 * open);
}

float crack(vec2 p, float t) {
	float d = 10.0;
	float reach = clamp(t / 0.15, 0.0, 1.0);
	float thin = 1.0 - smoothstep(0.4, 1.0, t);
	for (int i = 0; i < 10; i++) {
		float fi = float(i);
		if (fi >= param.x) break;
		vec2 q = turn(p, 6.2831853 * (fi + 0.7 * hash(fi + seed)) / param.x);
		float len = (0.55 + 0.4 * hash(fi + seed + 3.0)) * reach;
		float k = clamp(q.x / max(len, 0.01), 0.0, 1.0);
		float mid = jag(q.x * 6.0, seed + fi * 13.0) * 0.09 * smoothstep(0.0, 0.2, q.x);
		float w = param.y * (1.0 - k) * (0.6 + 0.6 * hash(floor(q.x * 6.0) + fi + seed)) * thin;
		d = min(d, max((abs(q.y - mid) - w) * 0.75, max(q.x - len, -q.x)));
	}
	return d + (1.0 - step(0.02, thin)) * 10.0;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float t = progress;
	if (mode == SHARD || mode == FLAME || mode == CROWN) p = turn(p + vec2(0.0, 1.0), spin) - vec2(0.0, 1.0); // leans on its foot
	else if (mode != CIRCLE && mode != SWIRL) p = turn(p, spin);
	float d = 1.0;
	// Interior lines cut into the fill, 0 none .. 1.
	float line = 0.0;
	if (mode == ORB) {
		float a = atan(p.y, p.x);
		d = length(p) - param.x * (0.9 + 0.2 * noise(vec2(cos(a), sin(a)) * 2.5 + vec2(seed, -t * 14.0))) * (1.0 - smoothstep(0.8, 1.0, t));
	} else if (mode == BOLT) d = bolt(p, param.x, param.y, param.z, param.w, t);
	else if (mode == BURST) d = burst(p, t);
	else if (mode == RING) d = ring(p, t);
	else if (mode == STAR) {
		float size = sin(3.14159265 * pow(clamp(t, 0.0, 1.0), 0.6));
		vec2 q = abs(p);
		if (q.y > q.x) q = q.yx;
		d = spike(q, max(0.95 * size, 0.001), param.x * size);
	} else if (mode == CRESCENT) {
		float gone = smoothstep(0.3, 1.0, t);
		float r = length(p);
		d = max(r - 0.9 - 0.03 * jag(atan(p.y, p.x) * 6.0, seed), param.y + gone * (0.95 - param.y) * 0.9 - length(p + vec2(param.x * (1.0 - gone), 0.0)));
	} else if (mode == COLUMN) d = column(p, t);
	else if (mode == SHARD) {
		d = shard(p, t);
		float h = (p.y + 1.0) * 0.5;
		float ridge = p.x - h * param.y * 0.8 + param.x * 0.22;
		line = smoothstep(0.03, 0.0, abs(ridge)) * 0.75 + step(0.0, -ridge) * 0.4;
	} else if (mode == ROCK) {
		d = rock(p, t);
		vec2 q = turn(p, seed);
		float facet = min(abs(q.x + q.y * 0.35 - 0.1), max(abs(q.y - q.x * 0.5 - 0.05), q.x - 0.1));
		line = smoothstep(0.05, 0.015, facet) * 0.9 + step(0.0, q.x + q.y * 0.35 - 0.1) * 0.5;
	} else if (mode == FLAME) d = flame(p, t);
	else if (mode == CROWN) d = crown(p, t);
	else if (mode == CIRCLE) d = circle(p, t);
	else if (mode == CROSS) {
		float size = smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.6, 1.0, t));
		vec2 q = abs(p);
		d = min(max(q.x - param.x * size, q.y - 0.62 * size), max(q.y - param.x * size, q.x - 0.62 * size)) + step(size, 0.01);
	} else if (mode == SWIRL) d = swirl(p, t);
	else if (mode == CRACK) d = crack(p, t);
	else if (mode == SLIVER) {
		float k = clamp((p.y + 1.0) * 0.5, 0.0, 1.0);
		float w = param.x * sin(3.14159265 * pow(k, 1.7)) * (1.0 - smoothstep(0.4, 1.0, t));
		d = abs(p.x) - w + step(w, 0.002);
	}
	float aa = max(fwidth(d), 0.0005);
	// Shapes jump where a loop or an edge ends; keep the outline crisp there.
	aa = min(aa, 0.04);
	float fill = clamp(0.5 - d / aa, 0.0, 1.0);
	float rim = 1.0 - smoothstep(0.0, glow_size * 0.45, -d);
	// The glow never reaches the quad's border, whatever the shape does there.
	vec2 border = abs(UV - 0.5) * 2.0;
	float inside = 1.0 - smoothstep(0.8, 1.0, max(border.x, border.y));
	float near = max(d, 0.0) / glow_size;
	float halo = (exp(-near * 3.2) * 0.8 + exp(-near * near * 2.0) * 0.2) * inside;
	vec3 body = mix(vec3(1.0), edge_color, rim * 0.75);
	body = mix(body, mix(edge_color, glow_color, 0.6), clamp(line, 0.0, 1.0));
	// See-through pieces show the element's color rather than a gray veil.
	body = mix(glow_color, body, opacity);
	// The glow both covers and adds, so it keeps its color over bright grass and still shines at night.
	vec3 light = glow_color * halo * 1.15;
	ALBEDO = mix(light, body, fill) * opacity;
	ALPHA = clamp(mix(halo * 0.82, 1.0, fill) * opacity, 0.0, 1.0);
}
