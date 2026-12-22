extends RefCounted
## Standing poses of the mini body, offered next to the gestures of the edit screen (mini_editor.gd) and posed by
## mini_combat.gd (animate_gesture). A new entry shows up in the menu by itself.
##
## body: a SwordCombat key (MiniCombat._body); hip and the feet in leg lengths, angles in degrees.
## turn: how far each foot points outwards, degrees.
## hands: palm target from the middle of the shoulders in arm lengths, the way the elbow points, and how far the
##   forearm rolls about its own axis (degrees, mirrored on the left). +Z is forward, -X the character's right.
##   A fourth value bends the wrist until the fingers point that way.
## fists: hands that close.
## face: shader uniforms held for as long as the pose is (mini.gdshader).
const POSES := {
	"greeting": {
		"label": "ポーズ：挨拶",
		"body": {"hip": Vector3(-.03, -.02, 0), "stance": .07, "roll": -3., "tilt": -5., "nod": -3.},
		"turn": {"R": 14., "L": 14.},
		"hands": {
			"R": [Vector3(-1.02, .74, .14), Vector3(-1, -1, 0), -75.],
			"L": [Vector3(.56, -.70, .16), Vector3(1, .1, -.35), 0.],
		},
		"face": {"mouth_shape": 12, "brow_type": 0},
	},
	"confident": {
		"label": "ポーズ：自信",
		"body": {"hip": Vector3(-.07, -.035, 0), "stance": .10, "roll": 2., "tilt": 3., "nod": 2.},
		"turn": {"R": 8., "L": 42.},
		"hands": {
			"R": [Vector3(.16, -.44, .47), Vector3(-1, -.7, .1), 0., Vector3(1, .2, -.35)],
			"L": [Vector3(-.16, -.26, .53), Vector3(1, -.7, .1), 0., Vector3(-1, .1, -.45)],
		},
		"face": {"mouth_shape": 13, "brow_type": 3},
	},
	"shy": {
		"label": "ポーズ：照れ",
		"body": {"hip": Vector3(.02, 0, 0), "stance": -.09, "roll": 2., "tilt": 7., "nod": 5.},
		"turn": {"R": -6., "L": -6.},
		"hands": {
			"R": [Vector3(-.56, .68, -.40), Vector3(-1, .1, .1), 0., Vector3(.7, .8, -.2)],
			"L": [Vector3(.10, -.84, .46), Vector3(1, -.3, -.2), 60.],
		},
		"fists": ["L"],
		"face": {"mouth_shape": 13, "brow_type": 4, "blush": 1., "sweat": 1.},
	},
	"proud": {
		"label": "ポーズ：得意げ",
		"body": {"hip": Vector3(0, -.035, .02), "stance": .16, "pitch": -4., "nod": -1.},
		"turn": {"R": 16., "L": 16.},
		"hands": {
			"R": [Vector3(-.56, -.70, .10), Vector3(-1, .1, -.2), 0.],
			"L": [Vector3(.56, -.70, .10), Vector3(1, .1, -.2), 0.],
		},
		"fists": ["R", "L"],
		"face": {"mouth_shape": 11, "brow_type": 3},
	},
	"ready": {
		"label": "ポーズ：構え",
		"body": {"hip": Vector3(-.04, -.19, 0), "stance": .34, "yaw": -14., "pitch": 7., "look": .8, "tilt": 3.,
			"step": Vector3(0, 0, -.16), "back": Vector3(0, 0, .16)},
		"turn": {"R": 38., "L": 24.},
		"hands": {
			"R": [Vector3(-.66, .10, .52), Vector3(-1, -.9, -.1), -50.],
			"L": [Vector3(.36, -.28, .70), Vector3(1, -.6, 0), 60.],
		},
		"fists": ["R", "L"],
		"face": {"mouth_shape": 7, "brow_type": 3},
	},
}


## Pose id -> menu label.
static func labels() -> Dictionary:
	var out := {}
	for id: String in POSES: out[id] = POSES[id].label
	return out
