shader_type spatial;
render_mode cull_disabled, specular_disabled;
// The orc bodies of orc_body.gd, bent by the same uniforms as the human mini (mini.gdshader, mini_combat.gd) at joints of
// their own: see orc_body.gd for what the mesh carries. The walk, the run, the breath and the skirt are mini.gdshader's.

uniform bool field_toon = false;
global uniform vec3 night_tint;
uniform sampler2D atlas : filter_linear_mipmap;
// Joints of this body.
uniform vec3 own_shoulder = vec3(.111,.60,.012);
uniform vec3 arm_landmarks; // from the shoulder to the elbow, the wrist and the grip
uniform float own_neck = .64;
uniform float own_waist = 0.;
// Legs of its own: how much longer than the human mini's they are (their rest is drawn together by that, see _settle() in
// orc_body.gd), and the joints of the left one: the middle (x, z) of the hip, the knee and the ankle from there.
uniform float own_legs = 1.;
#define LEGS (legs*own_legs)
uniform vec2 own_hip = vec2(.076,.016);
uniform vec3 own_knee = vec3(.013,-.165,-.016);
uniform vec3 own_ankle = vec3(.022,-.276,-.011);
uniform float arm_hang = .18; // of an empty arm, from straight down
uniform vec4 eye_place = vec4(0.,-9.,1.,1.); // middle, radius of the white, radius of its black rim
uniform vec2 eye_shape = vec2(1.,0.); // how high it is for its width, and its slope towards the temple
uniform vec3 lid_color;
// The skin as painted, green or red, and the colour it is given.
uniform bool skin_red = false;
uniform bool skin_tinted = false;
uniform vec3 skin_tint;
// A human body: its skin takes the colour of the face above it (mini.gdshader).
uniform bool human_skin = false;
uniform bool plain_face = false; // nothing of the human's or the broad human's is painted on it
uniform bool armored = false; // all of it is armour; what is left of the skin it came with is cut away
uniform bool throat_only = false; // the head for such an armour, with a neck instead of the shoulders
// An armour parted at the waist: 1 what is above it and the arms, 2 what is below.
uniform int half = 0;
uniform float waist_cut = .467;
uniform float waist_rise = 0.; // how much higher the belt is at the sides
uniform float waist_lift = 0.; // the lower half up to the belt of the other armour
uniform vec3 steel_gain = vec3(1.);
// The trousers of an armour cut down to shorts, over bare thighs and stockings: where their cloth is (mark_tall_trousers.py).
uniform bool bare_thighs = false;
uniform sampler2D trousers : filter_linear_mipmap;
uniform vec2 thigh_ends; // the top of the stockings, and the hem of the shorts at the crotch
uniform vec3 stocking;
// Clothes that leave skin bare: where it is painted (mark_tall_skin.py). It takes the colour of the head's.
uniform bool bare_skin = false;
uniform sampler2D skin_places : filter_linear_mipmap;
uniform float skin_below = 0.; // how far under the belt of another lower half the skin goes on
// The neck of throat_only on a tall human: its middle (z), its half axes, and the height (of the model) up to which it is drawn in.
uniform vec4 throat = vec4(.002,.041,.040,.852);
uniform vec2 throat_end = vec2(-1.,0.); // between these heights it narrows to nothing, inside a collar that fits closely
// Painted on the face: other eyes (EYES in orc_body.gd) with their brows and nose, and a patch over an eye (1 the right, 2 the left).
uniform int eye_design = 0;
uniform int eyepatch = 0;
uniform vec4 design_window = vec4(-145.,400.,290.,130.);
uniform vec4 design_eye = vec4(79.,440.,37.,38.);
uniform vec2 design_top = vec2(436.5,-.12);
uniform vec3 design_shut = vec3(456.,0.,9.);
uniform float scar_depth = .0755; // of the even slope from the forehead of a tall human to its cheek, under the scar
uniform int scar = 0; // over an eye, bits: 1 the right one, 2 the left one, as on the human
uniform int tusks_off = 0; // bits: 1 the right one, 2 the left one
uniform bool mouth_design = false; // another mouth, MOUTHS in orc_body.gd
uniform sampler2D mouth_paint : filter_linear_mipmap, repeat_disable;
// Other ears on a human's head: it lays its own down, and the other body shows nothing but its ears, in the human's skin.
uniform bool ears_off = false;
uniform bool ears_only = false;
uniform vec3 ears_out = vec3(0.); // how far each goes out to its side, and in by y for each metre below z, as a slimmer jaw does
uniform float ears_length = 1.; // drawn out from the root to the tip
uniform vec3 ears_skin = vec3(.584,.741,.447); // as painted
// The same for the tall humans, each of its own: TALL_EYES, TALL_BROWS and TALL_MOUTHS, the mouths by mouth_design.
uniform bool brow_design = false;
uniform sampler2D brow_design_paint : filter_linear_mipmap, repeat_disable;
uniform sampler2D eye_design_paint : filter_linear_mipmap, repeat_disable;
uniform sampler2D eyepatch_paint : filter_linear_mipmap, repeat_disable;
// The sliders of the human's eyes for those of TALL_EYES: the same eyes taken apart (extract_tall_face.py), the middle and the
// radius of the iris with the tone that takes its colour, and where the lashes grow from, three on the upper lid and three below.
uniform sampler2D eye_parts : filter_linear_mipmap, repeat_disable;
uniform vec4 design_iris = vec4(86.,83.,21.,.6);
uniform vec2 design_lashes[6];
uniform bool iris_tint = false;
uniform bool brow_tint = false;
uniform float brow_tone = .8; // of the fill of brow_design_paint, which becomes brow_color
uniform vec3 brow_color;
uniform float eye_scale = 1.;
uniform float eye_gap = 1.;
uniform float eye_height = 1.;
uniform float wrinkle = 0.; // of the one shape of the human's eyes that has them
uniform float eye_opening = .4;
// Or the eyes of the human in place of them (mini_eye.gdshaderinc).
uniform bool human_eyes = false;
uniform vec3 eye;
uniform vec3 liner_color;
uniform vec3 lash_color;
uniform int shape;
uniform int eye_type;
uniform float iris_size = 1.;
uniform float lash = .4;
uniform sampler2D eyes : filter_linear_mipmap, repeat_disable;
uniform sampler2D drawn_eyes : filter_linear_mipmap, repeat_disable;
uniform vec2 ex_lid = vec2(2.,0.);
uniform int ex_eye = -1;
uniform float ex_iris = 1.;
uniform float ex_gaze = 0.;
uniform vec3 skin = vec3(1.,.791,.659);
#include "res://scripts/character_edit/human_skin.gdshaderinc"
uniform vec4 crown = vec4(0.,0.,0.,1.); // how a part worn on the head is moved and scaled
// The sliders of the edit screen.
uniform float neck_offset = 0.;
uniform float leg_width = 1.;
uniform float neck_width = 1.;
uniform float head_scale = 1.;
uniform float build = 1.;
uniform float waist_width = 1.;
uniform float waist_round = 0.;
uniform float waist_solid = 0.;
uniform float torso_round = 0.;
uniform float torso_solid = 0.;
uniform float arms = 1.;
uniform float arm_width = 1.;
uniform float torso_offset = 0.;
uniform float legs = 1.;
// The pose.
uniform float phase;
uniform float pace;
uniform bool rigged;
uniform float rig_legs;
uniform mat4 rig_hips;
uniform mat4 rig_chest;
uniform mat3 rig_head;
uniform vec3 rig_shoulder_r;
uniform vec3 rig_elbow_r;
uniform mat3 rig_upper_r;
uniform mat3 rig_fore_r;
uniform vec4 sword_wrist = vec4(0.,0.,0.,1.);
uniform vec4 left_wrist = vec4(0.,0.,0.,1.);
uniform vec3 rig_shoulder_l;
uniform vec3 rig_elbow_l;
uniform mat3 rig_upper_l;
uniform mat3 rig_fore_l;
uniform vec4 rig_joint_r = vec4(0.,0.,0.,1.);
uniform vec4 rig_joint_l = vec4(0.,0.,0.,1.);
uniform float rig_twist_r = 0.;
uniform float rig_twist_l = 0.;
uniform float rig_floor = -1000.;
uniform vec3 rig_hip_r;
uniform vec3 rig_knee_r;
uniform vec3 rig_ankle_r;
uniform mat3 rig_thigh_r;
uniform mat3 rig_shin_r;
uniform mat3 rig_foot_r;
uniform vec3 rig_hip_l;
uniform vec3 rig_knee_l;
uniform vec3 rig_ankle_l;
uniform mat3 rig_thigh_l;
uniform mat3 rig_shin_l;
uniform mat3 rig_foot_l;
// The eyes: a blink, those the recipe or an aim keeps shut (1 the right one, 2 the left one), and an expression's.
uniform float blink;
uniform int closed_eye = 0;
uniform float ex_open = 1.;
uniform int ex_shut = 0;
#include "mini_eye.gdshaderinc"
varying vec3 rest;
varying float on_head;
varying float on_arm;
uniform bool soft_head = true; // not for horns and the like, which are shaded as the clothes

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

