shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool field_toon = false;
global uniform vec3 night_tint;
uniform sampler2D atlas : filter_linear_mipmap;
uniform sampler2D eyes : filter_linear_mipmap, repeat_disable;
uniform sampler2D drawn_eyes : filter_linear_mipmap, repeat_disable; // outlines of shapes 8 and up, from tools/bake_mini_drawn_eyes.py
uniform sampler2D drawn_brows : filter_linear_mipmap, repeat_disable; // brow types 17 and up, from the same tool
uniform int part; // body, hair, scarf, torso, arms, boots, skirt, cloak, one-piece suit, gauntlets
uniform bool gauntlets = false; // they are worn: the hands, and the ends of the sleeves, are inside
uniform vec3 cloak_color;
uniform vec3 armor_base = vec3(.972549,.913725,.862745);
uniform vec3 armor_trim = vec3(.937255,.694118,.443137);
uniform vec3 armor_leather = vec3(.509804,.282353,.184314);
uniform vec3 suit_cloth = vec3(.568627,.537255,.360784);
// The hood of robe 0009 and the garment under its coat. The defaults are the painted blues (SCHOLAR_* in mini_model.gd).
uniform vec3 robe_hood = vec3(.231373,.290196,.352941);
uniform vec3 robe_inner = vec3(.231373,.294118,.341176);
uniform bool cloak_fitted; // cloaks 0002 and 0003, made in place by mini_cloak.gd
uniform bool cloak_scarf; // cloak 0003: no embroidery, its folds are painted
uniform vec2 hair_reach; // cloak 0001: how far the hair stands out over the nape, to the side and back
uniform bool cloak_pressed; // a shield is worn over the cloak
uniform sampler2D cloak_pattern : filter_linear_mipmap, repeat_disable; // along the hem
uniform sampler2D cloak_crest : hint_default_transparent, filter_linear_mipmap, repeat_disable; // on the back, laid out like the pattern
uniform sampler2D shoulder_cloth : filter_linear_mipmap, repeat_disable; // armour 0012, from tools/bake_mini_shoulder_cloth.py
uniform bool female;
uniform bool is_headgear; // part 1 as well: it moves with the head like the hair
uniform float cloth_room = 0.; // how far that cloth makes way for a collar or a cape under it
uniform bool is_hood; // headgear with a cloth around the neck, which stays on the shoulders
const vec3 GEAR_BASE = vec3(0.764706,0.713725,0.666667); // steel and cloth of the headgear, as painted
const vec3 GEAR_TRIM = vec3(0.235294,0.258824,0.470588); // its plume and hem, as painted
uniform vec3 gear_base = vec3(0.764706,0.713725,0.666667);
uniform vec3 gear_trim = vec3(0.235294,0.258824,0.470588);
uniform int head_cover = 0; // on the body: 1 inside a closed helmet, 2 under a hood
uniform vec4 hair_fit = vec4(1.,0.,0.,0.);
uniform int body_type = 0;
uniform float neck_offset = 0.;
uniform float leg_width = 1.;
uniform float neck_width = 1.0;
uniform float head_scale = 1.0;
uniform float build = 1.0;
uniform float waist_width = 1.0;
uniform float waist_round = 0.0;
uniform float waist_solid = 0.0;
uniform float torso_round = 0.0;
uniform float torso_solid = 0.0;
uniform float arms = 1.0;
uniform float arm_width = 1.0;
// Shoulder-space distances to elbow, wrist and grip, supplied by the same rig that places held gear.
uniform vec3 arm_landmarks;
uniform float torso_offset = 0.0;
uniform float legs = 1.0;
uniform float phase;
uniform float pace; // 0 standing, 1 walk, 2 run, 3 sprint; the field character eases between them
// Armed: the body is posed as segments by mini_combat.gd (character space, +Z forward, -X the right side).
// Pelvis and chest are whole transforms; the head, arm and leg segments are world rotations about their
// moved joints. rig_legs blends the legs from the stride to the posed feet.
uniform bool rigged;
uniform bool grip_left;
uniform bool grip_right = true;
uniform float rig_legs;
uniform mat4 rig_hips;
uniform mat4 rig_chest;
uniform mat3 rig_head;
uniform vec3 rig_shoulder_r;
uniform vec3 rig_elbow_r;
uniform mat3 rig_upper_r;
uniform mat3 rig_fore_r;
uniform vec4 sword_wrist = vec4(0., 0., 0., 1.);
uniform vec4 left_wrist = vec4(0., 0., 0., 1.);
uniform vec3 rig_shoulder_l;
uniform vec3 rig_elbow_l;
uniform mat3 rig_upper_l;
uniform mat3 rig_fore_l;
uniform vec4 rig_joint_r = vec4(0.,0.,0.,1.); // the upper arm's turn from the chest
uniform vec4 rig_joint_l = vec4(0.,0.,0.,1.);
// The part of that turn that only twists the arm about itself: none at the shoulder, all of it at the elbow, so that the pauldron stays upright.
uniform float rig_twist_r = 0.;
uniform float rig_twist_l = 0.;
uniform float rig_floor = -1000.; // sitting: cloth hanging below this height is laid out on it
uniform bool rig_cloaked = false; // and a cloak hangs behind it
uniform float rig_round = 0.; // how far the shoulder seams turn with the arms instead of being blended straight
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
uniform vec3 skin;
uniform vec3 eye;
uniform vec3 brow_color;
uniform int brow_type = 0;
uniform vec3 liner_color;
uniform vec3 lash_color;
uniform vec3 hair;
uniform float hair_shade = 1.; // evens out atlases painted paler than the other cuts
uniform bool has_hair;
uniform float scalp_tone = 1.; // brightness of the hair painted on the scalp
uniform vec3 ear_reach = vec3(0.); // moves the ears: outwards, then the left and the right one forwards
uniform bool elf_ears; // the mesh is one of mini_ears.gd, with the shape of the ears in its custom channels
uniform float ear_length = 1.;
uniform bool own_sideburns; // the hair mesh has them: paint none in front of the ear
uniform vec3 tips;
uniform vec3 under;
uniform bool two_tone;
uniform vec3 inner;
uniform vec3 cloth;
uniform int shape;
uniform int eye_type;
uniform int face_style = 0;
// Shape the jaw and eyes together. Keep the original subtle preset at 1.0.
float maturity() {
	return face_style == 0 ? 0. : .5 * (1. + float(clamp(face_style, 1, 4)));
}
uniform int mouth_shape = 0;
uniform sampler2D mouths : filter_linear_mipmap, repeat_disable;
uniform float lash;
uniform float eye_scale = 1.;
uniform float eye_gap = 1.; // distance between the eyes, 1 as sculpted
uniform float eye_height = 1.; // 1 as sculpted, .1 more raises the eyes by 5 thousandths
uniform float brow_gap = 1.; // and between the brows
uniform float brow_height = 1.; // 1 as painted, .1 more raises the brows by 5 thousandths
// How far outwards and up the eyes and the brows move.
vec2 eye_shift() {
	return vec2(.067*(eye_gap-1.),.05*(eye_height-1.));
}
vec2 brow_shift() {
	return vec2(.0745*(brow_gap-1.),.05*(brow_height-1.));
}
uniform float eye_opening = .4;
uniform float wrinkle = 0.;
uniform int scar = 0; // over an eye, bits: 1 the right one, 2 the left one (of the character)
uniform int closed_eye = 0; // kept as with eye_opening 0 whatever the expression: 1 the right one, 2 the left one (of the character)
uniform float iris_size = 1.0;
uniform float blink;
uniform float blush; // standing poses: hatched cheeks
uniform float sweat; // and a drop on the left cheek
// An expression (mini_expressions.gd), laid over the eyes, brows and mouth chosen in the editor. The defaults leave
// the face as it is. Right and left are the character's: the right side is -X, on the left of the screen.
uniform bool ex_marks = false; // whether an expression is on
uniform sampler2D ex_mouths : filter_linear_mipmap, repeat_disable;
uniform int ex_mouth = 0; // cell of ex_mouths, from 1; 0 keeps the chosen mouth
uniform bool ex_brows;
uniform vec4 ex_brow_r = vec4(0.); // raise, tilt (temple up), arch and pinch (towards the nose), in thousandths
uniform vec4 ex_brow_l = vec4(0.);
uniform float ex_open = 1.; // scales the opening of the lids
uniform vec2 ex_lid = vec2(2.,0.); // height and tilt of a lowered upper lid, in half-widths of the eye
uniform int ex_shut = 0; // closed eyes: 1 calm, 2 smiling, 3 strained; 4 a spiral instead of the eye
uniform int ex_eye = -1; // replaces the kind of iris
uniform float ex_iris = 1.;
uniform float ex_gaze = 0.; // sideways, in half-widths, positive towards +X
uniform float ex_blush = 0.;
uniform float ex_flush = 0.; // red across the nose, above 1 over the forehead too
uniform float ex_shadow = 0.; // between the eyes
uniform float ex_furrow = 0.;
uniform float ex_bags = 0.;
uniform float ex_gloom = 0.; // vertical lines on the right cheek
uniform int ex_tears = 0; // 1 a drop in one corner, 2 welling in both eyes
uniform int ex_sweat = 0; // bits: 1 left cheek, 2 forehead, 4 right cheek
uniform bool beard;
uniform bool is_beard;
uniform int style;
uniform bool gradient_on;
uniform int outfit;
uniform vec3 lining; // dark inside the armour at the armpits
varying vec3 rest;
varying float in_gauntlet; // how far down the arm, below 0 off it
varying float cape_inside; // towards the front: the lining of the cape of armour 0012
varying float cloak_hood; // weight of the hood in cloak 0001, marked by mini_cloak.gd
varying float cloak_side; // towards the back: the lining of the cloak has no embroidery

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

// Angles of one leg in the walk and run cycle: the thigh forwards, then the bend of the knee.
vec2 stride_angles(float side) {
	float sprint = clamp(pace-2.,0.,1.);
	float speed = clamp(pace-1.,0.,1.)+.12*sprint;
	float active_mix = min(1.,pace);
	float wave = sin(phase)*side;
	float lift = max(0.,cos(phase)*side);
	// Heel rises early in recovery, then the knee extends for contact.
	float recovery = max(0.,cos(phase+.46)*side);
	float flex = active_mix*(.10+recovery*(.72+.93*speed)+.23*speed);
	float thigh = active_mix*(wave*(.32+.38*speed)+.05+lift*(.32+.31*speed)+.14*speed);
	return vec2(thigh,flex);
}

// One leg of the walk and run cycle: the point p of the leg at rest height y, in standing space.
vec3 stride_leg(vec3 p, float y, float side, inout vec3 n) {
	vec3 hip = vec3(p.x,.33*legs,.02);
	vec3 b = vec3(0.,(y-.33)*legs,p.z-hip.z);
	float knee = 1.-smoothstep(.124,.217,y);
	vec2 angles = stride_angles(side);
	float thigh = angles.x;
	float flex = angles.y;
	float recovery = max(0.,cos(phase+.46)*side);
	// Level the sole during support and let the toes trail in recovery.
	float foot = 1.-smoothstep(.036,.087,y);
	mat2 ankle = turn(foot*(thigh-flex+.39*recovery));
	b.y += .276*legs;
	b.yz = ankle*b.yz;
	b.y -= .276*legs;
	mat2 fold = turn(knee*flex);
	b.y += .165*legs;
	b.yz = fold*b.yz;
	b.y -= .165*legs;
	mat2 stride = turn(-thigh);
	b.yz = stride*b.yz;
	n.yz = stride*fold*ankle*n.yz;
	return hip+b;
}

// Pitch of the thigh and of the shin, then the outward spread of the thigh, of a posed leg.
vec3 posed_angles(mat3 thigh, mat3 shin, float side) {
	mat3 local = transpose(mat3(rig_hips));
	vec3 t = local*thigh*vec3(0.,-1.,0.);
	vec3 s = local*shin*vec3(0.,-1.,0.);
	return vec3(atan(t.z,-t.y),atan(s.z,-s.y),atan(t.x*side,-t.y));
}

// The rotation part of the way from one to another, about their common axis (less than half a turn apart).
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

// Outfits 7 and 8 are robes 0006 and 0007, 9 is armour 0004, 10 armour 0008, 11 robe 0009, 12 armour 0010, 13 armour 0011, 14 armour 0012 (the same with a cape), 15 to 18 the clothes 0013 to 0016. Made on the base body, they need no fitting, and the body no tucking.
// Their arm and cape weights come with the mesh (mini_robe.gd).
bool is_robe() {
	return outfit >= 7;
}

// A long skirt drapes over the legs instead of bending with them. The front cloth is pushed out by
// the foremost thigh and shin, the back cloth by the trailing ones, and the sides sway with their leg.
// flap: weights of the front, back and side cloths. Returns standing space, like stride_leg.
vec3 skirt_pose(vec3 p, float y, vec3 flap, float cape, inout vec3 n) {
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
	vec2 bend = flap.x*front+flap.y*back*vec2(1.,.6)+flap.z*own.xy*(is_robe() ? vec2(.8,.6) : vec2(.6,.45));
	float spread = flap.z*max(own.z,0.);
	if (rig_floor > -999. && !is_robe()) {
		// Sitting: the thighs leave the side and back cloths behind. Low on the ground these trail backwards, less so under a cloak.
		bend = flap.x*front-(rig_cloaked ? .25*flap.z-.25*flap.y : .6*flap.y+flap.z)*vec2(.95*(1.-smoothstep(.10,.18,rig_hip_r.y)));
		spread = flap.z*.15;
	}
	bend *= 1.-.15*cape;
	float side = sign(p.x);
	// Hinge at the hip, then once more at the knee.
	vec2 knee = vec2(-.165*legs,p.z-.02);
	float low = 1.-smoothstep(.10,.24,y);
	mat2 lower = turn(-mix(bend.x,bend.y,low));
	vec2 b = turn(-bend.x)*knee+lower*(vec2((y-.33)*legs,p.z-.02)-knee);
	n.yz = lower*n.yz;
	vec3 posed = vec3(p.x,.33*legs+b.x,.02+b.y);
	posed.x += side*sin(spread)*max(.33*legs-posed.y,0.);
	return posed;
}

const float GEAR_LIFT = .020;
const float CLOAK_BASE = .152;
// Under a shield the cloak lies against the armour: past this depth only a trace of its folds is left.
const float CLOAK_PRESS = -.145;
const float CLOAK_FOLDS = .15;
const float CAPE_PRESS = -.115;
// How the hood of cloak 0001 narrows from the shoulders up to its rim: width and depth about the neck.
const float COWL_FOOT = .600;
const float COWL_TOP = .672;
const vec2 COWL_AXIS = vec2(0.,-.005);
const vec2 COWL_CLOSE = vec2(.78,.77);
// Behind, it opens into a hood around the hair: half axes of the closed rim, those of the least and the widest hood.
const vec2 HOOD_RIM = vec2(.092,.090);
const vec2 HOOD_LEAST = vec2(.105,.115);
const vec2 HOOD_MOST = vec2(.150,.200);
// How much further than the closed rim the hood opens. Under a shield it stays closed.
vec2 hood_opening() {
	if (hair_reach.y <= 0. || cloak_pressed) return vec2(0.);
	return clamp((hair_reach+.012)*head_scale,HOOD_LEAST,HOOD_MOST*max(head_scale,1.))-HOOD_RIM;
}

// How much further back the scarf (cloak 0003) hangs over the hoods and capes of the outfits: at the hem, the waist and the shoulders.
vec3 scarf_back() {
	if (outfit == 7) return vec3(.030,.010,.042);
	if (outfit == 8) return vec3(.076,.038,.075);
	if (outfit == 9) return vec3(.076,.050,.068);
	if (outfit == 11) return vec3(.034,.010,.052);
	if (outfit == 12) return vec3(.098,.066,.036);
	if (outfit == 14) return vec3(.125,.076,.055);
	if (outfit == 17) return vec3(.078,.034,.008);
	if (outfit == 18) return vec3(.060,.040,.010);
	return outfit >= 3 ? vec3(0.,.008,.010) : vec3(0.);
}

const float SUIT_DROP = .014;
// The suits were modelled off the depth of the body: how far the trunk and the arms move back.
// Outfit 4 is armour 0002, outfit 5 armour 0003, outfit 6 armour 0005.
float suit_back() {
	if (outfit == 6) return 0.;
	return outfit == 5 ? .008 : .025;
}
float suit_arm_back() {
	if (outfit == 6) return -.014;
	return outfit == 5 ? -.011 : .037;
}
// How far a point of the suit belongs to the arm: the whole cuff, but not the pouches below it.
float suit_arm_weight(float x, float y) {
	// Below the cuff the limit runs over the pouches, then drops under the glove.
	float below = outfit == 5 ? .452-.9*max(x-.165,0.) : .428-.9*max(x-.19,0.);
	// The pouch of armour 0005 reaches higher, close under the sleeve.
	if (outfit == 6) below = .460-1.6*max(x-.150,0.);
	// A tight bend at the armpit, a wide one over the shoulder.
	float top = smoothstep(.47,.54,y);
	return smoothstep(below-.006,below+.006,y)
		*smoothstep(mix(.102,.080,top),mix(.120,.150,top),x+(min(y,.52)-.50)*.5);
}

