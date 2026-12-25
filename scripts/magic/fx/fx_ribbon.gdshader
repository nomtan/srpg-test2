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
uniform float tip = 0.0;        // THREAD: 1 runs out to a point at its head too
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

float chance(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
// Straight from one random knot to the next.
float knots(float x, float which) { return mix(chance(floor(x) + which * 7.31), chance(floor(x) + 1.0 + which * 7.31), fract(x)); }
float edge_at(float x, float which) {
	float broad = knots(x, which);
	return 0.045 + 0.5 * smoothstep(0.42, 0.95, broad) + 0.05 * knots(x * 3.0, which + 3.0);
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
		if (inked > 0.5) {
			// White shapes cut with straight edges: each side runs from knot to knot on its own, thin most of the way and
			// broad here and there, hollow where both bulge. It flickers from one drawing to the next and is torn as it dies.
			float frame = floor(time * 15.0) + seed * 50.0;
			float dying = 1.0 - clamp(power * 1.9, 0.0, 1.0);
			float left = edge_at(UV.y * 9.0, frame);
			float right = edge_at(UV.y * 9.0 + 0.37, frame + 31.0);
			float torn = knots(UV.y * 13.0, frame + 77.0);
			float keep = smoothstep(0.0, 0.3, torn + 0.3 - dying * 1.25);
			left *= keep * (1.0 - 0.45 * dying);
			right *= keep * (1.0 - 0.45 * dying);
			float inside = min(right - UV.x, UV.x + left);
			float some = step(0.012, left + right);
			float white = cut(inside, 0.0) * some;
			// A sliver left open in the broadest places.
			float open_at = (right - left) * 0.5 + (knots(UV.y * 17.0, frame + 5.0) - 0.5) * 0.12;
			white *= 1.0 - cut((left + right - 0.62) * 0.3 - abs(UV.x - open_at), 0.0);
			float rim = cut(inside, -0.03) * some;
			float glow = exp(-max(-inside, 0.0) * 5.5) * some * pow(max(1.0 - across, 0.0), 0.8);
			light = (vec3(1.0) * white + mix(color, hot, 0.35) * max(rim - white, 0.0) + color * glow * 0.85) * there * strength;
			body = clamp(rim + glow * 0.3, 0.0, 1.0) * there;
		} else {
		light = (vec3(1.0) * core * 1.3 + hot * near * 0.9 + color * (near * 0.6 + halo * 1.1)) * power * there * strength;
		body = clamp(core + near * 0.5 + halo * 0.2, 0.0, 1.0) * clamp(power * 1.5, 0.0, 1.0) * there;
		}
	} else if (kind == TENDRIL) {
		float there = smoothstep(UV.y - 0.08, UV.y, drawn);
		float n = texture(noise_map, vec2(UV.x * 0.16 + seed, UV.y * 0.9 - time * 0.75)).g;
		float shut = ramp(0.62, 1.0, k);
		float shape = 1.0 - across - (1.0 - n) * 0.42 - shut * 1.1;
		float inside = smoothstep(0.0, 0.16, shape);
		float rim = inside * (1.0 - smoothstep(0.1, 0.4, shape));
		if (inked > 0.5) {
			inside = mix(inside, cut(shape, 0.02), inked);
			rim = mix(rim, inside * (1.0 - cut(shape, 0.2)), inked);
		}
		body = inside * there * 0.96;
		float vein = pow(texture(noise_map, vec2(UV.x * 0.3 + seed * 2.0, UV.y * 1.7 - time * 1.1)).g, 5.0) * inside;
		light = (color * (rim * 1.1 + vein * 1.5) + hot * pow(rim, 3.0) * n) * there * strength;
	} else {
		float head = drawn * (1.0 + tail);
		float lit = smoothstep(head - tail, head, UV.y) * step(UV.y, head);
		across /= mix(1.0, max(smoothstep(head, head - 0.07, UV.y), 0.02), tip);
		float core = smoothstep(0.22, 0.0, across);
		float halo = pow(max(1.0 - across, 0.0), 2.6);
		light = (hot * core + color * halo * 0.8) * lit * strength;
		body = (core * 0.7 + halo * 0.2) * lit;
		if (inked > 0.5) {
			// Drawn to a point behind, full toward its head.
			float s = clamp((UV.y - head + tail) / tail, 0.0, 1.0) * step(UV.y, head);
			float wide = 0.62 * pow(s, 1.3) * (1.0 - smoothstep(0.82, 1.0, s));
			float edge = cut(wide - across, 0.0) * step(0.01, wide);
			float heart = cut(wide * 0.5 - across, 0.0) * step(0.01, wide);
			light = (mix(color, hot, 0.3) * edge + (hot - color * 0.6) * heart + color * halo * 0.5 * lit) * strength;
			body = clamp(edge * 0.85 + halo * lit * 0.12, 0.0, 1.0);
		}
	}
	ALBEDO = shine(light);
	ALPHA = clamp(body, 0.0, 1.0);
}
