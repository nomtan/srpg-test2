extends SceneTree
## One hair part on the character edit screen and its fit by hand (character_assembler_v2.gd set_hair_adjust),
## checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_hair_adjust.gd -- [hair id] [out_dir]
## Images (default hair_009, artifacts/character_v2/hair_adjust):
##   <hair>_{female,male}.png  front, oblique, side, back-oblique, back
##   <hair>_adjust.png         female, front: as fitted, then each of up / down, front / back, size, width at -1 and +1
##                             (side view for front / back)
## Checks: the fit moves the hair's binds (not the head's), 0 gives the fitted binds back, the recipe saves and
## loads it, a new hairstyle starts at 0.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const CELL := Vector2i(320, 400)
const CROP := Vector2i(480, 600)
const VIEWS := [0.0, -45.0, -90.0, -135.0, 180.0]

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
	var hair := args[0] if args.size() > 0 else "hair_009"
	out_dir = args[1] if args.size() > 1 else "res://artifacts/character_v2/hair_adjust"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout

	for sex: String in ["female", "male"]:
		screen.set_sex(sex)
		screen.set_hair(hair)
		check(screen.character.hair_id == hair, "%s: %s on" % [sex, hair])
		var grid := Image.create(CELL.x * VIEWS.size(), CELL.y, false, Image.FORMAT_RGBA8)
		for column in VIEWS.size():
			grid.blit_rect(await _head_shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, 0))
		grid.save_png(_global(out_dir + "/%s_%s.png" % [hair, sex]))
		print("CAPTURE %s_%s.png" % [hair, sex])

	screen.set_sex("female")
	screen.set_hair(hair)
	var character: Node3D = screen.character
	var fitted: Transform3D = character.hair_mesh.skin.get_bind_pose(0)
	var head_bind: Transform3D = character.head_mesh.skin.get_bind_pose(0) if character.head_mesh.skin != null else Transform3D()
	var cells: Array = [[0.0, "", 0.0]]
	for entry: Array in screen.HAIR_ADJUSTS:
		for value in [-1.0, 1.0]: cells.append([-90.0 if entry[0] == "hair_depth" else 0.0, entry[0], value])
	var sheet := Image.create(CELL.x * 5, CELL.y * 2, false, Image.FORMAT_RGBA8)
	for k in cells.size():
		var cell: Array = cells[k]
		screen.reset_hair_adjust()
		if cell[1] != "": screen.set_value(cell[1], cell[2])
		if cell[1] != "":
			check(not character.hair_mesh.skin.get_bind_pose(0).is_equal_approx(fitted), "%s %+d moves the hair" % [cell[1], int(cell[2])])
		sheet.blit_rect(await _head_shot(cell[0]), Rect2i(Vector2i.ZERO, CELL), Vector2i((k % 5) * CELL.x, (k / 5) * CELL.y))
	sheet.save_png(_global(out_dir + "/%s_adjust.png" % hair))
	print("CAPTURE %s_adjust.png" % hair)
	if character.head_mesh.skin != null:
		check(character.head_mesh.skin.get_bind_pose(0).is_equal_approx(head_bind), "the head's binds stay")
	screen.reset_hair_adjust()
	check(character.hair_mesh.skin.get_bind_pose(0).is_equal_approx(fitted), "reset gives the fitted binds back")

	screen.set_value("hair_height", 0.5)
	screen.set_value("hair_size", -0.25)
	var recipe: Dictionary = screen.recipe()
	check(is_equal_approx(float(recipe.hair_adjust.hair_height), 0.5) and is_equal_approx(float(recipe.hair_adjust.hair_size), -0.25), "the recipe has the fit")
	screen.reset_hair_adjust()
	screen.apply_recipe(recipe)
	check(is_equal_approx(screen.character.get_hair_adjust("hair_height"), 0.5), "the recipe loads the fit")
	var other: String = "hair_001" if hair != "hair_001" else "hair_002"
	screen.set_hair(other)
	check(is_zero_approx(screen.character.get_hair_adjust("hair_height")), "a new hairstyle starts at 0")
	screen.apply_recipe({"hair": hair})
	check(is_zero_approx(screen.character.get_hair_adjust("hair_size")), "a recipe without a fit: 0")

	print("DONE failures=%d" % failures)
	quit(1 if failures > 0 else 0)


func _head_shot(yaw_deg: float, zoom := 1.4) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = zoom
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.play("idle")
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head"))
	var centre: Vector3 = head.origin + Vector3.UP * 0.5 * character.head_height() * character.head_scale * character.model.scale.y
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - CROP / 2).clamp(Vector2i.ZERO, image.get_size() - CROP)
	_ui(true)
	var region := image.get_region(Rect2i(corner, CROP))
	region.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return region


func _ui(visible: bool) -> void:
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = visible


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