// 0001 uses separate shells. 0002, 0003 and 0005 share the full suit mesh path.
bool uses_plate_fit() {
	return (outfit == 3 && (part == 3 || part == 4))
		|| (part == 8 && outfit >= 4);
}

// Keep the centre ornament close to its painted proportions.
// Let the sides take more of the width change where they meet the sleeves.
float plate_response(float x) {
	return .24 + .34*smoothstep(.032,.128,x);
}

// Apply the preset in rest space before the existing build and pose controls.
// Index order matches the body_type menu. Widths are relative to the base mesh.
// tabard: how far a point belongs to a cloth hanging between the legs, which widens as one piece.
vec3 body_profile(vec3 p, float suit_arm, float tabard) {
	float y = p.y;
	float x = abs(p.x);
	float side = sign(p.x);
	float chest = smoothstep(.40,.57,y);
	float hips = 1.-smoothstep(.34,.47,y);
	float hand = smoothstep(.20,.32,x);
	float torso;
	float sleeve;
	float thigh;
	float stance;
	if (body_type == 1) { // Broad chest, heavy fists and lean legs
		torso = mix(1.22,1.68,chest)-.20*hips;
		sleeve = mix(1.60,2.05,hand);
		thigh = .79;
		stance = .034;
	} else if (body_type == 2) { // Slender
		torso = .68+.09*chest;
		sleeve = .71;
		thigh = .70;
		stance = -.011;
	} else if (body_type == 3) { // Stocky
		torso = 1.27+.12*chest;
		sleeve = 1.35;
		thigh = 1.32;
		stance = .024;
	} else if (body_type == 4) { // Narrow waist and flared lower legs
		torso = .59+.14*chest+.29*hips;
		sleeve = .72+.28*hand;
		thigh = mix(1.53,.91,smoothstep(.05,.30,y));
		stance = .014;
	} else { // Round belly
		torso = 1.16+.65*(1.-smoothstep(.0,.235,abs(y-.461)));
		sleeve = 1.10;
		thigh = 1.32;
		stance = .018;
	}

	// Blend at the shoulders and hips. Follow the diagonal arm axis instead
	// of scaling fingers and toes away from the centre of the character.
	// Keep the hem and pouches out of the sleeves, even at the same height.
	float arm = 0.;
	if (part == 0) arm = smoothstep(.60,.67,x+y)*smoothstep(.105,.168,x);
	if (part == 4) arm = smoothstep(.07,.145,x);
	if (part == 8) arm = suit_arm;
	if (part == 9) arm = 1.;
	float leg = 1.-smoothstep(.26,.365,y);
	float neck = 1.-smoothstep(.575,.652,y);
	// The cloak hangs behind the widest point and stays clear of the legs.
	if (part == 7) {
		float spread = max(1.,max(torso,thigh));
		// The sheet hangs straight down from the shoulders: the whole length moves out of a broader back, not only the
		// top, as far as an open hood does not clear it already. The front comes a little out of the chest.
		float broad = body_type == 1 ? 1. : body_type == 3 || body_type == 5 ? .6 : 0.;
		float off = max(.075*broad-hood_opening().y*.8*cloak_hood,0.);
		if (cloak_pressed) off = 0.; // between the back and the shield
		p.x *= cloak_fitted ? 1.+.16*broad : 1.+.45*(spread-1.)*neck;
		p.z += .026*broad*smoothstep(.03,.09,p.z)*(1.-smoothstep(.61,.67,y))
			-off*(1.-smoothstep(-.12,.01,p.z))*(1.-smoothstep(.58,.69,y));
		return p;
	}
	vec3 trunk = vec3(p.x*torso,y,p.z*torso);
	if (body_type == 5) trunk.z += .048*(1.-smoothstep(.0,.19,abs(y-.423)));
	float axis = .105-.09*y;
	float leg_side = smoothstep(-.017,.017,p.x)*2.-1.;
	vec3 lower = vec3(leg_side*(axis+stance)+(p.x-leg_side*axis)*thigh,y,p.z*thigh);
	lower.x = mix(lower.x,p.x*(1.+stance/.08),tabard);
	vec3 limb = p;
	vec2 across = vec2(side,1.)*.707107;
	limb.xy += across*dot(across,p.xy-vec2(side*.30,.416))*(sleeve-1.);
	limb.z *= sleeve;
	float shoulder_width = body_type == 1 ? 1.56 : torso;
	if (uses_plate_fit()) {
		// Include the armpit lining in the same transition as the sleeve.
		trunk = mix(p,trunk,vec3(plate_response(x),1.,.55));
		limb = mix(p,limb,.42);
	}
	limb.x += side*.125*(shoulder_width-1.);
	return mix(p,mix(mix(trunk,lower,leg),limb,arm),neck);
}

// Deform the arm up to the wrist, not the palm. Classify vertices on the fitted rest mesh,
// before body presets, finger curl or either slider can move them across the cuff.
vec3 scale_arm(vec3 offset, vec3 axis, float rest_along, inout vec3 normal) {
	if (arms == 1. && arm_width == 1.) return offset;
	float wrist = arm_landmarks.y;
	const float seam = .010;
	if (rest_along >= wrist+seam) return offset + axis*wrist*(arms-1.);

	// Smoothly cap axial stretch at the wrist. Above the cuff the offset stays rigid.
	float t = clamp((rest_along-(wrist-seam))/(2.*seam),0.,1.);
	float bone = rest_along-seam*t*t;
	float span = wrist+seam-arm_landmarks.x;
	float u = clamp((rest_along-arm_landmarks.x)/span,0.,1.);
	float width = mix(arm_width,1.,u*u*(3.-2.*u));
	vec3 radial = offset-axis*dot(offset,axis);

	// Inverse-transpose of the tapered radial scale and axial stretch.
	vec3 radial_n = (normal-axis*dot(normal,axis))/width;
	float slope = (1.-arm_width)*6.*u*(1.-u)/span;
	float stretch = mix(arms,1.,t);
	normal = normalize(radial_n + axis*(dot(normal,axis)-slope*dot(radial,radial_n))/stretch);
	return offset + axis*bone*(arms-1.) + radial*(width-1.);
}

