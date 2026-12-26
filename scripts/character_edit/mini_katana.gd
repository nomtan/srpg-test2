extends RefCounted
## The mini body's katana (mini_combat.gd): its own stance, attacks and guard, hit times and ink effects. Coordinates
## are local to the actor, with +Z forward and -X the right hand's side.
## Keys as SwordCombat's KT_*_KEYS, with "ease" (MiniCombat._eased) and "turn", the feet's; "hilt" is HILT, "kamae" the
## stance on it, "rest" the weapon stance the attack started from (mini_weapon_stances.gd), "pull" how far the scabbard
## is pulled in to the hilt; "free" the left hand open and off the sword.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const TSUBAME := "katana/tsubame"
# The draw-cut from a stance with the blade out: whirled into the scabbard first.
const IAI_DRAWN := "katana/iai_drawn"
# The one-handed sword's skill poses (mini_sword.gd), the blade drawn first; no blow, only mini_cast_fx.gd at CASTS' time.
const ROAR := "katana/cast_roar"
const RAISE_UP := "katana/cast_raise"
const CAST_DRAW := .10
const CASTS := {ROAR: Sword.CASTS[Sword.CAST_ROAR] + CAST_DRAW, RAISE_UP: Sword.CASTS[Sword.CAST_RAISE] + CAST_DRAW}
const HILT := Gear.KT_HILT
# The loadout's own stance: a half crouch, the right foot leading, the hand on the hilt. Only the pelvis and the feet
# move from HILT, so that the hand stays on the hilt where the scabbard holds it.
const CROUCH := {"hip": Vector3(0,-.30,.02), "stance": .24, "step": Vector3(-.02,0,.28), "back": Vector3(0,0,-.26), "turn": {"R": 12., "L": 48.}}
# The charge of the draw-cut sinks lower still, the weight on the back foot.
const COILED := {"hip": Vector3(.01,-.42,-.06), "stance": .26, "step": Vector3(-.02,0,.28), "back": Vector3(0,0,-.28), "turn": {"R": 12., "L": 52.}, "nod": 13.}
# How low the hips go with the hand on the hilt, at the end of the charge.
const LOWEST := -.47

# The whirl: the blade round and round this axis in the raised hand, over the head and past the shoulder.
const WHIRL_AXIS := Vector3(-.72, .69, 0)
const WHIRL_TURNS := 3
const WHIRL_TIME := .34
const WHIRL_BODY := {"yaw": -16., "pitch": 2., "hip_yaw": -6., "hip": Vector3(0,-.16,0), "stance": .24, "step": Vector3(-.02,0,.28),
	"back": Vector3(0,0,-.26), "turn": {"R": 12., "L": 48.}, "one_hand": true, "saya": true}
