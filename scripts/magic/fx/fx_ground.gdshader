shader_type spatial;
// What a spell leaves on the ground: a sheet draped over it (MagicFxKit.drape), UV -1..1 from its middle.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int SIGIL = 0;   // the magic circle
const int CRACKS = 1;  // broken ground, light welling up
const int SHOCK = 2;   // ring of pressure running out
const int SCORCH = 3;  // burnt ground with embers in it
const int FROST = 4;   // rime creeping out
const int RIPPLE = 5;  // wet ground and rings
const int ABYSS = 6;   // a hole into darkness
const int POOL = 7;    // light lying on the ground
const int WHIRL = 8;   // whirlpool
const int COALS = 9;   // charred ground that goes on glowing, and the light of the fire standing on it

uniform int kind = 0;
uniform sampler2D ground_map : repeat_disable, filter_linear_mipmap_anisotropic; // R cracks, G circle, B its halo, A crack halo
uniform vec3 color : source_color = vec3(0.3, 0.6, 1.0);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float seed = 0.0;
uniform float lift = 0.35;
uniform float quick = 1.0;  // SIGIL: how many times faster it is drawn
uniform vec3 pale : source_color = vec3(0.93, 0.98, 1.0); // FROST: its veins
uniform float plates = 0.0; // CRACKS: 1 breaks the ground into slabs instead of forking

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz += normalize(-view.xyz) * lift;
	POSITION = PROJECTION_MATRIX * view;
}

