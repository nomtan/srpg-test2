shader_type spatial;
render_mode cull_disabled;
uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
uniform float phase;
uniform float stride;
uniform float gallop;
uniform float bounce;

varying vec3 bind_position;

void vertex() {
	// Horse 0001 faces +Z. Blend each leg into the shoulder or haunch.
	vec3 p = VERTEX;
	bind_position = p;
	float front = step(0.0, p.z);
	float side = mix(step(0.0, p.x), smoothstep(-0.07, 0.07, p.x), smoothstep(0.15, 0.25, p.y));
	float beat = phase + mix(PI * (side + front * 0.5), side * 0.85 + front * 3.1, gallop);
	float swing = sin(beat);
	float lift = max(0.0, cos(beat));
	float tail = 1.0 - smoothstep(-0.385, -0.32, p.z);
	float leg = (1.0 - tail) * (1.0 - smoothstep(0.26, 0.46, p.y));
	float lower = 1.0 - smoothstep(0.0, 0.21, p.y);
	float travel = stride * leg;
	VERTEX.y = max(0.0, p.y - 0.017);
	VERTEX.z += travel * (swing * max(0.0, 0.44 - p.y) - lower * lift * mix(0.05, 0.17, front));
	VERTEX.y += travel * (lift * (0.10 + lower * 0.11) + swing * swing * lower * 0.06);
	VERTEX.y += bounce * smoothstep(0.0, 0.33, p.y);
	VERTEX.x += tail * (0.55 - p.y) * sin(phase) * (0.025 + stride * 0.15);
}

void fragment() {
	vec3 base = texture(coat, UV).rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	float chroma = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
	float tack = smoothstep(0.16, 0.35, chroma / max(luma, 0.05));
	tack *= smoothstep(0.34, 0.43, bind_position.y);
	float fur = 1.0 - tack;
	// The source paints the head and neck a much darker grey (about 0.2) than the body (about 0.5).
	// Lift that coat to the body's level; the near-black mane stays dark.
	float head = smoothstep(0.12, 0.22, bind_position.z) * smoothstep(0.42, 0.52, bind_position.y);
	float lift = mix(1.0, 2.3, head * smoothstep(0.11, 0.19, luma));
	vec3 fixed = min(base * lift, vec3(1.0));
	luma *= lift;
	vec3 dyed = mix(fixed, tint * min(1.0, luma * 1.6), step(0.001, length(tint - vec3(1.0))));
	ALBEDO = mix(base, dyed, fur);
	ROUGHNESS = 0.86;
}
