shader_type spatial;
// Light standing over a domain (magic_zone.gd), UV = (way round, 0 at the foot .. 1 at the top):
//   the curtain along its border (MagicFxKit.curtain: every column stands on its own ground) or
//   the dome over it (MagicFxKit.dome), light falling from its crown in shards.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform bool dome = false;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 color : source_color = vec3(0.3, 0.6, 1.0);
uniform vec3 hot : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform float tall = 1.0;       // curtain: its height (m)
uniform float flow = 0.5;       // how fast the light climbs; below 0 it falls
uniform float drift = 0.02;     // turns a second
uniform float grain = 9.0;      // streaks round it (whole numbers close the circle)
uniform float shards = 0.0;     // 1 cuts the light into hard slivers, 0 leaves it soft
uniform float flicker = 0.0;
uniform float cover = 0.12;     // how much it hides: smoke and dark more than light
uniform float stream = 1.0;     // dome: how strongly the light running over it shows, its outline aside
uniform float share = 1.0;      // dome: how many of its streaks are drawn (0..1), spread evenly round it
uniform float seed = 0.0;
uniform float open_time = 0.5;
uniform float close_time = 0.8;

void vertex() {
	float open = 1.0 - pow(1.0 - ramp(0.0, open_time, time), 3.0);
	float shut = smoothstep(life - close_time, life, time);
	if (dome) {
		VERTEX *= vec3(open, open * (1.0 + 0.25 * shut), open);
	} else {
		VERTEX.xz *= open * (1.0 + 0.05 * UV.y);
		VERTEX.y += UV.y * tall * (open + 1.4 * exp(-time * 3.0) * open + 0.5 * shut);
	}
}

vec4 wound(vec2 uv) { return textureLod(noise_map, uv, 0.5); }

void fragment() {
	float y = UV.y;
	float a = UV.x + time * drift + seed;
	float shut = 1.0 - smoothstep(life - close_time, life, time);
	float n = wound(vec2(a * grain, y * 0.35 - time * flow)).g;
	float s = wound(vec2(a * grain * 2.0 + 0.3, y * 0.07 - time * flow * 0.4)).r;
	float streak = mix(n * 0.55 + s * 0.6, smoothstep(0.45, 0.58, s) * (0.35 + 0.9 * n), shards);
	float fade = soften(depth_map, SCREEN_UV, INV_PROJECTION_MATRIX, VERTEX.z, 0.25);
	// It opens before a camera that walks into it.
	fade *= smoothstep(0.6, 3.0, -VERTEX.z);
	float tremble = 1.0 - flicker * (0.5 + 0.5 * sin(time * 51.0) * sin(time * 37.0 + UV.x * 60.0));
	float fresh = exp(-time * 2.2);
	float power;
	float white;
	if (dome) {
		float face = abs(dot(normalize(NORMAL), VIEW));
		float edge = pow(1.0 - face, 2.4);
		float crown = smoothstep(1.0, 0.7, y);
		// The streaks left out go in turns round the dome, the others keep their width.
		streak *= share < 1.0 ? smoothstep(-0.35, 0.35, cos(6.2832 * (a * grain + 0.25 * sin(6.2832 * a * 3.0))) - cos(3.1416 * share)) : 1.0;
		power = (streak * streak * 0.6 * mix(1.0, 0.45, y) * stream + edge * (0.25 + 0.5 * n)) * crown * smoothstep(0.0, 0.05, y) * (0.38 + 1.5 * fresh);
		white = pow(streak, 5.0) * crown * (0.35 + fresh) * stream + edge * 0.12;
	} else {
		float top = 0.3 + 0.75 * wound(vec2(a * grain * 0.5, time * 0.09 + seed)).r;
		float rise = clamp(1.0 - y / max(top, 0.05), 0.0, 1.0);
		power = rise * rise * (0.25 + 1.25 * streak) * (1.0 + fresh);
		white = pow(rise, 5.0) * 0.4 + pow(streak, 4.0) * rise * 0.7;
		if (inked > 0.5) {
			// Flat blades of light standing on the border, a paler one inside each.
			float blade = 0.12 + 0.95 * smoothstep(0.34, 0.8, n) * (0.55 + 0.6 * top);
			power = cut(blade - y, 0.0) * 0.62 + rise * rise * 0.28;
			white = cut(blade * 0.5 - y, 0.0) * 0.5;
		}
	}
	power *= tremble * strength * shut * fade;
	white *= tremble * strength * shut * fade;
	ALBEDO = shine(color * power + hot * white);
	ALPHA = clamp((power + white) * cover * 2.0, 0.0, 0.92);
}
