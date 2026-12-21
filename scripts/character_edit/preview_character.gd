extends "res://scripts/character/v2/character_assembler_v2.gd"
## Studio lighting for the painted 001 parts on the editor's turntable.

## Round each eye of a face base (in the eye's normalised opening, eyes.json opening a / b), the normals bend to
## the eye frame's (the fitted skin's) wholly inside EYE_FLAT_INNER, back to their own by EYE_FLAT_OUTER: the
## dent the cavity and lid rings make there takes no studio shadow, and the face round it is shaded as before.
const EYE_FLAT_INNER := 1.8
const EYE_FLAT_OUTER := 3.2
## Only within this of the eye's plane (opening a units), so nothing behind or across the head moves.
const EYE_FLAT_DEPTH := 1.0
## The head meshes with their eye normals evened, by face id (shared by every preview of that face).
static var _even_heads := {}
const Hands := preload("res://scripts/character_edit/preview_hands.gd")
const NECK_DROP := 0.014
var hands := Hands.new()
var arsenal := preload("res://scripts/character_edit/preview_arsenal.gd").new()
var costume := preload("res://scripts/character_edit/costume_parts.gd").new()
var order := preload("res://scripts/character_edit/order_costume.gd").new()
var armored := false
## The equipped SwordCombat loadout ("" none): its hands close round the grips.
var held := ""
var field_toon := false
var lining := ShaderMaterial.new()


func _ready() -> void:
	super._ready()
	preload("res://scripts/character_edit/preview_run.gd").install(animation_player,skeleton,body_mesh)
	hands.attach(skeleton, body_id.contains("_female_"))
	skeleton.add_child(arsenal)
	arsenal.setup(animation_player,body_id.contains("_female_"))
	arsenal.modification_processed.connect(_follow_pose)
	_install_t_pose()
	hands.tint(skin_color)


# Standard 001 has a slight downward slope in the arms. Level both segments
# and reset every animated bone so a previous motion cannot leak into inspection.
func _install_t_pose() -> void:
	var pose := Animation.new()
	pose.loop_mode = Animation.LOOP_LINEAR
	var path := String(animation_player.get_animation("idle").track_get_path(0)).get_slice(":",0)
	for i in skeleton.get_bone_count():
		var bone := String(skeleton.get_bone_name(i))
		var rest := skeleton.get_bone_rest(i)
		var track := pose.add_track(Animation.TYPE_ROTATION_3D)
		pose.track_set_path(track,NodePath(path+":"+bone))
		var rotation := rest.basis
		if bone in ["mixamorig_LeftArm","mixamorig_RightArm","mixamorig_LeftForeArm","mixamorig_RightForeArm"]:
			var angle := -4.4 if "ForeArm" in bone else 9.5
			var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(i)).basis
			rotation = parent.inverse()*Basis(Vector3.BACK,deg_to_rad(angle if "Left" in bone else -angle))*parent*rotation
		pose.rotation_track_insert_key(track,0,rotation.get_rotation_quaternion())
		if bone == "mixamorig_Hips":
			var pos := pose.add_track(Animation.TYPE_POSITION_3D)
			pose.track_set_path(pos,NodePath(path+":"+bone))
			pose.position_track_insert_key(pos,0,rest.origin)
	animation_player.get_animation_library("").add_animation("t_pose",pose)


func _process(delta: float) -> void:
	super._process(delta)
	var grip := "" if held.is_empty() or animation_player.current_animation == "t_pose" else (held if held in ["staff", "sword_only"] else "dual")
	hands.pose(animation_player != null and animation_player.current_animation == "run", delta, grip)


# Read the solved pose before Skeleton3D restores the base animation.
func _follow_pose() -> void:
	costume.follow_legs(skeleton)
	order.animate(skeleton,animation_player.current_animation,get_process_delta_time(),arsenal.drive)


