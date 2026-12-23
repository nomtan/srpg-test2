shader_type spatial;
// The aura welling up round a caster (magic_fx.gd's charge), on an open cylinder of radius 1 and height 1 (y 0..1):
// broad clear strokes of light that sweep round and climb from the feet, over a thin veil rising between them.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int STROKES = 6;

uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(0.3, 1.0, 0.4);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float cover = 0.12;      // how much it hides: darkness more than light
uniform float seed = 0.0;
uniform float gather = 0.6;      // strokes set out until then (s), and the last of them die away after it
uniform float stroke_life = 0.8;

void vertex() {
	// Narrow at the feet, opening like a calyx.
	VERTEX.xz *= mix(0.72, 1.12, pow(UV.y, 0.7)) * (0.85 + 0.15 * ramp(0.0, 0.3, time));
}

vec4 wound(vec2 uv) { return textureLod(noise_map, uv, 0.5); }

void fragment() {
	float a = UV.x;
	float y = clamp(UV.y, 0.0, 1.0);
	float shut = 1.0 - smoothstep(life - 0.3, life, time);
	float fade = soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.12);
	float grain = wound(vec2(a * 3.0 + seed, y * 1.6 - time * 0.5)).g;
	float power = 0.0;
	float white = 0.0;
	for (int i = 0; i < STROKES; i++) {
		float n = float(i);
		float since = time - n * stroke_life / float(STROKES);
		if (since < 0.0) continue;
		float turn = floor(since / stroke_life);
		if (time - mod(since, stroke_life) > gather) continue;
		float k = fract(since / stroke_life);
		float luck = fract(sin((n + 1.0) * 12.9898 + turn * 78.233 + seed * 37.7) * 43758.5453);
		float luck2 = fract(luck * 57.31);
		float climb = 1.0 - pow(1.0 - k, 1.6);
		// How far this point lies behind the head of the stroke, which leans as it goes round.
		float behind = fract(n * 0.382 + luck * 0.2 + 0.62 * climb - a);
		float tail = mix(0.3, 0.46, luck2) * smoothstep(0.0, 0.25, k);
		float along = smoothstep(0.0, 0.13, behind) * pow(max(1.0 - behind / max(tail, 0.001), 0.0), 1.2);
		float at = 0.03 + climb * mix(0.35, 0.88, luck) - behind * mix(0.25, 0.7, luck2);
		float wide = mix(0.045, 0.1, luck2) * (0.6 + 1.0 * k);
		float off = (y - at) / wide;
		// Keen along its upper edge, frayed below.
		float band = off > 0.0 ? exp(-off * off * 5.0) : exp(-off * off * 0.55) * (0.35 + 0.9 * grain);
		float live = smoothstep(0.0, 0.15, k) * pow(1.0 - k, 0.8);
		power += band * along * live;
		white += (off > 0.0 ? exp(-off * off * 12.0) : exp(-off * off * 3.0)) * along * along * live;
	}
	if (inked > 0.5) {
		// The strokes keep only their full middle: clean shapes, eaten into holes and points, white where they are fullest.
		float hole = textureLod(noise_map, vec2(a * 5.0 - time * 0.12 + seed, y * 1.5 - time * 0.2), 1.0).b;
		float full = power * (0.55 + 0.9 * hole);
		float glow = power;
		power = cut(full, 0.15) * 0.62 + glow * 0.4;
		white = (cut(full, 0.33) * 0.55 + cut(full, 0.6) * 0.8);
	}
	float veil = pow(1.0 - y, 2.2) * pow(wound(vec2(a * 4.0 - seed, y * 0.35 - time * 0.55)).g, 1.6) * 0.5;
	veil *= smoothstep(0.0, 0.25, time) * (1.0 - smoothstep(gather, gather + 0.4, time));
	float all = strength * shut * fade * smoothstep(1.0, 0.85, y);
	power = (power * 1.65 + veil) * all;
	white *= 0.5 * all;
	ALBEDO = shine(color * power + hot * white);
	ALPHA = clamp((power + white) * cover * 2.0, 0.0, 0.9);
}
