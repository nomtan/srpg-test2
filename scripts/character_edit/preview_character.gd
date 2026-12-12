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
		var strength := 0.20
		if mesh == head_mesh: strength = 0.085
		elif mesh == hair_mesh: strength = 0.10
		studio.set_shader_parameter("preview_form_strength", strength)
		mesh.set_surface_override_material(surface, studio)
