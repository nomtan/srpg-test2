extends "res://scripts/monster_edit/monster_fx.gd"
## The effects of Zaifer's second form: the ink slash of the human's one-handed sword (mini_sword.gd) along the way the claw
## and the scythe go, the ground torn up under them, and the violet beam out of its mouth.
## Times in the seconds of enemy_zaifer2.py, lengths in the model's units (one is 14 m on the field).
const Bands := preload("res://scripts/monster_edit/bear_claude_fx.gd")
## Clip -> [which arm, from, to]: the blow that sweeps that half of the field.
const SWEEPS := {"attack": ["Right", .80, 1.07], "attack_left": ["Left", .80, 1.07]}
## The slash's inner and outer edge, from the shoulder (0) to the point of the claw or the scythe (1).
const EDGE := [.40, 1.06]
const SAMPLES := 20
## Places along a sweep where the ground is torn up, once the point is this low.
const TORN := 12
const LOW := .07
const TORN_TIME := .75
## enemy_zaifer2.py FIRE and CEASE: when the beam leaves the mouth, and stops.
const FIRE := 1.42
const CEASE := 2.90
const GATHER_FROM := .35
## Its length, half its width, and seconds it takes to shoot out and to thin away.
const BEAM := 1.5
const GIRTH := .135
const SHOOT := .14
const THIN := .30
const STEPS := 28
const DEEP := Color(.16, .02, .34)
const VIOLET := Color(.56, .13, .98)
const PINK := Color(.93, .42, 1.)
const CORE := Color(1., .95, 1.)
const CLOD := Color(.36, .30, .26)

var _length := {} # hand bone -> how far from it the point is


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	cues = {"attack_beam": [["gather", at(GATHER_FROM), at(FIRE)], ["beam", at(FIRE), at(CEASE)]],
		"death": [["torn", at(2.55), Vector3(-.12, 0, .55), 2.2], ["torn", at(2.62), Vector3(.16, 0, .62), 2.4], ["torn", at(2.75), Vector3(0, 0, .80), 2.6]]}
	for side: String in ["Right", "Left"]:
		# The hand's bone ends in the point.
		var skin: MeshInstance3D = rig.find_children("*", "MeshInstance3D", true, false)[0]
		_length[side] = _far_end(skin, side + ("Hand" if side == "Right" else "ForeArm"), rig.find_bone(side + "Hand"))
	var profiles := {}
	for clip: String in SWEEPS:
		profiles[clip] = [_sweep_slash(clip)]
		cues[clip] = _furrow(clip)
	player.seek(0., true)
	player.stop()
	_slashes = SlashPlayer.new()
	_slashes.name = "Slashes"
	add_child(_slashes)
	_slashes.setup(player, self, profiles, {})


## The clips are exported from frame 1 of 60 a second.
static func at(seconds: float) -> float:
	return seconds + 1. / 60.


## How far along the bone `from` the skin that moves with `bone` reaches, at rest.
func _far_end(skin: MeshInstance3D, bone: String, from: int) -> float:
	var arrays := skin.mesh.surface_get_arrays(0)
	var places: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var shares: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var each := bones.size() / places.size()
	var bind := -1
	for index in skin.skin.get_bind_count():
		if skin.skin.get_bind_name(index) == bone or skin.skin.get_bind_bone(index) == rig.find_bone(bone): bind = index
	var into := rig.get_bone_global_rest(from).affine_inverse()
	var far := 0.
	for index in places.size():
		for k in each:
			if bones[index * each + k] == bind and shares[index * each + k] > .5: far = maxf(far, (into * places[index]).y)
	return far


## The point of the claw or the scythe, as the skeleton stands now.
func point(side: String) -> Vector3:
	return _place(side + "Hand") * Vector3(0, _length[side], 0)


func _show(clip: String, time: float) -> void:
	player.play(clip, 0.)
	player.seek(time, true)