void vertex() {
	vec3 p = VERTEX;
	bool has_arms = part == 0 || part == 4 || part == 8 || part == 9;
	float suit_arm = 0.;
	// Fit the pieces before applying body proportions and pose.
	if (part == 7) {
		cloak_side = -NORMAL.z;
		cloak_hood = 1.-COLOR.b;
		if (!cloak_fitted) {
			p.y += CLOAK_BASE;
			p.x *= 1.16;
			// Clear the raised back plate without moving the front of the collar.
			p.z -= .052*smoothstep(.535,.60,p.y)*(1.-smoothstep(-.03,.06,p.z));
			// Hang the sheet just off the back plate (about 1cm clearance) instead of
			// a flat push that leaves it billowing behind the waist.
			p.z -= min(mix(.117,.001,smoothstep(.49,.63,p.y)),.052+.03*smoothstep(.45,.52,p.y));
			p.y += GEAR_LIFT;
			// The hood is modelled wide open. Rest it on the shoulders and close it around the neck.
			float close = smoothstep(COWL_FOOT,COWL_TOP,p.y);
			p.xz = COWL_AXIS+(p.xz-COWL_AXIS)*mix(vec2(1.),COWL_CLOSE*(1.+.5*max(neck_width-1.,0.)),close);
			// The sheet falls straight from the shoulders, without a hollow at the waist.
			p.z -= .014*smoothstep(.36,.47,p.y)*(1.-smoothstep(.49,.57,p.y))*(1.-smoothstep(-.06,.0,p.z));
			vec2 hood = hood_opening();
			if (hood.y > 0.) {
				// Only the hood opens, and its lower fold sinks over the sheet. The lining stays at the neck.
				float back = (1.-smoothstep(-.065,.035,p.z))*cloak_hood;
				float open = back*smoothstep(.045,.085,length(p.xz));
				p.y += (.018*smoothstep(.63,.69,p.y)-.045*(1.-smoothstep(.595,.66,p.y)))*back*hood.y/.11;
				p.x += clamp(p.x/HOOD_RIM.x,-1.,1.)*hood.x*open;
				p.z -= hood.y*open;
			}
		} else if (cloak_scarf) {
			vec3 over = scarf_back();
			float off = mix(mix(over.x,over.y,clamp((p.y-.20)/.15,0.,1.)),over.z,clamp((p.y-.35)/.23,0.,1.));
			p.z -= off*(1.-smoothstep(-.075,.03,p.z));
		} else if (outfit >= 3) {
			// Over the inner rims of the pauldrons.
			p += vec3(0.,.013,-.010)*smoothstep(.065,.095,abs(p.x))*(1.-smoothstep(-.045,.015,p.z))*smoothstep(.54,.63,p.y);
		}
		float press = cloak_fitted ? -.122 : CLOAK_PRESS;
		if (cloak_pressed && p.z < press) {
			p.z = mix(press+(p.z-press)*CLOAK_FOLDS,p.z,cloak_fitted ? smoothstep(.56,.64,p.y) : smoothstep(.45,.55,p.y));
		}
	} else if (part == 8 && is_robe()) {
		suit_arm = UV2.x;
		cape_inside = NORMAL.z;
		if ((outfit == 14 || outfit == 18) && cloak_pressed && p.z < CAPE_PRESS) {
			// The capes of armour 0012 and outfit 0016 lie flat under a shield as well, with a trace of its folds.
			p.z = mix(p.z,CAPE_PRESS+(p.z-CAPE_PRESS)*CLOAK_FOLDS,UV2.y);
		}
	} else if (part >= 3 && part != 9) {
		p.y *= 1.055;
		p.z = p.z*1.12+.008;
		// The suit is one mesh: blend between the fits of the separate pieces.
		if (part == 8) {
			suit_arm = suit_arm_weight(abs(p.x)*1.085,p.y);
			p.z -= mix(suit_back(),suit_arm_back(),suit_arm);
		}
		p.x *= part == 4 ? 1.085 : mix(1.11,1.085,suit_arm);
		// Match the inner shirt's shoulder line. Keep sleeves rigid and blend
		// the breastplate into the unchanged waist below the chest.
		float shoulder_raise = (female ? .015 : .027) + GEAR_LIFT;
		// The suit sits lower at the collar and shoulders; its gloves stay on the hands.
		if (part == 8) shoulder_raise -= SUIT_DROP*(1.-smoothstep(.17,.28,abs(p.x)));
		if (part == 4) {
			p.y += shoulder_raise;
		} else if (part == 3 || part == 8) {
			p.y += shoulder_raise*max(suit_arm,smoothstep(.452,.57,p.y));
		}
	}
	rest = p;
	if (part == 0 && outfit >= 3 && !is_robe()) {
		// Tuck the shoulders under the breastplate, fading out at the jaw.
		float tuck = 1.-smoothstep(.652,.668,p.y);
		// The female chin reaches below that height. It stands well in front of the neck: leave it out.
		tuck *= 1.-smoothstep(.645,.655,p.y)*smoothstep(.048,.060,p.z);
		float shoulder = smoothstep(.029,.073,length(p.xz));
		shoulder = max(shoulder,smoothstep(.032,.059,abs(p.x)));
		p.y -= .075*shoulder*tuck;
		p.xz *= 1.-.18*tuck;
		if (outfit >= 4) {
			// Follow the lower collar of the suit, and keep the nape inside it.
			p.y -= SUIT_DROP*shoulder*tuck;
			p.z = mix(p.z,max(p.z,-.028-suit_back()),tuck);
		}
		rest = p;
	}
	if (part == 0 && is_robe()) {
		// Keep the throat of the male base behind the collar.
		float throat = 1.-smoothstep(.642,.664,p.y);
		// The collar of armour 0004 stands higher; the female chin leaves no room to follow it.
		if (outfit == 9 && !female) throat = 1.-smoothstep(.654,.676,p.y);
		p.z = mix(p.z,min(p.z,outfit == 9 ? .022 : .030),throat);
		// The inner collar of armours 0011 and 0012 lies close to the nape, as do the collars of the clothes 0013 to 0016.
		if (outfit >= 13) p.z = mix(p.z,max(p.z,-.034),throat);
		p.x *= 1.-(outfit == 9 ? .45 : outfit == 8 ? .32 : .12)*throat; // the collars of robe 0007 and armour 0004 are narrower
		rest = p;
	}
	if (part == 1) {
		p = p * hair_fit.x + vec3(0., hair_fit.yz);
		float angle = radians(hair_fit.w);
		mat2 pitch = mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)));
		vec2 centre = vec2(.83,0.);
		p.yz = centre + pitch*(p.yz-centre);
		NORMAL.yz = pitch*NORMAL.yz;
		rest = p;
	}
	if (is_hood && cloth_room > 0.) {
		float over = (1.-smoothstep(.615,.665,p.y))*cloth_room;
		p.xz += normalize(p.xz)*over;
		p.y += over*.45;
	}
	// Keep rest coordinates intact so the painted features follow the face.
	if ((part == 0 || is_beard) && face_style > 0) {
		float amount = maturity();
		float front = smoothstep(.008,.075,p.z);
		float jaw = smoothstep(.640,.684,p.y)*(1.-smoothstep(.697,.772,p.y));
		p.x *= 1.-.04*float(min(face_style, 4))*jaw*front;
		p.y -= .004*amount*jaw*front*(1.-smoothstep(.018,.090,abs(p.x)));
		// Lengthen the lower face in four equal steps. Keep the lids, hairline
		// and neck fixed, translating the mouth with the surrounding skin.
		float length_step = float(min(face_style, 4)) * .0035;
		float lower_face = 1. - smoothstep(.674, .748, rest.y);
		float chin_front = smoothstep(.040, .090, rest.z);
		p.y -= length_step * lower_face * chin_front * smoothstep(.625, .659, rest.y);
		// Raise the eyes slightly towards the brows without moving the hairline.
		float midface = smoothstep(.703,.748,p.y)*(1.-smoothstep(.788,.835,p.y));
		p.y += .005*amount*midface*front;
	}
	if (part == 0 && ear_reach != vec3(0.)) {
		// Only the ear, the more the further it stands out from the head. The paint follows the rest pose.
		float about = length((p.zy-vec2(-.022,.760))/vec2(.034,.050));
		float out_w = clamp((abs(p.x)-.126)/.030,0.,1.)*(1.-smoothstep(1.,1.35,about));
		p.x += sign(p.x)*ear_reach.x*out_w;
		p.z += (p.x > 0. ? ear_reach.y : ear_reach.z)*out_w;
	}
	if (part == 0 && elf_ears) {
		p += CUSTOM0.xyz+CUSTOM1.xyz*ear_length;
		NORMAL = normalize(NORMAL+mix(CUSTOM2.xyz,CUSTOM3.xyz,clamp((ear_length-.4)/1.6,0.,1.))); // LENGTHS in mini_ears.gd
	}
	float side = sign(p.x);
	vec3 arm_axis = vec3(side,-1.,0.)*.70710678;
	float rest_along = dot(rest-vec3(side*.111,.60,.012),arm_axis);
	float x = abs(p.x);
	float y = p.y;
	float sprint = clamp(pace-2.,0.,1.);
	float speed = clamp(pace-1.,0.,1.)+.12*sprint;
	float active_mix = min(1.,pace);
	float wave = sin(phase)*side;
	float lift = max(0.,cos(phase)*side);
	float arm = (1.-smoothstep(.61,.657,y))*smoothstep(.31,.35,y)
		*smoothstep(.098,.145,x + (y-.55)*.52);
	float leg = (1.-smoothstep(.275,.374,y))*smoothstep(.0,.006+.042*smoothstep(.225,.33,y),x);
	if (part == 4) arm = smoothstep(.085,.15,x);
	if (part == 8) arm = suit_arm;
	if (part == 9) arm = 1.;
	in_gauntlet = has_arms && part != 9 ? rest_along-(1.-arm) : -1.;
	if (part == 7 || part == 3 || part == 4) leg = 0.;
	if (has_arms) leg *= 1.-arm; // The lowest fingertips can share a thigh's height.
	// The cloths of a skirt marked in the mesh. Unmarked meshes read white.
	float cape = part == 8 && is_robe() ? UV2.y : 0.;
	leg *= 1.-cape;
	vec3 flap = part == 8 ? 1.-COLOR.rgb : vec3(0.);
	float skirt = min(1.,flap.x+flap.y+flap.z)*(1.-arm);
	float hang = 1.-smoothstep(.275,.374,y);
	float torso = 1.-smoothstep(.60,.68,y);
	// Fit after recording rest/UV and before posing. Hair stays on the original head.
	if (body_type > 0 && part != 1 && y < .652) p = body_profile(p,suit_arm,outfit >= 9 ? flap.x+flap.y : 0.);
	// Move sleeves and arms with the shoulder, leaving the pelvis fixed.
	float shoulder_weight = max(smoothstep(.36,.59,y)*torso,has_arms ? arm : 0.);
	float plate = 1.;
	if (uses_plate_fit()) {
		plate = mix(plate_response(x),1.,arm);
		// The one-piece suits have no separate skirt. Fade into the belt
		// response below the ribs, excluding the gloves at the same height.
		if (part == 8) plate = mix(plate,.38,(1.-arm)*(1.-smoothstep(.34,.44,y)));
		// Spread the extra width across the chest and upper arm, reaching
		// full travel before the wrist so the grip stays on the weapon.
		shoulder_weight *= mix(.48,1.,smoothstep(.105,.225,x));
	} else if (outfit == 3 && part == 6) {
		// Limit the waist sliders on the belt pouches and skirt as well.
		plate = .38;
	}
	if (part == 7 && cloak_fitted) shoulder_weight = .35; // its whole length
	if (part != 1 || is_hood) p.x += (build-1.)*shoulder_weight*side*min(x,.111);
	vec3 n = NORMAL;
	// Shape the torso and fitted clothing in rest space, fading into limb joints.
	if (part != 1 && y > .27 && y < .63) {
		float trunk = smoothstep(.27,.36,y)*(1.-smoothstep(.56,.63,y));
		if (has_arms) trunk *= 1.-arm;
		trunk *= plate;
		float waist = (waist_width-1.)*(1.-smoothstep(.38,.51,y));
		float belly = torso_round*(1.-smoothstep(.0,.16,abs(y-.435)));
		float chest = torso_solid*smoothstep(.36,.53,y);
		vec2 fit = vec2(1.)+trunk*vec2(waist+.36*belly+.26*chest,.46*belly+.38*chest);
		if (part == 7 && cloak_fitted) fit = vec2(1.,mix(1.,fit.y,.5)); // no bulge in the hanging sheet
		p.xz *= fit;
		p.z += .028*belly*trunk;
		n.xz /= fit;
		// Round the lower belly and hips, or thicken the waist evenly up to the ribs.
		float hip_curve = waist_round*trunk*(1.-smoothstep(.0,.115,abs(y-.362)));
		float core = waist_solid*trunk*(1.-smoothstep(.405,.49,y));
		vec2 hip_fit = vec2(1.)+vec2(.21,.34)*hip_curve+vec2(.24,.18)*core;
		if (part == 7 && cloak_fitted) hip_fit.x = 1.;
		p.xz *= hip_fit;
		p.z += .015*hip_curve;
		n.xz /= hip_fit;
	}
	if (leg > 0. && leg_width != 1.) {
		// Follow the hip, knee and ankle rather than scaling from the body's centre.
		vec2 axis = mix(vec2(.098,.005),vec2(.089,0.),clamp((y-.054)/.111,0.,1.));
		axis = mix(axis,vec2(.076,.016),clamp((y-.165)/.165,0.,1.));
		axis.x *= side;
		float width = mix(1.,leg_width,leg);
		p.xz = axis+(p.xz-axis)*width;
		n.xz /= width;
	}
	// Widen the exposed neck, tapering into the shoulders and under the jaw.
	if (part == 0 && neck_width != 1.) {
		float neck_band = smoothstep(.599,.652,rest.y)*(1.-smoothstep(.670,.693,rest.y));
		float neck_mask = neck_band*(1.-smoothstep(.052,.105,length(rest.xz)));
		if (outfit == 9 || outfit == 13 || outfit == 14) neck_mask *= smoothstep(.660,.680,rest.y); // inside their stiff collars
		float neck_factor = 1.+(neck_width-1.)*neck_mask;
		p.xz *= neck_factor;
		n.xz /= neck_factor;
	}
	// Scale the fitted hair and face together before posing. Keep the
	// collar fixed and sample the painted features in original rest space.
	if (head_scale != 1. && (part == 0 || part == 1)) {
		float weight = part == 1 && !is_hood ? 1. : smoothstep(.64,.674,y);
		p += (p-vec3(0.,.655,0.)) * ((head_scale-1.)*weight);
	}
	if (part == 0 || part == 1) {
		p.y += neck_offset*(part == 1 && !is_hood ? 1. : smoothstep(.605,.660,y));
	}
	float extra = (legs-1.)*.33;
	// Stretch between hip and shoulder in rest space. Arms and hair move as units.
	float spine = (part == 1 || part == 2) ? 1. : clamp((y-.33)/.27,0.,1.);
	float rise = torso_offset*spine;
	if (rigged) {
		vec3 q = p;
		q.y += extra+rise;
		// Pelvis below the waist, chest above it, the head turning about the neck.
		vec3 neck = vec3(0.,.64+neck_offset+extra+torso_offset,0.);
		float upper_w = smoothstep(.36,.46,y);
		float head_w = (part == 3 || part == 4 || part == 8) ? 0. : smoothstep(.62,.68,y);
		if (part == 7 && cloak_fitted) head_w = 0.; // it lies on the shoulders
		if (is_beard) head_w = 1.;
		vec3 r = mix((rig_hips*vec4(q,1.)).xyz,(rig_chest*vec4(q,1.)).xyz,upper_w);
		r = mix(r,(rig_chest*vec4(neck,1.)).xyz+rig_head*(q-neck),head_w);
		vec3 rn = mix(mat3(rig_hips)*n,mat3(rig_chest)*n,upper_w);
		rn = mix(rn,rig_head*n,head_w);
		if (has_arms && arm>0.) {
			// Upper arm from the shoulder, forearm and hand from the elbow.
			vec3 axis = arm_axis;
			vec3 l = p-vec3(side*.111*build,.60,.012);
			if (part != 9 && (side < 0. ? grip_right : grip_left)) {
				// Bend the four fingers around the palm centre, leaving the opposing thumb in place.
				vec3 back = vec3(-axis.y*side,axis.x*side,0.);
				float along = dot(l,axis);
				float depth = dot(l,back);
				float bend = smoothstep(.250,.279,along)*smoothstep(-.022,-.008,depth);
				if (bend > 0.) {
					float angle = clamp((along-.260)*44.,0.,2.95);
					vec3 radial = axis*sin(angle)+back*cos(angle);
					vec3 tangent = axis*cos(angle)-back*sin(angle);
					float radius = max(.010,depth*.72+.007);
					l += bend*(axis*(arm_landmarks.z-along)-back*depth+radial*radius);
					n += bend*((tangent-axis)*dot(n,axis)+(radial-back)*dot(n,back));
				}
			}
			// Pose weights must not change with either slider, even with curled fingers.
			float pose_along = dot(l,axis);
			float fore_w = part == 9 ? 1. : smoothstep(.115,.155,rest_along); // the cuff is stiff
			l = scale_arm(l,axis,rest_along,n);
			vec3 s = rig_shoulder_l;
			vec3 e = rig_elbow_l;
			mat3 u = rig_upper_l;
			mat3 f = rig_fore_l;
			if (side<0.) {
				s = rig_shoulder_r;
				e = rig_elbow_r;
				u = rig_upper_r;
				f = rig_fore_r;
			}
			vec4 wrist = side < 0. ? sword_wrist : left_wrist;
			if (wrist.w < 1.) {
				// Spread wrist rotation along the forearm, before curling reaches the palm.
				vec3 palm = axis*(arm_landmarks.z+arm_landmarks.y*(arms-1.));
				float weight = smoothstep(.165,.245,pose_along);
				vec4 rot = normalize(mix(vec4(0.,0.,0.,1.),wrist,weight));
				vec3 offset = l-palm;
				l += 2.*cross(rot.xyz,cross(rot.xyz,offset)+rot.w*offset);
				n += 2.*cross(rot.xyz,cross(rot.xyz,n)+rot.w*n);
			}
			float twist = side < 0. ? rig_twist_r : rig_twist_l;
			if (twist != 0.) {
				float back = -twist*(1.-smoothstep(.055,.125,rest_along));
				float c = cos(back);
				float d = sin(back);
				l = l*c+cross(axis,l)*d+axis*dot(axis,l)*(1.-c);
				n = n*c+cross(axis,n)*d+axis*dot(axis,n)*(1.-c);
			}
			vec3 straight_r = mix(r,mix(s+u*l,e+f*(l-axis*arm_landmarks.x*arms),fore_w),arm);
			vec3 straight_n = mix(rn,mix(u*n,f*n,fore_w),arm);
			// The seam turns about the shoulder part of the way: a straight blend caves in under an arm across the chest.
			vec4 joint = side<0. ? rig_joint_r : rig_joint_l;
			float half_turn = acos(clamp(joint.w,-1.,1.));
			joint = half_turn < .001 ? vec4(0.,0.,0.,1.)
				: vec4(joint.xyz*(sin(half_turn*arm)/sin(half_turn)),cos(half_turn*arm));
			vec3 hung = mat3(rig_chest)*l;
			vec3 turned = hung+2.*cross(joint.xyz,cross(joint.xyz,hung)+joint.w*hung);
			vec3 upper_r = mix(r-hung,s,arm)+turned;
			vec3 upper_n = rn+2.*cross(joint.xyz,cross(joint.xyz,rn)+joint.w*rn);
			r = mix(straight_r,mix(upper_r,straight_r,fore_w),rig_round);
			rn = mix(straight_n,mix(upper_n,straight_n,fore_w),rig_round);
		}
		if (leg>0.) {
			// Thigh from the hip, shin from the knee, foot from the ankle (mini_combat.gd: HIP, KNEE, ANKLE).
			vec3 l = vec3(q.x-side*.076,(y-.33)*legs,q.z-.016);
			vec3 kl = vec3(side*.013,-.165*legs,-.016);
			vec3 al = vec3(side*.022,-.276*legs,-.011);
			float shin_w = 1.-smoothstep(kl.y-.025,kl.y+.025,l.y);
			float foot_w = 1.-smoothstep(al.y-.012,al.y+.012,l.y);
			vec3 h = rig_hip_l;
			vec3 k = rig_knee_l;
			vec3 a = rig_ankle_l;
			mat3 th = rig_thigh_l;
			mat3 sh = rig_shin_l;
			mat3 ft = rig_foot_l;
			if (side<0.) {
				h = rig_hip_r;
				k = rig_knee_r;
				a = rig_ankle_r;
				th = rig_thigh_r;
				sh = rig_shin_r;
				ft = rig_foot_r;
			}
			vec3 bent = mix(h+th*l,k+sh*(l-kl),shin_w);
			vec3 bent_n = mix(th*n,sh*n,shin_w);
			if (rig_floor > -999.) {
				// Sitting folds the knee so far that a straight blend flattens it: turn about the joint instead.
				float w = 1.-smoothstep(kl.y-.035,kl.y+.035,l.y);
				if (part == 8 && outfit == 6) {
					// The knee plate stays in one piece on the point of the knee: the bend goes to the cloth above and the greave below.
					float stiff = 1.-.65*smoothstep(.095,.145,y)-.35*smoothstep(.222,.285,y);
					w = mix(w,stiff,smoothstep(-.01,.05,rest.z));
				}
				bent = k+part_turn(th,sh,w)*(l-kl);
				bent_n = part_turn(th,sh,w)*n;
			}
			vec3 posed = mix(bent,a+ft*(l-al),foot_w);
			vec3 posed_n = mix(bent_n,ft*n,foot_w);
			// The stride, hung from the moving pelvis, for walking with the weapon held.
			vec3 sn = n;
			vec3 walked = (rig_hips*vec4(stride_leg(p,y,side,sn),1.)).xyz;
			r = mix(r,mix(walked,posed,rig_legs),leg);
			rn = mix(rn,mix(mat3(rig_hips)*sn,posed_n,rig_legs),leg);
		}
		if (skirt>0.) {
			vec3 sn = n;
			vec3 draped = skirt_pose(p,y,flap,cape,sn);
			r = mix(r,(rig_hips*vec4(mix(q,draped,hang),1.)).xyz,skirt);
			rn = mix(rn,mat3(rig_hips)*mix(n,sn,hang),skirt);
		}
		if (r.y < rig_floor) r.y = rig_floor+(r.y-rig_floor)*.02;
		VERTEX = r;
		NORMAL = normalize(rn);
	} else {
		// Unarmed idle: keep the feet planted and let the wrists trail the breath.
		float idle = 1.0 - active_mix;
		float cycle = TIME * 1.9634954; // 3.2 seconds
		float breath = sin(cycle);
		if (has_arms && arm>0.) {
			vec3 shoulder = vec3(side*.111*build,.60,.012);
			vec3 an = n;
			vec3 neutral = p-shoulder;
			vec3 a = scale_arm(neutral,arm_axis,rest_along,an);
			float drop = -side * mix(.61, (outfit >= 3 ? .53 : .60) + .016*sin(cycle-.45), idle);
			a.xy = turn(drop)*a.xy;
			an.xy = turn(drop)*an.xy;
			float elbow = smoothstep(.105,.194,-(turn(drop)*neutral.xy).y);
			// A slim preset can bring the hand close to the torso; do not then blend it into the upper arm.
			elbow = mix(elbow,1.,smoothstep(arm_landmarks.x,arm_landmarks.y,rest_along));
			float flex = mix(.28+.91*speed-.12*wave, .23+.03*sin(cycle-.8), idle);
			mat2 bend = turn(-elbow*flex);
			a.y += .151*arms;
			a.yz = bend*a.yz;
			a.y -= .151*arms;
			an.yz = bend*an.yz;
			float relaxed = .075 + .025*side + .018*sin(cycle-.35);
			mat2 swing = turn(mix(wave*(.34+.39*speed)+.14+.35*speed, relaxed, idle));
			a.yz = swing*a.yz;
			an.yz = swing*an.yz;
			p = mix(p,shoulder+a,arm);
			n = mix(n,an,arm);
		}
		p.y += extra+mix(rise,torso_offset,has_arms ? arm : 0.);
		if (leg>0. || skirt>0.) {
			vec3 sn = n;
			vec3 stepped = mix(p,stride_leg(p,y,side,sn),leg);
			vec3 stepped_n = mix(n,sn,leg);
			sn = n;
			vec3 draped = mix(p,skirt_pose(p,y,flap,cape,sn),hang);
			p = mix(stepped,draped,skirt);
			n = mix(stepped_n,mix(n,sn,hang),skirt);
		}
		mat2 lean = turn((.19*min(speed,1.)+.20*sprint)*mix(smoothstep(.32,.55,y),1.,has_arms ? arm : 0.));
		p.y -= .33+extra;
		p.yz = lean*p.yz;
		p.yz += vec2(-.014,.036)*sprint*smoothstep(.085,.33,y);
		// Twice per stride, lowest when the supporting foot passes under the hip.
		float bounce = mix(.008,-.014-.010*speed,clamp(pace-1.,0.,1.));
		p.y += .33+extra+active_mix*legs*(-.008-.004*speed+bounce*cos(phase*2.));
		n.yz = lean*n.yz;
		float upper = idle * (has_arms ? mix(spine, 1.0, arm) : spine);
		p.y += .0055 * breath * upper;
		p.x += .004 * sin(cycle + 1.25) * upper;
		p.z += .003 * breath * upper;
		VERTEX = p;
		NORMAL = normalize(n);
	}
}

// Narrow eyes that never show an iris stay that way.
int eye_kind() {
	return ex_eye >= 0 && eye_type != 1 ? ex_eye : eye_type;
}

float iris_scale() {
	return iris_size*ex_iris;
}

float stroke(vec2 p, vec2 start, vec2 d, float width) {
	float t = clamp(dot(p-start,d)/max(dot(d,d),.000001),0.,1.);
	float dist = length(p-start-t*d);
	return 1.-smoothstep(-.00045,.00045,dist-width*(1.-t));
}

