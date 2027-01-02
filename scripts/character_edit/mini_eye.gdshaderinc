// The eyes of the human mini (目の形, 瞳の種類), for its own head (mini.gdshader) and those of the tall humans (orc_body.gdshader).
// Whoever includes this has the uniforms: skin, eye, liner_color, lash_color, shape, eye_type, iris_size, lash, eyes, drawn_eyes, and
// ex_lid, ex_shut, ex_eye and ex_iris of an expression.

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

#include "mini_drawn_eyes.gdshaderinc"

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

// The small iris of shape 18, half under the lid: a ring, a pupil and two glints.
vec3 small_iris(vec2 p) {
	float r = length(p);
	float aa = max(.04,fwidth(r)*.6);
	float dark = max(smoothstep(.70-aa,.70+aa,r),1.-smoothstep(.44-aa,.44+aa,r));
	float glint = max(1.-smoothstep(.17-aa,.17+aa,length(p-vec2(-.40,-.18))),1.-smoothstep(.12-aa,.12+aa,length(p-vec2(.36,-.42))));
	return mix(mix(eye*1.3,eye*.20,dark),vec3(1.),glint);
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

// A whole eye over the face, at q in the metres of the human mini's head, x away from the nose. opening: 1 as drawn. edge: how far
// the patch of skin round it covers the face.
vec3 human_eye(vec3 face, vec2 q, float opening, float gaze, bool kept_shut, float edge) {
	float ex = q.x;
	float local = ex-.067;
	vec3 c;
	float shut = 1.-smoothstep(.02,.24,opening);
	float closed = .752+5.*local*local;
	float center = mix(closed,.766,min(opening,1.));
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
	return c;
}
