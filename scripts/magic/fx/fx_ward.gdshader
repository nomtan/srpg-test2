shader_type spatial;
// A barrier of six-sided panes round a unit, a ball of radius 1 (MagicFxKit.panes). Each pane flies in on its own, from the
// crown down to the feet, locks to its neighbours and flares; light then runs over them until they let go again.
//   UV.x = 0 in the middle of its pane, 1 at its edge; UV2 = (height of the pane -1..1, luck); CUSTOM0.xyz = its middle
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
#include "fx_common.gdshaderinc"

uniform vec3 color : source_color = vec3(0.5, 0.4, 1.0);
uniform vec3 hot : source_color = vec3(1.0);
uniform vec3 second : source_color = vec3(0.2, 0.9, 0.85); // what the light over it turns to
uniform float strength = 1.0;
uniform float build = 0.7;    // seconds until the last pane is in its place
uniform float leave_at = 2.0; // seconds after which they let go

varying float came;
varying float went;
varying float pane_luck;
varying float pane_high;
varying vec3 middle;

void vertex() {
	middle = CUSTOM0.xyz;
	pane_high = UV2.x;
	pane_luck = UV2.y;
	float down = 0.5 - 0.5 * pane_high;
	float starts = build * (0.62 * down + 0.16 * pane_luck);
	came = clamp((time - starts) / 0.26, 0.0, 1.0);
	went = clamp((time - leave_at - (1.0 - down) * 0.3 - pane_luck * 0.12) / 0.32, 0.0, 1.0);
	float in_place = 1.0 - pow(1.0 - came, 3.0);
	float size = mix(0.15, 0.95, in_place) * (1.0 - went * went);
	vec3 at = middle + (VERTEX - middle) * size;
	at += middle * ((1.0 - in_place) * 0.75 + went * 0.4);
	at.y += went * went * 0.35;
	VERTEX = at;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), VIEW));
	float edge = UV.x;
	float landed = max(time - build * (0.62 * (0.5 - 0.5 * pane_high) + 0.16 * pane_luck) - 0.2, 0.0);
	float flare = exp(-landed * 5.5) * step(0.01, came);
	float w = max(fwidth(edge), 0.002) * 1.2;
	float line = smoothstep(0.87 - w, 0.87 + w, edge);
	float inner = smoothstep(0.03 + w, 0.03, abs(edge - 0.7)) * 0.35;
	// Two bands of light run over the panes, pane by pane.
	float run = fract(time * 0.75 - pane_high * 0.42 + atan(middle.z, middle.x) / TAU);
	float lit = pow(1.0 - run, 5.0);
	float flick = step(0.86, fract(pane_luck * 7.0 + floor(time * 7.0) * 0.37)) * 0.5;
	vec3 paint = mix(color, second, 0.5 + 0.5 * sin(pane_high * 2.6 + time * 1.6 + middle.x * 1.5));
	float rim = pow(1.0 - face, 1.6);
	float back = FRONT_FACING ? 1.0 : 0.4;
	float skin = 0.1 + 0.42 * rim + 0.5 * lit + flick * 0.45;
	vec3 light = paint * (skin * (0.55 + 0.45 * edge) + line * 0.8 + inner) + hot * (line * (0.18 + 0.75 * lit) + flare * (0.6 + 0.6 * line));
	float all = came * (1.0 - went) * back * strength;
	ALBEDO = shine(light * all);
	ALPHA = clamp((line * 0.55 + skin * 0.28 + flare * 0.4) * all, 0.0, 0.92);
}
