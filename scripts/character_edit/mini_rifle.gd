extends RefCounted
## The mini body's rifle with its bayonet (mini_combat.gd): the shots, the kneeling shot, the stab, their hit times and ink
## effects. Coordinates are local to the actor, with +Z forward and -X the right hand's side.
## The rifle's frame (build_kingdom_rifle_katana.py): the palm on its grip at the origin, +Y to the muzzle, +X the way the
## trigger looks.
## Keys as mini_spear.gd's: "grip" the right palm in arm lengths from the middle of the shoulders, "blade" where the muzzle
## points; "down", the way the trigger looks (else the ground). Both hands hold it. A key without a blade is the stance. And:
## aim: 1 with the eye at the scope and the other one shut.
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const SHOT := "rifle/shot"
const TRIPLE := "rifle/triple_shot"
const HEAVY := "rifle/heavy_shot"
const THRUST := "rifle/thrust"
const ROAR := "rifle/cast_roar"
const RAISE := "rifle/cast_raise"
## From the palm to the point of the bayonet, and to the end of the butt.
const TIP := .8045
const FOOT := .1939
const MUZZLE := Vector3(-.0773, .6556, 0)
## The middle of the left fist under the wood behind the bayonet, and of a right one round the wood there.
const FORE := Vector3(-.030, .262, 0)
const WOOD := Vector3(-.050, .285, 0)
## Higher up, beside the bayonet: the middle of a fist round the barrel and its wood, and how high it can go.
const BARREL := -.069
const WOOD_TOP := .56
## What lies on a shoulder: the underside of the wood between the lever and the bayonet, sunk in as far as the shafts are;
## nearer to the palm than LEVER the lever lies there, which is lower.
const REST := Vector3(-.020, .275, 0)
const LEVER := Vector2(.027, .215)
## Where the thumbs look: the grip stands aslant, the wood lies along the barrel.
const GRIP_THUMB := Vector3(-.75, .66, 0)
const WOOD_THUMB := Vector3(0, 1, 0)

# --- The shots: the left foot ahead, the butt at the right shoulder, the head over it.
const AIM := {"yaw": -46., "hip_yaw": -20., "pitch": 5., "look": 1., "nod": 5., "tilt": 5., "hip": Vector3(0, -.12, 0), "stance": .24,
	"step": Vector3(0, 0, -.22), "back": Vector3(0, 0, .24), "turn": {"R": 48., "L": 10.},
	"grip": Vector3(-.20, .17, .52), "blade": Vector3(.02, 0, 1), "elbow": Vector3(-1, -.55, -.1), "elbow_l": Vector3(.5, -1, 0), "aim": 1.}
# Thrown back by the shot, the muzzle up.
const KICK := {"yaw": -50., "pitch": -3., "nod": 1., "hip": Vector3(0, -.12, -.08), "grip": Vector3(-.21, .19, .38), "blade": Vector3(.02, .13, 1)}
const SHOT_TIMES := [.32]
const TRIPLE_TIMES := [.24, .36, .48]

# --- 渾身の射撃: down on the right knee, a long aim, one shot that throws the whole body back.
const KNEEL := {"yaw": -40., "hip_yaw": -16., "pitch": 7., "look": 1., "nod": 4., "tilt": 5., "hip": Vector3(0, -.50, -.10), "stance": .10,
	"step": Vector3(-.04, .04, -.60), "back": Vector3(.04, 0, .40), "turn": {"R": 14., "L": 8.}, "tilt_R": 1., "point_R": 72.,
	"grip": Vector3(-.20, .17, .52), "blade": Vector3(.02, 0, 1), "elbow": Vector3(-1, -.55, -.1), "elbow_l": Vector3(.5, -1, 0), "aim": 1.}
const HEAVY_TIME := .98

# --- 突き: drawn back at the right hip, driven out level by the whole body.
const WIND := {"yaw": -52., "hip_yaw": -24., "pitch": 8., "look": .95, "hip": Vector3(.02, -.30, -.10), "stance": .26,
	"step": Vector3(0, 0, -.30), "back": Vector3(0, .05, .26), "turn": {"R": 48., "L": 8.},
	"grip": Vector3(-.52, -.44, -.10), "blade": Vector3(.18, .06, 1), "elbow": Vector3(-.7, .2, -1), "elbow_l": Vector3(1, -.9, 0)}
const LUNGE := {"yaw": -6., "hip_yaw": 0., "pitch": 17., "look": .9, "hip": Vector3(0, -.42, .40), "stance": .16,
	"step": Vector3(0, 0, -.40), "back": Vector3(.02, 0, .86), "turn": {"R": 42., "L": 4.},
	"grip": Vector3(-.10, -.20, .62), "blade": Vector3(.03, .03, 1), "elbow": Vector3(-1, -.5, -.2), "elbow_l": Vector3(1, -.9, 0)}
const THRUST_TIME := .15

# --- スキル発動: the one-handed sword's skill poses (mini_sword.gd); no blow, only mini_cast_fx.gd at CASTS' time. Gathering
# itself the body holds the rifle in both hands, the muzzle to the left (these blades, key by key); then the left one lets go.
const CASTS := {ROAR: Sword.CASTS[Sword.CAST_ROAR], RAISE: Sword.CASTS[Sword.CAST_RAISE]}
const GATHER := {ROAR: [Vector3(.80, .42, .42), Vector3(.86, .38, .30)], RAISE: [Vector3(.92, -.04, .30), Vector3(.95, -.08, .16)]}
const GATHER_ELBOW := Vector3(1, -.7, -.1)

