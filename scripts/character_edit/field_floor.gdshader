shader_type spatial;
// The floor of the edit screens (field_floor.gd): the field's battle cells in faint grey, fading out round what the
// camera looks at, and a soft shadow under the body. Not seen from below, where it would cross the feet.
render_mode unshaded, cull_back, shadows_disabled;

uniform float cell = 1.5;
// Where the lines run, in cells: 0.5 puts the origin in the middle of a cell, 0 on a crossing.
uniform vec2 offset = vec2(0.5);
uniform vec2 center;
uniform float fade_radius = 4.0;
uniform vec2 body;
uniform vec2 body_size = vec2(0.5);
uniform float shadow = 0.34;
// 1: the ground hides what is under it, as a plain floor of the screen's own background.
uniform float solid = 0.0;
uniform vec3 ground_color : source_color = vec3(0.851, 0.855, 0.871);
uniform vec4 line_color : source_color = vec4(0.27, 0.27, 0.33, 0.34);

varying vec2 at;

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	vec2 p = at / cell - offset;
	vec2 d = abs(fract(p - 0.5) - 0.5) / max(fwidth(p), vec2(1e-5));
	float grid = (1.0 - clamp(min(d.x, d.y) - 0.3, 0.0, 1.0)) * line_color.a;
	grid *= 1.0 - smoothstep(fade_radius * 0.35, fade_radius, distance(at, center));
	float shade = (1.0 - smoothstep(0.1, 1.0, length((at - body) / body_size))) * shadow;
	ALBEDO = mix(line_color.rgb, vec3(0.1, 0.09, 0.12), shade / max(shade + grid, 1e-4));
	ALPHA = max(grid, shade);
	if (solid > 0.5) {
		ALBEDO = mix(ground_color, ALBEDO, ALPHA);
		ALPHA = 1.0;
	}
}
