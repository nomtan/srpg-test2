extends "res://scripts/character/rigged_character.gd"
## Character v2 (Step 1 prototype): a body part and a head part of the "standard" profile
## (assets/characters/v2, tools/asset_gen/character_pipeline/build_v2_parts.py) put together on one
## skeleton. The body's Skeleton3D and clips are the character's; the head's MeshInstance3D moves onto
## that skeleton (both files carry the same rest pose and bone names, so the head's skin binds by bone
## name). The head is scaled by HeadScaleModifier to set the head-to-body ratio.
##
## A head is a face base (assets/characters/v2/face/<id>: the shared face of a race and sex, with eye
## cavities) or a whole character's head (head/<id>, the 1D swap test). A face base gets its two eye
## plates (eyes/eye_plate.glb, placed by its eyes.json), skinned to the head bone alone so they follow the
## head and its scale exactly as the face does; eye_color tints their iris, eye_expression picks the
## texture (open / closed), blink() closes them for a moment, and auto_blink blinks now and then.
## set_lash_length draws the lashes at a length (0 none .. 1 long; the eye mask's G channel), the face's
## eyes.json "lash_length" by default.
##
## Face patterns (face_patterns.json, character-v2-phase2-step1.md): set_face_pattern picks the eye type
## (the eye texture set: the face's own, or eyes/types/<id>) and the eye colour (a registered pattern or any
## "#rrggbb"), and the eye size (a layout pattern: eye_size -1..1). A pattern with a "layout" moves the eyes: the face base's
## layout shape keys (eye_<p>_pos / _neg) move the cavities, and each plate's Skin bind moves the plate with
## the same linear mix (eyes.json "layout"), so the plate meshes stay shared.
##
## The face contour (set_face_shape: face_length, face_width, jaw_angle, -1..1): the face base's shape keys
## <p>_pos / _neg. They carry the eye regions whole, so the plates follow with a translation (eyes.json
## "face_shape"), added to the eye layout's move. The neck's loop never moves.
##
## The ear type (set_ear_type: EAR_TYPES, "human" / "pointed"): the face base's shape key ear_pointed
## (0 human, 1 pointed: an elf / demon ear; tools/asset_gen/character_pipeline/v2_ears.py).
##
## The hair (set_hair: hair/<id>, "" none): a part fitted to the face base and skinned to the head bone
## alone (tools/asset_gen/character_pipeline/hair_v2), moved onto the body's skeleton like the head. It
## follows the head bone (animation, HeadScaleModifier) and is unisex; it keeps across head swaps. The
## skin recolor leaves it alone. It follows the face contour keys (the same keys on the hair). Its scalp_mask.png (in the face base's UV) paints the face base's skin in
## its normalization.json "scalp_color" under it (character_toon.gdshader scalp_*), so no skin shows through
## at the sideburns and nape. Its colour: set_hair_color (character_toon.gdshader's hair recolor against the
## hair's normalization.json "hair_reference"; alpha 0 keeps the texture's own), kept across hair swaps; the scalp
## paint takes the same colour at its own brightness. Or a gradient (set_hair_gradient: five colours at 0 / 25 / 50 / 75 /
## 100 % from the root to the tip; the hair's UV2.x carries that position, baked from its height when it is loaded:
## 0 at its top, 1 at its lowest point), kept across hair swaps; the scalp takes the root's colour.
## Its fit by hand (set_hair_adjust: HAIR_ADJUST_PARAMS, -1..1): up / down, front / back, size and width about
## the head centre, on top of its fitted placement (the hair's binds), so a hair kept as Tripo made it
## (hair_v2/place_hair_asis.py) can be matched to the face. Kept across hair swaps (the editor resets it).
##
## Everything rigged_character.gd does applies: the flat toon material on both parts, the forearm twist,
## looping idle / walk / run, play_animation.

const HeadScaleModifier := preload("res://scripts/character/v2/head_scale_modifier.gd")
const NeckJoin := preload("res://scripts/character/v2/neck_join.gd")
const NECK_LENGTH_EXTENT := 0.012
const PROFILE_PATH := "res://assets/characters/v2/profiles/standard.json"
## Profiles by id (profiles/<id>.json): a body names its own in normalization.json "profile".
const PROFILE_DIR := "res://assets/characters/v2/profiles"
const FACE_DIR := "res://assets/characters/v2/face"
const HEAD_DIR := "res://assets/characters/v2/head"
const BODY_DIR := "res://assets/characters/v2/body"
const HAIR_DIR := "res://assets/characters/v2/hair"
const EYES_DIR := "res://assets/characters/v2/eyes"
const EYE_PLATE := "res://assets/characters/v2/eyes/eye_plate.glb"
const EYE_SHADER := preload("res://assets/characters/v2/eyes/eye_plate.gdshader")
const EXPRESSIONS := ["open", "closed"]
const FACE_PATTERNS_PATH := "res://assets/characters/v2/face_patterns.json"
## The eye layout parameters (profile eyes.layout gives their extents at 1.0).
const EYE_LAYOUT_PARAMS := ["eye_spacing", "eye_height", "eye_size", "eye_tilt"]
## The pattern kinds that may move the eyes (their "layout" values are summed).
const EYE_LAYOUT_KINDS := ["eye_type", "eye_size"]
## The face contour parameters (profile face_shapes gives their extents at 1.0).
const FACE_SHAPE_PARAMS := ["face_length", "face_width", "jaw_angle"]
## The ear types: id -> the weight of the face base's shape key EAR_KEY.
const EAR_TYPES := {"human": 0.0, "pointed": 1.0}
const EAR_KEY := "ear_pointed"
## The hair's fit by hand (set_hair_adjust, -1..1 each): param -> its extent at 1.0 (hair model space, profile
## units: the head is 0.134 tall). Moves: height (+ up), depth (+ forward); scales: size (all axes), width (x).
const HAIR_ADJUST_PARAMS := {"hair_height": 0.008, "hair_depth": 0.008, "hair_size": 0.08, "hair_width": 0.08}
## The point the hair scales about (the head centre, hair model space in Godot axes: the brow's height, 2 cm back).
const HAIR_PIVOT := Vector3(0.0, 0.935, -0.02)
## The hair gradient's colours: at 0 / 25 / 50 / 75 / 100 % from the root to the tip.
const HAIR_GRADIENT_STOPS := 5