## The clips' shots as [time, size of the flash] (mini_rifle_fx.gd).
const FLASHES := {
	SHOT: [[SHOT_TIMES[0], 1.]],
	TRIPLE: [[TRIPLE_TIMES[0], .85], [TRIPLE_TIMES[1], .85], [TRIPLE_TIMES[2], 1.]],
	HEAVY: [[HEAVY_TIME, 1.9]],
}


static func clips() -> Dictionary:
	var shot: Array = [{"t": 0.}, _key(AIM, {"t": .17, "ease": .5}), _key(AIM, {"t": SHOT_TIMES[0]})]
	_kick(shot, 1., .16)
	shot.append(_key(AIM, {"t": .62, "ease": .5}))
	shot.append({"t": .86, "ease": -1.5})
	var triple: Array = [{"t": 0.}, _key(AIM, {"t": .15, "ease": .5}), _key(AIM, {"t": TRIPLE_TIMES[0]})]
	for index in 3:
		_kick(triple, .7 if index < 2 else 1., .055 if index < 2 else .16)
		if index < 2: triple.append(_key(AIM, {"t": TRIPLE_TIMES[index + 1]}))
	triple.append(_key(AIM, {"t": .80, "ease": .5}))
	triple.append({"t": 1.04, "ease": -1.5})
	var out := {
		SHOT: shot,
		TRIPLE: triple,
		HEAVY: [
			{"t": 0.},
			_key(KNEEL, {"t": .26, "ease": -1.6, "grip": Vector3(-.24, -.02, .50), "blade": Vector3(.12, -.10, 1), "aim": 0.}),
			_key(KNEEL, {"t": .42, "ease": .5}),
			# Sinking into the aim until the shot goes off.
			_key(KNEEL, {"t": HEAVY_TIME, "ease": .6, "pitch": 9., "nod": 6., "hip": Vector3(0, -.52, -.08)}),
			_key(KNEEL, {"t": HEAVY_TIME + .05, "ease": .4, "yaw": -50., "pitch": -10., "nod": -4., "hip": Vector3(0, -.47, -.20),
				"grip": Vector3(-.24, .24, .28), "blade": Vector3(.02, .42, 1), "aim": 0.}),
			_key(KNEEL, {"t": HEAVY_TIME + .17, "ease": .5, "yaw": -51., "pitch": -11., "nod": -5., "hip": Vector3(0, -.46, -.22),
				"grip": Vector3(-.24, .25, .27), "blade": Vector3(.02, .46, 1), "aim": 0.}),
			_key(KNEEL, {"t": HEAVY_TIME + .42, "ease": -1.7, "grip": Vector3(-.22, .10, .50), "aim": 0.}),
			{"t": HEAVY_TIME + .80, "ease": -1.7},
		],
		THRUST: [
			{"t": 0.},
			_key(WIND, {"t": .10, "ease": .5}),
			_key(LUNGE, {"t": THRUST_TIME}),
			_key(LUNGE, {"t": THRUST_TIME + .13, "ease": .35, "hip": Vector3(0, -.44, .45), "pitch": 19.}),
			_key(WIND, {"t": THRUST_TIME + .28, "ease": -1.5, "hip": Vector3(0, -.22, 0), "yaw": -30., "hip_yaw": -12., "back": Vector3(0, .06, .30), "grip": Vector3(-.42, -.40, .10)}),
			{"t": THRUST_TIME + .44, "ease": .6},
		],
	}
	var sword: Dictionary = Sword.clips(false)
	for pair: Array in [[ROAR, Sword.CAST_ROAR], [RAISE, Sword.CAST_RAISE]]:
		out[pair[0]] = sword[pair[1]].duplicate()
		for index in 2: out[pair[0]][index + 1] = _key(out[pair[0]][index + 1], {"blade": GATHER[pair[0]][index], "elbow_l": GATHER_ELBOW})
	return out


static func _key(pose: Dictionary, own: Dictionary) -> Dictionary:
	return pose.merged(own, true)


## The recoil right after the shot in the last key, by strength, and the way back into the aim.
static func _kick(keys: Array, strength: float, back: float) -> void:
	var at: float = keys[-1].t
	var kicked := AIM.merged({"t": at + .025, "ease": .4}, true)
	for part: String in KICK: kicked[part] = lerp(AIM[part], KICK[part], strength)
	keys.append(kicked)
	keys.append(_key(AIM, {"t": at + .025 + back, "ease": -1.4}))


## A shot freezes only on contact, the three with the last one.
static func impacts() -> Dictionary:
	var hit := {"hit_stop": false, "hit_slow": true}
	return {
		SHOT: hit.merged({"impact": SHOT_TIMES[-1], "hit_hold": .10}),
		TRIPLE: hit.merged({"impact": TRIPLE_TIMES[-1], "hit_hold": .12, "hit_scale": 1.1}),
		HEAVY: hit.merged({"impact": HEAVY_TIME, "hit_hold": .22, "hit_scale": 1.6}),
		THRUST: hit.merged({"impact": THRUST_TIME, "hit_hold": .14, "hit_scale": 1.1, "melee": true}),
	}


## The streak of the stab, as the spear's.
static func slashes() -> Dictionary:
	var stab := SwordSlashProfile.new()
	stab.start_time = THRUST_TIME - .02
	stab.swing_time = .045
	stab.afterglow_time = .2
	stab.material = INK
	stab.offset = Vector3(0, .58, .78)
	stab.mesh = Sword._streak(1.15, .10)
	return {THRUST: [stab]}
