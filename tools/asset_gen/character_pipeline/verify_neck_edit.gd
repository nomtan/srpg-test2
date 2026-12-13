extends SceneTree
## Rendered neck regression: godot --path . --script res://tools/asset_gen/character_pipeline/verify_neck_edit.gd -- [output]

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ") + message)
	if not ok: failures += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var output := args[0] if not args.is_empty() else "res://artifacts/neck_edit/verified"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	root.size = Vector2i(1280, 800)
	DisplayServer.window_set_size(root.size)
	var screen = load("res://samples/JRPGCharacterEdit.tscn").instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	check(screen.sliders.has("neck_length"), "neck length control is present")
	await create_timer(1.0).timeout
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = false
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		screen.set_framing("upper")
		screen.zoom = 0.65
		var character = screen.character
		var original_height: float = character.standing_height()
		for length: float in [-1.0, 0.0, 1.0]:
			screen.set_value("neck_length", length)
			check(is_equal_approx(character.standing_height(), original_height + length * character.NECK_LENGTH_EXTENT), sex + " standing height follows neck extension")
			var grid := Image.create(1280 * 3, 800, false, Image.FORMAT_RGBA8)
			for view in 3:
				screen.yaw = [0.0, PI * 0.5, PI][view]
				character.play_animation("idle")
				character.animation_player.seek(0.0, true)
				character.animation_player.pause()
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var shot := root.get_texture().get_image()
				grid.blit_rect(shot, Rect2i(0, 0, 1280, 800), Vector2i(view * 1280, 0))
			grid.save_png(ProjectSettings.globalize_path(output + "/%s_%s.png" % [sex, str(length)]))
			# Modifier translations must not accumulate with a paused AnimationPlayer.
			var neck: int = character.skeleton.find_bone(character.profile.neck_bone)
			var before: Vector3 = character.skeleton.get_bone_pose_position(neck)
			for frame in 12: await process_frame
			check(before.is_equal_approx(character.skeleton.get_bone_pose_position(neck)), sex + " paused neck position is stable")
		# Recipe round trip includes the neck; older recipes and reset start at the original length.
		screen.apply_recipe({"neck_length": 0.6, "head_ratio": 6.7, "skin_color": "#a8714a"})
		var saved: Dictionary = screen.recipe()
		screen.reset_recipe()
		check(is_zero_approx(character.neck_length), sex + " reset restores neck length")
		screen.apply_recipe(saved)
		check(screen.recipe() == saved, sex + " recipe round trip")
		screen.apply_recipe({"head_ratio": 6.0})
		check(is_zero_approx(character.neck_length), sex + " old recipe restores original length")
		screen.set_value("neck_length", 10.0)
		check(is_equal_approx(character.neck_length, 1.0), sex + " neck length clamps")
		# Extremes of head ratio, neck thickness, skin tone and animated pose.
		for ratio: float in [5.0, 7.5]:
			screen.apply_recipe({"head_ratio": ratio, "neck_length": -1.0 if ratio == 5.0 else 1.0,
				"neck_thin": 0.0 if ratio == 5.0 else 1.0, "skin_color": "#a8714a"})
			for clip: String in ["walk", "run"]:
				character.play_animation(clip)
				character.animation_player.seek(0.25, true)
				character.animation_player.pause()
				screen.yaw = -0.35
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(ProjectSettings.globalize_path(output + "/%s_%.1f_%s.png" % [sex, ratio, clip]))
		screen.reset_recipe()
	print("NECK_EDIT failures=", failures)
	quit(1 if failures else 0)
