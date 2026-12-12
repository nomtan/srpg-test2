shader_type spatial;
// Character v2 eye plate (character-creator-design-v1.md 5.3; built by
// tools/asset_gen/character_pipeline/v2_eyes.py). Drawn flat like the face (character_toon.gdshader with
// shade_strength 0): the texture's own paint, darkened by the night like the rest of the character.
// eye_texture: one expression (open, closed, ...), RGBA with alpha = the eye's shape; where it is clear the
// face's cavity shows through. iris_mask R: where eye_color tints the painted iris, at its own brightness;
// G: the lashes by length, the lash length (0..1) from which the texel is lash (1: never). lash_length (the
// edit screen's まつ毛, 0 none .. 1 long) draws lash_color wherever it reaches G.
render_mode unshaded, cull_back, depth_draw_opaque, ambient_light_disabled, specular_disabled;

uniform sampler2D eye_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D iris_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 eye_color : source_color = vec3(0.3, 0.5, 0.85);
// How much of eye_color replaces the painted iris (0 keeps the paint as it is).
uniform float tint_strength : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform bool soft_edges = false;
uniform float lash_length : hint_range(0.0, 1.0) = 0.0;
uniform float lid_closure : hint_range(0.0, 1.0) = 0.0;
// v2_eyes.EYE lash_color (the upper line's colour).
uniform vec3 lash_color : source_color = vec3(0.07, 0.05, 0.05);
uniform float night_amount = 1.0;
global uniform vec3 night_tint;

void fragment() {
	vec4 base = texture(eye_texture, UV);
	vec2 masks = texture(iris_mask, UV).rg;
	if (lid_closure > 0.0) {
		// Bring the painted lid and lashes down to the bowed closed line. The
		// visible iris samples its original position underneath the moving lid.
		float u = (UV.x - 0.5) * 2.6;
		float lid_y = 0.684 - 0.095 * u - 0.195 * u * u;
		vec2 lid_uv = vec2(UV.x, lid_y + (UV.y - lid_y) / mix(1.0, 0.14, lid_closure));
		vec4 lid = texture(eye_texture, lid_uv);
		vec2 lid_masks = texture(iris_mask, lid_uv).rg;
		bool opening = lid_masks.r > 0.01 || max(lid.r, max(lid.g, lid.b)) > 0.45;
		if (!opening) {
			base.rgb = lid.rgb;
			masks.r = lid_masks.r;
		}
		base.a = lid.a;
		masks.g = lid_masks.g;
	}
	float mask = masks.r * tint_strength;
	// Half a level (v2_eyes.LASH_LEVELS 28) of slack for the 8-bit G; nothing at length 0.
	float lash = lash_length > 0.0 && masks.g < 0.999 && masks.g <= lash_length + 0.018 ? 1.0 : 0.0;
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	// The iris is painted in greys (light at the bottom, a dark rim and pupil): eye_color at that brightness,
	// a little brighter so a mid grey shows the colour itself.
	vec3 tinted = clamp(eye_color * dot(base.rgb, LUMA) * 1.45, 0.0, 1.0);
	vec3 color = mix(mix(base.rgb, tinted, mask), lash_color, lash);
	ALBEDO = color * mix(vec3(1.0), night_tint, night_amount);
	float coverage = max(base.a, lash);
	// The supersampled artwork already carries the fine lid line's coverage.
	ALPHA = soft_edges ? coverage : step(alpha_cut, coverage);
	if (ALPHA < 0.004) { discard; }
}