func _apply_skin_color() -> void:
	super._apply_skin_color()
	hands.tint(Color("#48383a") if armored else skin_color)


# Keep camera framing and head scaling in sync with the preview rig.
func body_chin_z() -> float:
	return super.body_chin_z() - NECK_DROP


func set_neck_length(value: float) -> void:
	super.set_neck_length(value)
	if head_modifier != null: head_modifier.neck_offset -= NECK_DROP


func _prepare_head_mesh(mesh: MeshInstance3D) -> void:
	if not is_face(head_id) or not mesh.mesh is ArrayMesh: return
	if not _even_heads.has(head_id):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(head_folder(head_id) + "/eyes.json"))
		if not data is Dictionary or not data.has("sides"): return
		_even_heads[head_id] = _even_eye_normals(mesh.mesh as ArrayMesh, data)
	mesh.mesh = _even_heads[head_id]


## A copy of the head mesh (every surface, shape key, material) with the normals round the eyes evened.
static func _even_eye_normals(source: ArrayMesh, eye_data: Dictionary) -> ArrayMesh:
	var frames: Array[Transform3D] = []
	for side: String in ["left", "right"]:
		if eye_data["sides"].has(side): frames.append(_transform_from(eye_data["sides"][side]["transform_godot"]))
	var opening: Dictionary = eye_data.get("opening", {"a": 1.0, "b": 1.0})
	var aspect := float(opening["a"]) / float(opening["b"])
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count(): mesh.add_blend_shape(source.get_blend_shape_name(shape))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var shapes := source.surface_get_blend_shape_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		# Per vertex: the eye normal it bends to and how far (0: its own).
		var targets := PackedVector3Array()
		targets.resize(vertices.size())
		var amounts := PackedFloat32Array()
		amounts.resize(vertices.size())
		for frame in frames:
			var to_plate := frame.affine_inverse()
			var normal := frame.basis.z.normalized()
			for index in vertices.size():
				var p := to_plate * vertices[index]
				if absf(p.z) > EYE_FLAT_DEPTH: continue
				var amount := 1.0 - smoothstep(EYE_FLAT_INNER, EYE_FLAT_OUTER, Vector2(p.x, p.y * aspect).length())
				if amount > amounts[index]:
					amounts[index] = amount
					targets[index] = normal
		arrays[Mesh.ARRAY_NORMAL] = _bent(arrays[Mesh.ARRAY_NORMAL], targets, amounts)
		arrays[Mesh.ARRAY_TANGENT] = null
		for shape: Array in shapes:
			shape[Mesh.ARRAY_NORMAL] = _bent(shape[Mesh.ARRAY_NORMAL], targets, amounts)
			shape[Mesh.ARRAY_TANGENT] = null
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, shapes, {}, flags)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
		mesh.surface_set_name(surface, source.surface_get_name(surface))
	return mesh


static func _bent(normals: Variant, targets: PackedVector3Array, amounts: PackedFloat32Array) -> Variant:
	if not normals is PackedVector3Array or (normals as PackedVector3Array).size() != amounts.size(): return normals
	var out := normals as PackedVector3Array
	for index in out.size():
		if amounts[index] > 0.0: out[index] = out[index].lerp(targets[index], amounts[index]).normalized()
	return out


func _apply_flat_toon_to(mesh: MeshInstance3D) -> void:
	super._apply_flat_toon_to(mesh)
	if profile.get("id", "") != "standard": return
	for surface in mesh.mesh.get_surface_count():
		var flat := mesh.get_surface_override_material(surface) as ShaderMaterial
		if flat == null or flat.shader != CHARACTER_TOON: continue
		if flat.get_shader_parameter("preview_form_strength"): continue
		var studio := flat.duplicate() as ShaderMaterial
		if field_toon:
			studio.set_shader_parameter("shade_strength", 1.0)
			mesh.set_surface_override_material(surface, studio)
			continue
		var strength := 0.20
		if mesh == head_mesh: strength = 0.085
		elif mesh == hair_mesh: strength = 0.10
		studio.set_shader_parameter("preview_form_strength", strength)
		mesh.set_surface_override_material(surface, studio)