// Adapt the v2 eye patterns to the taller opening in mini_eyes.
// p is measured in iris radii, positive y toward the chin.
vec3 patterned_eye(vec2 p, float white, float iris_mask, float paint_red) {
	float r = length(p);
	float aa = max(.015, fwidth(r)*.6);
	vec3 sclera = vec3(white);
	if (eye_kind()==3) sclera *= vec3(.10,.075,.095);
	if (eye_kind()==5) sclera *= vec3(.69,.105,.085);
	float light = smoothstep(-.82,.78,p.y);
	vec3 ink = vec3(.085,.055,.07);
	vec3 fill = eye*mix(.46,1.42,light);
	vec3 rim = eye*.48;
	float shine = 1.-smoothstep(.082-aa,.082+aa,length(p-vec2(.4,.27)));
	if (eye_kind()<=5) {
		// Taper both ends of the vertical pupil.
		float slit = abs(p.x)-.115*(1.-p.y*p.y);
		fill = mix(ink,fill,smoothstep(-aa,aa,slit));
		if (eye_kind()!=2)
			shine = max(shine,1.-smoothstep(.16-aa,.16+aa,length(p-vec2(-.31,-.51))));
	} else if (eye_kind()==6) {
		float rings = .5-.5*cos(23.*r);
		fill = mix(ink,eye*1.5,rings*(1.-smoothstep(.05,.22,aa)));
		shine = 0.;
	} else if (eye_kind()==7) {
		vec2 star = sqrt(abs(p+vec2(0.,.16)));
		shine = max(shine,1.-smoothstep(.78-aa,.78+aa,star.x+star.y));
		fill *= .72;
	} else if (eye_kind()==8) {
		fill = mix(eye,vec3(.97),.78)*mix(.83,1.,light);
		rim = fill*.83;
		shine = 0.;
	} else if (eye_kind()==10) {
		// A dot in the white. However small an expression makes the iris, it stays visible.
		float dot_size = .30*max(1.,.6/max(iris_scale(),.01));
		return mix(sclera,eye*.22,iris_mask*(1.-smoothstep(dot_size-aa,dot_size+aa,r)));
	} else if (eye_kind()==11) {
		// Two rings around the pupil.
		float dark = max(1.-smoothstep(.22-aa,.22+aa,r),1.-smoothstep(.075-aa,.075+aa,abs(r-.53)));
		fill = mix(eye*mix(.85,1.45,light),eye*.26,dark);
		rim = eye*.26;
		shine = 0.;
	} else {
		fill = mix(eye,vec3(1.),.8)*mix(.63,1.,light);
		fill *= .49+.51*smoothstep(.30-aa,.30+aa,r);
		shine = max(shine,1.-smoothstep(.16-aa,.16+aa,length(p-vec2(-.31,-.51))));
	}
	// Follow the dark painted border instead of drawing an elliptical rim.
	float border = (1.-smoothstep(.045,.10,paint_red))*smoothstep(.62,.85,r);
	fill = mix(fill,rim,border);
	vec3 glint = ex_eye == 7 ? vec3(1.,.90,.50) : vec3(1.);
	return mix(sclera,mix(fill,glint,shine),iris_mask);
}

// Shapes 8 and up are drawn: their outlines come from drawn_eyes. These curves (a+b*u+c*u*u, printed by its baker) only
// tell expressions and lashes where the lids are.
const int DRAWN = 8;
const vec3 DRAWN_TOP[23] = {vec3(.24,.24,-.24),vec3(.21,.20,-.19),vec3(.54,.04,-.59),vec3(.18,.13,-.20),
	vec3(.20,0.,-.01),vec3(.28,-.03,-.05),vec3(.12,-.10,-.11),vec3(.23,.14,-.17),
	vec3(.16,.39,-.03),vec3(.06,.10,-.12),vec3(.26,.05,-.20),vec3(.09,-.02,-.06),vec3(.17,-.23,-.45),vec3(.22,0.,-.40),vec3(.12,0.,0.),vec3(.18,.15,-.09),
	vec3(.23,.09,-.06),vec3(.29,.18,-.18),vec3(.20,.42,-.02),vec3(.83,-.03,-.78),
	vec3(.23,-.07,-.28),vec3(.19,.43,-.01),vec3(.40,.46,.01)};
const vec3 DRAWN_BOTTOM[23] = {vec3(-.68,.29,.56),vec3(-.69,.32,.58),vec3(-.84,.28,.59),vec3(-.59,.28,.48),
	vec3(-.74,.10,.51),vec3(-.65,.16,.42),vec3(-.57,.05,.36),vec3(-.55,.21,.51),
	vec3(-.72,.12,.61),vec3(-.30,.08,.18),vec3(-.15,-.04,.31),vec3(-.56,.03,.29),vec3(-.64,.04,.66),vec3(-.47,.04,.34),vec3(-.52,-.02,.41),vec3(-.35,.07,.13),
	vec3(-.31,.09,.33),vec3(-.37,.13,.53),vec3(-.46,.03,.38),vec3(-.90,-.07,.57),
	vec3(-.05,-.08,.48),vec3(-.48,.32,.52),vec3(-.52,-.08,.17)};
// Middle and radius of the iris.
const vec3 DRAWN_IRIS[23] = {vec3(-.27,.02,.43),vec3(-.33,.02,.45),vec3(-.28,-.16,.32),vec3(-.26,-.07,.50),
	vec3(-.22,.14,.52),vec3(-.21,.03,.54),vec3(-.18,.07,.49),vec3(-.28,.18,.47),
	vec3(-.10,-.12,.46),vec3(-.08,-.08,.36),vec3(.10,.24,.20),vec3(-.10,-.10,.46),vec3(-.18,-.14,.42),vec3(-.06,-.06,.43),vec3(0.,-.15,.36),vec3(.05,.06,.17),
	vec3(-.17,.16,.160),vec3(.03,.22,.200),vec3(.06,.18,.135),vec3(.01,.12,.660),
	vec3(-.04,.16,.100),vec3(-.03,.12,.125),vec3(-.01,.02,.065)};

float drawn_curve(vec3 curve, float u) {
	return curve.x+u*(curve.y+u*curve.z);
}

// Local x runs from the nose (-1) to the temple (+1). Heights are in half-widths.
float lid_height(float u) {
	if (shape>=DRAWN) return drawn_curve(DRAWN_TOP[shape-DRAWN],u);
	if (shape==1) return .68-.44*u*u;
	if (shape==2) return .39+.31*u-.17*u*u;
	if (shape==3) return .60+.20*u-.27*u*u;
	if (shape==4) return .45-.26*u*u;
	if (shape==5) return .41-.23*u-.21*u*u;
	return .22+.09*u;
}

float lid_bottom(float u) {
	if (shape>=DRAWN) return drawn_curve(DRAWN_BOTTOM[shape-DRAWN],u);
	return (shape==7 ? -.48 : (shape==1 || shape==3 ? -.79 : -.58))+.25*u*u+1.65*pow(abs(u),6.);
}

float lid_closed(float u) {
	return -.36+.20*u*u;
}

float fox_arc(float u) {
	return .10+.10*u-.25*u*u;
}

float eye_fill(float distance_to_edge, float aa) {
	return 1.-smoothstep(-aa,aa,distance_to_edge);
}

// Signed distance to the painted iris, in pixels of mini_eyes.png (1024x384).
float iris_edge(vec2 px) {
	float t = clamp((px.y-116.)/178.,0.,1.);
	float side = 80.-22.*pow(t,6.);
	// The lid hides the top of a full-size iris; round it off once a smaller one drops clear.
	float top = clamp((212.-px.y)/122.,0.,1.);
	side -= 46.*pow(top,5.)*(1.-smoothstep(.85,1.,iris_scale()));
	return max(abs(px.x-232.-12.*t)-side,max(px.y-293.,90.-px.y));
}

// Reuse the painted iris of the normal eye, so a new lid shape only changes how much of it shows.
vec3 painted_iris(vec2 px, float edge, float white, float aa) {
	// The painted lid covers the top of the iris: continue the first clear row upwards.
	px.y = max(px.y,118.+.4*max(px.x-245.,0.));
	vec3 paint = texture(eyes,px/vec2(1024.,384.)).rgb;
	float tint = (1.-smoothstep(.67,.84,paint.r))*(1.-smoothstep(.0,.07,paint.r-paint.b));
	vec3 fill = mix(vec3(paint.r),paint*eye/vec3(.549,.533,.580),tint);
	return mix(vec3(white),fill,eye_fill(edge,aa));
}

vec3 standard_iris(vec2 p, float white, float aa) {
	float size = 1.;
	vec2 middle = vec2(-.125,-.033);
	if (shape==1 || shape==3) {
		size = 1.15; // fill the taller opening
		middle.y = -.06;
	}
	size *= iris_scale();
	// One half-width of the opening is 152 px of the texture.
	vec2 px = vec2(235.,205.)-152.*(p-middle)/size;
	return painted_iris(px,iris_edge(px),white,aa*152./size);
}

// The plain, pupil-less iris of the eerie eye, which the drawn eyes share. p is in iris radii, y up.
vec3 eerie_iris(vec2 p) {
	vec3 fill = eye*mix(.38,1.48,smoothstep(-.55,.82,-p.y));
	return mix(fill,eye*.32,smoothstep(.86,.97,length(p)));
}

// The small iris of shape 18, half under the lid: a ring, a pupil and two glints.
vec3 small_iris(vec2 p) {
	float r = length(p);
	float aa = max(.04,fwidth(r)*.6);
	float dark = max(smoothstep(.70-aa,.70+aa,r),1.-smoothstep(.44-aa,.44+aa,r));
	float glint = max(1.-smoothstep(.17-aa,.17+aa,length(p-vec2(-.40,-.18))),1.-smoothstep(.12-aa,.12+aa,length(p-vec2(.36,-.42))));
	return mix(mix(eye*1.3,eye*.20,dark),vec3(1.),glint);
}

// What the standard iris of a drawn eye looks like: 0 plain, 1 small with a pupil and two glints, 2 a dark pupil with a
// glint, 3 a pupil in a ring, 4 a dark pupil, 5 large and sparkling.
const int DRAWN_LOOK[23] = {0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,2,3,4,4,5,2,3,4};

float iris_spot(vec2 p, vec2 middle, vec2 radius, float aa) {
	return 1.-smoothstep(1.-aa/radius.x,1.+aa/radius.x,length((p-middle)/radius));
}

// Looks 2 to 5, in iris radii, y up.
vec3 lined_iris(vec2 p, int look) {
	float r = length(p);
	float aa = max(.05,fwidth(r)*.6);
	vec3 dark = eye*.16;
	if (look==2) return mix(dark,vec3(1.),iris_spot(p,vec2(0.,.05),vec2(.21),aa));
	if (look==3) return mix(vec3(.99),dark,max(smoothstep(.62-aa,.62+aa,r),1.-smoothstep(.28-aa,.28+aa,r)));
	if (look==4) return dark;
	aa = max(.015,fwidth(r)*.6);
	float crescent = (1.-smoothstep(.86-aa,.86+aa,r))*smoothstep(.70-aa,.70+aa,length(p-vec2(0.,.12)))*(1.-smoothstep(-.24,-.12,p.y));
	float glints = iris_spot(p,vec2(.545,.22),vec2(.39),aa);
	glints = max(glints,iris_spot(p,vec2(.30,-.54),vec2(.065,.12),aa));
	glints = max(glints,iris_spot(p,vec2(.45,-.49),vec2(.05),aa));
	glints = max(glints,iris_spot(p,vec2(-.20,-.54),vec2(.10,.15),aa));
	glints = max(glints,iris_spot(p,vec2(-.45,-.52),vec2(.06,.09),aa));
	return mix(mix(dark,eye*.95,crescent),vec3(1.),glints);
}

vec3 drawn_eye(vec2 q, float opening, float shut, float gaze) {
	vec2 pos = (q-vec2(.074,.766))/.038;
	float u = pos.x;
	float aa = clamp(fwidth(pos.y)*.55,.012,.11);
	float closed = lid_closed(u);
	float v = (pos.y-mix(closed,0.,min(opening,1.)))/max(.04,opening);
	// The cells hold u -1.35 to 1.35 and v -1 to 1.2; the channels are described in the baker.
	int index = shape-DRAWN;
	vec2 cell = clamp(vec2((u+1.35)/2.7,(1.2-v)/2.2),.004,.996);
	int place = index<15 ? index : index+1; // cell 15 has the wrinkles of shape 21
	vec4 map = texture(drawn_eyes,(vec2(float(place%4),float(place/4))+cell)/vec2(4.,6.));
	// The channels span .16 on either side of an edge.
	float ink = eye_fill((.5-map.r)*.32,aa);
	float white = eye_fill((.5-map.g)*.32,aa+(index>=14 ? 0. : .07*smoothstep(-.70,-.95,u))); // fades into the skin at the nose, but for the eyes drawn in lines
	vec3 iris = DRAWN_IRIS[index];
	// The iris stays round however far the lids are open.
	vec2 p = vec2(u-gaze,pos.y-mix(-.36,0.,min(opening,1.)))-vec2(iris.x,iris.y*opening);
	int look = DRAWN_LOOK[index];
	bool small = look>0 && look<5;
	if (small && look>1 && eye_kind()>=2) iris.z = .38; // the patterns need more room than a black pupil
	if (look==1 && eye_kind()==10) iris.z = .42; // the dot is a part of the iris: as large as in the other eyes
	if (index==21 && eye_kind()<2) p.y *= .6; // an upright iris
	p /= iris.z*(small ? max(iris_scale(),.6) : iris_scale());
	float r = length(p);
	float mask = eye_fill(r-1.,aa/iris.z);
	vec3 sclera = mix(vec3(.99),vec3(.80,.77,.80),map.b);
	vec3 detail;
	if (eye_kind()>=2) {
		detail = patterned_eye(vec2(p.x,-p.y),mix(.99,.79,map.b),mask,1.-r);
	} else {
		detail = mix(sclera,look>1 ? lined_iris(p,look) : look==1 ? small_iris(p) : eerie_iris(p),mask);
	}
	vec3 paint = mix(skin,mix(skin*vec3(.62,.42,.36),liner_color,.35),map.a);
	paint = mix(paint,detail,white);
	paint = mix(paint,liner_color,ink);
	float extent = eye_fill(abs(u)-1.,aa);
	return mix(paint,mix(skin,liner_color,extent*eye_fill(abs(pos.y-closed)-.052,aa)),shut);
}

// How strongly shape 21 is wrinkled at q. Its wrinkles have a cell of their own and stay in place when the lids move.
float eye_wrinkles(vec2 q) {
	vec2 pos = (q-vec2(.074,.766))/.038;
	float aa = clamp(fwidth(pos.y)*.55,.012,.11);
	vec2 cell = clamp(vec2((pos.x+1.35)/2.7,(1.2-pos.y/.84)/2.2),.004,.996);
	vec4 map = texture(drawn_eyes,(vec2(3.,3.)+cell)/vec2(4.,6.));
	return max(map.a,eye_fill((.5-map.r)*.32,aa));
}

vec3 styled_eye(vec2 q, float opening, float shut, float gaze) {
	vec2 pos = (q-vec2(.074,.766))/.038;
	float u = pos.x;
	float aa = clamp(fwidth(pos.y)*.55,.012,.11);
	float extent = eye_fill(abs(u)-1.,aa);
	if (shape==6) {
		// Smiling fox lids stay closed, including during a blink.
		float arc = fox_arc(u);
		float thick = .17*(1.-pow(abs(u),4.));
		float band = eye_fill(abs(pos.y-arc)-thick,aa)*extent;
		vec3 ink = mix(liner_color,vec3(.54,.40,.37),.53*eye_fill(length(vec2(u+.19,3.*(pos.y-arc)))-.16,aa));
		return mix(skin,ink,band);
	}
	float closed = lid_closed(u);
	float v = (pos.y-mix(closed,0.,min(opening,1.)))/max(.04,opening);
	float top = lid_height(u);
	bool eerie = shape==7;
	float bottom = lid_bottom(u);
	float width = (.13+.06*u)*smoothstep(-1.1,-.74,u);
	float depth = clamp((top-v)/.60,0.,1.);
	float aperture = max(max(v-top,bottom-v),abs(u)-.87+.17*depth);
	float white = mix(.76,.99,smoothstep(.05,.37,top-v));
	vec2 radius = vec2(.57,shape==1 || shape==3 ? .81 : .69);
	float iu = u-gaze;
	vec2 p = (vec2(iu,v)+vec2(.14,.06))/radius;
	if (eerie) p = (vec2(iu,v)-vec2(-.14,.24))/.45;
	p /= iris_scale();
	float r = length(p);
	float mask = eye_fill(r-1.,aa*2.);
	vec3 detail;
	if (eye_kind()>=2) {
		detail = patterned_eye(vec2(p.x,-p.y),white,mask,1.-r);
	} else if (eerie) {
		detail = mix(vec3(white),eerie_iris(p),mask);
	} else {
		detail = standard_iris(vec2(iu,v),white,aa);
	}
	vec3 paint = mix(skin,detail,eye_fill(aperture,aa));
	float lid = abs(v-top-width*.48)-width*.58;
	float wing = abs(u-.87+.17*depth)-.13*(1.-depth);
	lid = min(lid,max(wing,max(v-top,top-v-.60)));
	paint = mix(paint,liner_color,extent*eye_fill(lid,aa));
	float fold = abs(v-top-.30)-.022;
	paint = mix(paint,liner_color,.48*eye_fill(max(fold,abs(u+.57)-.36),aa));
	if (eerie) paint = mix(paint,liner_color,.76*eye_fill(max(abs(v-bottom)-.045,abs(u)-.71),aa));
	return mix(paint,mix(skin,liner_color,extent*eye_fill(abs(pos.y-closed)-.052,aa)),shut);
}

