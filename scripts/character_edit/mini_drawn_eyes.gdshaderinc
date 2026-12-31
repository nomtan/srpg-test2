// The drawn eye shapes (目の形), shared by the characters (mini.gdshader) and Hades (hades.gdshader).
// Whoever includes this has the colour of the iris in "eye".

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

float eye_fill(float distance_to_edge, float aa) {
	return 1.-smoothstep(-aa,aa,distance_to_edge);
}

// The plain, pupil-less iris of the eerie eye, which the drawn eyes share. p is in iris radii, y up.
vec3 eerie_iris(vec2 p) {
	vec3 fill = eye*mix(.38,1.48,smoothstep(-.55,.82,-p.y));
	return mix(fill,eye*.32,smoothstep(.86,.97,length(p)));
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
