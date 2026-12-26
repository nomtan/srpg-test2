extends RefCounted
## The mini body's bare-handed fighting (mini_combat.gd): punches, kicks, skill poses, guard, hit times and ink effects.
## Coordinates are local to the actor, with +Z forward and -X the right side.
## Keys as SwordCombat's: "grip" the right fist and "grip_l" the left one, in arm lengths from the middle of the
## shoulders, "elbow" and "elbow_l" the way the elbows point; "step" and "back" the right and left foot in leg lengths;
## "revolution" as mini_greatsword.gd's. A key without a "grip" or an "arm" is the stance. And, per side:
## faces_R, faces_L: where the palm looks. open_R, open_L: 1 for an open hand.
## knee_R, knee_L: where the knee points. tilt_R, tilt_L: how far the foot follows the shin (0 flat on the ground, 1 a
## kicking one), point_R, point_L: its toes stretched, degrees.
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const Katana := preload("res://scripts/character_edit/mini_katana.gd")
const PUNCHES := "fists/double_punch"
const COMBO := "fists/combo"
const RUSH := "fists/six_rush"
const ROAR := "fists/cast_roar"
const RAISE := "fists/cast_raise"
const GUARD := "fists/guard"
const CASTS := {ROAR: Sword.CASTS[Sword.CAST_ROAR], RAISE: Sword.CASTS[Sword.CAST_RAISE]}

const FEET := {"stance": .18, "step": Vector3(0, 0, -.26), "back": Vector3(0, 0, .24), "turn": {"R": 44., "L": 10.}}
const COVER_R := {"grip": Vector3(-.28, .16, .66), "elbow": Vector3(-.7, -1, 0), "faces_R": Vector3(1, 0, -.2)}
const COVER_L := {"grip_l": Vector3(.28, .16, .66), "elbow_l": Vector3(.7, -1, 0), "faces_L": Vector3(-1, 0, -.2)}
# The parts of a blow: drawn back, and landed.
const JAB_WIND := {"yaw": 16., "hip_yaw": -6., "pitch": 6., "look": .95, "hip": Vector3(0, -.18, -.06), "grip_l": Vector3(.58, -.12, .20), "elbow_l": Vector3(.8, -.6, -1), "faces_L": Vector3(-1, -.2, 0)}
const JAB := {"yaw": -34., "hip_yaw": -18., "pitch": 9., "look": .95, "hip": Vector3(0, -.18, .20), "back": Vector3(0, 0, .46), "grip_l": Vector3(.06, .04, 1.24), "elbow_l": Vector3(1, -.6, 0), "faces_L": Vector3(0, -1, 0)}
const CROSS_WIND := {"yaw": -42., "hip_yaw": -20., "pitch": 8., "look": .95, "hip": Vector3(.01, -.20, .12), "back": Vector3(0, 0, .46), "grip": Vector3(-.62, -.08, .08), "elbow": Vector3(-.8, -.4, -1), "faces_R": Vector3(1, -.2, 0)}
const CROSS := {"yaw": 40., "hip_yaw": 26., "pitch": 13., "look": .95, "hip": Vector3(-.02, -.24, .34), "back": Vector3(0, 0, .52), "step": Vector3(0, .05, -.20), "turn": {"R": 6., "L": 14.},
	"grip": Vector3(-.02, .02, 1.26), "elbow": Vector3(-1, -.6, 0), "faces_R": Vector3(0, -1, 0)}
# The right leg swung round into the ribs, out to its full length, the left foot turned out under it.
const CHAMBER_R := {"yaw": 0., "hip_yaw": 24., "pitch": -4., "look": .95, "hip": Vector3(.05, -.06, .22), "step": Vector3(-.34, .84, .10), "back": Vector3(0, 0, .40), "turn": {"R": 0., "L": 46.},
	"knee_R": Vector3(-.5, .5, 1), "tilt_R": 1., "point_R": 40.}
const KICK_R := {"yaw": -16., "hip_yaw": 62., "pitch": -16., "roll": 8., "look": 1., "hip": Vector3(.05, .0, .34), "step": Vector3(.24, 1.46, 1.52), "back": Vector3(0, 0, .40), "turn": {"R": 0., "L": 74.},
	"knee_R": Vector3(1, .55, 0), "tilt_R": 1., "point_R": 48.}
# The left sole driven straight out.
const CHAMBER_L := {"yaw": -4., "hip_yaw": -8., "pitch": 2., "look": .95, "hip": Vector3(-.05, -.10, .28), "step": Vector3(0, 0, .06), "back": Vector3(-.10, 1.02, .52), "turn": {"R": 40., "L": 0.},
	"knee_L": Vector3(.15, .8, 1), "tilt_L": 1., "point_L": 0.}
const KICK_L := {"yaw": -12., "hip_yaw": -30., "pitch": -20., "look": .95, "hip": Vector3(-.05, -.04, .46), "step": Vector3(0, 0, .06), "back": Vector3(-.20, 1.20, 1.60), "turn": {"R": 58., "L": 0.},
	"knee_L": Vector3(.1, 1, .3), "tilt_L": 1., "point_L": 4.}