const WHIRL_HAND := {"grip": Vector3(-.92,.78,.16), "blade": Vector3(0,.02,-1), "elbow": Vector3(-1,-.4,-.2)}
# After it: the tip to the mouth of the scabbard, the blade run home.
const HOME := [
	{"t": .08, "ease": .8, "yaw": 0., "pitch": 6., "hip": Vector3(0,-.2,0), "grip": Vector3(-.1,.0,1.), "blade": Vector3(.62,.12,-.7), "elbow": Vector3(-1,-.3,.2), "pull": .8},
	{"t": .13, "yaw": 12., "pitch": 8., "hip": Vector3(0,-.24,.02), "grip": Vector3(-.14,-.48,.86), "blade": Vector3(.5,-.3,-1), "elbow": Vector3(-1,-.2,.6), "pull": 1.},
]
const HOME_TIME := .20
# From the hilt: straight out into a level cut from left to right, thrown by the hips, then held.
const DRAW_CUT := [
	{"t": .03, "yaw": 24., "pitch": 10., "hip": Vector3(0,-.38,.04), "stance": .22, "step": Vector3(-.04,.05,.36), "back": Vector3(0,0,-.22),
		"grip": Vector3(0,-.5,.78), "blade": Vector3(.8,-.12,.3), "elbow": Vector3(-1,-.3,.3)},
	{"t": .055, "yaw": -14., "pitch": 13., "hip_yaw": -6., "hip": Vector3(-.02,-.38,.24), "stance": .18, "step": Vector3(-.08,.02,.62), "back": Vector3(0,0,-.3),
		"grip": Vector3(-.3,-.3,.85), "blade": Vector3(.1,.02,1), "elbow": Vector3(-1,-.4,0)},
	{"t": .08, "yaw": -44., "pitch": 13., "hip_yaw": -18., "hip": Vector3(-.03,-.42,.32), "stance": .18, "step": Vector3(-.1,0,.7), "back": Vector3(0,0,-.34),
		"grip": Vector3(-.85,-.2,.45), "blade": Vector3(-.95,.06,.1), "elbow": Vector3(-.5,-1,0)},
	{"t": .11, "yaw": -58., "pitch": 12., "hip_yaw": -24., "hip": Vector3(-.03,-.44,.34), "stance": .18, "step": Vector3(-.1,0,.7), "back": Vector3(0,0,-.34),
		"grip": Vector3(-1.0,-.14,.12), "blade": Vector3(-.66,.12,-.74), "elbow": Vector3(-.4,-1,-.2)},
	{"t": .36, "ease": .3, "yaw": -64., "pitch": 12., "hip_yaw": -27., "hip": Vector3(-.03,-.46,.35), "stance": .18, "step": Vector3(-.1,0,.7), "back": Vector3(0,0,-.34),
		"grip": Vector3(-1.02,-.1,.02), "blade": Vector3(-.5,.16,-.85), "elbow": Vector3(-.4,-1,-.2)},
]
const CUT_BODY := {"one_hand": true, "saya": true, "look": .85, "turn": {"R": 4., "L": 50.}}
const CHARGE := .34

# High over the right shoulder, the start of both two-handed cuts: a quick draw, then a coil that keeps creeping.
const RAISE := [
	{"t": .0, "one_hand": true},
	{"t": .10, "hilt": true, "saya": true},
	{"t": .21, "yaw": -34., "pitch": -4., "hip_yaw": -16., "look": .9, "hip": Vector3(.02,-.14,-.08), "stance": .22, "step": Vector3(0,.04,.1), "back": Vector3(0,0,-.2), "turn": {"R": 20., "L": 44.},
		"grip": Vector3(-.46,.34,.42), "blade": Vector3(-.3,.9,-.25)},
	{"t": .34, "ease": .4, "yaw": -46., "pitch": -8., "hip_yaw": -22., "look": .9, "hip": Vector3(.03,-.24,-.14), "stance": .22, "step": Vector3(0,.1,.06), "back": Vector3(0,0,-.2), "turn": {"R": 20., "L": 44.},
		"grip": Vector3(-.5,.42,.3), "blade": Vector3(-.36,.6,-.72)},
]
# Down to the left hip through the front, the right foot stamping in.
const KESA := [
	{"t": .372, "yaw": -20., "pitch": 4., "hip_yaw": -4., "look": .9, "hip": Vector3(0,-.24,.12), "stance": .18, "step": Vector3(-.04,.1,.4), "back": Vector3(0,0,-.24), "turn": {"R": 10., "L": 44.},
		"grip": Vector3(-.36,.3,.76), "blade": Vector3(-.5,.8,.4)},
	{"t": .395, "yaw": 8., "pitch": 14., "hip_yaw": 6., "look": .9, "hip": Vector3(-.02,-.34,.28), "stance": .16, "step": Vector3(-.06,.03,.64), "back": Vector3(0,0,-.3), "turn": {"R": 4., "L": 46.},
		"grip": Vector3(-.06,-.06,.92), "blade": Vector3(.12,.42,1)},
	{"t": .418, "yaw": 32., "pitch": 22., "hip_yaw": 14., "look": .9, "hip": Vector3(-.03,-.44,.38), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(0,0,-.34), "turn": {"R": 2., "L": 48.},
		"grip": Vector3(.26,-.36,.72), "blade": Vector3(.76,-.2,.5)},
	{"t": .45, "yaw": 44., "pitch": 24., "hip_yaw": 20., "look": .9, "hip": Vector3(-.03,-.48,.40), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(0,0,-.34), "turn": {"R": 2., "L": 48.},
		"grip": Vector3(.42,-.46,.52), "blade": Vector3(.95,-.12,-.24)},
]
const KESA_HOLD := {"t": .68, "ease": .3, "yaw": 48., "pitch": 25., "hip_yaw": 21., "look": .9, "hip": Vector3(-.03,-.51,.41), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(0,0,-.34), "turn": {"R": 2., "L": 48.},
	"grip": Vector3(.44,-.48,.48), "blade": Vector3(.9,-.08,-.4)}