func _prepare_neck_join(mesh: MeshInstance3D) -> void:
	if mesh != body_mesh or not profile.has("neck_cut"):
		super._prepare_neck_join(mesh)
		return
	mesh.mesh = NeckJoin.prepare(mesh.mesh, profile.neck_cut, false, _sculpt.bind(body_id.contains("_female_")), Hands.trim)


# Change the silhouette in bind space, fading out before the shared neck loop.
static func _sculpt(p: Vector3, female: bool) -> Vector3:
	var x := absf(p.x)
	if x > 0.345:
		# Recess the cut edge inside the new palm, even on irregular wrist triangles.
		var amount := smoothstep(0.345,0.357,x)
		return (Vector3(signf(p.x)*0.361,0.748,-0.022)-p)*amount*0.58
	var shoulder := smoothstep(0.045, 0.12, x) * (1.0 - smoothstep(0.13, 0.215, x)) * smoothstep(0.72, 0.81, p.y)
	var waist := 1.0 - smoothstep(0.0, 0.095, absf(p.y - 0.60))
	var hip := 1.0 - smoothstep(0.0, 0.092, absf(p.y - 0.485))
	var thigh := 1.0 - smoothstep(0.0, 0.11, absf(p.y - 0.405))
	var knee := 1.0 - smoothstep(0.0, 0.06, absf(p.y - 0.30))
	var calf := 1.0 - smoothstep(0.0, 0.09, absf(p.y - 0.217))
	var ankle := 1.0 - smoothstep(0.0, 0.068, absf(p.y - 0.094))
	# Draw the knee and ankle under the hip. Fade the medial offset out at the inseam.
	var inset := (0.026 if female else 0.020) * (1.0 - smoothstep(0.06,0.48,p.y))
	var dx := x * ((0.025 if female else 0.06) * waist + (0.067 if female else 0.035) * hip)
	dx -= inset * smoothstep(0.0,0.038,x)
	dx -= 0.009 * thigh * smoothstep(0.0,0.032,x) * (1.0 - smoothstep(0.05,0.115,x))
	dx -= (x - 0.10) * calf * 0.13 + (x - 0.118) * ankle * 0.10
	var dz := 0.004 * knee - (p.z + 0.018) * calf * 0.10 + p.z * thigh * 0.035
	var drop := 0.006 if female else 0.014
	return Vector3(signf(p.x)*dx, -drop * shoulder, dz)


func dress(outfit: String, gear: String, dye: Color, cape: String, cape_color: Color) -> void:
	armored = gear == "order"
	if armored:
		lining.shader = preload("res://scripts/character_edit/armor_lining.gdshader")
		lining.set_shader_parameter("tone",skin_color if has_skin_color() else Color("#fbdaba"))
	body_mesh.material_override = lining if armored else null
	var female := body_id.contains("_female_")
	var heavy := get_body_shape("bulky")
	var muscle := get_body_shape("muscle")
	var slim := get_body_shape("slim")
	var mantle := cape == "mantle"
	hands.tint(Color("#48383a") if armored else skin_color)
	costume.update(skeleton,outfit == "ranger" and not armored,gear == "sentinel",dye,
		female,heavy,muscle,slim,mantle)
	order.update(skeleton,armored,mantle,cape_color,female,heavy,muscle,slim)
	for surface in body_mesh.mesh.get_surface_count():
		var mat := body_mesh.get_surface_override_material(surface) as ShaderMaterial
		if mat == null: continue
		mat.set_shader_parameter("studio_body", true)

		mat.set_shader_parameter("tunic", outfit == "ranger")
		mat.set_shader_parameter("guards", gear == "sentinel")
		mat.set_shader_parameter("cloth", dye)
