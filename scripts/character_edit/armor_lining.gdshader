shader_type spatial;
render_mode unshaded;
uniform vec3 tone : source_color;
varying vec3 rest;

void vertex() {
	rest = CUSTOM2.yzw;
}

void fragment() {
	// Keep only the neck and flexible joints beneath the fitted shell.
	float x = abs(rest.x);
	float y = rest.y;
	if (y < 0.338 || (y > 0.512 && y < 0.806 && (x < 0.153 || x > 0.285))) discard;
	vec3 shade = y >= 0.806 ? tone : vec3(0.24,0.19,0.2);
	ALBEDO = shade * (0.88 + 0.12*dot(NORMAL,normalize(vec3(-0.4,0.7,0.6))));
}