// A lowered upper lid, straight and tilted, over any painted eye. It never rises above the lid of the eye itself.
// Returns the paint and how far it covers what was there.
vec4 lowered_lid(vec2 q, float opening) {
	float u = (q.x-.074)/.038;
	float pos = (q.y-.766)/.038;
	float aa = clamp(fwidth(pos)*.55,.012,.11);
	float own = shape==0 ? .58-.06*u*u : lid_height(clamp(u,-1.,1.));
	float height = mix(lid_closed(u),min(ex_lid.x+ex_lid.y*u,own),min(opening,1.));
	float across = smoothstep(-1.16,-1.06,u)*(1.-smoothstep(1.24,1.34,u));
	float above = eye_fill(height-pos,aa)*across;
	float thick = (.15+.05*u)*smoothstep(-1.08,-.70,u)*(1.-smoothstep(.98,1.24,u));
	if (shape>=22) thick *= .5; // drawn in thin lines
	float band = eye_fill(abs(pos-height-thick*.5)-thick*.5,aa)*step(.004,thick);
	return vec4(mix(skin,liner_color,band),max(above,band));
}

// A spiral drawn on the skin, winding out from the middle. The eyes mirror each other.
float eye_spiral(vec2 q) {
	const float turns = 2.45;
	const float gap = .0142; // between two windings
	vec2 p = q-vec2(.074,.763);
	float r = length(p);
	float angle = atan(p.y,p.x)/6.2831853;
	float winding = clamp(round(r/gap-angle),angle < 0. ? 1. : 0.,floor(turns-angle));
	float dist = abs(r-gap*(winding+angle));
	float end = 6.2831853*turns;
	dist = min(dist,length(p-gap*turns*vec2(cos(end),sin(end)))); // round tip
	float aa = clamp(fwidth(q.y)*.6,.0003,.003);
	return eye_fill(dist-.0024,aa);
}

vec3 shut_eye(vec2 q) {
	if (ex_shut==4) return mix(skin,liner_color,eye_spiral(q));
	float u = (q.x-.074)/.040;
	float pos = (q.y-.766)/.038;
	float aa = clamp(fwidth(pos)*.55,.012,.11);
	float height = -.36+.24*u*u;
	if (ex_shut==2) height = .20-.46*u*u;
	if (ex_shut==3) height = .02+.13*u-.20*u*u;
	float thick = (.105+.035*u)*(1.-smoothstep(.72,1.06,abs(u)));
	float band = eye_fill(abs(pos-height)-thick,aa)*step(.002,thick);
	if (ex_shut==1) band = max(band,stroke(q,vec2(.074+.040*.80,.766-.038*.21),vec2(.009,.0005),.0028));
	return mix(skin,liner_color,band);
}

// Same lash sizes as the normal eye, rooted on the lids of the selected shape.
float styled_lashes(vec2 q, float opening, float shut) {
	const vec2 middle = vec2(.074,.766);
	float strokes = 0.;
	// Drawn eyes come with their lashes: the slider's default leaves those, and more of it lets them grow.
	bool drawn = shape>=DRAWN;
	float size = drawn ? max(0.,(lash-.4)/.6) : lash;
	for (int i=0;i<3;i++) {
		float k = float(i);
		float a = .34+.26*k;
		float root = shape==6 ? fox_arc(a)+.06
			: mix(lid_closed(a),0.,min(opening,1.))+opening*(lid_height(a)+(drawn ? .17 : .07));
		strokes = max(strokes,stroke(q,middle+.038*vec2(a,root),vec2(.011+.002*k,.016)*size,.0026));
		if (shape!=6) {
			float b = shape==7 ? .05+.31*k : .03+.21*k;
			root = mix(lid_closed(b),0.,min(opening,1.))+opening*lid_bottom(b);
			vec2 d = shape==7 ? vec2(.012*b,-.014) : vec2(.005,-.009);
			strokes = max(strokes,stroke(q,middle+.038*vec2(b,root),d*size,.0015)*(1.-shut));
		}
	}
	return strokes*smoothstep(0.,.12,size);
}

// The painted face in the chosen colour. Its plain skin varies from yellow to pink in the atlas: it becomes exactly
// "skin", as painted around the eyes. Only the darker paint (nose, mouth, ears, brows) keeps its own tones.
vec3 face_skin(vec3 paint) {
	const vec3 base = vec3(1.,.79,.66);
	const vec3 weights = vec3(.3,.55,.15);
	float plain = smoothstep(.86,.94,dot(paint,weights)/dot(base,weights));
	return mix(paint*skin/base,skin,plain);
}

// Feather a skin patch around the baked line, below the nose. offset is from the middle of the mouth.
vec3 clean_mouth(vec3 base, vec2 offset) {
	float mask = 1.-smoothstep(.76,1.,length(offset/vec2(.023,.007)));
	return mix(base,skin,mask);
}

// The original mouth is painted on each base. Keep it untouched for index 0.
vec3 draw_mouth(vec3 base, vec2 pos) {
	vec2 center = female ? vec2(-.002,.6965) : vec2(0.,.699);
	vec2 offset = pos-center;
	vec2 cell = vec2(offset.x,-offset.y)/vec2(.080,.040)+.5;
	if (cell.x<=0. || cell.x>=1. || cell.y<=0. || cell.y>=1.) return base;
	vec2 tile = vec2(float((mouth_shape-1)%5),float((mouth_shape-1)/5));
	vec4 ink = texture(mouths,(tile+cell)/vec2(5.,4.));
	return mix(clean_mouth(base,offset),ink.rgb,ink.a);
}

// The mouth of an expression: larger cells than draw_mouth, reaching from the nose to the chin.
vec3 draw_expression_mouth(vec3 base, vec2 pos) {
	vec2 offset = pos-(female ? vec2(-.002,.6965) : vec2(0.,.699));
	vec2 cell = vec2(offset.x/.120+.5,.4-offset.y/.075);
	if (cell.x<=0. || cell.x>=1. || cell.y<=0. || cell.y>=1.) return base;
	vec2 tile = vec2(float((ex_mouth-1)%5),float((ex_mouth-1)/5));
	vec4 ink = texture(ex_mouths,(tile+cell)/vec2(5.,7.));
	return mix(base,ink.rgb,ink.a);
}

// A drop: a circle below, narrowing to a point. d is measured from the middle of the circle.
vec3 draw_drop(vec3 base, vec2 d, float amount) {
	float width = .0062*sqrt(clamp(1.-pow(d.y/.0062,2.),0.,1.));
	if (d.y > 0.) width = .0062*(1.-smoothstep(0.,.017,d.y));
	float inside = d.y > -.0062 && d.y < .017 ? width-abs(d.x) : -1.;
	vec3 drop = mix(vec3(.45,.60,.74),vec3(.90,.97,1.),smoothstep(.0006,.0018,inside));
	return mix(base,drop,amount*smoothstep(-.0004,.0004,inside));
}

// Cartoon marks on the cheeks, in rest space like the mouth.
vec3 draw_marks(vec3 base, vec2 pos, float blush_amount) {
	vec2 cheek = vec2(abs(pos.x)-.082,pos.y-.716-min(eye_shift().y,0.)); // clear of lowered eyes
	float glow = 1.-smoothstep(.2,1.,length(cheek/vec2(.034,.018)));
	// Parallel strokes leaning the same way on both sides.
	vec2 local = vec2(pos.x-sign(pos.x)*.082-.45*cheek.y,cheek.y);
	float cell = abs(fract(local.x/.0105+.5)-.5)*.0105;
	float hatch = (1.-smoothstep(.0010,.0019,cell))*(1.-smoothstep(.0075,.0105,abs(local.y)))
		*(1.-smoothstep(.0145,.016,abs(local.x)));
	base = mix(base,vec3(.93,.42,.36),blush_amount*max(.38*glow,.62*hatch));
	return draw_drop(base,pos-vec2(.101,.727),sweat);
}

// The marks of an expression around the eyes, brows and nose.
vec3 draw_expression_marks(vec3 base, vec2 pos) {
	float x = abs(pos.x);
	float y = pos.y-(female ? 0. : .004);
	// What belongs to the eyes follows them, and the cheeks make way for lowered ones.
	vec2 eye_pos = vec2(x,y)-eye_shift();
	float below = y-min(eye_shift().y,0.);
	// Soft shade falling from the brows, narrowing down the nose.
	float down = clamp((.806-y)/.066,0.,1.);
	float shade = (1.-smoothstep(.006,.052-.020*down,x))*smoothstep(0.,.45,down)*(1.-smoothstep(.45,1.,down));
	base *= mix(vec3(1.),vec3(.90,.75,.68),ex_shadow*shade);
	// One wide blush over both cheeks and the nose, with strokes leaning the same way.
	float rise = y-.727-.010*(1.-smoothstep(.0,.045,x));
	float band = exp(-rise*rise/(rise > 0. ? .00011 : .00026))*(1.-smoothstep(.060,.118,x));
	// It stays below the eyes, which carry their own paint.
	band *= mix(1.,1.-smoothstep(.733,.743,below),smoothstep(.030,.046,x));
	float slant = pos.x-.45*(y-.73);
	float hatch = 1.-smoothstep(.0008,.0016,abs(fract(slant/.0095)-.5)*.0095);
	hatch *= smoothstep(.721,.724,y)*(1.-smoothstep(.737,.740,below))*(1.-smoothstep(.088,.092,x));
	float brow_heat = smoothstep(.800,.830,y)*(1.-smoothstep(.835,.905,y))*(1.-smoothstep(.05,.115,x));
	float heat = max(min(ex_flush,1.)*max(.62*band,.55*hatch),.46*max(ex_flush-1.,0.)*brow_heat);
	base = mix(base,vec3(.95,.40,.36),heat);
	// Two creases where the brows meet.
	float crease_ink = max(stroke(vec2(x,y),vec2(.017,.801),vec2(-.006,.013),.0013),
		stroke(vec2(x,y),vec2(.012,.796),vec2(.004,.006),.0010));
	base = mix(base,vec3(.68,.33,.27),.75*ex_furrow*crease_ink);
	float u = (eye_pos.x-.074)/.027;
	float bags = 0.;
	for (int i=0;i<3;i++) {
		float k = float(i);
		float line = abs(eye_pos.y-(.7365-.0038*k+.0035*u*u+.0012*u));
		bags = max(bags,(1.-smoothstep(.0004,.0013,line))*(1.-smoothstep(.55,.95-.15*k,abs(u-.25*k))));
	}
	base = mix(base,vec3(.45,.24,.22),.62*ex_bags*bags);
	float strand = (pos.x+.079)/.0068;
	float drop_end = .706+.006*abs(floor(strand+.5));
	float gloom = (1.-smoothstep(.0005,.0012,abs(strand-floor(strand+.5))*.0068))*step(abs(strand),2.5)
		*smoothstep(drop_end,drop_end+.010,y)*(1.-smoothstep(.732,.734,below));
	base = mix(base,vec3(.33,.29,.42),.72*ex_gloom*gloom);
	if (ex_tears==2) {
		vec2 d = (eye_pos-vec2(.086,.7455))/vec2(.024,.0082);
		d.y -= .55*d.x*d.x+.12*d.x;
		float inside = 1.-length(d);
		vec3 water = mix(vec3(.50,.64,.76),vec3(.93,.98,1.),smoothstep(.06,.30,inside));
		base = mix(base,water,(.94-.34*smoothstep(.25,.7,inside))*smoothstep(-.05,.05,inside));
	} else if (ex_tears==1) {
		base = draw_drop(base,vec2(pos.x+.106+eye_shift().x,eye_pos.y-.742),1.);
	}
	if ((ex_sweat&1)!=0) base = draw_drop(base,pos-vec2(.101,.722),1.);
	if ((ex_sweat&2)!=0) base = draw_drop(base,pos-vec2(.072,.868),1.);
	if ((ex_sweat&4)!=0) base = draw_drop(base,pos-vec2(-.100,.704),1.);
	return base;
}

vec3 hair_tint(float y, float z) {
	float t = gradient_on ? 1.-smoothstep(.69,.93,y) : 0.;
	vec3 base = two_tone ? mix(under,hair,smoothstep(.71,.765,y+z*.32)) : hair;
	return mix(base,tips,t);
}

// The atlases of extract_mini_headgear.py: pale steel or cloth, blue plumes and hems, and gold and leather that keep
// their colours. Skin left under a visor, marked in the mesh, is that of the wearer.
vec3 headgear_tint(vec3 c, float bare) {
	float shade = dot(c,vec3(.3,.55,.15));
	float blue = smoothstep(.04,.12,c.b-c.r);
	float gold = smoothstep(.20,.32,(c.r-c.b)/max(c.r,.05));
	vec3 dyed = mix(c*gear_base/GEAR_BASE,c,gold);
	dyed = mix(dyed,c+(gear_trim-GEAR_TRIM)*(shade/dot(GEAR_TRIM,vec3(.3,.55,.15))),blue);
	return clamp(mix(dyed,c*skin/vec3(1.,.79,.66),bare),0.,1.);
}

// Work in the atlas's sRGB space. Scale the dye offset by the painted
// brightness so the reference palette reproduces the original texture.
vec3 armor_tint(vec3 c) {
	float warm = c.r - c.b;
	if (outfit == 6 || outfit >= 12) {
		// Armours 0005 and 0010 to 0012 are steel without trim: tell their leather by saturation, not brightness.
		float hide = smoothstep(.24,.34,warm/max(c.r,.01))*smoothstep(.10,.18,c.r);
		float steel = smoothstep(.14,.30,c.g)*(1.-hide);
		vec3 steel_delta = (armor_base-vec3(248.,233.,220.)/255.)*(c.r*255./248.);
		vec3 hide_delta = (armor_leather-vec3(130.,72.,47.)/255.)*(c.r*255./130.);
		if (outfit >= 14) {
			// Armour 0012 has gold on its cape and brooches, and the clothes 0013 to 0016 on their hems, yellower than the leather.
			float gold = 1.-smoothstep(.50,.60,(c.r-c.g)/max(warm,.01));
			hide_delta = mix(hide_delta,(armor_trim-vec3(239.,177.,113.)/255.)*(c.r*255./239.),gold);
		}
		return clamp(c+steel*steel_delta+hide*hide_delta,0.,1.);
	}
	float metal = smoothstep(.15,.28,warm);
	// The cream fur of armour 0003 is no trim: dye it evenly with the plates.
	if (outfit == 5) metal *= smoothstep(.34,.46,warm/max(c.r,.01));
	float gold = smoothstep(.55,.81,c.r) * smoothstep(.055,.16,c.g-c.b);
	float plate = smoothstep(.35,.63,c.g) * (1.-metal);
	vec3 base_delta = (armor_base-vec3(248.,233.,220.)/255.) * (c.r*255./248.);
	vec3 trim_delta = (armor_trim-vec3(239.,177.,113.)/255.) * (c.r*255./239.);
	vec3 leather_delta = (armor_leather-vec3(130.,72.,47.)/255.) * (c.r*255./130.);
	return clamp(c + plate*base_delta + metal*mix(leather_delta,trim_delta,gold),0.,1.);
}

// The green cloth has its own colour; trim and leather share those of the plate armour.
// Retain baked shadows while reducing differences in the source skin hues.
vec3 body_skin(vec3 paint) {
	vec3 base = vec3(1.,.79,.66);
	vec3 weights = vec3(.3,.55,.15);
	float tone = dot(paint,weights)/dot(base,weights);
	return skin*mix(paint/base,vec3(mix(tone,1.,.18)),.78);
}

// Robe 0009: the hood and the garment under the coat are both blue, told apart by where they lie.
// c is the paint, coat the same with the coat and the leather already dyed.
vec3 scholar_cloth(vec3 c, vec3 coat, vec3 p) {
	float x = abs(p.x);
	// The garment is nearly grey on the chest; straps and coat are warmer, the coat's shade brighter.
	float chest = step(x,.075)*step(.45,p.y)*step(p.y,.60)*step(0.,p.z);
	float cloth_mask = smoothstep(mix(-.005,-.055,chest),mix(.025,-.020,chest),c.b-c.r)*(1.-smoothstep(.50,.62,c.r));
	// Leave the boots below the hem, and the blue on the pouches at the hips.
	cloth_mask *= smoothstep(.092,.098,p.y);
	cloth_mask *= 1.-step(.085,x)*step(.325,p.y)*step(p.y,.47);
	// The hood hangs over the chest in an arc. Behind, only the hood is blue at that height.
	float reach = min(x,.055);
	float edge = p.z > 0. ? .569+5.5*reach*reach : .48;
	float hood = smoothstep(-.001,.001,p.y-edge);
	vec3 base = mix(vec3(59.,75.,87.),vec3(59.,74.,90.),hood)/255.;
	vec3 dye = mix(robe_inner,robe_hood,hood);
	// As painted until picked.
	float picked = smoothstep(.004,.05,distance(dye,base));
	return mix(mix(coat,c,cloth_mask),min(dye*c.b/base.b,vec3(1.)),picked*cloth_mask);
}