# The swallow's return: wound up low for an instant, then back up the way the first cut came, the left foot driving through.
const RETURN := [
	{"t": .49, "ease": .4, "yaw": 54., "pitch": 27., "hip_yaw": 24., "look": .9, "hip": Vector3(-.04,-.56,.40), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(0,0,-.34), "turn": {"R": 2., "L": 48.},
		"grip": Vector3(.44,-.46,.46), "blade": Vector3(.86,-.1,-.5)},
	{"t": .52, "yaw": 26., "pitch": 16., "hip_yaw": 4., "look": .9, "hip": Vector3(-.02,-.38,.46), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(.03,.1,.1), "turn": {"R": 4., "L": 30.},
		"grip": Vector3(.24,-.3,.78), "blade": Vector3(.85,-.1,.4)},
	{"t": .543, "yaw": -6., "pitch": 4., "hip_yaw": -10., "look": .9, "hip": Vector3(0,-.2,.56), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(.05,.08,.6), "turn": {"R": 14., "L": 12.},
		"grip": Vector3(-.06,.06,.94), "blade": Vector3(.3,.62,.85)},
	{"t": .566, "yaw": -30., "pitch": -6., "hip_yaw": -22., "look": .9, "hip": Vector3(.02,-.08,.64), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(.06,0,.98), "turn": {"R": 30., "L": 6.},
		"grip": Vector3(-.4,.42,.66), "blade": Vector3(-.36,.95,.42)},
	{"t": .60, "yaw": -46., "pitch": -11., "hip_yaw": -28., "look": .9, "hip": Vector3(.03,-.05,.66), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(.06,0,.98), "turn": {"R": 36., "L": 4.},
		"grip": Vector3(-.5,.52,.4), "blade": Vector3(-.62,.84,-.1)},
	{"t": .84, "ease": .3, "yaw": -50., "pitch": -12., "hip_yaw": -30., "look": .9, "hip": Vector3(.03,-.08,.66), "stance": .16, "step": Vector3(-.06,0,.74), "back": Vector3(.06,0,.98), "turn": {"R": 36., "L": 4.},
		"grip": Vector3(-.5,.52,.34), "blade": Vector3(-.64,.76,-.26)},
]
# The blood flicked off to the right, then home, after the skill poses; the cuts take only the way home. From a hold's end.
const FLICK := [
	{"t": .11, "ease": -1.6, "yaw": -6., "pitch": 8., "look": .9, "hip": Vector3(0,-.24,.2), "stance": .2, "step": Vector3(-.04,.04,.4), "back": Vector3(0,.04,-.1), "turn": {"R": 10., "L": 40.},
		"grip": Vector3(-.4,.1,.7), "blade": Vector3(-.2,.8,.6), "elbow": Vector3(-1,-.4,-.2), "one_hand": true},
	{"t": .16, "yaw": -22., "pitch": 9., "hip_yaw": -6., "look": .9, "hip": Vector3(0,-.28,.1), "stance": .22, "step": Vector3(-.02,0,.32), "back": Vector3(0,0,-.24), "turn": {"R": 12., "L": 48.},
		"grip": Vector3(-.86,-.5,.34), "blade": Vector3(-.8,-.16,.55), "elbow": Vector3(-1,-.5,-.4), "one_hand": true, "saya": true},
	{"t": .32, "ease": .3, "yaw": -24., "pitch": 9., "hip_yaw": -6., "look": .9, "hip": Vector3(0,-.29,.09), "stance": .22, "step": Vector3(-.02,0,.32), "back": Vector3(0,0,-.24), "turn": {"R": 12., "L": 48.},
		"grip": Vector3(-.88,-.52,.3), "blade": Vector3(-.84,-.17,.48), "elbow": Vector3(-1,-.5,-.4), "one_hand": true, "saya": true},
	{"t": .44, "ease": -1.4, "yaw": 0., "pitch": 7., "look": .9, "hip": Vector3(0,-.27,.04), "stance": .24, "step": Vector3(-.02,0,.28), "back": Vector3(0,0,-.26), "turn": {"R": 12., "L": 48.},
		"grip": Vector3(-.2,-.1,1.), "blade": Vector3(.7,.2,.1), "elbow": Vector3(-1,-.3,.2), "one_hand": true, "saya": true, "pull": .8},
	{"t": .52, "yaw": 12., "pitch": 8., "hip": Vector3(0,-.27,.02), "stance": .24, "step": Vector3(-.02,0,.28), "back": Vector3(0,0,-.26), "turn": {"R": 12., "L": 48.},
		"grip": Vector3(-.14,-.48,.86), "blade": Vector3(.5,-.3,-1), "elbow": Vector3(-1,-.2,.6), "one_hand": true, "saya": true, "pull": 1.},
]
const FLICK_TIME := .62
# The two-handed cuts go straight home without the flick. The swallow's return ends high and passes the front of the body,
# there at this time; the slanting cut ends low, by the scabbard.
const HOME_FRONT := .20
const SETTLE := .14
# Drawn into a half crouch behind the blade, slanted across the body from the right hip to the left of the face.
const GUARD_KEYS := [
	{"t": .0, "one_hand": true},
	{"t": .08, "hilt": true, "saya": true},
	{"t": .20, "ease": .5, "yaw": -16., "pitch": 9., "hip_yaw": -10., "look": .9, "hip": Vector3(0,-.32,-.05), "stance": .30, "step": Vector3(-.02,0,.26), "back": Vector3(0,0,-.28), "turn": {"R": 14., "L": 46.},
		"grip": Vector3(-.36,-.16,.86), "blade": Vector3(.86,.62,.12)},
]


