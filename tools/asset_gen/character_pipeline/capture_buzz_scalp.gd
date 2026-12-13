extends SceneTree
## Verify buzz colour, UI, recipe round-trip and hair switching; capture both faces from five directions.
const CELL := Vector2i(320, 400)
const CROP := Vector2i(480, 600)
const VIEWS := [0.0, -45.0, -90.0, -135.0, 180.0]
var screen: Node3D
var failures := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures += 1


func run() -> void:
	var out := "res://artifacts/character_v2/buzz_scalp"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load("res://samples/JRPGCharacterEdit.tscn") as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(0.5).timeout
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		screen.set_hair("")
		screen.set_hair_tone("")
		check(screen.character.scalp().is_empty(), sex + " standard leaves bare skin")
		check(not screen.hair_picker.disabled, sex + " buzz colour picker enabled")
		var grid := Image.create(CELL.x * VIEWS.size(), CELL.y * 3, false, Image.FORMAT_RGBA8)
		for row in 3:
			var html: String = ["#26212b", "#ba4c39", "#d7b869"][row]
			screen.set_hair_tone(html)
			var paint: Dictionary = screen.character.scalp()
			check(screen.character.hair_mesh == null and not paint.is_empty(), sex + " buzz needs no hair mesh")
			check((paint.color as Color).is_equal_approx(Color(html)), sex + " selected colour applied")
			check(screen.character.head_mesh.get_surface_override_material(0).get_shader_parameter("scalp_enabled"), sex + " head paint enabled")
			check(not screen.character.body_mesh.get_surface_override_material(0).get_shader_parameter("scalp_enabled"), sex + " body stays skin")
			for column in VIEWS.size():
				grid.blit_rect(await shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
		grid.save_png(ProjectSettings.globalize_path(out + "/buzz_" + sex + ".png"))
		var recipe: Dictionary = screen.recipe()
		screen.set_hair("hair_002")
		check(screen.character.scalp().mask.resource_path.ends_with("scalp_undercoat.png"), sex + " hairstyle uses forehead-free undercoat")
		screen.set_hair_tone("")
		screen.apply_recipe(recipe)
		check(screen.character.hair_id == "" and not screen.character.scalp().is_empty(), sex + " recipe restores buzz")
		check(screen.hair_color_text() == recipe.hair_color, sex + " recipe restores colour")
		screen.set_skin_tone("#875c43")
		check(not screen.character.scalp().is_empty(), sex + " skin colour keeps scalp paint")
		screen.set_value("face_width", 0.5)
		check(not screen.character.scalp().is_empty(), sex + " contour keeps scalp paint")
		screen.set_value("face_width", 0.0)
		screen.set_skin_tone("")
		screen.set_hair_tone("")
		check(not screen.character.head_mesh.get_surface_override_material(0).get_shader_parameter("scalp_enabled"), sex + " standard clears paint")
		for hair in screen.Assembler.available_hairs():
			screen.set_hair(hair)
			check(not screen.character.scalp().is_empty(), sex + " standard undercoat " + hair)
		screen.set_hair_tone("#d54840")
		var coat_grid := Image.create(CELL.x * VIEWS.size(), CELL.y * 4, false, Image.FORMAT_RGBA8)
		for row in 4:
			screen.set_hair(["hair_002", "hair_003", "hair_011", "hair_002"][row])
			if row == 3: screen.character.hair_mesh.visible = false
			for column in VIEWS.size():
				coat_grid.blit_rect(await shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
			if row == 3: screen.character.hair_mesh.visible = true
		coat_grid.save_png(ProjectSettings.globalize_path(out + "/undercoat_" + sex + ".png"))
	print("DONE failures=%d" % failures)
	quit(1 if failures else 0)


func shot(yaw: float) -> Image:
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = false
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw)
	screen.zoom = 1.4
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.play("idle")
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var character: Node3D = screen.character
	var sk: Skeleton3D = character.skeleton
	var head := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))
	var centre: Vector3 = head.origin + Vector3.UP * .1 * character.head_height() * character.head_scale * character.model.scale.y
	var at: Vector2 = screen.camera.unproject_position(centre)
	var img := root.get_texture().get_image()
	var corner := (Vector2i(at) - CROP / 2).clamp(Vector2i.ZERO, img.get_size() - CROP)
	var region := img.get_region(Rect2i(corner, CROP))
	region.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = true
	return region