// Where three stitched bars are painted on the left sleeve of robe 0009: plain cloth is shown there instead.
// Keep in step with _smooth_bars() in mini_robe.gd, which levels their relief.
float sleeve_bars(vec3 p) {
	vec2 sleeve = vec2(p.x-p.y,p.x+p.y)*.7071; // along the arm, then out of it
	return smoothstep(-.334,-.316,sleeve.x)*(1.-smoothstep(-.262,-.240,sleeve.x))
		*smoothstep(.485,.500,sleeve.y)*smoothstep(-.066,-.046,p.z)*(1.-smoothstep(.056,.070,p.z));
}

// The source of armour 0012 painted the cloth from the brooch over the pauldron only as far as its middle. Carry it on
// over the back, under the hood. The atlas is cut into scraps there, so the cloth is laid on by its place in space:
// shoulder_cloth holds the border from the front, straightened, for the left shoulder and then the right one.
vec3 shoulder_drape(vec3 c, vec3 p) {
	const float JOIN = 14.; // degrees round the shoulder, from the side to the front
	const float SPAN = 84.;
	const vec3 CLOTH = vec3(.225,.315,.480);
	vec2 across = vec2(abs(p.x)-.125,p.z+.005);
	if (p.y < .585 || p.y > .70 || abs(p.x) < .075) return c;
	float turn = degrees(atan(across.y,across.x));
	if (turn < -140.) turn += 360.; // over the top, towards the neck
	float behind = max(JOIN-turn,0.);
	// Down to the same height behind as at the brooch.
	float high = p.y-(p.x > 0. ? .6252 : .6279)+1.55e-6*behind*behind;
	// There and back along the border.
	float along = abs(mod(behind+SPAN,2.*SPAN)-SPAN)/SPAN;
	vec2 uv = vec2((clamp(along,.004,.996)+(p.x > 0. ? 0. : 1.))*.5,clamp((.034-high)/.052,.004,.996));
	vec3 drape = textureLod(shoulder_cloth,uv,0.).rgb;
	// Above the border it is plain, with the shade of the plate under it.
	float shade = dot(c,vec3(.3,.55,.15));
	float steel = (1.-smoothstep(.28,.46,(c.b-c.r)/max(c.b,.01)))*(1.-smoothstep(.19,.25,c.r-c.b));
	drape = mix(drape,CLOTH*mix(1.,clamp(.45+.75*shade,.5,1.12),steel),smoothstep(.016,.024,high));
	// The end of the painted cloth is covered whole; farther back only the plate, not the hood.
	float cover = max(steel,smoothstep(-32.,-22.,turn))*(1.-smoothstep(JOIN,JOIN+7.,turn))*smoothstep(.075,.085,abs(p.x));
	// Below the border the plate shows, bare of the old edge that turned down there.
	cover *= mix(smoothstep(-.0075,-.0055,high),1.,smoothstep(-28.,-14.,turn)*smoothstep(.6085,.6115,p.y));
	// In front and towards the neck the rim of the plate runs along the top, between the cloth and the hood: cloth as well.
	cover = max(cover,steel*smoothstep(JOIN-2.,JOIN,turn)*smoothstep(.022,.026,high)*smoothstep(.076,.082,abs(p.x))*smoothstep(-.075,-.065,p.z));
	return mix(c,drape,cover);
}

// The clothes 0013 to 0016 have one cloth each to dye: the black of the coat 0013 and the dress 0015, the green waistcoat
// of 0014, the purple of 0016. As painted until its colour is picked.
vec3 clothes_tint(vec3 c, vec3 p, float cape, float flaps) {
	float high = max(c.r,max(c.g,c.b));
	float cloth_mask;
	float paint;
	if (outfit == 16) {
		cloth_mask = smoothstep(-.10,-.05,c.g-c.r)*smoothstep(.07,.14,(c.g-c.b)/max(c.g,.01));
		paint = c.g/.39;
	} else if (outfit == 18) {
		cloth_mask = smoothstep(.27,.35,(c.b-c.g)/max(c.b,.01))*smoothstep(.08,.14,c.b);
		// The outside of the cape is greyer, with a pale pattern.
		cloth_mask = max(cloth_mask,smoothstep(.2,.5,cape)*(1.-smoothstep(.02,.10,c.r-c.b)));
		paint = c.b/.42;
	} else {
		cloth_mask = (1.-smoothstep(.36,.46,high))*(1.-smoothstep(.02,.06,c.r-c.b));
		paint = high/.30;
		// Neither the trousers and boots, known by hanging with no cloth, nor the outlines of the gloves.
		cloth_mask *= mix(smoothstep(.2,.5,flaps),1.,smoothstep(.30,.34,p.y))*(1.-smoothstep(.225,.240,abs(p.x))*smoothstep(.34,.36,p.y));
		// The trousers of 0013 go on up to the belt between the fronts of the coat.
		if (outfit == 15) cloth_mask *= 1.-smoothstep(.02,.04,p.z)*(1.-smoothstep(.085,.100,abs(p.x)))*(1.-smoothstep(.395,.405,p.y));
	}
	float picked = smoothstep(.01,.05,distance(suit_cloth,vec3(145.,137.,92.)/255.));
	return mix(armor_tint(c),mix(c,min(suit_cloth*paint,vec3(1.)),picked),cloth_mask);
}

vec3 suit_tint(vec3 c, vec3 p, float cape, float inside, float flaps) {
	if (outfit >= 15) return clothes_tint(c,p,cape,flaps);
	if (outfit == 14) c = shoulder_drape(c,p);
	if (outfit == 6) return armor_tint(c); // neither green cloth nor bare skin
	if (outfit == 9) {
		// The blue cloth and enamel. As with robe 0006, left as painted until its colour is picked.
		float blue = smoothstep(.10,.20,c.b-c.r)*smoothstep(.30,.48,(c.b-c.r)/max(c.b,.01));
		// The lining of the cape is painted only where the source showed it: carry the blue on.
		c = mix(c,vec3(.17,.26,.39)*(.55+.72*dot(c,vec3(.3,.55,.15))),inside*(1.-blue));
		blue = max(blue,inside);
		float picked = smoothstep(.01,.05,distance(suit_cloth,vec3(145.,137.,92.)/255.));
		return mix(armor_tint(c),mix(c,min(suit_cloth*c.b/.56,vec3(1.)),picked),blue);
	}
	if (outfit >= 10) {
		if (outfit == 10) {
			// The source painted red shadows between the bare fingers.
			float hue = max(c.r-c.b,.01);
			float shadow = smoothstep(.50,.60,hue/max(c.r,.01))*smoothstep(.74,.82,(c.r-c.g)/hue)*smoothstep(.28,.42,c.r);
			c = mix(c,vec3(.92,.62,.49),shadow*smoothstep(.27,.30,abs(p.x)));
		} else if (outfit == 11) {
			c = mix(c,vec3(.972,.952,.880),sleeve_bars(p));
		} else if (outfit == 12) {
			// Under the arms it left the sides of the trunk blue: show the dark quilting there.
			c = mix(c,vec3(.19,.16,.14)*(.6+c.g),smoothstep(.0,.04,c.b-c.r));
		} else if (outfit >= 13) {
			// Slivers of the source's neck are left between its two collars: show the cloth of the inner one there.
			float neck = smoothstep(.13,.20,c.r-c.b)*smoothstep(.52,.60,c.r)*step(.600,p.y)*step(length(p.xz),.080);
			c = mix(c,vec3(.13,.19,.35)*(.5+.6*c.g),neck);
			if (outfit == 14) {
				// Behind the front cloth the source smeared gold down the lining of the cape: show plain cloth there.
				float smear = cape*smoothstep(.2,.5,cape_inside)*(1.-smoothstep(.125,.140,abs(p.x)))
					*smoothstep(.150,.160,p.y)*smoothstep(-.12,-.04,c.r-c.b);
				c = mix(c,vec3(.170,.225,.365),smear);
			}
		}
		float warmth = max(c.r-c.b,.01);
		// The white cloth of armour 0008, the red of armour 0010, the blue of armours 0011 and 0012: as painted until picked.
		float dyed;
		float paint;
		if (outfit == 10) {
			dyed = smoothstep(.046,.066,c.r-c.b)*smoothstep(.28,.45,c.g)*(1.-smoothstep(.15,.20,warmth/max(c.r,.01)));
			// Its brightest steel comes close to the cloth: leave out the pauldrons and the forearms.
			dyed *= 1.-smoothstep(.095,.110,abs(p.x))*smoothstep(.535,.550,p.y);
			dyed *= 1.-smoothstep(.230,.245,abs(p.x));
			paint = c.g/.80;
		} else if (outfit == 11) {
			dyed = 0.; // scholar_cloth() below
			paint = 0.;
		} else if (outfit >= 13) {
			dyed = smoothstep(.02,.06,c.b-c.r)*smoothstep(.15,.28,(c.b-c.r)/max(c.b,.01));
			paint = c.b/.60;
			// On the cape all that is not gold is cloth, also where the paint runs from one into the other.
			if (outfit == 14) dyed = max(dyed,smoothstep(.5,.9,cape)*(1.-smoothstep(.50,.53,p.y))*(1.-smoothstep(.02,.14,c.r-c.b)));
		} else {
			dyed = smoothstep(.91,.97,(c.r-c.g)/warmth)*smoothstep(.10,.18,warmth)*smoothstep(.38,.48,warmth/max(c.r,.01));
			paint = c.r/.62;
		}
		float picked = smoothstep(.01,.05,distance(suit_cloth,vec3(145.,137.,92.)/255.));
		vec3 result = mix(armor_tint(c),mix(c,min(suit_cloth*paint,vec3(1.)),picked),dyed);
		if (outfit == 11) result = scholar_cloth(c,result,p);
		// Bare fingers, and the forearms out of the sleeves of robe 0009.
		float hand = outfit >= 12 ? 0. : smoothstep(.27,.34,warmth)*smoothstep(.60,.68,c.r)*smoothstep(.215,.235,abs(p.x));
		return mix(result,body_skin(c),hand);
	}
	if (is_robe()) {
		float warmth = max(c.r-c.b,.01);
		if (outfit == 8) {
			// Where the sleeves and the cape touch, the source is painted black: show plain cloth in shade there.
			float hidden = (1.-smoothstep(.46,.62,c.g))*(1.-smoothstep(.07,.14,c.r-c.b))*max(smoothstep(.43,.45,p.y),cape);
			c = mix(c,vec3(.80,.77,.78),hidden);
			warmth = max(c.r-c.b,.01);
		}
		// Bare hands: pinker than the gold, brighter than the leather.
		float hand = smoothstep(.44,.52,(c.r-c.g)/warmth)*smoothstep(.13,.20,warmth)*smoothstep(.56,.68,c.r)
			*smoothstep(.205,.225,abs(p.x));
		vec3 robe = armor_tint(c);
		if (outfit == 7) {
			// The teal front cloth takes the cloth colour, the bluer gems keep theirs.
			float teal = smoothstep(.06,.16,c.g-c.r)*(1.-smoothstep(.16,.26,c.b-c.g));
			// The picker starts at the olive of armour 0002: until it is changed, leave the cloth as painted.
			float picked = smoothstep(.01,.05,distance(suit_cloth,vec3(145.,137.,92.)/255.));
			robe = mix(robe,mix(c,min(suit_cloth*c.g/.50,vec3(1.)),picked),teal);
		}
		return mix(robe,body_skin(c),hand);
	}
	float green = smoothstep(-.11,-.04,c.g-c.r)*smoothstep(.18,.30,(c.g-c.b)/max(c.g,.01));
	vec3 dyed = c+(suit_cloth-vec3(145.,137.,92.)/255.)*(c.g*255./137.);
	vec3 result = mix(armor_tint(c),clamp(dyed,0.,1.),green);
	// The forearm is bare between the cuff and the bracelet.
	float along = (abs(p.x)-.111-p.y+(female ? .608 : .620))*.70710678;
	float bare = smoothstep(.108,.118,along)*(1.-smoothstep(.160,.168,along))
		*smoothstep(.52,.64,(c.r-c.g)/max(c.r-c.b,.01))
		*(1.-smoothstep(.14,.19,c.g-c.b))*smoothstep(.45,.60,c.r)*smoothstep(.15,.17,abs(p.x));
	// So is the throat in the notch of the collar.
	bare = max(bare,smoothstep(.618,.628,p.y+SUIT_DROP)*(1.-smoothstep(.066,.072,p.z+suit_back()+.35*abs(p.x)))
		*step(.03,p.z+suit_back())*smoothstep(.52,.64,(c.r-c.g)/max(c.r-c.b,.01))*smoothstep(.45,.60,c.r));
	if (outfit == 5) {
		// The notch of armour 0003 is deeper and its skin paler, between steel and dark leather.
		bare = smoothstep(.572,.582,p.y+SUIT_DROP)*(1.-smoothstep(.080,.088,p.z+suit_back()+.35*abs(p.x)))
			*step(0.,p.z)*step(abs(p.x),.058)*smoothstep(.18,.26,c.r-c.b)*smoothstep(.58,.70,c.r);
	}
	return mix(result,body_skin(c),bare);
}

// The lower of two lines, rounded where they cross.
float brow_edge(float rising, float falling) {
	float k = max(.007-abs(rising-falling),0.)/.007;
	return min(rising,falling)-k*k*.00175;
}

// The brow of the "allback3" knight: broad and blunt at the nose, bent down to a point at the temple, with an outline.
// Returns the brow, then its outline.
vec2 sword_brow(vec2 p) {
	float top = brow_edge(-.0289+.4355*(p.x-.018),-.0091-.66*(p.x-.1237));
	float bottom = brow_edge(-.0407+.479*(p.x-.0313),-.0091-.22*(p.x-.1237));
	// The blunt end leans outwards, from (.018, top) to (.0313, bottom).
	float end = dot(p-vec2(.018,-.0289),vec2(.664,.748));
	float inside = min(min((top-p.y)*.9,(p.y-bottom)*.9),end);
	return vec2(smoothstep(-.0006,.0006,inside),1.-smoothstep(.0009,.0021,inside));
}

// The brow painted in the atlas, redrawn where it can be moved.
float painted_brow(vec2 p) {
	float h = female ? .8320-2.3*(p.x-.091)*(p.x-.091) : .8308+.180*(p.x-.082);
	float r = female ? .0041*smoothstep(.030,.048,p.x)*(1.-smoothstep(.050,.126,p.x))
		: .0031*smoothstep(.036,.064,p.x)*(1.-smoothstep(.080,.121,p.x));
	return (1.-smoothstep(-.0005,.0005,abs(p.y-h)-r))*smoothstep(0.,.0005,r);
}

// A thin line that ends in a point, bent to its left by bow.
float whisker(vec2 p, vec2 start, vec2 d, float bow) {
	float t = dot(p-start,d)/dot(d,d);
	float off = dot(p-start,normalize(vec2(-d.y,d.x)))-bow*4.*t*(1.-t);
	return (1.-smoothstep(-.0005,.0005,abs(off)-.0017*(1.-.7*t)))*smoothstep(-.05,0.,t)*(1.-smoothstep(.95,1.,t));
}

// The edges of the brow with a frown, nose to temple, in thousandths from the middle of the face and from the painted brow.
const vec2 FROWN_TOP[12] = {vec2(26.5,-36.7),vec2(66.,-17.),vec2(73.,-12.7),vec2(77.,-8.5),vec2(80.5,-2.3),vec2(84.,2.7),
	vec2(89.,4.6),vec2(96.,3.),vec2(103.,-1.1),vec2(109.,-8.3),vec2(116.,-16.9),vec2(125.,-31.8)};
const vec2 FROWN_BOTTOM[12] = {vec2(26.5,-40.3),vec2(46.,-30.7),vec2(66.,-20.7),vec2(78.,-14.4),vec2(84.,-11.6),vec2(90.,-10.7),
	vec2(98.,-12.3),vec2(103.,-14.4),vec2(108.,-17.6),vec2(112.,-20.7),vec2(116.,-24.2),vec2(125.,-33.4)};

// Height of a smooth curve through the points at x, and its slope.
vec2 curve_through(vec2 points[12], float x) {
	int i = 0;
	while (i<10 && x>points[i+1].x) i++;
	vec2 a = points[i];
	vec2 b = points[i+1];
	float run = b.x-a.x;
	vec2 before = points[max(i-1,0)];
	vec2 after = points[min(i+2,11)];
	float from = (b.y-before.y)/(b.x-before.x);
	float to = (after.y-a.y)/(after.x-a.x);
	float s = clamp((x-a.x)/run,0.,1.);
	float rise = b.y-a.y;
	float c = 3.*rise-run*(2.*from+to);
	float d = run*(from+to)-2.*rise;
	return vec2(a.y+s*(run*from+s*(c+s*d)),(run*from+s*(2.*c+s*3.*d))/run);
}

