// The orcs' faces, drawn here line by line and not painted in their textures, so that they stay sharp however near one looks.
// All colours here are as on the screen (sRGB). enemy_orc_face.py records in UV2 where a point of a face lies in the drawn one:
// across and up from its middle. A tusk has its own place: round it, -1 to 1, and up it, 0 to 1. Each orc's texture has its own
// bare skin where the drawing goes, and the drawing takes its shades from that.

vec3 orc_rgb(float r, float g, float b) {
	return vec3(r, g, b) / 255.0;
}

// How far p is from the line a-b, whose half width goes from wa to wb; negative on it.
float orc_stroke(vec2 p, vec2 a, vec2 b, float wa, float wb) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * t) - mix(wa, wb, t);
}

float orc_oval(vec2 p, vec2 size) {
	float k = length(p / size);
	return k * (k - 1.0) / max(length(p / (size * size)), 0.0001);
}

vec3 orc_tusk(vec2 at) {
	float side = at.x;
	vec3 color = mix(orc_rgb(236.0, 214.0, 184.0), orc_rgb(250.0, 240.0, 217.0), smoothstep(0.15, 0.6, at.y));
	float soft = fwidth(side) + 0.01;
	color = mix(color, orc_rgb(212.0, 180.0, 150.0), smoothstep(0.38 - soft, 0.38 + soft, side + 0.12 * sin(at.y * 9.0)));
	color = mix(color, orc_rgb(255.0, 252.0, 240.0), 1.0 - smoothstep(0.10, 0.10 + soft, abs(side + 0.42) + 0.10 * abs(at.y - 0.45)));
	return mix(color, orc_rgb(164.0, 128.0, 104.0), 1.0 - smoothstep(0.05, 0.14, at.y));
}

