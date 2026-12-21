shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
uniform bool crops=false;
uniform float snow_cover=0.0;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;}
void fragment(){
	vec2 p=wp.xz;float grain=of_noise(p*.74), fine=of_noise(p*2.55);
	vec3 c=vec3(.68,.59,.41)*(.88+.16*grain+.10*fine);
	// Ruts run along the lane, not along world axes.
	float rut=smoothstep(.15,.07,abs(abs(UV.x-.5)-.26));
	c*=1.-.09*rut; float edge=1.-smoothstep(.31,.51,abs(UV.x-.5)+(grain-.5)*.09);
	if(crops){
		float furrow=smoothstep(.18,.78,.5+.5*cos(UV.x*1.8+of_noise(p*.2)*.8));
		c=COLOR.rgb*(.78+.12*furrow+.12*grain+.09*fine); edge=1.;
	}
	c=mix(c,vec3(.88,.90,.87),snow_cover*.8);
	vec3 glow=vec3(0);of_grid_overlay(p,fwidth(p),c,glow);
	ROUGHNESS=1.;ALBEDO=of_to_linear(c);EMISSION=of_to_linear(glow);
	if(!crops && edge<.14)discard;
}