signal head_changed(head_id: String)
signal hair_changed(hair_id: String)

@export var body_id := "base_standard_male_001"
@export var head_id := "human_male_001"
## The hair part (hair/<id>); "" for none.
@export var hair_id := ""
@export var eye_color := Color(0.3, 0.5, 0.85)
## The eyebrows' colour (face pattern brow_color) and thickness (brow_thickness, mm at the inner end; 0 none),
## drawn by the head's shader on a face base whose eyes.json has "brows" (has_brows).
@export var brow_color := Color(0.478, 0.231, 0.165)
@export var brow_thickness := 1.8
@export_enum("open", "closed") var eye_expression := "open"
## The lashes' length (0 none .. 1 long; eye_plate.gdshader draws them from the eye mask's G). Below 0: the
## face's default (its eyes.json "lash_length": none on the male face, the drawn length on the female).
@export_range(-1.0, 1.0, 0.01) var lash_length := -1.0
## Head-to-body ratio (total height / head height). 0 keeps head_scale as it is.
@export var head_ratio := 0.0
@export var head_scale := 1.0
## The standalone characters stand at 1.85 (StandaloneLineup, scenes/characters/standalone).
@export var model_scale := 1.85
## Skin tone (character_toon.gdshader's skin recolor). Alpha 0 keeps the texture's own skin.
@export var skin_color := Color(0, 0, 0, 0)
## Hair colour (character_toon.gdshader's hair recolor). Alpha 0 keeps the hair texture's own colour.
@export var hair_color := Color(0, 0, 0, 0)
## Hair gradient, root to tip at 0 / 25 / 50 / 75 / 100 % (HAIR_GRADIENT_STOPS colours). Empty: off (hair_color).
@export var hair_gradient := PackedColorArray()
## The neck's thickness: the shape key "neck_thin" on body and head alike (0 = the profile's neck
## circle, 1 = a thin neck, the female base's own). Below 0: the body's default (its normalization.json
## "neck_thin_default", else 0).
@export_range(-1.0, 1.0, 0.01) var neck_thin := -1.0
## Neck extension in profile units: -1 short, 0 original, 1 long (about +/-2.2 cm at model_scale 1.85).
@export_range(-1.0, 1.0, 0.01) var neck_length := 0.0
## The chosen face patterns by kind (eye_type, eye_color), ids of face_patterns.json (the colour also
## "#rrggbb"). A missing kind keeps the face as built (and eye_color as set).
@export var face_patterns := {}
## The ear type (EAR_TYPES). Kept on a head without the key, and applied when one comes.
@export_enum("human", "pointed") var ear_type := "human"
## Blinks by itself every blink_interval seconds (a random time in that range), now and then twice.
## Turning it on draws the next wait from blink_interval again.
@export var auto_blink := true:
	set(value):
		auto_blink = value
		_blink_wait = _next_blink_wait()
@export var blink_interval := Vector2(2.0, 5.5)

var profile: Dictionary = {}
var model: Node3D
var body: Node3D
var skeleton: Skeleton3D
var head_mesh: MeshInstance3D
var hair_mesh: MeshInstance3D
var body_mesh: MeshInstance3D
var head_modifier: SkeletonModifier3D
## Overall size against the profile (1.0 = the base body at model_scale). The head ratio is kept.
var height_scale := 1.0
## Per head: whether its skin already carried bone names ("name") or had to be renamed ("remapped").
var bind_report := {}
## The per-instance toon materials made for the skin recolor (the shared ones stay untouched).
var _own_materials := {}
## The eye plates of the current face (empty for a whole character's head) and their shared material.
var eye_meshes: Array[MeshInstance3D] = []
var eye_material: ShaderMaterial
## The current face's eyes.json ({} for a whole character's head).
var eyes: Dictionary = {}
var _blink_tween: Tween
var _blink_wait := 0.0
## The eye layout in use (-1..1 per parameter, from face_patterns).
var eye_layout := {}
## The face contour in use (-1..1 per parameter of FACE_SHAPE_PARAMS). Kept across head swaps.
var face_shape := {}
## The hair's fit by hand (-1..1 per parameter of HAIR_ADJUST_PARAMS). Kept across hair and head swaps.
var hair_adjust := {}
## Per eye plate: its rest placement T0 (eyes.json transform_godot) and the head bone's rest inverse.
var _plate_rest := {}
## Plate meshes by face and side: the same for every character with that face (the layout moves the bind).
static var _plate_meshes := {}
static var _face_patterns := {}


func _ready() -> void:
	profile = load_profile(body_profile_id(body_id))
	_build_body()
	set_head(head_id)
	set_hair(hair_id)
	if head_ratio > 0.0: set_head_ratio(head_ratio)
	else: set_head_scale(head_scale)
	set_neck_thin(neck_thin if neck_thin >= 0.0 else default_neck_thin())
	set_neck_length(neck_length)
	super._ready()
	_apply_skin_color()
	_apply_hair_color()
	_apply_face_patterns()
	_blink_wait = _next_blink_wait()


