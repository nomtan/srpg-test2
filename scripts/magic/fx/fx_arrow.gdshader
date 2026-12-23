shader_type spatial;
// An arrow of pure element (MagicFxKit.arrow): bright along its spine, its color burning off the edges.
//   UV = (way along it, 0 nock to 1 tip; 0 shaft, 1 head or feather)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform vec3 color : source_color = vec3(1.0, 0.5, 0.1);
uniform vec3 hot : source_color = vec3(1.0, 0.95, 0.8);
uniform vec3 heart : source_color = vec3(1.0); // what the spine burns to: white, or black for the dark
uniform float solid = 0.75;

varying vec3 local;

void vertex() { local = VERTEX; }

void fragment() {
	float face = clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0);
	float n = texture(noise_map, vec2(local.x * 3.0 + local.z * 2.0, UV.x * 1.4 - time * 2.4)).g;
	float m = texture(noise_map, vec2(local.z * 2.0 + 0.3, UV.x * 0.8 - time * 1.5)).r;
	float open = smoothstep(0.0, 0.12, time);
	float shut = 1.0 - smoothstep(life - 0.05, life, time);
	float rim = pow(1.0 - face, 1.5);
	if (inked > 0.5) {
		face = 0.35 * cut(face, 0.3) + 0.65 * cut(face, 0.62);
		n = cut(n, 0.55) * 0.7;
		rim = 1.0 - cut(1.0 - rim, 0.45);
	}
	vec3 c = mix(mix(color, hot, 0.35 + 0.5 * n), heart, face * face * mix(0.75, 0.55, UV.y));
	c += color * rim * 0.9 + hot * pow(n, 4.0) * 0.8;
	// The feathers fray into the wake.
	float fray = mix(1.0, smoothstep(0.1, 0.45, UV.x + m * 0.45), 1.0 - step(0.5, UV.x));
	float body = open * shut * fray;
	ALBEDO = c * body;
	ALPHA = clamp(body * solid, 0.0, 1.0);
}
