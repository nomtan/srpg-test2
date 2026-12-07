extends SceneTree
## The face contour of samples/JRPGCharacterEdit.tscn (face base shape keys face_length / face_width /
## jaw_angle, -1..1), checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_face_contour.gd -- [out_dir]
## Images (default artifacts/character_v2/face_contour):
##   contour_{male,female}_{front,oblique}.png  rows face_length, face_width, jaw_angle; columns -1, 0, +1
##   mix_{male,female}.png                      a few mixes with eye types (front, oblique)
##   edit_{male,female}.png                     the whole screen with the contour sliders, face framing
## Checks: the keys are there and follow the sliders, the plates move by eyes.json face_shape (added to the eye
## layout), the contour stays across the sex switch, recipes save / load it, reset clears it, an old recipe
## (no contour) leaves it as it is.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const CELL := Vector2i(320, 400)
## The region cut out of the screen round the head (scaled down to CELL).
const CROP := Vector2i(480, 600)
const PARAMS := ["face_length", "face_width", "jaw_angle"]
const MIXES := [
	["標準", {}, "standard"],
	["面長・シャープ", {"face_length": 1.0, "face_width": -0.6, "jaw_angle": 1.0}, "standard"],
	["丸顔", {"face_length": -0.8, "face_width": 0.8, "jaw_angle": -0.4}, "standard"],
	["角顔・竜眼", {"face_length": 0.3, "face_width": 0.6, "jaw_angle": -1.0}, "dragon"],
	["細面・糸目", {"face_length": 0.6, "face_width": -1.0, "jaw_angle": 0.6}, "itome"],
]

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
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/face_contour"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout

	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var character: Node3D = screen.character
		check(character.has_face_shape(), "%s: the face base has the contour keys and eyes.json face_shape" % sex)
		# The sliders drive the keys, the plates follow by the offsets.
		for param: String in PARAMS:
			for value: float in [-1.0, -0.5, 0.7, 1.0]:
				screen.set_value(param, value)
				var pos: float = character.head_mesh.get_blend_shape_value(character.head_mesh.find_blend_shape_by_name(param + "_pos"))
				var neg: float = character.head_mesh.get_blend_shape_value(character.head_mesh.find_blend_shape_by_name(param + "_neg"))
				var key := param + ("_pos" if value > 0.0 else "_neg")
				var worst := 0.0
				for plate: MeshInstance3D in character.eye_meshes:
					var side := "left" if plate.name == "EyeLeft" else "right"
					var rest: Dictionary = character._plate_rest[side]
					var moved: Vector3 = ((rest.rest_inverse as Transform3D).affine_inverse() * plate.skin.get_bind_pose(0)).origin
					var offset: Array = character.eyes["face_shape"][side][key]["godot"]
					worst = maxf(worst, moved.distance_to(absf(value) * Vector3(offset[0], offset[1], offset[2])))
				check(is_equal_approx(pos, maxf(value, 0.0)) and is_equal_approx(neg, maxf(-value, 0.0)) and worst < 1e-5,
					"%s %s %+.1f: keys pos %.2f / neg %.2f, plates off the offset by %.6f" % [sex, param, value, pos, neg, worst])
			screen.set_value(param, 0.0)
		# With an eye type that moves the eyes, the two moves add up.
		screen.set_face_pattern("eye_type", "dragon")
		var layout_only := _plate_origins(character)
		screen.set_value("face_width", 1.0)
		var both := _plate_origins(character)
		var add_ok := true
		for side: String in both:
			var offset: Array = character.eyes["face_shape"][side]["face_width_pos"]["godot"]
			add_ok = add_ok and (both[side] - layout_only[side]).distance_to(Vector3(offset[0], offset[1], offset[2])) < 1e-5
		check(add_ok, "%s: the contour's plate move adds to the eye layout's" % sex)
		screen.reset_recipe()

		# The grids: rows the parameters, columns -1 / 0 / +1.
		for view: Array in [["front", 0.0], ["oblique", -35.0]]:
			var grid := Image.create(CELL.x * 3, CELL.y * PARAMS.size(), false, Image.FORMAT_RGBA8)
			grid.fill(Color(0.1, 0.1, 0.12))
			for row in PARAMS.size():
				for column in 3:
					screen.reset_recipe()
					screen.set_value(PARAMS[row], float(column - 1))
					grid.blit_rect(await _head_shot(view[1]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
			grid.save_png(_global(out_dir + "/contour_%s_%s.png" % [sex, view[0]]))
			print("CAPTURE contour_%s_%s.png" % [sex, view[0]])
		var mix := Image.create(CELL.x * MIXES.size(), CELL.y * 2, false, Image.FORMAT_RGBA8)
		for index in MIXES.size():
			screen.reset_recipe()
			screen.apply_recipe({"face": {"eye_type": MIXES[index][2], "contour": MIXES[index][1]}})
			mix.blit_rect(await _head_shot(0.0), Rect2i(Vector2i.ZERO, CELL), Vector2i(index * CELL.x, 0))
			mix.blit_rect(await _head_shot(-35.0), Rect2i(Vector2i.ZERO, CELL), Vector2i(index * CELL.x, CELL.y))
		mix.save_png(_global(out_dir + "/mix_%s.png" % sex))
		print("CAPTURE mix_%s.png" % sex)
		screen.set_framing("face")
		screen.face_front()
		await _save_screen("edit_%s.png" % sex)
		screen.reset_recipe()

	# Recipes: the contour stays across the sex switch, saves and loads, reset clears it, an old recipe keeps it.
	screen.set_sex("male")
	screen.apply_recipe({"face": {"contour": {"face_length": 0.4, "face_width": -0.3, "jaw_angle": 0.8}}})
	screen.set_sex("female")
	var contour: Dictionary = screen.recipe().face.contour
	check(is_equal_approx(contour.face_length, 0.4) and is_equal_approx(contour.face_width, -0.3) and is_equal_approx(contour.jaw_angle, 0.8)
		and is_equal_approx(screen.character.get_face_shape("jaw_angle"), 0.8), "the contour carries over to the female face: " + str(contour))
	var saved: Dictionary = screen.recipe()
	screen.save_recipe()
	screen.reset_recipe()
	check(screen.recipe().face.contour.values().all(func(v: float) -> bool: return v == 0.0), "reset clears the contour")
	screen.load_recipe()
	check(screen.recipe() == saved, "a saved contour loads back: " + str(screen.recipe().face))
	screen.apply_recipe({"face": {"eye_type": "star"}})
	check(is_equal_approx(screen.recipe().face.contour.jaw_angle, 0.8), "an old recipe (no contour) keeps the contour")
	screen.apply_recipe({"face": {"contour": {"jaw_angle": 5.0}}})
	check(screen.character.get_face_shape("jaw_angle") == 1.0, "a contour value past 1 is clamped")
	screen.reset_recipe()
	print("FACE_CONTOUR_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


func _plate_origins(character: Node3D) -> Dictionary:
	var out := {}
	for plate: MeshInstance3D in character.eye_meshes:
		var side := "left" if plate.name == "EyeLeft" else "right"
		var rest: Dictionary = character._plate_rest[side]
		out[side] = ((rest.rest_inverse as Transform3D).affine_inverse() * plate.skin.get_bind_pose(0)).origin
	return out


## The head (the panel hidden, the idle pose held), cropped round the head bone.
func _head_shot(yaw_deg: float) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = 1.4
	await _settle()
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var bone := skeleton.find_bone("head")
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	# The head bone sits at the chin: the middle of the head is about half a head above it.
	var centre: Vector3 = head.origin + Vector3.UP * 0.5 * character.head_height() * character.head_scale * character.model.scale.y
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