vec3 spin(vec4 q, vec3 v) {
	return v+2.*cross(q.xyz,cross(q.xyz,v)+q.w*v);
}

vec4 part_of(vec4 q, float way) {
	float half_turn = acos(clamp(q.w,-1.,1.));
	if (half_turn < .001) return vec4(0.,0.,0.,1.);
	return vec4(q.xyz*(sin(half_turn*way)/sin(half_turn)),cos(half_turn*way));
}

// As in mini.gdshader: the thigh forwards, then the bend of the knee.
vec2 stride_angles(float side) {
	float sprint = clamp(pace-2.,0.,1.);
	float speed = clamp(pace-1.,0.,1.)+.12*sprint;
	float active_mix = min(1.,pace);
	float wave = sin(phase)*side;
	float lift = max(0.,cos(phase)*side);
	float recovery = max(0.,cos(phase+.46)*side);
	float flex = active_mix*(.10+recovery*(.72+.93*speed)+.23*speed);
	float thigh = active_mix*(wave*(.32+.38*speed)+.05+lift*(.32+.31*speed)+.14*speed);
	return vec2(thigh,flex);
}

vec3 stride_leg(vec3 p, float y, float side, inout vec3 n) {
	vec3 hip = vec3(p.x,.33*LEGS,.02);
	vec3 b = vec3(0.,(y-.33)*LEGS,p.z-hip.z);
	float knee = 1.-smoothstep(.33+own_knee.y-.041/own_legs,.33+own_knee.y+.052/own_legs,y);
	vec2 angles = stride_angles(side);
	float recovery = max(0.,cos(phase+.46)*side);
	float foot = 1.-smoothstep(.33+own_ankle.y-.018/own_legs,.33+own_ankle.y+.033/own_legs,y);
	if (own_legs != 1.) recovery *= min(1.,pace); // bare feet of their own stand flat, wherever the stride stopped
	mat2 ankle = turn(foot*(angles.x-angles.y+.39*recovery));
	b.y -= own_ankle.y*LEGS;
	b.yz = ankle*b.yz;
	b.y += own_ankle.y*LEGS;
	mat2 fold = turn(knee*angles.y);
	b.y -= own_knee.y*LEGS;
	b.yz = fold*b.yz;
	b.y += own_knee.y*LEGS;
	mat2 stride = turn(-angles.x);
	b.yz = stride*b.yz;
	n.yz = stride*fold*ankle*n.yz;
	return hip+b;
}

vec3 posed_angles(mat3 thigh, mat3 shin, float side) {
	mat3 local = transpose(mat3(rig_hips));
	vec3 t = local*thigh*vec3(0.,-1.,0.);
	vec3 s = local*shin*vec3(0.,-1.,0.);
	return vec3(atan(t.z,-t.y),atan(s.z,-s.y),atan(t.x*side,-t.y));
}

mat3 part_turn(mat3 from, mat3 to, float way) {
	mat3 r = to*transpose(from);
	vec3 axis = vec3(r[1][2]-r[2][1],r[2][0]-r[0][2],r[0][1]-r[1][0]);
	float len = length(axis);
	if (len < .001) return from;
	axis /= len;
	float angle = atan(len,r[0][0]+r[1][1]+r[2][2]-1.)*way;
	float c = cos(angle);
	vec3 s = axis*sin(angle);
	mat3 skew = mat3(vec3(0.,s.z,-s.y),vec3(-s.z,0.,s.x),vec3(s.y,-s.x,0.));
	return (mat3(1.)*c+skew+outerProduct(axis,axis)*(1.-c))*from;
}

// flap: weights of the front, back and side cloths.
vec3 skirt_pose(vec3 p, float y, vec3 flap, inout vec3 n) {
	vec2 r = stride_angles(-1.);
	vec2 l = stride_angles(1.);
	vec3 right = vec3(r.x,r.x-r.y,0.);
	vec3 left = vec3(l.x,l.x-l.y,0.);
	if (rigged) {
		right = mix(right,posed_angles(rig_thigh_r,rig_shin_r,-1.),rig_legs);
		left = mix(left,posed_angles(rig_thigh_l,rig_shin_l,1.),rig_legs);
	}
	float middle = own_legs == 1. ? .085 : .045; // the thighs of the tall humans are slimmer
	float across = smoothstep(-middle,middle,p.x);
	vec2 front = mix(max(right.xy,vec2(0.)),max(left.xy,vec2(0.)),across);
	vec2 back = mix(min(right.xy,vec2(0.)),min(left.xy,vec2(0.)),across);
	vec3 own = p.x < 0. ? right : left;
	vec2 bend = flap.x*front+flap.y*back*vec2(1.,.6)+flap.z*own.xy*vec2(.8,.6);
	float spread = flap.z*max(own.z,0.);
	if (rig_floor > -999.) {
		bend = flap.x*front-(.6*flap.y+flap.z)*vec2(.95*(1.-smoothstep(.10,.18,rig_hip_r.y)));
		spread = flap.z*.15;
	}
	float side = sign(p.x);
	vec2 knee = vec2(-.165*LEGS,p.z-.02);
	float low = 1.-smoothstep(.10,.24,y);
	mat2 lower = turn(-mix(bend.x,bend.y,low));
	vec2 b = turn(-bend.x)*knee+lower*(vec2((y-.33)*LEGS,p.z-.02)-knee);
	n.yz = lower*n.yz;
	vec3 posed = vec3(p.x,.33*LEGS+b.x,.02+b.y);
	posed.x += side*sin(spread)*max(.33*LEGS-posed.y,0.);
	return posed;
}

// Lengthens and thickens the arm down to the wrist, never the hand.
vec3 scale_arm(vec3 offset, vec3 axis, float along) {
	if (arms == 1. && arm_width == 1.) return offset;
	const float seam = .010;
	float wrist = arm_landmarks.y;
	if (along >= wrist+seam) return offset+axis*wrist*(arms-1.);
	float t = clamp((along-(wrist-seam))/(2.*seam),0.,1.);
	float bone = along-seam*t*t;
	float width = mix(arm_width,1.,smoothstep(arm_landmarks.x,wrist+seam,along));
	vec3 radial = offset-axis*dot(offset,axis);
	return offset+axis*bone*(arms-1.)+radial*(width-1.);
}

// Long cloth trails on the ground when the knees are bent.
float above_ground(float y) {
	return y > .03 ? y : .03+(y-.03)*.08;
}