func _process(delta: float) -> void:
	if not auto_blink or not has_eyes(): return
	_blink_wait -= delta
	if _blink_wait > 0.0: return
	_blink_wait = _next_blink_wait()
	if eye_expression != "open": return
	blink()
	# Now and then a second blink right after the first.
	if randf() < 0.2:
		get_tree().create_timer(0.3).timeout.connect(func() -> void: if is_inside_tree() and auto_blink and eye_expression == "open": blink())


func _next_blink_wait() -> float:
	return randf_range(blink_interval.x, blink_interval.y)


static func load_profile(id := "standard") -> Dictionary:
	var path := "%s/%s.json" % [PROFILE_DIR, id]
	var text := FileAccess.get_file_as_string(path if FileAccess.file_exists(path) else PROFILE_PATH)
	var data: Variant = JSON.parse_string(text)
	return data if data is Dictionary else {}


## The profile a body belongs to (its normalization.json "profile"; "standard" when it names none).
static func body_profile_id(id: String) -> String:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/normalization.json" % [BODY_DIR, id]))
	return str(data.get("profile", "standard")) if data is Dictionary else "standard"


## The heads that exist: the face bases (face/<id>) first, then the whole characters' heads (head/<id>).
static func available_heads() -> PackedStringArray:
	var heads := PackedStringArray()
	for root: String in [FACE_DIR, HEAD_DIR]:
		var dir := DirAccess.open(root)
		if dir == null: continue
		for folder in dir.get_directories():
			if ResourceLoader.exists("%s/%s/model.glb" % [root, folder]): heads.append(folder)
	return heads


## The hair parts that exist (hair/<id>/model.glb).
static func available_hairs() -> PackedStringArray:
	var hairs := PackedStringArray()
	var dir := DirAccess.open(HAIR_DIR)
	if dir == null: return hairs
	for folder in dir.get_directories():
		if ResourceLoader.exists("%s/%s/model.glb" % [HAIR_DIR, folder]): hairs.append(folder)
	return hairs


## Whether a head id is a face base (with eye plates) rather than a whole character's head.
static func is_face(id: String) -> bool:
	return ResourceLoader.exists("%s/%s/model.glb" % [FACE_DIR, id])


static func head_folder(id: String) -> String:
	return "%s/%s" % [FACE_DIR if is_face(id) else HEAD_DIR, id]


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
	_prepare_neck_join(body_mesh)
	head_modifier = HeadScaleModifier.new()
	head_modifier.name = "HeadScale"
	head_modifier.bone_name = profile.get("head_scale_pivot_bone", "head")
	head_modifier.neck_bone_name = profile.get("neck_bone", "mixamorig_Neck")
	skeleton.add_child(head_modifier)


## Swaps the head: its mesh moves onto the body's skeleton, the old head goes.
func set_head(id: String) -> void:
	var packed := load(head_folder(id) + "/model.glb") as PackedScene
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
	# Independent glTF exports round inverse binds differently. The shared neck loop must use the
	# body's exact bind too: even sub-micron differences can leave background pixels along the cut.
	if body_mesh != null and body_mesh.skin != null and mesh.skin != null:
		mesh.skin = mesh.skin.duplicate()
		var neck_name := str(profile.get("neck_bone", "mixamorig_Neck"))
		for bind in mesh.skin.get_bind_count():
			if str(mesh.skin.get_bind_name(bind)) != neck_name: continue
			for body_bind in body_mesh.skin.get_bind_count():
				if str(body_mesh.skin.get_bind_name(body_bind)) == neck_name:
					mesh.skin.set_bind_pose(bind, body_mesh.skin.get_bind_pose(body_bind))
	mesh.skeleton = mesh.get_path_to(skeleton)
	scene.free()
	head_mesh = mesh
	head_id = id
	_prepare_head_mesh(mesh)
	_prepare_neck_join(mesh)
	_build_eyes()
	_fit_hair()
	_apply_neck_thin()
	_apply_face_shape()
	_apply_ear_type()
	if is_node_ready():
		_apply_flat_toon()
		_own_materials.clear()  # the shared materials are back on every surface
		_apply_skin_color()
		_apply_hair_color()
		_apply_face_patterns()
	head_changed.emit(id)


## A new head mesh on the skeleton, before its shape keys are set (head_id is the new one). Nothing here; the
## character editor's preview (preview_character.gd) evens the normals round the eyes.
func _prepare_head_mesh(_mesh: MeshInstance3D) -> void:
	pass


func _prepare_neck_join(mesh: MeshInstance3D) -> void:
	if mesh != null and mesh.mesh is ArrayMesh and profile.has("neck_cut"):
		mesh.mesh = NeckJoin.prepare(mesh.mesh, profile["neck_cut"], mesh == head_mesh)


## Swaps the hair: its mesh moves onto the body's skeleton (bound by bone name, like the head), the old
## hair goes. "" takes the hair off.
func set_hair(id: String) -> void:
	if hair_mesh != null:
		for surface in hair_mesh.mesh.get_surface_count():
			_own_materials.erase(hair_mesh.get_surface_override_material(surface))
		hair_mesh.get_parent().remove_child(hair_mesh)
		hair_mesh.queue_free()
		hair_mesh = null
	hair_id = id
	if id != "":
		var packed := load("%s/%s/model.glb" % [HAIR_DIR, id]) as PackedScene
		if packed == null:
			push_error("v2 hair not found: " + id)
			hair_id = ""
		else:
			var scene := packed.instantiate()
			var mesh: MeshInstance3D = null
			for node in scene.find_children("*", "MeshInstance3D", true, false):
				mesh = node
				break
			var source_skeleton := scene.find_child("Skeleton3D", true, false) as Skeleton3D
			if mesh == null or source_skeleton == null:
				push_error("v2 hair without a skinned mesh: " + id)
				hair_id = ""
			else:
				var local := mesh.transform
				mesh.get_parent().remove_child(mesh)
				mesh.owner = null
				mesh.name = "Hair"
				skeleton.add_child(mesh)
				mesh.transform = local
				bind_report["hair:" + id] = _bind_by_name(mesh, source_skeleton)
				mesh.skeleton = mesh.get_path_to(skeleton)
				hair_mesh = mesh
				if mesh.mesh is ArrayMesh: mesh.mesh = _with_root_tip(mesh.mesh)
				# Its own skin, its rest binds kept: _fit_hair puts the face's hair fit into them.
				if mesh.skin != null:
					mesh.skin = mesh.skin.duplicate()
					var rest: Array[Transform3D] = []
					for bind in mesh.skin.get_bind_count(): rest.append(mesh.skin.get_bind_pose(bind))
					mesh.set_meta("rest_binds", rest)
				_fit_hair()
				_apply_hair_shape()
				if is_node_ready():
					_apply_flat_toon_to(mesh)
					_apply_hair_color()
			scene.free()
	if is_node_ready(): _apply_skin_color()
	hair_changed.emit(hair_id)


