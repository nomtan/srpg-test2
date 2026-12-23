shader_type spatial;
// Standing columns, an open cylinder of radius 1 and height 1 (y 0..1): light from above, healing light, a geyser.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int SHINE = 0;
const int WATER = 1;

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
	VERTEX.xz *= wide * (1.0 + flare * pow(1.0 - UV.y, 5.0));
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
		light = (color * soft_edge * (0.08 + 1.1 * streak * streak + 0.75 * n * n) + hot * core * (0.45 + 0.5 * n)) * top * come * shut * strength;
		body = clamp(soft_edge * 0.22 + core * 0.3, 0.0, 1.0) * top * come * shut * min(strength, 1.0);
	} else {
		float n = texture(noise_map, vec2(a * 2.0 + y * 0.35 + seed, y * 0.4 - time * 1.3)).g;
		float m = texture(noise_map, vec2(a * 3.0 - y * 0.2, y * 0.7 - time * 1.9 + seed)).r;
		float tall = sin(3.1416 * clamp(k * 0.92 + 0.08, 0.0, 1.0));
		float edge = smoothstep(0.0, 0.3, tall * 1.1 - y + (m - 0.5) * 0.5);
		float shape = smoothstep(0.28, 0.5, n * 0.6 + m * 0.6 + 0.25 - y * 0.25 - 0.55 * pow(1.0 - face, 3.0)) * edge;
		float foam = smoothstep(0.42, 0.85, n) + smoothstep(0.35, 0.0, y) * 0.5 + (1.0 - face) * 0.3;
		body = shape * 0.86;
		light = laid(mix(color * 0.42, mix(color, vec3(1.0), 0.62), clamp(foam, 0.0, 1.0)), body * fade) + shine(hot * pow(n, 5.0) * shape * fade);
	}
	ALBEDO = kind == WATER ? light : shine(light * fade);
	ALPHA = clamp(body * fade, 0.0, 1.0);
}
