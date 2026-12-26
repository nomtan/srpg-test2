shader_type spatial;
uniform bool after_dark = false;
varying flat float lit_window;
varying vec2 plane;
varying flat float surface;
varying flat vec3 tint;

void vertex(){
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	vec3 p = VERTEX * size;
	plane = abs(NORMAL.y)>0.7 ? p.zx : (abs(NORMAL.x)>0.7 ? p.zy : p.xy);
	vec3 location = MODEL_MATRIX[3].xyz;
	lit_window = step(.32,fract(dot(location,vec3(.329,.513,.731))));
	surface = INSTANCE_CUSTOM.x;
	tint = COLOR.rgb;
}

float grain(vec2 p){
	vec3 q = fract(p.xyx * vec3(.1031,.1030,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment(){
	float detail = 1.0-smoothstep(.105,.38,length(fwidth(plane)));
	float value = 1.0;
	if(surface>3.5){
		// A graduated sky reflection behind the timber sash.
		value = .58+.72*smoothstep(-.83,.82,plane.y);
		value += .22*smoothstep(.38,.58,sin(plane.x*4.+plane.y*3.));
	}else if(surface>1.5){
		bool stone = surface>2.5;
		vec2 q = plane / (stone ? vec2(.79,.39) : vec2(.36,.29));
		q.x += .5*mod(floor(q.y),2.);
		vec2 f = fract(q);
		float seam = min(min(f.x,1.-f.x),min(f.y,1.-f.y));
		value = (.76+.42*grain(floor(q))) * mix(.51,1.,smoothstep(.0,.072,seam));
		if(!stone) value *= .70+.42*f.y;
	}else if(surface>.5){
		vec2 p = plane;
		p.x += .016*sin(p.y*3.+sin(p.x*4.));
		value = .88+.2*grain(floor(p*vec2(80.,2.)))+.05*sin(p.x*62.);
	}else{
		value = .96+.08*grain(floor(plane*47.));
	}
	ALBEDO = tint * mix(surface==2.0 ? .78 : 1.,value,detail);
	if (after_dark && surface > 3.5 && lit_window > .5) {
		EMISSION = vec3(1.,.49,.13) * (.9-.38*plane.y);
	}
	ROUGHNESS = .86;
}
