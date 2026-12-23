shader_type spatial;
// Stone torn out of the ground, lit and shadowed by the scene. As spikes (MagicFxKit.spikes) it heaves up and sinks
// back; as rubble it is a MultiMesh flown here, its instances laid out like fx_sprite's.
render_mode cull_back, diffuse_burley, specular_schlick_ggx, skip_vertex_transform;
#include "fx_common.gdshaderinc"

uniform sampler2D rock_map : repeat_enable, filter_linear_mipmap; // RG normal, B albedo, A cavity
uniform bool flying = false;
uniform vec3 color : source_color = vec3(0.5, 0.45, 0.4);
uniform vec3 ember : source_color = vec3(1.0, 0.5, 0.12);
uniform float glow = 0.0;
uniform float grain = 0.55;
uniform float sink_at = 1.0;
uniform float sink_time = 0.45;
uniform float floor_y = -10000.0;

varying vec3 local;
varying vec3 facet;
varying float age;
varying float spent;

mat3 tumble(vec3 axis, float a) {
	float c = cos(a);
	float s = sin(a);
	float o = 1.0 - c;
	return mat3(vec3(o * axis.x * axis.x + c, o * axis.x * axis.y + axis.z * s, o * axis.z * axis.x - axis.y * s),
		vec3(o * axis.x * axis.y - axis.z * s, o * axis.y * axis.y + c, o * axis.y * axis.z + axis.x * s),
		vec3(o * axis.z * axis.x + axis.y * s, o * axis.y * axis.z - axis.x * s, o * axis.z * axis.z + c));
}

void vertex() {
	facet = NORMAL;
	spent = 0.0;
	if (flying) {
		vec3 v = MODEL_MATRIX[0].xyz;
		vec3 shape = MODEL_MATRIX[1].xyz;
		vec3 forces = MODEL_MATRIX[2].xyz;
		age = time - shape.z;
		float k = clamp(age / shape.y, 0.0, 1.0);
		float s = INSTANCE_CUSTOM.x;
		vec3 at = MODEL_MATRIX[3].xyz + v * age;
		at.y -= 0.5 * forces.x * age * age;
		float turned = forces.z * age;
		if (at.y < floor_y) {
			// It lands and lies where it fell.
			float down = (v.y + sqrt(max(v.y * v.y + 2.0 * forces.x * (MODEL_MATRIX[3].y - floor_y), 0.0))) / max(forces.x, 0.01);
			at = MODEL_MATRIX[3].xyz + v * down + vec3(v.x, 0.0, v.z) * 0.12 * (1.0 - exp(-(age - down) * 7.0));
			at.y = floor_y;
			turned = forces.z * down;
		}
		mat3 roll = tumble(normalize(vec3(sin(s * 40.0), cos(s * 23.0), sin(s * 71.0) + 0.1)), turned + s * 20.0);
		float size = shape.x * smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.75, 1.0, k)) * step(0.0, age);
		local = VERTEX * shape.x + s * 9.0;
		vec3 world = at + roll * VERTEX * size;
		VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
		NORMAL = normalize((VIEW_MATRIX * vec4(roll * NORMAL, 0.0)).xyz);
	} else {
		age = time - CUSTOM0.w;
		float g = clamp(age / 0.17, 0.0, 1.0);
		float up = 1.0 - pow(1.0 - g, 3.0) + 0.07 * sin(g * 3.1416);
		float sink = pow(ramp(sink_at, sink_at + sink_time, age), 2.0);
		vec3 off = VERTEX - CUSTOM0.xyz;
		local = off + UV.y * 5.0;
		spent = UV.x;
		VERTEX = CUSTOM0.xyz + off * step(0.0, age) - vec3(0.0, 1.0, 0.0) * UV2.x * (1.0 - up + sink * 1.05);
		VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
		NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
}

void fragment() {
	vec3 w = pow(abs(normalize(facet)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec4 m = texture(rock_map, local.zy * grain) * w.x + texture(rock_map, local.xz * grain) * w.y + texture(rock_map, local.xy * grain) * w.z;
	vec2 bump = (m.rg - 0.5) * 1.7 * (1.0 - inked);
	vec3 side = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.02)));
	vec3 up = cross(side, NORMAL);
	NORMAL = normalize(NORMAL + side * bump.x + up * bump.y);
	ALBEDO = color * (0.5 + 1.5 * m.b) * (0.6 + 0.6 * m.a);
	if (inked > 0.5) ALBEDO = color * mix(0.95, 1.45, cut(m.b * 0.7 + m.a * 0.3, 0.42));
	ROUGHNESS = 0.88;
	SPECULAR = 0.3;
	// Light still in the seams it was torn from.
	float seam = 1.0 - smoothstep(0.02, 0.17, texture(noise_map, (w.x > w.z ? local.zy : local.xy) * 0.42).a);
	if (inked > 0.5) seam = cut(seam, 0.55);
	EMISSION = ember * seam * glow * exp(-max(age, 0.0) * 2.4) * (flying ? 1.0 : 1.4 - spent);
}
