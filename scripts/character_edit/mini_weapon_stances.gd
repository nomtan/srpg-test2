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
##   the left), and bend, where the fingers of an empty hand point. shield instead of blade: where its face looks. hip instead of at: the palm on the hip.
## The bow is the left hand's; its blade is the upper limb.
## handle instead of at: the left hand on the handle below the right one (katana, greatsword and axe). The katana is out of its scabbard while a
## stance is chosen; edge: the way its cutting edge looks.
## clear: with both hands on the handle, how far off the ground the tip stays, metres.
## shrug: the shoulder carried along with a raised arm, in arm lengths; at is then from where it ends up.
## tall: what of the hand is otherwise on a tall human, whose long forearms show how far the wrist bends.
## planted: the staff, the spear or the axe stands on the ground, however long the arms and legs are; the swords are stuck into it.
## round: the shoulders turned with the arms (mini.gdshader, rig_round), for an arm drawn far across the chest. Only for
##   poses that keep the upper arms well under half a turn from where they rest.
## slide: how far the staff or the spear is pushed through the hand toward its head.
## apart: with handle, how far below the right hand the left one is (else SwordCombat.GS_HAND_SPACING).
## shaft: the left hand on the spear or the axe, this far ahead of the right one.
## faces: where the palm of an empty hand looks, its fingers along the forearm or as "fingers" says; open: not a fist.
## mirrors: turned to the left, the stance is its own mirror image, the right hand and foot leading (instead of LEFT).
## aside: turned aside as it is written (LEFT, RIGHT), not by TURN.
## down: the way the rifle's trigger looks (else the ground); by_wood: the right hand round its wood, not on its grip; elbow_l:
##   the left hand under the wood, its elbow that way.
## shouldered: the rifle lies on the shoulder of a body that says where that is (MiniCombat._shoulder_rifle).
## breath: seconds per breath.
##
## Every stance also comes with the body turned aside (FACINGS), saved with the character: the whole of it is turned by
## TURN degrees and the eyes go back to the foe. That holds for a weapon that is not pointed at anybody. Turned to the
## left, one that is would point past the foe on the far side: LEFT has those stances over again.
const TURN := 30.
const FACINGS := {
	"left": {"label": "左半身", "turn": TURN},
	"front": {"label": "正面", "turn": 0.},
	"right": {"label": "右半身", "turn": -TURN},
}
const WEAPONS := ["sword_only", "sword_shield", "greatsword", "dual_daggers", "staff", "bow", "katana", "spear", "fists", "greataxe", "rifle"]
# Stances of before that are the loadout's own now; recipes may still name them (CharacterStore.read).
const RETIRED := ["sword_point", "sword_shield_point", "staff_point"]
# The greatsword's, the one-handed sword's and the katana's alike: on the shoulder, and stuck into the ground.
const CARRY_BODY := {"hip": Vector3(.03, -.02, 0), "stance": .08, "roll": -2., "nod": -2.}
const CARRY_HAND := {"at": Vector3(-.62, .04, .34), "elbow": Vector3(-.4, -1, .1), "blade": Vector3(.66, .36, -.74)}
const PLANT_BODY := {"hip": Vector3(.03, -.02, 0), "stance": .08, "nod": -2.}
# The roll turns the whole arm to the handle: left to the wrist alone, it wrings the cuff of a gauntlet.
const PLANT_HAND := {"at": Vector3(-.78, .22, .44), "elbow": Vector3(-.5, -1, -.2), "roll": -70., "blade": Vector3(0, -1, 0)}
# 脇構え, the greatsword's and the axe's alike: the left foot leading, both hands low before the right hip, the weapon
# trailing behind on the right.
const WAKI_BODY := {"hip": Vector3(0, -.17, 0), "stance": .32, "yaw": -18., "hip_yaw": -12., "pitch": 6., "look": 1.,
	"step": Vector3(0, 0, -.26), "back": Vector3(0, 0, .26)}
