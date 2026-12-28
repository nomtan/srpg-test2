extends "res://scripts/character_edit/mini_cast_fx.gd"
## What the monsters' attacks throw off in the edit screen: dust from the hooves, the streaks of a charge, the shock of a
## hit. The goblin's sword has the mini body's own effects: the ink slashes of mini_sword.gd and its roar's light.
## In the model's own space (+Z forward), on the clip's clock, so slow motion and replays stay in step.
const SlashPlayer := preload("res://scripts/world_jrpg/sword_slash_player.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const DUST := Color(.70, .61, .50)
const BLOOD := Color(1., .42, .26)
const DUST_TIME := .50
const HIT_TIME := .42
## Sides of a shockwave's wall.
const WALL := 48
## The clips are exported from frame 1.
const FPS := 30.
## Clip -> cues, times in the frames of enemy_boar.py, for the goblin in the seconds of enemy_goblin_attacks.py:
## dust [frame, bone, size], hit [frame, bone, offset, size],
## streaks [from, to], skill [frame].
## Clips that run faster than their frames say (enemy_boar.py BOAR_PACE, enemy_golem.py PACE, enemy_chimera.py PACE).
const PACE := {"boar": {"attack_headbutt": 1.4, "attack_charge": 1.4},
	"golem": {"walk": 1.4, "attack": 1.4, "attack_shockwave": 1.4, "attack_stomp": 1.4, "attack_skill": 1.4},
	"chimera": {"idle": 1.5, "walk": 1.5, "attack": 1.5, "attack_left": 1.5, "attack_bite": 1.5, "attack_roar": 1.5, "attack_poison": 1.5,
		"attack_skill": 1.5, "guard": 1.5, "hit": 1.5, "death": 1.5}}
const CUES := {
	"boar": {
		"run": [],
		"attack": [["dust", 6, "LeftFoot", .8], ["dust", 6, "RightFoot", .8], ["dust", 10, "LeftHand", .7], ["dust", 10, "RightHand", .7],
			["hit", 10, "Head", Vector3(0, -.02, .26), .62]],
		"attack_headbutt": [["dust", 14, "LeftFoot", 1.], ["dust", 14, "RightFoot", 1.], ["dust", 18, "RightHand", .8], ["dust", 21, "LeftFoot", .9],
			["streaks", 16, 23], ["hit", 23, "Head", Vector3(0, .02, .25), .95], ["dust", 23, "RightHand", 1.], ["dust", 23, "LeftHand", 1.],
			["dust", 42, "LeftFoot", .9], ["dust", 42, "RightFoot", .9], ["dust", 43, "LeftHand", .8], ["dust", 43, "RightHand", .8]],
		"attack_charge": [["dust", 11, "RightHand", 1.], ["dust", 20, "RightHand", 1.2], ["dust", 41, "LeftFoot", 1.4], ["dust", 41, "RightFoot", 1.4],
			["dust", 44, "RightHand", 1.], ["dust", 46, "LeftFoot", 1.2], ["dust", 48, "LeftHand", 1.], ["dust", 50, "RightFoot", 1.2],
			["dust", 52, "RightHand", 1.], ["dust", 54, "LeftFoot", 1.2], ["dust", 56, "LeftHand", 1.], ["streaks", 43, 58],
			["hit", 58, "Chest", Vector3(.02, -.02, .36), 1.55], ["dust", 58, "LeftHand", 1.6], ["dust", 58, "RightHand", 1.6], ["dust", 59, "LeftFoot", 1.4],
			["dust", 86, "LeftFoot", 1.4], ["dust", 86, "RightFoot", 1.4], ["dust", 87, "LeftHand", 1.2], ["dust", 87, "RightHand", 1.2]],
		"death": [["dust", 66, "LeftHand", 1.3], ["dust", 66, "RightHand", 1.3], ["dust", 66, "LeftFoot", 1.3], ["dust", 66, "RightFoot", 1.3]],
	},
	"goblin": {
		"attack_sweep": [["dust", .13, "LeftFoot", .5], ["dust", .32, "RightFoot", .5]],
		"attack_thrust": [["dust", .385, "LeftFoot", .8]],
		"attack_skill": [["skill", Sword.CASTS[Sword.CAST_ROAR]]],
	},
}
## The mini sword's arcs drawn in to the goblin's arm and blade: outer radius, and the center of its level cuts.
const RADIUS := 1.02
const CENTER := Vector3(-.03, .56, .08)
## Where they start and the axis they sweep about: dipping toward the front, so that they open to this screen's view.
const LEVEL := [Vector3(-.74, 0, -.51), Vector3(.12, .93, .30)]
## The downward cut's band along the blade: its inner and outer edge, in lengths of the blade from the grip. The ink's
## white rim, a little inside the outer edge, runs along the point.
const BAND := [.25, 1.06]
const BAND_STEPS := 64
## Its stabs, start and time from the mini's: center of the near end, rotation (degrees), length, half width.
const STABS := [
	[Vector3(.05, .38, .32), Vector3(1, 1, 0), .92, .075],
	[Vector3(.05, .52, .34), Vector3(-2, 1, 0), .92, .075],
	[Vector3(.09, .36, .34), Vector3(0, 1, 0), 1.14, .115],
]

var rig: Skeleton3D
var cues := {}
var _clip := ""
var _clock := 0.
var _started := {} # cue index -> the place it went off at
var _eye := Basis.IDENTITY
var _slashes: Node3D
var _cut: Array[Transform3D] = [] # the sword through the downward cut, a frame per step of the ink's head
var _cut_reach := 0. # the blade the band was made for


func setup(monster: Node3D, id: String) -> void:
	player = monster.animation_player
	rig = monster.skeleton
	cues = CUES.get(id, {}).duplicate(true)
	sword = Node3D.new()
	add_child(sword)
	for clip: String in cues:
		for cue: Array in cues[clip]:
			if id != "goblin":
				var pace: float = PACE.get(id, {}).get(clip, 1.)
				cue[1] = when(cue[1]) / pace
				if cue[0] == "streaks": cue[2] = when(cue[2]) / pace
			if cue[0] == "skill": bursts[clip] = cue[1]
	if id == "goblin":
		_slashes = SlashPlayer.new()
		_slashes.name = "Slashes"
		add_child(_slashes)
		_slashes.setup(player, self, sword_slashes(), {})
		_read_cut()


## The slashes of the mini's one-handed sword by the goblin's clips: same ink, same seconds, its own size and place.
static func sword_slashes() -> Dictionary:
	var human := Sword.slashes()
	# Its band is laid along the blade's own way (_lay_cut).
	var overhand: SwordSlashProfile = human[Gear.SLASH][0].duplicate()
	overhand.offset = Vector3.ZERO
	overhand.rotation_degrees = Vector3.ZERO
	var sweeps: Array = human[Sword.DOUBLE].map(_drawn_in)
	var level := _plane(LEVEL[0], LEVEL[1])
	sweeps[0].rotation_degrees = _degrees(level)
	# From the far end, turned over so that it sweeps back.
	sweeps[1].rotation_degrees = _degrees(level * Basis(Vector3.UP, deg_to_rad(sweeps[0].sweep_degrees)) * Basis(Vector3.RIGHT, PI))
	var stabs := []
	for index in STABS.size():
		var stab: SwordSlashProfile = human[Sword.THRUST][index].duplicate()
		stab.offset = STABS[index][0]
		stab.rotation_degrees = STABS[index][1]
		stab.mesh = Sword._streak(STABS[index][2], STABS[index][3])
		stabs.append(stab)
	return {"attack": [overhand], "attack_sweep": sweeps, "attack_thrust": stabs}


## Where the clip takes the sword while the ink swings, read once by stepping through it.
func _read_cut() -> void:
	var profile: SwordSlashProfile = _slashes._slashes.attack[0].profile
	player.play("attack", 0.)
	for step in BAND_STEPS + 1:
		# Evenly along the ink: its head brakes into the full swing (sword_slash_ink.gdshader), so it stays at the blade.
		var swing := 1. - pow(1. - float(step) / BAND_STEPS, 1. / 3.)
		player.seek(profile.start_time + profile.swing_time * swing, true)
		_follow_sword()
		_cut.append(sword.transform)
	player.seek(0., true)
	player.stop()
	_follow_sword()
	_lay_cut()


## The band the blade sweeps, for the weapon now in the hand.
func _lay_cut() -> void:
	_cut_reach = reach
	var slash: Node3D = _slashes._slashes.attack[0]
	slash.profile.mesh = _band_mesh(_cut, maxf(reach, .3))
	slash.profile = slash.profile # built anew


static func _band_mesh(path: Array[Transform3D], length: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for step in BAND_STEPS:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
			vertices.append(path[step + corner.x] * (Vector3.UP * length * BAND[corner.y]))
			uvs.append(Vector2(float(step + corner.x) / BAND_STEPS, corner.y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var band := ArrayMesh.new()
	band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return band


static func _plane(start: Vector3, axis: Vector3) -> Basis:
	var up := axis.normalized()
	var from := start.slide(up).normalized()
	return Basis(from, up, from.cross(up))


static func _degrees(turn: Basis) -> Vector3:
	return turn.get_euler() * 180. / PI


static func _drawn_in(human: SwordSlashProfile) -> SwordSlashProfile:
	var arc: SwordSlashProfile = human.duplicate()
	arc.width *= RADIUS / arc.radius
	arc.radius = RADIUS
	arc.offset = CENTER
	return arc


static func when(frame: float) -> float:
	return (frame + 1.) / FPS


func _process(delta: float) -> void:
	_follow_sword()
	if not _cut.is_empty() and not is_equal_approx(reach, _cut_reach): _lay_cut()
	super._process(delta)
	if player == null or not player.is_playing(): return
	var clip := String(player.current_animation)
	var time := player.current_animation_position
	if clip != _clip or time < _clock: _started.clear()
	_clip = clip
	_clock = time
	if not cues.has(clip) or bursts.has(clip): return
	var camera := get_viewport().get_camera_3d()
	if camera: _eye = global_basis.orthonormalized().inverse() * camera.global_basis.orthonormalized()
	for paint: StandardMaterial3D in [_ink, _glow]:
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
		for i in 3: _vertex(Vector3.ZERO, Color(0, 0, 0, 0))
		for index in cues[clip].size(): _cue(index, cues[clip][index], time, paint == _glow)
		_surface.surface_end()


## Where the hand holds the weapon; read off the skeleton, whose attachments follow a frame late.
func _follow_sword() -> void:
	var holder := rig.get_node_or_null("WeaponSocket") as BoneAttachment3D
	if holder == null: return
	var frame := holder.get_node("Frame") as Node3D
	sword.transform = _place(holder.bone_name) * frame.transform
	reach = .1
	for mesh_node: MeshInstance3D in frame.find_children("*", "MeshInstance3D", true, false):
		if not mesh_node.is_queued_for_deletion(): reach = maxf(reach, mesh_node.get_aabb().end.y)


func _place(bone: String) -> Transform3D:
	return global_transform.affine_inverse() * rig.global_transform * rig.get_bone_global_pose(rig.find_bone(bone))


func _cue(index: int, cue: Array, time: float, glow: bool) -> void:
	var kind: String = cue[0]
	var age: float = time - cue[1]
	if age < 0.: return
	match kind:
		"dust":
			if not _started.has(index):
				var at := _place(cue[2]).origin
				_started[index] = Vector3(at.x, 0., at.z)
			if age < DUST_TIME: _dust(_started[index], age / DUST_TIME, cue[3], index, glow)
		"hit":
			if not _started.has(index): _started[index] = _place(cue[2]).origin + cue[3]
			if age < HIT_TIME: _hit(_started[index], age / HIT_TIME, cue[4], glow)
		"streaks":
			if time < cue[2]: _streaks(age, glow)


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


## A soft round puff facing the camera.
func _puff(at: Vector3, radius: float, color: Color) -> void:
	for i in 10:
		var a := i * TAU / 10.
		var b := (i + 1) * TAU / 10.
		_vertex(at, color)
		_vertex(at + _eye * Vector3(cos(a), sin(a), 0) * radius, Color(color, 0.))
		_vertex(at + _eye * Vector3(cos(b), sin(b), 0) * radius, Color(color, 0.))


func _dust(at: Vector3, way: float, size: float, index: int, glow: bool) -> void:
	if not glow: return
	var rng := RandomNumberGenerator.new()
	rng.seed = 300 + index
	var out := 1. - pow(1. - way, 2.5)
	for i in 7:
		# Kicked up behind the hoof and to its sides.
		var throw := Vector3(rng.randf_range(-1., 1.), rng.randf_range(.25, 1.), rng.randf_range(-1.5, .3)) * .13 * size
		var radius := rng.randf_range(.035, .07) * size * (.6 + .9 * out)
		_puff(at + throw * out + Vector3.UP * radius * .6, radius, Color(DUST.lerp(LIGHT, rng.randf_range(0., .35)), .75 * (1. - way * way)))
	for i in 4:
		var throw := Vector3(rng.randf_range(-1., 1.), rng.randf_range(.8, 1.6), rng.randf_range(-1.6, 0.)) * .17 * size
		var clod := at + throw * out + Vector3.DOWN * .22 * size * way * way
		if clod.y > 0.: _puff(clod, .010 * size, Color(DUST.darkened(.45), 1. - way))


## A star of rays facing the camera, a ring thrown open round it, and another along the ground.
func _hit(at: Vector3, way: float, size: float, glow: bool) -> void:
	var fade := 1. - way
	var open := 1. - pow(fade, 3.)
	var rng := RandomNumberGenerator.new()
	rng.seed = 71
	if glow: _puff(at, .20 * size * (1. - way * .5), Color(LIGHT, fade * fade))
	for i in 15:
		var a := i * TAU / 15. + rng.randf_range(-.14, .14)
		var out := _eye * Vector3(cos(a), sin(a), 0)
		var side := _eye * Vector3(-sin(a), cos(a), 0) * .020 * size * fade
		var far := rng.randf_range(.20, .42) * size
		var tip := at + out * lerpf(.07 * size, far, open)
		var tail := at + out * lerpf(.03 * size, far, way * way)
		if glow: _sliver(tip, tail, side * 1.6, Color(BLOOD.lerp(LIGHT, rng.randf_range(.3, 1.)), fade))
		else: _blade(tip, tail, side * .9, Color(INK, .8 * fade))
	var radius := lerpf(.05, .27, open) * size
	var width := .07 * size * fade
	_ring(at, _eye.x, _eye.y, radius, width, fade, glow)
	_ring(Vector3(at.x, .012, at.z), Vector3.RIGHT, Vector3.BACK, radius * 1.5, width * 1.4, fade * .8, glow)


func _ring(at: Vector3, x: Vector3, y: Vector3, radius: float, width: float, power: float, glow: bool) -> void:
	for i in 36:
		var a := x * cos(i * TAU / 36.) + y * sin(i * TAU / 36.)
		var b := x * cos((i + 1) * TAU / 36.) + y * sin((i + 1) * TAU / 36.)
		if glow: _quad(at + a * (radius - width), at + a * radius, at + b * (radius - width), at + b * radius, Color(GOLD, 0.), Color(LIGHT, .95 * power), Color(GOLD, 0.), Color(LIGHT, .95 * power))
		else: _quad(at + a * radius, at + a * (radius + width * .3), at + b * radius, at + b * (radius + width * .3), Color(INK, .6 * power), Color(INK, 0.), Color(INK, .6 * power), Color(INK, 0.))


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
	_vertex(a, ca)
	_vertex(b, cb)
	_vertex(c, cc)
	_vertex(c, cc)
	_vertex(b, cb)
	_vertex(d, cd)


## The air torn along the flanks.
func _streaks(age: float, glow: bool) -> void:
	var body := _place("Chest").origin
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + int(age * FPS / 2.)
	var power := clampf(age / .12, 0., 1.)
	for i in 12:
		var a := rng.randf_range(-.3, PI + .3)
		var ring := Vector3(cos(a) * rng.randf_range(.20, .30), .30 + sin(a) * rng.randf_range(.24, .36), 0)
		var from := Vector3(0, 0, body.z) + ring + Vector3.BACK * rng.randf_range(-.25, .30)
		var to := from + Vector3.FORWARD * rng.randf_range(.35, .85) * power
		var side := Vector3(-sin(a), cos(a), 0) * .008
		if glow: _sliver(from, to, side * 1.5, Color(LIGHT, .85 * power))
		else: _blade(from, to, side * .4, Color(INK, .45 * power))
