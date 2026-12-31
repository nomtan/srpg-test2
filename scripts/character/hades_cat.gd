extends Node3D
## Hades, the black cat that goes with Allen (scenes/characters/guardians/hades.tscn; the model and its clips are built by
## tools/asset_gen/character_pipeline/build_hades.py). Left alone it plays whatever play() is given. With attach() it keeps
## to a character: on the head, on a shoulder, or on the ground after it, leaping from one place to the next.
signal clip_finished(clip: String)

const Perch := preload("res://scripts/character/perch.gd")
const Expressions := preload("res://scripts/character/hades_expressions.gd")
const Ears := preload("res://scripts/character/hades_ears.gd")
const Guardians := preload("res://scripts/guardian_edit/guardians.gd")
const DRAWN_EYES := preload("res://scripts/character_edit/mini_drawn_eyes.png")
const SHADER := preload("res://scripts/character/hades.gdshader")
const FACE := preload("res://assets/characters/guardian/hades/hades_face.png")
const MOUTHS := preload("res://scripts/character/hades_mouths.svg")
const LOOPING := ["idle", "walk", "run", "dash", "sit", "lie"]
const PLACES := ["alone", "head", "shoulder_l", "shoulder_r", "follow"]
## Its size on a perch, of what it is on the ground, and how far it sinks into the hair or the cloth (metres at that size).
const PERCHES := {"head": {"clip": "lie", "size": .84, "sink": .10, "ahead": -.02, "yaw": 0., "level": .25},
	"shoulder": {"clip": "sit", "size": .60, "sink": .05, "ahead": .0, "yaw": 14., "level": .75}}
## Eyes: [from, to] in seconds of a clip in which they are kept shut.
const EYES_SHUT := {"meow": [[.42, .95], [1.22, 1.55]], "scratch": [[.70, 2.55]], "lick": [[1.0, 1.55], [2.2, 3.0]]}
const LID_TIME := .09
const LEAP_SECONDS := .52
const LEAP_HEIGHT := .45
## Following: how far behind and beside the character, how soon it sits down once both stand, and the share of the lag it
## makes up in a second.
const BEHIND := .80
const BESIDE := .34
const SITS_AFTER := 2.2
const CATCH_UP := 3.2

@export var model_scene: PackedScene
## Metres to the tips of the ears.
@export var height := .52
## The character's walk, run and full run (m/s): between them it changes its own gait.
@export var gait_speeds := Vector3(.5, 1.5, 2.4)
## The size of a metre of the field where it is shown: the edit screen's characters are smaller.
var metre := 1.
## Beside and behind the character when it follows (metres).
var heel := Vector2(BESIDE, BEHIND)
## Set where the character goes on the spot (guardian_page.gd): what they both stand on. It then keeps exactly to its place
## there, going at the character's pace: 0 standing, 1 walk, 2 run, 3 full run.
var ground: Node3D
var pace := 0
## How far a gait is sped up to keep the paws on the ground.
var quickest := 1.5
## Raises or lowers the seat on a perch (metres).
var seat_lift := 0.
var place := "alone"
## The body it keeps to (mini_model.gd or preview_character.gd), facing +Z.
var carrier: Node3D
var animation_player: AnimationPlayer
var skeleton: Skeleton3D
var clip := ""
var clip_speed := 1.
var velocity := Vector3.ZERO
## Id in hades_expressions.gd, or "" for his own face. Change it with set_expression().
var expression := ""
## Change them with set_eyes().
var eyes := "open"
var _materials: Array[ShaderMaterial] = []
var _ears: Ears
var _mouth_bone := -1
var _mouth_drawn := 0 # the cell of the expression
var _leap := -1.
var _leap_from := Transform3D.IDENTITY
var _size := 1. # of the ground size
var _size_from := 1.
var _acting := false # a clip asked for while it keeps to the character
var _rest := 0.
var _blink := 1.5


func _ready() -> void:
	# After the character has taken its pose of this frame.
	process_priority = 10
	var model := model_scene.instantiate()
	$Model.add_child(model)
	animation_player = model.find_child("AnimationPlayer", true, false)
	skeleton = model.find_child("Skeleton3D", true, false)
	for each: String in LOOPING: animation_player.get_animation(each).loop_mode = Animation.LOOP_LINEAR
	animation_player.animation_finished.connect(_on_finished)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		_paint(mesh)
	_ears = Ears.new()
	skeleton.add_child(_ears)
	_mouth_bone = skeleton.find_bone("Mouth")
	assert(_mouth_bone >= 0)
	_resize(1.)
	play("idle", 0.)
	set_expression("")


