shader_type spatial;
// The five lines of a song, a band winding round the one it is sung for (MagicFxKit.band).
//   UV = (across the band -1..1, along it 0..1)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.8, 0.3);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float draw_time = 0.9;  // seconds the head takes from one end to the other
uniform float tail = 0.75;      // how much of it is seen at once
uniform float wave = 0.09;      // how far it sways (m)
uniform float seed = 0.0;

void vertex() {
	VERTEX.y += sin(UV.y * 15.0 - time * 5.5 + seed * 6.0) * wave * smoothstep(0.0, 0.12, UV.y);
}

void fragment() {
	float across = UV.x;
	float head = time / draw_time;
	float along = UV.y;
	float there = smoothstep(head, head - 0.03, along) * smoothstep(head - tail - 0.02, head - tail + 0.2, along);
	there *= smoothstep(0.0, 0.05, along) * smoothstep(1.0, 0.9, along) * (1.0 - smoothstep(life - 0.35, life, time));
	float x = (across + 0.8) / 0.4;
	float off = abs(x - clamp(floor(x + 0.5), 0.0, 4.0)) * 0.4;
	float w = max(fwidth(across), 0.002);
	float line = 1.0 - smoothstep(0.018 + w * 0.3, 0.018 + w * 1.4, off);
	float glow = exp(-off * 16.0);
	float lead = exp(-abs(head - along) * 22.0);
	float n = texture(noise_map, vec2(along * 2.2 - time * 0.35 + seed, across * 0.18)).g;
	float veil = (1.0 - across * across) * (0.1 + 0.6 * n * n);
	float pulse = 0.75 + 0.45 * pow(0.5 + 0.5 * sin(along * 24.0 - time * 11.0), 4.0);
	vec3 light = (mix(color, hot, 0.65) * line * pulse * 1.05 + color * (glow * 0.4 + veil * 0.75) + hot * lead * (line + 0.5 * veil)) * there * strength;
	light *= FRONT_FACING ? 1.0 : 0.8;
	ALBEDO = shine(light);
	ALPHA = clamp((line * 0.75 + veil * 0.35 + glow * 0.12) * there * strength, 0.0, 0.9);
}
