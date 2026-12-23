shader_type spatial;
// Clear crystals heaving out of the ground (MagicFxKit.spikes): the scene bent through their facets, flaws glinting
// inside, light pooled white at their roots. They shatter into motes from the tip down.
//   CUSTOM0 = foot and delay, UV = (height along the crystal, its seed), UV2 = (its height, 0)
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform sampler2D screen_map : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 color : source_color = vec3(0.56, 0.8, 1.0);
uniform vec3 deep : source_color = vec3(0.16, 0.36, 0.62);
uniform vec3 hot : source_color = vec3(0.92, 0.98, 1.0);
uniform float clarity = 0.6;     // how much of the scene shows through
uniform float root_light = 1.0;
uniform float break_at = 1.2;    // seconds after its birth a crystal starts to go
uniform float break_time = 0.55;
uniform float grow_time = 0.13;
uniform float dimmed = 0.0; // the veil over the scene, which the screen map does not have yet

varying vec3 local;
varying vec3 facet;
varying float age;

void vertex() {
	age = time - CUSTOM0.w;
	float g = clamp(age / grow_time, 0.0, 1.0);
	float up = 1.0 - pow(1.0 - g, 3.0);
	up += 0.09 * sin(g * 3.1416) * step(g, 0.999);
	vec3 off = VERTEX - CUSTOM0.xyz;
	local = off;
	facet = NORMAL;
	VERTEX = CUSTOM0.xyz + off * vec3(mix(0.55, 1.0, up), up, mix(0.55, 1.0, up));
	if (age < 0.0) VERTEX = CUSTOM0.xyz;
}

void fragment() {
	if (age < 0.0) discard;
	float h = UV.x;
	float s = UV.y;
	vec3 n = normalize(NORMAL);
	float face = clamp(abs(dot(n, VIEW)), 0.0, 1.0);
	// Where the crystal has gone already.
	vec3 w = abs(normalize(facet));
	w /= w.x + w.y + w.z;
	vec2 sx = local.zy * 0.55 + s * 7.0;
	vec2 sz = local.xy * 0.55 + s * 3.0;
	float grain = texture(noise_map, sx).r * w.x + texture(noise_map, sz).r * (1.0 - w.x);
	float gone = ramp(break_at, break_at + break_time, age) * 1.75;
	float left = (1.0 - h) * 0.8 + grain * 0.75 - gone + 0.12;
	if (gone > 0.0 && left < 0.0) discard;
	float burning = gone > 0.0 ? smoothstep(0.16, 0.0, left) : 0.0;

	// Two layers of flaws at different depths slide against each other with the view.
	vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
	vec2 slide = vec2(dot(view, vec3(1.0, 0.0, 0.0)) + dot(view, vec3(0.0, 0.0, 1.0)), view.y);
	vec2 uv = w.x > w.z ? sx : sz;
	float flaw = 1.0 - smoothstep(0.0, 0.14, texture(noise_map, uv * vec2(1.6, 0.75) + slide * 0.12).a);
	float flaw2 = 1.0 - smoothstep(0.0, 0.2, texture(noise_map, uv * vec2(0.8, 0.42) - slide * 0.22 + 0.4).a);
	float cloud = texture(noise_map, uv * 1.3 + slide * 0.3).g;

	vec2 bend = n.xy * 0.045 + (vec2(cloud, grain) - 0.5) * 0.03;
	vec3 behind = textureLod(screen_map, SCREEN_UV + bend, 0.0).rgb * (1.0 - dimmed);
	float rim = pow(1.0 - face, 2.2);
	// Each facet catches the light by its own tilt.
	vec3 world_n = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float lit = 0.5 + 0.5 * dot(world_n, normalize(vec3(-0.5, 0.65, 0.55)));
	if (inked > 0.5) lit = 0.12 + 0.4 * cut(lit, 0.45) + 0.48 * cut(lit, 0.78);
	float shine = pow(max(dot(world_n, normalize(view + normalize(vec3(-0.4, 0.8, 0.45)))), 0.0), 38.0);
	vec3 body = mix(deep, color, 0.15 + 0.75 * lit * lit);
	vec3 c = mix(body, behind * mix(vec3(1.0), color, 0.55) + body * 0.35, clarity * (0.35 + 0.65 * face));
	if (inked > 0.5) {
		// Each facet one flat tone, a few white scratches, a bright edge.
		c = mix(c, body, 0.72);
		flaw = cut(flaw, 0.6) * 0.8;
		flaw2 = 0.0;
		cloud = 0.0;
		rim = cut(rim, 0.3) * 0.7;
		shine = cut(shine, 0.4) * 0.6;
	}
	c += color * (flaw2 * 0.3 + cloud * cloud * 0.3) + hot * flaw * 0.55 * (0.4 + lit);
	c += mix(color, hot, 0.55) * rim * 0.95 + hot * shine * 1.6;
	// Fresh from the ground it is all light, which then sinks back to the root.
	float fresh = exp(-max(age - 0.05, 0.0) * 7.0);
	float root = exp(-h * mix(4.6, 1.6, fresh)) * root_light;
	c = mix(c, hot * 1.15, clamp(root * (0.8 + 0.5 * cloud) + fresh * 0.45, 0.0, 1.0));
	c += ((color + hot) * burning * 1.6 + hot * gone * 0.18) * mix(0.45, 1.0, root_light);
	ALBEDO = c;
	ALPHA = 1.0;
}