// painted: the skin the texture has there. shut: how far the lids are down.
vec3 orc_face(vec3 painted, vec2 p, float shut) {
	float aa = max(length(fwidth(p)) * 0.6, 0.00005);
	vec3 ink = orc_rgb(30.0, 20.0, 24.0);
	vec3 shade = painted * vec3(0.73, 0.79, 0.82);
	vec3 deep = painted * vec3(0.53, 0.62, 0.67);
	vec3 line = painted * vec3(0.28, 0.34, 0.37);
	vec3 bright = min(painted * vec3(1.13, 1.09, 1.14), vec3(1.0));
	vec2 q = vec2(abs(p.x), p.y);
	vec3 color = painted;

	// Eyes: a sunken socket, a heavy dark rim, the blank glowing ball.
	vec2 e = q - vec2(0.0755, 0.028);
	float from_eye = length(e);
	color = mix(color, shade, 1.0 - smoothstep(-aa, aa, orc_oval(e - vec2(0.001, -0.002), vec2(0.0425, 0.0405))));
	color = mix(color, deep, 1.0 - smoothstep(-aa, aa, orc_oval(e - vec2(-0.001, -0.0035), vec2(0.0355, 0.0345))));
	// Creases under the eyes and over them.
	float crease = abs(length(e - vec2(0.0, 0.004)) - 0.0475) - 0.0010 * smoothstep(0.046, 0.010, abs(e.x - 0.004));
	color = mix(color, line, (1.0 - smoothstep(-aa, aa, crease)) * step(e.y, -0.020) * step(-0.034, e.x) * 0.85);
	float brow = orc_stroke(e, vec2(-0.040, 0.030), vec2(-0.014, 0.046), 0.0017, 0.0004);
	brow = min(brow, orc_stroke(e, vec2(-0.049, 0.020), vec2(-0.053, 0.034), 0.0012, 0.0003));
	color = mix(color, line, 0.85 * (1.0 - smoothstep(-aa, aa, brow)));
	float rim = length(e * vec2(1.0, 0.97)) - 0.0283 - 0.0030 * smoothstep(0.0, 0.028, e.y) - 0.0012 * smoothstep(0.0, 0.028, e.x);
	vec3 eye = mix(color, ink, 1.0 - smoothstep(-aa, aa, rim));
	float ball = from_eye - 0.0224;
	vec3 glow = mix(orc_rgb(250.0, 255.0, 226.0), orc_rgb(220.0, 238.0, 164.0), smoothstep(0.006, 0.0215, length(e - vec2(0.0, -0.002))));
	// The shadow of the upper lid on it.
	glow = mix(glow, orc_rgb(176.0, 200.0, 126.0), 1.0 - smoothstep(-aa, aa, 0.0262 - length(e - vec2(0.0, -0.0075))));
	eye = mix(eye, glow, 1.0 - smoothstep(-aa, aa, ball));
	if (shut > 0.0) {
		// The lid comes down in front of the ball as far as its lower rim.
		float bow = sqrt(max(0.00085 - e.x * e.x, 0.0));
		float edge = mix(bow * 1.1, -0.004 - bow * 0.62, shut);
		float in_rim = 1.0 - smoothstep(-aa, aa, length(e * vec2(1.0, 0.97)) - 0.0292);
		vec3 lid = mix(painted * vec3(0.92, 0.94, 0.94), shade, smoothstep(0.006, -0.012, e.y - edge - 0.012));
		lid = mix(lid, deep, 1.0 - smoothstep(0.0009 - aa, 0.0009 + aa, abs(e.y - edge - 0.013)));
		lid = mix(lid, ink, 1.0 - smoothstep(0.0021 - aa, 0.0021 + aa, abs(e.y - edge)));
		float over = smoothstep(-0.0021 - aa, -0.0021 + aa, e.y - edge);
		eye = mix(eye, mix(mix(eye, shade, smoothstep(0.75, 1.0, shut)), lid, over), in_rim);
	}
	color = eye;

	// Nostrils and the folds beside them.
	vec2 n = q - vec2(0.0140, -0.0015);
	n = vec2(n.x * 0.86 + n.y * 0.51, n.y * 0.86 - n.x * 0.51);
	color = mix(color, shade, 1.0 - smoothstep(-aa, aa, orc_oval(n - vec2(0.0005, 0.0015), vec2(0.0060, 0.0100))));
	color = mix(color, ink, 1.0 - smoothstep(-aa, aa, orc_oval(n, vec2(0.0034, 0.0076))));
	color = mix(color, bright, 1.0 - smoothstep(-aa, aa, orc_oval(p - vec2(0.0, 0.0125), vec2(0.0080, 0.0030))));

	// The mouth, its corners drawn down; the lower lip and its light.
	float bend = -0.0465 - 2.3 * p.x * p.x;
	float off = (p.y - bend) / sqrt(1.0 + 21.0 * p.x * p.x);
	float wide = 0.0785 - q.x;
	color = mix(color, bright, (1.0 - smoothstep(-aa, aa, abs(off + 0.0055) - 0.0017 * smoothstep(0.0, 0.03, wide))) * step(0.0, wide));
	float lip = orc_oval(vec2(p.x, p.y + 0.0715 + 1.2 * p.x * p.x), vec2(0.0200, 0.0042));
	color = mix(color, deep, 1.0 - smoothstep(-aa, aa, lip));
	// The gums' dark round the tusks.
	float gum = orc_stroke(q, vec2(0.0605, -0.0520), vec2(0.0625, -0.0165), 0.0168, 0.0030);
	color = mix(color, ink, (1.0 - smoothstep(-aa, aa, gum)) * smoothstep(-aa, aa, off));
	float mouth = abs(off) - mix(0.0019, 0.0031, smoothstep(0.015, 0.070, q.x)) * smoothstep(0.0, 0.004, wide + 0.002);
	mouth = max(mouth, -wide - 0.002);
	mouth = min(mouth, orc_stroke(q, vec2(0.0775, -0.0603), vec2(0.0850, -0.0690), 0.0030, 0.0004));
	color = mix(color, ink, 1.0 - smoothstep(-aa, aa, mouth));
	return color;
}