void vertex() {
	rest = VERTEX;
	if (plain_face && eye_design > 0 && CUSTOM3.w != 0.) {
		VERTEX.z += CUSTOM3.w;
		rest.z += CUSTOM3.w;
		NORMAL = CUSTOM3.xyz;
	}
	// The heads of the tall humans (plain_face) have their own measures, in the metres of the model as it stands: .17 more
	// than here, where the legs are drawn together.
	float tall = VERTEX.y+.17;
	if (throat_only && plain_face && tall < throat.w && !(tall > .835 && VERTEX.z > .034)) {
		vec2 middle = vec2(0.,throat.x);
		vec2 size = throat.yz*max(smoothstep(throat_end.x,throat_end.y,tall),.05);
		vec2 out_by = (VERTEX.xz-middle)/size;
		float far = length(out_by);
		if (far > 1.) {
			VERTEX.xz = middle+out_by/far*size;
			NORMAL = normalize(vec3(out_by.x/size.x,0.,out_by.y/size.y));
		}
	}
	if (throat_only && !plain_face && VERTEX.y < (VERTEX.z < -.045 ? .850 : .820) && !(VERTEX.y > .750 && VERTEX.z > .03)) {
		// The shoulders behind the jaw are drawn in to a neck that fits the collar.
		bool low = VERTEX.y < .757;
		vec2 middle = vec2(0.,low ? .020 : .035);
		vec2 size = low ? vec2(.088,.095) : vec2(.096,.110);
		vec2 out_by = (VERTEX.xz-middle)/size;
		float far = length(out_by);
		if (far > 1.) {
			VERTEX.xz = middle+out_by/far*size;
			NORMAL = normalize(vec3(out_by.x/size.x,0.,out_by.y/size.y));
		}
	}
	if (ears_off && plain_face && tall > .8895 && tall < .938 && VERTEX.z > -.010 && VERTEX.z < .024) {
		float cheek = mix(.038,.0495,clamp((tall-.891)/.042,0.,1.))-.005*(1.-smoothstep(-.004,.012,VERTEX.z));
		if (abs(VERTEX.x) > cheek) {
			NORMAL = vec3(sign(VERTEX.x),0.,0.);
			VERTEX.x = NORMAL.x*cheek;
		}
	}
	if (ears_off && !plain_face && VERTEX.y > .8225 && VERTEX.y < .902 && VERTEX.z > -.012 && VERTEX.z < .050) {
		float cheek = mix(.0885,.0935,smoothstep(-.012,.012,VERTEX.z))-.007*smoothstep(.014,.022,VERTEX.z); // deeper where the other ear covers it
		if (abs(VERTEX.x) > cheek) {
			NORMAL = vec3(sign(VERTEX.x),0.,0.);
			VERTEX.x = NORMAL.x*cheek;
		}
	}
	if (ears_only && ears_length != 1.) {
		// Along the line from the root to the tip; what lies on the head stays.
		vec3 root = vec3(.098,.860,.025);
		vec3 tip = vec3(.133,.901,-.018);
		vec3 mirror = vec3(sign(VERTEX.x),1.,1.);
		vec3 line = normalize(tip-root);
		float more = (ears_length-1.)*smoothstep(.0955,.105,abs(VERTEX.x));
		VERTEX += line*mirror*more*max(dot(VERTEX*mirror-root,line),0.);
		NORMAL = normalize(NORMAL-line*mirror*dot(NORMAL,line*mirror)*more/(1.+more));
	}
	if (ears_only) VERTEX.x += sign(VERTEX.x)*.003*smoothstep(.010,.030,VERTEX.z);
	VERTEX = VERTEX*crown.w+crown.xyz;
	VERTEX.x += sign(VERTEX.x)*(ears_out.x-ears_out.y*max(ears_out.z-VERTEX.y,0.));
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float side = p.x < 0. ? -1. : 1.;
	float x = abs(p.x);
	float y = p.y;
	float arm = throat_only ? 0. : CUSTOM0.w;
	float head = CUSTOM1.w;
	bool long_neck = CUSTOM2.w < -.5; // "neck_turn" in orc_body.gd: the head is shaded by another weight than it turns by
	on_head = long_neck ? -CUSTOM2.w-1. : head;
	on_arm = arm;
	vec3 flap = CUSTOM2.xyz;
	float tail = max(CUSTOM2.w,0.);
	p.y += waist_lift*smoothstep(waist_cut-.07,waist_cut,y)*(1.-arm);
	if (tail > 0.) {
		// It swings from its root, wider with the steps.
		float out_by = max(0.,-.12-p.z);
		p.x += out_by*mix(.16*sin(TIME*1.5-out_by*6.),.30*sin(phase-out_by*6.),min(1.,pace));
		p.y = max(p.y,.02);
	}
	float skirt = min(1.,flap.x+flap.y+flap.z)*(1.-arm);
	float leg = (1.-smoothstep(.275,.374,y))*smoothstep(.0,.006+.042*smoothstep(.225,.33,y),x)*(1.-arm)*(1.-tail);
	float hang = 1.-smoothstep(.275,.374,y);
	vec3 axis = vec3(side,-1.,0.)*.70710678;
	vec3 l = CUSTOM0.xyz;
	vec3 ln = CUSTOM1.xyz;
	float along = dot(l,axis);
	float elbow = arm_landmarks.x;

	// The sliders, in rest space.
	float chest = smoothstep(.36,own_shoulder.y-.01,y)*(1.-head);
	p.x += (build-1.)*max(chest,arm)*side*min(x,own_shoulder.x);
	float top = own_shoulder.y+.03;
	if (y > .27 && y < top) {
		float trunk = smoothstep(.27,.36,y)*(1.-smoothstep(top-.07,top,y))*(1.-arm)*(1.-head);
		float waist = (waist_width-1.)*(1.-smoothstep(.38,.51,y));
		float belly = torso_round*(1.-smoothstep(.0,.16,abs(y-.435)));
		float solid = torso_solid*smoothstep(.36,.53,y);
		vec2 fit = vec2(1.)+trunk*vec2(waist+.36*belly+.26*solid,.46*belly+.38*solid);
		float hip_curve = waist_round*trunk*(1.-smoothstep(.0,.115,abs(y-.362)));
		float core = waist_solid*trunk*(1.-smoothstep(.405,.49,y));
		fit *= vec2(1.)+vec2(.21,.34)*hip_curve+vec2(.24,.18)*core;
		p.xz *= fit;
		p.z += .028*belly*trunk+.015*hip_curve;
		n.xz /= fit;
	}
	if (leg > 0. && leg_width != 1.) {
		vec2 middle = own_legs == 1. ? vec2(side*.107,.005) : vec2(side*(own_hip.x+own_knee.x),own_hip.y);
		float width = mix(1.,leg_width,leg*(1.-skirt));
		p.xz = middle+(p.xz-middle)*width;
		n.xz /= width;
	}
	if (neck_width != 1.) {
		float band = (1.-smoothstep(.0,.05,abs(y-own_neck)))*(1.-smoothstep(.052,.125,length(p.xz)));
		if (human_skin) band *= 1.-head; // the head is a mesh of its own
		p.xz *= 1.+(neck_width-1.)*band;
	}
	vec3 neck = vec3(0.,own_neck,0.);
	p += (p-neck)*((head_scale-1.)*head);
	p.y += neck_offset*head;

	float extra = (LEGS-1.)*.33;
	p.y += min(y-.33,0.)*(own_legs-1.); // the crotch, drawn together as the legs are
	float spine = clamp((y-.33)/(own_shoulder.y-.33),0.,1.);
	float rise = torso_offset*spine;
	if (rigged) {
		vec3 q = p;
		q.y += extra+rise;
		neck.y += neck_offset+extra+torso_offset;
		float upper_w = smoothstep(.36+own_waist,.46+own_waist,y);
		vec3 r = mix((rig_hips*vec4(q,1.)).xyz,(rig_chest*vec4(q,1.)).xyz,upper_w);
		vec3 rn = mix(mat3(rig_hips)*n,mat3(rig_chest)*n,upper_w);
		if (long_neck) {
			// Each height of the neck turns by its part of the angle, which keeps its girth.
			if (head > 0.) {
				mat3 twist = part_turn(mat3(rig_chest),rig_head,head);
				r = (rig_chest*vec4(neck,1.)).xyz+twist*(q-neck);
				rn = twist*n;
			}
		} else {
			r = mix(r,(rig_chest*vec4(neck,1.)).xyz+rig_head*(q-neck),head);
			rn = mix(rn,rig_head*n,head);
		}
		if (arm > 0.) {
			float fore_w = smoothstep(elbow-.032,elbow+.032,along);
			l = scale_arm(l,axis,along);
			vec3 s = side < 0. ? rig_shoulder_r : rig_shoulder_l;
			vec3 e = side < 0. ? rig_elbow_r : rig_elbow_l;
			mat3 u = side < 0. ? rig_upper_r : rig_upper_l;
			mat3 f = side < 0. ? rig_fore_r : rig_fore_l;
			vec4 wrist = side < 0. ? sword_wrist : left_wrist;
			if (wrist.w < 1.) {
				// The turn of the hand, spread over the lower half of the forearm.
				vec3 palm = axis*(arm_landmarks.z+arm_landmarks.y*(arms-1.));
				vec4 rot = part_of(wrist,smoothstep(mix(elbow,arm_landmarks.y,.5),arm_landmarks.y+.030,along));
				l = palm+spin(rot,l-palm);
				ln = spin(rot,ln);
			}
			float twist = side < 0. ? rig_twist_r : rig_twist_l;
			if (twist != 0.) {
				float back = -.5*twist*(1.-smoothstep(elbow*.4,elbow*.93,along));
				vec4 rot = vec4(axis*sin(back),cos(back));
				l = spin(rot,l);
				ln = spin(rot,ln);
			}
			// Where the arm joins the trunk it turns only part of the way with it, about the shoulder.
			vec4 joint = part_of(side < 0. ? rig_joint_r : rig_joint_l,arm);
			vec3 hung = mat3(rig_chest)*l;
			vec3 upper_r = mix(s+spin(joint,hung),s+u*l,arm*arm);
			vec3 lower_r = e+f*(l-axis*elbow*arms);
			r = mix(r,mix(upper_r,lower_r,fore_w),arm);
			rn = mix(rn,mix(u*ln,f*ln,fore_w),arm);
		}
		if (leg > 0.) {
			vec3 o = vec3(q.x-side*own_hip.x,(y-.33)*LEGS,q.z-own_hip.y);
			vec3 kl = own_knee*vec3(side,LEGS,1.);
			vec3 al = own_ankle*vec3(side,LEGS,1.);
			float shin_w = 1.-smoothstep(kl.y-.035,kl.y+.035,o.y);
			float foot_w = 1.-smoothstep(al.y-.012,al.y+.012,o.y);
			vec3 k = side < 0. ? rig_knee_r : rig_knee_l;
			vec3 a = side < 0. ? rig_ankle_r : rig_ankle_l;
			mat3 th = side < 0. ? rig_thigh_r : rig_thigh_l;
			mat3 sh = side < 0. ? rig_shin_r : rig_shin_l;
			mat3 ft = side < 0. ? rig_foot_r : rig_foot_l;
			mat3 bend = part_turn(th,sh,shin_w);
			vec3 posed = mix(k+bend*(o-kl),a+ft*(o-al),foot_w);
			vec3 posed_n = mix(bend*n,ft*n,foot_w);
			vec3 sn = n;
			vec3 walked = (rig_hips*vec4(stride_leg(p,y,side,sn),1.)).xyz;
			r = mix(r,mix(walked,posed,rig_legs),leg);
			rn = mix(rn,mix(mat3(rig_hips)*sn,posed_n,rig_legs),leg);
		}
		if (skirt > 0.) {
			vec3 sn = n;
			vec3 draped = skirt_pose(p,y,flap,sn);
			r = mix(r,(rig_hips*vec4(mix(q,draped,hang),1.)).xyz,skirt);
			rn = mix(rn,mat3(rig_hips)*mix(n,sn,hang),skirt);
		}
		if (tail > 0.) {
			// Low down it lies along the ground.
			float middle = mix(.33,.11,smoothstep(-.10,-.34,p.z));
			float lies = max(rig_floor,0.)+.030-(rig_hips*vec4(p.x,middle+extra,p.z,1.)).y;
			r.y += max(lies,0.);
		}
		r.y = mix(r.y,above_ground(r.y),skirt);
		if (r.y < rig_floor) r.y = rig_floor+(r.y-rig_floor)*.02;
		VERTEX = r;
		NORMAL = normalize(rn);
	} else {
		float sprint = clamp(pace-2.,0.,1.);
		float speed = clamp(pace-1.,0.,1.)+.12*sprint;
		float active_mix = min(1.,pace);
		float idle = 1.-active_mix;
		float wave = sin(phase)*side;
		float cycle = TIME*1.9634954;
		float breath = sin(cycle);
		if (arm > 0.) {
			vec3 shoulder = own_shoulder*vec3(side*build,1.,1.);
			vec3 a = scale_arm(l,axis,along);
			float out_by = arm_hang-idle*.016*sin(cycle-.45);
			mat2 drop = turn(-side*(.78539816-out_by));
			a.xy = drop*a.xy;
			ln.xy = drop*ln.xy;
			float bent = smoothstep(elbow-.035,elbow+.035,along);
			float flex = mix(.28+.91*speed-.12*wave,.23+.03*sin(cycle-.8),idle);
			mat2 bend = turn(-bent*flex);
			float down = elbow*arms*cos(out_by);
			a.y += down;
			a.yz = bend*a.yz;
			a.y -= down;
			ln.yz = bend*ln.yz;
			mat2 swing = turn(mix(wave*(.34+.39*speed)+.14+.35*speed,.075+.025*side+.018*sin(cycle-.35),idle));
			a.yz = swing*a.yz;
			ln.yz = swing*ln.yz;
			p = mix(p,shoulder+a,arm);
			n = mix(n,ln,arm);
		}
		p.y += extra+mix(rise,torso_offset,arm);
		if (leg > 0. || skirt > 0.) {
			vec3 sn = n;
			vec3 stepped = mix(p,stride_leg(p,y,side,sn),leg);
			vec3 stepped_n = mix(n,sn,leg);
			sn = n;
			vec3 draped = mix(p,skirt_pose(p,y,flap,sn),hang);
			p = mix(stepped,draped,skirt);
			n = mix(stepped_n,mix(n,sn,hang),skirt);
		}
		mat2 lean = turn((.19*min(speed,1.)+.20*sprint)*mix(smoothstep(.32,.55,y),1.,arm));
		p.y -= .33+extra;
		p.yz = lean*p.yz;
		p.yz += vec2(-.014,.036)*sprint*smoothstep(.085,.33,y);
		float bounce = mix(.008,-.014-.010*speed,clamp(pace-1.,0.,1.));
		p.y += .33+extra+active_mix*LEGS*(-.008-.004*speed+bounce*cos(phase*2.));
		n.yz = lean*n.yz;
		float upper = idle*mix(spine,1.,arm);
		p += vec3(.004*sin(cycle+1.25),.0055*breath,.003*breath)*upper;
		p.y = mix(p.y,above_ground(p.y),skirt);
		VERTEX = p;
		NORMAL = normalize(n);
	}
}