## The current face's hair fit (its normalization.json "hair_fit": the hair parts are fitted to human_female_001,
## other skulls map them onto theirs), in hair model space; identity on a face without one.
func hair_fit() -> Transform3D:
	if head_id == "" or not is_face(head_id): return Transform3D.IDENTITY
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(head_folder(head_id) + "/normalization.json"))
	var fit: Variant = data.get("hair_fit") if data is Dictionary else null
	if not (fit is Dictionary and fit.has("transform_godot")): return Transform3D.IDENTITY
	return _transform_from(fit["transform_godot"])


## The hair's binds from its rest binds and the face's hair fit (bind * fit: the fit in hair model space).
func _fit_hair() -> void:
	if hair_mesh == null or hair_mesh.skin == null or not hair_mesh.has_meta("rest_binds"): return
	var rest: Array = hair_mesh.get_meta("rest_binds")
	var fit := hair_fit()
	for bind in mini(rest.size(), hair_mesh.skin.get_bind_count()):
		hair_mesh.skin.set_bind_pose(bind, (rest[bind] as Transform3D) * fit * hair_adjust_transform())


## Sets one hair fit parameter (-1..1; HAIR_ADJUST_PARAMS).
func set_hair_adjust(param: String, value: float) -> void:
	if not HAIR_ADJUST_PARAMS.has(param):
		push_warning("v2 hair adjust unknown: " + param)
		return
	hair_adjust[param] = clampf(value, -1.0, 1.0)
	_fit_hair()


func get_hair_adjust(param: String) -> float:
	return float(hair_adjust.get(param, 0.0))


## The hair fit by hand as a transform in hair model space (applied before the face's hair fit).
func hair_adjust_transform() -> Transform3D:
	var size := 1.0 + get_hair_adjust("hair_size") * HAIR_ADJUST_PARAMS.hair_size
	var scale := Vector3(size * (1.0 + get_hair_adjust("hair_width") * HAIR_ADJUST_PARAMS.hair_width), size, size)
	var move := Vector3(0.0, get_hair_adjust("hair_height") * HAIR_ADJUST_PARAMS.hair_height,
		get_hair_adjust("hair_depth") * HAIR_ADJUST_PARAMS.hair_depth)
	return Transform3D(Basis.from_scale(scale), HAIR_PIVOT + move - scale * HAIR_PIVOT)


## Scalp paint on the current face: {"mask": Texture2D, "color": Color}.
## With no hair, a chosen hair colour paints the face's shaved growth region;
## with a hair part, a separate mask paints the sides/back and leaves the forehead clear.
func scalp() -> Dictionary:
	# Temporarily disabled at the user's request; keep the masks for later adjustment.
	return {}


func _scalp_paint() -> Dictionary:
	if not is_face(head_id): return {}
	# No hair mesh: the colour picker paints a close-shaved growth region on the
	# face's own UVs. No chosen colour keeps the original bare skin.
	if hair_id == "":
		var mask_path := head_folder(head_id) + "/scalp_mask.png"
		if not has_hair_recolor() or not ResourceLoader.exists(mask_path): return {}
		return {"mask": load(mask_path), "color": hair_gradient[0] if has_hair_gradient() else hair_color}
	if hair_mesh == null: return {}
	var mask_path := head_folder(head_id) + "/scalp_undercoat.png"
	if not ResourceLoader.exists(mask_path): return {}
	var chosen := hair_gradient[0] if has_hair_gradient() else hair_color if has_hair_color() else hair_reference()
	return {"mask": load(mask_path), "color": Color(chosen.r * 0.7, chosen.g * 0.7, chosen.b * 0.7)}


## Sets the hair colour. Color(0, 0, 0, 0) goes back to the hair texture's own colour.
func set_hair_color(color: Color) -> void:
	hair_color = color
	_apply_hair_color()
	_apply_skin_color()  # the scalp paint follows


func has_hair_color() -> bool:
	return hair_color.a > 0.0


## Sets the hair gradient: HAIR_GRADIENT_STOPS colours from the root (0 %) to the tip (100 %). Empty turns it off
## (back to hair_color, or the texture's own).
func set_hair_gradient(colors: PackedColorArray) -> void:
	hair_gradient = colors if colors.size() == HAIR_GRADIENT_STOPS else PackedColorArray()
	_apply_hair_color()
	_apply_skin_color()  # the scalp paint follows


func has_hair_gradient() -> bool:
	return hair_gradient.size() == HAIR_GRADIENT_STOPS


## A colour or a gradient is set (the hair recolor is on).
func has_hair_recolor() -> bool:
	return has_hair_color() or has_hair_gradient()


