shader_type spatial;
render_mode specular_disabled;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
uniform float wetness=0.;
uniform float snow_cover=0.;
varying vec3 wp;
varying float seed;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1)).xyz;seed=of_hash(MODEL_MATRIX[3].xz+.6);}
void fragment(){
	vec3 c=mix(vec3(.30,.27,.17),vec3(.27,.34,.13),step(.5,COLOR.a));
	if(COLOR.a>.5){
		float value=of_luma(COLOR.rgb);
		vec3 under=mix(vec3(.12,.22,.13),vec3(.22,.28,.12),seed);
		vec3 leaf=mix(vec3(.31,.41,.18),vec3(.45,.49,.22),seed);
		c=mix(under,leaf,smoothstep(.24,.76,value))*(.89+.19*of_noise(wp.xz*.18+wp.y*.32));
		c=COLOR.a>.9?of_season_leaf(c,seed):of_season_evergreen(c,seed);
	}
	c=mix(c,vec3(.8,.86,.84),snow_cover*.56);
	c*=1.-wetness*.16;
	ALBEDO=of_to_linear(c);ROUGHNESS=1.;
}
