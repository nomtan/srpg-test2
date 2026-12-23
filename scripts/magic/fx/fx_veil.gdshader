shader_type spatial;
// Dims the scene under a spell so its light has something to shine against: one quad over the whole view, drawn
// before every other transparent thing.
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, blend_mix, fog_disabled;
uniform vec4 color : source_color = vec4(0.01, 0.015, 0.05, 0.0);
uniform vec2 middle = vec2(0.5);
uniform vec3 flash : source_color = vec3(1.0);
uniform float flash_amount = 0.0;

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0); }

void fragment() {
	vec2 off = (SCREEN_UV - middle) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	float away = smoothstep(0.08, 0.85, length(off));
	float dim = color.a * mix(0.62, 1.0, away);
	float burst = flash_amount * (1.0 - smoothstep(0.0, 0.9, length(off)));
	ALBEDO = mix(color.rgb, flash, burst / max(burst + dim, 0.001));
	ALPHA = clamp(dim + burst, 0.0, 1.0);
}