const OPEN_ARMS := {"grip": Vector3(-.66, .02, .40), "elbow": Vector3(-1, -.6, -.2), "grip_l": Vector3(.62, .06, .46), "elbow_l": Vector3(1, -.6, 0)}

const PUNCH_HITS := [.125, .235]
const COMBO_HITS := [.105, .185, .345]
const RUSH_HITS := [.095, .165, .285, .385, .500, .745]


static func clips() -> Dictionary:
	var out := {PUNCHES: _punches(), COMBO: _combo(), RUSH: _rush(), GUARD: _guard()}
	var sword: Dictionary = Sword.clips(false)
	for pair: Array in [[ROAR, Sword.CAST_ROAR], [RAISE, Sword.CAST_RAISE]]: out[pair[0]] = sword[pair[1]]
	return out


static func _pose(at: float, parts: Array, more := {}) -> Dictionary:
	var key := FEET.merged(COVER_R).merged(COVER_L)
	for part: Dictionary in parts: key.merge(part, true)
	# A fist holds nothing: which way its handle would look does not show.
	key.merge({"t": at, "blade": Vector3.UP, "blade_l": Vector3.UP}, true)
	key.merge(more, true)
	return key


## A blow: drawn back, landed at its time, and held.
static func _blow(keys: Array, at: float, wind: Array, land: Array, drive := .035, hold := .02) -> void:
	keys.append(_pose(at - drive, wind, {"ease": .6 if keys.size() == 1 else -1.3}))
	keys.append(_pose(at, land))
	keys.append(_pose(at + hold, land, {"ease": .5}))


static func _home(keys: Array, seconds: float, from: Vector3) -> void:
	var at: float = keys[-1].t
	keys.append(_pose(at + seconds * .5, [], {"ease": -1.4, "hip": from, "yaw": -8., "hip_yaw": -10., "pitch": 6., "look": .9, "back": Vector3(0, .06, .34)}))
	keys.append({"t": at + seconds, "ease": .6})


static func _punches() -> Array:
	var keys := [{"t": 0.}]
	_blow(keys, PUNCH_HITS[0], [JAB_WIND], [JAB], .05)
	_blow(keys, PUNCH_HITS[1], [CROSS_WIND], [CROSS], .05, .12)
	_home(keys, .26, Vector3(0, -.18, .08))
	return keys


static func _combo() -> Array:
	var keys := [{"t": 0.}]
	_blow(keys, COMBO_HITS[0], [JAB_WIND], [JAB])
	_blow(keys, COMBO_HITS[1], [CROSS_WIND], [CROSS])
	_blow(keys, COMBO_HITS[2], [CHAMBER_R, OPEN_ARMS], [KICK_R, OPEN_ARMS], .06, .12)
	keys.append(_pose(keys[-1].t + .09, [CHAMBER_R], {"ease": -1.3, "hip": Vector3(.04, -.10, .24)}))
	_home(keys, .26, Vector3(0, -.18, .10))
	return keys


## Jab, cross, right kick, left straight, left front kick, and a leaping spin round into the last kick.
static func _rush() -> Array:
	var keys := [{"t": 0.}]
	_blow(keys, RUSH_HITS[0], [JAB_WIND], [JAB], .035, .012)
	_blow(keys, RUSH_HITS[1], [CROSS_WIND], [CROSS], .035, .012)
	_blow(keys, RUSH_HITS[2], [CHAMBER_R, OPEN_ARMS], [KICK_R, OPEN_ARMS], .045, .02)
	_blow(keys, RUSH_HITS[3], [JAB_WIND, {"hip": Vector3(0, -.18, .16)}], [JAB, {"hip": Vector3(0, -.20, .34), "back": Vector3(0, 0, .60)}], .035, .015)
	_blow(keys, RUSH_HITS[4], [CHAMBER_L], [KICK_L, OPEN_ARMS], .05, .02)
	for key: Dictionary in keys: key.revolution = 0.
	var last: float = RUSH_HITS[5]
	# Down on both feet and wound up, then off the ground, once round, the leg out for the second half.
	keys.append(_pose(last - .165, [], {"ease": -1.3, "revolution": -14., "yaw": -30., "hip_yaw": -18., "pitch": 14., "look": .9, "hip": Vector3(0, -.42, .20), "step": Vector3(0, 0, -.10), "back": Vector3(0, 0, .44),
		"grip": Vector3(-.60, -.20, .20), "grip_l": Vector3(.10, -.10, .70)}))
	keys.append(_pose(last - .11, [OPEN_ARMS], {"revolution": 90., "yaw": 10., "hip_yaw": 10., "pitch": 4., "look": .9, "hip": Vector3(0, .24, .22), "step": Vector3(-.10, .70, .06), "back": Vector3(0, .40, .20),
		"knee_R": Vector3(-.4, .5, 1), "tilt_R": 1., "point_R": 40., "tilt_L": .6, "point_L": 30.}))
	var air := {"hip": Vector3(.02, .42, .30), "back": Vector3(.05, .66, .12), "step": Vector3(.08, 1.66, 1.56), "tilt_L": .8, "point_L": 30., "pitch": -10.}
	keys.append(_pose(last - .045, [KICK_R, OPEN_ARMS, air], {"revolution": 240., "step": Vector3(-.40, 1.44, 1.08)}))
	keys.append(_pose(last, [KICK_R, OPEN_ARMS, air], {"revolution": 360.}))
	keys.append(_pose(last + .06, [KICK_R, OPEN_ARMS, air], {"ease": .5, "revolution": 396., "hip": Vector3(.02, .32, .30)}))
	keys.append(_pose(last + .17, [], {"revolution": 372., "yaw": 10., "hip_yaw": 0., "pitch": 16., "look": .9, "hip": Vector3(0, -.44, .16), "stance": .30, "back": Vector3(0, 0, .34),
		"grip": Vector3(-.56, -.10, .44), "grip_l": Vector3(.40, -.02, .66)}))
	keys.append(_pose(last + .29, [], {"ease": .4, "revolution": 362., "yaw": 0., "hip_yaw": -6., "pitch": 14., "look": .9, "hip": Vector3(0, -.42, .12), "stance": .30, "back": Vector3(0, 0, .34),
		"grip": Vector3(-.50, -.06, .50), "grip_l": Vector3(.36, .0, .70)}))
	keys.append({"t": last + .47, "ease": -1.4, "revolution": 360.})
	return keys


