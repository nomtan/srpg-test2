extends "res://scripts/monster_edit/monster_fx.gd"
## The orc mage's effects: the fire over his left palm, the bolt he throws of it, the ring of it that rises where he
## rams his staff into the ground. The skill has the human sword's light, its pillar standing on the staff.
## The clips of his other stances (<clip>_shoulder, <clip>_tilt) go off alike.
## Cues, frames as in enemy_orc_mage.py: monster_fx.gd's, and
## bolt [the frame it leaves the palm], curse [the frame the staff strikes, seed].
const CastFx := preload("res://scripts/character_edit/mini_cast_fx.gd")
const STANCES := ["", "_shoulder", "_tilt"]
const BLOWS := {
	"attack": [["dust", 17, "LeftFoot", .7], ["hit", 20, "RightHand", Vector3(.06, -.10, .52), .8]],
	"attack_fire": [["dust", 27, "LeftFoot", .7], ["bolt", 27]],
	"attack_curse": [["curse", 23, 5]],
	"death": [["dust", 50, "LeftArm", 1.2], ["dust", 50, "RightArm", 1.2], ["dust", 50, "Head", 1.3]],
}
## The frame the skill breaks out (SKILL_BURST).
const BURST_FRAME := 24
const FIRE := Color(1., .70, .34)
const FIRE_PALE := Color(1., .95, .70)
const FIRE_DARK := Color(.72, .36, .13)
## How big the fire over the palm is, by clip: [frame, size] from one to the next; elsewhere it burns at 1.
const PALM := {
	"attack_fire": [[0, 1.], [8, 1.1], [22, 2.1], [26.9, 2.3], [27, 0.], [40, 0.], [54, 1.]],
	"attack_curse": [[0, 1.], [20, 1.5], [23, .5], [30, 1.3], [60, 1.2], [76, 1.]],
	"attack_skill": [[0, 1.], [20, .6], [24, 2.4], [48, 2.], [68, 1.]],
	"guard": [[0, 1.], [8, .6]],
	"hit": [[0, 1.], [4, .4], [18, 1.]],
	"death": [[0, 1.], [20, .7], [36, 0.]],
}
## The middle of the palm in the hand's bone space is found at rest: this far from the wrist, in the model's space.
const PALM_AT := Vector3(.08, .065, .075)
## The bolt: how far it flies, how long, and how long its burst lasts (seconds).
const BOLT_FAR := 1.65
const BOLT_TIME := .34
const BOLT_BURST := .50
## The ring of fires: how many, how far out, how long each burns.
const SOULS := 10
const SOUL_FAR := .92
const SOUL_TIME := .95

var roar: Node3D
var _palm := Vector3.ZERO # in the left hand's own space


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	cues = {}
	for clip: String in BLOWS:
		for stance: String in STANCES:
			cues[clip + stance] = BLOWS[clip].duplicate(true)
			for cue: Array in cues[clip + stance]: cue[1] = when(cue[1])
	var rest := rig.get_bone_global_rest(rig.find_bone("LeftHand"))
	_palm = rest.affine_inverse() * (rest.origin + PALM_AT)
	roar = CastFx.new()
	roar.name = "Roar"
	roar.player = player
	roar.sword = sword
	for stance: String in STANCES: roar.bursts["attack_skill" + stance] = when(BURST_FRAME)
	add_child(roar)


func _process(delta: float) -> void:
	super._process(delta)
	roar.reach = reach
	if player == null: return
	# After its last frame a clip is no longer playing, but its last pose stays.
	var clip := String(player.assigned_animation)
	if clip.begins_with("attack_skill"): roar.pillar_clip = clip
	var size := palm_size(clip, player.current_animation_position if player.is_playing() else INF)
	if size < .02: return
	var camera := get_viewport().get_camera_3d()
	if camera: _eye = global_basis.orthonormalized().inverse() * camera.global_basis.orthonormalized()
	var at := palm()
	for paint: StandardMaterial3D in [_ink, _glow]:
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
		for i in 3: _vertex(Vector3.ZERO, Color(0, 0, 0, 0))
		_flame(at, .17 * sqrt(size), .055 * sqrt(size), 1., 3, paint == _glow)
		_surface.surface_end()


