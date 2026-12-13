shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;

uniform sampler2D base_color_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D expression_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D eyes_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D eyebrows_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D mouth_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool expression_parts_enabled = false;
// v2: glTF TEXCOORD_1 -> UV2, COLOR_0.r -> authored front-face mask.
uniform bool expression_uv_v2 = false;
uniform float expression_mask_threshold = 0.5;
uniform float eyes_row = 0.0;
uniform float eyebrows_row = 0.0;
uniform float mouth_row = 0.0;
uniform bool expression_enabled = false;
uniform vec2 expression_uv_scale = vec2(1.0, 1.0);
uniform vec2 expression_uv_offset = vec2(0.0, 0.0);
uniform bool expression_projected = false;
uniform bool expression_pinned_uv2 = false;
uniform vec4 expression_face_rect = vec4(-0.23, 0.96, 0.46, 0.32);
uniform vec2 expression_atlas_offset = vec2(0.0, 0.0);
uniform vec2 expression_surface_depth = vec2(-1.0, 1.0);
uniform float expression_feature_scale = 1.0;
// Legacy only: R = deepest front-facing (skin) depth over the face rect, normalized
// to expression_surface_depth. Parts are drawn only within the tolerance of it.
uniform sampler2D expression_skin_depth : hint_default_white, filter_linear, repeat_disable;
uniform bool expression_skin_depth_enabled = false;
uniform float expression_skin_tolerance = 0.004;
// CUSTOM0/CUSTOM1 hold bind-pose position/normal so projected features follow skinning.
uniform bool expression_rest_custom = false;
uniform float shadow_band = 0.68;
uniform float middle_band = 0.84;
// 0 = flat albedo with no light bands or received shadows, for textures that
// already paint their own shading (Tripo look). 1 = full toon bands.
uniform float shade_strength = 1.0;
// Soft camera-space modelling light for painted parts in the character editor.
uniform float preview_form_strength : hint_range(0.0, 1.0) = 0.0;
// CUSTOM2.r is the v2 bind-space neck join mask; both parts converge on the same skin and studio tone.
uniform bool neck_join_enabled = false;
varying float neck_join;
// Half the width of the steps between the light bands (in illumination): 0 = hard toon steps; wider steps
// shade an unpainted (untextured) surface smoothly, so its small lumps do not break into patches.
uniform float band_softness = 0.0;
// Cel shading baked into the mesh (the unpainted v2 002 parts, build_v2_base002.py cel_shade): COLOR.g is cut at
// baked_shade_threshold, crisply at any distance, into lit and shadow; the shadow takes baked_shadow_tint times
// the colour (001's painted shadow against its lit skin). A mesh without COLOR reads white, all lit.
uniform bool baked_shade_enabled = false;
uniform float baked_shade_threshold = 0.5;
uniform vec3 baked_shadow_tint = vec3(0.88, 0.8, 0.78);
// The lighter form tone (COLOR.b, cut at the same threshold) inside the lit part: the muscles and the face's planes.
uniform vec3 baked_form_tint = vec3(0.96, 0.93, 0.92);
// Eyebrows drawn from the head's brow coordinates (the v2 002 faces, build_v2_base002.py brow_coords): UV2.x =
// (s + 1) / 3 along the brow (s 0 inner end .. 1 outer end), UV2.y = 0.5 - t / 100 (t mm above its centre line),
// drawn where COLOR.r is set; brow_thickness mm at the inner end, thinning to brow_taper of it at the outer end.
uniform bool brow_enabled = false;
uniform vec3 brow_color : source_color = vec3(0.48, 0.23, 0.16);
uniform float brow_thickness = 1.8;
uniform float brow_taper = 0.45;
// How much the time of day's night_tint (set by field_weather.gd, white by day) darkens this
// material: 0 keeps it as bright at night (the default), 1 takes the full tint.
uniform float night_amount = 0.0;
global uniform vec3 night_tint;
// Skin recolor (character edit): texels that read as skin (warm hue, bright enough, highlights
// included) take skin_color at their own brightness against skin_reference (the base textures'
// average skin tone), so the painted shading stays. Grey cloth, neutral or bluish eye whites and
// dark hair fall outside the mask.
uniform bool skin_recolor_enabled = false;
uniform vec3 skin_reference : source_color = vec3(0.96, 0.83, 0.71);
uniform vec3 skin_color : source_color = vec3(0.96, 0.83, 0.71);
// Per-channel gain on the skin texels (same mask), applied before the recolor: brings a texture whose skin
// was painted in another tone to the others' (the male base body against the faces). 1 leaves it.
uniform vec3 skin_tint = vec3(1.0);
// Hair recolor (character edit, hair parts): every texel takes hair_color at its own brightness against
// hair_reference (the hair texture's median colour), so the painted strands and outlines stay. Texels brighter than
// the reference (highlights, up to ~8x) go towards white on a log scale (hair_highlight at 8x).
uniform bool hair_recolor_enabled = false;
uniform vec3 hair_reference : source_color = vec3(0.29, 0.16, 0.125);
uniform vec3 hair_color : source_color = vec3(0.29, 0.16, 0.125);
uniform float hair_highlight = 0.6;
// Hair gradient (character edit): hair_color taken instead from five stops at 0 / 25 / 50 / 75 / 100 % from
// the root to the tip; the position is UV2.x (character_assembler_v2.gd bakes it on the hair: 0 at the hair's
// top, 1 at its lowest point).
uniform bool hair_gradient_enabled = false;
uniform vec3 hair_gradient_0 : source_color = vec3(0.29, 0.16, 0.125);
uniform vec3 hair_gradient_1 : source_color = vec3(0.29, 0.16, 0.125);
uniform vec3 hair_gradient_2 : source_color = vec3(0.29, 0.16, 0.125);
uniform vec3 hair_gradient_3 : source_color = vec3(0.29, 0.16, 0.125);
uniform vec3 hair_gradient_4 : source_color = vec3(0.29, 0.16, 0.125);

