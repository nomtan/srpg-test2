shader_type spatial;
// Standing columns, an open cylinder of radius 1 and height 1 (y 0..1): light from above, healing light, a geyser, a whirlwind.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int SHINE = 0;
const int WATER = 1;
const int WIND = 2;

uniform int kind = 0;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(1.0, 0.85, 0.45);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float open_time = 0.1;
uniform float falling = 1.0; // 1 comes down from above, 0 rises
uniform float flare = 0.0;   // wider at the foot
uniform float seed = 0.0;

void vertex() {
	float k = clamp(time / life, 0.0, 1.0);
	float wide = (1.0 - pow(1.0 - ramp(0.0, open_time, time), 3.0)) * (1.0 - pow(ramp(0.5, 1.0, k), 1.6));
	if (kind == WATER) wide = mix(0.75, 1.1, ramp(0.0, 0.5, k));
	if (kind == WIND) {
		// A funnel on a thin foot, its body swaying.
		wide *= mix(0.3, 1.0, pow(UV.y, 0.85)) + 0.05 * sin(UV.y * 17.0 - time * 14.0);
		vec2 sway = vec2(sin(UV.y * 4.5 - time * 7.0 + seed * 6.0), cos(UV.y * 3.7 - time * 6.0 + seed * 9.0)) * 0.2 * UV.y;
		VERTEX.xz = VERTEX.xz * wide + sway;
	} else {
		VERTEX.xz *= wide * (1.0 + flare * pow(1.0 - UV.y, 5.0));
	}
}

void fragment() {
	float k = clamp(time / life, 0.0, 1.0);
	float y = UV.y; // 0 at the foot
	float face = abs(dot(normalize(NORMAL), VIEW));
	float a = UV.x;
	float come = falling > 0.5 ? smoothstep(1.0 - ramp(0.0, open_time, time) * 1.05, 1.02 - ramp(0.0, open_time, time) * 1.05, y + 0.001) : smoothstep(ramp(0.0, open_time * 1.5, time) * 1.1, ramp(0.0, open_time * 1.5, time) * 1.1 - 0.15, y);
	float fade = soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.3);
	vec3 light;
	float body;
	if (kind == SHINE) {
		float n = texture(noise_map, vec2(a * 2.0 + seed, y * 0.25 + time * (falling > 0.5 ? 1.3 : -0.7))).g;
		float streak = texture(noise_map, vec2(a * 6.0 + seed, y * 0.06 + time * (falling > 0.5 ? 0.6 : -0.35))).r;
		float soft_edge = pow(face, 3.0);
		float core = pow(face, 14.0);
		float top = 1.0 - smoothstep(0.45, 1.0, y);
		float shut = 1.0 - smoothstep(0.55, 1.0, k);
		if (inked > 0.5) {
			// Bars of light with clean sides, the widest in the middle.
			core = cut(face + (n - 0.5) * 0.12, 0.93);
			streak = cut(streak, 0.56) * 0.75;
			n = cut(n, 0.55) * 0.45;
			soft_edge = 0.35 * soft_edge + 0.5 * cut(face, 0.55);
		}
		light = (color * soft_edge * (0.08 + 1.1 * streak * streak + 0.75 * n * n) + hot * core * (0.45 + 0.5 * n)) * top * come * shut * strength;
		body = clamp(soft_edge * 0.22 + core * 0.3, 0.0, 1.0) * top * come * shut * min(strength, 1.0);
	} else if (kind == WIND) {
		// Air shows only by what it carries: streaks wound round the funnel, thin toward its middle.
		float turned = a - y * 0.9 + time * 1.9 + seed;
		float n = texture(noise_map, vec2(turned, y * 2.6 + seed - time * 0.35)).g;
		float m = texture(noise_map, vec2(turned * 2.0 + 0.4, y * 7.0 - time * 0.9)).r;
		float shut = ramp(0.55, 1.0, k);
		float foot = smoothstep(0.0, 0.06, y) * (1.0 - smoothstep(0.62, 1.0, y + (m - 0.5) * 0.3));
		float streak = smoothstep(0.42 + shut * 0.4, 0.92, n * 0.6 + m * 0.62);
		if (inked > 0.5) streak = cut(streak, 0.3) * 0.55 + cut(streak, 0.62) * 0.45;
		float rim = pow(1.0 - face, 1.2) * smoothstep(0.05, 0.4, face) * (0.3 + m);
		body = (streak * 0.7 * smoothstep(0.0, 0.3, face) + rim * 0.2) * foot * come * (1.0 - shut * shut);
		light = laid(mix(color * 0.8, hot, streak), body * fade) + shine(hot * pow(streak, 3.0) * 0.5 * foot * come * fade * (1.0 - shut)) * strength;
	} else {
		float n = texture(noise_map, vec2(a * 2.0 + y * 0.35 + seed, y * 0.4 - time * 1.3)).g;
		float m = texture(noise_map, vec2(a * 3.0 - y * 0.2, y * 0.7 - time * 1.9 + seed)).r;
		float tall = sin(3.1416 * clamp(k * 0.92 + 0.08, 0.0, 1.0));
		float edge = smoothstep(0.0, 0.3, tall * 1.1 - y + (m - 0.5) * 0.5);
		float shape = smoothstep(0.28, 0.5, n * 0.6 + m * 0.6 + 0.25 - y * 0.25 - 0.55 * pow(1.0 - face, 3.0)) * edge;
		float foam = smoothstep(0.42, 0.85, n) + smoothstep(0.35, 0.0, y) * 0.5 + (1.0 - face) * 0.3;
		if (inked > 0.5) {
			shape = cut(shape, 0.45);
			foam = 0.4 * cut(foam, 0.35) + 0.6 * cut(foam, 0.8);
			n = cut(n, 0.68) * 0.9;
		}
		body = shape * 0.86;
		light = laid(mix(color * 0.42, mix(color, vec3(1.0), 0.62), clamp(foam, 0.0, 1.0)), body * fade) + shine(hot * pow(n, 5.0) * shape * fade);
	}
	ALBEDO = kind != SHINE ? light : shine(light * fade);
	ALPHA = clamp(body * fade, 0.0, 1.0);
}
