shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D atlas : filter_linear_mipmap;
uniform sampler2D eyes : filter_linear_mipmap, repeat_disable;
uniform int part; // body, hair, scarf
uniform bool female;
uniform float build = 1.0;
uniform float arms = 1.0;
uniform float legs = 1.0;
uniform float phase;
uniform float pace;
uniform vec3 skin;
uniform vec3 eye;
uniform vec3 brow_color;
uniform vec3 liner_color;
uniform vec3 lash_color;
uniform vec3 hair;
uniform vec3 tips;
uniform vec3 under;
uniform bool two_tone;
uniform vec3 inner;
uniform vec3 cloth;
uniform int shape;
uniform float lash;
uniform float eye_size = .4;
uniform float blink;
uniform bool beard;
uniform int style;
uniform bool gradient_on;
uniform int outfit;
varying vec3 rest;

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

void vertex() {
	vec3 p = VERTEX;
	rest = p;
	if (part == 1) {
		p = p*1.08+vec3(0.,.695,.003);
		// Push inner locks over the nape, tapering toward the crown.
		float nape = smoothstep(.005,.052,-p.z)*(1.-smoothstep(.755,.866,p.y));
		p.z -= nape*mix(.058,.012,smoothstep(.075,.155,-p.z));
		rest = p;
	}
	float side = sign(p.x);
	float x = abs(p.x);
	float y = p.y;
	float sprint = step(2.5,pace);
	float speed = step(1.5,pace)+.12*sprint;
	float active_mix = min(1.,pace);
	float wave = sin(phase)*side;
	float lift = max(0.,cos(phase)*side);
	float arm = (1.-smoothstep(.61,.657,y))*smoothstep(.31,.35,y)
		*smoothstep(.098,.145,x + (y-.55)*.52);
	float leg = (1.-smoothstep(.275,.374,y))*smoothstep(.0,.006+.042*smoothstep(.225,.33,y),x);
	float torso = 1.-smoothstep(.60,.68,y);
	float wide = (build-1.)*torso;
	p.x += wide*side*min(x,.116);
	p.z *= 1.+wide;
	vec3 n = NORMAL;
	if (part==0 && arm>0.) {
		// Scale perpendicular to the forearm through the palm.
		vec2 across = vec2(.70710678*side,.70710678);
		float thickness = wide*smoothstep(.15,.25,x);
		p.xy += across*thickness*dot(across,vec2(rest.x-side*.30,y-.416));
		n.xy -= across*dot(across,n.xy)*thickness/(1.+thickness);
		n.z /= 1.+wide;
		vec3 shoulder = vec3(side*.111*build,.60,.012);
		vec3 a = (p-shoulder)*arms;
		float drop = -.61*side*active_mix;
		a.xy = turn(drop)*a.xy;
		vec3 an = n;
		an.xy = turn(drop)*an.xy;
		float elbow = smoothstep(.105,.194,-a.y/arms);
		mat2 bend = turn(-active_mix*elbow*(.28+.91*speed-.12*wave));
		a.y += .151*arms;
		a.yz = bend*a.yz;
		a.y -= .151*arms;
		an.yz = bend*an.yz;
		mat2 swing = turn(active_mix*(wave*(.34+.39*speed)+.14+.35*speed));
		a.yz = swing*a.yz;
		an.yz = swing*an.yz;
		p = mix(p,shoulder+a,arm);
		n = mix(n,an,arm);
	}
	float extra = (legs-1.)*.33;
	p.y += extra;
	if (leg>0.) {
		vec3 hip = vec3(p.x,.33*legs,.02);
		vec3 b = vec3(0.,(y-.33)*legs,p.z-hip.z);
		float knee = 1.-smoothstep(.124,.217,y);
		// Heel rises early in recovery, then the knee extends for contact.
		float recovery = max(0.,cos(phase+.46)*side);
		float flex = active_mix*(.10+recovery*(.72+.93*speed)+.23*speed);
		float thigh = active_mix*(wave*(.32+.38*speed)+.05+lift*(.32+.31*speed)+.14*speed);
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
		p = mix(p,hip+b,leg);
		n.yz = mix(n.yz,stride*fold*ankle*n.yz,leg);
	}
	mat2 lean = turn((.19*min(speed,1.)+.20*sprint)*smoothstep(.32,.55,y));
	p.y -= .33+extra;
	p.yz = lean*p.yz;
	p.yz += vec2(-.014,.036)*sprint*smoothstep(.085,.33,y);
	// Twice per stride, lowest when the supporting foot passes under the hip.
	float bounce = pace<1.5 ? .008 : -.014-.010*speed;
	p.y += .33+extra+active_mix*legs*(-.008-.004*speed+bounce*cos(phase*2.));
	n.yz = lean*n.yz;
	VERTEX = p;
	NORMAL = normalize(n);
}

float stroke(vec2 p, vec2 start, vec2 d, float width) {
	float t = clamp(dot(p-start,d)/max(dot(d,d),.000001),0.,1.);
	float dist = length(p-start-t*d);
	return 1.-smoothstep(-.00045,.00045,dist-width*(1.-t));
}

