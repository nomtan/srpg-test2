extends SceneTree
## Drives samples/JRPGCharacterEdit.tscn and captures it (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_character_edit.gd -- [out_dir]
## Images (default artifacts/character_edit): default.png, preset_<n>.png, shape_<key>.png, walk_bulky.png,
## upper_{muscle,slim,bulky}.png, side_bulky.png, zoom_slim.png.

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
	# Save, change, load.
	screen.apply_recipe({"head_ratio": 6.7, "height_scale": 1.05, "shapes": {"slim": 0.4}})
	var saved: Dictionary = screen.recipe()
	screen.save_recipe()
	screen.apply_recipe(screen.DEFAULT)
	screen.load_recipe()
	check(screen.recipe() == saved, "a saved recipe loads back: " + str(screen.recipe()))
	print("CHARACTER_EDIT_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


func _shot(out_dir: String, file: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir + "/" + file
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("CAPTURE ", path)