## A copy of a hair mesh with its root-to-tip position in UV2.x: its height, 0 at its top (the crown, where it
## grows) to 1 at its lowest point (the ends hanging down). From the rest mesh, so it moves with the head.
static func _with_root_tip(source: ArrayMesh) -> ArrayMesh:
	var top := -INF
	var bottom := INF
	var surfaces: Array[Array] = []
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		surfaces.append(arrays)
		for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			top = maxf(top, v.y)
			bottom = minf(bottom, v.y)
	var span := maxf(top - bottom, 1e-5)
	var out := ArrayMesh.new()
	out.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count(): out.add_blend_shape(source.get_blend_shape_name(shape))
	for surface in source.get_surface_count():
		var arrays: Array = surfaces[surface]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv2 := PackedVector2Array()
		uv2.resize(vertices.size())
		for i in vertices.size(): uv2[i] = Vector2((top - vertices[i].y) / span, 0.0)
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays,
			source.surface_get_blend_shape_arrays(surface), {}, flags)
		out.surface_set_material(surface, source.surface_get_material(surface))
		out.surface_set_name(surface, source.surface_get_name(surface))
	return out


## The current hair texture's median colour (its normalization.json "hair_reference"; a mid brown without one).
func hair_reference() -> Color:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/normalization.json" % [HAIR_DIR, hair_id])) if hair_id != "" else null
	var html: String = str(data.get("hair_reference", "")) if data is Dictionary else ""
	return Color.html(html) if Color.html_is_valid(html) else Color(0.29, 0.16, 0.125)


## The hair's own copy of its flat toon material (the shared one stays untouched) with the recolor on or off.
func _apply_hair_color() -> void:
	if hair_mesh == null or hair_mesh.mesh == null: return
	var reference := hair_reference()
	for surface in hair_mesh.mesh.get_surface_count():
		var material := hair_mesh.get_surface_override_material(surface) as ShaderMaterial
		if material == null: continue
		if not _own_materials.has(material):
			if not has_hair_recolor(): continue
			material = material.duplicate() as ShaderMaterial
			_own_materials[material] = true
			hair_mesh.set_surface_override_material(surface, material)
		material.set_shader_parameter("hair_recolor_enabled", has_hair_recolor())
		material.set_shader_parameter("hair_reference", reference)
		if has_hair_color(): material.set_shader_parameter("hair_color", hair_color)
		material.set_shader_parameter("hair_gradient_enabled", has_hair_gradient())
		for stop in hair_gradient.size():
			material.set_shader_parameter("hair_gradient_%d" % stop, hair_gradient[stop])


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
	set_head_scale(HeadScaleModifier.scale_for_ratio(value, body_chin_z() + neck_length * NECK_LENGTH_EXTENT, head_height()))


func current_ratio() -> float:
	return HeadScaleModifier.ratio_for_scale(head_scale, body_chin_z() + neck_length * NECK_LENGTH_EXTENT, head_height())


func body_chin_z() -> float:
	return float(profile.get("body_chin_z", 0.866))


func head_height() -> float:
	return float(profile.get("head_reference", {}).get("height", 0.134))


## Standing height in profile units (the base body is 1.0): the body up to the chin plus the scaled head.
func standing_height() -> float:
	return body_chin_z() + neck_length * NECK_LENGTH_EXTENT + head_scale * head_height()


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


func set_neck_length(value: float) -> void:
	neck_length = clampf(value, -1.0, 1.0)
	if head_modifier != null: head_modifier.neck_offset = neck_length * NECK_LENGTH_EXTENT


## Sets the skin tone of body and head. Color(0, 0, 0, 0) goes back to the texture's own skin.
func set_skin_color(color: Color) -> void:
	skin_color = color
	_apply_skin_color()


func has_skin_color() -> bool:
	return skin_color.a > 0.0


## The flat toon materials are shared by every character using the same texture
## (rigged_character.gd): this character takes its own copies before changing them.
## The body's skin_tint (character_toon.gdshader) also goes on here, recolor or not, and the hair's scalp
## paint on the face base's main surface (surface 0, its skin texture).
func _apply_skin_color() -> void:
	var body_tint := default_skin_tint()
	var paint := scalp()
	for mesh: MeshInstance3D in [body_mesh, head_mesh]:
		if mesh == null or mesh.mesh == null: continue
		var tint := body_tint if mesh == body_mesh else Vector3.ONE
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_surface_override_material(surface) as ShaderMaterial
			if material == null: continue
			var scalp_here := mesh == head_mesh and surface == 0 and not paint.is_empty()
			if not _own_materials.has(material):
				material = material.duplicate() as ShaderMaterial
				_own_materials[material] = true
				mesh.set_surface_override_material(surface, material)
			material.set_shader_parameter("skin_tint", tint)
			material.set_shader_parameter("skin_recolor_enabled", has_skin_color())
			material.set_shader_parameter("neck_join_enabled", profile.has("neck_cut"))
			if has_skin_color(): material.set_shader_parameter("skin_color", skin_color)
			material.set_shader_parameter("scalp_enabled", scalp_here)
			if scalp_here:
				material.set_shader_parameter("scalp_mask", paint["mask"])
				material.set_shader_parameter("scalp_color", paint["color"])
	_apply_brows()


## The body texture's skin correction against the faces (normalization.json "skin_tint", per-channel
## gain; 1 when it has none).
func default_skin_tint() -> Vector3:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s/normalization.json" % [BODY_DIR, body_id]))
	var tint: Variant = data.get("skin_tint") if data is Dictionary else null
	return Vector3(float(tint[0]), float(tint[1]), float(tint[2])) if tint is Array and tint.size() == 3 else Vector3.ONE


# --- Eyes -----------------------------------------------------------------------------------------------