# The right elbow is drawn back and the forearm points ahead under the handle, palm up, its fingers closing around the front.
# With an edge the forearm takes the whole turn to the handle (MiniCombat._close_hands); left to the wrist, it is wrung.
# The left elbow keeps that turn well short of half a circle, where it would go the other way round (broad shoulders).
const WAKI_HANDS := {
	"R": {"at": Vector3(-.10, -.52, .62), "elbow": Vector3(-.4, -1, -.6), "blade": Vector3(-.85, -.28, -.45), "edge": Vector3(0, -1, .3), "clear": .03},
	"L": {"handle": true, "elbow": Vector3(1, 0, .4), "apart": .115},
}
# The axe's bit reaches further down than its tip. The hands are far apart on its long handle: the right one toward the
# head (slide), the left one toward the foot.
const WAKI_AXE_HANDS := {
	"R": {"at": Vector3(-.18, -.72, .50), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(-.74, -.30, -.60), "clear": .22, "slide": -.08},
	"L": {"handle": true, "elbow": Vector3(1, -.4, -.3), "apart": .28},
}
const SHIELD_DOWN := {"at": Vector3(.44, -.70, .26), "elbow": Vector3(1, -.3, -.5), "shield": Vector3(.9, 0, .7)}
# The one-handed sword's own: a half crouch, the point at the foe.
const POINT_BODY := {"hip": Vector3(0, -.17, 0), "stance": .30, "yaw": -16., "hip_yaw": -12., "pitch": 7., "look": .9,
	"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .24)}
const POINT_HAND := {"at": Vector3(-.30, -.66, .20), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.10, .34, 1)}
# The same turned to the left (LEFT): the legs the other way round, the right foot leading.
const LEFT_POINT_BODY := {"hip": Vector3(0, -.17, 0), "stance": .30, "yaw": -8., "hip_yaw": 12., "pitch": 7., "look": 1.,
	"step": Vector3(0, 0, .24), "back": Vector3(0, 0, -.24)}
const LEFT_POINT_HAND := {"at": Vector3(-.42, -.58, .26), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(-.40, .36, .92)}
const LEFT_WAKI_BODY := {"hip": Vector3(0, -.17, 0), "stance": .32, "yaw": -30., "hip_yaw": 12., "pitch": 6., "look": 1.,
	"step": Vector3(0, 0, .26), "back": Vector3(0, 0, -.26)}
const LEFT_TURN := {"R": 12., "L": 46.}
const LEFT_FREE_HAND := {"at": Vector3(.44, -.60, .44), "elbow": Vector3(1, -.6, -.2), "roll": 40., "bend": Vector3(.2, -.1, 1)}
# How far the spear is pushed through the rear hand in its own stance and the thrusts out of it (mini_spear.gd).
const SPEAR_SLIDE := .22
# That stance, the axe's too.
const SPEAR_BODY := {"hip": Vector3(0, -.17, 0), "stance": .32, "yaw": -20., "hip_yaw": -12., "pitch": 6., "look": .9,
	"step": Vector3(0, 0, -.26), "back": Vector3(0, 0, .26)}
const SPEAR_TURN := {"R": 46., "L": 12.}
const SPEAR_HAND := {"at": Vector3(-.22, -.68, .12), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.40, .27, .87), "slide": SPEAR_SLIDE}
# Well ahead of the body, the arm nearly straight.
const SPEAR_FORE_HAND := {"shaft": .34, "elbow": Vector3(1, -.8, -.1)}
# The spear's two stances with the body turned to the right, and in the mirror to the left. To the front (STANDARD.spear,
# spear_low) the chest looks further ahead, the hands as far apart.
const SPEAR_ASIDE := {
	"weapon": "spear",
	"breath": 3.2,
	"mirrors": true,
	"aside": true,
	"body": SPEAR_BODY,
	"turn": SPEAR_TURN,
	"hands": {"R": SPEAR_HAND, "L": SPEAR_FORE_HAND},
}
const SPEAR_LOW_ASIDE := {
	"weapon": "spear",
	"breath": 3.,
	"mirrors": true,
	"aside": true,
	"body": {"hip": Vector3(0, -.34, 0), "stance": .44, "yaw": -18., "hip_yaw": -12., "pitch": 14., "look": .9, "nod": -4.,
		"step": Vector3(0, 0, -.28), "back": Vector3(0, 0, .28)},
	"turn": {"R": 48., "L": 16.},
	"hands": {
		"R": {"at": Vector3(-.31, -.66, -.16), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.38, -.04, .92)},
		"L": {"shaft": .35, "elbow": Vector3(1, -.4, -.2)},
	},
}
# The axe held as the spear, its hands further apart.
const AXE_FORE_HAND := {"shaft": .54, "elbow": SPEAR_FORE_HAND.elbow}
# That stance with the body turned to the right, and in the mirror to the left: the shaft passes the side of the body.
const AXE_FRONT_ASIDE := {
	"weapon": "greataxe",
	"breath": 3.2,
	"mirrors": true,
	"aside": true,
	"body": {"hip": SPEAR_BODY.hip, "stance": SPEAR_BODY.stance, "yaw": -38., "hip_yaw": -28., "pitch": 6., "look": .95,
		"step": SPEAR_BODY.step, "back": SPEAR_BODY.back},
	"turn": SPEAR_TURN,
	"hands": {
		"R": {"at": Vector3(-.50, -.70, -.20), "elbow": SPEAR_HAND.elbow, "blade": Vector3(.20, .30, .93), "slide": SPEAR_SLIDE, "edge": Vector3(0, -1, .4)},
		"L": AXE_FORE_HAND,
	},
}
# The rifle at rest before the body, the muzzle down to the left, and with the bayonet up across the chest.
const RIFLE_BODY := {"hip": Vector3(0, -.05, 0), "stance": .14, "yaw": -14., "hip_yaw": -6., "pitch": 2., "look": 1.,
	"step": Vector3(0, 0, -.06), "back": Vector3(0, 0, .06)}