## The clips: times worked out here, so that the parts can be tuned on their own.
static func clips() -> Dictionary:
	return {Gear.KT_IAI: _iai(false), IAI_DRAWN: _iai(true), Gear.KT_KESA: _two_handed(KESA + [KESA_HOLD], []),
		TSUBAME: _two_handed(KESA + RETURN, [FLICK[0].merged({"t": HOME_FRONT}, true)]), Gear.KT_GUARD: GUARD_KEYS,
		ROAR: _cast(Sword.CAST_ROAR), RAISE_UP: _cast(Sword.CAST_RAISE)}


## Sheathed: a short charge, the draw-cut, and the whirl home. With the blade out: the whirl home first, the charge, the
## cut, and back to the stance.
static func _iai(out: bool) -> Array:
	var keys := []
	if out:
		keys.append({"t": 0., "rest": true})
		_whirl_home(keys, .12)
		keys.append(COILED.merged({"t": _end(keys) + .07, "kamae": true, "ease": .6}))
	else:
		keys.append({"t": 0., "kamae": true})
		keys.append(COILED.merged({"t": .12, "kamae": true, "ease": .6}))
	var hip: Vector3 = COILED.hip
	keys.append(COILED.merged({"t": _end(keys) + CHARGE - .07, "kamae": true, "hip": hip + Vector3(0,-.05,-.03)}, true))
	_append(keys, DRAW_CUT, CUT_BODY)
	if out:
		keys.append({"t": _end(keys) + .30, "ease": -1.5, "rest": true})
	else:
		_whirl_home(keys, .13)
		keys.append({"t": _end(keys) + SETTLE, "kamae": true, "ease": .6})
	return keys