// The lid comes down over the white as far as the lower rim, a dark line along its edge. What is left of the black
// rim around it stays, as the crease of the socket.
float shut_now() {
	if (ex_shut > 0 || closed_eye == (rest.x < 0. ? 1 : 2)) return 1.;
	return 1.-(1.-blink)*clamp(ex_open,0.,1.);
}

vec3 lids(vec3 c) {
	if (rest.z < .03) return c;
	float shut = shut_now();
	if (shut <= .001) return c;
	// In radii of the white, x towards the temple.
	vec2 q = (vec2(abs(rest.x),rest.y)-eye_place.xy)/eye_place.z;
	q.y = (q.y-q.x*eye_shape.y)/eye_shape.x;
	float aa = max(length(fwidth(q))*.6,.004);
	float around = length(q);
	float rim = eye_place.w/eye_place.z;
	float inside = 1.-smoothstep(rim-.14-aa,rim-.14+aa,around);
	float bow = sqrt(max(1.25-q.x*q.x,0.));
	float edge = mix(bow*1.05,-.34*bow-.12,shut);
	vec3 lid = lid_color*mix(1.,.80,smoothstep(.55,.0,q.y-edge));
	// A fold across the lid once it is down.
	lid *= 1.-.28*shut*(1.-smoothstep(.05-aa,.05+aa,abs(q.y-edge-.62)))*smoothstep(1.,.7,abs(q.x));
	lid = mix(lid,vec3(.09,.07,.08),1.-smoothstep(.10-aa,.10+aa,abs(q.y-edge)));
	vec3 below = mix(c,lid_color*.80,smoothstep(.75,1.,shut));
	return mix(c,mix(below,lid,smoothstep(-.10-aa,-.10+aa,q.y-edge)),inside);
}

