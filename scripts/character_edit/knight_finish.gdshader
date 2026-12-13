shader_type spatial;
render_mode cull_disabled, unshaded;

// 0 plate, 1 mantle, 2 tabard, 3 cowl.
uniform int section = 0;
uniform vec3 dye : source_color;
uniform mat4 chest_to_hip;
uniform vec2 stride;
uniform float movement;
uniform float flutter;
varying float pleat;

void vertex() {
	pleat = 0.0;
	if (section == 1) {
		float t = UV.y;
		float u = UV.x*2.0-1.0;
		vec3 top = (chest_to_hip*vec4(VERTEX,1.0)).xyz;
		VERTEX = mix(top,VERTEX,smoothstep(0.0,0.55,t));
		float wave = sin(6.5*t+flutter+u*2.0);
		VERTEX.z -= t*t*(0.013*wave + movement*(0.27+0.035*wave));
		VERTEX.y += t*t*(movement*0.125 + wave*0.008);
		VERTEX.x += t*t*0.018*sin(flutter+u*1.6);
		pleat = sin(13.0*u+0.6*t+0.11*wave)*0.112 + 0.052*cos(u*27.0);
	}
	if (section == 2) {
		float length_factor = clamp((0.505-VERTEX.y)/0.25,0.0,1.0);
		float drive = max(0.0,max(stride.x,stride.y));
		float sway = (stride.x-stride.y)*length_factor;
		VERTEX.x += 0.019*sway;
		VERTEX.z += length_factor*(0.215*drive + 0.009*sin(flutter*1.35));
		VERTEX.y += length_factor*0.107*drive*drive;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	if (n.z<0.0) n = -n;
	float key = dot(n,normalize(vec3(-0.38,0.71,0.68)));
	float light = 0.62+0.21*smoothstep(-0.12,0.05,key)+0.17*smoothstep(0.3,0.68,key);
	vec3 color = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) color = pow(color,vec3(2.2));
	if (section==1 || section==3) {
		color *= dye;
		light = 0.84+key*0.16+pleat;
		if (section==1) {
			light *= 0.73+0.27*smoothstep(0.0,0.53,UV.y);
			if (UV.y>0.993 || abs(UV.x-0.5)>0.492) light *= 0.58;
		}
	} else {
		float gleam = pow(max(0.0,dot(n,normalize(vec3(-0.32,0.6,0.72)))),22.0);
		light += gleam*0.18;
		light *= 0.78 + 0.22*smoothstep(0.01,0.34,n.z);
		if (section==2) {
			float x = abs(UV.x-0.5);
			float y = UV.y;
			float crossbar = abs(y-0.437);
			float spine = max(0.060,0.116-abs(y-0.30)*3.6);
			spine = max(spine,0.115-abs(y-0.485)*3.4);
			float arm = max(0.009,0.017-abs(x-0.235)*0.14);
			bool crest = (x<spine && y>0.278+x*0.21 && y<0.507-x*0.21)
				|| (crossbar<arm && x<0.316-crossbar*4.8);
			if (crest || (x>0.463 && x<0.48)) color = vec3(0.19,0.28,0.48);
			if (x>0.493) color *= 0.36;
		}
	}
	ALBEDO = color*light;
}
