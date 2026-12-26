extends RefCounted
## The mini body's spear (mini_combat.gd): attacks, the leap, skill poses, guard, hit times and ink effects. Coordinates
## are local to the actor, with +Z forward and -X the right hand's side.
## Keys as SwordCombat's GS_*_KEYS: "grip" the right (rear) hand in arm lengths from the middle of the shoulders, "blade"
## where the spear points; "ease" and "turn" as mini_greatsword.gd's. A key without a blade is the stance. And:
## along: how far ahead of the right hand the left one holds the shaft (it slides through in a thrust); one_hand: the
##   left hand is off the shaft, its arm as "off" says; slide: the shaft pushed this far through the right hand.
## lift, leap: the whole body off the ground and ahead, in the actor's units; it is out of sight during GONE.
## flip: 1 with the shaft held the other way round, the thumbs toward its foot, for the stab from above.
## butt: the foot of the spear stands on the ground.
const Prop := preload("res://scripts/character_edit/mini_spear_prop.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const THRUST := "spear/thrust"
const TRIPLE := "spear/triple_thrust"
const SEXTUPLE := "spear/sextuple_thrust"
const JUMP := "spear/jump"
const ROAR := "spear/cast_roar"
const RAISE := "spear/cast_raise"
const PLANT := "spear/cast_plant"
const GUARD := "spear/guard"
const ALONG := .27
# The rear hand near the foot of the shaft in the stance and the thrusts.
const SLIDE: float = preload("res://scripts/character_edit/mini_weapon_stances.gd").SPEAR_SLIDE
# The skill poses hold the shaft nearer to its foot, clear of the legs.
const CAST_SLIDE := .24

# --- The thrusts: wound up behind the right hip, driven out by the hips and the right shoulder.
const WIND := {"yaw": -40., "pitch": 7., "hip_yaw": -18., "look": .9, "stance": .26, "turn": {"R": 46., "L": 8.},
	"grip": Vector3(-.62, -.40, -.16), "blade": Vector3(.16, .10, 1), "elbow": Vector3(-.8, .1, -1), "elbow_l": Vector3(1, -.9, 0), "along": ALONG, "slide": SLIDE}
const HIT := {"yaw": 14., "pitch": 11., "hip_yaw": 6., "look": .9, "stance": .20, "turn": {"R": 40., "L": 8.},
	"grip": Vector3(-.10, -.26, .82), "blade": Vector3(.01, .04, 1), "elbow": Vector3(-1, -.6, 0), "elbow_l": Vector3(1, -.9, 0), "along": .07, "slide": SLIDE}
# The last one of a series: the right hand alone, the whole body behind it.
const LUNGE := {"yaw": 46., "pitch": 18., "hip_yaw": 20., "look": .9, "stance": .14, "turn": {"R": 40., "L": 4.},
	"grip": Vector3(.02, -.10, 1.18), "blade": Vector3(.01, .01, 1), "one_hand": true, "slide": SLIDE,
	"off": [Vector3(.75, -.3, -.65), Vector3(.55, .0, -.85)]}
const LUNGE_WIND := {"yaw": -54., "pitch": 10., "hip_yaw": -24., "hip": Vector3(.03, -.36, -.12)}
const FEET := {"step": Vector3(0, 0, -.28), "back": Vector3(0, 0, .28)}
const LUNGE_FEET := {"step": Vector3(0, 0, -.40), "back": Vector3(.02, 0, .92)}
# How far the hands and the point are raised for each stab of a series: at the chest, the face, the belly.
const AIMS := {"mid": Vector2(0, 0), "high": Vector2(.20, .10), "low": Vector2(-.14, -.09)}
# Hit times of the series, the last one the lunge.
const TRIPLE_HITS := [[.145, "mid"], [.245, "high"], [.385, "lunge"]]
const SEXTUPLE_HITS := [[.125, "mid"], [.195, "high"], [.265, "low"], [.335, "high"], [.405, "mid"], [.545, "lunge"]]
const THRUST_HITS := [[.16, "lunge"]]

# --- The leap: gathered, gone into the sky, down on the foe point first, and back.
const GONE := Vector2(.40, .86)
const LANDS := 1.0
const SKY := 2.7
const AHEAD := .62
const DIVE_BODY := {"yaw": -10., "pitch": 24., "look": .6, "nod": 6., "stance": .10, "turn": {"R": 14., "L": 14.}}
const JUMP_KEYS := [
	{"t": 0.},
	{"t": .13, "ease": .6, "hip": Vector3(0, -.46, -.02), "yaw": -26., "hip_yaw": -12., "pitch": 24., "look": .9, "stance": .28, "step": Vector3(0, 0, -.22), "back": Vector3(0, 0, .22), "turn": {"R": 42., "L": 14.},
		"grip": Vector3(-.50, -.62, .18), "blade": Vector3(.22, .62, .75), "elbow": Vector3(-1, .1, -.6), "elbow_l": Vector3(1, -.8, 0), "along": .24},
	{"t": .23, "ease": .5, "hip": Vector3(0, -.56, -.03), "yaw": -30., "hip_yaw": -14., "pitch": 30., "look": .9, "stance": .28, "step": Vector3(0, 0, -.22), "back": Vector3(0, 0, .22), "turn": {"R": 42., "L": 14.},
		"grip": Vector3(-.50, -.66, .16), "blade": Vector3(.20, .66, .72), "elbow": Vector3(-1, .1, -.6), "elbow_l": Vector3(1, -.8, 0), "along": .24},
	{"t": .275, "hip": Vector3(0, .04, .04), "yaw": -10., "pitch": -6., "look": .5, "nod": -16., "stance": .12, "step": Vector3(0, .02, -.14), "back": Vector3(0, .02, .10), "turn": {"R": 20., "L": 14.}, "lift": .10,
		"grip": Vector3(-.50, .10, .74), "blade": Vector3(.10, 1, -.02), "elbow": Vector3(-1, -.5, 0), "elbow_l": Vector3(1, -.6, 0), "along": .20},
	{"t": .41, "hip": Vector3(0, .06, .04), "yaw": -6., "pitch": -8., "look": .5, "nod": -18., "stance": .06, "step": Vector3(0, .02, -.24), "back": Vector3(0, .34, .06), "turn": {"R": 14., "L": 10.}, "lift": SKY, "tilt_R": .8, "point_R": 40.,
		"grip": Vector3(-.50, .16, .74), "blade": Vector3(.10, 1, -.06), "elbow": Vector3(-1, -.5, 0), "elbow_l": Vector3(1, -.6, 0), "along": .20},
	{"t": .60, "hip": Vector3(0, .1, 0), "step": Vector3(0, .50, -.30), "back": Vector3(0, .72, .10), "lift": SKY, "leap": AHEAD, "flip": 1., "tilt_R": .8, "tilt_L": .8, "point_R": 40., "point_L": 30.,
		"grip": Vector3(-.22, .62, .62), "blade": Vector3(.04, -1, .34), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	{"t": .85, "hip": Vector3(0, .1, 0), "step": Vector3(0, .50, -.30), "back": Vector3(0, .72, .10), "lift": SKY, "leap": AHEAD, "flip": 1., "tilt_R": .8, "tilt_L": .8, "point_R": 40., "point_L": 30.,
		"grip": Vector3(-.22, .66, .60), "blade": Vector3(.04, -1, .34), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	{"t": .965, "hip": Vector3(0, .06, 0), "step": Vector3(0, .36, -.30), "back": Vector3(0, .54, .14), "lift": .50, "leap": AHEAD, "flip": 1., "tilt_R": .6, "tilt_L": .5, "point_R": 40., "point_L": 30.,
		"grip": Vector3(-.20, .62, .66), "blade": Vector3(.04, -1, .38), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	{"t": LANDS, "hip": Vector3(0, -.44, .04), "pitch": 30., "stance": .30, "step": Vector3(0, 0, -.40), "back": Vector3(0, 0, .30), "turn": {"R": 40., "L": 12.}, "leap": AHEAD, "flip": 1.,
		"grip": Vector3(-.12, .10, .84), "blade": Vector3(.04, -.74, .50), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	{"t": 1.10, "ease": .4, "hip": Vector3(0, -.58, .06), "pitch": 36., "stance": .32, "step": Vector3(0, 0, -.40), "back": Vector3(0, 0, .30), "turn": {"R": 40., "L": 12.}, "leap": AHEAD, "flip": 1.,
		"grip": Vector3(-.12, .06, .84), "blade": Vector3(.04, -.74, .50), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	{"t": 1.34, "ease": -1.4, "hip": Vector3(0, -.52, .04), "pitch": 33., "stance": .32, "step": Vector3(0, 0, -.40), "back": Vector3(0, 0, .30), "turn": {"R": 40., "L": 12.}, "leap": AHEAD, "flip": 1.,
		"grip": Vector3(-.12, .10, .84), "blade": Vector3(.04, -.74, .50), "elbow": Vector3(-1, .3, 0), "elbow_l": Vector3(1, -.2, .2), "along": .17},
	# Off the foe again with a hop back, the shaft turned over in the hands on the way.
	{"t": 1.48, "hip": Vector3(0, -.04, -.04), "yaw": -8., "pitch": 8., "stance": .20, "step": Vector3(0, .18, -.16), "back": Vector3(0, .24, .22), "turn": {"R": 36., "L": 12.}, "lift": .16, "leap": AHEAD * .5, "flip": .5, "tilt_R": .4, "tilt_L": .4, "point_R": 25., "point_L": 25.,
		"grip": Vector3(-.50, -.10, .56), "blade": Vector3(.16, .30, 1), "elbow": Vector3(-1, -.2, -.2), "one_hand": true, "off": [Vector3(.8, -.45, .3), Vector3(.5, -.1, .85)]},
	{"t": 1.62, "ease": .7, "hip": Vector3(0, -.36, 0), "yaw": -20., "hip_yaw": -14., "pitch": 10., "look": .9, "stance": .30, "step": Vector3(0, 0, -.26), "back": Vector3(0, 0, .26), "turn": {"R": 46., "L": 12.},
		"grip": Vector3(-.56, -.60, .18), "blade": Vector3(.36, .26, .87), "elbow": Vector3(-1, -.1, -.6), "elbow_l": Vector3(1, -.8, -.1), "along": .25},
	{"t": 1.80, "ease": .6},
]

# --- スキル発動３: whirled over the head, then its foot struck on the ground.
const WHIRL_AXIS := Vector3(-.16, 1, .10)
const WHIRL_TURNS := 3
const WHIRL_TIME := .54
const WHIRL_FROM := .22
const STRIKES := .92
const OFF_OUT := [Vector3(.95, -.25, .05), Vector3(.9, .15, .35)]
const WHIRL_HAND := {"grip": Vector3(-.50, .98, .30), "blade": Vector3(.6, .02, .8), "elbow": Vector3(-1, -.1, -.2), "one_hand": true, "off": OFF_OUT, "slide": -.20}
const PLANT_KEYS := [
	{"t": 0.},
	{"t": .11, "ease": .6, "hip": Vector3(0, -.40, -.03), "yaw": -26., "hip_yaw": -12., "pitch": 16., "look": .9, "stance": .32, "step": Vector3(0, 0, -.18), "back": Vector3(0, 0, .18), "turn": {"R": 42., "L": 16.},
		"grip": Vector3(-.62, -.34, .24), "blade": Vector3(.30, .30, .9), "elbow": Vector3(-1, -.1, -.6), "one_hand": true, "off": [Vector3(.7, -.6, .3), Vector3(.4, -.05, .9)]},
	{"t": WHIRL_FROM, "whirl": true, "hip": Vector3(0, -.10, .02), "yaw": -6., "pitch": -5., "look": .6, "nod": -5., "stance": .36, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 24.}},
	{"t": WHIRL_FROM + WHIRL_TIME, "hip": Vector3(0, -.05, .03), "yaw": 4., "pitch": -8., "look": .6, "nod": -7., "stance": .36, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 24.}},
	{"t": .85, "ease": .6, "hip": Vector3(0, -.02, .02), "yaw": -8., "pitch": -6., "look": .6, "nod": -6., "stance": .36, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 26.},
		"grip": Vector3(-.80, .50, .50), "blade": Vector3(0, 1, .02), "elbow": Vector3(-1, -.4, -.2), "one_hand": true, "off": OFF_OUT, "slide": 0.},
	{"t": STRIKES, "hip": Vector3(0, -.30, .02), "yaw": -6., "pitch": 8., "look": .7, "stance": .40, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 28.},
		"grip": Vector3(-.84, -.10, .62), "blade": Vector3(0, 1, 0), "elbow": Vector3(-1, -.6, -.2), "one_hand": true, "off": [Vector3(.9, -.45, .1), Vector3(.8, -.1, .5)], "butt": true},
	{"t": .99, "ease": .4, "hip": Vector3(0, -.36, .02), "yaw": -6., "pitch": 10., "look": .7, "nod": 2., "stance": .40, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 28.},
		"grip": Vector3(-.84, -.06, .62), "blade": Vector3(0, 1, 0), "elbow": Vector3(-1, -.6, -.2), "one_hand": true, "off": [Vector3(.9, -.42, .1), Vector3(.8, -.05, .5)], "butt": true},
	{"t": 1.55, "ease": -1.5, "hip": Vector3(0, -.16, .02), "yaw": -4., "pitch": 0., "look": .7, "nod": -3., "stance": .38, "step": Vector3(0, 0, -.1), "back": Vector3(0, 0, .1), "turn": {"R": 34., "L": 28.},
		"grip": Vector3(-.84, -.08, .62), "blade": Vector3(0, 1, 0), "elbow": Vector3(-1, -.6, -.2), "one_hand": true, "off": [Vector3(.8, -.6, .1), Vector3(.6, -.3, .6)], "butt": true},
	{"t": 1.80, "ease": -1.4},
]
const GUARD_KEYS := [
	{"t": 0.},
	{"t": .12, "ease": .5, "yaw": -12., "hip_yaw": -12., "pitch": 8., "look": .9, "hip": Vector3(0, -.26, -.05), "stance": .32, "step": Vector3(0, 0, -.26), "back": Vector3(0, 0, .26), "turn": {"R": 46., "L": 12.},
		"grip": Vector3(-.46, -.30, .66), "blade": Vector3(.80, .52, .12), "elbow": Vector3(-1, -.7, 0), "elbow_l": Vector3(1, -.6, 0), "along": .24},
]
const CASTS := {ROAR: .33, RAISE: .36, PLANT: STRIKES}

# The streak of a stab: center of its near end over the actor, length and half width.
const STREAK := [Vector3(0, .54, .52 + SLIDE), .95, .055]
const LUNGE_STREAK := [Vector3(.0, .52, .62 + SLIDE), 1.35, .11]
const STREAK_TIME := .045
const AIM_RISE := {"mid": 0., "high": 6., "low": -5.}


static func clips() -> Dictionary:
	var out := {THRUST: _series(THRUST_HITS), TRIPLE: _series(TRIPLE_HITS), SEXTUPLE: _series(SEXTUPLE_HITS),
		JUMP: JUMP_KEYS.map(func(key: Dictionary) -> Dictionary: return key if key.size() <= 2 else DIVE_BODY.merged(key, true)),
		PLANT: PLANT_KEYS.map(func(key: Dictionary) -> Dictionary: return key if key.has("grip") or key.size() <= 2 else key.merged(WHIRL_HAND)),
		GUARD: GUARD_KEYS}
	# The one-handed sword's skill poses.
	var sword: Dictionary = Sword.clips(false)
	for pair: Array in [[ROAR, Sword.CAST_ROAR], [RAISE, Sword.CAST_RAISE]]:
		out[pair[0]] = sword[pair[1]].map(func(key: Dictionary) -> Dictionary:
			return key.merged({"one_hand": true, "slide": CAST_SLIDE}) if key.has("blade") else key)
	return out


## A series of stabs: each drawn back just before it lands, held for an instant; the body gains ground all along.
static func _series(hits: Array) -> Array:
	var keys := [{"t": 0.}]
	for index in hits.size():
		var at: float = hits[index][0]
		var way := float(index) / hits.size()
		if hits[index][1] == "lunge":
			var drawn: float = keys[-1].t + (.085 if index else .10)
			keys.append(WIND.merged(FEET).merged(LUNGE_WIND, true).merged({"t": drawn, "ease": .6 if index == 0 else -1.4, "back": Vector3(0, .08, .34)}, true))
			keys.append(LUNGE.merged(LUNGE_FEET).merged({"t": at, "hip": Vector3(-.02, -.42, .44)}))
			keys.append(LUNGE.merged(LUNGE_FEET).merged({"t": at + .15, "ease": .35, "hip": Vector3(-.02, -.46, .50), "yaw": 50., "pitch": 20.}, true))
			continue
		var aim: Vector2 = AIMS[hits[index][1]]
		var wind := {"t": at - .034, "ease": .6 if index == 0 else -1.4, "hip": Vector3(.01, -.26, lerpf(-.10, .10, way))}
		var land := {"t": at, "hip": Vector3(-.01, -.24, lerpf(.16, .34, way))}
		for pair: Array in [[wind, WIND, .5], [land, HIT, 1.]]:
			pair[0].grip = pair[1].grip + Vector3(0, aim.x * pair[2], 0)
			pair[0].blade = pair[1].blade + Vector3(0, aim.y * pair[2], 0)
			keys.append(pair[1].merged(FEET).merged(pair[0], true))
		keys.append(keys[-1].merged({"t": at + .014, "ease": .5}, true))
	var end: float = keys[-1].t
	keys.append(WIND.merged(FEET).merged({"t": end + .15, "ease": -1.5, "hip": Vector3(0, -.24, .06), "yaw": -10., "hip_yaw": -8., "back": Vector3(0, .08, .36),
		"grip": Vector3(-.50, -.44, .34), "blade": Vector3(.24, .24, 1)}, true))
	keys.append({"t": end + .30, "ease": .6})
	return keys


## How far the whirl has turned the spear at time, radians.
static func whirl(clip: String, time: float) -> float:
	var way := (time - WHIRL_FROM) / WHIRL_TIME
	return fposmod(-TAU * WHIRL_TURNS * ease(way, .85), TAU) if clip == PLANT and way > 0. and way < 1. else 0.


## Hits freeze only on contact; a series connects with its last stab.
static func impacts() -> Dictionary:
	var hit := {"hit_stop": false, "hit_slow": true}
	return {
		THRUST: hit.merged({"impact": THRUST_HITS[-1][0], "hit_hold": .14, "hit_scale": 1.1}),
		TRIPLE: hit.merged({"impact": TRIPLE_HITS[-1][0], "hit_hold": .16, "hit_scale": 1.15}),
		SEXTUPLE: hit.merged({"impact": SEXTUPLE_HITS[-1][0], "hit_hold": .20, "hit_scale": 1.3}),
		JUMP: hit.merged({"impact": LANDS, "hit_hold": .22, "hit_tilt": 90., "hit_scale": 1.5}),
	}


## The effects by clip, as SwordSlashPlayer takes them.
static func slashes() -> Dictionary:
	var out := {}
	for pair: Array in [[THRUST, THRUST_HITS], [TRIPLE, TRIPLE_HITS], [SEXTUPLE, SEXTUPLE_HITS]]:
		out[pair[0]] = pair[1].map(func(hit: Array) -> SwordSlashProfile:
			var spec: Array = LUNGE_STREAK if hit[1] == "lunge" else STREAK
			var stab := _ink(hit[0] - .02, STREAK_TIME)
			stab.offset = spec[0] + Vector3(0, .012 * AIM_RISE.get(hit[1], 0.) + .1, 0) # MiniCombat.FX_DROP
			stab.rotation_degrees = Vector3(-AIM_RISE.get(hit[1], 0.), 0, 0)
			stab.mesh = Sword._streak(spec[1], spec[2])
			return stab)
	var dive := _ink(LANDS - .035, .05)
	dive.offset = Vector3(0, 1.9, .30)
	dive.rotation_degrees = Vector3(78, 0, 0)
	dive.mesh = Sword._streak(1.75, .15)
	out[JUMP] = [dive]
	out[PLANT] = range(WHIRL_TURNS).map(func(turn: int) -> SwordSlashProfile:
		var ring := _ink(WHIRL_FROM + WHIRL_TIME / WHIRL_TURNS * turn, .14)
		ring.offset = Vector3(-.13, .98, .08)
		var y := WHIRL_AXIS.normalized()
		var x := Vector3.BACK.slide(y).normalized()
		ring.rotation_degrees = Basis(x, y, x.cross(y)).get_euler() * 180. / PI
		ring.radius = .66
		ring.width = .2
		ring.sweep_degrees = 340.
		ring.afterglow_time = .1
		return ring)
	return out


static func _ink(start: float, swing: float) -> SwordSlashProfile:
	var profile := SwordSlashProfile.new()
	profile.start_time = start
	profile.swing_time = swing
	profile.afterglow_time = .2
	profile.material = INK
	return profile
