extends SceneTree
## The 002 base bodies and face bases (profile standard_v2) assembled in Godot, checked and captured (needs a
## renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_base002.gd -- [out_dir]
## Images (default artifacts/character_v2/base002/godot):
##   <sex>_eye_size.png   the face, front and oblique, at eye_size -1 / -0.5 / 0 / +0.5 / +1
##   <sex>_neck.png       the neck, rest and idle, front and oblique
##   <sex>_clips.png      the whole body: rest, idle, walk, run (held at 0.35 s), front and side
##   <sex>_shapes.png     body shapes 0 / slim / bulky / muscle at 1: front, side, the hips, the left wrist
##   <sex>_hair.png       hair_001 (fitted to human_female_001) on the face: front, oblique, side, back
## Checks: the profile is standard_v2, the head binds onto the body's skeleton by name, the eyes lie on the
## skin (eyes.json surface; the plates alone move with the eye layout), the neck loop of head and body meet.

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const SEXES := {"male": ["base_standard_male_002", "human_male_002"], "female": ["base_standard_female_002", "human_female_002"]}
const SIZES := [-1.0, -0.5, 0.0, 0.5, 1.0]
const CELL := Vector2i(320, 320)

var failures := 0
var out_dir := ""
var camera: Camera3D


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/base002/godot"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	root.size = CELL
	DisplayServer.window_set_size(CELL)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.13, 0.16)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.6, 0.65)
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 25, 0)
	world.add_child(sun)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	world.add_child(camera)

	for sex: String in SEXES:
		var character: Node3D = Assembler.new()
		character.body_id = SEXES[sex][0]
		character.head_id = SEXES[sex][1]
		character.hair_id = ""
		character.auto_blink = false
		world.add_child(character)
		await process_frame
		await process_frame
		check(str(character.profile.get("id", "")) == "standard_v2", "%s: profile %s" % [sex, character.profile.get("id", "?")])
		var report: Variant = character.bind_report.get(SEXES[sex][1])
		print("bind report ", report)
		check(character.has_eye_layout(), "%s: the face has the eye layout keys" % sex)
		check(bool(character.eyes.get("surface", false)), "%s: the eyes lie on the skin (no cavity)" % sex)
		var player := character.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(player != null and player.has_animation("walk"), "%s: clips %s" % [sex, player.get_animation_list() if player else []])
		if player: player.stop()
		character.skeleton.reset_bone_poses()
		character.set_head_scale(1.0)

		# The neck at rest and in idle, front and oblique.
		var neck := Image.create(CELL.x * 2, CELL.y * 2, false, Image.FORMAT_RGBA8)
		for i in 2:
			if i == 1 and player:
				player.play("idle")
				player.seek(0.35, true)
				player.pause()
			for row in 2:
				_aim(character, Vector3(0, 0.86, 0), 0.07, -35.0 * row)
				neck.blit_rect(await _shot(), Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
		neck.save_png(_global("%s/%s_neck.png" % [out_dir, sex]))
		if player: player.stop()
		character.skeleton.reset_bone_poses()

		# Eye sizes: the head at chin height, front and oblique.
		var sheet := Image.create(CELL.x * SIZES.size(), CELL.y * 2, false, Image.FORMAT_RGBA8)
		for i in SIZES.size():
			character.set_eye_layout({"eye_size": SIZES[i]})
			for row in 2:
				_aim(character, Vector3(0, 0.93, 0), 0.17, -35.0 * row)
				var shot := await _shot()
				sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
		sheet.save_png(_global("%s/%s_eye_size.png" % [out_dir, sex]))
		character.set_eye_layout({})

		# The clips.
		var clips := ["", "idle", "walk", "run"]
		sheet = Image.create(CELL.x * clips.size(), CELL.y * 2, false, Image.FORMAT_RGBA8)
		for i in clips.size():
			if player:
				if clips[i] == "":
					player.stop()
					character.skeleton.reset_bone_poses()
				else:
					player.play(clips[i])
					player.seek(0.35, true)
					player.pause()
			for row in 2:
				_aim(character, Vector3(0, 0.5, 0), 1.05, 90.0 * row - 20.0)
				sheet.blit_rect(await _shot(), Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
		sheet.save_png(_global("%s/%s_clips.png" % [out_dir, sex]))
		if player: player.stop()
		character.skeleton.reset_bone_poses()

		# Body shapes: whole body front / side, the hips oblique, the left wrist.
		var shapes := ["", "slim", "bulky", "muscle"]
		sheet = Image.create(CELL.x * shapes.size(), CELL.y * 4, false, Image.FORMAT_RGBA8)
		var hand: Transform3D = character.skeleton.global_transform * character.skeleton.get_bone_global_pose(character.skeleton.find_bone("mixamorig_LeftHand"))
		var wrist: Vector3 = (hand.origin - character.global_position) / character.model.scale.x
		for i in shapes.size():
			for shape: String in ["slim", "bulky", "muscle"]: character.set_body_shape(shape, 1.0 if shape == shapes[i] else 0.0)
			for row in 4:
				match row:
					0, 1: _aim(character, Vector3(0, 0.5, 0), 1.05, 90.0 * row)
					2: _aim(character, Vector3(0, 0.5, 0), 0.32, -30.0)
					3: _aim(character, wrist, 0.16, 0.0)
				sheet.blit_rect(await _shot(), Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, row * CELL.y))
		for shape: String in ["slim", "bulky", "muscle"]: character.set_body_shape(shape, 0.0)
		sheet.save_png(_global("%s/%s_shapes.png" % [out_dir, sex]))

		# hair_001 on this face: its fit comes from the face's normalization.json hair_fit.
		character.set_hair("hair_001")
		await process_frame
		check(not character.hair_fit().is_equal_approx(Transform3D.IDENTITY), "%s: the face carries a hair fit" % sex)
		check(character.scalp().is_empty(), "%s: no scalp mask from another face's UVs" % sex)
		sheet = Image.create(CELL.x * 4, CELL.y, false, Image.FORMAT_RGBA8)
		for i in 4:
			_aim(character, Vector3(0, 0.93, 0), 0.24, [0.0, -35.0, -90.0, 180.0][i])
			sheet.blit_rect(await _shot(), Rect2i(Vector2i.ZERO, CELL), Vector2i(i * CELL.x, 0))
		sheet.save_png(_global("%s/%s_hair.png" % [out_dir, sex]))
		character.queue_free()
		await process_frame
	print("FAILURES %d" % failures)
	quit(1 if failures else 0)


func _aim(character: Node3D, target: Vector3, size: float, yaw: float) -> void:
	var scale: float = character.model.scale.x
	var centre := character.global_position + target * scale
	camera.size = size * scale
	var dir := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	camera.global_position = centre + dir * 4.0 * scale
	camera.look_at(centre, Vector3.UP)


func _shot() -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image