static func _whirl_home(keys: Array, reach: float) -> void:
	var hold := WHIRL_BODY.merged(WHIRL_HAND)
	keys.append(hold.merged({"t": _end(keys) + reach, "ease": -1.4, "whirl": true}))
	keys.append(hold.merged({"t": _end(keys) + WHIRL_TIME}))
	var from := _end(keys)
	_append(keys, HOME, WHIRL_BODY)
	keys.append(CROUCH.merged({"t": from + HOME_TIME, "ease": .5, "hilt": true, "saya": true}))


static func _cast(clip: String) -> Array:
	var keys := [{"t": 0., "kamae": true}, {"t": CAST_DRAW, "hilt": true, "saya": true}]
	# Without the stances at both ends.
	for raw: Dictionary in Sword.clips(false)[clip].slice(1, -1):
		var held := raw.duplicate()
		for part: String in ["shield", "shield_up"]: held.erase(part)
		keys.append(held.merged({"t": raw.t + CAST_DRAW, "one_hand": true, "free": true}, true))
	var from := _end(keys)
	for index: int in [3, 4]: keys.append(FLICK[index].merged({"t": from + FLICK[index].t - FLICK[2].t}, true))
	keys.append(CROUCH.merged({"t": from + FLICK_TIME - FLICK[2].t, "ease": .5, "hilt": true, "saya": true}))
	keys.append({"t": _end(keys) + SETTLE, "kamae": true, "ease": .6})
	return keys


static func _two_handed(cut: Array, front: Array) -> Array:
	var keys := RAISE + cut
	var from := _end(keys)
	_append(keys, front + [FLICK[3], FLICK[4]], {})
	keys.append(CROUCH.merged({"t": from + FLICK_TIME, "ease": .5, "hilt": true, "saya": true}))
	keys.append({"t": _end(keys) + SETTLE, "kamae": true, "ease": .6})
	return keys


static func _end(keys: Array) -> float:
	return keys[-1].t


## part's keys after the last one, their times counted from it.
static func _append(keys: Array, part: Array, base: Dictionary) -> void:
	var from := _end(keys)
	for key: Dictionary in part: keys.append(base.merged(key, true).merged({"t": from + key.t}, true))


## A key with the stance or the hilt pose filled in.
static func key(raw: Dictionary) -> Dictionary:
	if raw.get("kamae", false): raw = CROUCH.merged({"hilt": true, "saya": true}).merged(raw, true)
	return HILT.merged(raw, true) if raw.get("hilt", false) else raw


## How far a key pulls the scabbard in to the hilt.
static func pull(raw: Dictionary) -> float:
	return raw.get("pull", 1. if raw.get("hilt", false) else 0.)


## The spans of a clip's keys with the blade out of the scabbard.
static func drawn(keys: Array) -> Array:
	var spans := []
	var from := 0. if not keys.is_empty() and keys[0].get("rest", false) else INF
	for index in keys.size():
		var home: bool = key(keys[index]).get("hilt", false)
		if home and from < INF:
			spans.append(Vector2(from, keys[index].t))
			from = INF
		elif home and index + 1 < keys.size() and not key(keys[index + 1]).get("hilt", false):
			from = keys[index].t
	if from < INF: spans.append(Vector2(from, INF))
	return spans


## How far the whirl has turned the blade at time, radians.
static func whirl(keys: Array, time: float) -> float:
	for index in keys.size():
		if not keys[index].get("whirl", false): continue
		var way := clampf((time - keys[index].t) / WHIRL_TIME, 0., 1.)
		return fposmod(-TAU * WHIRL_TURNS * ease(way, .85), TAU) if way < 1. else 0.
	return 0.


## Where the level cut of a draw-cut, or a cut of the two-handed ones, begins.
static func _cut_start(keys: Array) -> float:
	for index in range(1, keys.size()):
		if keys[index - 1].get("kamae", false) and not key(keys[index]).get("hilt", false): return keys[index - 1].t
	return 0.


