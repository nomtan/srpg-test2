extends "res://scripts/character/v2/character_assembler_v2.gd"
## Studio lighting for the painted 001 parts on the editor's turntable.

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
