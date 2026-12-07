extends SceneTree
## Drives samples/JRPGCharacterEdit.tscn and captures it (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_character_edit.gd -- [out_dir]
## Images (default artifacts/character_edit): default.png, preset_<n>.png, shape_<key>.png, walk_bulky.png,
## upper_{muscle,slim,bulky}.png, side_bulky.png, zoom_slim.png; the female base: female_default.png,
## female_side.png, female_upper[_back].png, female_preset_<n>.png, female_walk.png, female_run.png,
## female_neck_thick.png (neck_thin 0), female_upper_test4.png (another head on her body).

const SCENE := "res://samples/JRPGCharacterEdit.tscn"

var failures := 0
var screen: Node3D


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://artifacts/character_edit"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false  # no blink in the shots
	root.add_child(screen)
	await create_timer(1.0).timeout
	var character: Node3D = screen.character
	check(character.get_parent().name == "Turntable", "the character placed in the scene is used")
	check(Array(character.body_shapes()) == ["slim", "bulky", "muscle"], "body shape keys: " + str(character.body_shapes()))
	await _shot(out_dir, "default.png")
	for index in screen.PRESETS.size():
		var preset: Array = screen.PRESETS[index]
		screen.apply_recipe({"head_ratio": preset[1], "height_scale": preset[2], "shapes": preset[3]})
		check(absf(character.current_ratio() - preset[1]) < 0.01, "%s: %.1f heads" % [preset[0], character.current_ratio()])
		await _shot(out_dir, "preset_%d.png" % index)
	for shape: String in ["slim", "bulky", "muscle"]:
		screen.apply_recipe({"head_ratio": 6.0, "shapes": {shape: 1.0}})
		check(is_equal_approx(character.get_body_shape(shape), 1.0), shape + " at 100%")
		await _shot(out_dir, "shape_%s.png" % shape)
	screen.apply_recipe({"head_ratio": 6.0, "shapes": {"bulky": 1.0}})
	screen.yaw = PI * 0.5
	await _shot(out_dir, "side_bulky.png")
	screen.yaw = deg_to_rad(-20.0)
	screen.play("walk")
	await create_timer(0.45).timeout
	await _shot(out_dir, "walk_bulky.png")
	screen.play("idle")
	screen.apply_recipe({"head_ratio": 6.0, "shapes": {"muscle": 1.0}})
	screen.set_framing("upper")
	await _shot(out_dir, "upper_muscle.png")
	for shape: String in ["slim", "bulky"]:
		screen.apply_recipe({"head_ratio": 6.0, "shapes": {shape: 1.0}})
		await _shot(out_dir, "upper_%s.png" % shape)
	screen.set_framing("full")
	screen.zoom = 0.5
	screen.apply_recipe({"head_ratio": 6.0, "shapes": {"slim": 1.0}})
	await _shot(out_dir, "zoom_slim.png")
	screen.set_framing("full")
	screen.zoom = 1.0
	# Sex: the female base body and head replace the male's, keeping the build.
	screen.apply_recipe({"head_ratio": 6.4, "height_scale": 0.97, "shapes": {"slim": 0.3}, "skin_color": ""})
	screen.set_sex("female")
	character = screen.character
	check(character.body_id == "base_standard_female_001" and character.head_id == "human_female_001",
		"female body and head: %s / %s" % [character.body_id, character.head_id])
	check(screen.recipe().sex == "female" and absf(character.current_ratio() - 6.4) < 0.01
		and is_equal_approx(character.height_scale, 0.97) and is_equal_approx(character.get_body_shape("slim"), 0.3),
		"the build carries over to the female body: " + str(screen.recipe()))
	check(Array(character.body_shapes()) == ["slim", "bulky", "muscle"], "female body shape keys: " + str(character.body_shapes()))
	check(turntable_count() == 1, "one character on the turntable")
	check(is_equal_approx(character.neck_thin, 1.0), "the female body's own thin neck: %.2f" % character.neck_thin)
	screen.apply_recipe({"head_ratio": 6.0, "height_scale": 1.0, "shapes": {}})
	await _shot(out_dir, "female_default.png")
	screen.yaw = PI * 0.5
	await _shot(out_dir, "female_side.png")
	screen.yaw = deg_to_rad(-20.0)
	screen.set_framing("upper")
	await _shot(out_dir, "female_upper.png")
	screen.yaw = PI
	await _shot(out_dir, "female_upper_back.png")
	screen.yaw = deg_to_rad(-20.0)
	screen.set_value("neck_thin", 0.0)
	await _shot(out_dir, "female_neck_thick.png")
	screen.set_value("neck_thin", 1.0)
	character.set_head("test4")
	await _shot(out_dir, "female_upper_test4.png")
	character.set_head("human_female_001")
	screen.set_framing("full")
	for index in screen.PRESETS.size():
		var preset: Array = screen.PRESETS[index]
		screen.apply_recipe({"head_ratio": preset[1], "height_scale": preset[2], "shapes": preset[3]})
		await _shot(out_dir, "female_preset_%d.png" % index)
	screen.apply_recipe({"head_ratio": 6.0, "height_scale": 1.0, "shapes": {}})
	screen.play("walk")
	await create_timer(0.45).timeout
	await _shot(out_dir, "female_walk.png")
	screen.play("run")
	await create_timer(0.3).timeout
	await _shot(out_dir, "female_run.png")
	screen.play("idle")
	screen.set_sex("male")
	character = screen.character
	check(character.body_id == "base_standard_male_001", "back to the male body")
	check(is_equal_approx(character.neck_thin, 0.0), "the male body's neck: %.2f" % character.neck_thin)
	# Save, change, load.
	screen.apply_recipe({"head_ratio": 6.7, "height_scale": 1.05, "shapes": {"slim": 0.4}})
	var saved: Dictionary = screen.recipe()
	screen.save_recipe()
	screen.apply_recipe(screen.DEFAULT)
	screen.load_recipe()
	check(screen.recipe() == saved, "a saved recipe loads back: " + str(screen.recipe()))
	screen.set_sex("female")
	screen.apply_recipe({"head_ratio": 6.2, "skin_color": "#d9a77c"})
	saved = screen.recipe()
	screen.save_recipe()
	screen.set_sex("male")
	screen.load_recipe()
	check(screen.recipe() == saved and screen.sex == "female", "a saved female recipe loads back as female: " + str(screen.recipe()))
	print("CHARACTER_EDIT_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


func turntable_count() -> int:
	return screen.turntable.get_children().filter(func(node: Node) -> bool: return not node.is_queued_for_deletion()).size()


func _shot(out_dir: String, file: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir + "/" + file
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("CAPTURE ", path)
