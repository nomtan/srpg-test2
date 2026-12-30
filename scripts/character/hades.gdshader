shader_type spatial;
// Hades: the painted texture shown flat, and over his face the eyes and the mouth of an expression (hades_expressions.gd).
// UV2 is 10 + the place on the face in metres of the 1 m cat (right and up as seen from the front, from the head's joint),
// 0 off the face. The sheets over the eye sockets have no colour of their own: theirs is put together here from
// hades_face.png. Both come from build_hades.py, and so do the numbers below.
render_mode unshaded;

uniform sampler2D base_color_texture : source_color, filter_linear_mipmap, repeat_enable;
// From the top: the fur alone, the eyeballs without the iris, the irises, the masks (eyeball with its rim, opening, iris).
uniform sampler2D face_texture : source_color, filter_linear_mipmap;
uniform sampler2D mouths : source_color, filter_linear_mipmap;
uniform bool eye_sheet = false;
global uniform vec3 night_tint;

// How far the lids are down, 0 to 1.
uniform float blink = 0.0;
// The keys of hades_expressions.gd.
uniform float ex_open = 1.0;
uniform vec2 ex_lid = vec2(2.0, 0.0);
uniform float ex_under = 0.0;
uniform int ex_shut = 0;
uniform float ex_iris = 1.0;
uniform float ex_gaze = 0.0;
uniform int ex_eye = 0;
uniform int ex_mouth = 0;
uniform float ex_blush = 0.0;
uniform float ex_flush = 0.0;
uniform float ex_shadow = 0.0;
uniform float ex_furrow = 0.0;
uniform float ex_gloom = 0.0;
uniform float ex_vein = 0.0;
uniform int ex_tears = 0;
uniform int ex_sweat = 0;

const vec2 FACE_LOW = vec2(-0.25, -0.02);
const vec2 FACE_SIZE = vec2(0.45, 0.27);
const vec2 EYE_AT[2] = {vec2(-0.146, 0.157), vec2(0.093, 0.160)};
const vec2 EYE_HALF = vec2(0.0635, 0.0580);
const vec2 IRIS_AT[2] = {vec2(-0.1315, 0.1500), vec2(0.0835, 0.1510)};
const vec2 IRIS_HALF = vec2(0.046, 0.051);
// The nose is a little to the right of the head's joint.
const float MIDDLE = -0.0305;
const vec3 LASH = vec3(0.006, 0.003, 0.005);
const vec3 WATER = vec3(0.36, 0.66, 0.95);

vec3 layer(int row, vec2 at) {
	vec2 uv = clamp((at - FACE_LOW) / FACE_SIZE, vec2(0.003), vec2(0.997));
	return texture(face_texture, vec2(uv.x, (float(row) + 1.0 - uv.y) * 0.25)).rgb;
}

// The masks are numbers, but come through the colour texture.
vec3 masks_at(vec2 at) {
	return pow(layer(3, at), vec3(1.0 / 2.2));
}

float stroke(float away, float wide) {
	float soft = max(fwidth(away), 0.0001);
	return 1.0 - smoothstep(wide - soft * 0.5, wide + soft, away);
}

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 way = b - a;
	return length(p - a - way * clamp(dot(p - a, way) / dot(way, way), 0.0, 1.0));
}

float star(vec2 p, float points, float inner) {
	float turn = 6.2831853 / points;
	float at = abs(mod(atan(p.x, p.y) + turn * 0.5, turn) - turn * 0.5) / (turn * 0.5);
	return length(p) / mix(1.0, inner, sqrt(at));
}

float swirl(vec2 p, float gap) {
	float coil = length(p) / gap - atan(p.y, p.x) / 6.2831853;
	return abs(coil - floor(coil) - 0.5) * gap;
}

vec3 iris_at(int n, vec2 face) {
	vec3 color = layer(2, face);
	if (ex_eye == 7) {
		vec2 p = (face - IRIS_AT[n]) / IRIS_HALF;
		color = mix(color, vec3(1.0, 0.82, 0.30), stroke(star(p - vec2(0.02, -0.05), 5.0, 0.46), 0.62));
		color = mix(color, vec3(1.0, 0.98, 0.86), stroke(star(p - vec2(0.02, -0.05), 5.0, 0.46), 0.34));
	}
	return color;
}

