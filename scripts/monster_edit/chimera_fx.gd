extends "res://scripts/monster_edit/bear_claude_fx.gd"
## The chimera's effects. Its paws and its bite have the ink slash of the human's one-handed sword, as the bear's paws do;
## the goat's shout sends rings of sound and shockwaves out all round, the snake breathes a poison mist ahead.
## Cues, frames as in enemy_chimera.py: monster_fx.gd's, and
## shout [first and last frame, how far its waves run in the model's units], poison [first and last frame].
const PAWS := {"attack": [["Right", 18, 24]], "attack_left": [["Left", 18, 24]]}
const STEPS := {
	"attack": [["dust", 21, "LeftHand", .8], ["dust", 34, "RightHand", .6]],
	"attack_left": [["dust", 21, "RightHand", .8], ["dust", 34, "LeftHand", .6]],
	"attack_bite": [["dust", 11, "LeftFoot", .9], ["dust", 11, "RightFoot", .9], ["dust", 16, "LeftHand", .8], ["dust", 16, "RightHand", .8],
		["hit", SNAP, "Head", Vector3(0, -.05, .20), .62], ["dust", 41, "LeftFoot", .8], ["dust", 41, "RightFoot", .8]],
	"attack_roar": [["shout", 20, 49, 1.45]],
	"attack_poison": [["poison", 24, 54]],
	"attack_skill": [["dust", 58, "RightHand", .8], ["dust", 58, "LeftHand", .8]],
	"death": [["dust", 54, "RightHand", 1.2], ["dust", 54, "LeftHand", 1.2], ["dust", 54, "RightFoot", 1.2], ["dust", 54, "LeftFoot", 1.2]],
}
## The frame the jaws meet, and how many frames before it their slashes start.
const SNAP := 18
const SNAP_SWING := 3
## The two jaws' arcs round the muzzle: from and to which angle (degrees; 0 ahead, 90 up), and how far askew.
const JAWS := [[125., -30., -24.], [-105., 45., 24.]]
const JAW_RADIUS := [.17, .33]
## Seconds between the shout's shockwaves over the ground, between its rings in the air, and that each lasts.
const WAVE_EVERY := .28
const WAVE_TIME := .55
const RING_EVERY := .11
const RING_TIME := .42
const SOUND := Color(.80, .66, 1.)
const PUFFS := 84
const PUFF_TIME := .95
## How far a puff of the mist is carried, in the model's units.
const BREATH := 1.35
const VENOM := Color(.46, .78, .20)
const VENOM_PALE := Color(.80, .95, .42)
const VENOM_DARK := Color(.27, .13, .36)

var _breath: Array[Transform3D] = [] # the snake's mouth as each puff left it


func _init() -> void:
	super._init()
	pace = PACE.chimera.attack
	blows = PAWS
	landings = STEPS
	edge = [.62, 1.75]
	tip = Vector3(0, .17, 0)
	roar_scale = 1.05
	roar_at = Vector3(0, -.05, .02)


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	for clip: String in cues:
		for cue: Array in cues[clip]:
			if cue[0] in ["shout", "poison"]: cue[2] = at(cue[2])


func _paw_slashes() -> Dictionary:
	var profiles := super._paw_slashes()
	player.play("attack_bite", 0.)
	player.seek(at(SNAP), true)
	var jaws := _place("Head").origin + Vector3(0, 0, .02)
	player.seek(0., true)
	player.stop()
	profiles.attack_bite = []
	for jaw: Array in JAWS:
		var slash: SwordSlashProfile = Sword.SLASH_ARC.duplicate()
		slash.offset = Vector3.ZERO
		slash.rotation_degrees = Vector3.ZERO
		slash.start_time = at(SNAP - SNAP_SWING)
		slash.swing_time = SNAP_SWING / FPS
		slash.speed = pace
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for step in BAND_STEPS + 1:
			var angle := deg_to_rad(lerpf(jaw[0], jaw[1], float(step) / BAND_STEPS))
			var out := Vector3(0, sin(angle), cos(angle)).rotated(Vector3.BACK, deg_to_rad(jaw[2]))
			for side: Array in [[inner, JAW_RADIUS[0]], [outer, JAW_RADIUS[1]]]:
				var at: Vector3 = jaws + out * side[1]
				side[0].append(Vector3(at.x, maxf(at.y, .02), at.z))
		slash.mesh = _ribbon(inner, outer)
		profiles.attack_bite.append(slash)
	return profiles


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	# The effects keep step with the quickened clips.
	var age: float = (time - cue[1]) * pace
	if age < 0.: return
	match cue[0]:
		"shout": _shout(age, (cue[2] - cue[1]) * pace, cue[3], glow)
		"poison":
			if not _started.has(index):
				_started[index] = true
				_breath.clear()
			_poison(age, (cue[2] - cue[1]) * pace, glow)
		_:
			var slow := cue.duplicate()
			slow[1] *= pace
			super._cue(index, slow, time * pace, glow)