// A brow that climbs from the nose as a line, swells into a hump and drops to the temple. At the nose it turns back up
// into a long crease, with a short one beside it. p.y counts from the painted brow.
float frown_brow(vec2 p) {
	p *= 1000.;
	const float soft = .6;
	vec2 top = curve_through(FROWN_TOP,p.x);
	vec2 bottom = curve_through(FROWN_BOTTOM,p.x);
	float inside = min((top.x-p.y)/sqrt(1.+top.y*top.y),(p.y-bottom.x)/sqrt(1.+bottom.y*bottom.y));
	float mask = smoothstep(-soft,soft,inside)*smoothstep(26.,27.,p.x)*(1.-smoothstep(124.5,125.5,p.x));
	float s = (p.y+38.5)/32.;
	float off = p.x-(26.5+s*(-37.8+23.6*s));
	float slope = (-37.8+47.2*s)/32.;
	float crease = 1.-smoothstep(-soft,soft,abs(off)/sqrt(1.+slope*slope)-1.5-.5*s);
	mask = max(mask,crease*smoothstep(-.05,-.01,s)*(1.-smoothstep(.98,1.02,s)));
	return max(mask,whisker(p*.001,vec2(.018,-.0415),vec2(-.0082,.0085),.0014));
}

// Brow types 17 and up. p.y counts from the painted brow. The cells are described in tools/bake_mini_drawn_eyes.py.
float drawn_brow(vec2 p) {
	p *= 1000.;
	int index = brow_type-17;
	vec2 cell = clamp(vec2(p.x/135.,(20.-p.y)/100.),.004,.996);
	float edge = texture(drawn_brows,(vec2(float(index%4),float(index/4))+cell)/vec2(4.,2.)).r;
	float aa = clamp(fwidth(p.y)*.55,.3,1.5);
	return smoothstep(-aa,aa,(edge-.5)*8.);
}

// Mirrored face coordinates. t runs from the inner end to the temple.
// pose: raise, tilt, arch and pinch of an expression, in thousandths.
float styled_brow(vec2 p, vec4 pose, out float outline) {
	outline = 0.;
	if (brow_type==0 && !ex_brows) return painted_brow(p);
	pose *= .001;
	if (brow_type>=14) pose = vec4(max(pose.x,-.003),min(pose.y,.014),pose.z,.3*pose.w); // it lies on the eye already
	p.x += pose.w;
	float t = (p.x-.031)/.087;
	float arch = 4.*t*(1.-t);
	p.y -= pose.x+pose.y*(t-.5)+pose.z*(arch-.7);
	// Measure each style from the centre of the painted normal brow.
	float base = female ? .8285 : .829;
	// An expression tilts slanted brows itself: leave only a trace of their own slant.
	float own = ex_brows ? .3 : 1.;
	float h = base+.009*(t-.5)+.006*(arch-.7);
	if (brow_type==10) {
		vec2 sword = sword_brow(vec2(p.x,p.y-base+.035*(1.-own)*(t-.5)));
		outline = sword.y;
		return sword.x;
	}
	if (brow_type==16) {
		// A slanted bar low over the eye. Its inner end bends down to a point, with a crease below.
		float slant = ex_brows ? .24 : .364;
		h = base-.035+slant*(p.x-.0745);
		float bend = clamp((.0435-p.x)/.0145,0.,1.2);
		float thick = .0027*smoothstep(.0285,.0400,p.x);
		float bar = 1.-smoothstep(-.0005,.0005,abs(p.y-h+.0024*bend*bend)-thick);
		bar *= smoothstep(.0285,.0300,p.x)*(1.-smoothstep(.1168,.1178,p.x));
		return max(bar,whisker(p,vec2(.0360,base-.0355-slant*.0385),vec2(-.0044,-.0116),.0011));
	}
	if (brow_type>=17) return drawn_brow(vec2(p.x,p.y-base+.015*(1.-own)*(t-.5)));
	if (brow_type==15) return frown_brow(vec2(p.x,p.y-base+.015*(1.-own)*(t-.5)));
	float r = .0055;
	if (brow_type==0) {
		r = .0042; // as fine as the painted brow that an expression replaces
	} else if (brow_type==1) {
		r = .011;
	} else if (brow_type==2) {
		r = .0026;
	} else if (brow_type==3) {
		h = base+.035*own*(t-.5);
	} else if (brow_type==4) {
		h = base-.019*own*(t-.5)-.006*(arch-.7);
	} else if (brow_type==5) {
		vec2 d = p-vec2(.049,base);
		d.y -= .22*d.x;
		return 1.-smoothstep(.009,.011,length(d*vec2(.66,1.)));
	} else if (brow_type==6) {
		h = base;
	} else if (brow_type==7) {
		h = base+.012-.043*abs(t-.66);
	} else if (brow_type==8) {
		h = base+.014*(arch-.8);
		r *= max(arch,0.);
	} else if (brow_type==9) {
		r = .008;
	} else if (brow_type==11) {
		// Four tongues of flame on a slanted, even lower edge. They grow and lean towards the temple.
		h = base+.036*own*(t-.5);
		float up = p.y-h;
		float place = clamp((t-9.*up)/.98,0.,.999)*4.;
		float tongue = pow(fract(place),1.6)*(1.-smoothstep(.86,1.,fract(place)));
		float ends = smoothstep(-.02,.14,t)*(1.-smoothstep(.70,1.12,t));
		float top = ends*.0045+tongue*(.010+.0024*floor(place))*smoothstep(-.02,.14,t);
		return smoothstep(-.0009,.0009,top-up)*smoothstep(-.0009,.0009,up+.0055*ends)
			*smoothstep(-.02,.02,t)*(1.-smoothstep(1.10,1.14,t));
	} else if (brow_type==12) {
		h = base+.003+.022*(arch-.7);
		r = .0125*smoothstep(-.04,.16,t)*(1.-smoothstep(.35,1.05,t));
		return (1.-smoothstep(-.0009,.0009,abs(p.y-h)-r))*smoothstep(0.,.02,t)*(1.-smoothstep(.98,1.,t));
	} else if (brow_type==13) {
		// A straight bar close over the eye, cut off at the nose.
		h = base-.008+.040*own*(t-.5);
		r = .0070*(1.-.75*max(t,0.));
		return (1.-smoothstep(-.0009,.0009,abs(p.y-h)-r))*smoothstep(-.06,-.04,t+(p.y-h)*6.)*(1.-smoothstep(1.02,1.06,t));
	} else if (brow_type==14) {
		// A thin straight line low over the eye, with creases fanning out from its inner end.
		float slant = .0185*own;
		h = base-.033+slant*(t-.5)+.0012*(arch-.7);
		float line = (1.-smoothstep(-.0005,.0005,abs(p.y-h)-.0017))*smoothstep(-.10,-.08,t)*(1.-smoothstep(.82,.84,t));
		vec2 hub = vec2(.0215,base-.0385-slant*.55);
		line = max(line,whisker(p,vec2(.0265,base-.0345-slant*.55),vec2(-.0085,-.0110),0.));
		line = max(line,whisker(p,hub,vec2(-.0115,.0145),-.0014));
		line = max(line,whisker(p,hub,vec2(-.0140,.0070),-.0014));
		line = max(line,whisker(p,hub,vec2(-.0105,-.0035),0.));
		return max(line,whisker(p,hub,vec2(-.0085,-.0090),0.));
	}
	float taper = min(smoothstep(0.,.10,t),1.-smoothstep(.72,1.,t));
	if (brow_type==2 || brow_type==4) taper *= 1.-.75*clamp(t,0.,1.);
	float mask = 1.-smoothstep(-.0009,.0009,abs(p.y-h)-r*taper);
	mask *= smoothstep(0.,.02,t)*(1.-smoothstep(.98,1.,t));
	if (brow_type==9) {
		for (int i=0;i<5;i++) {
			float k = float(i);
			vec2 root = vec2(.038+.014*k,base-.006+.002*k);
			mask = max(mask,stroke(p,root,vec2(.012+.004*k,.019-.003*k),.005));
			mask = max(mask,stroke(p,root,vec2(.021,-.004-.002*k),.004));
		}
	}
	return mask;
}

// A line from a to b, swelling to half_width in the middle and pointed at both ends. bow bends it to its left.
float sliver(vec2 p, vec2 a, vec2 b, float bow, float half_width) {
	vec2 d = b-a;
	float size = length(d);
	d /= size;
	float t = dot(p-a,d)/size;
	float swell = 4.*t*(1.-t);
	float off = dot(p-a,vec2(-d.y,d.x))-bow*swell;
	float aa = clamp(fwidth(off)*.6,.0003,.002);
	float width = half_width*max(swell,0.);
	return (1.-smoothstep(-aa,aa,abs(off)-width))*min(1.,width/aa);
}

// Few, thin lines: one across the forehead, and on either side one above the brow's inner end, one beside
// the bridge of the nose and one below the eye. x: the soft crease, y: the darker core beside the nose.
vec2 face_wrinkles(vec2 p) {
	p.x = abs(p.x);
	float soft = 0.;
	float core = 0.;
	if (p.y > .81) {
		// Half of the line, mirrored in the middle.
		float t = p.x/.041;
		float off = p.y-.8535-.0065*t*t;
		float aa = clamp(fwidth(p.y)*.6,.0003,.002);
		float width = .0015*max(1.-t*t,0.);
		soft = (1.-smoothstep(-aa,aa,abs(off)-width))*min(1.,width/aa);
		soft = max(soft,sliver(p,vec2(.0255,.8435),vec2(.0160,.8200),.0008,.0021));
	} else {
		// The furrow of an expression takes the place of the pair beside the nose.
		float calm = 1.-min(ex_furrow,1.);
		soft = calm*sliver(p,vec2(.0118,.8060),vec2(.0172,.7860),-.0045,.0014);
		core = calm*sliver(p,vec2(.0110,.8000),vec2(.0172,.7862),-.0032,.0006);
		soft = max(soft,sliver(p,vec2(.0310,.7400),vec2(.0640,.7240),-.0012,.0016));
	}
	return vec2(soft,core);
}

// A cut from the forehead over the brow and the eye down to the cheek. p.x counts from the nose.
// slant: how far the line of sight runs away from the nose per unit of depth.
// x: the healed skin, y: its darker rim.
vec2 eye_scar(vec3 p, float slant) {
	float t = (.880-p.y)/.180;
	if (t <= 0. || t >= 1. || p.x <= 0.) return vec2(0.);
	float off = p.x-eye_shift().x-(.0415+.068*t-.0195*t*t);
	// The bases are stepped between the brow and the lid. Seen from the side, a cut projected straight from the
	// front would zigzag down those steps: follow the line of sight back to the even slope of the brow.
	float slope = .102+.037*smoothstep(.765,.850,p.y)-.42*(off+eye_shift().x);
	off -= slant*(p.z-slope)*smoothstep(.765,.785,p.y)*(1.-smoothstep(.835,.850,p.y));
	float width = .0145*t*pow(1.-t,.6);
	float aa = clamp(fwidth(off)*.6,.0003,.002);
	float inside = (1.-smoothstep(-aa,aa,abs(off)-width))*min(1.,width/aa);
	float rim = 1.-smoothstep(-aa,aa,width-.0008-abs(off));
	return vec2(inside,inside*rim);
}

// How far the open eye covers the skin at q, lid line included.
float eye_cover(vec2 q, float opening) {
	if (shape==6 || ex_shut>0) return 0.;
	float u = (q.x-.074)/.038;
	float pos = (q.y-.766)/.038;
	float v = (pos-mix(lid_closed(u),0.,min(opening,1.)))/max(.04,opening);
	float top = shape==0 ? .58-.06*u*u : lid_height(clamp(u,-1.1,1.1));
	top = min(top,ex_lid.x+ex_lid.y*u)+.14;
	float aa = clamp(fwidth(pos)*.55,.012,.11);
	return eye_fill(max(max(v-top,lid_bottom(u)-v),abs(u)-1.1),aa)*smoothstep(.02,.12,opening);
}