## Both forearms closed before the face, low behind them.
static func _guard() -> Array:
	return [{"t": 0.}, _pose(.10, [], {"ease": .5, "yaw": -8., "hip_yaw": -12., "pitch": 14., "look": .9, "nod": 8., "hip": Vector3(0, -.32, -.06), "stance": .26,
		"grip": Vector3(-.13, .16, .78), "elbow": Vector3(-.35, -1, .2), "faces_R": Vector3(.3, 0, -1),
		"grip_l": Vector3(.13, .16, .78), "elbow_l": Vector3(.35, -1, .2), "faces_L": Vector3(-.3, 0, -1)})]


## Hits freeze only on contact; a combination connects with its last blow.
static func impacts() -> Dictionary:
	var hit := {"hit_stop": false, "hit_slow": true}
	return {
		PUNCHES: hit.merged({"impact": PUNCH_HITS[-1], "hit_hold": .12, "hit_scale": 1.}),
		COMBO: hit.merged({"impact": COMBO_HITS[-1], "hit_hold": .16, "hit_tilt": 20., "hit_scale": 1.2}),
		RUSH: hit.merged({"impact": RUSH_HITS[-1], "hit_hold": .22, "hit_tilt": 20., "hit_scale": 1.4}),
	}


# A punch's streak from the shoulder's side: center of its near end, length, half width.
const JAB_STREAK := [Vector3(.02, .60, .30), .50, .055]
const CROSS_STREAK := [Vector3(-.01, .60, .34), .66, .08]
const SOLE_STREAK := [Vector3(0, .42, .40), .62, .09]
# As mini_katana.gd's arcs: start before the hit, seconds, center, the directions it starts and passes through, sweep, radius, width.
const KICK_ARC := [-.045, .07, Vector3(.0, .40, .12), Vector3(-1, .22, -.1), Vector3(-.4, -.30, 1), 175., .62, .28]
const SPIN_ARC := [-.10, .11, Vector3(.0, .56, .10), Vector3(.4, .28, -1), Vector3(-1, .02, .1), 320., .70, .34]


static func slashes() -> Dictionary:
	return {
		PUNCHES: [_streak(PUNCH_HITS[0], JAB_STREAK), _streak(PUNCH_HITS[1], CROSS_STREAK)],
		COMBO: [_streak(COMBO_HITS[0], JAB_STREAK), _streak(COMBO_HITS[1], CROSS_STREAK), Katana._arc(KICK_ARC, COMBO_HITS[2])],
		RUSH: [_streak(RUSH_HITS[0], JAB_STREAK), _streak(RUSH_HITS[1], CROSS_STREAK), Katana._arc(KICK_ARC, RUSH_HITS[2]),
			_streak(RUSH_HITS[3], JAB_STREAK), _streak(RUSH_HITS[4], SOLE_STREAK), Katana._arc(SPIN_ARC, RUSH_HITS[5])],
	}


static func _streak(at: float, spec: Array) -> SwordSlashProfile:
	var streak := SwordSlashProfile.new()
	streak.material = Katana.INK
	streak.start_time = at - .02
	streak.swing_time = .04
	streak.afterglow_time = .14
	streak.offset = spec[0] + Vector3(0, .1, 0) # MiniCombat.FX_DROP
	streak.mesh = Sword._streak(spec[1], spec[2])
	return streak