vec3 with_eye(vec3 fur, vec2 face) {
	int n = face.x < MIDDLE ? 0 : 1;
	vec2 p = (face - EYE_AT[n]) / EYE_HALF;
	// Toward the temple.
	float out_ = n == 0 ? -p.x : p.x;
	if (ex_shut >= 2) {
		float line = 0.0;
		if (ex_shut == 2) {
			float y = 0.34 - 0.66 * out_ * out_;
			line = stroke(abs(p.y - y) / sqrt(1.0 + pow(1.32 * out_, 2.0)), 0.13 - 0.07 * abs(out_)) * step(abs(out_), 0.96);
		} else if (ex_shut == 3) {
			vec2 q = vec2(out_, p.y);
			line = stroke(min(segment(q, vec2(-0.62, -0.05), vec2(0.62, 0.48)), segment(q, vec2(-0.62, -0.05), vec2(0.62, -0.55))), 0.10);
		} else {
			vec2 q = vec2(out_, p.y * 0.92);
			line = stroke(swirl(q, 0.32), 0.075) * (1.0 - smoothstep(0.78, 0.82, length(q)));
		}
		return mix(fur, LASH, line);
	}
	vec2 stretched = EYE_AT[n] + EYE_HALF * p / vec2(mix(1.0, ex_open, 0.35), ex_open);
	vec3 mask = masks_at(stretched);
	vec3 color = mix(fur, layer(1, stretched), mask.r);
	vec2 look = IRIS_AT[n] + (face - IRIS_AT[n] - vec2(ex_gaze * EYE_HALF.x, 0.0)) / ex_iris;
	if (ex_eye == 6) {
		vec2 q = (face - IRIS_AT[n]) / IRIS_HALF;
		color = mix(color, vec3(0.42, 0.01, 0.03), stroke(swirl(q, 0.34), 0.085) * mask.g * (1.0 - smoothstep(0.90, 0.95, length(q))));
	} else {
		float own = step(length((look - IRIS_AT[n]) / IRIS_HALF), 1.1);
		color = mix(color, iris_at(n, look), masks_at(look).b * mask.g * own);
	}
	// Tears stand along the lower lid.
	if (ex_tears == 2) {
		float level = -0.60 + 0.10 * sin(out_ * 9.0);
		color = mix(color, mix(WATER, vec3(1.0), 0.45), mask.g * (1.0 - smoothstep(level - 0.03, level + 0.03, p.y)) * 0.85);
	}
	if (ex_under > 0.0) {
		float edge = -1.0 + ex_under - 0.30 * out_ * out_;
		color = mix(color, fur, (1.0 - smoothstep(edge - 0.02, edge + 0.02, p.y)) * step(p.y, 0.0));
		color = mix(color, LASH, stroke(abs(p.y - edge), 0.045) * smoothstep(0.4, 0.7, mask.r));
	}
	float down = ex_shut == 1 ? 1.0 : blink;
	if (down > 0.0 || ex_lid.x < 1.5) {
		// The upper lid, as low as the expression holds it; it comes down onto the lower one.
		float held = ex_lid.x < 1.5 ? ex_lid.x + ex_lid.y * out_ - 0.10 * out_ * out_ : 1.12 - 0.45 * out_ * out_;
		float shut = -0.52 + 0.46 * out_ * out_;
		float edge = mix(held, min(shut, held), down);
		color = mix(color, fur, max(smoothstep(edge - 0.02, edge + 0.02, p.y), smoothstep(0.93, 0.98, down)));
		float wide = mix(0.085, 0.105 - 0.06 * out_ * out_, down);
		float ends = mix(smoothstep(0.45, 0.75, mask.r), 1.0 - smoothstep(0.90, 0.95, abs(out_)), smoothstep(0.4, 0.8, down));
		color = mix(color, LASH, stroke(abs(p.y - edge - wide * 0.6), wide) * ends);
	}
	return color;
}

vec3 with_drop(vec3 color, vec2 p, float size) {
	p /= size;
	// Round below, drawn out to a point above.
	float wide = p.y > 0.0 ? 1.0 - p.y / 2.1 : sqrt(max(1.0 - p.y * p.y, 0.0));
	float away = p.y > 2.1 || p.y < -1.0 ? 1.0 : abs(p.x) - wide;
	float soft = fwidth(p.x) + 0.02;
	color = mix(color, vec3(0.03, 0.10, 0.25), 1.0 - smoothstep(0.12, 0.12 + soft, away));
	color = mix(color, mix(WATER, vec3(0.80, 0.93, 1.0), clamp(0.35 - p.y * 0.35, 0.0, 1.0)), 1.0 - smoothstep(-0.10, -0.10 + soft, away));
	return mix(color, vec3(1.0), 1.0 - smoothstep(0.20, 0.20 + soft, length(p - vec2(-0.32, -0.05))));
}

