// The painted skin of the human bodies of orc_body.gd in the chosen colour, for their trunk (orc_body.gdshader) and
// their face (mini.gdshader). The plain skin becomes exactly "colour"; shadows, lines and highlights keep their tones.
vec3 dyed_skin(vec3 c, vec3 colour) {
	const vec3 base = vec3(.93,.70,.51);
	const vec3 weights = vec3(.3,.55,.15);
	float tone = dot(c,weights)/dot(base,weights);
	float plain = smoothstep(.88,.95,tone)*(1.-smoothstep(1.04,1.12,tone));
	float mask = smoothstep(.20,.32,(c.r-c.b)/max(c.r,.001));
	return mix(c,min(mix(c*colour/base,colour,plain),vec3(1.)),mask);
}