void fragment() {
	vec3 c = texture(atlas,UV).rgb;
	float x = abs(rest.x);
	float y = rest.y;
	float z = rest.z;
	if (part == 1) {
		float t = gradient_on ? 1.-smoothstep(.69,.93,y) : 0.;
		vec3 base = two_tone ? mix(under,hair,smoothstep(.71,.765,y+z*.32)) : hair;
		c = mix(base,tips,t)*(.25+.95*c.g);
	} else if (part == 2) {
		c = cloth;
	} else {
		bool limb = x>.135+(.51-y)*.53 && y>.365 && y<.61;
		float shade = dot(c,vec3(.3,.55,.15));
		if (y>.672) {
			// Orthographic crop of the female base, including its painted lashes.
			vec2 e = vec2(rest.x,y-(female ? 0. : .004));
			vec3 face = c*skin/vec3(1.,.79,.66);
			if (z>.058 && x<.128 && e.y>.709 && e.y<.816) {
				float edge = smoothstep(.0,.016,min(.128-x,min(e.y-.709,.816-e.y)))
					*smoothstep(.006,.038,x);
				float local = x-.067;
				if (shape==1) e.y=.767+(e.y-.767)*.89;
				if (shape==2) e.y-=local*.22;
				// Mirror one contour and keep lashes in the same coordinates as the lids.
				float opening = (1.-blink)*(eye_size<.4 ? eye_size/.4 : 1.+.45*(eye_size-.4));
				float shut = 1.-smoothstep(.02,.24,opening);
				float closed = .752+5.*local*local;
				float center = mix(closed,.766,min(opening,1.));
				vec2 q = vec2(x,e.y);
				float sample_y = .766+(q.y-center)/max(.01,opening);
				vec3 paint = texture(eyes,vec2(.5-x/.256,(.816-clamp(sample_y,.730,.805))/.096)).rgb;
				float visible_eye = smoothstep(.730,.741,sample_y)*(1.-smoothstep(.799,.805,sample_y));
				// Separate the dark warm lid, cool iris and neutral whites before tinting.
				float liner = (1.-smoothstep(.43,.68,paint.r))*smoothstep(.015,.105,paint.r-paint.b);
				float iris = (1.-smoothstep(.67,.84,paint.r))*(1.-smoothstep(.0,.07,paint.r-paint.b));
				float white = smoothstep(.58,.74,paint.r)*(1.-smoothstep(.07,.115,paint.g-paint.b))
					*(1.-smoothstep(.16,.25,paint.r-paint.b));
				float coverage = visible_eye*smoothstep(0.,.08,opening);
				float lid_area = smoothstep(.030,.050,x)*(1.-smoothstep(.102,.123,x))
					*smoothstep(.722,.744,q.y)*(1.-smoothstep(.792,.808,q.y));
				vec3 lid_skin = skin;
				vec3 soft_normal = normalize(mat3(VIEW_MATRIX*MODEL_MATRIX)*vec3(rest.x,-.023,.18));
				NORMAL = normalize(mix(NORMAL,soft_normal,mix(.65,1.,shut)*lid_area));
				vec3 detail = mix(lid_skin,vec3(paint.r),white);
				detail = mix(detail,paint*eye/vec3(.549,.533,.580),iris);
				detail = mix(detail,liner_color*(.5+1.8*paint.r),liner);
				paint = mix(lid_skin,detail,coverage*(1.-shut*lid_area));
				float line = (1.-smoothstep(.001,.0025,abs(q.y-closed)))*smoothstep(.038,.045,x)*(1.-smoothstep(.108,.116,x));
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
				c = mix(face,paint,max(edge,strokes));
			} else {
				float brow = smoothstep(.814,.820,e.y)*(1.-smoothstep(.86,.87,e.y))
					*smoothstep(.025,.036,x)*(1.-smoothstep(.116,.128,x))*smoothstep(.05,.075,z);
				c = mix(face,brow_color*(.55+c.g),brow*(1.-smoothstep(.50,.72,c.g)));
			}
			if (beard && z>.061) {
				bool chin = y<.677+.54*x && x<.093;
				bool lip = abs(y-.714+.28*x)<.008 && x<.046;
				if ((style==0 && lip)||(style==1 && chin && x<.034)||(style==2 && (lip||chin))) c=hair*shade;
			}
		} else if (outfit>0 && ((!limb && y>.24 && y<.637) || y<.135 || (limb && x<.216))) {
			c = cloth*(.58+.48*shade);
			if (y<.135 || (!limb && y<.41)) c*=.49;
			if (abs(y-.409)<.012 && !limb) c=vec3(.36,.20,.13);
			if ((abs(y-.409)<.016 && x<.024 && z>.06)||abs(y-.128)<.006) c=vec3(.94,.71,.37);
		} else if (y>.257 && (x<.17 || y<.36) && shade<.53) {
			c = inner*(.65+shade*1.3);
		} else {
			c *= skin/vec3(1.,.79,.66);
		}
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.)),vec3(2.2));
}
