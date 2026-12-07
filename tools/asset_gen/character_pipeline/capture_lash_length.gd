extends SceneTree
## The lash length of samples/JRPGCharacterEdit.tscn (まつ毛, 0 none .. 1 long; eye_plate.gdshader draws the
## lashes from the eye mask's G), checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_lash_length.gd -- [out_dir]
## Images (default artifacts/character_v2/lash_length):
##   lashes_{male,female}.png  rows open front, open oblique, closed front, 糸目 front; columns LENGTHS
##   edit_{male,female}.png    the whole screen with the まつ毛 slider, face framing
## Checks: each face's default (eyes.json lash_length: male none, female 0.7) reaches the shader, the slider
## drives it, the sex switch takes the new face's default, recipes save / load it, reset goes back to the
## face's own, an old recipe (no length) keeps it, values are clamped, and both face bases are the same head.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const CELL := Vector2i(300, 240)
const LENGTHS := [0.0, 0.35, 0.7, 1.0]
const ROWS := [["open", 0.0, "standard"], ["open", -35.0, "standard"], ["closed", 0.0, "standard"], ["open", 0.0, "itome"]]

var failures := 0
var screen: Node3D
var out_dir := ""


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/lash_length"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout

	var defaults := {"male": 0.0, "female": 0.7}
	var meshes := {}
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var character: Node3D = screen.character
		meshes[sex] = character.head_mesh.mesh.get_faces().size()
		check(is_equal_approx(character.get_lash_length(), defaults[sex]) and is_equal_approx(_shader_length(character), defaults[sex])
			and screen.recipe().face.lash_length == -1.0,
			"%s: the face's default lash length %.2f reaches the shader (recipe -1: the face's own)" % [sex, character.get_lash_length()])
		for value: float in [0.0, 0.5, 1.0]:
			screen.set_value("lash_length", value)
			check(is_equal_approx(_shader_length(character), value) and is_equal_approx(screen.recipe().face.lash_length, value),
				"%s: the slider at %.1f sets the shader and the recipe" % [sex, value])
		screen.reset_recipe()

		var grid := Image.create(CELL.x * LENGTHS.size(), CELL.y * ROWS.size(), false, Image.FORMAT_RGBA8)
		grid.fill(Color(0.1, 0.1, 0.12))
		for row in ROWS.size():
			for column in LENGTHS.size():
				screen.reset_recipe()
				screen.set_face_pattern("eye_type", ROWS[row][2])
				screen.set_eyes_closed(ROWS[row][0] == "closed")
				screen.set_value("lash_length", LENGTHS[column])
				grid.blit_rect(await _eye_shot(ROWS[row][1]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
		screen.set_eyes_closed(false)
		grid.save_png(_global(out_dir + "/lashes_%s.png" % sex))
		print("CAPTURE lashes_%s.png" % sex)
		screen.reset_recipe()
		screen.set_framing("face")
		screen.face_front()
		await _save_screen("edit_%s.png" % sex)
	check(meshes.male == meshes.female, "both face bases are the same head (%d / %d triangle corners)" % [meshes.male, meshes.female])

	# Recipes: the sex switch takes the new face's default, save / load, reset, an old recipe, clamping.
	screen.set_sex("male")
	screen.set_value("lash_length", 0.9)
	screen.set_sex("female")
	check(is_equal_approx(screen.character.get_lash_length(), 0.7), "the sex switch takes the female face's lashes")
	screen.set_value("lash_length", 0.25)
	var saved: Dictionary = screen.recipe()
	screen.save_recipe()
	screen.reset_recipe()
	check(is_equal_approx(screen.character.get_lash_length(), 0.7), "reset goes back to the face's own length")
	screen.load_recipe()
	check(screen.recipe() == saved and is_equal_approx(screen.character.get_lash_length(), 0.25), "a saved length loads back: " + str(screen.recipe().face))
	screen.apply_recipe({"face": {"eye_type": "star"}})
	check(is_equal_approx(screen.character.get_lash_length(), 0.25), "an old recipe (no length) keeps the length")
	screen.apply_recipe({"face": {"lash_length": 3.0}})
	check(screen.character.get_lash_length() == 1.0, "a length past 1 is clamped")
	screen.reset_recipe()
	print("LASH_LENGTH_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


func _shader_length(character: Node3D) -> float:
	return float(character.eye_material.get_shader_parameter("lash_length"))


## The character's left eye (the panel hidden, the idle pose held), cropped round its plate.
func _eye_shot(yaw_deg: float) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = 0.85
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	# The left plate's middle: its mesh (head model space) through its bind onto the head bone's pose.
	var character: Node3D = screen.character
	var plate: MeshInstance3D = character.eye_meshes[0]
	var skeleton: Skeleton3D = character.skeleton
	var bone := skeleton.find_bone(plate.skin.get_bind_name(0))
	var centre: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone) * plate.skin.get_bind_pose(0) * plate.mesh.get_aabb().get_center()
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - CELL / 2 - Vector2i(0, 50)).clamp(Vector2i.ZERO, image.get_size() - CELL)
	_ui(true)
	return image.get_region(Rect2i(corner, CELL))


func _save_screen(file: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_global(out_dir + "/" + file))
	print("CAPTURE ", file)


func _ui(visible: bool) -> void:
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = visible


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
