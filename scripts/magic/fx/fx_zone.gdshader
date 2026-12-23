shader_type spatial;
// The ground of an element's domain (magic_zone.gd): a sheet draped over it (MagicFxKit.drape), UV -1..1 from its middle.
// It opens from the middle, lies there with its element moving in it and closes in its last seconds.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int FIRE = 0;
const int ICE = 1;
const int THUNDER = 2;
const int EARTH = 3;
const int WATER = 4;
const int WIND = 5;
const int LIGHT_ZONE = 6;
const int DARK = 7;
const int HEAL = 8;
// Where the border runs: the sheet reaches a little past it for its glow.
const float BORDER = 0.88;

uniform int element = 0;
uniform sampler2D ground_map : repeat_disable, filter_linear_mipmap_anisotropic; // G the magic circle, B its halo
uniform vec3 color : source_color = vec3(0.3, 0.6, 1.0);
uniform vec3 hot : source_color = vec3(1.0);
uniform float seed = 0.0;
uniform float lift = 0.35;
uniform float open_time = 0.5;
uniform float floor_amount = 1.0; // 0 leaves the ground bare but for the border and the waves
uniform float close_time = 0.8;
uniform float first_beat = 0.4; // when the first wave runs out, and how long after one the next does
uniform float beat = 2.0;

void vertex() {
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	view.xyz += normalize(-view.xyz) * lift;
	POSITION = PROJECTION_MATRIX * view;
}

