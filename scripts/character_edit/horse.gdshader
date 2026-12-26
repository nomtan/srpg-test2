shader_type spatial;
render_mode cull_disabled;
uniform sampler2D coat : source_color, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(1.0);
// White on the mane, forelock, tail and chest hair. Baked by tools/bake_horse_hair.py.
uniform sampler2D hair_mask : filter_linear_mipmap, hint_default_black;
uniform vec3 mane_tint : source_color = vec3(0.239, 0.247, 0.255);
uniform vec3 tail_tint : source_color = vec3(0.239, 0.247, 0.255);
// The pose of horse_gait.gd. Points of the side view are (z, y); the legs are left hind, left fore,
// right hind and right fore.
uniform vec4 hinges[4]; // hip or shoulder, then hock or knee
uniform vec4 fetlocks[4];
uniform vec4 angles[4]; // about the hinge, the knee and the fetlock
uniform vec4 stretches[4];
uniform vec2 saddle = vec2(0.0, 0.67);
uniform vec2 withers = vec2(0.20, 0.58);
uniform float bounce;
uniform float pitch;
uniform float nod;
uniform float sway; // tail, sideways
uniform float stream; // tail, lifted behind

varying vec3 bind_position;

vec2 turned(vec2 v, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(v.x * c - v.y * s, v.x * s + v.y * c);
}

// Bends one leg from the hoof up. Returns the point and the angle it was turned by.
vec3 bent(int leg, vec2 p) {
	bool fore = (leg & 1) == 1;
	vec4 hinge = hinges[leg];
	vec2 fetlock = fetlocks[leg].xy;
	float hoof = angles[leg].z * (1.0 - smoothstep(0.065, 0.115, p.y));
	float knee = angles[leg].y * (1.0 - smoothstep(hinge.w - 0.035, hinge.w + 0.035, p.y));
	// The leg grows into the shoulder or haunch; the belly between them stays out of it.
	float root = fore ? (1.0 - smoothstep(0.30, 0.47, p.y)) * smoothstep(0.07, 0.15, p.x)
			: (1.0 - smoothstep(0.30, 0.54, p.y)) * (1.0 - smoothstep(-0.13, -0.05, p.x));
	float hip = angles[leg].x * root;
	vec2 q = fetlock + turned(p - fetlock, hoof);
	q = hinge.zw + turned(q - hinge.zw, knee);
	q = hinge.xy + turned(q - hinge.xy, hip);
	q += stretches[leg].xy * root * (1.0 - smoothstep(fetlock.y, 0.45, p.y));
	return vec3(q, hoof + knee + hip);
}

void vertex() {
	vec3 p = VERTEX;
	bind_position = p;
	p.y = max(0.0, p.y - 0.017) + 0.017;
	vec2 side = p.zy; // (z, y)
	float turn = 0.0;
	// preview_horse.gd marks the tail; the chest hair hangs just before the knees.
	float tail = COLOR.r;
	float hair = step(0.272, p.z) * step(0.10, p.y);
	if (tail < 0.5 && hair < 0.5 && p.y < 0.55) {
		int fore = p.z > 0.0 ? 1 : 0;
		float left = mix(step(0.0, p.x), smoothstep(-0.07, 0.07, p.x), smoothstep(0.24, 0.36, p.y));
		vec3 bend = mix(bent(2 + fore, side), bent(fore, side), left);
		side = bend.xy;
		turn = bend.z;
	}
	float loose = tail * (1.0 - smoothstep(0.10, 0.60, p.y));
	p.x += loose * sway;
	side += loose * stream * vec2(-0.16, 0.10);
	float neck = smoothstep(0.10, 0.34, dot(p.zy - vec2(0.10, 0.45), vec2(0.6, 0.8))) * smoothstep(0.14, 0.24, p.z) * smoothstep(0.50, 0.62, p.y);
	side = withers + turned(side - withers, nod * neck);
	side = saddle + turned(side - saddle, pitch);
	turn += nod * neck + pitch;
	// The mesh stands with its hooves 0.017 up.
	VERTEX = vec3(p.x, side.y - 0.017 + bounce, side.x);
	NORMAL.zy = turned(NORMAL.zy, turn);
}

void fragment() {
	vec3 base = texture(coat, UV).rgb;
	float luma = dot(base, vec3(0.299, 0.587, 0.114));
	float source_luma = luma;
	float chroma = max(base.r, max(base.g, base.b)) - min(base.r, min(base.g, base.b));
	float tack = smoothstep(0.16, 0.35, chroma / max(luma, 0.05));
	tack *= smoothstep(0.34, 0.43, bind_position.y);
	float fur = 1.0 - tack;
	// The source paints the head and neck a much darker grey (about 0.33) than the body (about 0.55).
	// Lift that coat to the body's level; ink lines and the pale shoulders stay as painted.
	float head = smoothstep(0.12, 0.22, bind_position.z) * smoothstep(0.42, 0.52, bind_position.y);
	float lift = mix(1.0, 1.65, head * smoothstep(0.12, 0.22, luma) * (1.0 - smoothstep(0.40, 0.50, luma)));
	vec3 fixed = min(base * lift, vec3(1.0));
	luma *= lift;
	vec3 dyed = mix(fixed, tint * min(1.0, luma * 1.6), step(0.001, length(tint - vec3(1.0))));
	// The brightest painted strands (about 0.25) take the chosen colour and the rest shade below it.
	// The floor keeps the near-black undersides from staying black on a light mane.
	vec3 strand = mix(mane_tint, tail_tint, step(bind_position.z, 0.0));
	vec3 hair = strand * mix(0.2, 1.0, min(source_luma / 0.25, 1.0));
	ALBEDO = mix(mix(base, dyed, fur), hair, texture(hair_mask, UV).r);
	ROUGHNESS = 0.86;
}