## Puts the current face's eye plates on (or takes them off for a whole character's head). Each plate is
## the shared mesh of eye_plate.glb placed by eyes.json ("transform_godot": plate -> head model space, the
## skeleton's space) and skinned to the head bone alone, bound at its rest: at the rest pose it lies where
## eyes.json puts it, and it follows the head bone's pose (animation, HeadScaleModifier) as the face does.
func _build_eyes() -> void:
	if _blink_tween != null:
		_cancel_blink()
		eye_expression = "open"
	for mesh in eye_meshes:
		mesh.get_parent().remove_child(mesh)
		mesh.queue_free()
	eye_meshes.clear()
	_plate_rest.clear()
	eyes = {}
	if not is_face(head_id): return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(head_folder(head_id) + "/eyes.json"))
	if not data is Dictionary: return
	eyes = data
	# A face base with its eyes on the skin has its own plates (eyes.json plate.path), shaped to its face.
	var plate_path := str(eyes.get("plate", {}).get("path", ""))
	var plates := (load("res://" + plate_path if plate_path != "" else EYE_PLATE) as PackedScene).instantiate()
	var bone_name: String = profile.get("head_scale_pivot_bone", "head")
	var bone := skeleton.find_bone(bone_name)
	if eye_material == null:
		eye_material = ShaderMaterial.new()
		eye_material.shader = EYE_SHADER
		eye_material.set_shader_parameter("lid_closure", 0.0)
	eye_material.set_shader_parameter("soft_edges", not bool(eyes.get("surface", false)))
	for side: String in ["left", "right"]:
		var placement: Dictionary = eyes["sides"][side]["transform_godot"]
		var source := plates.find_child(eyes["plate"]["mesh"][side], true, false) as MeshInstance3D
		if source == null:
			push_error("v2 eye plate mesh missing: " + str(eyes["plate"]["mesh"][side]))
			continue
		var plate := MeshInstance3D.new()
		plate.name = "Eye" + side.capitalize()
		var mesh_key := "%s:%s" % [head_id, side]
		if not _plate_meshes.has(mesh_key):
			_plate_meshes[mesh_key] = _skinned_plate(source.mesh, _transform_from(placement))
		plate.mesh = _plate_meshes[mesh_key]
		var skin := Skin.new()
		var rest_inverse := skeleton.get_bone_global_rest(bone).affine_inverse()
		skin.add_named_bind(bone_name, rest_inverse)
		_plate_rest[side] = {"t0": _transform_from(placement), "rest_inverse": rest_inverse}
		plate.skin = skin
		plate.material_override = eye_material
		skeleton.add_child(plate)
		plate.skeleton = plate.get_path_to(skeleton)
		eye_meshes.append(plate)
	plates.free()
	_apply_eyes()


static func _transform_from(placement: Dictionary) -> Transform3D:
	var columns: Array = placement["columns"]
	var origin: Array = placement["origin"]
	var axes := Basis(Vector3(columns[0][0], columns[0][1], columns[0][2]), Vector3(columns[1][0], columns[1][1], columns[1][2]),
		Vector3(columns[2][0], columns[2][1], columns[2][2]))
	return Transform3D(axes, Vector3(origin[0], origin[1], origin[2]))


## The plate mesh moved into head model space, every vertex weighted wholly to bind 0 (the head bone).
static func _skinned_plate(source: Mesh, placement: Transform3D) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var turn := placement.basis.orthonormalized()
	for index in vertices.size():
		vertices[index] = placement * vertices[index]
		if index < normals.size(): normals[index] = (turn * normals[index]).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var bones := PackedInt32Array()
	bones.resize(vertices.size() * 4)
	var weights := PackedFloat32Array()
	weights.resize(vertices.size() * 4)
	for index in vertices.size(): weights[index * 4] = 1.0
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func has_eyes() -> bool:
	return not eye_meshes.is_empty()


## The eye texture set in use: the eye type's for the face's sex ("types/dragon/female"; both sexes' sets are
## alike, the lashes come from lash_length) or the face's own (eyes.json "eye_set", e.g. placeholder_female).
func eye_set() -> String:
	var entry := find_face_pattern("eye_type", str(face_patterns.get("eye_type", "")))
	if entry.has("set"): return "%s/%s" % [entry.set, face_sex()]
	return str(eyes.get("eye_set", ""))


## The face base's sex (eyes.json "sex"; older files: from the face's own eye set).
func face_sex() -> String:
	if eyes.has("sex"): return str(eyes.sex)
	return "female" if str(eyes.get("eye_set", "")).ends_with("female") else "male"


func set_eye_color(color: Color) -> void:
	eye_color = color
	_apply_eyes()


## open / closed: swaps the eye texture (and its iris mask).
func set_eye_expression(expression: String) -> void:
	if not expression in EXPRESSIONS:
		push_error("v2 eye expression unknown: " + expression)
		return
	_cancel_blink()
	_show_eye_expression(expression)


## Closes the eyes for `duration` seconds, then opens them again (unless the expression changed meanwhile).
func blink(duration := 0.12) -> void:
	if not has_eyes() or eye_expression != "open" or _blink_tween != null: return
	var painted_lids := not bool(eyes.get("surface", false)) and get_face_pattern("eye_type") != "itome"
	_blink_tween = create_tween()
	if painted_lids:
		_blink_tween.tween_property(eye_material, "shader_parameter/lid_closure", 1.0, 0.055)
	_blink_tween.tween_callback(_show_eye_expression.bind("closed"))
	_blink_tween.tween_interval(duration)
	_blink_tween.tween_callback(_show_eye_expression.bind("open"))
	if painted_lids:
		_blink_tween.tween_property(eye_material, "shader_parameter/lid_closure", 0.0, 0.085).from(1.0)
	_blink_tween.finished.connect(func() -> void: _blink_tween = null)


func _show_eye_expression(expression: String) -> void:
	eye_expression = expression
	if eye_material != null: eye_material.set_shader_parameter("lid_closure", 0.0)
	_apply_eyes()


