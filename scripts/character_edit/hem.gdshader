shader_type spatial;
render_mode cull_disabled;
uniform vec2 stride;

void vertex() {
	// Move the open hem with the thigh on its side. Keep the belt anchored.
	float side = smoothstep(-0.06,0.06,VERTEX.x);
	float swing = mix(stride.y,stride.x,side);
	float weight = 1.0-smoothstep(0.405,0.528,VERTEX.y);
	float reach = max(0.0, swing*sign(VERTEX.z)) * weight;
	float lift = smoothstep(0.0,0.078,abs(VERTEX.z));
	VERTEX.y += reach * lift * 0.079;
	VERTEX.z += sign(VERTEX.z)*reach*lift*0.045;
	VERTEX.x *= 1.0+0.09*weight*abs(swing);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.58;
}