vec3 with_marks(vec3 color, vec2 face) {
	float side = abs(face.x - MIDDLE);
	// What darkens the brow is gone before the crown, where the place on the face ends.
	float brow = 1.0 - smoothstep(0.235, 0.300, face.y + side * side * 1.2);
	if (ex_shadow > 0.0) {
		color *= mix(vec3(1.0), vec3(0.42, 0.36, 0.46), ex_shadow * smoothstep(0.15, 0.225, face.y) * brow);
	}
	if (ex_gloom > 0.0) {
		float over = smoothstep(0.12, 0.22, face.y) * brow;
		color = mix(color, vec3(0.05, 0.07, 0.20), 0.55 * ex_gloom * over);
		float strand = (face.x - MIDDLE) / 0.021;
		float length_ = 0.185 + 0.022 * sin(floor(strand + 0.5) * 2.4);
		color = mix(color, vec3(0.24, 0.30, 0.62), ex_gloom * 0.8 * stroke(abs(strand - floor(strand + 0.5)) * 0.021, 0.0016)
			* smoothstep(length_, length_ + 0.01, face.y) * step(abs(strand), 4.6) * brow);
	}
	if (ex_furrow > 0.0) {
		vec2 q = vec2(side, face.y);
		color = mix(color, LASH, ex_furrow * 0.9 * stroke(segment(q, vec2(0.010, 0.176), vec2(0.022, 0.205)), 0.0028));
	}
	float blush = max(ex_blush, min(ex_flush, 1.0));
	if (blush > 0.0) {
		vec2 q = vec2(side - 0.142, face.y - 0.083);
		float round_ = 1.0 - smoothstep(0.35, 1.0, length(q / vec2(0.046, 0.026)));
		if (ex_flush > 0.0) {
			round_ = max(round_, 0.8 * (1.0 - smoothstep(0.35, 1.0, length(vec2(side / 0.13, (face.y - 0.112) / 0.020)))));
		}
		color = mix(color, vec3(0.74, 0.10, 0.17), 0.62 * blush * round_);
		float hatch = (q.x + q.y * 0.35) / 0.017;
		color = mix(color, vec3(0.95, 0.30, 0.36), 0.8 * blush * stroke(abs(hatch - floor(hatch + 0.5)) * 0.017, 0.0016)
			* step(abs(hatch), 1.5) * (1.0 - smoothstep(0.011, 0.014, abs(q.y))));
	}
	if (ex_vein > 0.0) {
		// Four bent strokes round a gap.
		vec2 q = abs(mat2(vec2(0.95, 0.30), vec2(-0.30, 0.95)) * (face - vec2(0.072, 0.262))) / 0.021;
		float bent = abs(length(q - vec2(1.15)) - 0.85);
		color = mix(color, vec3(0.80, 0.02, 0.05), ex_vein * stroke(bent, 0.15) * step(max(q.x, q.y), 1.12));
	}
	if (ex_tears == 1) {
		color = with_drop(color, face - (EYE_AT[1] + vec2(0.034, -0.070)), 0.0125);
	} else if (ex_tears == 2) {
		for (int n = 0; n < 2; n++) {
			float x = (face.x - EYE_AT[n].x) * (n == 0 ? -1.0 : 1.0) - 0.012 - 0.12 * (0.11 - face.y);
			float fall = stroke(abs(x), 0.0105) * (1.0 - smoothstep(0.100, 0.106, face.y)) * smoothstep(0.012, 0.03, face.y);
			color = mix(color, mix(WATER, vec3(1.0), 0.65 * stroke(abs(x + 0.004), 0.0018)), fall * 0.85);
		}
	}
	if ((ex_sweat & 1) != 0) color = with_drop(color, face - vec2(0.122, 0.246), 0.0135);
	if ((ex_sweat & 2) != 0) color = with_drop(color, face - vec2(-0.052, 0.268), 0.0125);
	if ((ex_sweat & 4) != 0) color = with_drop(color, face - vec2(-0.183, 0.243), 0.0125);
	return color;
}

vec3 with_mouth(vec3 color, vec2 face) {
	vec2 cell = vec2(face.x - MIDDLE + 0.075, 0.0885 - face.y) / vec2(0.15, 0.10);
	if (ex_mouth <= 0 || cell != clamp(cell, vec2(0.01), vec2(0.99))) {
		return color;
	}
	vec4 drawn = texture(mouths, (vec2(float((ex_mouth - 1) % 5), float((ex_mouth - 1) / 5)) + cell) / vec2(5.0, 4.0));
	return mix(layer(0, face), drawn.rgb, drawn.a);
}

void fragment() {
	vec3 color = texture(base_color_texture, UV).rgb;
	if (UV2.x > 5.0) {
		// UV2 runs down in Godot: glTF turned it over.
		vec2 face = vec2(UV2.x - 10.0, 1.0 - UV2.y - 10.0);
		if (eye_sheet) {
			color = layer(0, face);
		}
		color = with_mouth(color, face);
		if (eye_sheet) {
			color = with_eye(color, face);
		}
		color = with_marks(color, face);
	}
	ALBEDO = color * night_tint;
}