const RIFLE_TURN := {"R": 26., "L": 14.}
const RIFLE_HAND := {"at": Vector3(-.16, -.62, .36), "elbow": Vector3(-1, -.1, -.7), "blade": Vector3(.80, -.42, .46), "elbow_l": Vector3(1, -.4, -.2)}
const RIFLE_PORT_BODY := {"hip": Vector3(0, -.20, 0), "stance": .40, "yaw": -16., "hip_yaw": -8., "pitch": 6., "look": 1.,
	"step": Vector3(0, 0, -.18), "back": Vector3(0, 0, .18)}
const RIFLE_PORT_TURN := {"R": 40., "L": 18.}
const RIFLE_PORT_HAND := {"at": Vector3(-.16, -.74, .40), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.76, .56, .44), "elbow_l": Vector3(1, -.8, 0),
	# The forearm nearer to level: hanging down to the grip, it leaves the wrist sharply bent.
	"tall": {"at": Vector3(-.17, -.58, .46), "elbow": Vector3(-.7, -1, -.6)}}
const STANCES := {
	"sword_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "sword_only",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {"R": CARRY_HAND, "L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)}},
	},
	"sword_planted": {
		"label": "地面に立てる（逆手）",
		"weapon": "sword_only",
		"breath": 4.,
		"planted": true,
		"body": PLANT_BODY,
		"turn": {"R": 14., "L": 18.},
		"hands": {"R": PLANT_HAND, "L": {"hip": true}},
	},
	"sword_shield_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "sword_shield",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {"R": CARRY_HAND, "L": SHIELD_DOWN},
	},
	"sword_shield_planted": {
		"label": "地面に立てる（逆手）",
		"weapon": "sword_shield",
		"breath": 4.,
		"planted": true,
		"body": PLANT_BODY,
		"turn": {"R": 14., "L": 18.},
		"hands": {"R": PLANT_HAND, "L": SHIELD_DOWN},
	},
	"greatsword_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "greatsword",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": CARRY_HAND,
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	"greatsword_planted": {
		"label": "地面に立てる（逆手）",
		"weapon": "greatsword",
		"breath": 4.,
		"planted": true,
		"body": PLANT_BODY,
		"turn": {"R": 14., "L": 18.},
		"hands": {
			"R": PLANT_HAND,
			"L": {"hip": true},
		},
	},
	"greatsword_waki": {
		"label": "脇構え",
		"weapon": "greatsword",
		"breath": 3.2,
		"body": WAKI_BODY,
		"turn": {"R": 46., "L": 12.},
		"hands": WAKI_HANDS,
	},
	# The axe is held as the greatsword.
	"greataxe_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "greataxe",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": CARRY_HAND,
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	# staff_planted's posture: it stands on the end of its handle, head up.
	"greataxe_planted": {
		"label": "地面に立てる",
		"weapon": "greataxe",
		"breath": 4.,
		"planted": true,
		"body": {"hip": Vector3(.03, -.01, 0), "stance": .05},
		"turn": {"R": 12., "L": 16.},
		"hands": {
			"R": {"at": Vector3(-.62, -.30, .36), "elbow": Vector3(-.5, -1, -.3), "blade": Vector3(0, 1, 0)},
			"L": {"hip": true},
		},
	},
	# The spear's own stance (STANDARD.spear), the left hand further ahead. Turned aside it is AXE_FRONT_ASIDE; here
	# the chest looks further ahead, and the shaft passes before it.
	"greataxe_spear": {
		"label": "前構え",
		"weapon": "greataxe",
		"breath": 3.2,
		"body": {"hip": SPEAR_BODY.hip, "stance": SPEAR_BODY.stance, "yaw": -27., "hip_yaw": -18., "pitch": 6., "look": .95,
			"step": SPEAR_BODY.step, "back": SPEAR_BODY.back},
		"turn": SPEAR_TURN,
		"hands": {
			"R": {"at": Vector3(-.61, -.72, -.05), "elbow": SPEAR_HAND.elbow, "blade": Vector3(.60, .28, .75), "slide": SPEAR_SLIDE, "edge": Vector3(0, -1, .4)},
			"L": AXE_FORE_HAND,
		},
	},
	"greataxe_waki": {
		"label": "脇構え",
		"weapon": "greataxe",
		"breath": 3.2,
		"body": WAKI_BODY,
		"turn": {"R": 46., "L": 12.},
		"hands": WAKI_AXE_HANDS,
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
			"R": {"at": Vector3(-.34, -.88, .12), "elbow": Vector3(-1, 0, -.5), "blade": Vector3(-.85, -.18, .50)},
			"L": {"at": Vector3(.34, -.88, .12), "elbow": Vector3(1, 0, -.5), "blade": Vector3(.85, -.18, .50)},
		},
	},
	"daggers_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "dual_daggers",
		"breath": 4.,
		"body": {"hip": Vector3(.03, -.02, 0), "stance": .12, "nod": -2.},
		"turn": {"R": 20., "L": 18.},
		"hands": {
			"R": {"at": Vector3(-.36, .02, .48), "elbow": Vector3(-.6, -1, .1), "blade": Vector3(.52, .40, -.78)},
			"L": {"at": Vector3(.36, .02, .48), "elbow": Vector3(.6, -1, .1), "blade": Vector3(-.52, .27, -.78)},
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
	# greatsword_shoulder's posture, the hand nearer to the foot of the staff.
	"staff_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "staff",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": {"at": CARRY_HAND.at, "elbow": CARRY_HAND.elbow, "blade": CARRY_HAND.blade, "slide": .32},
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	"bow_watch": {
		"label": "前に構える",
		"weapon": "bow",
		"breath": 3.2,
		"body": {"hip": Vector3(.02, -.08, 0), "stance": .24, "yaw": 5., "hip_yaw": -8., "pitch": 4., "look": 1., "nod": 1.,
			"step": Vector3(0, 0, -.16), "back": Vector3(0, 0, .16)},
		"turn": {"R": 50., "L": -10.},
		"hands": {
			"R": {"at": Vector3(-.26, -.30, .50), "elbow": Vector3(-1, -.75, -.3), "roll": 25., "bend": Vector3(.9, -.12, .5),
				"tall": {"at": Vector3(-.16, -.68, .42), "elbow": Vector3(-1, -.6, -.8), "fingers": Vector3(.35, -.45, .8), "faces": Vector3(.8, -.5, 0)}},
			"L": {"at": Vector3(.34, -.74, .54), "elbow": Vector3(1, 0, -.5), "blade": Vector3(.86, .44, -.16)},
		},
	},
	"bow_quiver": {
		"label": "弓を縦に構えて腰に手を当てる",
		"weapon": "bow",
		"breath": 3.8,
		"body": {"hip": Vector3(0, -.015, 0), "stance": .07, "yaw": 4., "look": 1.},
		"turn": {"R": 12., "L": 32.},
		"hands": {
			"R": {"hip": true},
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
			"R": {"at": Vector3(.40, -.32, .84), "elbow": Vector3(-1, -.6, -.1), "blade": Vector3(.32, .66, .70), "edge": Vector3(.1, -1, .6)},
			"L": {"handle": true, "elbow": Vector3(1, -.7, -.2)},
		},
	},
	"katana_jodan": {
		"label": "上段の構え（火の構え）",
		"weapon": "katana",
		"breath": 3.,
		"round": true,
		"body": {"hip": Vector3(0, -.08, 0), "stance": .32, "yaw": -28., "hip_yaw": -4., "pitch": 3., "look": 1.,
			"step": Vector3(0, 0, -.16), "back": Vector3(0, 0, .16)},
		"turn": {"R": 52., "L": -12.},
		"hands": {
			"R": {"at": Vector3(-.34, .32, .86), "shrug": Vector3(0, 0, .12), "elbow": Vector3(-1, -.7, -.3), "blade": Vector3(-.10, 1, -.14), "edge": Vector3(.1, 0, 1)},
			"L": {"handle": true, "shrug": Vector3(-.08, 0, .10), "elbow": Vector3(1, -1, 0)},
		},
	},
	# greatsword_shoulder's posture.
	"katana_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "katana",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": CARRY_HAND,
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	# The rear hand at the hip, the shaft all but level.
	"spear_low": {
		"label": "下段の構え",
		"weapon": "spear",
		"breath": 3.,
		"body": {"hip": Vector3(0, -.34, 0), "stance": .44, "yaw": -4., "hip_yaw": -8., "pitch": 14., "look": .9, "nod": -4.,
			"step": Vector3(0, 0, -.28), "back": Vector3(0, 0, .28)},
		"turn": {"R": 48., "L": 16.},
		"hands": {
			"R": {"at": Vector3(-.31, -.66, -.20), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(.48, -.04, .87)},
			"L": {"shaft": .35, "elbow": Vector3(1, -.4, -.2)},
		},
	},
	# staff_shoulder's and staff_planted's postures.
	"spear_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "spear",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			"R": {"at": CARRY_HAND.at, "elbow": CARRY_HAND.elbow, "blade": CARRY_HAND.blade, "slide": .20},
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	"spear_planted": {
		"label": "地面に立てる",
		"weapon": "spear",
		"breath": 4.,
		"planted": true,
		"body": {"hip": Vector3(.03, -.01, 0), "stance": .05},
		"turn": {"R": 12., "L": 16.},
		"hands": {
			"R": {"at": Vector3(-.62, -.30, .36), "elbow": Vector3(-.5, -1, -.3), "blade": Vector3(0, 1, 0)},
			"L": {"hip": true},
		},
	},
	"rifle_port": {
		"label": "斜めに構える",
		"weapon": "rifle",
		"breath": 3.2,
		"body": RIFLE_PORT_BODY,
		"turn": RIFLE_PORT_TURN,
		"hands": {"R": RIFLE_PORT_HAND, "L": {}},
	},
	"rifle_shoulder": {
		"label": "肩に担ぐ",
		"weapon": "rifle",
		"breath": 4.,
		"body": CARRY_BODY,
		"turn": {"R": 16., "L": 14.},
		"hands": {
			# CARRY_HAND, further back and flatter: the thin barrel would sink into the hair at the back of the head.
			"R": {"at": Vector3(-.62, .04, .16), "elbow": CARRY_HAND.elbow, "blade": Vector3(.66, .26, -.74), "shouldered": true},
			"L": {"at": Vector3(.36, -.88, .10), "elbow": Vector3(1, 0, -.4)},
		},
	},
	"rifle_planted": {
		"label": "地面に立てる",
		"weapon": "rifle",
		"breath": 4.,
		"planted": true,
		"body": {"hip": Vector3(.03, -.01, 0), "stance": .05},
		"turn": {"R": 12., "L": 16.},
		"hands": {
			"R": {"at": Vector3(-.40, 0, .44), "elbow": Vector3(-.6, -1, -.2), "blade": Vector3(0, 1, 0), "down": Vector3(0, 0, 1), "by_wood": true},
			"L": {"hip": true},
		},
	},
	"fists_karate": {
		"label": "拳法の構え",
		"weapon": "fists",
		"breath": 3.2,
		"mirrors": true,
		"body": {"hip": Vector3(0, -.28, 0), "stance": .44, "yaw": -24., "hip_yaw": -14., "pitch": 4., "look": .9,
			"step": Vector3(0, 0, -.30), "back": Vector3(0, 0, .32)},
		"turn": {"R": 52., "L": 12.},
		"hands": {
			"R": {"at": Vector3(-.34, -.62, .16), "elbow": Vector3(-.5, -.1, -1), "faces": Vector3(.2, 1, 0)},
			"L": {"at": Vector3(.34, -.04, .86), "elbow": Vector3(.8, -1, 0), "fingers": Vector3(.05, 1, .30), "faces": Vector3(-.1, -.2, 1), "open": true,
				"tall": {"at": Vector3(.30, .10, .66), "elbow": Vector3(.35, -1, 0), "fingers": Vector3(.05, 1, .60)}},
		},
	},
}

