extends SceneTree
## The character edit screen (samples/JRPGCharacterEdit.tscn) switched to the 002 base set, checked and
## captured (needs a renderer):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_edit_base002.gd -- [out_dir]
## Checks: set_base swaps body and head and keeps the sex, the recipe carries the base, eye_size works on the
## 002 faces, an old recipe without "base" keeps the current set, the skin tone recolors the untextured 002
## parts; the eyebrows' thickness and colour. Images: edit_<sex>_<eye_size>.png, edit_skin_<rrggbb>.png, edit_brows.png.

var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://artifacts/character_v2/base002/godot"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	root.size = Vector2i(1280, 720)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	var screen: Node = (load("res://samples/JRPGCharacterEdit.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	for i in 3: await process_frame
	check(screen.base == "001", "starts on the 001 set (%s)" % screen.base)
	screen.set_base("002")
	for i in 3: await process_frame
	check(screen.character.body_id == "base_standard_male_002" and screen.character.head_id == "human_male_002",
		"set_base 002: %s / %s" % [screen.character.body_id, screen.character.head_id])
	check(str(screen.character.profile.get("id", "")) == "standard_v2", "profile standard_v2")
	var data: Dictionary = screen.recipe()
	check(data.get("base") == "002" and data.get("profile") == "standard_v2", "recipe base %s profile %s" % [data.get("base"), data.get("profile")])
	screen.set_sex("female")
	for i in 3: await process_frame
	check(screen.character.body_id == "base_standard_female_002", "set_sex keeps the base: %s" % screen.character.body_id)
	screen.apply_recipe({"sex": "male"})  # an old recipe (no base)
	for i in 3: await process_frame
	check(screen.character.body_id == "base_standard_male_002", "a recipe without base keeps it: %s" % screen.character.body_id)
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		for size: String in ["small", "standard", "large"]:
			screen.set_face_pattern("eye_size", size)
			check(screen.character.get_face_pattern("eye_size") == size, "%s eye_size %s" % [sex, size])
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_global("%s/edit_%s_%s.png" % [out_dir, sex, size]))
	# The skin tone (the 002 parts are untextured: the flat toon in their albedo colour takes the recolor).
	for tone: String in ["#a8714a", "#7f9fd4"]:
		screen.set_skin_tone(tone)
		for i in 4: await process_frame
		var ok := true
		for mesh: MeshInstance3D in [screen.character.body_mesh, screen.character.head_mesh]:
			for surface in mesh.mesh.get_surface_count():
				var material := mesh.get_surface_override_material(surface) as ShaderMaterial
				ok = ok and material != null and bool(material.get_shader_parameter("skin_recolor_enabled"))
		check(ok, "skin %s: every body / head surface recolored" % tone)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_global("%s/edit_skin_%s.png" % [out_dir, tone.trim_prefix("#")]))
	# The eyebrows: thickness buttons and a colour (picker "#rrggbb"), in the head's material and the recipe,
	# kept across a skin tone change; none on 001.
	check(screen.character.has_brows(), "002 face draws eyebrows")
	screen.set_face_pattern("brow_thickness", "bold")
	screen.set_face_pattern("brow_color", "#2d6fd0")
	screen.set_skin_tone("#a8714a")
	for i in 4: await process_frame
	var head_material := screen.character.head_mesh.get_surface_override_material(0) as ShaderMaterial
	check(head_material != null and bool(head_material.get_shader_parameter("brow_enabled"))
		and is_equal_approx(float(head_material.get_shader_parameter("brow_thickness")), 3.8)
		and (head_material.get_shader_parameter("brow_color") as Color).is_equal_approx(Color.html("#2d6fd0")),
		"brow bold / #2d6fd0 in the head material after a skin change")
	var face: Dictionary = screen.recipe().get("face", {})
	check(face.get("brow_thickness") == "bold" and face.get("brow_color") == "#2d6fd0", "recipe brows %s %s" % [face.get("brow_thickness"), face.get("brow_color")])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_global("%s/edit_brows.png" % out_dir))
	screen.set_skin_tone("")
	screen.set_base("001")
	for i in 3: await process_frame
	check(screen.character.body_id == "base_standard_female_001", "back to 001: %s" % screen.character.body_id)
	check(not screen.character.has_brows(), "001 face draws no eyebrows (its own painted)")
	print("FAILURES %d" % failures)
	quit(1 if failures else 0)
