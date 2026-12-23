shader_type spatial;
// The orb of an element set down in a domain (magic_zone.gd): a white heart in a clear shell lit along its flanks, dark
// veins of the element drifting between them. One quad turned to the camera; the ball fills 1 / SPREAD of it, the rest is glow.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled, skip_vertex_transform;
#include "fx_common.gdshaderinc"

const float SPREAD = 2.6;

uniform vec3 color : source_color = vec3(0.4, 0.9, 0.3);
uniform vec3 hot : source_color = vec3(1.0);
uniform vec3 vein : source_color = vec3(0.02, 0.08, 0.03);
uniform float veins = 0.8;
uniform float flow = 0.1;
uniform float hollow = 0.0;  // 1: the heart is black and light runs round it
uniform float flicker = 0.0;
uniform float seed = 0.0;
uniform float close_time = 0.8;
uniform float first_beat = 0.4;
uniform float beat = 2.0;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec2 corner = UV * 2.0 - 1.0;
	VERTEX = center + vec3(corner.x, -corner.y, 0.0) * size * SPREAD;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * SPREAD;
	p.y = -p.y;
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2832;
	float shut = smoothstep(life - close_time, life, time);
	float since = time - first_beat;
	float pulse = since < 0.0 ? 0.0 : exp(-mod(since, beat) * 3.5);
	float breath = (1.0 + 0.07 * sin(time * 2.6) + 0.55 * pulse) * (1.0 - flicker * (0.5 + 0.5 * sin(time * 47.0) * sin(time * 31.0)));
	float ball = smoothstep(1.0, 0.975, r);
	// Veins branch out from the heart, wound by the slow turning of the ball. Lod kept: the angle starts over.
	float bulge = asin(clamp(r, 0.0, 1.0)) / 1.5708;
	float bent = (textureLod(noise_map, p * 0.28 + seed + vec2(time * flow * 0.4, 0.0), 0.0).r - 0.5) * 0.5;
	float wind = a + bent * 0.55 + bulge * 0.18 + time * flow * 0.25;
	// They are the lines along which the noise crosses its middle: threads that fork and close again.
	float n = textureLod(noise_map, vec2(wind * 2.0 + seed, bulge * 0.3 - time * flow * 0.5), 1.0).r;
	float m = textureLod(noise_map, vec2(wind * 4.0 - seed, bulge * 0.45 + time * flow * 0.3), 1.0).r;
	float thick = mix(5.0, 11.0, bulge);
	float dark = max(pow(max(1.0 - abs(n - 0.5) * thick, 0.0), 0.8), pow(max(1.0 - abs(m - 0.52) * thick * 1.5, 0.0), 0.9) * 0.8);
	dark *= smoothstep(0.2, 0.42, r) * smoothstep(1.0, 0.88, r) * veins;
	dark = min(dark * 1.4, 1.0);
	// The shell: thin light along the edge, strongest on two flanks.
	float flank = pow(abs(cos((a - 0.03) * 6.2832)), 3.0) * (cos(a * 6.2832) < 0.0 ? 1.0 : 0.75);
	float shell = (pow(min(r, 1.0), 14.0) * (0.25 + 1.5 * flank) + pow(min(r, 1.0), 5.0) * (0.12 + 0.25 * flank)) * ball;
	float glow = pow(max(1.0 - r * 0.92, 0.0), 1.5);
	float heart = exp(-r * r * 15.0);
	float needle = pow(textureLod(noise_map, vec2(a * 5.0 + seed, time * 0.05), 1.0).r, 3.0) * exp(-r * 3.2);
	if (inked > 0.5) {
		// Rings of flat tone, forked lines instead of veins, a drawn outline.
		dark = 0.0;
		glow = 0.12 + 0.2 * cut(glow, 0.2) + 0.26 * cut(glow, 0.42 + (n - 0.5) * 0.3);
		glow *= ball;
		heart = cut(0.33 + 0.07 * (n - 0.5) * 2.0 - r, 0.0) * 0.62;
		float jump = floor(time * mix(3.0, 12.0, step(0.25, flow)));
		float lines = textureLod(noise_map, vec2(wind * 2.0 + seed + jump * 0.31, bulge * 0.42 + jump * 0.17), 0.0).a;
		needle = stroke(lines, 1.0 + 3.0 * (1.0 - bulge), VIEWPORT_SIZE.y) * step(r, 0.97) * 0.9;
		shell = (cut(r, 0.955 - 0.05 * flank) * 0.85 + pow(min(r, 1.0), 6.0) * 0.18) * ball;
	}
	vec3 light = color * (glow * 1.05 + 0.1 * ball + needle * 0.9) * breath;
	light += mix(color, hot, 0.85) * heart * 1.5 * breath + vec3(1.0) * smoothstep(0.24, 0.05, r) * breath;
	light = mix(light, vein, dark * 0.86);
	light += mix(color, hot, 0.45) * shell * (0.9 + 0.6 * pulse);
	float body = max(ball * (0.3 + glow * 0.55 + shell * 0.4), dark * 0.85);
	if (hollow > 0.0) {
		float hole = (1.0 - smoothstep(0.3, 0.36, r)) * hollow;
		float ring = exp(-abs(r - 0.37) * 20.0) * hollow;
		light = mix(light, vec3(0.012, 0.0, 0.02), hole) + (hot * ring + color * ring * 0.6) * breath;
		body = max(body, hole);
	}
	// Glow past the ball.
	float outside = pow(max(1.0 - r / SPREAD, 0.0), 3.0);
	light += color * outside * (1.0 - ball) * 0.62 * breath;
	body = max(body, outside * (1.0 - ball) * 0.12);
	// It goes in a flash of white.
	light = mix(light, hot * (glow + shell) * 1.3, shut * 0.7);
	float left = 1.0 - shut * shut;
	ALBEDO = shine(max(light, vec3(0.0))) * left;
	ALPHA = clamp(body, 0.0, 1.0) * left;
}