void fragment() {
	if (gauntlets && in_gauntlet > .138) discard;
	vec3 c = texture(atlas,UV).rgb;
	float x = abs(rest.x);
	float y = rest.y;
	float z = rest.z;
	if (part == 1 && is_headgear) {
		c = headgear_tint(c,1.-COLOR.r)*(FRONT_FACING ? 1. : is_hood ? .5 : .12);
	} else if (part == 1) {
		if (is_beard) {
			// The beard is painted dark with thin bright streaks, which look glossy beside the hair.
			// Bring its tones to the range of the hair atlases, then shade it like the hair.
			float tone = .655*(1.-exp(-pow(c.g/.20,1.6)));
			c = hair*(.25+.95*tone);
		} else {
			c = hair_tint(y,z)*(.25+.95*c.g*hair_shade);
		}
	} else if (part == 2) {
		c = cloth;
	} else if (part == 7 && cloak_scarf) {
		// The red paint gives the shade of the folds, for a cloth of any colour.
		c = cloak_color*clamp(c.r/.86,.38,1.08)*(FRONT_FACING ? 1. : .62);
	} else if (part == 7) {
		// Project the embroidery in rest space so it follows the folds and pose.
		vec2 pattern_uv = vec2(.5-rest.x/.478,1.-(y-CLOAK_BASE-GEAR_LIFT)/.522);
		float gold = max(max(texture(cloak_pattern,pattern_uv).a,texture(cloak_crest,pattern_uv).a)*step(rest.z,0.)*COLOR.g*max(step(y,.26),smoothstep(-.5,-.3,cloak_side)),1.-COLOR.r);
		c = mix(cloak_color,vec3(.99,.73,.36),gold);
	} else if ((part == 3 || part == 4) && !FRONT_FACING && x > .05 && y < .64) {
		// The inside of the shells, seen through the armhole of a swinging arm.
		// The collar around the neck is in sight from above: show its own metal in shade there.
		float collar = part == 3 ? smoothstep(.565,.60,y) : 0.;
		c = mix(lining,armor_tint(c)*.55,collar);
	} else if (part == 8) {
		// The throat painted between the edges of the collar of robe 0007 is redder than its gold: the body shows there.
		if (outfit == 8 && y > .625 && length(rest.xz) < .075 && c.r-c.g > .21) discard;
		float back_shade = outfit == 8 ? .84 : .55;
		// The stitches are in the mesh too, with gaps: no dark specks of the inside through the plain cloth.
		if (outfit == 11) {
			float bars = sleeve_bars(rest);
			back_shade = mix(back_shade,1.,bars);
			if (!FRONT_FACING && bars > .5) NORMAL = -NORMAL;
		}
		c = suit_tint(c,rest,UV2.y,1.-COLOR.a,3.-COLOR.r-COLOR.g-COLOR.b)*(FRONT_FACING ? 1. : back_shade);
	} else if (part >= 3 && part <= 6) {
		c = armor_tint(c);
	} else if (part == 0) {
		// Under headgear only the throat, or the face in the opening of the hood, is left of the head: the rest would reach through.
		if (head_cover == 1 && (y > .72 || (y > .668 && length(rest.xz) > .058))) discard;
		if (head_cover == 2 && y > .70 && z < .045) discard;
		if (outfit >= 3) {
			// Trim the raised undershirt edges along the flare of the collar.
			float half_width = .043+.016*(1.-smoothstep(.597,.642,y));
			// Hide the throat inside the collars of robe 0007 and armour 0004, widening smoothly to a long neck above.
			if (outfit >= 8) half_width = mix(.032,.041,smoothstep(.638,.660,y));
			if (y < (is_robe() ? .625 : .56) || (y < .662 && x > half_width)) discard;
			// The two collars of armours 0011 and 0012 leave a gap, where the neck would show in front of and behind the inner one.
			if (outfit >= 15 && y < .645 && rest.z < -.030) discard; // the nape inside the collar
			if ((outfit == 13 || outfit == 14) && y < .650 && length(rest.xz) > .050) discard;
		}
		bool limb = x>.135+(.51-y)*.53 && y>.365 && y<.61;
		float shade = dot(c,vec3(.3,.55,.15));
		if (y>.672) {
			// Orthographic crop of the female base, including its painted lashes.
			vec2 e = vec2(rest.x,y-(female ? 0. : .004));
			vec3 face = face_skin(c);
			float painted = c.g;
			// The brow of the atlas cannot move: once shifted, it is drawn like the other styles.
			bool custom_brow = brow_type>0 || ex_brows || brow_gap!=1. || brow_height!=1.;
			if (custom_brow && z>.05 && x<.135 && e.y>.812 && e.y<.890) {
				// Remove the painted brow before compositing the scaled eyes.
				float ridge = .823+.155*(x-.04)+(female ? .005 : 0.);
				float patch = (1.-smoothstep(.007,.023,abs(e.y-ridge)))
					*smoothstep(.018,.039,x)*(1.-smoothstep(.114,.135,x))*smoothstep(.05,.075,z);
				face = mix(face,skin,patch);
				// Soften the raised ridge left by the original brow geometry.
				vec3 forehead = normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(rest.x,e.y-.789,z));
				NORMAL = normalize(mix(NORMAL,forehead,patch));
			}
			// Inverse-map the complete eye around its own centre, including lashes and blink.
			float ex = .067+(x-eye_shift().x-.067)/eye_scale;
			float ey = .766+(e.y-eye_shift().y-.766)/eye_scale;
			float eye_paint = 0.; // where the skin is hidden by the eye
			float eye_lines = 0.; // the wrinkles of shape 21, painted with those of the face
			// The sculpted socket stays put even when the painted lids shrink.
			// Blend lighting across the entire socket, independently of the blink mask.
			if (z>.058 && x<.135 && e.y>.705 && e.y<.827) {
				float socket = smoothstep(.006,.034,x)*(1.-smoothstep(.103,.135,x))
					*smoothstep(.705,.735,e.y)*(1.-smoothstep(.810,.827,e.y))
					*smoothstep(.058,.078,z);
				vec3 soft_normal = normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(rest.x,e.y-.789,.18));
				NORMAL = normalize(mix(NORMAL,soft_normal,socket));
				bool moved = eye_gap != 1. || eye_height != 1.;
				if (eye_scale < 1. || moved) {
					float original = smoothstep(.006,.038,x)*smoothstep(.0,.016,min((moved ? .137 : .128)-x,min(e.y-.709,(moved ? .824 : .816)-e.y))); // all of the lashes once moved
					face = mix(face,skin,max(original,socket*(1.-smoothstep(.808,.816,e.y))));
				}
			}
			// Further out, the face curves away.
			float reach = shape>=24 ? .136 : .128; // some eyes drawn in lines have creases far out
			if (z>.058-2.*max(eye_shift().x,0.) && ex<reach && ey>.709 && ey<.816) {
				float edge = smoothstep(.0,.016,min(reach-ex,min(ey-.709,.816-ey)))
					*smoothstep(.006,.038,ex);
				float local = ex-.067;
				// Mirror one contour and keep lashes in the same coordinates as the lids.
				float opening = (1.-blink)*(eye_opening<.4 ? eye_opening/.4 : 1.+.45*(eye_opening-.4));
				opening *= (1.-.16*maturity())*ex_open;
				float gaze = rest.x < 0. ? -ex_gaze : ex_gaze; // positive towards the temple
				bool kept_shut = closed_eye == (rest.x < 0. ? 1 : 2);
				if (eye_type==1 || kept_shut) opening = 0.;
				float shut = 1.-smoothstep(.02,.24,opening);
				float closed = .752+5.*local*local;
				float center = mix(closed,.766,min(opening,1.));
				vec2 q = vec2(ex,ey);
				eye_paint = eye_cover(q,opening);
				float lid_area = smoothstep(.030,.050,ex)*(1.-smoothstep(.102,.123,ex))
					*smoothstep(.722,.744,q.y)*(1.-smoothstep(.792,.808,q.y));
				vec3 lid_skin = skin;
				vec4 lid = vec4(0.);
				if (ex_lid.x < 2. && shape!=6 && eye_type!=1 && !kept_shut) lid = lowered_lid(q,opening);
				if (ex_shut>0 && !kept_shut) {
					c = mix(face,shut_eye(q),edge);
				} else if (shape!=0) {
					float strokes = styled_lashes(q,opening,shut);
					vec3 paint = shape>=DRAWN ? drawn_eye(q,opening,shut,gaze) : styled_eye(q,opening,shut,gaze);
					paint = mix(paint,lash_color,strokes);
					c = mix(face,mix(paint,lid.rgb,lid.a),max(edge,strokes*(1.-lid.a)));
				} else {
					float sample_y = .766+(q.y-center)/max(.01,opening);
					vec3 paint = texture(eyes,vec2(.5-ex/.256,(.816-clamp(sample_y,.730,.805))/.096)).rgb;
					float visible_eye = smoothstep(.730,.741,sample_y)*(1.-smoothstep(.799,.805,sample_y));
					// Separate the dark warm lid, cool iris and neutral whites before tinting.
					float liner = (1.-smoothstep(.43,.68,paint.r))*smoothstep(.015,.105,paint.r-paint.b);
					float iris = (1.-smoothstep(.67,.84,paint.r))*(1.-smoothstep(.0,.07,paint.r-paint.b));
					float white = smoothstep(.58,.74,paint.r)*(1.-smoothstep(.07,.115,paint.g-paint.b))
						*(1.-smoothstep(.16,.25,paint.r-paint.b));
					float coverage = visible_eye*smoothstep(0.,.08,opening);
					vec3 detail = mix(lid_skin,vec3(paint.r),white);
					detail = mix(detail,paint*eye/vec3(.549,.533,.580),iris);
					if (iris_scale()!=1. || gaze!=0. || eye_kind()==10) { // the dot leaves none of the painted iris
						// Redraw the iris at its new size inside the painted opening.
						vec2 px = vec2(512.-4000.*ex,4000.*(.816-sample_y));
						vec2 scaled = vec2(235.,205.)+(px+vec2(152.*gaze,0.)-vec2(235.,205.))/iris_scale();
						float aa = clamp(fwidth(scaled.y)*.55,1.,16.);
						float sclera = mix(.84,.99,smoothstep(142.,162.,px.y));
						// Leave a sliver of white at the nose, where the painted opening fades into skin.
						float edge = max(iris_edge(scaled),(px.x-321.)/iris_scale());
						vec3 resized;
						if (eye_kind()>=2) {
							vec2 p = vec2((.069-ex+.038*gaze)/.021,(.766-sample_y)/.026);
							resized = patterned_eye(p/iris_scale(),mix(.78,.99,smoothstep(-.9,.15,p.y)),eye_fill(edge,aa),-edge/80.);
						} else {
							resized = painted_iris(scaled,edge,sclera,aa);
						}
						float interior = 1.-smoothstep(.06,.115,paint.g-paint.b);
						detail = mix(detail,resized,max(interior,max(white,iris))*smoothstep(98.,104.,px.y));
						// The old iris outline is warm enough to pass for liner: keep only the lid.
						if (px.y>98.) liner *= smoothstep(.06,.13,paint.r-paint.b)*(1.-smoothstep(235.,255.,px.y))
							*(1.-smoothstep(111.,115.,px.y)*smoothstep(135.,141.,px.x)*(1.-smoothstep(165.,171.,px.x)));
					} else if (eye_kind()>=2) {
						vec2 p = vec2((.069-ex)/.021,(.766-sample_y)/.026);
						// The two painted glints read as white inside the standard iris.
						// Cover only those interior spots so each pattern can add its own shine.
						float glints = min(length(p-vec2(-.71,-.38)),length(p-vec2(.66,-.39)));
						float iris_mask = max(iris,1.-smoothstep(.11,.22,glints));
						vec3 pattern = patterned_eye(p,mix(.78,.99,smoothstep(-.9,.15,p.y)),iris_mask,paint.r);
						// Include antialiased iris edges and the shaded whites below the lid.
						float interior = 1.-smoothstep(.06,.115,paint.g-paint.b);
						detail = mix(detail,pattern,max(interior,max(white,iris)));
					}
					detail = mix(detail,liner_color*(.5+1.8*paint.r),liner);
					paint = mix(lid_skin,detail,coverage*(1.-shut*lid_area));
					float line = (1.-smoothstep(.001,.0025,abs(q.y-closed)))*smoothstep(.038,.045,ex)*(1.-smoothstep(.108,.116,ex));
					paint = mix(paint,liner_color,line*shut);
					float strokes = 0.;
					for (int i=0;i<3;i++) {
						float k = float(i);
						float u = .087+.010*k;
						float root = mix(.752+5.*(u-.067)*(u-.067),.766,min(opening,1.));
						vec2 top = vec2(u,root+opening*(.031-.0015*k*k));
						vec2 bottom = vec2(.075+.008*k,center+opening*(-.024+.001*k+.0018*k*k));
						strokes = max(strokes,stroke(q,top,vec2(.011+.002*k,.016)*lash,.0026));
						strokes = max(strokes,stroke(q,bottom,vec2(.005,-.009)*lash,.0015)*(1.-shut));
					}
					paint = mix(paint,lash_color,strokes*smoothstep(0.,.12,lash));
					c = mix(face,mix(paint,lid.rgb,lid.a),max(edge,strokes*(1.-lid.a)));
				}
				if (shape==21 && (ex_shut!=4 || kept_shut)) eye_lines = edge*eye_wrinkles(q);
			} else {
				c = face;
			}
			if (!custom_brow) {
				// Over the eye, like the drawn brows: a raised or enlarged one reaches up here.
				float brow = smoothstep(.814,.820,e.y)*(1.-smoothstep(.86,.87,e.y))
					*smoothstep(.025,.036,x)*(1.-smoothstep(.116,.128,x))*smoothstep(.05,.075,z);
				c = mix(c,brow_color*(.55+painted),brow*(1.-smoothstep(.50,.72,painted)));
			}
			if ((wrinkle > 0. || scar > 0) && z > .04 && e.y < .89) {
				// On the skin only: below the eye, and below the painted brow and lashes, which are darker than it.
				const vec3 weights = vec3(.3,.55,.15);
				float on_skin = (1.-eye_paint)*smoothstep(.04,.065,z)
					*smoothstep(.58,.80,dot(c,weights)/max(dot(skin,weights),.02));
				vec2 lines = face_wrinkles(e);
				lines.x = max(lines.x,eye_lines);
				lines *= wrinkle*on_skin;
				c *= mix(vec3(1.),vec3(.86,.72,.71),lines.x);
				c *= mix(vec3(1.),vec3(.72,.62,.58),lines.y);
				if ((scar&(rest.x < 0. ? 1 : 2)) != 0) {
					// The line of sight in the rest pose of the head.
					vec3 sight = transpose(mat3(VIEW_MATRIX*MODEL_MATRIX))*(PROJECTION_MATRIX[3][3] == 1. ? vec3(0.,0.,1.) : VIEW);
					if (rigged) sight = transpose(rig_head)*sight;
					float slant = clamp(sign(rest.x)*sight.x/max(sight.z,.3),-1.4,1.4);
					vec2 cut = on_skin*eye_scar(vec3(x,e.y,z),slant);
					c *= mix(vec3(1.),vec3(.86,.72,.73),cut.x);
					c *= mix(vec3(1.),vec3(.72,.65,.60),cut.y);
				}
			}
			vec2 b = vec2(x,e.y)-brow_shift();
			if (custom_brow && z>.05 && b.x<.135 && b.y>(brow_type>=14 ? .750 : (brow_type>=10 ? .765 : .790)) && b.y<(brow_type==11 ? .905 : .890)) {
				float outline;
				float styled = styled_brow(b,rest.x < 0. ? ex_brow_r : ex_brow_l,outline);
				c = mix(c,brow_color*(1.-.6*outline),styled*smoothstep(.05,.075,z));
			}
			if (z>.061) {
				if (ex_mouth>0) c = clean_mouth(c,rest.xy-(female ? vec2(-.002,.6965) : vec2(0.,.699)));
				else if (mouth_shape>0) c = draw_mouth(c,rest.xy);
			}
			float cheeks = max(blush,ex_blush);
			if ((cheeks>0. || sweat>0.) && z>.045) c = draw_marks(c,rest.xy,cheeks);
			if (ex_marks && z>.045) c = draw_expression_marks(c,rest.xy);
			if (has_hair && z<.04 && y>.700) {
				// Follow the ear rim in bind space, tapering to a short sideburn.
				vec2 ear = (vec2(z,y)-vec2(-.022,.755))/vec2(.029,.046);
				ear.x += .16*ear.y;
				float nape = smoothstep(.035,.088,-z);
				float edge = .715 + .044*smoothstep(-.075,.012,z) - .014*nape;
				float coat = smoothstep(edge,edge+.009+.016*nape,y)*smoothstep(.96,1.07,length(ear));
				float temple_z = .008+.015*smoothstep(.758,.804,y);
				coat *= 1.-smoothstep(temple_z,temple_z+.006,z);
				if (own_sideburns) coat *= 1.-smoothstep(-.016,-.012,z)*(1.-smoothstep(.806,.812,y));
				float depth = smoothstep(.765,.819,y+.36*z);
				c = mix(c,hair_tint(y,z)*(.31+.23*shade+.12*depth)*scalp_tone,coat);
			}
			if (beard && z>.061) {
				bool chin = y<.677+.54*x && x<.093;
				bool lip = abs(y-.714+.28*x)<.008 && x<.046;
				if ((style==0 && lip)||(style==1 && chin && x<.034)||(style==2 && (lip||chin))) c=hair*shade;
			}
			// These mouths open too wide to stay inside a painted beard.
			if (ex_mouth>0 && z>.061) c = draw_expression_mouth(c,rest.xy);
		} else if (outfit >= 3) {
			vec3 neck_skin = mix(skin*.88,face_skin(c),smoothstep(.646,.672,y));
			c = mix(inner,neck_skin,smoothstep(.60,.632,y));
		} else if (x>.235 && y>.30 && y<.53) {
			// Keep the fingertips out of the clothing masks and soften baked palm shadows.
			c = body_skin(c);
			float hand = smoothstep(.235,.285,x);
			float shadow = 1.-smoothstep(.34,.84,shade);
			c = mix(c,skin*(.72+.32*shade),hand*shadow*.92);
		} else if (outfit>0 && outfit<3 && ((!limb && y>.24 && y<.637) || y<.135 || (limb && x<.216))) {
			c = cloth*(.58+.48*shade);
			if (y<.135 || (!limb && y<.41)) c*=.49;
			if (abs(y-.409)<.012 && !limb) c=vec3(.36,.20,.13);
			if ((abs(y-.409)<.016 && x<.024 && z>.06)||abs(y-.128)<.006) c=vec3(.94,.71,.37);
		} else if (y>.257 && (x<.17 || y<.36) && shade<.53) {
			c = inner*(.65+shade*1.3);
		} else {
			c = mix(body_skin(c),face_skin(c),smoothstep(.646,.672,y));
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
	if (field_toon) {
		// Keep the painted eyes and mouth clear. A broad cheek shadow replaces
		// the small light patches that the nose and eyelids would cast.
		// The chin of the female base reaches below the painted face: shade it and the neck as
		// skin too, down to the clothes, or the cool armour shadows cut a grey band under the jaw.
		float skin_area = part == 0 ? smoothstep(.60, .637, y) : 0.0;
		if (outfit > 0 && outfit < 3) skin_area *= step(.637, y);
		vec3 n = normalize(NORMAL);
		float facing = dot(n, normalize(vec3(-.4, .7, .6)));
		float rim = abs(dot(n, VIEW));
		float luma = dot(c, vec3(.299, .587, .114));
		float edge = length(vec2(dFdx(luma), dFdy(luma)));
		float width = clamp(fwidth(rim), .08, .18);
		float ink = 1.0 - smoothstep(.19 - width, .19 + width, rim);
		vec3 painted = c;
		float line = ink;
		if (skin_area < 1.0) {
			// Cool cel shadows and dark seams on the shaded side of colour boundaries.
			float light_band = smoothstep(.12, .16, facing);
			vec3 shade = mix(vec3(.64, .67, .79), vec3(1.0), light_band);
			painted = mix(vec3(luma), c, 1.14) * shade;
			painted += vec3(.055, .055, .075) * smoothstep(.81, .85, facing);
			float seam = 0.65 * smoothstep(.10, .30, edge) * (1.0 - smoothstep(.42, .78, luma));
			line = max(ink, seam);
		}
		if (skin_area > 0.0) {
			// The neck takes the same soft warm shadow as the underside of the jaw.
			float shadow = smoothstep(.105, .123, rest.x) + 1.0 - smoothstep(.650, .690, y);
			vec3 warm = c * mix(vec3(1.04, 1.01, .99), vec3(.90, .80, .79), min(shadow, 1.0));
			painted = mix(painted, warm, skin_area);
			// Only the sides of the head are outlined; ink under the jaw reads as a smudge.
			line = mix(line, ink * smoothstep(.09, .14, x) * smoothstep(.672, .70, y), skin_area);
		}
		ink = line;
		painted = mix(painted, painted * .14 + vec3(.012, .008, .021), clamp(ink, 0.0, 1.0));
		painted = clamp(painted, vec3(0.0), vec3(1.0));
		EMISSION = (OUTPUT_IS_SRGB ? painted : pow(painted, vec3(2.2))) * night_tint;
		ALBEDO = vec3(0.0);
	}
}