## The loadout's own stance (標準, id "") where it is written as the ones above; its attacks start and end in it too.
const STANDARD := {
	"sword_only": {
		"weapon": "sword_only",
		"breath": 3.2,
		"body": POINT_BODY,
		"turn": {"R": 46., "L": 12.},
		"hands": {
			"R": POINT_HAND,
			"L": {"at": Vector3(.40, -.52, .58), "elbow": Vector3(1, -.6, -.2), "roll": 40., "bend": Vector3(.35, -.1, 1)},
		},
	},
	# The shield close before the left side: the elbow out, the forearm folded in behind it. An upper arm that hangs any
	# steeper tips the pauldron up through the cloak.
	"sword_shield": {
		"weapon": "sword_shield",
		"breath": 3.2,
		"body": POINT_BODY,
		"turn": {"R": 46., "L": 12.},
		"hands": {
			"R": POINT_HAND,
			"L": {"at": Vector3(.08, -.36, .27), "elbow": Vector3(1, -.6, -.2), "shield": Vector3(.55, 0, 1)},
		},
	},
	# A half crouch, the sword held on the shoulder by the very hand of greatsword_shoulder: the shoulders face ahead as
	# there, only the hips are turned.
	"greatsword": {
		"weapon": "greatsword",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": 14., "hip_yaw": -14., "pitch": 6.,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .26)},
		"turn": {"R": 46., "L": 10.},
		"hands": {
			"R": STANCES.greatsword_shoulder.hands.R,
			"L": {"at": Vector3(.44, -.66, .46), "elbow": Vector3(1, -.4, -.4), "roll": 40., "bend": Vector3(.3, -.35, 1), "tall": {"roll": 20., "bend": Vector3(.3, -.8, 1)}},
		},
	},	"greataxe": {
		"weapon": "greataxe",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": 14., "hip_yaw": -14., "pitch": 6.,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .26)},
		"turn": {"R": 46., "L": 10.},
		"hands": {
			"R": STANCES.greataxe_shoulder.hands.R,
			"L": {"at": Vector3(.44, -.66, .46), "elbow": Vector3(1, -.4, -.4), "roll": 40., "bend": Vector3(.3, -.35, 1), "tall": {"roll": 20., "bend": Vector3(.3, -.8, 1)}},
		},
	},
	# The greatsword's half crouch: the left dagger out at the foe, the right one drawn back by the cheek for the stab.
	"dual_daggers": {
		"weapon": "dual_daggers",
		"breath": 2.8,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": -18., "hip_yaw": -14., "pitch": 8., "look": .9,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .26)},
		"turn": {"R": 46., "L": 10.},
		"hands": {
			"R": {"at": Vector3(-.62, .20, .20), "elbow": Vector3(-1, .1, -.7), "blade": Vector3(.34, -.14, 1)},
			"L": {"at": Vector3(.10, -.38, .72), "elbow": Vector3(1, -.8, 0), "blade": Vector3(-.40, .62, 1), "tall": {"blade": Vector3(-.25, 1.25, .82)}},
		},
	},
	"staff": {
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
	# 中段の構え: the rear hand at the hip near the foot of the shaft, so that the other is well clear of the head, the shaft slanting up across the body to the foe's chest.
	"spear": {
		"weapon": "spear",
		"breath": 3.2,
		"body": {"hip": SPEAR_BODY.hip, "stance": SPEAR_BODY.stance, "yaw": -6., "hip_yaw": -8., "pitch": 6., "look": .9,
			"step": SPEAR_BODY.step, "back": SPEAR_BODY.back},
		"turn": SPEAR_TURN,
		"hands": {
			"R": {"at": Vector3(-.17, -.68, .06), "elbow": SPEAR_HAND.elbow, "blade": Vector3(.50, .27, .82), "slide": SPEAR_SLIDE},
			"L": SPEAR_FORE_HAND,
		},
	},
	"rifle": {
		"weapon": "rifle",
		"breath": 3.6,
		"body": RIFLE_BODY,
		"turn": RIFLE_TURN,
		"hands": {"R": RIFLE_HAND, "L": {}},
	},
	# A boxer's: both fists before the chin.
	"fists": {
		"weapon": "fists",
		"breath": 2.2,
		"mirrors": true,
		"body": {"hip": Vector3(0, -.14, 0), "stance": .18, "yaw": -14., "hip_yaw": -14., "pitch": 7., "look": .9, "nod": 3.,
			"step": Vector3(0, 0, -.24), "back": Vector3(0, 0, .22)},
		"turn": {"R": 44., "L": 10.},
		"hands": {
			"R": {"at": Vector3(.10, .20, .74), "elbow": Vector3(-.7, -1, 0), "faces": Vector3(1, 0, -.2)},
			"L": {"at": Vector3(-.10, .20, .80), "elbow": Vector3(.7, -1, 0), "faces": Vector3(-1, 0, -.2)},
		},
	},
}

## The stances turned to the left, by the id of the stance, or by the loadout for its own (標準). Written in the turned
## body's frame, as all of this file is: the foe stands TURN degrees to its right, along (-.5, 0, .87).
## Only the legs and hips are the mirror image of the body turned to the right, so that the right foot leads. The upper
## body is not: it holds the weapon at the foe.
const LEFT := {
	"greataxe_spear": AXE_FRONT_ASIDE,
	"spear": SPEAR_ASIDE,
	"spear_low": SPEAR_LOW_ASIDE,
	"rifle": {
		"weapon": "rifle",
		"breath": 3.6,
		"body": {"hip": RIFLE_BODY.hip, "stance": RIFLE_BODY.stance, "yaw": -22., "hip_yaw": 6., "pitch": 2., "look": 1.,
			"step": Vector3(0, 0, .06), "back": Vector3(0, 0, -.06)},
		"turn": {"R": 14., "L": 26.},
		"hands": {"R": RIFLE_HAND, "L": {}},
	},
	"rifle_port": {
		"weapon": "rifle",
		"breath": 3.2,
		"body": {"hip": RIFLE_PORT_BODY.hip, "stance": RIFLE_PORT_BODY.stance, "yaw": -22., "hip_yaw": 8., "pitch": 6., "look": 1.,
			"step": Vector3(0, 0, .18), "back": Vector3(0, 0, -.18)},
		"turn": {"R": 18., "L": 40.},
		"hands": {"R": RIFLE_PORT_HAND, "L": {}},
	},
	"sword_only": {
		"weapon": "sword_only",
		"breath": 3.2,
		"body": LEFT_POINT_BODY,
		"turn": LEFT_TURN,
		"hands": {"R": LEFT_POINT_HAND, "L": LEFT_FREE_HAND},
	},
	"sword_shield": {
		"weapon": "sword_shield",
		"breath": 3.2,
		"body": LEFT_POINT_BODY,
		"turn": LEFT_TURN,
		"hands": {
			"R": LEFT_POINT_HAND,
			"L": {"at": Vector3(.08, -.36, .27), "elbow": Vector3(1, -.6, -.2), "shield": Vector3(.25, 0, 1)},
		},
	},
	"greatsword": {
		"weapon": "greatsword",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": -14., "hip_yaw": 14., "pitch": 6.,
			"step": Vector3(0, 0, .26), "back": Vector3(0, 0, -.24)},
		"turn": {"R": 10., "L": 46.},
		"hands": {
			"R": STANCES.greatsword_shoulder.hands.R,
			"L": {"at": Vector3(.34, -.66, .54), "elbow": Vector3(1, -.4, -.4), "roll": 40., "bend": Vector3(.1, -.35, 1), "tall": {"roll": 20., "bend": Vector3(.1, -.8, 1)}},
		},
	},	"greataxe": {
		"weapon": "greataxe",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": -14., "hip_yaw": 14., "pitch": 6.,
			"step": Vector3(0, 0, .26), "back": Vector3(0, 0, -.24)},
		"turn": {"R": 10., "L": 46.},
		"hands": {
			"R": STANCES.greataxe_shoulder.hands.R,
			"L": {"at": Vector3(.34, -.66, .54), "elbow": Vector3(1, -.4, -.4), "roll": 40., "bend": Vector3(.1, -.35, 1), "tall": {"roll": 20., "bend": Vector3(.1, -.8, 1)}},
		},
	},
	"greatsword_waki": {
		"weapon": "greatsword",
		"breath": 3.2,
		"body": LEFT_WAKI_BODY,
		"turn": {"R": 12., "L": 46.},
		"hands": WAKI_HANDS,
	},
	"greataxe_waki": {
		"weapon": "greataxe",
		"breath": 3.2,
		"body": LEFT_WAKI_BODY,
		"turn": {"R": 12., "L": 46.},
		"hands": WAKI_AXE_HANDS,
	},
	# The right dagger out at the foe, the left one drawn back by the cheek.
	"dual_daggers": {
		"weapon": "dual_daggers",
		"breath": 2.8,
		"body": {"hip": Vector3(0, -.24, 0), "stance": .34, "yaw": -10., "hip_yaw": 14., "pitch": 8., "look": 1.,
			"step": Vector3(0, 0, .26), "back": Vector3(0, 0, -.24)},
		"turn": {"R": 10., "L": 46.},
		"hands": {
			"R": {"at": Vector3(-.44, -.38, .57), "elbow": Vector3(-1, -.8, 0), "blade": Vector3(-.15, .62, 1.07), "tall": {"blade": Vector3(-.10, 1.25, .85)}},
			"L": {"at": Vector3(.50, .20, .42), "elbow": Vector3(1, .1, -.7), "blade": Vector3(-.79, -.14, .70)},
		},
	},
	"staff": {
		"weapon": "staff",
		"breath": 3.2,
		"body": {"hip": Vector3(0, -.14, 0), "stance": .26, "yaw": -6., "hip_yaw": 10., "pitch": 5., "look": 1.,
			"step": Vector3(0, 0, .22), "back": Vector3(0, 0, -.22)},
		"turn": {"R": 12., "L": 44.},
		"hands": {
			"R": {"at": Vector3(-.44, -.56, .28), "elbow": Vector3(-1, -.1, -.6), "blade": Vector3(-.40, .42, .92)},
			"L": LEFT_FREE_HAND,
		},
	},
	"daggers_guard": {
		"weapon": "dual_daggers",
		"breath": 2.6,
		"body": {"hip": Vector3(0, -.19, 0), "stance": .32, "yaw": 14., "pitch": 8., "look": .9,
			"step": Vector3(0, 0, -.14), "back": Vector3(0, 0, .14)},
		"turn": {"R": 40., "L": 20.},
		"hands": {
			"R": STANCES.daggers_guard.hands.R,
			"L": {"at": Vector3(.42, .06, .62), "elbow": Vector3(1, -1, 0), "blade": Vector3(.70, -.55, .80)},
		},
	},
	"bow_watch": {
		"weapon": "bow",
		"breath": 3.2,
		"body": {"hip": Vector3(-.02, -.08, 0), "stance": .24, "yaw": -11., "hip_yaw": 8., "pitch": 4., "look": 1., "nod": 1.,
			"step": Vector3(0, 0, .16), "back": Vector3(0, 0, -.16)},
		"turn": {"R": -10., "L": 50.},
		"hands": {
			"R": STANCES.bow_watch.hands.R,
			"L": STANCES.bow_watch.hands.L,
		},
	},
	"katana_chudan": {
		"weapon": "katana",
		"breath": 3.4,
		"body": {"hip": Vector3(0, -.08, 0), "stance": .22, "yaw": -8., "pitch": 3., "look": 1.,
			"step": Vector3(0, 0, -.06), "back": Vector3(0, 0, .06)},
		"turn": {"R": 34., "L": 20.},
		"hands": {
			"R": {"at": Vector3(-.36, -.32, .74), "elbow": Vector3(-1, -.6, -.1), "blade": Vector3(-.50, .66, .70), "edge": Vector3(-.30, -1, .52)},
			"L": {"handle": true, "elbow": Vector3(1, -.7, -.2)},
		},
	},
	"katana_jodan": {
		"weapon": "katana",
		"breath": 3.,
		"round": true,
		"body": {"hip": Vector3(0, -.08, 0), "stance": .32, "yaw": -32., "hip_yaw": 4., "pitch": 3., "look": 1.,
			"step": Vector3(0, 0, .16), "back": Vector3(0, 0, -.16)},
		"turn": {"R": -12., "L": 52.},
		"hands": {
			"R": {"at": Vector3(-.50, .32, .76), "shrug": Vector3(0, 0, .12), "elbow": Vector3(-1, -.7, -.3), "blade": Vector3(-.10, 1, -.14), "edge": Vector3(-.4, 0, .9)},
			"L": {"handle": true, "shrug": Vector3(-.08, 0, .10), "elbow": Vector3(1, -1, 0)},
		},
	},
}
## Those turned to the right that are not the front's turned by TURN.
const RIGHT := {"greataxe_spear": AXE_FRONT_ASIDE, "spear": SPEAR_ASIDE, "spear_low": SPEAR_LOW_ASIDE}
## The bow's own stance has no entry above (SwordCombat.BW_READY): what of it is held otherwise, turned to the left.
const LEFT_BOW := {"bow": Vector3(.30, -.8, .56), "bow_up": Vector3(-.54, .5, .84)}


## The ids as the recipes save them, "" (the loadout's own stance) first.
static func ids() -> Array:
	return [""] + STANCES.keys()


## The stances of a loadout.
static func of(weapon: String) -> Array:
	return STANCES.keys().filter(func(id: String) -> bool: return STANCES[id].weapon == weapon)
