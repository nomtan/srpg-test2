shader_type spatial;
render_mode cull_disabled;
#include "res://scripts/world_jrpg/open_field_common.gdshaderinc"
uniform bool falls=false;
varying vec3 wp;
varying float depth;
varying float slope;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	depth=COLOR.r*24.;
	slope=1.-NORMAL.y;
}
void fragment() {
	vec2 p=wp.xz;
	float t=TIME;
	float cloud=of_noise(p*.021+vec2(.015*t,0));
	float rip=of_noise(p*vec2(.18,.90)+vec2(-.13*t,.27*t));
	vec3 shoal=vec3(.23,.57,.57), mid=vec3(.15,.49,.62), offshore=vec3(.075,.26,.36);
	float d=depth+(of_noise(p*.21)-.5)*.65;
	vec3 c=mix(shoal,mid,smoothstep(.3,5.2,d));
	c=mix(c,offshore,smoothstep(7.,19.,d))*(.90+.10*cloud+.05*rip);
	float curl=sin(p.y*1.8+of_noise(p*.13+vec2(0,t*.035))*9.+t*1.2);
	c+= vec3(.12,.17,.17)*smoothstep(.81,.99,curl)*smoothstep(.51,.77,rip)*(.52+.48*(1.-smoothstep(100.,450.,length(VERTEX))));
	float edge=1.-smoothstep(.16,.55,d+.14*sin(t*1.7));
	c=mix(c,vec3(.60,.76,.71),max(0.,edge)*.42);
	if(falls){
		float streak=of_noise(vec2(wp.x*1.4+of_noise(wp.yz*.1)*.7,(wp.y*.09+wp.z*.19)+t*1.6));
		c=mix(vec3(.16,.46,.54),vec3(.24,.57,.62),.45*rip+.55*cloud);
		c=mix(c,vec3(.81,.91,.87),smoothstep(.10,.73,slope)*(.30+.7*streak));
		c+=.045*smoothstep(.68,.92,streak);
	}
	ALBEDO=of_to_linear(c); EMISSION=of_to_linear(c)*.23;ROUGHNESS=.78;SPECULAR=.22;
}
