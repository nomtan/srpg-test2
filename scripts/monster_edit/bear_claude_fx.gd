extends "res://scripts/monster_edit/monster_fx.gd"
## The bear's effects: the ink slash of the human's one-handed sword (mini_sword.gd) along the way each paw
## strikes, that sword's roar for the skill, and dust where the paws come down.
const CastFx := preload("res://scripts/character_edit/mini_cast_fx.gd")
## Clip -> [paw, first and last frame of its blow, frames as in enemy_bear_claude.py].
const BLOWS := {
	"attack": [["Right", 18, 23]],
	"attack_slam": [["Right", 25, 30], ["Left", 25, 30]],
	"attack_double": [["Right", 23, 28], ["Left", 33, 39]],
}
const LANDINGS := {
	"attack": [["dust", 23, "RightHand", 1.2]],
	"attack_slam": [["dust", 30, "RightHand", 1.6], ["dust", 30, "LeftHand", 1.6]],
	"attack_double": [["dust", 39, "LeftHand", 1.5]],
	"attack_skill": [["dust", 58, "RightHand", .9], ["dust", 58, "LeftHand", .9]],
	"death": [["dust", 54, "RightHand", 1.4], ["dust", 54, "LeftHand", 1.4], ["dust", 54, "RightFoot", 1.4], ["dust", 54, "LeftFoot", 1.4]],
}
## The slash's inner and outer edge, from the shoulder in lengths of the arm down to the claws.
const EDGE := [.52, 1.22]
## The frame the roar breaks out; the human's burst is drawn for a body one unit tall, the bear stands taller.
const ROAR := 25
const ROAR_SCALE := 1.45
const ROAR_AT := Vector3(0, 0, -.12)

var roar: Node3D
# What another beast on four paws has its own of (chimera_fx.gd).
var blows := BLOWS
var landings := LANDINGS
var edge := EDGE
## Moves the slash's inner edge: tips the band out of the plane of the swing, where a view along that plane would see a line.
var tip := Vector3.ZERO
var roar_frame := ROAR
## How many times faster than their frames say all its clips run.
var pace := 1.
var roar_scale := ROAR_SCALE
var roar_at := ROAR_AT


func setup(monster: Node3D, id: String) -> void:
	super.setup(monster, id)
	cues = landings.duplicate(true)
	for clip: String in cues:
		for cue: Array in cues[clip]: cue[1] = at(cue[1])
	_slashes = SlashPlayer.new()
	_slashes.name = "Slashes"
	add_child(_slashes)
	_slashes.setup(player, self, _paw_slashes(), {})
	roar = CastFx.new()
	roar.name = "Roar"
	roar.player = player
	roar.sword = sword
	roar.bursts = {"attack_skill": at(roar_frame)}
	roar.scale = Vector3.ONE * roar_scale
	roar.position = roar_at
	add_child(roar)


## When the clip shows this frame.
func at(frame: float) -> float:
	return when(frame) / pace


## The human sword's slash, its band laid along the arm through each blow.
func _paw_slashes() -> Dictionary:
	var profiles := {}
	for clip: String in blows:
		player.play(clip, 0.)
		profiles[clip] = []
		for blow: Array in blows[clip]:
			var slash: SwordSlashProfile = Sword.SLASH_ARC.duplicate()
			slash.offset = Vector3.ZERO
			slash.rotation_degrees = Vector3.ZERO
			slash.start_time = at(blow[1])
			slash.swing_time = (blow[2] - blow[1]) / FPS
			slash.speed = pace
			# The arm at every frame of the blow, and one to each side of it for the curve through them.
			var inner := PackedVector3Array()
			var outer := PackedVector3Array()
			for frame in range(blow[1] - 1, blow[2] + 2):
				player.seek(at(frame), true)
				var shoulder := _place(blow[0] + "Arm").origin
				var arm := _place(blow[0] + "Hand") * Vector3(0, .08, 0) - shoulder
				inner.append(shoulder + arm * edge[0] + tip)
				outer.append(shoulder + arm * edge[1])
			slash.mesh = _ribbon(_along(inner), _along(outer))
			profiles[clip].append(slash)
	player.seek(0., true)
	player.stop()
	return profiles


## A smooth curve through the places at each frame, evenly in time. Kept above the ground.
static func _along(places: PackedVector3Array) -> PackedVector3Array:
	var path := PackedVector3Array()
	for step in BAND_STEPS + 1:
		var way := float(step) / BAND_STEPS * (places.size() - 3)
		var from := mini(int(way), places.size() - 4)
		var at := places[from + 1].cubic_interpolate(places[from + 2], places[from], places[from + 3], way - from)
		path.append(Vector3(at.x, maxf(at.y, .03), at.z))
	return path


## The ink's head brakes into the full swing (sword_slash_ink.gdshader): laid out so that it stays at the paw.
static func _ribbon(inner: PackedVector3Array, outer: PackedVector3Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for step in inner.size() - 1:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, 0)]:
			vertices.append((outer if corner.y else inner)[step + corner.x])
			uvs.append(Vector2(1. - pow(1. - float(step + corner.x) / (inner.size() - 1), 3.), corner.y))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var ribbon := ArrayMesh.new()
	ribbon.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return ribbon