## Hits freeze only on contact; the swallow's connects with the return.
static func impacts() -> Dictionary:
	var iai := {"hit_stop": false, "hit_slow": true, "hit_hold": .22, "hit_tilt": 45., "hit_scale": 1.2}
	return {
		Gear.KT_IAI: iai.merged({"impact": _cut_start(_iai(false)) + .06}),
		IAI_DRAWN: iai.merged({"impact": _cut_start(_iai(true)) + .06}),
		Gear.KT_KESA: {"impact": .405, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_scale": 1.2},
		TSUBAME: {"impact": .55, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_tilt": 45., "hit_scale": 1.25},
	}


# The ink arcs along the tip's way: start, seconds to the full swing, center, the directions it starts and passes
# through, sweep (degrees), radius, width.
# The draw-cut's dips in front and to one side: level, a camera at eye height would only see its edge. A second one crosses it.
const IAI_ARCS := [
	[.02, .07, Vector3(-.05,.60,.2), Vector3(.9,-.12,-.4), Vector3(.40,-.30,.87), 235., 1.36, .95],
	[.045, .07, Vector3(-.05,.44,.22), Vector3(.9,-.32,-.3), Vector3(.32,.20,.92), 225., 1.22, .42],
]
const IAI_GLOW := .36
# And the line the edge leaves across the front, left to right: start, its left end, length, half width.
const IAI_LINE := [.05, Vector3(1.5,.46,1.0), 3.0, .11]
const KESA_ARC := [.35, .07, Vector3(.0,.5,.29), Vector3(-.71,.42,-.57), Vector3(-.36,.48,.8), 215., 1.2, .74]
const RETURN_ARC := [.498, .075, Vector3(.0,.55,.35), Vector3(.82,-.57,.03), Vector3(.24,.39,.89), 180., 1.24, .78]


static func slashes() -> Dictionary:
	var out := {Gear.KT_KESA: [_arc(KESA_ARC, 0.)], TSUBAME: [_arc(KESA_ARC, 0.), _arc(RETURN_ARC, 0.)]}
	for clip: String in [Gear.KT_IAI, IAI_DRAWN]:
		var keys := _iai(clip == IAI_DRAWN)
		var at := _cut_start(keys)
		var list := IAI_ARCS.map(func(spec: Array) -> SwordSlashProfile: return _arc(spec, at))
		var line := _arc(IAI_ARCS[0], at)
		line.start_time = at + IAI_LINE[0]
		line.swing_time = .05
		line.offset = IAI_LINE[1] + Vector3(0, .1, 0)
		line.rotation_degrees = Vector3(0, -90, 0)
		line.mesh = Sword._streak(IAI_LINE[2], IAI_LINE[3])
		list.append(line)
		for cut: SwordSlashProfile in list: cut.afterglow_time = IAI_GLOW
		for key: Dictionary in keys:
			if not key.get("whirl", false): continue
			for turn in WHIRL_TURNS:
				var ring := _arc([WHIRL_TIME / WHIRL_TURNS * turn, .1, Vector3(-.26,.82,.06), Vector3(0,0,-1), Vector3(0,0,-1).rotated(WHIRL_AXIS.normalized(), -PI * .5), 330., 1.02, .2], key.t)
				ring.afterglow_time = .1
				list.append(ring)
		out[clip] = list
	return out


static func _arc(spec: Array, at: float) -> SwordSlashProfile:
	var arc := SwordSlashProfile.new()
	arc.material = INK
	arc.start_time = at + spec[0]
	arc.swing_time = spec[1]
	arc.afterglow_time = .22
	arc.offset = spec[2] + Vector3(0, .1, 0) # MiniCombat.FX_DROP
	var x: Vector3 = spec[3].normalized()
	var y := x.cross(spec[4]).normalized()
	arc.rotation_degrees = Basis(x, y, x.cross(y)).get_euler() * 180. / PI
	arc.sweep_degrees = spec[5]
	arc.radius = spec[6]
	arc.width = spec[7]
	return arc
