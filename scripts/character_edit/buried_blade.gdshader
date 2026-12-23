shader_type spatial;
// The planted greatsword where there is no ground to hide its point (mini_combat.gd): the weapon's own material,
// cut off at the height of the feet.
render_mode cull_disabled;
uniform sampler2D albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness = .9;
uniform float ground; // world height
varying float height;

void vertex() {
	height = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

void fragment() {
	if (height < ground) discard;
	ALBEDO = texture(albedo,UV).rgb;
	ROUGHNESS = roughness;
}