// The pixels of the front view the designs were drawn on, from the middle of the face: 1784 to the metre, the ground at 1993.
vec2 drawing() {
	return vec2(rest.x*1784./1.05,1993.-rest.y*1784.);
}

vec4 design(sampler2D paint, vec2 at, vec2 from, vec2 size) {
	vec2 uv = (at-from)/size;
	vec4 c = texture(paint,uv);
	return any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.))) ? vec4(0.) : c;
}

// Plain skin where the painted eyes, the furrow between them and the nose were.
vec3 cleared(vec3 c) {
	float x = abs(rest.x);
	float low = mix(.8215,.8325,smoothstep(.030,.034,x));
	float area = (1.-smoothstep(.080,.086,x))*smoothstep(low-.001,low+.001,rest.y)*(1.-smoothstep(.895,.899,rest.y))*smoothstep(.05,.06,rest.z);
	return mix(c,lid_color,area);
}

// Plain skin where a tusk was, down to the line of the mouth, which goes on to its corner.
vec3 tuskless(vec3 c) {
	if (rest.z < .03 || (tusks_off&(rest.x < 0. ? 1 : 2)) == 0) return c;
	float x = abs(rest.x);
	float line = .8110-3.05*x*x;
	float aa = clamp(fwidth(rest.y)*.6,.0002,.001);
	float area = smoothstep(.0285,.0300,x)*(1.-smoothstep(.062,.064,x))*smoothstep(line-aa,line+aa,rest.y)*(1.-smoothstep(.8315,.8330,rest.y));
	return mix(c,lid_color,area);
}

// Plain skin where the whole mouth was, with the tusks and the shadow of the lip.
vec3 mouthless(vec3 c) {
	float x = abs(rest.x);
	return mix(c,lid_color,smoothstep(.03,.04,rest.z)*(1.-smoothstep(.066,.068,x))*smoothstep(.7825,.7840,rest.y)*(1.-smoothstep(.8315,.8330,rest.y)));
}

// Plain skin where its own ear was.
vec3 earless(vec3 c) {
	if (plain_face) {
		float round_it = length((rest.zy-vec2(.005,.744))/vec2(.019,.027));
		return mix(c,lid_color,step(.03,abs(rest.x))*(1.-smoothstep(.96,1.,round_it)));
	}
	float away = length((rest.zy-vec2(.018,.861))/vec2(.034,.042));
	return mix(c,lid_color,step(.07,abs(rest.x))*smoothstep(0.,.001,rest.y-.829*step(.015,rest.z))*(1.-smoothstep(.96,1.,away)));
}

// The ear of another skin: its tones in the skin of a human, the shadows warmer.
vec3 borrowed(vec3 c) {
	const vec3 weights = vec3(.3,.55,.15);
	float mask = smoothstep(.05,.11,(c.g-max(c.r,c.b))/max(c.g,.001));
	float tone = dot(c,weights)/dot(ears_skin,weights);
	if (plain_face) {
		// The broad black lines of the orc are too heavy for the fine ears of the tall humans: no more than a soft shadow there.
		tone = mix(.80,1.,smoothstep(.05,.85,tone));
		return lid_color*pow(vec3(tone),vec3(.6,1.25,1.35));
	}
	return mix(c,lid_color*pow(vec3(tone),vec3(.75,1.15,1.15)),mask);
}

// The pixels of the drawings for the tall humans, from the middle of the face: 3330 to the metre, the eyes at 90.
const float TALL_PIXELS = 3330.;
vec2 tall_drawing() {
	return vec2(rest.x,.9183-.17-rest.y)*TALL_PIXELS+vec2(0.,90.);
}

// Whether a place of the face is above the whole of the lashes a tall human was made with, where its brow is.
float over_lashes(float x, float y) {
	float between = .9183+.29*(x-.011)+.0030*smoothstep(.0105,.0150,x);
	return smoothstep(between-.0004,between+.0004,y);
}

// Plain skin where the eyes, the brows or the mouth of a tall human were. The brows lie close over the corners of the eyes.
vec3 tall_cleared(vec3 c) {
	float x = abs(rest.x);
	float y = rest.y+.17;
	float over = over_lashes(x,y);
	float upper = smoothstep(.003,.005,x)*(1.-smoothstep(.050,.052,x))*smoothstep(.904,.906,y)*(1.-smoothstep(.943,.945,y))*smoothstep(.022,.026,rest.z);
	float area = upper*(eye_design > 0 && brow_design ? 1. : eye_design > 0 ? 1.-over : brow_design ? over : 0.);
	if (mouth_design) area = max(area,(1.-smoothstep(.026,.028,x))*smoothstep(.8655,.8670,y)*(1.-smoothstep(.8865,.8880,y))*smoothstep(.03,.034,rest.z));
	return mix(c,lid_color,area);
}

// The dark red contour under the jaw of a tall human and up to its ear: the shadow painted on the throat takes its place.
vec3 jaw_cleared(vec3 c) {
	const vec3 weights = vec3(.3,.55,.15);
	float x = abs(rest.x);
	float y = rest.y+.17;
	float top = mix(.866,.888,smoothstep(.016,.024,x))+.010*smoothstep(.028,.031,x)*(1.-smoothstep(.042,.044,x)); // not the mouth, nor the ear
	float area = smoothstep(.832,.838,y)*(1.-smoothstep(top-.001,top+.001,y))*smoothstep(-.004,.004,rest.z);
	float ink = 1.-smoothstep(.60,.72,dot(c,weights)/dot(lid_color,weights));
	return mix(c,lid_color*vec3(.83,.67,.68),area*ink);
}

// How far the eye is open with the slider and the blink, 1 as it is drawn.
float tall_opening() {
	if (ex_shut > 0 || closed_eye == (rest.x < 0. ? 1 : 2)) return 0.;
	return (1.-blink)*ex_open*(eye_opening < .4 ? eye_opening/.4 : 1.+.45*(eye_opening-.4));
}

// Row 0 to 3 of eye_parts at a place of the drawing. Nothing of a row shows in the next one.
vec4 eye_part(float row, vec2 at) {
	vec2 uv = (at-design_window.xy)/design_window.zw;
	vec4 c = texture(eye_parts,vec2(uv.x,(row+clamp(uv.y,.005,.995))*.25));
	return any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.))) ? vec4(0.,0.,0.,row == 3. ? 1. : 0.) : c;
}

// A lash in the pixels of the drawing, from its root to its tip.
float tall_lash(vec2 p, vec2 root, vec2 d, float width, float aa) {
	float t = clamp(dot(p-root,d)/max(dot(d,d),.0001),0.,1.);
	return 1.-smoothstep(-aa,aa,length(p-root-t*d)-width*(1.-t));
}

// The drawing with the eyes moved apart and up as far as the human's (eye_shift in mini.gdshader), for the size of these: x is
// counted from the middle of the face.
const float HUMAN_EYE = 42.; // pixels of the drawing for the .038 from the middle of the human's eye to its corner
vec2 tall_eye_at() {
	vec2 at = tall_drawing();
	return vec2(abs(at.x)-.067*(eye_gap-1.)*HUMAN_EYE/.038,at.y+.05*(eye_height-1.)*HUMAN_EYE/.038);
}

