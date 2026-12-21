shader_type spatial;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
uniform float wetness = 0.;
uniform float snow_cover = 0.;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp=(MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
	vec2 p=wp.xz;
	float b=of_noise(p*.054), m=of_noise(p*.23+3.), grain=of_noise(p*1.27+13.);
	vec3 green=mix(vec3(.37,.43,.20),vec3(.70,.68,.36),smoothstep(.17,.85,b*.65+m*.35));
	green=mix(green,vec3(.48,.54,.25),.35*grain);
	green=of_season_grass(green,p);
	// Limestone strata on the river isles give way to dark folded stone in the mountains.
	float layer=.50+.50*sin(wp.y*.76+of_noise(p*.090)*3.2+of_noise(p*.023)*5.);
	float crack=smoothstep(.85,.98,layer)*(0.36+0.64*m);
	vec3 stone=mix(vec3(.37,.35,.29),vec3(.65,.62,.48),.23+b*.30+grain*.33)-crack*.065;
	float alps=COLOR.r;
	vec3 schist=mix(vec3(.31,.29,.33),vec3(.57,.54,.51),.50*m+.24*b+.22*grain);
	schist*=.88+.12*layer;
	stone=mix(stone,schist,alps);
	float slope=1.-normalize(wn).y;
	float exposed=max(smoothstep(.12,.41,slope+(m-.5)*.16), alps * smoothstep(21.,62.,wp.y+10.*(b-.5)));
	// The same rock palette carries over the explicitly modelled broken faces.
	if(COLOR.b>.5){exposed=1.;stone=schist*mix(.72,1.10,COLOR.g);}
	vec3 c=mix(green,stone,exposed);
	// A worn earthen market inside the irregular open dry-stone ring.
	float court=length((p-vec2(337.,368.))/vec2(26.9,20.7))+(b-.5)*.15;
	vec3 ochre=mix(vec3(.53,.46,.30),vec3(.73,.64,.46),.45*grain+.55*b);
	c=mix(c,ochre,(1.-smoothstep(.85,1.04,court))*.92);
	c=mix(c,vec3(.54,.52,.39)*(.82+.29*m),smoothstep(2.3,-.3,wp.y)*.85);
	c=mix(c,vec3(.68,.64,.52)*(.82+.30*b),alps*smoothstep(.21,.51,slope)*(1.-smoothstep(25.,53.,wp.y))*.84);
	c*=1.+(grain-.5)*.075;
	if(biome_debug>0.5){c=mix(vec3(.41,.65,.23),vec3(.44,.39,.53),exposed);c=mix(c,vec3(.18,.48,.60),smoothstep(3.,0.,wp.y));}
	c=mix(c,vec3(.90,.92,.89),snow_cover*smoothstep(.58,.92,wn.y));
	vec3 glow=vec3(0);of_grid_overlay(p,fwidth(p),c,glow);
	ALBEDO=of_to_linear(c*(1.-.14*wetness));EMISSION=of_to_linear(glow);
	ROUGHNESS=.92;SPECULAR=.16;
}