vec3 hair_gradient_at(float t) {
	float x = clamp(t, 0.0, 1.0) * 4.0;
	vec3 c = mix(hair_gradient_0, hair_gradient_1, clamp(x, 0.0, 1.0));
	c = mix(c, hair_gradient_2, clamp(x - 1.0, 0.0, 1.0));
	c = mix(c, hair_gradient_3, clamp(x - 2.0, 0.0, 1.0));
	return mix(c, hair_gradient_4, clamp(x - 3.0, 0.0, 1.0));
}
// The scalp under a hair part (character_assembler_v2.gd): where scalp_mask's R (the hair part's
// scalp_mask.png, in the face base's UV) is set, the skin takes scalp_color, so the sideburns and nape
// show no skin through the strands. After the skin recolor.
uniform bool scalp_enabled = false;
uniform sampler2D scalp_mask : hint_default_black, filter_linear, repeat_disable;
uniform vec3 scalp_color : source_color = vec3(0.36, 0.24, 0.2);

float skin_mask(vec3 c) {
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float saturation = (high - low) / max(high, 1e-4);
	// Hue as a 0-1 fraction of the red-to-yellow sector (skin ~0.3-0.6, yellow 1.0).
	float hue = (c.g - c.b) / max(c.r - low, 1e-4);
	return smoothstep(0.02, 0.06, saturation)
		* smoothstep(0.0, 0.02, c.r - c.g)
		* smoothstep(-0.05, 0.05, hue) * (1.0 - smoothstep(0.70, 0.85, hue))
		* smoothstep(0.12, 0.30, c.r);
}

// Reserved for future palette, expression, emblem, and gameplay effects.
// Keep per-surface ShaderMaterial instances so Head parameters can change independently.
varying vec3 expression_rest_position;
varying vec3 expression_rest_normal;

