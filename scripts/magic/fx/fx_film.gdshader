shader_type spatial;
// A thin film of light round a unit, a ball of radius 1: clear in the middle, bright where it is seen edge-on, with slow
// light flowing in it. It is drawn from the crown down to the feet and fades as a whole.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(0.4, 0.5, 1.0);
uniform vec3 second : source_color = vec3(0.3, 0.9, 0.9); // what its color turns to toward the feet
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float draw_time = 0.6;
uniform float fade_time = 0.7;
uniform float seed = 0.0;

varying vec3 local;

void vertex() { local = VERTEX; }

void fragment() {
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float down = 0.5 - 0.5 * local.y; // 0 at the crown, 1 at the feet
	float edge = time / draw_time * 1.15;
	float there = smoothstep(edge, edge - 0.12, down);
	float lead = exp(-abs(edge - 0.06 - down) * 20.0) * (1.0 - smoothstep(draw_time, draw_time + 0.25, time));
	float around = atan(local.z, local.x) / TAU;
	float flow = texture(noise_map, vec2(around * 2.0 + seed + time * 0.05, local.y * 0.45 + time * 0.22)).r;
	float fine = texture(noise_map, vec2(around * 3.0 - time * 0.07, local.y * 0.8 + time * 0.35 + seed)).g;
	float rim = pow(1.0 - face, 2.6);
	float sheen = pow(fine, 3.0) * smoothstep(0.35, 0.75, flow);
	float shut = 1.0 - smoothstep(life - fade_time, life, time);
	float fade = soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.25);
	float all = shut * fade * strength;
	vec3 paint = mix(color, second, smoothstep(0.2, 0.95, down + (flow - 0.5) * 0.5));
	vec3 light = (paint * (0.05 + rim * 0.95 + sheen * 0.9) + hot * (pow(rim, 3.0) * 0.55 + sheen * sheen * 0.8)) * there + hot * lead * (0.25 + 0.6 * rim);
	ALBEDO = shine(light * all);
	ALPHA = clamp((rim * 0.4 + sheen * 0.25 + 0.03) * there * all + lead * 0.2 * all, 0.0, 0.8);
}
