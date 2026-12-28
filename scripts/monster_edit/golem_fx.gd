extends "res://scripts/monster_edit/monster_fx.gd"
## The golem's effects: the shock of its punch, and the shockwaves its fist and foot send out over the ground (a wall of
## dust running outward, cracks, rocks thrown up). The skill has the human sword's roar.
## Cues, frames as in enemy_golem.py: monster_fx.gd's, and
## wave [frame, bone, how far it runs in the model's units, seed],
## rush [first and last frame, bone]: the air torn behind a fist.
const CastFx := preload("res://scripts/character_edit/mini_cast_fx.gd")
const BLOWS := {
	"walk": [["dust", 0, "LeftFoot", .7], ["dust", 22, "RightFoot", .7]],
	"attack": [["dust", 18, "LeftFoot", 1.1], ["rush", 15, 20, "RightHand"], ["hit", 19, "RightHand", Vector3(0, 0, .12), 1.]],
	"attack_shockwave": [["rush", 28, 32, "RightHand"], ["wave", 31, "RightHand", 1.35, 5], ["hit", 31, "RightHand", Vector3(0, -.08, .02), .9]],
	"attack_stomp": [["wave", 26, "RightFoot", 1., 11], ["wave", 45, "RightFoot", 1.2, 12], ["wave", 67, "RightFoot", 1.5, 13]],
	"death": [["dust", 40, "LeftLeg", 1.6], ["dust", 40, "RightLeg", 1.6], ["dust", 62, "LeftHand", 1.5], ["dust", 62, "RightHand", 1.5]],
}
## Seconds the wave runs, and its cracks and rocks last.
const WAVE_TIME := .55
const CRACK_TIME := .72
const ROCK_TIME := .75
const ROCK := Color(.42, .45, .38)
const WALL := 48
## The frame the skill breaks out (SKILL_BURST); the human's burst is drawn for a body one unit tall, as this one is.
const BURST_FRAME := 24
const ROAR_SCALE := 1.1

var roar: Node3D


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	cues = BLOWS.duplicate(true)
	var pace: Dictionary = PACE[id]
	for clip: String in cues:
		for cue: Array in cues[clip]:
			cue[1] = when(cue[1]) / pace.get(clip, 1.)
			if cue[0] == "rush": cue[2] = when(cue[2]) / pace.get(clip, 1.)
	roar = CastFx.new()
	roar.name = "Roar"
	roar.player = player
	roar.sword = sword
	roar.bursts = {"attack_skill": when(BURST_FRAME) / pace.attack_skill}
	roar.scale = Vector3.ONE * ROAR_SCALE
	add_child(roar)


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	var age: float = time - cue[1]
	if age < 0.: return
	match cue[0]:
		"wave":
			if not _started.has(index):
				var at := _place(cue[2]).origin
				_started[index] = Vector3(at.x, 0., at.z)
			_wave(_started[index], age, cue[3], cue[4], glow)
		"rush":
			if time < cue[2]: _rush(cue[3], age / (cue[2] - cue[1]), glow)
		_: super._cue(index, cue, time, glow)


func _wave(at: Vector3, age: float, far: float, seed_value: int, glow: bool) -> void:
	_cracks(at, age, far, seed_value, glow)
	if age < WAVE_TIME:
		var way := age / WAVE_TIME
		_wall(at, way, far, seed_value, glow)
		# A second, lower one on its heels.
		if way > .22: _wall(at, (way - .22) / .78, far * .62, seed_value + 50, glow, .55)
	if age < .16 and glow: _puff(at + Vector3.UP * .05, .34 * far * (1. - age / .32), Color(LIGHT, 1. - age / .16))
	_rocks(at, age, far, seed_value, glow)


## The ring of ground and dust the shock lifts as it runs outward, jagged along its top.
func _wall(at: Vector3, way: float, far: float, seed_value: int, glow: bool, height := 1.) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var open := 1. - pow(1. - way, 2.4)
	var fade := 1. - way * way
	var radius := lerpf(.10, far, open)
	var width := .22 * (1. - way * .7) * far
	_ring(at + Vector3.UP * .012, Vector3.RIGHT, Vector3.BACK, radius, width, fade, glow)
	var tops: Array[float] = []
	for i in WALL: tops.append(rng.randf_range(.45, 1.) * (1. if i % 2 else .6))
	tops.append(tops[0])
	var rise := .30 * far * sin(PI * pow(way, .55)) * height
	for i in WALL:
		var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / WALL)
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / WALL)
		var low_a := at + a * radius
		var low_b := at + b * radius
		# Leaning outward.
		var high_a := at + a * (radius + rise * .35) + Vector3.UP * rise * tops[i]
		var high_b := at + b * (radius + rise * .35) + Vector3.UP * rise * tops[i + 1]
		if glow: _quad(low_a, high_a, low_b, high_b, Color(LIGHT, .85 * fade), Color(DUST, 0.), Color(LIGHT, .85 * fade), Color(DUST, 0.))
		else: _quad(low_a, high_a, low_b, high_b, Color(DUST.darkened(.25), .75 * fade), Color(DUST, .12 * fade), Color(DUST.darkened(.25), .75 * fade), Color(DUST, .12 * fade))