// The eyes of TALL_EYES in another size or place, further open or shut, with an iris of another colour or size, or other lashes.
vec3 adjusted(vec3 c, out float cover) {
	vec2 at = tall_eye_at();
	float side = rest.x < 0. ? -1. : 1.;
	// Eyes moved apart reach round to the ears: the further out, the less the corners go along.
	at.x += .067*max(eye_gap-1.,0.)*HUMAN_EYE/.038*.75*smoothstep(95.,175.,at.x);
	vec2 p = design_eye.xy+(at-design_eye.xy)/eye_scale;
	float aa = max(fwidth(at.y)*.6/eye_scale,.5);
	float open = tall_opening();
	// The lids go to and from the line on which they meet; the iris moves with them and stays round.
	float u = (p.x-design_eye.x)/design_eye.z;
	float closed = design_shut.x+design_shut.y*(p.x-design_eye.x)+design_shut.z*(1.-min(u*u,1.));
	vec2 from = vec2(p.x,closed+(p.y-closed)/max(.04,open));
	vec4 lid = eye_part(0.,from*vec2(side,1.));
	vec4 white = eye_part(1.,from*vec2(side,1.));
	float iris_closed = design_shut.x+design_shut.y*(design_iris.x-design_eye.x)+design_shut.z;
	vec2 middle = vec2(design_iris.x,iris_closed+(design_iris.y-iris_closed)*open);
	vec4 iris = eye_part(2.,(design_iris.xy+(p-middle)/max(iris_size,.01))*vec2(side,1.));
	if (iris_tint) {
		float glint = smoothstep(.84,.94,min(iris.r,min(iris.g,iris.b)));
		iris.rgb = mix(min(eye*dot(iris.rgb,vec3(.3,.55,.15))/design_iris.w,vec3(1.)),iris.rgb,glint);
	}
	white.rgb = mix(white.rgb,iris.rgb,iris.a);
	// Shorter lashes end before their tips.
	float tip = eye_part(3.,from*vec2(side,1.)).r;
	lid.a *= 1.-smoothstep(.03,.10,tip)*smoothstep(-.06,.06,tip-lash/.4)*smoothstep(.4,.36,lash);
	float alpha = lid.a+white.a;
	vec3 paint = (lid.rgb*lid.a+white.rgb*white.a)/max(alpha,.001);
	alpha = min(alpha,1.);
	// Longer ones grow out of the lids.
	float grown = max(0.,(lash-.4)/.6);
	if (grown > 0.) {
		float ink = 0.;
		for (int i=0;i<6;i++) {
			vec2 root = design_lashes[i];
			float shut_there = design_shut.x+design_shut.y*(root.x-design_eye.x)+design_shut.z*(1.-min(pow((root.x-design_eye.x)/design_eye.z,2.),1.));
			root.y = shut_there+(root.y-shut_there)*open;
			ink = max(ink,i < 3 ? tall_lash(p,root,vec2(13.+2.*float(i),-15.)*grown,3.,aa) : tall_lash(p,root,vec2(6.,11.)*grown,1.7,aa));
		}
		ink *= smoothstep(0.,.12,grown);
		paint = mix(paint,max(eye_part(0.,(design_lashes[1]+vec2(0.,6.))*vec2(side,1.)).rgb,vec3(.10,.05,.05)),ink/max(alpha+ink*(1.-alpha),.001));
		alpha += ink*(1.-alpha);
	}
	alpha *= smoothstep(.022,.030,rest.z);
	float shut = 1.-smoothstep(.02,.24,open);
	float line = (1.-smoothstep(-aa,aa,abs(p.y-closed)-3.*(1.-pow(min(abs(u),1.),4.))))*step(abs(u),1.);
	cover = white.a*(1.-shut);
	c = mix(c,paint,alpha*(1.-shut));
	return mix(c,vec3(.13,.04,.04),line*shut);
}

// Whether a colour of the dyed face is as light as its skin, and no line.
float skin_tone(vec3 c) {
	const vec3 weights = vec3(.3,.55,.15);
	return smoothstep(.58,.80,dot(c,weights)/max(dot(skin,weights),.02));
}

// The eyes of the human mini on a tall human: theirs are .038 to either side of .074, .766.
vec3 humans_eye(vec3 c, out float cover) {
	cover = 0.;
	if (rest.z < .022 || eyepatch > 0 && (rest.x < 0.) == (eyepatch == 1)) return c;
	vec2 at = tall_eye_at();
	vec2 q = vec2(.074,.766)+vec2(at.x-88.,92.-at.y)*.038/HUMAN_EYE/eye_scale;
	float reach = shape >= 24 ? .136 : .128;
	float edge = smoothstep(.0,.016,min(reach-q.x,min(q.y-.709,.816-q.y)))*smoothstep(.006,.038,q.x);
	if (q.x > reach || q.y < .709 || q.y > .816) return c;
	bool kept_shut = closed_eye == (rest.x < 0. ? 1 : 2);
	float opening = kept_shut || eye_type == 1 ? 0. : (1.-blink)*ex_open*(eye_opening < .4 ? eye_opening/.4 : 1.+.45*(eye_opening-.4));
	cover = eye_cover(q,opening);
	c = human_eye(c,q,opening,rest.x < 0. ? -ex_gaze : ex_gaze,kept_shut,edge);
	if (shape == 21 && wrinkle > 0. && (ex_shut != 4 || kept_shut))
		c *= mix(vec3(1.),vec3(.86,.72,.71),edge*eye_wrinkles(q)*wrinkle*(1.-cover)*skin_tone(c));
	return c;
}

// Where the brow it was made with is painted. Its ink is darker than the skin, which "c" has the colour of.
float brow_ink(vec3 c) {
	const vec3 weights = vec3(.3,.55,.15);
	float x = abs(rest.x);
	float y = rest.y+.17;
	float place = smoothstep(.006,.008,x)*(1.-smoothstep(.050,.052,x))*over_lashes(x,y)*(1.-smoothstep(.943,.945,y))*smoothstep(.022,.026,rest.z);
	return place*(1.-smoothstep(.62,.90,dot(c,weights)/dot(skin,weights)));
}

// cover: how far the white and the iris are over the skin there.
vec3 designed(vec3 c, out float cover) {
	cover = 0.;
	if (plain_face && human_eyes) return humans_eye(c,cover);
	if (plain_face && (iris_tint || eye_scale != 1. || eye_gap != 1. || eye_height != 1. || abs(eye_opening-.4) > .001 || abs(lash-.4) > .001 || iris_size != 1.))
		return rest.z < .022 || eyepatch > 0 && (rest.x < 0.) == (eyepatch == 1) ? c : adjusted(c,cover);
	if (rest.z < (plain_face ? .022 : .05)) return c;
	vec2 at = plain_face ? tall_drawing() : drawing();
	vec4 paint = design(eye_design_paint,at,design_window.xy,design_window.zw);
	// No brow or corner of an eye round the patch.
	if (eyepatch > 0 && (rest.x < 0.) == (eyepatch == 1)) paint.a *= plain_face ? 0. : 1.-smoothstep(24.,30.,abs(at.x))*(1.-smoothstep(470.,476.,at.y));
	float shut = shut_now();
	if (shut > .001) {
		// The lid comes down from the brow, to a line that sags in the middle.
		float out_by = abs(at.x)-design_eye.x;
		float u = out_by/design_eye.z;
		float top = design_top.x+design_top.y*out_by;
		float edge = mix(top,design_shut.x+design_shut.y*out_by+design_shut.z*(1.-u*u),shut);
		float aa = max(fwidth(at.y)*.6,.5);
		float within = (1.-smoothstep(.97,1.03,length(vec2(u,(at.y-design_eye.y)/design_eye.w))))*smoothstep(top-aa,top+aa,at.y);
		paint.a *= 1.-within*max(1.-smoothstep(edge-aa,edge+aa,at.y),smoothstep(.7,.95,shut));
		float line = within*(1.-smoothstep(2.6-aa,2.6+aa,abs(at.y-edge)));
		paint = mix(paint,vec4(.13,.04,.04,1.),line*smoothstep(0.,.15,shut));
	}
	cover = smoothstep(.5,.9,paint.a);
	return mix(c,paint.rgb,paint.a);
}

// The human's cut (eye_scar in mini.gdshader), from the forehead over the eye to the cheek, in the size of this face.
// x: the healed skin, y: its darker rim. paint: the face before it is dyed, which tells the skin from the eye.
// slant: how far the line of sight runs sideways for its depth, only for a tall human.
vec2 scarred(vec3 paint, float slant) {
	if (rest.z < (plain_face ? .022 : .05) || (scar&(rest.x < 0. ? 1 : 2)) == 0) return vec2(0.);
	vec2 p = vec2(abs(rest.x),rest.y-eye_place.y)/.76+vec2(0.,.766);
	// On a tall human it goes along with eyes further apart, but not up, as on the human.
	if (plain_face) p = vec2(.074,.766)+vec2(tall_eye_at().x-88.,92.-tall_drawing().y)*.038/HUMAN_EYE;
	float t = (.880-p.y)/.180;
	if (t <= 0. || t >= 1.) return vec2(0.);
	float off = p.x-(.0415+.068*t-.0195*t*t);
	if (plain_face) {
		// As on the human: straight over the step from the brow to the lid, also from the side.
		const float SIZE = .038*3330./HUMAN_EYE;
		off -= slant*(SIZE*(rest.z-scar_depth+.0115*t)+.42*off);
	}
	float width = .0145*t*pow(1.-t,.6);
	float aa = clamp(fwidth(off)*.6,.0003,.002);
	float inside = (1.-smoothstep(-aa,aa,abs(off)-width))*min(1.,width/aa);
	float rim = 1.-smoothstep(-aa,aa,width-.0008-abs(off));
	if (plain_face) return vec2(inside,inside*rim)*smoothstep(.20,.32,(paint.r-paint.b)/max(paint.r,.001)); // the rest in fragment(), over its eyes
	const vec3 weights = vec3(.3,.55,.15);
	float on_skin = smoothstep(.20,.32,(paint.r-paint.b)/max(paint.r,.001))*smoothstep(.58,.80,dot(paint,weights)/dot(lid_color,weights));
	return vec2(inside,inside*rim)*on_skin;
}

