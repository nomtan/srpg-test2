// Shared by every shader of the staff's spells (magic_fx.gd). All of them blend premultiplied: what a fragment adds
// (light) and how much it covers (smoke, body) are chosen apart, so flames glow and still read against a bright field.
uniform float time = 0.0;      // seconds since this part appeared
uniform float life = 1.0;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap; // R fbm, G ridged, B cells, A cell edges

float ramp(float a, float b, float x) { return clamp((x - a) / (b - a), 0.0, 1.0); }

// 0 where the scene touches the fragment, 1 from `reach` meters in front of it.
float soften(sampler2D depth_map, vec2 screen, mat4 unproject, float view_z, float reach) {
	float d = texture(depth_map, screen).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 at = unproject * vec4(vec3(screen, d) * 2.0 - 1.0, 1.0);
#else
	vec4 at = unproject * vec4(screen * 2.0 - 1.0, d, 1.0);
#endif
	return clamp((view_z - at.z / at.w) / reach, 0.0, 1.0);
}

// The Compatibility renderer writes unshaded colors out as they are and blends them as they show on screen: colors
// here are display values. Light keeps a little contrast in its falloff.
vec3 shine(vec3 c) {
	float m = max(max(c.r, c.g), max(c.b, 0.0001));
	return c * pow(min(m, 1.0), 0.35);
}
vec3 laid(vec3 surface, float cover_amount) { return surface * cover_amount; }

// Three colors along rising heat, going to white past the last.
vec3 heat_color(float h, vec3 low, vec3 mid, vec3 high) {
	vec3 c = low * smoothstep(0.03, 0.4, h);
	c = mix(c, mid, smoothstep(0.18, 0.8, h));
	c = mix(c, high, smoothstep(0.7, 1.9, h));
	return mix(c, vec3(1.0), smoothstep(1.9, 4.0, h));
}