## Jagged cracks shooting out from the blow; they stay a moment after the wave has gone.
func _cracks(at: Vector3, age: float, far: float, seed_value: int, glow: bool) -> void:
	if age >= CRACK_TIME: return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7
	var grown := 1. - pow(1. - clampf(age / .16, 0., 1.), 3.)
	var fade := 1. - smoothstep(.55, 1., age / CRACK_TIME)
	var hot := 1. - clampf(age / .45, 0., 1.)
	for i in 9:
		var turn := i * TAU / 9. + rng.randf_range(-.22, .22)
		var length := rng.randf_range(.45, .85) * far
		var from := at + Vector3.UP * .008
		for step in 5:
			turn += rng.randf_range(-.45, .45)
			var begin := step / 5.
			var to := from + Vector3.BACK.rotated(Vector3.UP, turn) * length * .2
			if grown > begin:
				var tip := from.lerp(to, minf((grown - begin) * 5., 1.))
				var side := (to - from).cross(Vector3.UP).normalized() * .020 * far * (1. - begin * .8)
				if not glow: _quad(from - side, from + side, tip - side * .75, tip + side * .75, Color(INK, .85 * fade), Color(INK, .85 * fade), Color(INK, .85 * fade), Color(INK, .85 * fade))
				elif hot > 0.: _quad(from - side * .4, from + side * .4, tip - side * .3, tip + side * .3, Color(GOLD, hot), Color(GOLD, hot), Color(GOLD, hot), Color(GOLD, hot))
			from = to


## Rocks knocked out of the ground, up and outward, falling back on it.
func _rocks(at: Vector3, age: float, far: float, seed_value: int, glow: bool) -> void:
	if glow or age >= ROCK_TIME: return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 13
	for i in 16:
		var out := Vector3.BACK.rotated(Vector3.UP, i * TAU / 16. + rng.randf_range(-.18, .18))
		var speed := rng.randf_range(.55, 1.15) * far
		var lift := rng.randf_range(1.1, 2.1) * sqrt(far)
		var size := rng.randf_range(.022, .05) * far
		var spin := Basis(Vector3(rng.randf_range(-1., 1.), rng.randf_range(-1., 1.), .3).normalized(), age * rng.randf_range(5., 12.))
		var tone := ROCK.lerp(DUST, rng.randf_range(0., .5))
		var spot := at + out * (.12 + speed * age) + Vector3.UP * (lift * age - 3.4 * age * age)
		if spot.y < -size: continue
		_rock(spot, spin.scaled(Vector3.ONE * size * (1. - smoothstep(.75, 1., age / ROCK_TIME))), tone)


## An eight-sided stone, its faces shaded from above.
func _rock(at: Vector3, frame: Basis, tone: Color) -> void:
	for x: float in [-1., 1.]:
		for y: float in [-1., 1.]:
			for z: float in [-1., 1.]:
				var a := frame * Vector3(x, 0, 0)
				var b := frame * Vector3(0, y * .8, 0)
				var c := frame * Vector3(0, 0, z * 1.2)
				var up := (a + b + c).normalized().y
				var color := tone.darkened(.45).lerp(tone.lightened(.25), up * .5 + .5)
				for corner: Vector3 in [a, b, c]: _vertex(at + corner, color)


func _rush(bone: String, way: float, glow: bool) -> void:
	var head := _place(bone).origin
	var shoulder := _place(bone.replace("Hand", "Arm")).origin
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + int(way * 4.)
	# Behind the fist, along the way it is going.
	var back := (_last.get(bone, head) as Vector3) - head
	back = back.normalized() if back.length() > .004 else (shoulder - head).normalized()
	var x := back.cross(Vector3.UP).normalized()
	var y := x.cross(back)
	var power := sin(PI * clampf(way * .8 + .2, 0., 1.))
	for i in 11:
		var a := rng.randf_range(0., TAU)
		var ring := (x * cos(a) + y * sin(a)) * rng.randf_range(.07, .15)
		var from := head + ring - back * .05
		var to := from + back * rng.randf_range(.25, .6) * power
		var side := back.cross(ring).normalized() * .010
		if glow: _sliver(from, to, side * 1.5, Color(LIGHT, .85 * power))
		else: _blade(from, to, side * .5, Color(INK, .5 * power))


var _last := {} # bone -> where it was the frame before


func _process(delta: float) -> void:
	super._process(delta)
	for bone: String in ["RightHand"]: _last[bone] = _place(bone).origin
