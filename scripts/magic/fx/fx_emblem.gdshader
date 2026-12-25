shader_type spatial;
// The signs of the support spells (magic_support.gd): shields, notes, blades, an eye, a skull. One MultiMesh each, cut out
// of the distance fields in emblems.png, so that they stay sharp at any size and glow round their edge.
//   instance basis x = (distance from the axis at first, in the end, turns round it), y = (size, life, delay),
//   z = (climb, phase, lean), origin = foot of the axis
//   INSTANCE_CUSTOM = (cell, seed, size it comes in at, brightness, negative: mirrored), COLOR = tint and opacity
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled, skip_vertex_transform;
#include "fx_common.gdshaderinc"

const float BUBBLE = 16.0; // past the last cell of the sheet

uniform sampler2D emblem_map : repeat_disable, filter_linear_mipmap;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 hot : source_color = vec3(1.0);
uniform vec3 trim : source_color = vec3(1.0, 0.85, 0.5); // what is engraved
uniform float fill = 0.4;      // how solid the inside is
uniform float solid = 0.25;    // how much of the scene the inside hides
uniform float halo = 0.7;
uniform float facing = 0.0;    // 0 turns to the camera, 1 stands with its back to the axis
uniform float bulge = 0.0;     // how far a standing one bends round the axis
uniform float room = 1.0;      // how much larger the sheet is than the sign, for the pieces to fly in
uniform float lift = 0.0;
uniform float soft = 0.0;
uniform float ease = 1.0;      // over 1: its way is covered fast at first, then ever slower; under 1 the other way round
uniform float close_in = 1.0;  // share of its life after which it has come to its last distance
uniform float enter = 0.2;     // seconds it takes to appear
uniform float leave = 0.3;     // share of its life it takes to go
uniform float shatter = 0.0;   // 1: it goes in pieces, else it wears away
uniform float crack_at = 0.5;  // share of its life at which it breaks
uniform float drain = 0.0;     // 1: its color runs out of it until it breaks
uniform float shut_at = -1.0;  // seconds after which it closes like an eye
uniform float sheen_every = 0.0; // seconds between gleams running over it

varying float k;
varying flat vec3 one; // cell, seed, brightness
varying vec4 tint;
varying float own;     // its age in seconds
varying float facet;