func palm() -> Vector3:
	return _place("LeftHand") * _palm


static func palm_size(clip: String, time: float) -> float:
	for stance: String in STANCES.slice(1): clip = clip.trim_suffix(stance)
	if not PALM.has(clip): return 1.
	var keys: Array = PALM[clip]
	for index in range(1, keys.size()):
		var from := when(keys[index - 1][0])
		var to := when(keys[index][0])
		if time <= to: return lerpf(keys[index - 1][1], keys[index][1], clampf((time - from) / maxf(to - from, .0001), 0., 1.))
	return keys[-1][1]


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	var age: float = time - cue[1]
	if age < 0.: return
	match cue[0]:
		"bolt":
			if not _started.has(index): _started[index] = palm()
			_bolt(_started[index], age, glow)
		"curse":
			if not _started.has(index):
				var foot := sword.transform * Vector3(0, -.48, 0)
				_started[index] = Vector3(foot.x, 0., foot.z)
			_curse(_started[index], age, cue[2], glow)
		_: super._cue(index, cue, time, glow)


## A tongue of fire facing the camera, its foot at `at`: a dark rim, orange, and a pale heart; sparks break off its top.
func _flame(at: Vector3, height: float, width: float, power: float, seed_value: int, glow: bool) -> void:
	var now := Time.get_ticks_msec() * .001 * player.speed_scale + seed_value * 1.7
	if glow: _puff(at + Vector3.UP * height * .35, height * .95, Color(FIRE, .30 * power))
	for layer: Array in ([[1.22, 1.10, FIRE_DARK, .75]] if not glow else [[1., 1., FIRE, .95], [.55, .58, FIRE_PALE, 1.]]):
		var tall: float = height * layer[1]
		var wide: float = width * layer[0]
		var left: Array[Vector3] = []
		var right: Array[Vector3] = []
		for step in 11:
			var up := step / 10.
			# Round below, drawn out to a point above, licking from side to side.
			var half := wide * (sqrt(up * 4.) if up < .25 else pow(1. - (up - .25) / .75, 1.25))
			var sway := sin(now * 9. - up * 5.) * width * .55 * up * up + sin(now * 5.3 - up * 3.) * width * .3 * up
			var middle: Vector3 = at + Vector3.UP * (tall * up - height * .06 * (layer[1] - 1.)) + _eye.x * sway
			left.append(middle - _eye.x * half)
			right.append(middle + _eye.x * half)
		for step in 10:
			var color := Color(layer[2], layer[3] * power)
			_quad(left[step], right[step], left[step + 1], right[step + 1], color, color, color, color)
	if not glow: return
	for spark in 3:
		var way := fposmod(now * .9 + spark / 3., 1.)
		var drift := sin(now * 3. + spark * 2.1) * width
		_puff(at + Vector3.UP * height * (.7 + .8 * way) + _eye.x * drift, height * .07 * (1. - way), Color(FIRE_PALE, power * (1. - way)))