## The painted texture as it is; on the head, and on the sheets over the eye sockets, with his expression.
func _paint(mesh: MeshInstance3D) -> void:
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var source := mesh.get_active_material(0) as BaseMaterial3D
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("base_color_texture", source.albedo_texture)
	material.set_shader_parameter("face_texture", FACE)
	material.set_shader_parameter("mouths", MOUTHS)
	material.set_shader_parameter("drawn_eyes", DRAWN_EYES)
	material.set_shader_parameter("eye_sheet", mesh.name.begins_with("Eyes"))
	mesh.set_surface_override_material(0, material)
	_materials.append(material)


func _uniform(key: String, value: Variant) -> void:
	for material in _materials: material.set_shader_parameter(key, value)


## Lays an expression over his face, whatever he is doing; "" gives his own back. False for an unknown id.
func set_expression(id: String) -> bool:
	if id != "" and not Expressions.LIST.has(id): return false
	expression = id
	var look := Expressions.uniforms(id)
	for key: String in look: _uniform(key, look[key])
	_mouth_drawn = look.ex_mouth
	_ears.right = Expressions.ear(id, "r")
	_ears.left = Expressions.ear(id, "l")
	return true


## An id of guardians.gd's EYES; "open" are his own.
func set_eyes(which: String) -> void:
	eyes = which
	_uniform("eye_shape", Guardians.EYES[which][1])


func set_height(metres: float) -> void:
	height = metres
	_resize(_size)


func _resize(size: float) -> void:
	_size = size
	$Model.scale = Vector3.ONE * height * size


func has_clip(which: String) -> bool:
	return animation_player.has_animation(which)


## Plays a clip where it is. Keeping to a character it goes back to its perch or its place behind afterwards.
func play(which: String, blend := .18) -> void:
	if not has_clip(which): return
	_acting = place != "alone"
	_play(which, blend)


func _play(which: String, blend := .18) -> void:
	clip = which
	animation_player.play(which, blend)
	animation_player.seek(0., true)
	animation_player.speed_scale = clip_speed


## Keeps to a character from here on: "head", "shoulder_l", "shoulder_r" or "follow"; "alone" lets go of it.
func attach(to: Node3D, where: String, at_once := false) -> void:
	assert(where in PLACES)
	var moved := where != place or to != carrier
	carrier = to
	place = where if to != null else "alone"
	if not moved: return
	_acting = false
	_rest = 0.
	velocity = Vector3.ZERO
	if place == "alone":
		_leap = -1.
		_resize(1.)
		rotation = Vector3(0, rotation.y, 0)
		position.y = 0.
		_play("idle")
		return
	if at_once:
		_leap = -1.
		_land()
		return
	_leap = 0.
	_leap_from = global_transform.orthonormalized()
	_size_from = _size
	_play("leap", .06)
	animation_player.speed_scale = animation_player.get_animation("leap").length / LEAP_SECONDS


## Whether it is busy with a clip it was asked for.
func is_acting() -> bool:
	return _acting


func is_leaping() -> bool:
	return _leap >= 0.


func _perch() -> Dictionary:
	return PERCHES.get(place.get_slice("_", 0), {})


## Where it belongs now, and its size there.
func _goal() -> Transform3D:
	var perch := _perch()
	if perch.is_empty(): return _heel()
	var seat := Perch.head(carrier) if place == "head" else Perch.shoulder(carrier, 1. if place == "shoulder_l" else -1.)
	# The cat balances: it takes over only part of the lean.
	var forward := seat.basis.z
	forward.y = 0.
	var upright := Basis(Vector3.UP, atan2(forward.x, forward.z))
	var basis := Basis(seat.basis.get_rotation_quaternion().slerp(upright.get_rotation_quaternion(), perch.level))
	if place != "head": basis = basis * Basis(Vector3.UP, deg_to_rad(perch.yaw) * (1. if place == "shoulder_l" else -1.))
	var size: float = height * perch.size
	return Transform3D(basis, seat.origin + basis.z * perch.ahead * size + basis.y * (seat_lift - perch.sink * size))


## Its place on the ground behind the character.
func _heel() -> Transform3D:
	var base := ground if ground else carrier
	var facing := base.global_basis.z
	facing.y = 0.
	var basis := Basis(Vector3.UP, atan2(facing.x, facing.z))
	return Transform3D(basis, base.global_position + basis * Vector3(-heel.x, 0, -heel.y) * metre)


