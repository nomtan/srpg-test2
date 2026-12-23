shader_type spatial;
// A crescent of cutting air (MagicFxKit.blade): a hard bright edge in front, its pressure thinning out behind and
// bending what is seen through it.
//   UV = (way along the crescent, 0 at the edge to 1 at the back)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform vec3 color : source_color = vec3(0.4, 0.95, 0.8);
uniform vec3 hot : source_color = vec3(0.95, 1.0, 0.98);
uniform float seed = 0.0;
uniform float strength = 1.0;

void fragment() {
	float k = clamp(time / life, 0.0, 1.0);
	float ends = pow(sin(3.1416 * clamp(UV.x, 0.0, 1.0)), 0.7);
	float n = texture(noise_map, vec2(UV.x * 0.9 + seed, UV.y * 0.35 - time * 1.1)).g;
	float edge = exp(-UV.y * 13.0);
	float wake = pow(1.0 - UV.y, 1.8) * (0.25 + 0.9 * n);
	if (inked > 0.5) {
		// A white crescent thinning to its ends, torn streaks behind it.
		float thick = 0.34 * ends * (1.0 - 0.5 * k);
		edge = cut(thick - UV.y, 0.0);
		wake = cut(n + 0.42 - UV.y * 1.15, 0.5) * 0.62 * (1.0 - 0.35 * UV.y);
		n = 0.0;
	}
	float show = smoothstep(0.0, 0.1, k) * (1.0 - smoothstep(0.72, 1.0, k)) * ends;
	vec3 light = (hot * edge * 1.25 + mix(color, hot, n * 0.6) * wake * 1.0) * show * strength;
	ALBEDO = shine(light);
	ALPHA = clamp((edge * 0.7 + wake * 0.42) * show, 0.0, 1.0);
}
