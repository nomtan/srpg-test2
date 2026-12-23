extends RefCounted
## Idle stances of the mini body with a weapon in hand, picked in the edit screen (mini_editor.gd, 待機の構え), saved
## with the character and posed by mini_combat.gd (_weapon_stance). A new entry shows up in the menu by itself.
## Without one the loadout keeps its own stance (SwordGait and the like). Walks, runs and attacks are the loadout's.
##
## The ids are saved in the recipes: rename the labels, not the ids.
## weapon: the loadout it belongs to.
## body: a SwordCombat key (MiniCombat._body); hip and the feet in leg lengths, angles in degrees.
## turn: how far each foot points outwards, degrees.
## hands: at, the palm from its own shoulder in arm lengths (+Z forward, -X the character's right); elbow, the way the
##   elbow points; blade, where the weapon points; optionally roll, the forearm about its own axis (degrees, mirrored on
##   the left), and bend, where the fingers of an empty hand point. shield instead of blade: where its face looks. hip instead of at: the palm on the hip. quiver
##   instead of at: the palm over the quiver's mouth, off its middle by this much.
## The bow is the left hand's; its blade is the upper limb. quiver: it hangs at the right hip while the stance is chosen.
## handle instead of at: the left hand on the handle below the right one. The katana is out of its scabbard while a
## stance is chosen; edge: the way its cutting edge looks.
## shrug: the shoulder carried along with a raised arm, in arm lengths; at is then from where it ends up.
## planted: the staff stands on the ground, however long the arms and legs are; the greatsword is stuck into it.
## breath: seconds per breath.
const WEAPONS := ["sword_only", "sword_shield", "greatsword", "dual_daggers", "staff", "bow", "katana"]
const STANCES := {
	"sword_point": {
		"label": "中腰（剣先を相手に）",
		"weapon": "sword_only",
		"breath": 3.2,
		"body": {"hip": Vector3(0, -.17, 0), "stance": .30, "yaw": -16., "hip_yaw": -12., "pitch": 7., "look": .9,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .24)},
		"turn": {"R": 46., "L": 12.},
		"hands": {
			"R": {"at": Vector3(-.30, -.66, .20), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.10, .34, 1)},
			"L": {"at": Vector3(.40, -.52, .58), "elbow": Vector3(1, -.6, -.2), "roll": 40., "bend": Vector3(.35, -.1, 1)},
		},
	},
	# sword_point with the shield held out in place of the open hand.
	"sword_shield_point": {
		"label": "中腰（剣先を相手に）",
		"weapon": "sword_shield",
		"breath": 3.2,
		"body": {"hip": Vector3(0, -.17, 0), "stance": .30, "yaw": -16., "hip_yaw": -12., "pitch": 7., "look": .9,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .24)},
		"turn": {"R": 46., "L": 12.},
		"hands": {
			"R": {"at": Vector3(-.30, -.66, .20), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.10, .34, 1)},
			"L": {"at": Vector3(.56, -.40, .52), "elbow": Vector3(1, -.6, -.2), "shield": Vector3(.40, 0, 1)},
		},
	},
	"greatsword_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "greatsword",
		"breath": 4.,
		"body": {"hip": Vector3(.03, -.02, 0), "stance": .08, "roll": -2., "nod": -2.},
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": {"at": Vector3(-.62, .04, .34), "elbow": Vector3(-.4, -1, .1), "blade": Vector3(.66, .36, -.74)},
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	"greatsword_planted": {
		"label": "地面に立てる（逆手）",
		"weapon": "greatsword",
		"breath": 4.,
		"planted": true,
		"body": {"hip": Vector3(.03, -.02, 0), "stance": .08, "nod": -2.},
		"turn": {"R": 14., "L": 18.},
		"hands": {
			# The roll turns the whole arm to the handle: left to the wrist alone, it wrings the cuff of a gauntlet.
			"R": {"at": Vector3(-.78, .22, .44), "elbow": Vector3(-.5, -1, -.2), "roll": -70., "blade": Vector3(0, -1, 0)},
			"L": {"hip": true},
		},
	},
	"daggers_guard": {
		"label": "中腰（両手で構える）",
		"weapon": "dual_daggers",
		"breath": 2.6,
		"body": {"hip": Vector3(0, -.19, 0), "stance": .32, "yaw": 14., "pitch": 8., "look": .9,
			"step": Vector3(0, 0, .14), "back": Vector3(0, 0, -.14)},
		"turn": {"R": 20., "L": 40.},
		"hands": {
			"R": {"at": Vector3(.14, -.46, .62), "elbow": Vector3(-1, -.4, 0), "blade": Vector3(-1, -.42, .40)},
			"L": {"at": Vector3(.42, .06, .62), "elbow": Vector3(1, -1, 0), "blade": Vector3(1, -.55, .40)},
		},
	},
	"daggers_hang": {
		"label": "逆手で下げる",
		"weapon": "dual_daggers",
		"breath": 3.6,
		"body": {"hip": Vector3(0, -.01, 0), "stance": .06, "nod": 2.},
		"turn": {"R": 14., "L": 14.},
		"hands": {
			"R": {"at": Vector3(-.34, -.88, .12), "elbow": Vector3(-1, 0, -.5), "blade": Vector3(0, 0, -1)},
			"L": {"at": Vector3(.34, -.88, .12), "elbow": Vector3(1, 0, -.5), "blade": Vector3(0, 0, -1)},
		},
	},
	"staff_planted": {
		"label": "地面に立てる",
		"weapon": "staff",
		"breath": 4.,
		"planted": true,
		"body": {"hip": Vector3(.03, -.01, 0), "stance": .05},
		"turn": {"R": 12., "L": 16.},
		"hands": {
			"R": {"at": Vector3(-.62, -.30, .36), "elbow": Vector3(-.5, -1, -.3), "blade": Vector3(0, 1, 0)},
			"L": {"hip": true},
		},
	},
	"staff_point": {
		"label": "片手で先を敵に向ける",
		"weapon": "staff",
		"breath": 3.2,
		"body": {"hip": Vector3(0, -.14, 0), "stance": .26, "yaw": -14., "hip_yaw": -10., "pitch": 5., "look": .9,
			"step": Vector3(0, 0, -.22), "back": Vector3(0, 0, .22)},
		"turn": {"R": 44., "L": 12.},
		"hands": {
			"R": {"at": Vector3(-.34, -.62, .28), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.08, .42, 1)},
			"L": {"at": Vector3(.40, -.54, .56), "elbow": Vector3(1, -.6, -.2), "roll": 40., "bend": Vector3(.35, -.1, 1)},
		},
	},
	"bow_watch": {
		"label": "弓を前に構えて警戒",
		"weapon": "bow",
		"breath": 3.2,
		"quiver": true,
		"body": {"hip": Vector3(.02, -.08, 0), "stance": .24, "yaw": 5., "hip_yaw": -8., "pitch": 4., "look": 1., "nod": 1.,
			"step": Vector3(0, 0, -.16), "back": Vector3(0, 0, .16)},
		"turn": {"R": 50., "L": -10.},
		"hands": {
			"R": {"at": Vector3(-.26, -.30, .50), "elbow": Vector3(-1, -.75, -.3), "roll": 25., "bend": Vector3(.9, -.12, .5)},
			"L": {"at": Vector3(.34, -.74, .54), "elbow": Vector3(1, 0, -.5), "blade": Vector3(.86, .44, -.16)},
		},
	},
	"bow_quiver": {
		"label": "弓を縦に構えて矢筒に手をかける",
		"weapon": "bow",
		"breath": 3.8,
		"quiver": true,
		"body": {"hip": Vector3(0, -.015, 0), "stance": .07, "yaw": 4., "look": 1.},
		"turn": {"R": 12., "L": 32.},
		"hands": {
			"R": {"quiver": Vector3(-.004, .056, .010), "elbow": Vector3(-1, -.1, -.35), "bend": Vector3(.42, -1, -.12)},
			"L": {"at": Vector3(.80, -.24, .48), "elbow": Vector3(.6, -1, -.2), "blade": Vector3(.09, 1, -.03)},
		},
	},
	"katana_chudan": {
		"label": "中段の構え（正眼）",
		"weapon": "katana",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.08, 0), "stance": .22, "yaw": 4., "pitch": 3., "look": 1.,
			"step": Vector3(0, 0, .06), "back": Vector3(0, 0, -.06)},
		"turn": {"R": 20., "L": 34.},
		"hands": {
			"R": {"at": Vector3(.42, -.60, .58), "elbow": Vector3(-1, -.6, -.1), "blade": Vector3(.25, .58, .77), "edge": Vector3(.1, -1, .6)},
			"L": {"handle": true, "elbow": Vector3(1, -.7, -.2)},
		},
	},
	"katana_jodan": {
		"label": "上段の構え（火の構え）",
		"weapon": "katana",
		"breath": 3.,
		"body": {"hip": Vector3(0, -.08, 0), "stance": .32, "yaw": -54., "hip_yaw": -4., "pitch": 3., "look": 1., "nod": -7., "tilt": -7.,
			"step": Vector3(0, 0, -.16), "back": Vector3(0, 0, .16)},
		"turn": {"R": 52., "L": -12.},
		"hands": {
			"R": {"at": Vector3(-.40, .66, .66), "shrug": Vector3(-.04, .12, .10), "elbow": Vector3(-1, -.5, -.1), "blade": Vector3(.80, .54, .25), "edge": Vector3(-.5, .8, -.15)},
			"L": {"handle": true, "shrug": Vector3(-.05, .10, .05), "elbow": Vector3(.1, -1, .3)},
		},
	},
}


## The ids as the recipes save them, "" (the loadout's own stance) first.
static func ids() -> Array:
	return [""] + STANCES.keys()


## The stances of a loadout.
static func of(weapon: String) -> Array:
	return STANCES.keys().filter(func(id: String) -> bool: return STANCES[id].weapon == weapon)
