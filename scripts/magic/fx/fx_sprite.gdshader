shader_type spatial;
// Clouds of camera-facing sprites, one MultiMesh each, flown here from their start values:
//   instance basis x = velocity (m/s), y = (size, life, delay), z = (gravity, drag, spin), origin = start
//   INSTANCE_CUSTOM = (seed, growth over life, stretch along the flight, brightness), COLOR = tint and opacity
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled, skip_vertex_transform;
#include "fx_common.gdshaderinc"

const int GLOW = 0;    // soft light
const int SPARK = 1;   // hot streak
const int GAS = 2;     // blast / flame / puff flipbook
const int GLINT = 3;   // thin four-point flare
const int SPLASH = 4;  // water flipbook
const int DROP = 5;    // bead of water
const int RAYS = 6;    // fine needles of light out of one point
const int LEAF = 7;    // torn leaf, tumbling
const int FIRE = 8;    // drawn fire: a flame on the ground (`upright` 1) or a ball in the air

uniform int kind = 0;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap;
uniform vec2 cells = vec2(8.0, 8.0);
uniform vec2 frames = vec2(0.0, 63.0); // first and last frame shown over a sprite's life
uniform float loop_rate = 0.0;         // frames a second instead, round and round
uniform float floor_y = -10000.0;
uniform float lift = 0.0;              // meters drawn nearer the camera
uniform float soft = 0.35;
uniform float cover = 1.0;             // how much gas hides what is behind it
uniform float heat = 1.0;
uniform float upright = 0.0;           // 1: turns about the vertical only and stands on its foot
uniform vec3 soot = vec3(0.24, 0.085, 0.04); // FIRE: what is left where it has gone out
uniform vec3 heat_low : source_color = vec3(0.62, 0.17, 0.03);
uniform vec3 heat_mid : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 heat_high : source_color = vec3(1.0, 0.86, 0.45);

varying float k;
varying flat float spark_seed; // flat: `luck` magnifies the least difference between pixels
varying float bright;
varying vec4 tint;