func _land() -> void:
	_leap = -1.
	global_transform = _goal()
	_resize(_perch().get("size", 1.))
	_settle()


## The clip it rests in where it is.
func _settle() -> void:
	_acting = false
	_play(_perch().get("clip", "idle"), .2)


func _on_finished(done: StringName) -> void:
	clip_finished.emit(String(done))
	if place != "alone" and _acting: _settle()


func _process(delta: float) -> void:
	_blink_eyes(delta)
	if place == "alone": return
	if not is_instance_valid(carrier):
		attach(null, "alone")
		return
	if _leap >= 0.:
		_fly(delta)
	elif place == "follow":
		_follow(delta)
	else:
		global_transform = _goal()


func _fly(delta: float) -> void:
	_leap += delta / LEAP_SECONDS
	if _leap >= 1.:
		_land()
		return
	# Off the ground with the push of the hind legs, down on the last frames.
	var t := smoothstep(.12, .86, _leap)
	var goal := _goal()
	var at := _leap_from.interpolate_with(goal, t)
	at.origin += Vector3.UP * LEAP_HEIGHT * metre * 4. * t * (1. - t)
	global_transform = at
	_resize(lerpf(_size_from, _perch().get("size", 1.), t))


func _follow(delta: float) -> void:
	var goal := _heel()
	if ground:
		global_transform = goal
		if pace > 0: _go(gait_speeds[pace - 1])
		else: _stand(delta)
		return
	var way := goal.origin - global_position
	way.y = 0.
	if way.length() > 6.:
		global_transform = goal
		velocity = Vector3.ZERO
		return
	# Heads for its place, faster the further it is behind; close by it lets the last step be.
	var wanted := way * CATCH_UP if way.length() > .06 else Vector3.ZERO
	wanted = wanted.limit_length(gait_speeds.z * 1.7)
	velocity = velocity.lerp(wanted, 1. - exp(-7. * delta))
	var speed := velocity.length()
	global_position += velocity * delta
	global_position.y = lerpf(global_position.y, goal.origin.y, 1. - exp(-10. * delta))
	var moving := speed > .10
	var facing := atan2(velocity.x, velocity.z) if moving else goal.basis.get_euler().y
	global_rotation = Vector3(0, lerp_angle(global_rotation.y, facing, 1. - exp(-(9. if moving else 3.) * delta)), 0)
	if moving:
		_go(speed)
	else:
		_stand(delta)


func _go(speed: float) -> void:
	_acting = false
	_rest = 0.
	var gait := _gait(speed)
	if clip != gait: _play(gait, .16)
	animation_player.speed_scale = clampf(speed * metre / (_ground_speed(gait) * height), .7, quickest)


func _stand(delta: float) -> void:
	if _acting: return
	_rest += delta
	var still := "sit" if _rest > SITS_AFTER else "idle"
	if clip != still: _play(still, .35 if still == "sit" else .2)


## Changes gait a little late, so that it does not flutter between two.
func _gait(speed: float) -> String:
	var to_run := lerpf(gait_speeds.x, gait_speeds.y, .5)
	var to_dash := lerpf(gait_speeds.y, gait_speeds.z, .5)
	var late := .12
	if clip == "run": to_run -= late
	if clip == "dash":
		to_run -= late
		to_dash -= late
	return "dash" if speed > to_dash else "run" if speed > to_run else "walk"


## How fast the paws of a 1 m cat carry it (m/s): stride / time on the ground, as in build_hades.py.
func _ground_speed(gait: String) -> float:
	return {"walk": .24 / (.62 * 22. / 30.), "run": .33 / (.42 * 14. / 30.), "dash": .38 / (.36 * 12. / 30.)}[gait]


func _blink_eyes(delta: float) -> void:
	_blink -= delta
	var shut := 0.
	if _blink < 0.:
		shut = smoothstep(0., .07, -_blink) * (1. - smoothstep(.11, .22, -_blink))
		if _blink < -.22: _blink = randf_range(2.4, 5.)
	var time := animation_player.current_animation_position if animation_player.is_playing() else 0.
	for span: Array in EYES_SHUT.get(clip, []):
		shut = maxf(shut, smoothstep(span[0] - LID_TIME, span[0], time) * (1. - smoothstep(span[1], span[1] + LID_TIME, time)))
	_uniform("blink", shut)
	# A clip that opens the mouth takes it over from the expression.
	var cries := skeleton.get_bone_pose_scale(_mouth_bone).y > .05
	_uniform("ex_mouth", 0 if cries else _mouth_drawn)
