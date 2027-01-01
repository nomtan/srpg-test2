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
uniform float arm_hang = .18; // of an empty arm, from straight down
uniform vec4 eye_place; // middle, radius of the white, radius of its black rim
uniform vec3 lid_color;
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
varying vec3 rest;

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
	vec3 hip = vec3(p.x,.33*legs,.02);
	vec3 b = vec3(0.,(y-.33)*legs,p.z-hip.z);
	float knee = 1.-smoothstep(.124,.217,y);
	vec2 angles = stride_angles(side);
	float recovery = max(0.,cos(phase+.46)*side);
	float foot = 1.-smoothstep(.036,.087,y);
	mat2 ankle = turn(foot*(angles.x-angles.y+.39*recovery));
	b.y += .276*legs;
	b.yz = ankle*b.yz;
	b.y -= .276*legs;
	mat2 fold = turn(knee*angles.y);
	b.y += .165*legs;
	b.yz = fold*b.yz;
	b.y -= .165*legs;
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
	float across = smoothstep(-.085,.085,p.x);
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
	vec2 knee = vec2(-.165*legs,p.z-.02);
	float low = 1.-smoothstep(.10,.24,y);
	mat2 lower = turn(-mix(bend.x,bend.y,low));
	vec2 b = turn(-bend.x)*knee+lower*(vec2((y-.33)*legs,p.z-.02)-knee);
	n.yz = lower*n.yz;
	vec3 posed = vec3(p.x,.33*legs+b.x,.02+b.y);
	posed.x += side*sin(spread)*max(.33*legs-posed.y,0.);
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

void vertex() {
	rest = VERTEX;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float side = p.x < 0. ? -1. : 1.;
	float x = abs(p.x);
	float y = p.y;
	float arm = CUSTOM0.w;
	float head = CUSTOM1.w;
	vec3 flap = CUSTOM2.xyz;
	float skirt = min(1.,flap.x+flap.y+flap.z)*(1.-arm);
	float leg = (1.-smoothstep(.275,.374,y))*smoothstep(.0,.006+.042*smoothstep(.225,.33,y),x)*(1.-arm);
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
		vec2 middle = vec2(side*.107,.005);
		float width = mix(1.,leg_width,leg*(1.-skirt));
		p.xz = middle+(p.xz-middle)*width;
		n.xz /= width;
	}
	if (neck_width != 1.) {
		float band = (1.-smoothstep(.0,.05,abs(y-own_neck)))*(1.-smoothstep(.052,.125,length(p.xz)));
		p.xz *= 1.+(neck_width-1.)*band;
	}
	vec3 neck = vec3(0.,own_neck,0.);
	p += (p-neck)*((head_scale-1.)*head);
	p.y += neck_offset*head;

	float extra = (legs-1.)*.33;
	float spine = clamp((y-.33)/(own_shoulder.y-.33),0.,1.);
	float rise = torso_offset*spine;
	if (rigged) {
		vec3 q = p;
		q.y += extra+rise;
		neck.y += neck_offset+extra+torso_offset;
		float upper_w = smoothstep(.36+own_waist,.46+own_waist,y);
		vec3 r = mix((rig_hips*vec4(q,1.)).xyz,(rig_chest*vec4(q,1.)).xyz,upper_w);
		r = mix(r,(rig_chest*vec4(neck,1.)).xyz+rig_head*(q-neck),head);
		vec3 rn = mix(mix(mat3(rig_hips)*n,mat3(rig_chest)*n,upper_w),rig_head*n,head);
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
			vec3 o = vec3(q.x-side*.076,(y-.33)*legs,q.z-.016);
			vec3 kl = vec3(side*.013,-.165*legs,-.016);
			vec3 al = vec3(side*.022,-.276*legs,-.011);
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
		p.y += .33+extra+active_mix*legs*(-.008-.004*speed+bounce*cos(phase*2.));
		n.yz = lean*n.yz;
		float upper = idle*mix(spine,1.,arm);
		p += vec3(.004*sin(cycle+1.25),.0055*breath,.003*breath)*upper;
		VERTEX = p;
		NORMAL = normalize(n);
	}
}

// The lid comes down over the white as far as the lower rim, a dark line along its edge. What is left of the black
// rim around it stays, as the crease of the socket.
vec3 lids(vec3 c) {
	if (rest.z < .03) return c;
	bool right = rest.x < 0.;
	float shut = 1.-(1.-blink)*clamp(ex_open,0.,1.);
	if (ex_shut > 0 || closed_eye == (right ? 1 : 2)) shut = 1.;
	if (shut <= .001) return c;
	// In radii of the white, x towards the temple.
	vec2 q = (vec2(abs(rest.x),rest.y)-eye_place.xy)/eye_place.z;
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

void fragment() {
	vec3 c = lids(texture(atlas,UV).rgb);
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
		painted = mix(painted,painted*.14+vec3(.012,.008,.021),ink);
		painted = clamp(painted,vec3(0.),vec3(1.));
		EMISSION = (OUTPUT_IS_SRGB ? painted : pow(painted,vec3(2.2)))*night_tint;
		ALBEDO = vec3(0.);
	}
}
