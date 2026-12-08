extends SceneTree
## The ears of samples/JRPGCharacterEdit.tscn (face base shape key ear_pointed, the ear type "human" / "pointed"),
## checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_ears.gd -- [out_dir]
## Images (default artifacts/character_v2/ears):
##   ears_{male,female}.png  rows: the ear types; columns: front, oblique, side, back-oblique, back
##   close_{male,female}.png the ear close up: rows the ear types; columns side, back-side, front-side, behind, behind (other side)
##   edit_{male,female}.png  the whole screen, face framing, pointed ears
## Checks: the key is on both faces and follows the ear type, the type stays across the sex switch, recipes
## save / load it, reset and an old recipe (no ear type) give the human ear.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const CELL := Vector2i(320, 400)
const CROP := Vector2i(480, 600)
const VIEWS := [0.0, -45.0, -90.0, -135.0, 180.0]
const CLOSE_VIEWS := [-90.0, -115.0, -65.0, -160.0, 160.0]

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
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/ears"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout

	var types: Array = screen.EAR_TYPES if "EAR_TYPES" in screen else [["human", "人間"]]
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var character: Node3D = screen.character
		if character.has_method("has_ear_shape"):
			check(character.has_ear_shape(), "%s: the face base has the ear key" % sex)
		var grid := Image.create(CELL.x * VIEWS.size(), CELL.y * types.size(), false, Image.FORMAT_RGBA8)
		for row in types.size():
			if screen.has_method("set_ear_type"):
				screen.set_ear_type(types[row][0])
				var index: int = character.head_mesh.find_blend_shape_by_name("ear_pointed")
				var want := 1.0 if types[row][0] == "pointed" else 0.0
				check(index >= 0 and is_equal_approx(character.head_mesh.get_blend_shape_value(index), want),
					"%s: ear type %s sets ear_pointed to %.0f" % [sex, types[row][0], want])
			for column in VIEWS.size():
				grid.blit_rect(await _head_shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
		grid.save_png(_global(out_dir + "/ears_%s.png" % sex))
		print("CAPTURE ears_%s.png" % sex)
		if screen.has_method("set_ear_type"):
			var close := Image.create(CELL.x * CLOSE_VIEWS.size(), CELL.y * types.size(), false, Image.FORMAT_RGBA8)
			for row in types.size():
				screen.set_ear_type(types[row][0])
				for column in CLOSE_VIEWS.size():
					close.blit_rect(await _head_shot(CLOSE_VIEWS[column], 0.9, true), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
			close.save_png(_global(out_dir + "/close_%s.png" % sex))
			print("CAPTURE close_%s.png" % sex)

	if screen.has_method("set_ear_type"):
		screen.set_ear_type("pointed")
		screen.set_sex("female")
		check(screen.character.ear_type == "pointed", "the ear type stays across the sex switch")
		check(screen.recipe().face.get("ear_type") == "pointed", "the recipe carries the ear type")
		screen.save_recipe()
		screen.set_ear_type("human")
		screen.load_recipe()
		check(screen.character.ear_type == "pointed", "a loaded recipe gives the ear type back")
		screen.set_framing("face")
		screen.yaw = deg_to_rad(-35.0)
		await _save_screen("edit_female.png")
		screen.set_sex("male")
		await _save_screen("edit_male.png")
		screen.reset_recipe()
		check(screen.character.ear_type == "human", "reset gives the human ear")
		screen.set_ear_type("pointed")
		screen.apply_recipe({"face": {"eye_type": "standard"}})
		check(screen.character.ear_type == "pointed", "a recipe without an ear type leaves it as it is")

	print("RESULT %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures else 0)


## The head (or with `ear` the left ear: its middle in head model space, posed with the head bone).
func _head_shot(yaw_deg: float, zoom := 1.4, ear := false) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = zoom
	await _settle()
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var bone := skeleton.find_bone("head")
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var centre: Vector3 = head.origin + Vector3.UP * 0.5 * character.head_height() * character.head_scale * character.model.scale.y
	if ear:
		# v2_ears.EAR_CENTRE (Blender y .0345, z .917) at x .05, in Godot axes (x, z, -y).
		var posed := skeleton.global_transform * skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
		centre = posed * Vector3(0.05, 0.917, -0.0345)
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - CROP / 2).clamp(Vector2i.ZERO, image.get_size() - CROP)
	_ui(true)
	var region := image.get_region(Rect2i(corner, CROP))
	region.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return region


func _settle() -> void:
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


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