func _cancel_blink() -> void:
	if _blink_tween != null:
		_blink_tween.kill()
		_blink_tween = null
	if eye_material != null: eye_material.set_shader_parameter("lid_closure", 0.0)


## The lashes' length in use (0..1): set_lash_length's, or the face's default.
func get_lash_length() -> float:
	return lash_length if lash_length >= 0.0 else default_lash_length()


## The face base's own lash length (eyes.json "lash_length"; 0 for a head without it).
func default_lash_length() -> float:
	return clampf(float(eyes.get("lash_length", 0.0)), 0.0, 1.0)


## Sets the lashes' length (0 none .. 1 long); below 0 goes back to the face's default. Kept across head swaps.
func set_lash_length(value: float) -> void:
	lash_length = minf(value, 1.0) if value >= 0.0 else -1.0
	_apply_eyes()


func _apply_eyes() -> void:
	if eye_material == null or eyes.is_empty(): return
	var folder := "%s/%s" % [EYES_DIR, eye_set()]
	var texture := load("%s/%s.png" % [folder, eye_expression])
	var mask := load("%s/%s_mask.png" % [folder, eye_expression])
	eye_material.set_shader_parameter("eye_texture", texture)
	eye_material.set_shader_parameter("iris_mask", mask)
	eye_material.set_shader_parameter("eye_color", eye_color)
	eye_material.set_shader_parameter("lash_length", get_lash_length())
	for plate in eye_meshes:
		plate.material_override = eye_material


# --- Face patterns and the eye layout -------------------------------------------------------------

## face_patterns.json (read once).
static func load_face_patterns() -> Dictionary:
	if _face_patterns.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(FACE_PATTERNS_PATH))
		_face_patterns = data if data is Dictionary else {}
	return _face_patterns


## The registered pattern `id` of `kind` ({} when there is none).
static func find_face_pattern(kind: String, id: String) -> Dictionary:
	for entry: Dictionary in face_pattern_list(kind):
		if entry.get("id", "") == id: return entry
	return {}


## The registered patterns of `kind` (a kind given as another kind's name uses that kind's list).
static func face_pattern_list(kind: String) -> Array:
	var list: Variant = load_face_patterns().get(kind, [])
	if list is String: list = load_face_patterns().get(list, [])
	return list if list is Array else []


## The colour kinds also take any colour as "#rrggbb" (the edit screen's colour pickers).
const FACE_COLOR_KINDS := ["eye_color", "brow_color"]


## Picks a face pattern (face_patterns.json), or for a colour kind (FACE_COLOR_KINDS) any "#rrggbb". An id
## that is neither takes the kind's default.
func set_face_pattern(kind: String, id: String) -> void:
	var patterns := load_face_patterns()
	if not patterns.has(kind):
		push_warning("v2 face pattern kind unknown: " + kind)
		return
	if kind in FACE_COLOR_KINDS and is_color_text(id):
		id = "#" + Color.html(id).to_html(false)
	elif find_face_pattern(kind, id).is_empty():
		push_warning("v2 face pattern unknown: %s %s" % [kind, id])
		id = str(patterns.get("defaults", {}).get(kind, ""))
	face_patterns[kind] = id
	_apply_face_patterns()


## The chosen pattern of `kind`, or the kind's default when none was chosen.
func get_face_pattern(kind: String) -> String:
	return str(face_patterns.get(kind, load_face_patterns().get("defaults", {}).get(kind, "")))


## Whether `text` is a colour written as "#rrggbb" (not a pattern id).
static func is_color_text(text: String) -> bool:
	return text.begins_with("#") and Color.html_is_valid(text)


## The colour a colour kind's pattern stands for (a registered id's colour, or the "#rrggbb" itself).
static func face_pattern_color(kind: String, id: String, fallback := Color.WHITE) -> Color:
	if is_color_text(id): return Color.html(id)
	var entry := find_face_pattern(kind, id)
	return Color.html(str(entry.color)) if entry.has("color") else fallback


## Whether this head draws eyebrows (a face base whose eyes.json has "brows": the 002 faces).
func has_brows() -> bool:
	return head_mesh != null and has_eyes() and eyes.has("brows")


## The eyebrows on the head's own copy of its material (brow_color, brow_thickness).
func _apply_brows() -> void:
	if head_mesh == null or head_mesh.mesh == null: return
	for surface in head_mesh.mesh.get_surface_count():
		var material := head_mesh.get_surface_override_material(surface) as ShaderMaterial
		if material == null: continue
		if not _own_materials.has(material):
			if not has_brows(): continue
			material = material.duplicate() as ShaderMaterial
			_own_materials[material] = true
			head_mesh.set_surface_override_material(surface, material)
		material.set_shader_parameter("brow_enabled", has_brows())
		material.set_shader_parameter("brow_color", brow_color)
		material.set_shader_parameter("brow_thickness", brow_thickness)


## Whether this head can move its eyes: a face base built with the layout shape keys (its carved eye cavities
## move with the plates), or one whose eyes lie on the uncarved skin (eyes.json "surface": the plates alone move).
func has_eye_layout() -> bool:
	if not has_eyes() or not eyes.has("layout") or head_mesh == null: return false
	return bool(eyes.get("surface", false)) or head_mesh.find_blend_shape_by_name("eye_size_pos") >= 0


func _apply_face_patterns() -> void:
	for kind: String in FACE_COLOR_KINDS:
		if face_patterns.has(kind): set(kind, face_pattern_color(kind, str(face_patterns[kind]), get(kind)))
	if face_patterns.has("brow_thickness"):
		brow_thickness = float(find_face_pattern("brow_thickness", str(face_patterns["brow_thickness"])).get("thickness", brow_thickness))
	_apply_eyes()
	_apply_brows()
	var layout := {}
	for kind: String in EYE_LAYOUT_KINDS:
		if not face_patterns.has(kind): continue
		var values: Dictionary = find_face_pattern(kind, str(face_patterns[kind])).get("layout", {})
		for param: String in values: layout[param] = float(layout.get(param, 0.0)) + float(values[param])
	set_eye_layout(layout)


