shader_type spatial;
// Lines through space turned to the camera (MagicFxKit.ribbons): lightning, tendrils of dark, threads of light.
//   VERTEX = point on the line, NORMAL = its direction, UV = (side, way along it), UV2 = (half width, delay)
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled, skip_vertex_transform;
#include "fx_common.gdshaderinc"

const int BOLT = 0;
const int TENDRIL = 1;
const int THREAD = 2;

uniform int kind = 0;
uniform vec3 color : source_color = vec3(0.4, 0.5, 1.0);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float draw_time = 0.06; // seconds from one end to the other
uniform float seed = 0.0;
uniform float tail = 0.4;       // THREAD: length of the lit part
uniform float lift = 0.3;

varying float age;

void vertex() {
	age = time - UV2.y;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (kind == TENDRIL) {
		float loose = UV.y * UV.y;
		at += (vec3(sin(time * 5.0 + UV.y * 6.0 + UV2.y * 40.0), sin(time * 4.0 + UV.y * 5.0) * 0.5, cos(time * 4.4 + UV.y * 7.0 + UV2.y * 60.0))) * loose * 0.16;
	}
	vec3 view = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 along = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 side = cross(along, normalize(-view));
	side = length(side) > 0.02 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	VERTEX = view + side * UV.x * UV2.x + normalize(-view) * lift;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float across = abs(UV.x);
	float k = clamp(time / life, 0.0, 1.0);
	float drawn = age / draw_time;
	if (age < 0.0) discard;
	vec3 light;
	float body;
	if (kind == BOLT) {
		float there = smoothstep(UV.y - 0.02, UV.y, drawn);
		// Each stroke flares and dies, trembling.
		float power = exp(-max(age - draw_time, 0.0) * 9.0) * (0.72 + 0.28 * sin(time * 190.0 + seed * 9.0));
		float core = smoothstep(0.15, 0.05, across);
		float near = pow(max(1.0 - across * 1.7, 0.0), 2.5);
		float halo = pow(max(1.0 - across, 0.0), 3.0);
		light = (vec3(1.0) * core * 1.3 + hot * near * 0.9 + color * (near * 0.6 + halo * 1.1)) * power * there * strength;
		body = clamp(core + near * 0.5 + halo * 0.2, 0.0, 1.0) * clamp(power * 1.5, 0.0, 1.0) * there;
	} else if (kind == TENDRIL) {
		float there = smoothstep(UV.y - 0.08, UV.y, drawn);
		float n = texture(noise_map, vec2(UV.x * 0.16 + seed, UV.y * 0.9 - time * 0.75)).g;
		float shut = ramp(0.62, 1.0, k);
		float shape = 1.0 - across - (1.0 - n) * 0.42 - shut * 1.1;
		float inside = smoothstep(0.0, 0.16, shape);
		float rim = inside * (1.0 - smoothstep(0.1, 0.4, shape));
		body = inside * there * 0.96;
		float vein = pow(texture(noise_map, vec2(UV.x * 0.3 + seed * 2.0, UV.y * 1.7 - time * 1.1)).g, 5.0) * inside;
		light = (color * (rim * 1.1 + vein * 1.5) + hot * pow(rim, 3.0) * n) * there * strength;
	} else {
		float head = drawn * (1.0 + tail);
		float lit = smoothstep(head - tail, head, UV.y) * step(UV.y, head);
		float core = smoothstep(0.22, 0.0, across);
		float halo = pow(max(1.0 - across, 0.0), 2.6);
		light = (hot * core + color * halo * 0.8) * lit * strength;
		body = (core * 0.7 + halo * 0.2) * lit;
	}
	ALBEDO = shine(light);
	ALPHA = clamp(body, 0.0, 1.0);
}