func _bolt(from: Vector3, age: float, glow: bool) -> void:
	var aim := Vector3(0, .42, from.z + BOLT_FAR)
	if age < BOLT_TIME:
		var head := from.lerp(aim, age / BOLT_TIME)
		var back := (from - aim).normalized()
		for index in 14:
			# The tail only reaches back to the palm.
			var behind := minf(index * .045, head.distance_to(from))
			var at := head + back * behind + Vector3.UP * sin(age * 40. - index * .8) * .012 * index * .3
			var radius := .105 * (1. - index / 15.)
			if not glow: _puff(at, radius * 1.5, Color(FIRE_DARK, .55 * (1. - index / 14.)))
			else: _puff(at, radius * 1.15, Color(FIRE, .85 * (1. - index / 14.)))
		if glow:
			_puff(head, .10, Color(FIRE_PALE, 1.))
			_puff(head, .06, Color(1, 1, 1, 1))
			_skull(head + Vector3.UP * .01, .062, 1.)
		return
	var way := (age - BOLT_TIME) / BOLT_BURST
	if way >= 1.: return
	var fade := 1. - way
	var open := 1. - pow(fade, 3.)
	_ring(Vector3(aim.x, .012, aim.z), Vector3.RIGHT, Vector3.BACK, lerpf(.1, .55, open), .10 * fade, fade, glow)
	if glow: _puff(aim, .34 * (1. - way * .4), Color(FIRE_PALE, fade * fade))
	for index in 9:
		var turn := index * TAU / 9.
		var out := Vector3(sin(turn), .15 + .2 * (index % 3), cos(turn))
		var at := aim + out * .36 * open
		_puff(at, (.13 if glow else .17) * (1. - way * .6), Color(FIRE if glow else FIRE_DARK, .8 * fade))


## Light runs out over the ground from the staff's foot, and the dead rise along it as flames with faces.
func _curse(at: Vector3, age: float, seed_value: int, glow: bool) -> void:
	if age < .5: _wall(at, age / .5, 1.15, seed_value, glow, .5)
	var centre := Vector3(0, 0, .02)
	var fade := clampf((1.35 - age) / .4, 0., 1.)
	if fade > 0. and glow:
		var grown := 1. - pow(1. - clampf(age / .3, 0., 1.), 3.)
		for spec: Array in [[SOUL_FAR, .05], [SOUL_FAR * .72, .03]]:
			for i in 48:
				var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / 48.)
				var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / 48.)
				var outer: float = spec[0] * grown
				var inner: float = outer - spec[1]
				var lift := Vector3.UP * .012
				_quad(centre + a * inner + lift, centre + a * outer + lift, centre + b * inner + lift, centre + b * outer + lift,
					Color(FIRE, .2 * fade), Color(FIRE_PALE, .9 * fade), Color(FIRE, .2 * fade), Color(FIRE_PALE, .9 * fade))
	for index in SOULS:
		var way := (age - .10 - (index % 5) * .045) / SOUL_TIME
		if way <= 0. or way >= 1.: continue
		var spot := centre + Vector3.BACK.rotated(Vector3.UP, (index + .5) * TAU / SOULS) * SOUL_FAR * .86
		var grow := minf(way / .18, 1.) * (1. - smoothstep(.65, 1., way))
		if grow < .03: continue
		_flame(spot + Vector3.UP * .22 * way, .44 * grow, .115 * grow, minf(grow * 1.5, 1.), 20 + index, glow)
		if glow: _skull(spot + Vector3.UP * (.22 * way + .15 * grow), .075 * grow, grow)


## A skull drawn on the fire: a pale head, sockets, a nose and teeth.
func _skull(at: Vector3, size: float, power: float) -> void:
	var near := at + _eye.z * .03
	var bone := Color(.97, 1., .86, power)
	var dark := Color(FIRE_DARK.darkened(.65), power)
	_disc(near + _eye.y * size * .15, size, size * .88, bone)
	_disc(near - _eye.y * size * .62, size * .58, size * .42, bone)
	near += _eye.z * .004
	for side: float in [-1., 1.]: _disc(near + _eye.x * size * .40 * side, size * .27, size * .30, dark)
	_disc(near - _eye.y * size * .36, size * .09, size * .14, dark)
	for tooth: float in [-.26, 0., .26]: _disc(near + _eye.x * size * tooth - _eye.y * size * .80, size * .04, size * .17, dark)


func _disc(at: Vector3, wide: float, tall: float, color: Color) -> void:
	for i in 14:
		_vertex(at, color)
		for k: int in [i, i + 1]: _vertex(at + _eye.x * cos(k * TAU / 14.) * wide + _eye.y * sin(k * TAU / 14.) * tall, color)
