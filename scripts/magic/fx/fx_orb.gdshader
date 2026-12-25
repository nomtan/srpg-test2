shader_type spatial;
// Balls of an element, a unit sphere: they bend the scene behind them (water, dark, the pressure of a blow) or burn.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

const int FIRE = 0;
const int WATER = 1;
const int VOID = 2;   // light circling a black heart
const int BUBBLE = 3; // wave of pressure
const int SHINE = 4;

uniform int kind = 0;
uniform sampler2D screen_map : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 color : source_color = vec3(1.0, 0.4, 0.1);
uniform vec3 hot : source_color = vec3(1.0, 0.9, 0.6);
uniform float strength = 1.0;
uniform float bend = 0.06;
uniform float dimmed = 0.0; // the veil over the scene, which the screen map does not have yet
uniform float fade_time = 0.0; // VOID: seconds before its end over which it thins away

varying vec3 local;

void vertex() {
	local = VERTEX;
	if (kind == WATER || kind == FIRE) {
		float wave = sin(VERTEX.x * 5.0 + time * 13.0) * sin(VERTEX.y * 4.0 + time * 11.0) * sin(VERTEX.z * 5.0 - time * 12.0);
		VERTEX += NORMAL * wave * 0.13;
	}
}

void fragment() {
	float k = clamp(time / life, 0.0, 1.0);
	float face = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float r = sqrt(1.0 - face * face); // 0 in the middle of the disc, 1 at its edge
	vec2 out_dir = normalize(NORMAL.xy + 0.0001);
	vec2 uv = vec2(atan(local.z, local.x) / 6.2832, local.y * 0.35);
	vec3 light;
	float body;
	if (kind == FIRE) {
		float n = texture(noise_map, uv * vec2(3.0, 1.6) + vec2(time * 0.6, -time * 1.2)).g;
		float m = texture(noise_map, uv * vec2(2.0, 2.4) - vec2(time * 0.4, time * 0.9)).r;
		float h = n * 1.4 + m * 0.9 + face * 0.9 - 0.75;
		body = smoothstep(0.0, 0.45, face + (m - 0.5) * 0.7);
		light = heat_color(h * 1.35 * strength, color * 0.45, color, hot) * body;
		if (inked > 0.5) {
			body = cut(face + (m - 0.5) * 0.7, 0.18);
			light = tones(face * 0.75 + (n - 0.4) * 0.75, color, hot) * body;
		}
	} else if (kind == WATER) {
		float n = texture(noise_map, uv * vec2(3.0, 2.0) + vec2(time * 0.5, time * 0.8)).g;
		vec3 behind = textureLod(screen_map, SCREEN_UV - NORMAL.xy * bend * (0.6 + n), 0.0).rgb * (1.0 - dimmed);
		float rim = pow(1.0 - face, 2.0);
		float shine = pow(max(dot(normalize(NORMAL), normalize(vec3(-0.45, 0.6, 0.65))), 0.0), 40.0);
		if (inked > 0.5) {
			n = cut(n, 0.52) * 0.72;
			rim = cut(rim, 0.3);
			shine = cut(shine, 0.3) * 0.8;
		}
		light = behind * mix(vec3(1.0), color, 0.6) * 0.75 + color * (0.18 + 0.5 * n) + mix(color, hot, 0.7) * rim * 0.9 + hot * smoothstep(0.6, 0.9, n) * 0.6 + shine * 1.4;
		body = 1.0;
	} else if (kind == VOID) {
		// Near the edge the scene swings round the hole; inside nothing comes back.
		float pull = pow(clamp(r, 0.0, 1.0), 2.0);
		vec3 behind = textureLod(screen_map, SCREEN_UV - out_dir * bend * (1.0 - pull) * 2.2, 0.0).rgb * (1.0 - dimmed);
		float heart = 0.56;
		float ring = exp(-abs(r - heart - 0.05) * 26.0);
		float a = atan(NORMAL.y, NORMAL.x) / 6.2832;
		float swirl = texture(noise_map, vec2(a * 2.0 + time * 0.9 - r * 0.6, r * 0.8 - time * 0.15)).g;
		float disc = smoothstep(1.0, heart, r) * smoothstep(heart - 0.02, heart + 0.05, r);
		if (inked > 0.5) {
			swirl = mix(swirl, 0.15 + 0.4 * cut(swirl, 0.42) + 0.4 * cut(swirl, 0.6), inked);
			ring = mix(ring, cut(ring, 0.4) * 1.1, inked * 0.7);
		}
		float hole = 1.0 - smoothstep(heart - 0.03, heart + 0.03, r);
		light = behind * (1.0 - hole) * mix(1.0, 0.3, disc);
		light += (hot * ring * (0.5 + swirl) + color * disc * pow(swirl, 1.6) * 2.4) * strength;
		body = 1.0;
		float edge = smoothstep(1.0, 0.93, r);
		if (fade_time > 0.0) edge *= 1.0 - smoothstep(life - fade_time, life, time);
		light = laid(light, edge);
		body *= edge;
	} else if (kind == BUBBLE) {
		float rim = smoothstep(0.78, 0.97, r) * smoothstep(1.0, 0.975, r);
		float shut = pow(1.0 - k, 1.6);
		vec3 behind = textureLod(screen_map, SCREEN_UV - out_dir * bend * rim * shut, 0.0).rgb * (1.0 - dimmed);
		body = rim * shut * 0.8;
		light = laid(behind, body) + shine(mix(color, hot, rim * 0.5) * pow(rim, 4.0) * shut * 0.28 * strength);
		if (inked > 0.5) {
			float line = cut(r, 0.985 - 0.035 * shut) * cut(0.998 - r, 0.0);
			light += (color * pow(r, 7.0) * 0.22 + mix(color, hot, 0.5) * line * 0.75) * shut;
			body = max(body, line * 0.6 * shut);
		}
	} else {
		float n = texture(noise_map, uv * vec2(3.0, 1.5) + vec2(0.0, time * 0.5)).g;
		body = smoothstep(0.0, 0.6, face);
		if (inked > 0.5) {
			body = cut(face, 0.12);
			n = 0.5;
			face = 0.3 * cut(face, 0.12) + 0.3 * cut(face, 0.45) + 0.4 * cut(face, 0.75);
		}
		light = (mix(color, hot, smoothstep(0.2, 0.8, face)) * (0.75 + 0.5 * n) + smoothstep(0.55, 1.0, face)) * body * strength;
	}
	ALBEDO = light;
	ALPHA = clamp(body, 0.0, 1.0);
}
