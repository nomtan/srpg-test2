shader_type spatial;
// Enemy look: the painted Tripo texture shown flat (as character_toon with shade_strength = 0),
// plus a per-instance dissolve that burns the model away into dust from glowing edges. The time
// of day's night_tint (set by field_weather.gd, white by day) darkens it at night; the burning
// edge keeps its glow.
render_mode unshaded;

uniform sampler2D base_color_texture : source_color, filter_linear_mipmap, repeat_enable;
// Edge glow while dissolving.
uniform vec3 ember_color : source_color = vec3(1.0, 0.52, 0.22);
uniform float ember_width = 0.08;
// Noise cells per metre of model space.
uniform float noise_scale = 18.0;
global uniform vec3 night_tint;
// 0 = whole, 1 = gone. Set per mesh with set_instance_shader_parameter, so instances sharing
// this material dissolve independently.
instance uniform float dissolve = 0.0;
// Eyelids over painted eyes, for models that record their eyes in UV2 (enemy_chimera.py eyelids):
// 40 x head + across, up, -1 to 1 within the eye. How far each head's lids are shut, 0 to 1.
instance uniform vec3 lids = vec3(0.0);
uniform vec3 lid_colors[3] : source_color;

#include "orc_face.gdshaderinc"

varying vec3 model_position;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	// Skinned, so the pattern stays on the body as it moves.
	model_position = VERTEX;
}

// The upper lid comes down over the eye as far as its lower rim, with a dark lash line along its edge.
vec3 with_lids(vec3 color, vec2 at) {
	int head = int(round(at.x / 40.0));
	if (head < 1 || head > 3) {
		return color;
	}
	float shut = lids[head - 1];
	vec2 eye = vec2(at.x - 40.0 * float(head), 1.0 - at.y);
	float reach = length(eye);
	if (shut <= 0.0 || reach > 1.2) {
		return color;
	}
	float rim = sqrt(max(1.0 - eye.x * eye.x, 0.0));
	float edge = mix(rim * 1.1, -rim * 0.72, shut);
	vec3 lid = lid_colors[head - 1] * (0.86 + 0.22 * smoothstep(-0.7, 0.5, eye.y - edge * 0.5));
	lid = mix(lid, lid_colors[head - 1] * 0.12, 1.0 - smoothstep(0.10, 0.30, eye.y - edge));
	float cover = smoothstep(-0.12, 0.0, eye.y - edge) * (1.0 - smoothstep(1.0, 1.2, reach));
	// Shut, what is left of the eye below the lash line is skin as well.
	vec3 below = mix(color, lid_colors[head - 1] * 0.8, smoothstep(0.75, 1.0, shut) * (1.0 - smoothstep(1.0, 1.2, reach)));
	return mix(below, lid, cover);
}

void fragment() {
	vec3 color = texture(base_color_texture, UV).rgb;
	// Heads 4 and 5 are no heads but an orc's face and tusks (enemy_orc_face.py).
	if (UV2.x > 140.0) {
		vec2 at = vec2(UV2.x, 1.0 - UV2.y);
		vec3 shown = OUTPUT_IS_SRGB ? color : pow(color, vec3(1.0 / 2.2));
		shown = at.x > 180.0 ? orc_tusk(at - vec2(200.0, 0.0)) : orc_face(shown, (at - vec2(160.0, 0.0)) / 50.0, lids.x);
		color = OUTPUT_IS_SRGB ? shown : pow(shown, vec3(2.2));
	} else {
		color = with_lids(color, UV2);
	}
	color *= night_tint;
	if (dissolve > 0.0) {
		float n = noise(model_position * noise_scale) * 0.65 + noise(model_position * noise_scale * 2.7) * 0.35;
		float threshold = dissolve * (1.0 + ember_width) - ember_width * 0.5;
		if (n < threshold) {
			discard;
		}
		// Ashen as it goes, glowing at the burning edge.
		color = mix(color, vec3(dot(color, vec3(0.3, 0.59, 0.11))) * 0.6, clamp(dissolve * 2.0, 0.0, 1.0));
		color = mix(color, ember_color * 1.6, 1.0 - smoothstep(threshold, threshold + ember_width, n));
	}
	ALBEDO = color;
}