## Sets the eye layout directly (-1..1 per parameter of EYE_LAYOUT_PARAMS; missing = 0). Kept on a head
## without the layout, and applied when one comes.
func set_eye_layout(values: Dictionary) -> void:
	eye_layout = {}
	for param: String in EYE_LAYOUT_PARAMS:
		eye_layout[param] = clampf(float(values.get(param, 0.0)), -1.0, 1.0)
	_apply_eye_layout()


func _apply_eye_layout() -> void:
	if not has_eye_layout(): return
	var weights := _signed_weights(EYE_LAYOUT_PARAMS, eye_layout)
	for key: String in weights:
		var index := head_mesh.find_blend_shape_by_name(key)
		if index >= 0: head_mesh.set_blend_shape_value(index, weights[key])
	_update_plates()


## The shape key weights of signed values (-1..1 per parameter): <p>_pos / <p>_neg, 0..1.
static func _signed_weights(params: Array, values: Dictionary) -> Dictionary:
	var weights := {}
	for param: String in params:
		var value := float(values.get(param, 0.0))
		weights[param + "_pos"] = maxf(value, 0.0)
		weights[param + "_neg"] = maxf(-value, 0.0)
	return weights


## Moves each plate with the face's shape keys: M = I + sum(w_k * (T_k * T0^-1 - I)) for the eye layout keys
## (their own linear mix), plus sum(w_k * offset_k) for the contour keys (a translation each), put into the
## bind (vertex -> head bone: bind * v, with the plate vertices already in head model space).
func _update_plates() -> void:
	var layout := _signed_weights(EYE_LAYOUT_PARAMS, eye_layout) if has_eye_layout() else {}
	var contour := _signed_weights(FACE_SHAPE_PARAMS, face_shape) if has_face_shape() else {}
	for plate in eye_meshes:
		var side := "left" if plate.name == "EyeLeft" else "right"
		var rest: Dictionary = _plate_rest[side]
		var t0_inverse: Transform3D = (rest.t0 as Transform3D).affine_inverse()
		var x := Vector3.RIGHT
		var y := Vector3.UP
		var z := Vector3.BACK
		var origin := Vector3.ZERO
		for key: String in layout:
			var w: float = layout[key]
			if w == 0.0: continue
			var d := _transform_from(eyes["layout"][side][key]["transform_godot"]) * t0_inverse
			x += w * (d.basis.x - Vector3.RIGHT)
			y += w * (d.basis.y - Vector3.UP)
			z += w * (d.basis.z - Vector3.BACK)
			origin += w * d.origin
		for key: String in contour:
			var w: float = contour[key]
			if w == 0.0: continue
			var offset: Array = eyes["face_shape"][side][key]["godot"]
			origin += w * Vector3(offset[0], offset[1], offset[2])
		plate.skin.set_bind_pose(0, (rest.rest_inverse as Transform3D) * Transform3D(Basis(x, y, z), origin))


# --- The face contour ------------------------------------------------------------------------------

## Whether this head can change its contour (a face base built with the contour shape keys).
func has_face_shape() -> bool:
	return head_mesh != null and head_mesh.find_blend_shape_by_name("face_width_pos") >= 0 and (not has_eyes() or eyes.has("face_shape"))


## Sets one contour parameter (-1..1; FACE_SHAPE_PARAMS). Kept on a head without the keys, and applied when
## one comes.
func set_face_shape(param: String, value: float) -> void:
	if not param in FACE_SHAPE_PARAMS:
		push_warning("v2 face shape unknown: " + param)
		return
	face_shape[param] = clampf(value, -1.0, 1.0)
	_apply_face_shape()


func get_face_shape(param: String) -> float:
	return float(face_shape.get(param, 0.0))


func _apply_face_shape() -> void:
	_apply_hair_shape()
	if not has_face_shape(): return
	var weights := _signed_weights(FACE_SHAPE_PARAMS, face_shape)
	for key: String in weights:
		var index := head_mesh.find_blend_shape_by_name(key)
		if index >= 0: head_mesh.set_blend_shape_value(index, weights[key])
	_update_plates()


## The hair follows the face contour: it carries the same keys (hair_v2/hair_contour_keys.py, the face base's
## move under each strand) and takes the face's weights; 0 on a head without the contour keys.
func _apply_hair_shape() -> void:
	if hair_mesh == null or hair_mesh.mesh == null: return
	var weights := _signed_weights(FACE_SHAPE_PARAMS, face_shape if has_face_shape() else {})
	for key: String in weights:
		var index := hair_mesh.find_blend_shape_by_name(key)
		if index >= 0: hair_mesh.set_blend_shape_value(index, weights[key])


# --- Ears -----------------------------------------------------------------------------------------------

## Whether this head can change its ears (a face base built with the shape key ear_pointed).
func has_ear_shape() -> bool:
	return head_mesh != null and head_mesh.find_blend_shape_by_name(EAR_KEY) >= 0


## Sets the ear type ("human" / "pointed"); an unknown id takes "human".
func set_ear_type(id: String) -> void:
	if not EAR_TYPES.has(id):
		push_warning("v2 ear type unknown: " + id)
		id = "human"
	ear_type = id
	_apply_ear_type()


func _apply_ear_type() -> void:
	if not has_ear_shape(): return
	head_mesh.set_blend_shape_value(head_mesh.find_blend_shape_by_name(EAR_KEY), float(EAR_TYPES.get(ear_type, 0.0)))
