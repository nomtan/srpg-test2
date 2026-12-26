extends RefCounted
## Sitting poses of the mini body, offered next to the gestures of the edit screen (mini_editor.gd) and posed by
## mini_combat.gd (_animate_sit). A new entry shows up in the menu by itself.
##
## The character sits on the ground (y = 0). +Z is forward, -X the character's right. Lengths are metres on the unscaled
## body: along the ground they grow with the legs, heights do not.
## seat: the middle of the hips, y their height. body: a SwordCombat key (MiniCombat._body), degrees.
## recline: how far the pelvis rolls back, degrees.
## legs: per side the ankle, the way the knee points, the way the toes point and the way the instep faces.
##   A fifth value kneels on that knee, the shin lying that way: only the height of the ankle is read then.
## hands: "on" is what "at" is measured from: "thigh" (a point "along" it, 0 hip to 1 knee; "leg" picks the other side's),
##   "lap" (the middle of the hips) or "ground" (below the shoulder; the chest leans over until the palm gets there).
##   Then the way the elbow, the fingers and the palm point.
## lean: the chest leans forwards (1) or backwards (-1) for that instead of sideways. shrug: raises the shoulders.
## face: shader uniforms held for as long as the pose is (mini.gdshader).
const POSES := {
	"sit_cross": {
		"label": "座る：あぐら",
		"seat": Vector3(0, .085, -.05), "recline": 6.,
		"body": {"pitch": 3., "nod": 2.},
		"legs": {
			"R": [Vector3(0, .052, 0), Vector3(-.5, 0, 1), Vector3(.80, .10, .58), Vector3(-.50, .85, .70), Vector3(1, 0, .2)],
			"L": [Vector3(0, .040, 0), Vector3(.62, 0, 1), Vector3(-.94, 0, .35), Vector3(.35, .5, .94), Vector3(-1, 0, -.35)],
		},
		"hands": {
			"R": {"on": "thigh", "along": .6, "at": Vector3(.045, .062, .02), "elbow": Vector3(-1, -.1, -.3), "fingers": Vector3(.35, -.6, 1), "palm": Vector3(0, -1, -.3)},
			"L": {"on": "thigh", "along": .6, "at": Vector3(-.045, .062, .02), "elbow": Vector3(1, -.1, -.3), "fingers": Vector3(-.35, -.6, 1), "palm": Vector3(0, -1, -.3)},
		},
	},
	"sit_seiza": {
		"label": "座る：正座",
		"seat": Vector3(0, .128, -.06), "recline": 0.,
		"body": {"pitch": 1., "nod": 1.},
		"legs": {
			"R": [Vector3(0, .040, 0), Vector3(0, -.3, 1), Vector3(.15, 0, -1), Vector3(0, -1, 0), Vector3.FORWARD],
			"L": [Vector3(0, .040, 0), Vector3(0, -.3, 1), Vector3(-.15, 0, -1), Vector3(0, -1, 0), Vector3.FORWARD],
		},
		"hands": {
			"R": {"on": "thigh", "along": .85, "at": Vector3(.012, .066, .01), "elbow": Vector3(-1, .1, -.2), "fingers": Vector3(.35, -.35, 1), "palm": Vector3(0, -1, -.2)},
			"L": {"on": "thigh", "along": .85, "at": Vector3(-.012, .066, .01), "elbow": Vector3(1, .1, -.2), "fingers": Vector3(-.35, -.35, 1), "palm": Vector3(0, -1, -.2)},
		},
	},
	"sit_squat": {
		"label": "座る：しゃがみ",
		"seat": Vector3(0, .125, -.06), "recline": -8.,
		"body": {"pitch": 16., "nod": -10.},
		"legs": {
			"R": [Vector3(-.115, .054, .03), Vector3(-.45, .8, 1), Vector3(-.4, 0, 1), Vector3.UP],
			"L": [Vector3(.115, .054, .03), Vector3(.45, .8, 1), Vector3(.4, 0, 1), Vector3.UP],
		},
		"hands": {
			"R": {"on": "thigh", "along": 1., "at": Vector3(.095, .015, .06), "elbow": Vector3(-1, .1, 0), "fingers": Vector3(.45, -1, .35), "palm": Vector3(.3, -.3, -1)},
			"L": {"on": "thigh", "along": 1., "at": Vector3(-.095, .015, .06), "elbow": Vector3(1, .1, 0), "fingers": Vector3(-.45, -1, .35), "palm": Vector3(-.3, -.3, -1)},
		},
	},
	"sit_side": {
		"label": "座る：横座り",
		"seat": Vector3(-.03, .080, -.05), "recline": 6.,
		"body": {"roll": 7., "pitch": -3., "nod": 3., "tilt": -5.},
		"legs": {
			"R": [Vector3(.075, .042, .115), Vector3(-.7, .1, 1), Vector3(1, -.05, .25), Vector3(-.1, .45, 1)],
			"L": [Vector3(.215, .042, .05), Vector3(.5, .45, 1), Vector3(1, -.05, .15), Vector3(-.1, .45, 1)],
		},
		"hands": {
			"R": {"on": "ground", "at": Vector3(-.07, .036, -.02), "elbow": Vector3(-.3, 0, -1), "fingers": Vector3(-1, -.05, .35), "palm": Vector3.DOWN},
			"L": {"on": "thigh", "along": .55, "at": Vector3(-.01, .058, .0), "elbow": Vector3(1, -.2, -.4), "fingers": Vector3(-.5, -.35, 1), "palm": Vector3(0, -1, -.2)},
		},
	},
	"sit_knee_up": {
		"label": "座る：片膝立て",
		"seat": Vector3(0, .080, -.06), "recline": 10.,
		"body": {"roll": -7., "pitch": -5., "nod": 5., "tilt": 5.},
		"legs": {
			"R": [Vector3(-.13, .054, .07), Vector3(-.25, 1, .5), Vector3(-.35, 0, 1), Vector3.UP],
			"L": [Vector3(.02, .045, .175), Vector3(.8, .7, .3), Vector3(-.15, 1, .35), Vector3(0, .35, -1)],
		},
		"hands": {
			"R": {"on": "thigh", "along": 1., "at": Vector3(.055, .02, .055), "elbow": Vector3(-1, .3, 0), "fingers": Vector3(.35, -1, .3), "palm": Vector3(.2, -.3, -1)},
			"L": {"on": "ground", "at": Vector3(.07, .036, -.05), "elbow": Vector3(.3, 0, -1), "fingers": Vector3(1, -.05, .2), "palm": Vector3.DOWN},
		},
	},
	"sit_long": {
		"label": "座る：長座",
		"seat": Vector3(0, .080, -.09), "recline": 10., "lean": -1., "shrug": -.02,
		"body": {"pitch": -8., "nod": 8.},
		"legs": {
			"R": [Vector3(-.090, .042, .190), Vector3(-.15, 1, .1), Vector3(-.2, 1, .25), Vector3(0, .25, -1)],
			"L": [Vector3(.090, .042, .190), Vector3(.15, 1, .1), Vector3(.2, 1, .25), Vector3(0, .25, -1)],
		},
		"hands": {
			"R": {"on": "ground", "at": Vector3(-.06, .038, -.03), "elbow": Vector3(-.3, 0, -1), "fingers": Vector3(-1, -.05, .3), "palm": Vector3.DOWN},
			"L": {"on": "ground", "at": Vector3(.06, .038, -.03), "elbow": Vector3(.3, 0, -1), "fingers": Vector3(1, -.05, .3), "palm": Vector3.DOWN},
		},
	},
	"sit_w": {
		"label": "座る：ぺたん座り",
		"seat": Vector3(0, .088, -.06), "recline": 0.,
		"body": {"pitch": 5., "nod": 0.},
		"legs": {
			"R": [Vector3(0, .042, 0), Vector3(.05, 0, 1), Vector3(-1, 0, -.1), Vector3(0, -.4, 1), Vector3(-1, 0, -.45)],
			"L": [Vector3(0, .042, 0), Vector3(-.05, 0, 1), Vector3(1, 0, -.1), Vector3(0, -.4, 1), Vector3(1, 0, -.45)],
		},
		"hands": {
			"R": {"on": "thigh", "along": .75, "at": Vector3(.035, .062, .01), "elbow": Vector3(-1, .1, -.2), "fingers": Vector3(.2, -.6, 1), "palm": Vector3(0, -1, -.2)},
			"L": {"on": "thigh", "along": .75, "at": Vector3(-.035, .062, .01), "elbow": Vector3(1, .1, -.2), "fingers": Vector3(-.2, -.6, 1), "palm": Vector3(0, -1, -.2)},
		},
	},
	"despair": {
		"label": "膝をつく：絶望",
		"seat": Vector3(0, .172, -.16), "recline": -30., "lean": 1.,
		"body": {"pitch": 48., "nod": -22.},
		"legs": {
			"R": [Vector3(0, .040, 0), Vector3(-.15, 0, 1), Vector3(.1, 0, -1), Vector3(0, -1, 0), Vector3.FORWARD],
			"L": [Vector3(0, .040, 0), Vector3(.15, 0, 1), Vector3(-.1, 0, -1), Vector3(0, -1, 0), Vector3.FORWARD],
		},
		"hands": {
			"R": {"on": "ground", "at": Vector3(-.04, .036, .03), "elbow": Vector3(-1, 0, -.4), "fingers": Vector3(-.25, -.1, 1), "palm": Vector3.DOWN},
			"L": {"on": "ground", "at": Vector3(.04, .036, .03), "elbow": Vector3(1, 0, -.4), "fingers": Vector3(.25, -.1, 1), "palm": Vector3.DOWN},
		},
		"face": {"brow_type": 4},
	},
	"sit_zen": {
		"label": "座る：座禅",
		"seat": Vector3(0, .085, -.05), "recline": 0.,
		"body": {"pitch": 0., "nod": 1.},
		"legs": {
			"R": [Vector3(0, .052, 0), Vector3(-.68, 0, 1), Vector3(.77, .10, .62), Vector3(-.52, .85, .68), Vector3(1, 0, .25)],
			"L": [Vector3(0, .040, 0), Vector3(.8, 0, 1), Vector3(-.90, 0, .44), Vector3(.44, .5, .90), Vector3(-1, 0, -.25)],
		},
		"hands": {
			"R": {"on": "lap", "at": Vector3(-.018, .050, .125), "elbow": Vector3(-1, -.1, -.2), "fingers": Vector3(1, -.05, .15), "palm": Vector3(0, 1, -.3)},
			"L": {"on": "lap", "at": Vector3(.018, .068, .130), "elbow": Vector3(1, -.1, -.2), "fingers": Vector3(-1, -.05, .15), "palm": Vector3(0, 1, -.3)},
		},
	},
	"sit_half_kneel": {
		"label": "座る：跪坐（片膝をつく）",
		"seat": Vector3(0, .165, -.05), "recline": 0.,
		"body": {"pitch": 5., "nod": 0.},
		"legs": {
			"R": [Vector3(-.105, .054, .11), Vector3(-.2, .7, 1), Vector3(-.25, 0, 1), Vector3.UP],
			"L": [Vector3(0, .045, 0), Vector3(.2, 0, 1), Vector3(0, -.6, -1), Vector3(0, -1, .6), Vector3(.1, 0, -1)],
		},
		"hands": {
			"R": {"on": "thigh", "along": 1., "at": Vector3(.05, .045, .02), "elbow": Vector3(-1, .2, 0), "fingers": Vector3(.6, -.8, .4), "palm": Vector3(.2, -.6, -1)},
			"L": {"on": "thigh", "along": .6, "at": Vector3(-.005, .062, .02), "elbow": Vector3(1, .1, -.4), "fingers": Vector3(-.3, -.8, 1), "palm": Vector3(0, -1, -.4)},
		},
	},
}


## Pose id -> menu label.
static func labels() -> Dictionary:
	var out := {}
	for id: String in POSES: out[id] = POSES[id].label
	return out
