extends "res://scripts/character/rigged_character.gd"
## Character v2 (Step 1 prototype): a body part and a head part of the "standard" profile
## (assets/characters/v2, tools/asset_gen/character_pipeline/build_v2_parts.py) put together on one
## skeleton. The body's Skeleton3D and clips are the character's; the head's MeshInstance3D moves onto
## that skeleton (both files carry the same rest pose and bone names, so the head's skin binds by bone
## name). The head is scaled by HeadScaleModifier to set the head-to-body ratio.
##
## Everything rigged_character.gd does applies: the flat toon material on both parts, the forearm twist,
## looping idle / walk / run, play_animation.

const HeadScaleModifier := preload("res://scripts/character/v2/head_scale_modifier.gd")
const PROFILE_PATH := "res://assets/characters/v2/profiles/standard.json"
const HEAD_DIR := "res://assets/characters/v2/head"
const BODY_DIR := "res://assets/characters/v2/body"

signal head_changed(head_id: String)

@export var body_id := "base_standard_male_001"
@export var head_id := "base_standard_male_001"
## Head-to-body ratio (total height / head height). 0 keeps head_scale as it is.
@export var head_ratio := 0.0
@export var head_scale := 1.0
## The standalone characters stand at 1.85 (StandaloneLineup, scenes/characters/standalone).
@export var model_scale := 1.85
## Skin tone (character_toon.gdshader's skin recolor). Alpha 0 keeps the texture's own skin.
@export var skin_color := Color(0, 0, 0, 0)
## The neck's thickness: the shape key "neck_thin" on body and head alike (0 = the profile's neck
## circle, 1 = a thin neck, the female base's own). Below 0: the body's default (its normalization.json
## "neck_thin_default", else 0).
@export_range(-1.0, 1.0, 0.01) var neck_thin := -1.0

var profile: Dictionary = {}
var model: Node3D
var body: Node3D
var skeleton: Skeleton3D
var head_mesh: MeshInstance3D
var body_mesh: MeshInstance3D
var head_modifier: SkeletonModifier3D
## Overall size against the profile (1.0 = the base body at model_scale). The head ratio is kept.
var height_scale := 1.0
## Per head: whether its skin already carried bone names ("name") or had to be renamed ("remapped").
var bind_report := {}
## The per-instance toon materials made for the skin recolor (the shared ones stay untouched).
var _own_materials := {}


func _ready() -> void:
	profile = load_profile()
	_build_body()
	set_head(head_id)
	if head_ratio > 0.0: set_head_ratio(head_ratio)
	else: set_head_scale(head_scale)
	set_neck_thin(neck_thin if neck_thin >= 0.0 else default_neck_thin())
	super._ready()
	_apply_skin_color()


static func load_profile() -> Dictionary:
	var text := FileAccess.get_file_as_string(PROFILE_PATH)
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


## The heads that exist (folder names under assets/characters/v2/head).
static func available_heads() -> PackedStringArray:
	var heads := PackedStringArray()
	var dir := DirAccess.open(HEAD_DIR)
	if dir == null: return heads
	for name in dir.get_directories():
		if ResourceLoader.exists("%s/%s/model.glb" % [HEAD_DIR, name]): heads.append(name)
	return heads


func _build_body() -> void:
	model = Node3D.new()
	model.name = "Model"
	model.scale = Vector3.ONE * model_scale
	add_child(model)
	body = (load("%s/%s/model.glb" % [BODY_DIR, body_id]) as PackedScene).instantiate()
	body.name = "Body"
	model.add_child(body)
	skeleton = body.find_child("Skeleton3D", true, false) as Skeleton3D
	assert(skeleton != null, "v2 body without a Skeleton3D: " + body_id)
	for node in skeleton.find_children("*", "MeshInstance3D", false, false):
		body_mesh = node
		break
	head_modifier = HeadScaleModifier.new()
	head_modifier.name = "HeadScale"
	head_modifier.bone_name = profile.get("head_scale_pivot_bone", "head")
	skeleton.add_child(head_modifier)


## Swaps the head: its mesh moves onto the body's skeleton, the old head goes.
func set_head(id: String) -> void:
	var packed := load("%s/%s/model.glb" % [HEAD_DIR, id]) as PackedScene
	if packed == null:
		push_error("v2 head not found: " + id)
		return
	var scene := packed.instantiate()
	var mesh: MeshInstance3D = null
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		mesh = node
		break
	var source_skeleton := scene.find_child("Skeleton3D", true, false) as Skeleton3D
	if mesh == null or source_skeleton == null:
		push_error("v2 head without a skinned mesh: " + id)
		scene.free()
		return
	var local := mesh.transform
	mesh.get_parent().remove_child(mesh)
	mesh.owner = null
	if head_mesh != null:
		head_mesh.get_parent().remove_child(head_mesh)
		head_mesh.queue_free()
	mesh.name = "Head"
	skeleton.add_child(mesh)
	mesh.transform = local
	bind_report[id] = _bind_by_name(mesh, source_skeleton)
	mesh.skeleton = mesh.get_path_to(skeleton)
	scene.free()
	head_mesh = mesh
	head_id = id
	_apply_neck_thin()
	if is_node_ready():
		_apply_flat_toon()
		_own_materials.clear()  # the shared materials are back on every surface
		_apply_skin_color()
	head_changed.emit(id)