func _sweep_slash(clip: String) -> SwordSlashProfile:
	var side: String = SWEEPS[clip][0]
	var from: float = SWEEPS[clip][1]
	var lasts: float = SWEEPS[clip][2] - from
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	for k in range(-1, SAMPLES + 2):
		_show(clip, at(from + lasts * k / SAMPLES))
		var shoulder := _place(side + "Arm").origin
		var arm := point(side) - shoulder
		inner.append(shoulder + arm * EDGE[0])
		outer.append(shoulder + arm * EDGE[1])
	var slash: SwordSlashProfile = Sword.SLASH_ARC.duplicate()
	slash.offset = Vector3.ZERO
	slash.rotation_degrees = Vector3.ZERO
	slash.start_time = at(from)
	slash.swing_time = lasts
	slash.mesh = Bands._ribbon(Bands._along(inner), Bands._along(outer))
	return slash


## Where the point drags over the ground: earth thrown up, one place after the other.
func _furrow(clip: String) -> Array:
	var torn := []
	for k in TORN:
		var time := lerpf(SWEEPS[clip][1], SWEEPS[clip][2], (k + .5) / TORN)
		_show(clip, at(time))
		var spot := point(SWEEPS[clip][0])
		if spot.y < LOW: torn.append(["torn", at(time), Vector3(spot.x, 0, spot.z), 1.2])
	return torn


func _mouth() -> Vector3:
	return (_place("Head") * Vector3(0, .15, 0)).lerp(_place("Jaw") * Vector3(0, .12, 0), .5)


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	var age: float = time - cue[1]
	if age < 0.: return
	match cue[0]:
		"torn":
			if age < TORN_TIME: _torn(cue[2], age, cue[3], index, glow)
		"gather":
			if time < cue[2]: _gathering(age / (cue[2] - cue[1]), age, glow)
		"beam":
			if time < cue[2] + THIN: _beam(age, cue[2] - cue[1], glow)
		_: super._cue(index, cue, time, glow)


## Dust and clods out of the ground.
func _torn(spot: Vector3, age: float, size: float, index: int, glow: bool) -> void:
	var way := age / TORN_TIME
	if glow: _dust(spot, way, size, index, true)
	# Opaque things go into the first of the two passes.
	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + index
	for i in 12:
		var throw := Vector3(rng.randf_range(-.35, .35), rng.randf_range(.45, 1.1), rng.randf_range(-.1, .55)) * size * .55
		var clod := spot + throw * age + Vector3.DOWN * 1.5 * age * age
		var half := rng.randf_range(.008, .019) * size * (1. - way * way)
		var spin := age * rng.randf_range(-14., 14.) + i
		var tone := CLOD.darkened(rng.randf_range(0., .5))
		if clod.y < 0. or glow: continue
		# Three-cornered splinters of the ground, turned to the eye.
		var corners: Array[Vector3] = []
		for corner in 3: corners.append(clod + _eye * Vector3(cos(spin + corner * 2.1), sin(spin + corner * 2.1) * .7, 0) * half)
		for corner in 3: _vertex(corners[corner], tone if corner else tone.lightened(.25))


## Light drawn in from all round to an orb between the jaws.
func _gathering(way: float, age: float, glow: bool) -> void:
	var mouth := _mouth()
	var size := lerpf(.02, .115, way * way) * (1. + .07 * sin(age * 47.))
	if glow:
		_puff(mouth, size * 2.4, Color(VIOLET, .55 * way + .15))
		_puff(mouth, size * 1.35, Color(PINK, .9))
		_puff(mouth, size * .85, Color(CORE, 1.))
		_puff(mouth, size * .6, Color(CORE, 1.))
	else: _puff(mouth, size * 3., Color(DEEP, .55 * way + .1))
	for i in 34:
		var rng := RandomNumberGenerator.new()
		# Each streak comes in again and again, from elsewhere every time.
		var beat := age / .42 + i / 34.
		rng.seed = i * 131 + int(beat) * 17
		var along := fposmod(beat, 1.)
		var out := Vector3(rng.randf_range(-1., 1.), rng.randf_range(-.35, 1.), rng.randf_range(-.1, 1.)).normalized()
		var far := rng.randf_range(.35, .62) * (.6 + .4 * way)
		var head := mouth + out * far * (1. - along * along)
		var tail := head + out * .16 * sin(along * PI)
		var side := out.cross(_eye.z).normalized() * .008 * (.5 + way)
		if glow: _sliver(head, tail, side * 1.6, Color(PINK.lerp(CORE, rng.randf() * .6), sin(along * PI)))
		else: _blade(head, tail, side * .6, Color(DEEP, .6 * sin(along * PI)))