vec2 turn(vec2 p, float a) { return vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y); }

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	float k = clamp(time / life, 0.0, 1.0);
	float edge = 1.0 - smoothstep(0.86, 1.0, r);
	vec2 np = p * 0.35 + seed;
	vec3 light = vec3(0.0);
	float body = 0.0;
	if (kind == SIGIL) {
		float open = 1.0 - pow(1.0 - ramp(0.0, 0.32, time * quick), 3.0);
		float shut = 1.0 - smoothstep(0.72, 1.0, k);
		vec2 q = turn(p / max(open, 0.01), time * (r / max(open, 0.01) > 0.765 ? 0.55 : -0.8) + (1.0 - open) * 2.0);
		vec4 m = texture(ground_map, q * 0.5 + 0.5) * step(max(abs(q.x), abs(q.y)), 1.0);
		// Drawn round once, a bright head running ahead of the line.
		float written = ramp(0.0, 0.34, time * quick);
		float round_at = fract(a + 0.25 + seed);
		float shown = smoothstep(round_at - 0.02, round_at + 0.02, written * 1.05);
		float head = exp(-abs(round_at - written) * 26.0) * (1.0 - written);
		float power = texture(noise_map, q * 0.4 + vec2(0.0, time * 0.25)).r * 0.7 + 0.6;
		float lines = m.g * shown;
		light = (mix(color, hot, 0.62) * lines * 1.2 + color * m.b * shown * 0.85 * power + hot * head * m.b * 3.0) * shut;
		light += color * exp(-r * 2.6) * 0.22 * open * shut;
		body = clamp(lines * 0.85 + m.b * shown * 0.3 + 0.18 * open * edge, 0.0, 1.0) * shut;
	} else if (kind == CRACKS) {
		float open = 1.0 - pow(1.0 - ramp(0.0, 0.16, time), 2.0);
		vec2 bend = (texture(noise_map, np * 3.0).rg - 0.5) * 0.05;
		vec4 m = texture(ground_map, (turn(p, seed * 6.0) + bend) * 0.5 / 1.05 + 0.5);
		float reach = smoothstep(open * 1.1, open * 1.1 - 0.25, r) * edge;
		float cool = pow(1.0 - k, 1.6);
		float flow = 0.55 + 0.9 * texture(noise_map, np * 2.0 + vec2(time * 0.12, 0.0)).r;
		float n = texture(noise_map, np * 1.6).r;
		float cell = texture(noise_map, p * 0.52 + seed + bend * 0.6).a;
		float inner = smoothstep(0.95, 0.35, r + (n - 0.5) * 0.7);
		float seam = (1.0 - smoothstep(0.02, 0.05 + 0.09 * inner, cell)) * inner;
		float line = mix(smoothstep(0.15, 0.6, m.r), seam, plates) * reach;
		float round_line = mix(m.a, (1.0 - smoothstep(0.0, 0.3, cell)) * inner, plates);
		float heat = clamp(flow * cool * 1.25, 0.0, 1.3);
		if (inked > 0.5) {
			line = cut(line, 0.35);
			heat = (0.35 + 0.4 * cut(heat, 0.3) + 0.4 * cut(heat, 0.65)) * smoothstep(0.0, 0.25, cool);
		}
		light = laid(vec3(0.03, 0.022, 0.018), line) + shine((mix(color, hot, smoothstep(0.55, 1.1, heat)) * line * heat * heat * 1.5 + color * round_line * reach * 0.55 * heat * heat) * strength);
		float gone = 1.0 - smoothstep(0.75, 1.0, k);
		body = clamp(line + round_line * reach * 0.4, 0.0, 0.95) * gone;
		light *= gone;
	} else if (kind == SHOCK) {
		float at = 1.0 - pow(1.0 - k, 2.6);
		float n = texture(noise_map, vec2(a * 3.0, r * 0.35 - time * 0.4 + seed)).g;
		float front = at * 0.96 - (n - 0.4) * 0.1;
		float ahead = smoothstep(front + 0.012, front - 0.008, r);
		float trail = exp(-max(front - r, 0.0) * mix(16.0, 6.0, k));
		float ring = ahead * trail * (0.35 + 1.3 * n);
		float lip = exp(-abs(front - r) * 70.0);
		float shut = pow(1.0 - k, 1.5) * edge;
		light = (color * ring * 0.8 + hot * lip) * shut * strength;
		body = clamp(ring * 0.4 + lip * 0.6, 0.0, 1.0) * shut * min(strength, 1.0);
		if (inked > 0.5) {
			// The wave that runs through a domain (fx_zone.gdshader): one clean ring, uneven in width, wearing thin as it goes.
			float run = 1.0 - pow(1.0 - k, 2.0);
			float q = r / 0.94;
			float width = 0.05 * (1.0 - run) * (0.5 + 1.1 * textureLod(noise_map, vec2(a * 5.0, run * 0.6 + seed), 1.0).r);
			float wave = (cut(width - abs(q - run), 0.0) * step(0.001, width) * 0.8 + exp(-abs(q - run) * 16.0) * (1.0 - run) * 0.35) * edge;
			light = (color * 0.8 + hot * 0.5) * wave * strength;
			body = clamp(wave * 0.4, 0.0, 1.0);
		}
	} else if (kind == SCORCH) {
		float n = texture(noise_map, np * 1.7).r;
		float fine = texture(noise_map, np * 6.0).g;
		float burnt = smoothstep(0.95, 0.25, r + (n - 0.5) * 0.9) * (0.75 + 0.35 * fine);
		float show = ramp(0.0, 0.08, time) * (1.0 - smoothstep(0.55, 1.0, k));
		float ember = pow(fine, 4.0) * smoothstep(0.75, 0.1, r + (n - 0.5) * 0.8) * (0.6 + 0.4 * sin(time * 7.0 + n * 30.0)) * pow(1.0 - k, 1.7);
		if (inked > 0.5) {
			float shape = burnt - 0.28 * fine;
			burnt = cut(shape, 0.3) * 0.6 + cut(shape, 0.55) * 0.3;
			ember = cut(fine, 0.72) * cut(shape, 0.5) * 0.55 * pow(1.0 - k, 1.2);
		}
		body = burnt * show * 0.78 * strength;
		light = laid(vec3(0.012, 0.009, 0.008), body) + shine((color * ember * 3.2 + hot * pow(ember, 2.0) * 3.0) * show);
	} else if (kind == COALS) {
		float n = texture(noise_map, np * 1.7).r;
		float fine = texture(noise_map, np * 5.0).g;
		float out_by = r + (n - 0.5) * 0.75 + (fine - 0.5) * 0.12;
		float char_by = smoothstep(0.86, 0.38, out_by) * ramp(0.0, 0.1, time) * (1.0 - smoothstep(0.7, 1.0, k));
		// Every lump goes cold in its own time; the seams between them stay hot longest, and a breath of air runs over them.
		float lump = texture(noise_map, np * 2.6 + 0.3).b;
		vec2 bent = p + (texture(noise_map, np * 2.2).rg - 0.5) * 0.16 + (texture(noise_map, np * 7.0).rg - 0.5) * 0.05;
		float cell = min(texture(noise_map, bent * 0.8 + seed).a, texture(noise_map, bent * 1.9 + seed * 2.0).a + 0.06);
		float air = texture(noise_map, np * 1.3 + vec2(time * 0.16, time * 0.07)).r;
		float warm = clamp(1.3 - k * 1.75 + (lump - 0.5) * 1.6, 0.0, 1.0) * smoothstep(0.7, 0.2, out_by) * (0.55 + 0.9 * air);
		float glow = warm * (exp(-cell * mix(8.0, 34.0, texture(noise_map, np * 3.1 + 0.6).r)) * 1.1 + 0.3 * smoothstep(0.35, 0.8, fine) * smoothstep(0.2, 0.0, cell));
		vec3 ash = mix(vec3(0.010, 0.008, 0.007), vec3(0.055, 0.047, 0.042), smoothstep(0.3, 0.8, fine) * smoothstep(0.1, 0.6, k));
		float flare = pow(max(1.0 - k * 1.5, 0.0), 0.8) * ramp(0.0, 0.12, time) * (0.85 + 0.15 * sin(time * 17.0 + seed * 9.0) * sin(time * 7.3));
		body = char_by * 0.84;
		light = laid(ash, body) + (color * glow * 1.5 + hot * pow(glow, 2.5) * 1.3) * strength;
		light += color * (exp(-r * 2.6) * 0.42 + 0.05 * n) * flare * edge * strength;
	} else if (kind == FROST) {
		float open = 1.0 - pow(1.0 - ramp(0.0, 0.35, time), 3.0);
		float veins = 1.0 - smoothstep(0.0, 0.32, texture(noise_map, p * 1.1 + seed).a);
		float fine = 1.0 - smoothstep(0.0, 0.4, texture(noise_map, p * 3.3 + seed).a);
		float n = texture(noise_map, np * 2.4).r;
		float reach = smoothstep(open * 1.0, open * 0.5, r + (n - 0.45) * 0.55 - veins * 0.09) * edge;
		float show = 1.0 - smoothstep(0.6, 1.0, k + (n - 0.5) * 0.2);
		if (inked > 0.5) {
			reach = cut(reach, 0.3);
			veins = cut(veins, 0.55);
			fine = cut(fine, 0.8);
		}
		float rime = reach * (0.42 + 0.35 * veins + 0.3 * fine * n);
		body = clamp(rime, 0.0, 0.9) * show;
		light = laid(mix(color, pale, 0.35 + 0.6 * veins), body) + shine(hot * exp(-r * 5.0) * pow(1.0 - k, 4.0));
	} else if (kind == RIPPLE) {
		float show = ramp(0.0, 0.1, time) * (1.0 - smoothstep(0.55, 1.0, k));
		float n = texture(noise_map, np * 2.0).r;
		float wet = smoothstep(1.0, 0.3, r + (n - 0.5) * 0.6);
		float wave = 0.0;
		for (int i = 0; i < 3; i++) {
			float age = time - float(i) * 0.14;
			float at = 1.0 - exp(-max(age, 0.0) * 2.4);
			wave += exp(-pow((r - at * 0.95 + (n - 0.5) * 0.05) * 26.0, 2.0)) * step(0.0, age) * (1.0 - at) * 1.6;
		}
		float caustic = pow(1.0 - texture(noise_map, p * 0.9 + vec2(time * 0.12, seed)).a, 5.0) * pow(1.0 - texture(noise_map, p * 1.15 - vec2(time * 0.1, seed)).a, 2.0);
		if (inked > 0.5) {
			wave = cut(wave, 0.32) * 0.95;
			caustic = cut(caustic, 0.3) * 0.5;
			wet = cut(wet, 0.4) * 0.9;
		}
		body = clamp(wet * 0.45 + wave * 0.7, 0.0, 0.9) * show * edge;
		light = laid(mix(color * 0.35, color, clamp(wave, 0.0, 1.0)), body) + shine((hot * wave * 0.75 + hot * caustic * wet * 0.8) * show * edge);
	} else if (kind == ABYSS) {
		float open = (1.0 - pow(1.0 - ramp(0.0, 0.45, time), 3.0)) * (1.0 - pow(ramp(0.74, 1.0, k), 2.0));
		float n = texture(noise_map, vec2(a * 2.0 + time * 0.12, r * 0.5 - time * 0.25)).r;
		float n2 = texture(noise_map, vec2(a * 3.0 - r * 1.5 + time * 0.35, r * 0.8 + time * 0.3)).g;
		float at = open * 0.9 + (n - 0.5) * 0.2 * open;
		float hole = smoothstep(at, at - 0.1, r) * step(0.01, open);
		float rim = exp(-abs(r - at) * 17.0) * open;
		float arms = pow(n2, 2.2) * smoothstep(0.08, at, r) * hole;
		if (inked > 0.5) {
			hole = mix(hole, cut(hole, 0.5), inked);
			rim = mix(rim, cut(rim, 0.68 * max(open, 0.01) + 0.05) * 0.8 * open, inked * 0.7);
			arms = mix(arms, cut(arms, 0.24) * 0.6, inked);
		}
		body = clamp(hole * 0.97 + rim * 0.75, 0.0, 1.0) * edge;
		light = (color * (rim * (0.7 + 1.6 * n2) + arms * 1.2) + hot * pow(rim, 3.0) * (0.3 + n2)) * edge * strength;
	} else if (kind == POOL) {
		float show = smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.35, 1.0, k));
		float rays = 0.7 + 0.6 * texture(noise_map, vec2(a * 4.0 + seed, time * 0.12)).r;
		float g = pow(max(1.0 - r, 0.0), 2.0);
		light = (color * g * rays + hot * pow(max(1.0 - r * 1.9, 0.0), 2.0)) * show * strength;
		body = g * show * 0.35;
	} else {
		float open = ramp(0.0, 0.3, time) * (1.0 - smoothstep(0.7, 1.0, k));
		float s = a * 3.0 + log(r + 0.06) * 1.5 + time * 1.6;
		float n = texture(noise_map, vec2(s / 3.0, r * 0.6 + time * 0.5)).g;
		float streak = smoothstep(0.35, 0.95, n) * smoothstep(0.02, 0.3, r);
		float water = smoothstep(1.0, 0.7, r + (n - 0.5) * 0.25);
		if (inked > 0.5) {
			streak = 0.45 * cut(streak, 0.25) + 0.5 * cut(streak, 0.6);
			water = cut(water, 0.4);
		}
		body = water * open * 0.85;
		light = laid(mix(color * 0.28, mix(color, vec3(1.0), 0.45), streak * 0.95), body) + shine(hot * pow(streak, 3.0) * open * water * 0.5);
	}
	ALBEDO = kind == COALS || kind == SCORCH || kind == CRACKS || kind == FROST || kind == RIPPLE || kind == WHIRL ? light : shine(light);
	ALPHA = clamp(body, 0.0, 1.0);
}
