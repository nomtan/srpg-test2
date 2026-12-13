// Standard 001, Y up. CUSTOM2.yzw is the undeformed body in unit-height space.
varying vec3 dress_position;
uniform bool studio_body = false;
uniform bool tunic = false;
uniform bool guards = false;
uniform vec3 cloth : source_color = vec3(0.1,0.35,0.4);

vec3 dress_surface(vec3 skin, vec3 tone, vec3 n) {
	vec3 p = dress_position;
	float x = abs(p.x);
	float y = p.y;
	float edge = pow(1.0 - abs(n.z), 3.0);
	float shine = pow(max(dot(n,normalize(vec3(-0.4,0.65,0.7))),0.0), 12.0);
	vec3 gold = vec3(0.78,0.45,0.15) * (0.6 + 0.6 * abs(n.y)) + shine * 0.65;
	vec3 leather = vec3(0.24,0.14,0.115) + 0.03 * edge;
	vec3 ink = vec3(0.115,0.15,0.215);
	vec3 fabric = cloth * (1.05 + 0.20 * n.y + edge * 0.4);
	vec3 c = mix(skin,tone,0.74 * skin_mask(skin));
	bool arm = x > 0.131 && y > 0.65;
	// Cover the noisy painted shorts with a continuous waist and leg edge.
	float short_edge = 0.435 + 0.01 * smoothstep(0.065,0.12,x);
	if (!tunic && y > short_edge && y < 0.602) {
		c = ink + 0.035 * edge + 0.03 * n.y;
		if (y > 0.585 || y < short_edge+0.006) c *= 0.70;
	}
	if (tunic && x < 0.345 && y < 0.833) {
		c = ink + vec3(0.025 * edge);
		float hem = y - min(x,0.11) * 0.53;
		if (arm || hem > 0.415) {
			c = fabric;
			float lapel = x + (y - 0.79) * 0.42;
			if (arm) {
				if (x > 0.184) c = ink;
				if (abs(x-0.18)<0.004 || abs(x-0.197)<0.002) c = gold;
			} else {
				if (lapel < 0.0 || hem < 0.44) c = ink;
				if (abs(lapel)<0.003 || abs(hem-0.437)<0.003 || abs(hem-0.42)<0.002) c = gold;
				if (abs(x-0.077 + (y-0.61)*0.18)<0.002 && y<0.70) c = ink;
			}
		}
		if (y < 0.53) c = ink + 0.06 + 0.06 * edge + 0.025 * n.y;
		if (y < 0.217) c = leather;
		if (abs(y-0.21)<0.005 || abs(y-0.085)<0.003) c = gold;
		if (y < 0.018) c = ink;
	}
	if (guards) {
		float d = length(vec2(x-0.133,(y-0.78)*0.83));
		bool cuff = arm && x>0.255 && x<0.341;
		if (cuff || d<0.068) {
			c = vec3(0.15,0.21,0.29) * (0.7+n.y*0.5) + shine*0.5 + edge*0.14;
			if (cuff ? (x<0.264 || x>0.33 || abs(x-0.278)<0.002) : (d>0.061 || abs(d-0.048)<0.002)) c = gold;
		}
	}
	return c;
}