void vertex() {
	vec3 orbit = MODEL_MATRIX[0].xyz;
	vec3 shape = MODEL_MATRIX[1].xyz;
	vec3 way = MODEL_MATRIX[2].xyz;
	own = time - shape.z;
	k = own / max(shape.y, 0.001);
	one = vec3(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.w);
	tint = COLOR;
	facet = 1.0;
	if (k < 0.0 || k >= 1.0) {
		VERTEX = vec3(0.0, 0.0, 10.0);
	} else {
		float gone = 1.0 - pow(1.0 - k, ease);
		float angle = way.y + TAU * orbit.z * gone;
		float r = mix(orbit.x, orbit.y, smoothstep(0.0, close_in, k));
		float open = clamp(own / max(enter, 0.001), 0.0, 1.0);
		// It comes in from its first size, passes the right one by a little and settles.
		float back = 1.0 + 2.2 * pow(open - 1.0, 3.0) + 1.2 * pow(open - 1.0, 2.0);
		float size = shape.x * mix(INSTANCE_CUSTOM.z, 1.0, back) * room;
		vec3 at = MODEL_MATRIX[3].xyz + vec3(cos(angle) * r, way.x * gone, sin(angle) * r);
		vec2 corner = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
		if (facing > 0.5) {
			// Its middle stands `r` off the axis, its sides bent back round it.
			float bent = corner.x * size * bulge / max(r, 0.2);
			float to_side = bulge > 0.0 ? sin(bent) / bulge * max(r, 0.2) : corner.x * size;
			vec3 out_dir = vec3(cos(angle), 0.0, sin(angle));
			vec3 side_dir = vec3(sin(angle), 0.0, -cos(angle));
			float c = cos(way.z);
			float s = sin(way.z);
			at += side_dir * to_side - out_dir * (1.0 - cos(bent)) * max(r, 0.2) / max(bulge, 0.001) * step(0.001, bulge);
			at += (vec3(0.0, 1.0, 0.0) * c - out_dir * s) * corner.y * size;
			vec3 view_way = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - at);
			facet = 0.45 + 0.55 * abs(dot(normalize(out_dir * cos(bent) + side_dir * sin(bent)), view_way));
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		} else {
			float c = cos(way.z);
			float s = sin(way.z);
			VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(corner.x * c - corner.y * s, corner.x * s + corner.y * c, 0.0) * size;
		}
		VERTEX += normalize(-VERTEX) * lift;
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float chance(float n) { return fract(sin(n * 12.9898 + one.y * 4.1) * 43758.5453); }

void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * room;
	float power = abs(one.z);
	if (one.z < 0.0) p.x = -p.x;
	float fade = soft > 0.0 ? soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, soft) : 1.0;
	float show = clamp(own / max(enter * 0.6, 0.001), 0.0, 1.0);
	float going = clamp((k - 1.0 + leave) / leave, 0.0, 1.0);
	vec3 color = tint.rgb;
	vec3 light;
	float body;
	if (one.x > BUBBLE - 0.5) {
		// A bubble: a skin that shines at its rim, two gleams, and a ring of drops as it bursts.
		float swell = 1.0 + 0.05 * sin(own * 9.0 + one.y * 20.0);
		float r = length(p * vec2(swell, 2.0 - swell)) / 0.72;
		float burst = smoothstep(0.88, 0.9, k);
		float skin = cut(1.0 - r, 0.0);
		float rim = smoothstep(0.55, 1.0, r) * skin;
		float line = cut(0.045 - abs(r - 0.95), 0.0);
		float gleam = cut(0.17 - length((p - vec2(-0.26, -0.28)) * vec2(1.0, 1.5)), 0.0) + 0.6 * cut(0.07 - length(p - vec2(0.27, 0.3)), 0.0);
		float a = atan(p.y, p.x) / TAU;
		float out_by = (k - 0.88) / 0.12;
		float drops = cut(0.3 - abs(fract(a * 9.0) - 0.5), 0.0) * cut(0.1 * (1.0 - out_by) - abs(r - 0.95 - out_by * 0.35), 0.0);
		light = (color * (0.2 * skin + 0.75 * rim * rim) + mix(color, hot, 0.6) * line + hot * gleam) * (1.0 - burst) + mix(color, hot, 0.6) * drops * burst;
		body = clamp(skin * 0.18 + line * 0.7 + gleam, 0.0, 1.0) * (1.0 - burst) + drops * burst;
		ALBEDO = shine(light * power * show * fade * tint.a);
		ALPHA = clamp(body * show * fade * tint.a, 0.0, 1.0);
	} else {
		float broken = shatter * clamp((k - crack_at) / max(1.0 - crack_at, 0.001), 0.0, 1.0);
		float gap = 1.0;
		if (broken > 0.0) {
			// Split along rays and one ring; every piece slides out its own way and falls.
			float a = atan(p.y, p.x) / TAU + 0.5;
			float piece = floor(a * 11.0);
			float ray = a * 11.0 - piece;
			float ring_at = step(0.42 + 0.9 * broken, length(p));
			float id = piece + ring_at * 17.0;
			vec2 along = vec2(cos((piece + 0.5) / 11.0 * TAU + PI), sin((piece + 0.5) / 11.0 * TAU + PI));
			float far = broken * (0.35 + 0.75 * chance(id));
			p -= along * far + vec2(0.0, broken * broken * (0.5 + 0.5 * chance(id + 3.0)));
			gap = smoothstep(0.0, 0.05 + 0.12 * broken, min(ray, 1.0 - ray) - 0.1 * broken);
		}
		if (shut_at >= 0.0) p.y /= max(1.0 - smoothstep(shut_at, shut_at + 0.22, own) * 0.96, 0.04);
		vec2 cell = vec2(mod(one.x, 4.0), floor(one.x / 4.0));
		vec2 inside_uv = clamp(p * 0.5 + 0.5, 0.004, 0.996);
		float outside = step(1.0, max(abs(p.x), abs(p.y)));
		vec2 d = textureGrad(emblem_map, (cell + inside_uv) / 4.0, dFdx(UV) * room / 4.0, dFdy(UV) * room / 4.0).rg * (1.0 - outside);
		float w = clamp(max(fwidth(UV.x), fwidth(UV.y)) * room * 2.2, 0.004, 0.3);
		float whole = smoothstep(0.5 - w, 0.5 + w, d.r) * gap;
		float rim = whole * (1.0 - smoothstep(0.55, 0.55 + w * 1.5 + 0.05, d.r));
		float cut_in = smoothstep(0.5 - w, 0.5 + w, d.g) * whole;
		float air = pow(clamp(d.r * 2.0, 0.0, 1.0), 2.4) * (1.0 - whole);
		// It wears away through the noise, burning at the edge.
		float n = texture(noise_map, p * 0.4 + one.y).r;
		float wear = going * (1.0 - shatter);
		float left = 1.0;
		float burn = 0.0;
		if (wear > 0.0) {
			float line = n + 0.35 - wear * 1.45 + 0.12 * p.y;
			left = smoothstep(0.0, 0.03, line);
			burn = left * smoothstep(0.12, 0.0, line);
		}
		float gleam = 0.0;
		float across = p.x * 0.8 - p.y * 0.6;
		if (sheen_every > 0.0) {
			float at = mod(own, sheen_every) / 0.45 * 2.6 - 1.3;
			gleam = exp(-pow((across - at) * 5.0, 2.0)) + 0.5 * exp(-pow((across - at + 0.35) * 14.0, 2.0));
		}
		float gray = drain * smoothstep(0.22, crack_at * 0.95, k);
		vec3 paint = mix(color, vec3(dot(color, vec3(0.3, 0.5, 0.2))) * 0.75, gray);
		vec3 pale = mix(hot, vec3(0.62, 0.64, 0.7), gray);
		vec3 engraved = mix(trim, vec3(0.3), gray);
		float flash = exp(-own * 7.0);
		float tone = 0.55 + 0.45 * clamp(0.5 - p.y * 0.6, 0.0, 1.0);
		light = paint * tone * fill * whole * facet + pale * (rim * 0.95 + gleam * whole * 0.75 + flash * whole * 0.8 + burn * whole);
		light = mix(light, engraved * (0.85 + 0.6 * flash), cut_in * 0.92);
		light += paint * air * halo * (0.8 + 0.2 * sin(own * 7.0 + one.y * 9.0));
		body = clamp(whole * solid + rim * 0.8 + cut_in * 0.55 + air * halo * 0.22 + gleam * whole * 0.4, 0.0, 1.0);
		float over = left * show * fade * tint.a * (shatter > 0.5 ? 1.0 - smoothstep(0.45, 1.0, broken) : 1.0 - smoothstep(0.8, 1.0, going));
		ALBEDO = shine(light * power * over);
		ALPHA = clamp(body * over, 0.0, 1.0);
	}
}