// The strap goes all round the head, under the hair: up over the brow from the patch, down under the ear, and straight across the back.
// On the tall humans the ears are lower for the eyes, and the strap steeper.
vec3 patched_tall(vec3 c) {
	vec3 p = rest+vec3(0.,.17,0.);
	if (eyepatch == 2) p.x = -p.x;
	bool low = p.x < -.026 || p.x < 0. && p.z < .020;
	float front = low ? .887+.48*max(p.z-.004,0.) : .9345+.55*p.x-1.6*p.x*p.x;
	float rise = low ? .48 : .55-3.2*p.x;
	float round_back = 1.-smoothstep(-.040,.004,p.z);
	float middle = mix(front,.921+.79*p.x,round_back);
	float away = abs(p.y-middle)/sqrt(1.+pow(mix(rise,.79,round_back),2.));
	float aa = max(fwidth(p.y)*.7,.0002);
	float strap = (1.-smoothstep(.0033-aa,.0033+aa,away))*(1.-smoothstep(.052,.053,abs(p.x)));
	float ink = smoothstep(.0021-aa,.0021+aa,away);
	c = mix(c,mix(vec3(.235,.225,.215),vec3(.045,.04,.04),ink),strap);
	if (p.z > .025) {
		vec2 at = vec2((p.x+.0262)*3290.-80.,(.919-p.y)*3160.+452.);
		vec4 paint = design(eyepatch_paint,at,vec2(-145.,398.),vec2(130.,106.));
		if (at.x > -28. && at.y > 486.) paint.a = 0.; // a speck in the corner of the drawing
		c = mix(c,paint.rgb,paint.a);
	}
	return c;
}

// Plain skin where the brow and the corner of the eye would show round the patch.
vec3 browless(vec3 c) {
	float x = eyepatch == 1 ? -rest.x : rest.x;
	float y = rest.y+.17;
	float area = smoothstep(.005,.007,x)*(1.-smoothstep(.046,.048,x))*smoothstep(.902,.904,y)*(1.-smoothstep(.940,.942,y))*smoothstep(.030,.034,rest.z);
	return mix(c,lid_color,area);
}

vec3 patched(vec3 c) {
	vec3 p = rest;
	if (eyepatch == 2) p.x = -p.x;
	float front = p.x < -.045 ? .8498+.767*(p.x+.0754) : .8917+.596*p.x-2.3*p.x*p.x;
	float front_rise = p.x < -.045 ? .767 : .596-4.6*p.x;
	float round_back = 1.-smoothstep(-.03,.03,p.z);
	float middle = mix(front,.8805+.4845*p.x,round_back);
	float away = abs(p.y-middle)/sqrt(1.+pow(mix(front_rise,.4845,round_back),2.));
	float aa = max(fwidth(p.y)*.7,.0003);
	float strap = (1.-smoothstep(.0058-aa,.0058+aa,away))*(1.-smoothstep(.103,.105,abs(p.x)));
	float ink = smoothstep(.0038-aa,.0038+aa,away);
	c = mix(c,mix(vec3(.235,.225,.215),vec3(.045,.04,.04),ink),strap);
	if (p.z > .05) {
		vec4 paint = design(eyepatch_paint,vec2(p.x*1784./1.05,1993.-p.y*1784.),vec2(-145.,398.),vec2(130.,106.));
		c = mix(c,paint.rgb,paint.a);
	}
	return c;
}

// The skin in its own colour, with the light and the lines it is painted with.
vec3 tinted(vec3 c) {
	if (human_skin) {
		// A broad black contour is painted down the inside of the legs: the shade of the skin beside it takes its place.
		float inside = (1.-smoothstep(.078,.088,abs(rest.x)))*smoothstep(.010,.018,rest.y)*(1.-smoothstep(.2560,.2575,rest.y)); // up to the hem of the shorts
		if (plain_face) inside = (1.-smoothstep(.0,.010,abs(rest.x)-(.100-.23*rest.y)))*smoothstep(.024,.036,rest.y)*(1.-smoothstep(.31,.33,rest.y))*smoothstep(.20,.32,(c.r-c.b)/max(c.r,.001)); // slimmer legs, set apart; not the shorts
		inside *= 1.-smoothstep(.05,.07,rest.z)*(1.-smoothstep(.05,.07,rest.y)); // not the lines of the toes
		c = mix(c,lid_color*.84,inside*(1.-smoothstep(.72,.82,c.r)));
		// dyed_skin() goes by the skin of the broad human: another one's is brought to that first.
		c = mix(c,c*vec3(.93,.70,.51)/lid_color,smoothstep(.20,.32,(c.r-c.b)/max(c.r,.001)));
		return dyed_skin(c,skin);
	}
	if (!skin_tinted) return c;
	float most = max(max(c.r,c.g),max(c.b,.001));
	float mask = skin_red ? smoothstep(.42,.56,(c.r-max(c.g,c.b))/most) : smoothstep(.05,.11,(c.g-max(c.r,c.b))/most);
	float value = most/(skin_red ? .84 : .76);
	vec3 dyed = mix(skin_tint*min(value,1.),vec3(1.),clamp(value-1.,0.,1.)*.6);
	return mix(c,dyed,mask);
}

// The light painted on the skin, evened out as on the human mini (body_skin in mini.gdshader): no gloss, and softer
// shadows in the skin's own hue, so that the light of the scene shapes it. The lines and the scars stay.
vec3 evened(vec3 c) {
	const vec3 weights = vec3(.3,.55,.15);
	float most = max(max(c.r,c.g),max(c.b,.001));
	float mask = human_skin ? smoothstep(.20,.32,(c.r-c.b)/most)*smoothstep(.02,.08,c.r-c.g)
		: skin_red ? smoothstep(.42,.56,(c.r-max(c.g,c.b))/most) : smoothstep(.05,.11,(c.g-max(c.r,c.b))/most);
	float tone = dot(c,weights)/dot(lid_color,weights);
	float soft = smoothstep(.42,.66,tone);
	float even = tone > 1. ? 1.+.15*(tone-1.) : mix(tone,1.,.38*soft);
	return mix(c,lid_color*mix(c/lid_color*even/max(tone,.01),vec3(even),.78),mask*soft);
}