## Makes every bind of the head's skin refer to its bone by name, so it resolves on the body's skeleton
## whatever the bone order. Returns "name" when the importer had named them all, else "remapped".
func _bind_by_name(mesh: MeshInstance3D, source: Skeleton3D) -> String:
	var skin := mesh.skin
	if skin == null: return "no skin"
	var named := true
	for bind in skin.get_bind_count():
		if String(skin.get_bind_name(bind)) == "": named = false
	if not named:
		# The imported Skin is shared by every instance of the head: rename a copy.
		skin = skin.duplicate()
		mesh.skin = skin
		for bind in skin.get_bind_count():
			if String(skin.get_bind_name(bind)) == "":
				skin.set_bind_name(bind, source.get_bone_name(skin.get_bind_bone(bind)))
	for bind in skin.get_bind_count():
		if skeleton.find_bone(skin.get_bind_name(bind)) < 0:
			push_error("v2 head bone missing on the body's skeleton: " + String(skin.get_bind_name(bind)))
	return "name" if named else "remapped"


func set_head_scale(value: float) -> void:
	head_scale = value
	if head_modifier != null: head_modifier.head_scale = value


## Sets the head-to-body ratio (total height / head height) through the head scale.
func set_head_ratio(value: float) -> void:
	head_ratio = value
	set_head_scale(HeadScaleModifier.scale_for_ratio(value, body_chin_z(), head_height()))


func current_ratio() -> float:
	return HeadScaleModifier.ratio_for_scale(head_scale, body_chin_z(), head_height())


func body_chin_z() -> float:
	return float(profile.get("body_chin_z", 0.866))


func head_height() -> float:
	return float(profile.get("head_reference", {}).get("height", 0.134))


## Standing height in profile units (the base body is 1.0): the body up to the chin plus the scaled head.
func standing_height() -> float:
	return body_chin_z() + head_scale * head_height()


## Standing height in metres (with model_scale and height_scale).
func standing_height_m() -> float:
	return standing_height() * model_scale * height_scale


## Scales the whole character (body and head alike, so the head ratio stays).
func set_height_scale(value: float) -> void:
	height_scale = value
	if model != null: model.scale = Vector3.ONE * model_scale * value


## The body's build shape keys (profile "body_shapes": slim, bulky, muscle; not neck_thin).
func body_shapes() -> PackedStringArray:
	var names := PackedStringArray()
	if body_mesh == null or body_mesh.mesh == null: return names
	for index in body_mesh.get_blend_shape_count():
		var shape := String(body_mesh.mesh.get_blend_shape_name(index))
		if shape != "neck_thin": names.append(shape)
	return names


## Sets a body shape key (0-1). The neck's cut loop never moves, so the head stays seated.
func set_body_shape(shape: String, value: float) -> void:
	if body_mesh == null: return
	var index := body_mesh.find_blend_shape_by_name(shape)
	if index >= 0: body_mesh.set_blend_shape_value(index, value)


func get_body_shape(shape: String) -> float:
	if body_mesh == null: return 0.0
	var index := body_mesh.find_blend_shape_by_name(shape)
	return body_mesh.get_blend_shape_value(index) if index >= 0 else 0.0


## The body's own neck thickness (normalization.json "neck_thin_default"; 0 when it has none).
func default_neck_thin() -> float:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/normalization.json" % [BODY_DIR, body_id]))
	return float(data.get("neck_thin_default", 0.0)) if data is Dictionary else 0.0


## Sets the neck's thickness (0-1) on body and head together, so the seam stays shared.
func set_neck_thin(value: float) -> void:
	neck_thin = clampf(value, 0.0, 1.0)
	_apply_neck_thin()


func _apply_neck_thin() -> void:
	for mesh: MeshInstance3D in [body_mesh, head_mesh]:
		if mesh == null or mesh.mesh == null: continue
		var index := mesh.find_blend_shape_by_name("neck_thin")
		if index >= 0: mesh.set_blend_shape_value(index, maxf(neck_thin, 0.0))


## Sets the skin tone of body and head. Color(0, 0, 0, 0) goes back to the texture's own skin.
func set_skin_color(color: Color) -> void:
	skin_color = color
	_apply_skin_color()


func has_skin_color() -> bool:
	return skin_color.a > 0.0


## The flat toon materials are shared by every character using the same texture
## (rigged_character.gd): this character takes its own copies before changing them.
func _apply_skin_color() -> void:
	for mesh: MeshInstance3D in [body_mesh, head_mesh]:
		if mesh == null or mesh.mesh == null: continue
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(surface) as ShaderMaterial
			if material == null: continue
			if not _own_materials.has(material):
				if not has_skin_color(): continue
				material = material.duplicate() as ShaderMaterial
				_own_materials[material] = true
				mesh.set_surface_override_material(surface, material)
			material.set_shader_parameter("skin_recolor_enabled", has_skin_color())
			if has_skin_color(): material.set_shader_parameter("skin_color", skin_color)