## The beam: straight ahead and a little down, so that it runs along the ground.
func _beam(age: float, lasts: float, glow: bool) -> void:
	var mouth := _mouth()
	var shot := 1. - pow(1. - clampf(age / SHOOT, 0., 1.), 2.)
	var over := clampf((age - lasts) / THIN, 0., 1.)
	var power := 1. - over * over
	var reach_out := BEAM * shot
	var ahead := Vector3(0, minf(.085 - mouth.y, 0.) / BEAM, 1.).normalized()
	var x := ahead.cross(Vector3.UP).normalized()
	var y := x.cross(ahead)
	# Turned to the eye; seen from right ahead its cross sections carry it.
	var across := ahead.cross(_eye.z)
	across = across.normalized() if across.length() > .05 else x
	var full := GIRTH * (1. - .85 * over) * (1. + .30 * exp(-age * 7.))
	# How wide it is along its way: narrow between the jaws, blunt at the far end.
	var wide := func(s: float) -> float:
		var tremble := 1. + .05 * sin(s * 37. - age * 61.) + .035 * sin(s * 83. - age * 97.)
		return full * lerpf(.62, 1., smoothstep(0., .22, s)) * sqrt(maxf(1. - pow(maxf(s - .93, 0.) / .075, 2.), 0.)) * tremble
	# Light on the ground under it, and the ground scorched.
	for step in STEPS:
		var a := float(step) / STEPS
		var b := float(step + 1) / STEPS
		var near := _under(mouth + ahead * reach_out * a)
		var next := _under(mouth + ahead * reach_out * b)
		var tone := Color(VIOLET, .55 * power) if glow else Color(DEEP, .75 * power)
		var spread := 2.0 if glow else 1.35
		for way: float in [-1., 1.]:
			_quad(near, near + x * way * wide.call(a) * spread, next, next + x * way * wide.call(b) * spread, tone, Color(tone, 0.), tone, Color(tone, 0.))
	# [how wide, how far out it is solid, color], from the outside in.
	var layers := [[1.55, .62, Color(DEEP, .50)]] if not glow else [[1.45, .30, Color(VIOLET, .60)], [1.08, .74, Color(VIOLET, .95)], [.82, .70, Color(PINK, 1.)], [.58, .72, Color(CORE, 1.)]]
	for layer: Array in layers:
		var tone := Color(layer[2], layer[2].a * power)
		for step in STEPS:
			var a := float(step) / STEPS
			var b := float(step + 1) / STEPS
			var near := mouth + ahead * reach_out * a
			var next := mouth + ahead * reach_out * b
			var na: float = wide.call(a) * layer[0]
			var nb: float = wide.call(b) * layer[0]
			_quad(near - across * na * layer[1], near + across * na * layer[1], next - across * nb * layer[1], next + across * nb * layer[1], tone, tone, tone, tone)
			for way: float in [-1., 1.]:
				_quad(near + across * way * na * layer[1], near + across * way * na, next + across * way * nb * layer[1], next + across * way * nb, tone, Color(tone, 0.), tone, Color(tone, 0.))
		# Its two ends, round.
		if glow:
			for end: float in [0., .93]: _puff(mouth + ahead * reach_out * end, wide.call(end) * layer[0] * 1.12, tone)
	if glow:
		_puff(mouth, full * 2.1, Color(PINK, .35 * power))
		_puff(mouth, full * .95, Color(CORE, power))
	# Rings running down it.
	for ring in 9:
		var s := fposmod(ring / 9. + age * 1.9, 1.)
		var radius: float = wide.call(s) * (1.25 + .55 * s)
		_hoop(mouth + ahead * reach_out * s, x, y, radius, radius * .16, Color(PINK, .55 * power * sin(s * PI)) if glow else Color(DEEP, .25 * power * sin(s * PI)))
	# Ragged strands of light winding round it, seen on its near side.
	for strand in 4:
		var before := Vector3.ZERO
		for step in 61:
			var s := step / 60.
			var turn := s * (5.5 + strand) - age * (17. + strand * 3.) + strand * TAU / 4. + .35 * sin(s * 43. + age * 31. + strand)
			var out := x * cos(turn) + y * sin(turn)
			var here: Vector3 = mouth + ahead * reach_out * s + out * wide.call(s) * (1.02 + .10 * sin(s * 71. - age * 53. + strand * 2.))
			var seen := smoothstep(-.1, .5, out.dot(_eye.z)) * sin(s * PI) * power
			if step and seen > 0.:
				var side: Vector3 = (here - before).cross(_eye.z).normalized() * (.0042 if glow else .0075) * (.4 + .6 * absf(sin(s * 29. + strand)))
				var tone := Color(CORE, seen) if glow else Color(DEEP, .6 * seen)
				_quad(before - side, before + side, here - side, here + side, tone, tone, tone, tone)
			before = here
	# Bolts off its sides, another set every few hundredths.
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + int(age * 26.)
	for bolt in 11:
		var s := rng.randf_range(.04, .95)
		var turn := rng.randf_range(0., TAU)
		var out := x * cos(turn) + y * absf(sin(turn))
		var from: Vector3 = mouth + ahead * reach_out * s + out * wide.call(s)
		for joint in 4:
			var to := from + (out * .8 + ahead * .7 + Vector3(rng.randf_range(-1., 1.), rng.randf_range(-.6, 1.), rng.randf_range(-1., 1.)) * .8) * .055
			var side := (to - from).cross(_eye.z).normalized() * .006 * (1. - joint * .22) * power
			var tone := Color(PINK.lerp(CORE, .6), power) if glow else Color(DEEP, .7 * power)
			_quad(from - side, from + side, to - side * .7, to + side * .7, tone, tone, tone, tone)
			from = to
	if not glow: return
	# Dust blown off the ground to both sides of it, and where it ends.
	for i in 44:
		rng.seed = 1200 + i
		var life := fposmod(age / .55 + rng.randf(), 1.)
		if age < life * .55 or age - life * .55 > lasts: continue
		var s := rng.randf_range(.12, 1.) if i < 30 else rng.randf_range(.94, 1.04)
		var way := -1. if i % 2 else 1.
		var from := _under(mouth + ahead * reach_out * s) + x * way * full * 1.4
		var blown := from + x * way * rng.randf_range(.10, .34) * life + Vector3.UP * rng.randf_range(.03, .20) * life + ahead * .1 * life
		_puff(blown, lerpf(.025, rng.randf_range(.06, .11), life), Color(DUST.lerp(PINK, rng.randf_range(.1, .55)), .60 * (1. - life)))


static func _under(at: Vector3) -> Vector3:
	return Vector3(at.x, .012, at.z)


func _hoop(at: Vector3, x: Vector3, y: Vector3, radius: float, width: float, tone: Color) -> void:
	for i in 28:
		var a := x * cos(i * TAU / 28.) + y * sin(i * TAU / 28.)
		var b := x * cos((i + 1) * TAU / 28.) + y * sin((i + 1) * TAU / 28.)
		_quad(at + a * (radius - width), at + a * radius, at + b * (radius - width), at + b * radius, Color(tone, 0.), tone, Color(tone, 0.), tone)
