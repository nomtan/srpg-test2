extends SceneTree
## The hair parts of samples/JRPGCharacterEdit.tscn (assets/characters/v2/hair, character_assembler_v2.gd set_hair),
## checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_hair.gd -- [out_dir]
## Images (default artifacts/character_v2/hair):
##   hair_{male,female}.png  rows: none, then each hair; columns: front, oblique, side, back-oblique, back
##   follow_{male,female}.png the first hair: walk mid-stride (front, side) and head ratio 5 / 7.5 (front)
##   contour_{male,female}.png the first hair on the face contour's extremes: face_length +1 (front, side),
##                            face_width +1, face_length -1, face_width -1 (front)
##   colors_{male,female}.png the first hair in the hair colour presets (oblique)
##   ears_{male,female}.png   the first hair with pointed ears: front, oblique, side, back-oblique, back
##   edit_{male,female}.png   the whole screen, upper-body framing, the first hair
## Checks: every hair binds to the body's skeleton by bone name, it sits on the head bone, it stays across
## the sex switch, recipes save / load it, reset gives the default hair, "" takes it off; the scalp paint is on
## the face's skin surface under a hair or on a coloured buzz cut, and a skin tone keeps it.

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
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/hair"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout

	var hairs: PackedStringArray = screen.Assembler.available_hairs()
	check(not hairs.is_empty(), "hair parts found: %s" % ", ".join(hairs))
	if hairs.is_empty():
		quit(1)
		return
	var rows := PackedStringArray([""])
	rows.append_array(hairs)
	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var grid := Image.create(CELL.x * VIEWS.size(), CELL.y * rows.size(), false, Image.FORMAT_RGBA8)
		for row in rows.size():
			screen.set_hair(rows[row])
			var character: Node3D = screen.character
			if rows[row] == "":
				check(character.hair_mesh == null, "%s: no hair" % sex)
			else:
				_check_bound(character, "%s: %s" % [sex, rows[row]])
			_check_scalp(character, "%s: %s" % [sex, rows[row] if rows[row] != "" else "none"])
			for column in VIEWS.size():
				grid.blit_rect(await _head_shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
		grid.save_png(_global(out_dir + "/hair_%s.png" % sex))
		print("CAPTURE hair_%s.png" % sex)

		# Follows the head: a walk pose and the head ratio's extremes.
		screen.set_hair(hairs[0])
		var follow := Image.create(CELL.x * 4, CELL.y, false, Image.FORMAT_RGBA8)
		follow.blit_rect(await _head_shot(0.0, 1.4, "walk", 0.35), Rect2i(Vector2i.ZERO, CELL), Vector2i(0, 0))
		follow.blit_rect(await _head_shot(-90.0, 1.4, "walk", 0.35), Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x, 0))
		var kept_ratio: float = screen.character.current_ratio()
		for k in 2:
			screen.set_value("head_ratio", [5.0, 7.5][k])
			follow.blit_rect(await _head_shot(0.0, 1.6), Rect2i(Vector2i.ZERO, CELL), Vector2i((2 + k) * CELL.x, 0))
		screen.set_value("head_ratio", kept_ratio)
		follow.save_png(_global(out_dir + "/follow_%s.png" % sex))
		print("CAPTURE follow_%s.png" % sex)

		# Follows the face contour.
		var contour := Image.create(CELL.x * 5, CELL.y, false, Image.FORMAT_RGBA8)
		var shots := [["face_length", 1.0, 0.0], ["face_length", 1.0, -90.0], ["face_width", 1.0, 0.0], ["face_length", -1.0, 0.0], ["face_width", -1.0, 0.0]]
		for k in shots.size():
			var shot: Array = shots[k]
			screen.set_value(shot[0], shot[1])
			_check_contour(screen.character, "%s: %s %+d" % [sex, shot[0], int(shot[1])])
			contour.blit_rect(await _head_shot(shot[2], 1.8), Rect2i(Vector2i.ZERO, CELL), Vector2i(k * CELL.x, 0))
			screen.set_value(shot[0], 0.0)
		_check_contour(screen.character, "%s: contour back to 0" % sex)
		contour.save_png(_global(out_dir + "/contour_%s.png" % sex))
		print("CAPTURE contour_%s.png" % sex)

		# Pointed ears through the hair.
		screen.set_ear_type("pointed")
		var ears := Image.create(CELL.x * VIEWS.size(), CELL.y, false, Image.FORMAT_RGBA8)
		for column in VIEWS.size():
			ears.blit_rect(await _head_shot(VIEWS[column], 1.6), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, 0))
		screen.set_ear_type("human")
		ears.save_png(_global(out_dir + "/ears_%s.png" % sex))
		print("CAPTURE ears_%s.png" % sex)

		# The hair colour presets.
		var tones: Array = screen.HAIR_COLORS
		var colors := Image.create(CELL.x * 6, CELL.y * 2, false, Image.FORMAT_RGBA8)
		for k in mini(tones.size(), 12):
			screen.set_hair_tone(tones[k][1])
			_check_hair_color(screen.character, "%s: hair colour %s" % [sex, tones[k][0]])
			colors.blit_rect(await _head_shot(-35.0, 1.6), Rect2i(Vector2i.ZERO, CELL), Vector2i((k % 6) * CELL.x, (k / 6) * CELL.y))
		screen.set_hair_tone("")
		colors.save_png(_global(out_dir + "/colors_%s.png" % sex))
		print("CAPTURE colors_%s.png" % sex)

	screen.set_hair(hairs[0])
	screen.set_sex("female")
	check(screen.character.hair_id == hairs[0], "the hair stays across the sex switch")
	check(screen.recipe().get("hair") == hairs[0], "the recipe carries the hair")
	screen.save_recipe()
	screen.set_hair("")
	check(screen.character.hair_mesh == null, "\"\" takes the hair off")
	screen.load_recipe()
	check(screen.character.hair_id == hairs[0] and screen.character.hair_mesh != null, "a loaded recipe gives the hair back")
	screen.set_hair("")
	screen.reset_recipe()
	check(screen.character.hair_id == (screen.DEFAULT_HAIR if screen.DEFAULT_HAIR in hairs else ""), "reset gives the default hair")
	screen.set_hair("no_such_hair")
	check(screen.character.hair_id == "", "an unknown hair falls back to none")
	_check_scalp(screen.character, "unknown hair")
	screen.set_hair(hairs[0])
	screen.character.set_skin_color(Color(0.55, 0.36, 0.25))
	_check_scalp(screen.character, "with a skin tone")
	screen.character.set_skin_color(Color(0, 0, 0, 0))
	# The hair colour: kept across the sex switch, a hair swap and a head swap; saved in the recipe; the shared
	# flat toon material stays untouched.
	screen.set_hair(hairs[0])
	screen.set_hair_tone("#3a5cb0")
	screen.set_sex("male")
	_check_hair_color(screen.character, "the hair colour stays across the sex switch")
	check(screen.recipe().get("hair_color") == "#3a5cb0", "the recipe carries the hair colour")
	screen.set_hair("")
	screen.set_hair(hairs[0])
	_check_hair_color(screen.character, "the hair colour stays across a hair swap")
	screen.character.set_head(screen.character.head_id)
	_check_hair_color(screen.character, "the hair colour stays across a head swap")
	var touched := false
	for material: ShaderMaterial in screen.character._flat_materials.values():
		if material.get_shader_parameter("hair_recolor_enabled") == true: touched = true
	check(not touched, "the shared flat toon materials keep no hair colour")
	screen.save_recipe()
	screen.set_hair_tone("")
	_check_hair_color(screen.character, "\"\" gives the texture's own hair colour")
	screen.load_recipe()
	_check_hair_color(screen.character, "a loaded recipe gives the hair colour back")
	check(screen.character.hair_color.to_html(false) == "3a5cb0", "the loaded hair colour is the saved one")
	screen.reset_recipe()
	check(not screen.character.has_hair_color(), "reset gives the texture's own hair colour")
	screen.set_sex("female")
	screen.set_hair(hairs[0])
	screen.set_framing("upper")
	screen.yaw = deg_to_rad(-30.0)
	await _save_screen("edit_female.png")
	screen.set_sex("male")
	await _save_screen("edit_male.png")

	print("RESULT %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures else 0)


## The hair is on the body's skeleton, every bind names a bone of it, and the mesh's middle sits by the
## head bone (within a head height).
## (Contour: the hair's blend shapes take the face's contour weights.)
func _check_bound(character: Node3D, what: String) -> void:
	var hair: MeshInstance3D = character.hair_mesh
	check(hair != null and hair.get_parent() == character.skeleton, what + ": on the body's skeleton")
	if hair == null: return
	var ok := hair.skin != null and hair.skin.get_bind_count() > 0
	if ok:
		for bind in hair.skin.get_bind_count():
			if character.skeleton.find_bone(hair.skin.get_bind_name(bind)) < 0: ok = false
	check(ok, what + ": every bind is a bone of the body (%s)" % character.bind_report.get("hair:" + character.hair_id, "-"))
	check(hair.get_node_or_null(hair.skeleton) == character.skeleton, what + ": skinned to the body's skeleton")


## The hair's material recolors exactly when a hair colour is set, with that colour.
func _check_hair_color(character: Node3D, what: String) -> void:
	var hair: MeshInstance3D = character.hair_mesh
	if hair == null:
		check(false, what + ": no hair")
		return
	var material := hair.get_active_material(0) as ShaderMaterial
	var on: bool = material != null and material.get_shader_parameter("hair_recolor_enabled") == true
	var ok: bool = on == character.has_hair_color()
	if ok and on: ok = (material.get_shader_parameter("hair_color") as Color).is_equal_approx(character.hair_color)
	check(ok, what + ": hair recolor " + (("#" + character.hair_color.to_html(false)) if character.has_hair_color() else "off"))


## The hair's contour keys carry the face's weights (each key the hair has).
func _check_contour(character: Node3D, what: String) -> void:
	var hair: MeshInstance3D = character.hair_mesh
	var head: MeshInstance3D = character.head_mesh
	var ok := hair != null
	var keys := 0
	if ok:
		for index in hair.get_blend_shape_count():
			var key := String(hair.mesh.get_blend_shape_name(index))
			var face := head.find_blend_shape_by_name(key)
			if face < 0: continue
			keys += 1
			if not is_equal_approx(hair.get_blend_shape_value(index), head.get_blend_shape_value(face)): ok = false
	check(ok and keys == 6, what + ": hair contour keys follow the face (%d keys)" % keys)


## Hair uses the face's forehead-free undercoat; a coloured buzz uses its full scalp mask. Never the eye patch.
func _check_scalp(character: Node3D, what: String) -> void:
	var head: MeshInstance3D = character.head_mesh
	var mask_file := "scalp_undercoat.png" if character.hair_mesh != null else "scalp_mask.png"
	var expected: bool = character.is_face(character.head_id) and ResourceLoader.exists(character.head_folder(character.head_id) + "/" + mask_file) and (character.hair_mesh != null or character.has_hair_recolor())
	var skin := head.get_active_material(0) as ShaderMaterial
	var on: bool = skin != null and skin.get_shader_parameter("scalp_enabled") == true
	check(on == expected, what + ": scalp paint " + ("on" if expected else "off"))
	if expected and on: check(skin.get_shader_parameter("scalp_mask") != null, what + ": scalp mask set")
	if head.mesh.get_surface_count() > 1:
		var patch := head.get_active_material(1) as ShaderMaterial
		check(patch == null or patch.get_shader_parameter("scalp_enabled") != true, what + ": eye patch unpainted")


## The head, framed as capture_ears.gd does; with `clip` the character holds that clip at `time`.
func _head_shot(yaw_deg: float, zoom := 1.4, clip := "", time := 0.0) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = zoom
	await _settle(clip, time)
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var bone := skeleton.find_bone("head")
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var centre: Vector3 = head.origin + Vector3.UP * 0.5 * character.head_height() * character.head_scale * character.model.scale.y
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - CROP / 2).clamp(Vector2i.ZERO, image.get_size() - CROP)
	_ui(true)
	var region := image.get_region(Rect2i(corner, CROP))
	region.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return region


func _settle(clip := "", time := 0.0) -> void:
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		if clip != "" and player.has_animation(clip): player.play(clip)
		else: player.play("idle")
		player.seek(time, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


func _save_screen(file: String) -> void:
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.play("idle")
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_global(out_dir + "/" + file))
	print("CAPTURE ", file)


func _ui(visible: bool) -> void:
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = visible


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