// Shorts, bare skin and stockings where the trousers are painted. The plates, the straps and the black lines along them stay.
vec3 bared(vec3 c, vec2 uv) {
	const vec3 weights = vec3(.3,.55,.15);
	float tone = dot(c,weights);
	float marked = texture(trousers,uv).r;
	float cloth = smoothstep(.44,.56,marked);
	float edge = smoothstep(.34,.44,marked)*(1.-smoothstep(.56,.66,marked)); // a clean line along the plates and the straps
	float y = rest.y;
	float aa = clamp(fwidth(y)*.7,.0002,.002);
	float hem = thigh_ends.y+.16*clamp(abs(rest.x)-.030,0.,.070); // higher at the sides
	if (y > hem+.004) return c;
	float top = thigh_ends.x;
	// The folds of the trousers are not on the skin: it has the shadow under the hem, and a soft one over the stockings.
	float shade = mix(.80,1.,smoothstep(0.,.011,hem-y))*mix(.90,1.,smoothstep(0.,.005,y-top));
	vec3 bare = skin*mix(vec3(.90,.72,.70),vec3(1.),smoothstep(.55,1.,shade));
	bare *= mix(vec3(1.),vec3(.93,.84,.82),(1.-shade)*2.);
	vec3 knit = stocking*mix(1.,clamp(tone/dot(stocking,weights),.35,1.5),.55);
	float welt = smoothstep(top-.0075-aa,top-.0075+aa,y);
	knit *= 1.+.22*welt;
	const float line = .0008;
	float ink = max(1.-smoothstep(line-aa,line+aa,abs(y-top)),max(1.-smoothstep(line-aa,line+aa,abs(y-hem)),.6*(1.-smoothstep(line*.6-aa,line*.6+aa,abs(y-top+.0075)))));
	vec3 worn = mix(mix(knit,bare,smoothstep(top-aa,top+aa,y)),c,smoothstep(hem-aa,hem+aa,y));
	c = mix(c,mix(worn,vec3(.07,.055,.06),ink*.9),cloth);
	return mix(c,vec3(.07,.055,.06),edge*.9);
}

// The bare skin on clothes, in the same steps as that of the head, lines and shadows with it.
vec3 worn_skin(vec3 c, vec2 uv) {
	float place = texture(skin_places,uv).r;
	if (place < .004) return c;
	vec3 bare = evened(c);
	return mix(c,dyed_skin(bare*vec3(.93,.70,.51)/lid_color,skin),place);
}

void fragment() {
	vec3 c = texture(atlas,UV).rgb;
	if (ears_only) {
		// Round the ear: the cheek before it, the neck below, the skull behind and above.
		if (rest.z > .054 || rest.y < .8255 || rest.y > .889+.30*(.050-rest.z) || rest.z < .020 && abs(rest.x) < .0955 || abs(rest.x) < .080) discard;
		// On a tall human the cheek below them is left to the strap of the patch.
		vec2 at = rest.zy*.56+vec2(-.0045,.4334);
		if (plain_face && at.y < .8910+.48*max(at.x-.004,0.)) discard;
		c = borrowed(c);
	}
	if (half > 0 && (on_arm < .5 && rest.y < waist_cut+waist_rise*min(rest.x*rest.x/.0072,1.)-(half == 1 && plain_face ? .0015 : 0.)-(half == 1 && skin_below > 0. && texture(skin_places,UV).r > .5 ? skin_below : 0.)) != (half == 2)) discard;
	// The bare waist above the belt of a lower half is not worn with it.
	if (half == 2 && bare_skin && rest.y > waist_cut-.05 && texture(skin_places,UV).r > .5) discard;
	if (armored) {
		if (bare_thighs) c = bared(c,UV);
		if (bare_skin) c = worn_skin(c,UV);
		// Where the collar is, and what was head above it. The armours of the tall humans are split from theirs beforehand.
		float collar = plain_face ? .65 : .70;
		if (!plain_face && rest.y > collar && abs(rest.x) < .135 && (rest.y > .840 || c.r > .60 && c.r-c.g > .10 && c.r-c.b > .22*c.r)) discard;
		if (!FRONT_FACING && rest.y > collar) c *= .22; // down inside the collar
		if (half == 2) {
			float most = max(max(c.r,c.g),c.b);
			c = min(c*mix(steel_gain,vec3(1.),smoothstep(.18,.34,(most-min(min(c.r,c.g),c.b))/max(most,.01))),vec3(1.));
		}
	} else {
		if (ears_off) c = earless(c);
		if (tusks_off > 0) c = tuskless(c);
		if (plain_face) {
			c = jaw_cleared(c);
			if (eye_design == 0) c = lids(c);
			c = tall_cleared(c);
		} else {
			if (mouth_design) c = mouthless(c);
			c = eye_design > 0 ? cleared(c) : lids(c);
		}
		if (eyepatch > 0 && plain_face) c = browless(c);
		c = evened(c);
		vec2 cut = vec2(0.);
		if (scar > 0) {
			// The line of sight in the rest pose of the head.
			vec3 sight = transpose(mat3(VIEW_MATRIX*MODEL_MATRIX))*(PROJECTION_MATRIX[3][3] == 1. ? vec3(0.,0.,1.) : VIEW);
			if (rigged) sight = transpose(rig_head)*sight;
			cut = scarred(c,clamp(sign(rest.x)*sight.x/max(sight.z,.3),-1.4,1.4));
		}
		c = tinted(c);
		if (!plain_face) {
			c *= mix(vec3(1.),vec3(.86,.72,.73),cut.x);
			c *= mix(vec3(1.),vec3(.72,.65,.60),cut.y);
		}
		if (mouth_design && rest.z > .03) {
			vec4 paint = plain_face ? design(mouth_paint,tall_drawing(),vec2(-70.,215.),vec2(140.,65.))
				: design(mouth_paint,drawing(),vec2(-120.,490.),vec2(240.,135.));
			c = mix(c,paint.rgb,paint.a);
		}
		float own_brow = plain_face && !brow_design && (brow_tint || human_eyes) ? brow_ink(c) : 0.;
		vec3 browed = brow_tint ? mix(c,brow_color*.8,own_brow) : c;
		float cover = 0.;
		if (eye_design > 0) c = designed(c,cover);
		c = mix(c,browed,human_eyes ? smoothstep(.15,.6,own_brow) : smoothstep(0.,.2,own_brow));
		if (brow_design && rest.z > .022 && !(eyepatch > 0 && (rest.x < 0.) == (eyepatch == 1))) {
			vec4 paint = design(brow_design_paint,tall_drawing(),vec2(-160.,10.),vec2(320.,60.));
			if (brow_tint) paint.rgb = brow_color*min(dot(paint.rgb,vec3(.3,.55,.15))/brow_tone,1.15);
			c = mix(c,paint.rgb,paint.a);
		}
		if (plain_face && scar > 0) {
			cut *= (1.-cover)*skin_tone(c);
			c *= mix(vec3(1.),vec3(.86,.72,.73),cut.x);
			c *= mix(vec3(1.),vec3(.72,.65,.60),cut.y);
		}
		if (eyepatch > 0) c = plain_face ? patched_tall(c) : patched(c);
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
	if (field_toon) {
		// mini.gdshader's shading of clothes and armour in the field.
		vec3 n = normalize(NORMAL);
		float facing = dot(n,normalize(vec3(-.4,.7,.6)));
		float rim = abs(dot(n,VIEW));
		float luma = dot(c,vec3(.299,.587,.114));
		float width = clamp(fwidth(rim),.08,.18);
		float ink = 1.-smoothstep(.19-width,.19+width,rim);
		vec3 shade = mix(vec3(.64,.67,.79),vec3(1.),smoothstep(.12,.16,facing));
		vec3 painted = mix(vec3(luma),c,1.14)*shade;
		painted += vec3(.055,.055,.075)*smoothstep(.81,.85,facing);
		if (soft_head) {
			// The face as the human's: clear of the cast patches, a broad soft shadow on the far cheek and under the jaw.
			float across = rest.x/eye_place.x*(plain_face ? .82 : 1.); // the eyes of the tall bodies lie closer together for their heads
			// A bald head shows the whole edge of the cheek's shadow: wider there than under the human's hair. Coloured skin
			// keeps its hue, which the human's warm shadow would turn brown.
			float shadow = (human_skin ? smoothstep(1.42,1.66,across) : .6*smoothstep(1.1,2.3,across))+1.-smoothstep(.55,1.,on_head);
			vec3 warm = human_skin ? c*mix(vec3(1.04,1.01,.99),vec3(.90,.80,.79),min(shadow,1.))
				: mix(vec3(luma),c,1.14)*mix(1.,.82,min(shadow,1.));
			float face = smoothstep(.15,.75,on_head);
			painted = mix(painted,warm,face);
			ink = mix(ink,ink*smoothstep(1.2,1.9,abs(across)),face);
		}
		painted = mix(painted,painted*.14+vec3(.012,.008,.021),ink);
		painted = clamp(painted,vec3(0.),vec3(1.));
		EMISSION = (OUTPUT_IS_SRGB ? painted : pow(painted,vec3(2.2)))*night_tint;
		ALBEDO = vec3(0.);
	}
}
