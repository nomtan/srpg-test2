shader_type spatial;
// Character v2 eye plate (character-creator-design-v1.md 5.3; built by
// tools/asset_gen/character_pipeline/v2_eyes.py). Drawn flat like the face (character_toon.gdshader with
// shade_strength 0): the texture's own paint, darkened by the night like the rest of the character.
// eye_texture: one expression (open, closed, ...), RGBA with alpha = the eye's shape; where it is clear the
// face's cavity shows through. iris_mask (R): where eye_color tints the painted iris, at its own brightness.
render_mode unshaded, cull_back, depth_draw_opaque, ambient_light_disabled, specular_disabled;

uniform sampler2D eye_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D iris_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec3 eye_color : source_color = vec3(0.3, 0.5, 0.85);
// How much of eye_color replaces the painted iris (0 keeps the paint as it is).
uniform float tint_strength : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
uniform float night_amount = 1.0;
global uniform vec3 night_tint;

void fragment() {
	vec4 base = texture(eye_texture, UV);
	float mask = texture(iris_mask, UV).r * tint_strength;
	const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
	// The iris is painted in greys (light at the bottom, a dark rim and pupil): eye_color at that brightness,
	// a little brighter so a mid grey shows the colour itself.
	vec3 tinted = clamp(eye_color * dot(base.rgb, LUMA) * 1.45, 0.0, 1.0);
	vec3 color = mix(base.rgb, tinted, mask);
	ALBEDO = color * mix(vec3(1.0), night_tint, night_amount);
	ALPHA = base.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