vec2 turn(vec2 p, float a) { return vec2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y); }
// Noise wound round the middle: no mipmaps, whose choice breaks where the angle starts over.
vec4 wound(vec2 uv) { return textureLod(noise_map, uv, 1.0); }

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	float open = 1.0 - pow(1.0 - ramp(0.0, open_time, time), 3.0);
	float shut = 1.0 - smoothstep(life - close_time, life, time);
	float at = max(open * BORDER * mix(0.85, 1.0, shut), 0.001);
	float q = r / at; // 0 in the middle, 1 at the border
	float inside = smoothstep(1.0, 0.985, q);
	vec2 np = p * 0.4 + seed;
	float n = texture(noise_map, np * 1.6).r;
	vec3 light = vec3(0.0);
	float body = 0.0;
	if (element == FIRE) {
		vec2 bend = (texture(noise_map, np * 2.0 + vec2(0.0, time * 0.04)).rg - 0.5) * 0.12;
		float seam = 1.0 - smoothstep(0.0, 0.2, texture(noise_map, p * 0.75 + seed + bend).a);
		float flow = texture(noise_map, np * 1.5 - vec2(time * 0.07, time * 0.05)).g;
		float ember = seam * (0.25 + 1.3 * flow) + pow(flow, 3.0) * 0.7;
		body = 0.62;
		light = laid(vec3(0.075, 0.022, 0.012), body) + shine(heat_color(ember * 1.35, color * 0.5, color, hot));
	} else if (element == ICE) {
		float veins = 1.0 - smoothstep(0.0, 0.22, texture(noise_map, p * 1.0 + seed).a);
		float fine = 1.0 - smoothstep(0.0, 0.35, texture(noise_map, p * 2.7 + seed).a);
		float glint = pow(texture(noise_map, p * 5.0 + seed).g, 7.0) * (0.5 + 0.5 * sin(time * 3.0 + n * 40.0));
		body = clamp(0.42 + 0.3 * veins + 0.2 * fine * n, 0.0, 0.9);
		light = laid(mix(color * 0.75, vec3(0.93, 0.98, 1.0), 0.15 + 0.7 * veins + 0.25 * fine), body) + hot * glint * 2.0;
	} else if (element == THUNDER) {
		// Thin arcs that jump to another course many times a second.
		float arcs = 0.0;
		for (int i = 0; i < 2; i++) {
			float jump = floor(time * (9.0 + float(i) * 4.0)) * 0.37 + float(i) * 0.21;
			float w = texture(noise_map, p * (0.55 + 0.3 * float(i)) + vec2(jump, jump * 0.7)).r;
			arcs += pow(1.0 - min(abs(w - 0.5) * 7.0, 1.0), 9.0) * (0.45 + 0.55 * fract(jump * 7.3));
		}
		body = 0.42 + 0.3 * n * q;
		light = laid(vec3(0.045, 0.035, 0.14), body) + shine(color * (arcs * 1.1 + 0.28 * n * q)) + hot * pow(arcs, 2.0) * 0.8;
	} else if (element == EARTH) {
		vec4 c = texture(noise_map, p * 0.62 + seed);
		float seam = 1.0 - smoothstep(0.02, 0.14, c.a);
		float grain = texture(noise_map, p * 3.0).r;
		float glow_flow = 0.45 + 0.8 * texture(noise_map, np * 1.4 + vec2(time * 0.08, 0.0)).g;
		body = 0.72;
		light = laid(mix(vec3(0.24, 0.16, 0.1), vec3(0.45, 0.32, 0.2), c.b * 0.6 + grain * 0.4) * (0.65 + 0.5 * grain), body);
		light = mix(light, vec3(0.04, 0.02, 0.01), seam * 0.75) + shine(mix(color, hot, 0.3) * seam * glow_flow * 0.95);
	} else if (element == WATER) {
		float caustic = pow(1.0 - texture(noise_map, p * 0.8 + vec2(time * 0.06, seed)).a, 4.0) * pow(1.0 - texture(noise_map, p * 1.05 - vec2(time * 0.05, seed)).a, 2.0);
		float wave = pow(0.5 + 0.5 * sin(r * 24.0 - time * 3.2 + n * 5.0), 6.0);
		body = 0.62;
		light = laid(mix(color * 0.32, color * 0.95, wave * 0.45 + n * 0.35), body) + hot * (caustic * 1.15 + wave * 0.16);
	} else if (element == WIND) {
		float s = a * 2.0 + log(r + 0.12) * 0.8 + time * 0.55;
		float streak = smoothstep(0.42, 0.9, wound(vec2(s, r * 0.9 + time * 0.12)).g);
		float thin = smoothstep(0.55, 0.95, wound(vec2(s * 2.0 + 0.3, r * 2.4)).r);
		body = 0.16 + 0.42 * streak + 0.2 * thin;
		light = laid(mix(color * 0.55, hot, streak * 0.55), body) + shine(hot * thin * streak * 0.7);
	} else if (element == LIGHT_ZONE) {
		float rays = pow(wound(vec2(a * 3.0 + time * 0.02, seed + time * 0.03)).r, 2.0) * 1.6;
		float fine = pow(wound(vec2(a * 9.0 - time * 0.03, seed + 0.4)).g, 2.0);
		body = 0.34;
		light = shine(color * (0.3 + 0.75 * rays * (1.1 - q) + 0.35 * fine * q)) + hot * exp(-q * 4.5) * 0.55;
	} else if (element == DARK) {
		float swirl = wound(vec2(a * 2.0 - log(r + 0.1) * 0.7 - time * 0.12, r * 0.6 + time * 0.14)).g;
		float fine = wound(vec2(a * 5.0 - r * 1.2 - time * 0.2, r * 1.3 + time * 0.25)).r;
		body = 0.9;
		light = laid(vec3(0.02, 0.004, 0.035), body) + color * (pow(swirl, 2.6) * 1.5 + pow(fine, 4.0) * 0.6) + hot * pow(swirl, 7.0) * 0.9;
	} else {
		// Petals opening one ring within another.
		float petals = 0.0;
		for (int i = 0; i < 3; i++) {
			float size = 0.36 + 0.27 * float(i);
			float leaf = size * (0.76 + 0.24 * abs(cos((a * 6.2832 + time * (i == 1 ? -0.12 : 0.12)) * (3.0 + float(i)))));
			petals += exp(-abs(q - leaf) * 42.0) + 0.22 * smoothstep(leaf, leaf - 0.3, q) * smoothstep(leaf - 0.6, leaf, q);
		}
		body = 0.36;
		light = shine(color * (0.24 + 0.3 * n + petals * 0.6)) + hot * petals * 0.22 + hot * exp(-q * 5.0) * 0.35;
	}
	if (inked > 0.5 && body > 0.0) {
		// The ground in a few flat steps of its own light.
		float m = max(max(light.r, light.g), max(light.b, 0.001));
		light *= (floor(m * 4.0 + 0.5) / 4.0 + 0.06) / m;
	}
	light *= inside * floor_amount;
	body *= inside * floor_amount;

	// The circle written into it, turning: it fades as soon as the dome stands.
	float written = 1.0 - smoothstep(open_time, open_time + 0.45, time);
	vec2 c = turn(p / (at * 1.13), time * (q > 0.72 ? 0.16 : -0.24));
	vec4 m = texture(ground_map, c * 0.5 + 0.5) * step(max(abs(c.x), abs(c.y)), 1.0) * written * floor_amount;
	light += (mix(color, hot, 0.6) * m.g * 0.72 + color * m.b * 0.34) * inside;
	body = clamp(body + m.g * 0.4 * inside, 0.0, 1.0);

	// The border: a white line, tongues of light licking in and out of it.
	float lick = wound(vec2(a * 6.0 + time * 0.05, r * 0.7 - time * 0.4)).g;
	float lick2 = wound(vec2(a * 11.0 - time * 0.08, r * 0.5 + time * 0.3)).r;
	float line = exp(-abs(r - at) * 85.0);
	float inward = exp(-max(at - r, 0.0) * mix(26.0, 8.0, lick)) * step(r, at);
	float outward = exp(-max(r - at, 0.0) * mix(75.0, 24.0, lick2)) * step(at, r) * smoothstep(1.0, 0.93, r);
	if (inked > 0.5) {
		// Tongues with clean edges leaping in from the line.
		float tongue = cut(0.2 * smoothstep(0.42, 0.85, lick) - max(at - r, 0.0), 0.0) * step(r, at) * step(0.43, lick);
		inward = inward * 0.3 + tongue * 0.55;
	}
	float fresh = 1.0 + 1.1 * exp(-time * 2.6);
	light += (mix(color, hot, 0.75) * line * 1.15 + shine(color * (inward * (0.35 + 0.95 * lick) + outward * (0.3 + 0.8 * lick2)))) * fresh * step(0.01, open);
	body = clamp(body + line * 0.7 + (inward + outward) * 0.22, 0.0, 1.0);

	// A wave runs out from the middle with every blow of the domain.
	float since = time - first_beat;
	since = since < 0.0 ? 9.0 : mod(since, beat);
	float run = 1.0 - pow(1.0 - clamp(since / 0.75, 0.0, 1.0), 2.0);
	float wave_light = exp(-abs(q - run) * 16.0) * (1.0 - run) * inside;
	if (inked > 0.5) {
		float wave_width = 0.05 * (1.0 - run) * (0.5 + 1.1 * wound(vec2(a * 5.0, run * 0.6)).r);
		wave_light = (cut(wave_width - abs(q - run), 0.0) * step(0.001, wave_width) * 0.8 + wave_light * 0.35) * inside * step(run, 0.999);
	}
	light += (color * 0.8 + hot * 0.5) * wave_light;
	body = clamp(body + wave_light * 0.4, 0.0, 1.0);

	ALBEDO = light * shut;
	ALPHA = body * shut;
}
