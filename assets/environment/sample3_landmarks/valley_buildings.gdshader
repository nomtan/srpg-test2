// Local-space, hand-painted limestone, barrel tile and timber. The original
// vertex palette determines material families so the full citadel remains one draw.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled;

varying vec3 pos;
varying vec3 face_n;

float chip(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.11369, 0.13787));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x+a.y)*a.z);
}
float wash(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(chip(i),chip(i+vec2(1,0)),f.x),mix(chip(i+vec2(0,1)),chip(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	pos = VERTEX;
	face_n = NORMAL;
}
void fragment() {
	vec3 tint = COLOR.rgb;
	vec3 n = normalize(face_n), an = abs(n);
	float grain = wash(pos.xz*0.64+pos.y*vec2(0.19,0.36));
	bool tile = tint.r > 0.49 && tint.r > 1.28*tint.g && n.y>0.20;
	bool masonry = tint.r>0.38 && tint.g>0.73*tint.r && tint.b>0.55*tint.r;
	// Dominant-axis mapping on a faceted surface: no UV seams around towers,
	// tapered roofs or the inside of bridge arches. Roof rows follow the eave.
	vec2 uv;
	if (!tile && an.y>0.80) {
		uv = pos.xz;
	} else {
		vec2 tangent = normalize(vec2(n.z,-n.x)+vec2(0.0001,0.0));
		uv = vec2(dot(pos.xz,tangent),pos.y);
	}
	vec2 cell = uv / (tile ? vec2(0.54,0.31) : vec2(1.13,0.49));
	if(!tile) cell.y += 0.06*(wash(uv*1.05)-0.5);
	float row = floor(cell.y);
	cell.x += mod(row,2.)*0.47 + (chip(vec2(row,2.8))-0.5)*0.18;
	// Distance derivatives turn detailed joints into their mean tone when tiled
	// masonry is minified in overview. Avoids sparkle on an arch or small house.
	vec2 deriv = abs(dFdx(uv)) + abs(dFdy(uv));
	float fade = 1.0-smoothstep(0.07,0.62,max(deriv.x,deriv.y));
	vec2 f = fract(cell);
	float bed = min(f.y,1.0-f.y);
	float head = min(f.x,1.0-f.x);
	float aw = min(0.075,0.009+max(deriv.x,deriv.y)*0.6);
	float joints = max(1.0-smoothstep(0.025,0.05+aw,bed), 1.-smoothstep(0.018,0.041+aw,head));
	float each = chip(floor(cell));
	if (tile) {
		float ridge = pow(max(0.0,1.0-2.0*head),3.0);
		tint *= vec3(0.88,0.84,0.81)*(0.95+grain*0.08);
		tint *= 1.0+fade*(0.10*(each-0.5)+0.047*ridge-joints*0.14);
	} else if (masonry) {
		// Dusty mortar and lichen, with stone-fleck variation rather than pure white.
		tint *= vec3(0.87,0.87,0.85)*(0.91+0.115*grain);
		tint *= 1.0+fade*(0.11*(each-0.5)-joints*0.12);
	} else {
		tint *= 0.85+0.09*grain;
	}
	// Paints share the linear albedo convention used by the terrain and foliage.
	float lum = dot(tint,vec3(.25,.57,.18));
	tint = mix(vec3(lum),tint,tile ? .67 : .77);
	ALBEDO = pow(clamp(tint,vec3(0.),vec3(1.)),vec3(1.48));
	ROUGHNESS = 0.97;
}