#include "res://scripts/character_edit/wardrobe.gdshaderinc"
void vertex() {
	dress_position = CUSTOM2.yzw;
	neck_join = neck_join_enabled ? CUSTOM2.r : 0.0;
	// VERTEX is already skinned here; use the baked bind pose when available.
	expression_rest_position = expression_rest_custom ? CUSTOM0.xyz : VERTEX;
	expression_rest_normal = expression_rest_custom ? CUSTOM1.xyz : NORMAL;
}

void fragment() {
	vec4 base = texture(base_color_texture, UV);
	if (skin_recolor_enabled || skin_tint != vec3(1.0)) {
		float mask = skin_mask(base.rgb);
		base.rgb = mix(base.rgb, clamp(base.rgb * skin_tint, 0.0, 1.0), mask);
		if (skin_recolor_enabled) {
			const vec3 LUMA = vec3(0.2126, 0.7152, 0.0722);
			// Highlights brighter than the reference are flattened to it: on darker tones they read as blotches.
			float brightness = min(dot(base.rgb, LUMA) / max(dot(skin_reference, LUMA), 1e-3), 1.0);
			vec3 recolored = clamp(skin_color * brightness, 0.0, 1.0);
			base.rgb = mix(base.rgb, recolored, mask);
		}
	}
	if (hair_recolor_enabled) {
		const vec3 HAIR_LUMA = vec3(0.2126, 0.7152, 0.0722);
		float brightness = dot(base.rgb, HAIR_LUMA) / max(dot(hair_reference, HAIR_LUMA), 1e-4);
		vec3 tone = hair_gradient_enabled ? hair_gradient_at(UV2.x) : hair_color;
		vec3 recolored = tone * min(brightness, 1.0);
		float lift = clamp(log2(max(brightness, 1.0)) / 3.0, 0.0, 1.0);
		base.rgb = mix(recolored, mix(tone, vec3(1.0), hair_highlight), lift);
	}
	if (scalp_enabled) {
		base.rgb = mix(base.rgb, scalp_color, texture(scalp_mask, UV).r);
	}
	if (brow_enabled && brow_thickness > 0.0 && COLOR.r > 0.5) {
		float s = UV2.x * 3.0 - 1.0;
		float t = (0.5 - UV2.y) * 100.0;
		float width = brow_thickness * mix(1.0, brow_taper, clamp(s, 0.0, 1.0))
			* smoothstep(-0.02, 0.1, s) * (1.0 - smoothstep(0.86, 1.0, s));
		float edge = fwidth(t) * 0.75 + 1e-4;
		float brow = 1.0 - smoothstep(-edge, edge, abs(t) - 0.5 * width);
		base.rgb = mix(base.rgb, brow_color, brow * step(1e-3, width));
	}
	if (baked_shade_enabled) {
		float shade = COLOR.g;
		float edge = max(fwidth(shade) * 0.75, 1e-4);
		float lit = smoothstep(baked_shade_threshold - edge, baked_shade_threshold + edge, shade);
		float form_edge = max(fwidth(COLOR.b) * 0.75, 1e-4);
		float form = smoothstep(baked_shade_threshold - form_edge, baked_shade_threshold + form_edge, COLOR.b);
		base.rgb *= mix(baked_shadow_tint, mix(baked_form_tint, vec3(1.0), form), lit);
	}
	if (expression_enabled) {
		vec2 feature_uv = UV * expression_uv_scale + expression_uv_offset;
		if (expression_projected) {
			feature_uv = expression_pinned_uv2 ? UV2 : vec2(
				(expression_rest_position.x - expression_face_rect.x) / expression_face_rect.z,
				1.0 - (expression_rest_position.y - expression_face_rect.y) / expression_face_rect.w
			);
			feature_uv = (feature_uv - vec2(0.5, 0.5)) / expression_feature_scale + vec2(0.5, 0.5);
		}
		bool face_surface = feature_uv.x >= 0.0 && feature_uv.x <= 1.0 && feature_uv.y >= 0.0 && feature_uv.y <= 1.0;
		face_surface = face_surface && (expression_pinned_uv2 || (expression_rest_normal.z > 0.15 && expression_rest_position.z >= expression_surface_depth.x && expression_rest_position.z <= expression_surface_depth.y));
		if (!expression_projected || face_surface) {
			vec2 sample_uv = expression_projected ? feature_uv * vec2(0.5, 0.5) + expression_atlas_offset : feature_uv;
			vec4 expression = texture(expression_texture, sample_uv);
			base.rgb = mix(base.rgb, expression.rgb, expression.a);
		}
	}
	if (expression_parts_enabled) {
		vec2 face_uv = expression_uv_v2 ? UV2 : vec2(
			(expression_rest_position.x - expression_face_rect.x) / expression_face_rect.z,
			1.0 - (expression_rest_position.y - expression_face_rect.y) / expression_face_rect.w
		);
		bool face_surface = face_uv.x >= 0.0 && face_uv.x <= 1.0 && face_uv.y >= 0.0 && face_uv.y <= 1.0;
		if (expression_uv_v2) {
			face_surface = face_surface && COLOR.r > expression_mask_threshold;
		} else {
			face_surface = face_surface && expression_rest_normal.z > 0.15 && expression_rest_position.z >= expression_surface_depth.x && expression_rest_position.z <= expression_surface_depth.y;
			if (expression_skin_depth_enabled) {
				float skin = mix(expression_surface_depth.x, expression_surface_depth.y, texture(expression_skin_depth, face_uv).r);
				face_surface = face_surface && expression_rest_position.z <= skin + expression_skin_tolerance;
			}
		}
		if (face_surface) {
			vec2 clamped_uv = clamp(face_uv, vec2(0.002), vec2(0.998));
			vec4 eyes = texture(eyes_atlas, vec2(clamped_uv.x, (clamped_uv.y + eyes_row) / 8.0));
			vec4 eyebrows = texture(eyebrows_atlas, vec2(clamped_uv.x, (clamped_uv.y + eyebrows_row) / 6.0));
			vec4 mouth = texture(mouth_atlas, vec2(clamped_uv.x, (clamped_uv.y + mouth_row) / 7.0));
			base.rgb = mix(base.rgb, eyes.rgb, eyes.a);
			base.rgb = mix(base.rgb, eyebrows.rgb, eyebrows.a);
			base.rgb = mix(base.rgb, mouth.rgb, mouth.a);
		}
	}
	base.rgb = mix(base.rgb, skin_recolor_enabled ? skin_color : skin_reference, neck_join);
	if (studio_body) base.rgb = dress_surface(base.rgb, skin_recolor_enabled ? skin_color : skin_reference, NORMAL);
	if (preview_form_strength > 0.0) {
		float facing = dot(normalize(NORMAL), normalize(vec3(-0.55, 0.65, 0.65)));
		float strength = mix(preview_form_strength, 0.12, neck_join);
		base.rgb *= mix(1.0 - strength, 1.0, smoothstep(-0.55, 0.85, facing));
	}
	ALBEDO = base.rgb;
	METALLIC = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * mix(1.0, shadow_band, shade_strength) * mix(vec3(1.0), night_tint, night_amount);
}

void light() {
	float energy = clamp(max(max(LIGHT_COLOR.r, LIGHT_COLOR.g), LIGHT_COLOR.b) / PI, 0.0, 1.0);
	float illumination = max(dot(normalize(NORMAL), LIGHT), 0.0) * ATTENUATION * energy * (2.2 / PI) + 0.045;
	float band = illumination >= 0.60 ? 1.0 : (illumination >= 0.28 ? middle_band : shadow_band);
	if (band_softness > 0.0) {
		band = mix(shadow_band, middle_band, smoothstep(0.28 - band_softness, 0.28 + band_softness, illumination));
		band = mix(band, 1.0, smoothstep(0.60 - band_softness, 0.60 + band_softness, illumination));
	}
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3((band - shadow_band) * shade_strength) * mix(vec3(1.0), night_tint, night_amount));
}