void vertex() {
	vec3 v = MODEL_MATRIX[0].xyz;
	vec3 shape = MODEL_MATRIX[1].xyz;
	vec3 forces = MODEL_MATRIX[2].xyz;
	float age = time - shape.z;
	k = age / max(shape.y, 0.001);
	spark_seed = INSTANCE_CUSTOM.x;
	bright = INSTANCE_CUSTOM.w;
	tint = COLOR;
	if (k < 0.0 || k >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float drag = max(forces.y, 0.001);
		float gone = (1.0 - exp(-drag * age)) / drag;
		vec3 at = MODEL_MATRIX[3].xyz + v * gone;
		at.y -= 0.5 * forces.x * age * age;
		vec3 speed = v * exp(-drag * age) - vec3(0.0, forces.x * age, 0.0);
		if (at.y < floor_y) { at.y = floor_y; speed.y = 0.0; }
		float size = shape.x * mix(1.0, INSTANCE_CUSTOM.y, 1.0 - (1.0 - k) * (1.0 - k));
		vec3 center = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		vec2 corner = UV * 2.0 - 1.0;
		corner.y = -corner.y;
		vec3 off;
		if (INSTANCE_CUSTOM.z > 0.0) {
			vec3 along = (VIEW_MATRIX * vec4(speed, 0.0)).xyz;
			float flat_speed = length(along.xy);
			vec2 dir = flat_speed > 0.001 ? along.xy / flat_speed : vec2(0.0, 1.0);
			off = vec3((dir * corner.y * (1.0 + INSTANCE_CUSTOM.z * flat_speed) + vec2(dir.y, -dir.x) * corner.x) * size, 0.0);
		} else if (upright > 0.5) {
			vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			// Seen from above a standing sheet would shrink: it leans back to keep most of its height.
			up = normalize(mix(up, vec3(0.0, 1.0, 0.0), 0.45));
			off = vec3(1.0, 0.0, 0.0) * corner.x * size * (spark_seed > 0.5 ? 1.0 : -1.0) + up * (corner.y + (kind == FIRE ? 0.8 : 0.74)) * size;
		} else {
			float a = forces.z * age + (abs(forces.z) > 0.0001 ? spark_seed * 6.283 : 0.0);
			off = vec3(corner.x * cos(a) - corner.y * sin(a), corner.x * sin(a) + corner.y * cos(a), 0.0) * size;
		}
		VERTEX = center + off;
		VERTEX += normalize(-center) * lift;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

vec4 cell(float index, vec2 uv) {
	index = floor(index);
	// By the slope inside the picture: where neighboring pixels fall to different pictures the sheet's own would be far off.
	return textureGrad(sheet, (vec2(mod(index, cells.x), floor(index / cells.x)) + uv) / cells, dFdx(uv) / cells, dFdy(uv) / cells);
}

// Light gathered into a few tones, their borders soft enough to keep the cloud's folds.
float stepped(float x, float steps) {
	float at_step = x * steps;
	return (floor(at_step) + smoothstep(0.3, 0.7, fract(at_step))) / steps;
}

float luck(float n) { return fract(sin(n * 78.233 + spark_seed * 311.7) * 43758.5453); }
float melt(float a, float b, float soft_by) {
	float h = clamp(0.5 + 0.5 * (a - b) / soft_by, 0.0, 1.0);
	return mix(b, a, h) + soft_by * h * (1.0 - h);
}
// How far the noise at `at` lies from its middle, about -1..1; `blur` picks how coarse it is read.
float stir(vec2 at, float blur) { return (textureLod(noise_map, at + spark_seed * vec2(7.3, 3.1), blur).r - 0.5) * 3.2; }

// How deep inside a standing flame a point lies (below 0: outside). Five tongues, each from its own spot on the ground and
// reaching up and falling back in its own time, pulled about by the air that streams up through them: the more the higher.
// Scraps come loose at the top. As it dies it sinks into a few low tongues that gutter.
float flame(vec2 q) {
	float grown = 1.0 - pow(1.0 - clamp(k / 0.16, 0.0, 1.0), 2.0);
	float dying = smoothstep(0.45, 1.0, k);
	float y = (q.y + 0.82) / 1.75;
	float loose = smoothstep(0.0, 0.7, y);
	float rise = time * 0.7;
	q.x += stir(vec2(q.x * 0.07, q.y * 0.13 - rise * 0.45), 4.5) * 0.24 * loose;
	q.x += stir(vec2(q.x * 0.3 + 0.4, q.y * 0.2 - rise * 0.9), 3.5) * 0.13 * loose;
	float f = -1.0;
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		float side = mod(n, 2.0) < 0.5 ? 1.0 : -1.0;
		float reach = 0.5 + 0.5 * sin(time * (5.0 + 2.6 * luck(n)) + 6.28 * luck(n + 5.0));
		float tall = i == 0 ? mix(0.74, 0.98, reach) : i < 3 ? mix(0.36, 0.7, reach) : mix(0.16, 0.36, reach);
		tall *= mix(0.3, 1.0, grown) * (1.0 - 0.68 * dying) * (1.0 - 0.4 * dying * (0.5 + 0.5 * sin(time * 19.0 + n * 2.4)));
		float foot = i == 0 ? 0.0 : side * (i < 3 ? 0.18 + 0.1 * luck(n + 11.0) : 0.34 + 0.12 * luck(n + 11.0));
		float stands_at = y - (luck(n + 17.0) - 0.4) * 0.07;
		float up = stands_at / tall;
		float wide = (i == 0 ? 0.25 : i < 3 ? 0.18 : 0.11) * pow(clamp(1.0 - up, 0.0, 1.0), 0.8) * smoothstep(-0.05, 0.1, stands_at);
		f = melt(f, wide - max(up - 1.0, 0.0) * 0.4 - max(-stands_at, 0.0) - abs(q.x - foot * (1.0 - 0.45 * up)), 0.05);
	}
	f += stir(vec2(q.x * 0.5, q.y * 0.17 - rise), 2.6) * 0.12 * loose;
	f += stir(vec2(q.x * 1.1 + 0.7, q.y * 0.36 - rise * 1.35), 1.6) * 0.055 * (0.45 + loose);
	f -= max(stir(vec2(q.x * 0.22 + 0.2, q.y * 0.42 - rise * 1.15), 3.0) - 0.15, 0.0) * 0.32 * smoothstep(0.4, 0.75, y);
	return f - 0.13 * dying * dying;
}

// A ball of fire going off: a lump of a few swellings with a ragged skin, then torn to scraps that rise.
float fireball(vec2 q) {
	float wide = 1.0 - pow(1.0 - clamp(k * 2.4 + 0.3, 0.0, 1.0), 3.0);
	q.y -= 0.2 * k * k;
	q /= wide;
	vec2 drift = vec2(0.0, -k * 0.16);
	q += vec2(stir(q * 0.2 + drift, 1.0), stir(q * 0.2 + drift + 0.37, 1.0)) * (0.1 + 0.16 * k);
	float f = 0.5 - length(q);
	for (int i = 0; i < 6; i++) {
		float n = float(i);
		float a = 6.2832 * (n + 0.7 * luck(n)) / 6.0;
		f = melt(f, 0.22 + 0.09 * luck(n + 3.0) - length(q - vec2(cos(a), sin(a)) * (0.36 + 0.12 * luck(n + 6.0))), 0.08);
	}
	float worn = smoothstep(0.12, 1.0, k);
	f += stir(q * 0.42 + drift, 1.0) * (0.05 + 0.3 * worn) + stir(q * 1.1 + drift * 1.6, 0.0) * (0.035 + 0.05 * worn);
	return (f - 0.5 * worn * worn - 0.04 * worn) * wide;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float fade = soft > 0.0 ? soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, soft) : 1.0;
	vec3 light = vec3(0.0);
	float body = 0.0;
	if (kind == FIRE) {
		vec2 q = vec2(p.x, -p.y);
		float f = upright > 0.5 ? flame(q) : fireball(q);
		// A flat white heart, and round it fire that cools outward through yellow and orange to a deep red. Cooler seams run
		// into the heart from its edge; in a ball they open as it ages, until only soot is left between the last of the fire.
		float stands = step(0.5, upright);
		float old = (1.0 - stands) * smoothstep(0.1, 0.85, k);
		float high = mix(k, clamp(q.y * 0.6 + 0.45, 0.0, 1.0), stands);
		vec2 flow = mix(q * 0.36 + vec2(0.0, -k * 0.14), q * vec2(0.85, 0.3) - vec2(0.0, time * 0.85), stands);
		flow += vec2(stir(flow * 0.7, 2.5), stir(flow * 0.7 + 0.41, 2.5)) * mix(0.03, 0.0, stands);
		float seam = textureLod(noise_map, flow + spark_seed, 1.8).g;
		float grain = stir(flow * 1.9 + 0.2, 1.2);
		float h = max(f, 0.0) / mix(0.2, 0.12 + 0.12 * high, stands);
		h += grain * mix(0.16, 0.26, stands) - seam * seam * mix(smoothstep(0.04, 0.3, k) + 1.6 * old, 0.75, stands) - old * 0.95 + 0.12;
		h += (1.0 - stands) * 1.3 * (1.0 - smoothstep(0.02, 0.26, k)) * smoothstep(0.0, 0.16, f);
		// It stands on no edge: the foot melts into the light on the ground.
		float foot = mix(1.0, smoothstep(0.0, 0.26, q.y + 0.82 + 0.09 * grain - 0.1 * q.x * q.x), stands);
		h = min(h, mix(h, 1.25, stands)) - (1.0 - foot * mix(1.0, fade, stands)) * 1.2 * stands;
		// Hottest low down; what reaches high or burns last has cooled to orange and red.
		h -= stands * (0.85 * smoothstep(-0.55, 0.75, q.y) + 0.45 * smoothstep(0.55, 1.0, k));
		h = mix(min(h, 0.2), h, smoothstep(0.0, 0.05, f));
		float shape = smoothstep(0.0, mix(0.02 + 0.07 * old, 0.02 + 0.04 * high, stands), f);
		vec3 fire = mix(soot, heat_low * 0.7, smoothstep(-0.7, 0.05, h));
		fire = mix(fire, heat_low, smoothstep(0.0, 0.25, h));
		fire = mix(fire, heat_mid, smoothstep(0.2, 0.55, h));
		fire = mix(fire, mix(heat_mid, heat_high, 0.75), smoothstep(0.55, 0.95, h));
		fire = mix(fire, heat_high, smoothstep(0.97, 1.05, h));
		float inside = smoothstep(1.0, 0.82, max(abs(q.x), abs(q.y)));
		float air = exp(min(f, 0.0) * mix(9.0, 16.0, k)) * (1.0 - shape) * inside * foot;
		shape *= inside * foot * (1.0 - smoothstep(0.7, 1.0, k) * old) * (1.0 - stands * smoothstep(0.88, 1.0, k));
		// Red fire hides little and adds its light, so flames before flames run together instead of cutting each other out.
		float hides = mix(0.35, 1.0, smoothstep(0.86, 1.04, h));
		hides = max(hides, smoothstep(-0.1, -0.7, h) * 0.42);
		light = laid(fire, shape * fade) + heat_low * air * 0.42 * fade * smoothstep(1.0, 0.6, k);
		body = max(shape * hides, air * 0.08);
	} else if (kind == GLOW) {
		float g = max(1.0 - r, 0.0);
		float open = smoothstep(0.0, 0.08, k) * (1.0 - k) * (1.0 - k);
		g = g * g * (3.0 - 2.0 * g);
		float halo = g * g * 0.6;
		float core = pow(g, 12.0);
		if (inked > 0.5) {
			core = cut(1.0 - r / max(0.13 * sqrt(open), 0.001), 0.0) * step(0.002, open) / max(open, 0.25);
			halo *= 0.8;
		}
		light = (tint.rgb * halo + mix(tint.rgb, vec3(1.0), 0.85) * core) * open * bright;
		body = halo * open * 0.3;
	} else if (kind == SPARK) {
		float across = abs(p.x);
		float end = 1.0 - pow(abs(p.y), 2.0);
		float core = max(0.0, 1.0 - across / max(end * 0.35, 0.01));
		float halo = pow(max(1.0 - across, 0.0), 3.0) * end;
		float cool = 1.0 - k;
		if (inked > 0.5) core = cut(end * end * 0.42 * (1.0 - 0.6 * k) - across, 0.0);
		float flick = 0.75 + 0.25 * sin(time * 60.0 + spark_seed * 40.0);
		light = (tint.rgb * halo * 0.7 + mix(tint.rgb, vec3(1.0), 0.55 * cool) * core) * cool * flick * bright;
		body = core * cool * 0.8;
	} else if (kind == GLINT) {
		float pulse = sin(3.1416 * k) * (0.65 + 0.35 * sin(time * 30.0 + spark_seed * 50.0));
		float arms = max(0.0, 1.0 - abs(p.x) * 16.0 * (0.35 + abs(p.y))) * pow(max(1.0 - abs(p.y), 0.0), 2.0)
			+ max(0.0, 1.0 - abs(p.y) * 16.0 * (0.35 + abs(p.x))) * pow(max(1.0 - abs(p.x), 0.0), 2.0);
		float g = pow(max(1.0 - r, 0.0), 6.0);
		if (inked > 0.5) arms = cut(0.055 * pulse - abs(p.x) * abs(p.y) * 2.2 - r * 0.055, 0.0);
		light = (mix(tint.rgb, vec3(1.0), 0.6) * arms + tint.rgb * g + vec3(1.0) * smoothstep(0.12, 0.0, r)) * pulse * bright;
		body = clamp(arms + g, 0.0, 1.0) * pulse * 0.5;
	} else if (kind == GAS) {
		float at = loop_rate > 0.0 ? mod(time * loop_rate + spark_seed * 64.0, 63.0) : mix(frames.x, frames.y, pow(k, 0.75));
		vec4 c = mix(cell(at, UV), cell(min(at + 1.0, 63.0), UV), fract(at));
		float h = c.g * 1.8;
		h = h * h * heat * bright;
		// Folds of the cloud shade the fire inside them, which keeps it round.
		// Nothing ends at the top edge of its picture.
		float lid = smoothstep(0.02, 0.24, UV.y);
		h *= lid;
		if (loop_rate > 0.0) {
			// Standing flames end in a ragged foot, not in the straight edge of the burner.
			float foot = 0.9 - 0.75 * p.x * p.x - 0.05 * sin(p.x * 23.0 + time * 9.0 + spark_seed * 30.0);
			h = pow(max(h, 0.0), 0.75) * smoothstep(0.0, 0.16, foot - UV.y);
			lid *= smoothstep(0.05, 0.3, foot - UV.y);
		} else h *= mix(0.22, 1.35, smoothstep(0.1, 0.85, c.r * 0.75 + c.b * 0.35));
		// Fire breaks up from its cooler edge as it dies.
		float dying = loop_rate > 0.0 ? smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.45, 1.0, k)) : 1.0 - smoothstep(0.75, 1.0, k);
		if (loop_rate > 0.0) h = max(h * mix(0.6, 1.0, dying) - (1.0 - dying) * 1.1, 0.0);
		vec3 fire = heat_color(h, heat_low, heat_mid, heat_high);
		float hide = c.a * lid * cover * tint.a * (loop_rate > 0.0 ? dying : 1.0 - smoothstep(0.35, 1.0, k));
		light = laid(tint.rgb * (0.8 * c.r + 0.38 * c.b + 0.12), hide * fade) + shine(fire * tint.a * (loop_rate > 0.0 ? 1.0 : dying) * fade);
		if (inked > 0.5 && loop_rate > 0.0) {
			// A tongue of flame in three flat tones.
			float y = 1.0 - UV.y;
			float n = textureLod(noise_map, vec2(p.x * 0.22 + spark_seed * 7.0, y * 0.3 - time * 0.75), 1.2).r;
			float lean = (textureLod(noise_map, vec2(spark_seed * 3.0 + time * 0.35, y * 0.2 - time * 0.4), 1.2).r - 0.5) * 0.9 * y;
			float f = 0.62 - abs(p.x + lean) * mix(1.15, 2.6, y) - max(y - 0.25, 0.0) * 0.75 + (n - 0.5) * 1.25;
			f -= smoothstep(0.1, 0.0, y - 0.1 - 0.35 * p.x * p.x) * 0.9;
			f = min(min(f, 0.92 - y * 0.95 - p.x * p.x * 0.9 + (n - 0.5) * 0.5 * (1.0 - y)), 0.9 - abs(p.x)) - (1.0 - dying) * 0.8;
			float in_flame = cut(f, 0.0);
			vec3 flat_fire = mix(heat_low * 1.25, heat_mid, cut(f, 0.14));
			flat_fire = mix(flat_fire, heat_high, cut(f, 0.33));
			light = mix(light, laid(flat_fire, in_flame * fade), inked);
			hide = mix(hide, in_flame, inked);
			fire *= 1.0 - inked;
		} else if (inked > 0.5) {
			// The cloud keeps the billows it was simulated with, read a little coarser and lit in tones, and wears away in
			// wisps from its thin parts instead of fading as a whole.
			vec2 one = vec2(mod(floor(at), cells.x), floor(floor(at) / cells.x));
			vec2 two = vec2(mod(floor(min(at + 1.0, 63.0)), cells.x), floor(floor(min(at + 1.0, 63.0)) / cells.x));
			vec4 b = mix(textureLod(sheet, (one + UV) / cells, 1.0), textureLod(sheet, (two + UV) / cells, 1.0), fract(at));
			float wisp = texture(noise_map, p * 0.45 + spark_seed * 5.0 + vec2(0.0, -time * 0.08)).r;
			float worn = smoothstep(0.25, 1.0, k);
			float solid = smoothstep(0.0, 0.22, b.a * lid * (1.0 - 0.25 * length(p)) - 0.12 - worn * (0.35 + 0.75 * wisp));
			float lit = clamp(b.r * 0.85 + b.b * 0.4, 0.0, 1.0);
			float tone = stepped(lit, 4.0);
			vec3 shade = mix(tint.rgb * tint.rgb * 0.45, tint.rgb * 1.12, tone);
			float hide2 = solid * tint.a * cover;
			vec3 light2 = shade;
			if (heat > 0.0) {
				// Fire in the folds: flat bands from white to ember, sinking into the smoke as it cools.
				float hh = stepped(clamp(h * 0.62, 0.0, 1.0), 5.0) * 1.6;
				vec3 burning = mix(heat_low, heat_mid, smoothstep(0.2, 0.5, hh));
				burning = mix(burning, heat_high, smoothstep(0.62, 0.9, hh));
				burning = mix(burning, vec3(1.0), smoothstep(1.15, 1.5, hh));
				light2 = mix(shade, burning, smoothstep(0.04, 0.2, hh) * (1.0 - 0.75 * smoothstep(0.55, 1.0, k)));
				hide2 = solid;
			}
			light = mix(light, laid(light2, hide2 * fade), inked);
			hide = mix(hide, hide2, inked);
			fire *= 1.0 - inked;
		}
		body = max(hide, clamp(max(fire.r, max(fire.g, fire.b)) * 0.9, 0.0, 1.0) * tint.a);
	} else if (kind == SPLASH) {
		float at = mix(frames.x, frames.y, k);
		vec4 c = mix(cell(at, UV), cell(min(at + 1.0, frames.y), UV), fract(at));
		vec3 water = mix(tint.rgb * 0.3, mix(tint.rgb, vec3(1.0), 0.45), pow(c.g, 1.8));
		float dying = 1.0 - smoothstep(0.8, 1.0, k);
		body = c.a * tint.a * dying * mix(0.62, 0.95, c.g);
		if (inked > 0.5) {
			// Read coarsely, the picture falls into the big shapes of a drawn splash.
			vec4 b = textureLod(sheet, (vec2(mod(floor(at), cells.x), floor(floor(at) / cells.x)) + UV) / cells, 2.6);
			body = cut(b.a, 0.36 + 0.3 * smoothstep(0.6, 1.0, k)) * tint.a * dying;
			water = tones(b.g * 0.72 + b.r * 0.4 - 0.06, tint.rgb, vec3(1.0));
			c.r = 0.0;
		}
		light = laid((water + c.r * 1.1) * bright, body * fade);
	} else if (kind == DROP) {
		float inside = smoothstep(1.0, 0.75, r);
		float gleam = smoothstep(0.35, 0.05, length(p - vec2(-0.3, -0.35)));
		float rim = smoothstep(0.3, 0.95, r) * inside;
		body = inside * 0.75 * (1.0 - smoothstep(0.7, 1.0, k));
		light = laid((tint.rgb * (0.45 + 0.5 * rim) + gleam) * bright, body * fade);
	} else if (kind == LEAF) {
		// It turns edge-on and back as it tumbles.
		float roll = cos(time * 13.0 + spark_seed * 50.0);
		vec2 q = vec2(p.x / max(abs(roll), 0.12), p.y);
		float wide = 0.42 * (1.0 - q.y * q.y) * (1.0 - 0.3 * q.y);
		body = (1.0 - smoothstep(wide - 0.1, wide, abs(q.x))) * (1.0 - smoothstep(0.75, 1.0, k));
		light = laid(tint.rgb * (0.75 + 0.35 * roll) + 0.12 * (1.0 - smoothstep(0.02, 0.07, abs(q.x))), body * fade);
	} else {
		float a = atan(p.y, p.x) / 6.2832 + spark_seed;
		float needle = pow(texture(noise_map, vec2(a * 4.0, spark_seed)).r, 2.5) * 1.8;
		float fine = pow(texture(noise_map, vec2(a * 17.0, spark_seed + 0.37)).g, 3.5) * 2.6;
		float reach = clamp(needle * 0.75 + fine * 0.45, 0.05, 1.0) * smoothstep(0.0, 0.25, k);
		float ray = pow(max(1.0 - r / reach, 0.0), 1.3) * smoothstep(0.02, 0.16, r + k * 0.1) * (fine + 0.3);
		float shut = pow(1.0 - k, 1.7);
		if (inked > 0.5) {
			// A burst of a few long spikes.
			float spike = abs(fract(a * 13.0) - 0.5) * 2.0;
			float luck = fract(sin(floor(a * 13.0) * 12.9 + spark_seed * 78.0) * 43758.5);
			float far = mix(0.16, 0.66, luck * luck) * smoothstep(0.0, 0.2, k);
			float near = far * smoothstep(0.1, 1.0, k) * 0.9;
			ray = cut(min((far - r) / max(far, 0.01), (r - near) / max(far, 0.01) * 3.0 + 0.02) * 0.6 * (1.0 - k * 0.5) - spike, 0.0);
		}
		light = mix(tint.rgb, vec3(1.0), ray * 0.6) * ray * shut * bright;
		body = clamp(ray * shut, 0.0, 1.0) * 0.4;
		if (inked > 0.5) {
			light = mix(tint.rgb, vec3(1.0), 0.75 * (1.0 - cut(r, 0.3))) * ray * sqrt(shut);
			body = clamp(ray, 0.0, 1.0) * 0.75 * sqrt(shut);
		}
	}
	ALBEDO = kind == FIRE || kind == GAS || kind == SPLASH || kind == DROP || kind == LEAF ? light : shine(light * fade * tint.a);
	ALPHA = clamp(body * fade, 0.0, 1.0);
}