## Waves running outward over the ground from under the beast, one after another, and rings of sound thrown off the
## goat's mouth for as long as it shouts.
func _shout(age: float, lasts: float, far: float, glow: bool) -> void:
	var head := _place("GoatHead")
	var mouth := head.origin + head.basis.y.normalized() * .11
	for wave in int(lasts / WAVE_EVERY):
		var way := (age - wave * WAVE_EVERY) / WAVE_TIME
		if way <= 0. or way >= 1.: continue
		_wall(Vector3.ZERO, way, far, 21 + wave, glow, .8)
		# The front of it in the air: a shell seen as a ring round the head.
		_ring(mouth, _eye.x, _eye.y, lerpf(.12, far * .85, 1. - pow(1. - way, 2.2)), .13 * (1. - way), (1. - way) * .9, glow)
	var ahead := head.basis.y.normalized()
	var x := ahead.cross(Vector3.UP).normalized()
	var y := x.cross(ahead)
	for ring in int(lasts / RING_EVERY):
		var way := (age - ring * RING_EVERY) / RING_TIME
		if way <= 0. or way >= 1.: continue
		var at := mouth + ahead * lerpf(.02, .62, way)
		var radius := lerpf(.035, .34, way)
		var fade := 1. - way * way
		_ring(at, x, y, radius, .05 * fade + .012, fade, glow)
		if glow: _ring(at, x, y, radius * .8, .03 * fade, fade * .7, glow)
	# The air trembling before the mouth.
	if age > lasts: return
	var rng := RandomNumberGenerator.new()
	rng.seed = 61 + int(age * FPS / 2.)
	if glow: _puff(mouth, .13 + .02 * sin(age * 60.), Color(SOUND, .55))
	for i in 18:
		var out := Vector3(rng.randf_range(-1., 1.), rng.randf_range(-.5, 1.), rng.randf_range(-.6, 1.)).normalized()
		var from := mouth + out * rng.randf_range(.12, .30)
		var to := from + out * rng.randf_range(.15, .42)
		var side := out.cross(_eye.z).normalized() * .009
		if glow: _sliver(from, to, side * 1.6, Color(SOUND.lerp(LIGHT, rng.randf()), .9))
		else: _blade(from, to, side * .7, Color(INK, .6))


## Puffs blown out of the snake's mouth: they shoot ahead, swell, sink and lie over the ground until they thin out.
func _poison(age: float, lasts: float, glow: bool) -> void:
	var head := _place("SnakeHead")
	while _breath.size() < PUFFS and _breath.size() * lasts / PUFFS <= age: _breath.append(head)
	# Gone by the end of the clip.
	var left := (player.current_animation_length - player.current_animation_position) * pace
	var ebb := smoothstep(0., .35, left)
	for index in _breath.size():
		var way := (age - index * lasts / PUFFS) / PUFF_TIME
		if way <= 0. or way >= 1.: continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + index
		var ahead := _breath[index].basis.y.normalized()
		var mouth := _breath[index] * Vector3(0, .10, 0) + Vector3.DOWN * .02
		var spread := Vector3(rng.randf_range(-1., 1.), rng.randf_range(-.6, .6), rng.randf_range(-1., 1.)) * .34
		var flown := 1. - pow(1. - way, 2.6)
		var radius := lerpf(.030, rng.randf_range(.15, .25), flown)
		var at := mouth + ahead * BREATH * rng.randf_range(.65, 1.1) * flown + spread * flown + Vector3.DOWN * .42 * way
		at += Vector3(sin(age * 3. + index), 0, cos(age * 2.6 + index)) * .03 * way
		at.y = maxf(at.y, radius * .45)
		var fade := (1. - way * way * way) * ebb
		if not glow: _puff(at, radius * 1.25, Color(VENOM_DARK, .42 * fade))
		else:
			_puff(at, radius, Color(VENOM.lerp(VENOM_DARK, rng.randf_range(0., .8)), .42 * fade))
			_puff(at + _eye * Vector3(-.25, .3, .1) * radius, radius * .5, Color(VENOM_PALE, .26 * fade))
			# Drops of venom in the jet.
			if index % 3 == 0 and way < .5:
				var drop := mouth + ahead * BREATH * 1.15 * flown + spread * .5 * flown + Vector3.DOWN * .9 * way * way
				if drop.y > 0.: _puff(drop, .016, Color(VENOM_PALE, 1. - way * 2.))
	if glow and age < lasts: _puff(head * Vector3(0, .10, 0) + Vector3.DOWN * .02, .06, Color(VENOM_PALE, .8))
