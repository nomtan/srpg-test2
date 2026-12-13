shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec3 tone : source_color;

void fragment() {
	float facing = dot(normalize(FRONT_FACING ? NORMAL : -NORMAL), normalize(vec3(-0.55, 0.65, 0.65)));
	ALBEDO = tone * mix(0.85, 1.0, smoothstep(-0.55, 0.85, facing));
}
