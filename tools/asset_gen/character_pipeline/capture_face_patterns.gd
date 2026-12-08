extends SceneTree
## The face patterns of samples/JRPGCharacterEdit.tscn (face_patterns.json: eye_type, eye_size, eye_color; the colour
## also any "#rrggbb" from the colour picker), checked and captured (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_face_patterns.gd -- [out_dir]
## Images (default artifacts/character_v2/eye_types):
##   types_{male,female}_{front,oblique,closed}.png  every eye type (face_patterns.json order, 4 per row), each
##                                                  in its SHOWCASE colour; closed: the closed texture
##   colors_{male,female}.png                       the eye colours on the standard type
##   sizes_{male,female}.png                        the eye sizes (face_patterns.json order); rows: standard front,
##                                                  standard oblique, standard closed, dragon front
##   edit_{male,female}.png                         the whole screen with the face panel, face framing
##   follow_{male,female}.png                       the dragon type following the head: rows idle, walk, run
##                                                  (held at 0.35 s); columns head ratio 5.0 / 7.5 x neck thin 0 / 1
## Checks: each type's texture set on both plates (one material), the closed texture, the colours and the
## colour picker keeping the type, 30 characters with their own patterns sharing the plate meshes, recipes (save /
## load, an old recipe, the sex switch), the head without eye plates, auto blink.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const CELL := Vector2i(380, 190)
const PER_ROW := 4
## The colour each type is shown in (the character sheet's).
const SHOWCASE := {
	"standard": "blue", "itome": "blue", "dragon": "gold", "demon": "red", "mystic": "violet", "devil": "gold",
	"spiral": "grey", "star": "black", "blank": "grey", "pale": "grey",
}

var failures := 0
var screen: Node3D
var out_dir := ""
var hold := 0.0  # the time _settle holds the current clip at


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/eye_types"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout
	var types: Array = Assembler.face_pattern_list("eye_type")
	var colors: Array = Assembler.face_pattern_list("eye_color")
	check(screen.recipe().face == screen.default_face(), "the default face: " + str(screen.recipe().face))
	check(not types.any(func(entry: Dictionary) -> bool: return entry.id == "odd") and not screen.recipe().face.has("eye_color_odd"),
		"no odd eyes (removed 2026-12-08)")

	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var character: Node3D = screen.character
		var own_set: String = character.eyes.get("eye_set", "")
		# Every type: its texture set on both plates, one material.
		for entry: Dictionary in types:
			screen.set_face_pattern("eye_type", entry.id)
			var wanted: String = "%s/%s" % [entry.set, sex] if entry.has("set") else own_set
			var texture: Texture2D = character.eye_material.get_shader_parameter("eye_texture")
			var materials_ok: bool = character.eye_meshes.all(func(plate: MeshInstance3D) -> bool: return plate.material_override == character.eye_material)
			check(character.eye_set() == wanted and texture != null and texture.resource_path.contains("/%s/" % wanted) and materials_ok,
				"%s type %s: set %s, one material" % [sex, entry.id, wanted])
		# The grids.
		for view: Array in [["front", 0.0, "open"], ["oblique", -35.0, "open"], ["closed", 0.0, "closed"]]:
			var grid := Image.create(CELL.x * PER_ROW, CELL.y * ceili(types.size() / float(PER_ROW)), false, Image.FORMAT_RGBA8)
			grid.fill(Color(0.1, 0.1, 0.12))
			for index in types.size():
				var id: String = types[index].id
				screen.apply_recipe({"face": {"eye_type": id, "eye_color": SHOWCASE[id]}})
				character.set_eye_expression(view[2])
				grid.blit_rect(await _face_shot(view[1]), Rect2i(Vector2i.ZERO, CELL), Vector2i(index % PER_ROW * CELL.x, index / PER_ROW * CELL.y))
			character.set_eye_expression("open")
			grid.save_png(_global(out_dir + "/types_%s_%s.png" % [sex, view[0]]))
			print("CAPTURE types_%s_%s.png" % [sex, view[0]])
		# The colours on the standard type; the type stays.
		screen.set_face_pattern("eye_type", "standard")
		var strip := Image.create(CELL.x * 3, CELL.y * ceili(colors.size() / 3.0), false, Image.FORMAT_RGBA8)
		for index in colors.size():
			screen.set_face_pattern("eye_color", colors[index].id)
			check(character.eye_color.is_equal_approx(Color.html(colors[index].color)) and character.get_face_pattern("eye_type") == "standard",
				"%s colour %s: %s, type kept" % [sex, colors[index].id, colors[index].color])
			strip.blit_rect(await _face_shot(0.0), Rect2i(Vector2i.ZERO, CELL), Vector2i(index % 3 * CELL.x, index / 3 * CELL.y))
		strip.save_png(_global(out_dir + "/colors_%s.png" % sex))
		# The sizes: the eye_size layout keys and the plates follow; the type and the colour stay.
		var sizes: Array = Assembler.face_pattern_list("eye_size")
		check(character.has_eye_layout() and screen.face_buttons.has("eye_size") and
			screen.face_buttons.eye_size.values().all(func(button: Button) -> bool: return not button.disabled), "%s: the size buttons enabled" % sex)
		var rows := [["standard", 0.0, "open"], ["standard", -35.0, "open"], ["standard", 0.0, "closed"], ["dragon", 0.0, "open"]]
		var size_grid := Image.create(CELL.x * sizes.size(), CELL.y * rows.size(), false, Image.FORMAT_RGBA8)
		for row in rows.size():
			for index in sizes.size():
				var entry: Dictionary = sizes[index]
				screen.apply_recipe({"face": {"eye_type": rows[row][0], "eye_size": entry.id, "eye_color": "blue"}})
				character.set_eye_expression(rows[row][2])
				var value: float = entry.layout.eye_size
				var head: MeshInstance3D = character.head_mesh
				var pos := head.get_blend_shape_value(head.find_blend_shape_by_name("eye_size_pos"))
				var neg := head.get_blend_shape_value(head.find_blend_shape_by_name("eye_size_neg"))
				if row == 0 or row == 3:
					check(is_equal_approx(character.eye_layout.eye_size, value) and is_equal_approx(pos, maxf(value, 0.0)) and is_equal_approx(neg, maxf(-value, 0.0))
						and character.get_face_pattern("eye_type") == rows[row][0] and character.eye_color.is_equal_approx(Color.html("#4d80d9"))
						and screen.face_buttons.eye_size[entry.id].button_pressed,
						"%s size %s on %s: eye_size %.1f (keys +%.2f / -%.2f), type and colour kept" % [sex, entry.id, rows[row][0], value, pos, neg])
				size_grid.blit_rect(await _face_shot(rows[row][1]), Rect2i(Vector2i.ZERO, CELL), Vector2i(index * CELL.x, row * CELL.y))
		character.set_eye_expression("open")
		size_grid.save_png(_global(out_dir + "/sizes_%s.png" % sex))
		print("CAPTURE sizes_%s.png" % sex)
		screen.apply_recipe({"face": {"eye_size": "standard"}})
		# Closed keeps the type and the colour (V3).
		screen.apply_recipe({"face": {"eye_type": "dragon", "eye_color": "#12ab34"}})
		screen.set_eyes_closed(true)
		check(character.eye_expression == "closed" and character.eye_set() == "types/dragon/" + sex and
			(character.eye_material.get_shader_parameter("eye_texture") as Texture2D).resource_path.ends_with("dragon/%s/closed.png" % sex) and
			character.eye_material.get_shader_parameter("eye_color").is_equal_approx(Color.html("#12ab34")), "%s: closed, type and colour kept" % sex)
		screen.set_eyes_closed(false)
		# The screen as it looks.
		screen.apply_recipe({"face": {"eye_type": "dragon", "eye_color": "gold"}})
		screen.set_framing("face")
		screen.yaw = deg_to_rad(-20.0)
		_ui(true)
		await _settle()
		await _save_screen("edit_%s.png" % sex)
		# Following the head: the clips, the head ratios and the neck.
		var columns := [[5.0, 0.0], [5.0, 1.0], [7.5, 0.0], [7.5, 1.0]]
		var clips := ["idle", "walk", "run"]
		var follow := Image.create(CELL.x * columns.size(), CELL.y * clips.size(), false, Image.FORMAT_RGBA8)
		hold = 0.35
		for column in columns.size():
			screen.apply_recipe({"head_ratio": columns[column][0], "neck_thin": columns[column][1]})
			for row in clips.size():
				screen.play(clips[row])
				follow.blit_rect(await _face_shot(-25.0), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
			check(character.eye_set() == "types/dragon/" + sex, "%s ratio %.1f neck %.0f: the type kept through the clips" % [sex, columns[column][0], columns[column][1]])
		hold = 0.0
		follow.save_png(_global(out_dir + "/follow_%s.png" % sex))
		print("CAPTURE follow_%s.png" % sex)
		screen.play("idle")
		screen.apply_recipe({"head_ratio": 6.0, "height_scale": 1.0, "shapes": {}})

	# Recipes.
	screen.set_sex("male")
	screen.apply_recipe({"face": {"eye_type": "star", "eye_color": "green"}})
	var saved: Dictionary = screen.recipe()
	screen.save_recipe()
	screen.reset_recipe()
	check(screen.recipe().face == screen.default_face(), "reset: the default face")
	screen.load_recipe()
	check(screen.recipe() == saved, "a saved face loads back: " + str(screen.recipe().face))
	screen.set_sex("female")
	# The lashes take the new face's own length (capture_lash_length.gd); the rest carries over.
	var carried: Dictionary = saved.face.duplicate(true)
	carried["lash_length"] = -1.0
	check(screen.recipe().face == carried, "the face carries over to the female body: " + str(screen.recipe().face))
	screen.apply_recipe({"head_ratio": 7.0, "height_scale": 1.0, "shapes": {}})
	check(screen.recipe().face == carried, "a build preset leaves the face: " + str(screen.recipe().face))
	var old := FileAccess.open(screen.RECIPE_PATH, FileAccess.WRITE)
	old.store_string(JSON.stringify({"profile": "standard", "sex": "male", "head_ratio": 6.0, "height_scale": 1.0, "shapes": {}, "skin_color": ""}))
	old.close()
	screen.load_recipe()
	check(screen.recipe().face == screen.default_face() and screen.sex == "male", "an old recipe without a face loads with the default face")
	old = FileAccess.open(screen.RECIPE_PATH, FileAccess.WRITE)
	old.store_string(JSON.stringify({"profile": "standard", "sex": "male", "head_ratio": 6.0, "height_scale": 1.0, "shapes": {}, "skin_color": "",
		"face": {"eye_color": "green", "eye_size": "large", "eye_shape": "upturn"}}))
	old.close()
	screen.load_recipe()
	check(screen.recipe().face.eye_color == "green" and screen.recipe().face.eye_type == "standard",
		"a recipe of the size / shape patterns loads (its colour kept, the type the default): " + str(screen.recipe().face))
	screen.apply_recipe({"face": {"eye_type": "nope"}})
	check(screen.recipe().face.eye_type == "standard", "an unknown pattern id falls back to the default")
	# The colour picker: any colour, kept in the recipe as "#rrggbb", back from a saved recipe.
	screen.apply_recipe({"face": {"eye_type": "dragon", "eye_color": "blue"}})
	var eye_picker: ColorPickerButton = screen.eye_pickers.eye_color
	eye_picker.color = Color.html("#12ab34")
	eye_picker.color_changed.emit(eye_picker.color)
	var picked: Dictionary = screen.recipe().face
	check(picked.eye_color == "#12ab34" and picked.eye_type == "dragon" and screen.character.eye_color.is_equal_approx(Color.html("#12ab34"))
		and screen.character.eye_material.get_shader_parameter("eye_color").is_equal_approx(Color.html("#12ab34"))
		and screen.eye_color_labels.eye_color.text == "#12ab34",
		"the picker sets any colour: " + str(picked))
	screen.save_recipe()
	screen.reset_recipe()
	screen.load_recipe()
	check(screen.recipe().face == picked and screen.eye_pickers.eye_color.color.is_equal_approx(Color.html("#12ab34")),
		"picked colours load back: " + str(screen.recipe().face))
	screen.apply_recipe({"face": {"eye_type": "standard", "eye_color": "#zz0000"}})
	check(screen.recipe().face.eye_color == screen.default_face().eye_color, "a colour that is not one falls back to the default")
	# A recipe saved with odd eyes: the type falls back to the default, the right eye's colour is dropped.
	screen.apply_recipe({"face": {"eye_type": "odd", "eye_color": "red", "eye_color_odd": "blue"}})
	# (eye_size "large": the size / shape recipe above; its id is one of today's sizes.)
	check(screen.recipe().face == {"eye_type": "standard", "eye_size": "large", "eye_color": "red", "contour": screen.default_face().contour, "ear_type": "human", "lash_length": screen.default_face().lash_length}, "an old odd-eyed recipe loads without the odd eyes: " + str(screen.recipe().face))

	# A head without eye plates: the patterns are kept but do nothing, the buttons are off.
	var character: Node3D = screen.character
	screen.apply_recipe({"face": {"eye_type": "star"}})
	for id: String in character.available_heads():
		if character.is_face(id): continue
		character.set_head(id)
		screen._refresh()
		var button: Button = screen.face_buttons.eye_type.star
		check(not character.has_eyes() and button.disabled and screen.face_note.visible, "head %s: no eyes, the buttons disabled" % id)
		break
	character.set_head("human_male_001")
	screen._refresh()
	check(character.eye_set().begins_with("types/star/") and not screen.face_buttons.eye_type.star.disabled and not screen.eye_pickers.eye_color.disabled,
		"back on the face base: the kept type applies again")

	# 30 characters with their own patterns: the patterns do not mix, the plate meshes are shared.
	var crowd: Array[Node3D] = []
	var picks: Array[Dictionary] = []
	for index in 30:
		var made: Node3D = Assembler.new()
		made.body_id = "base_standard_male_001" if index % 2 == 0 else "base_standard_female_001"
		made.head_id = "human_male_001" if index % 2 == 0 else "human_female_001"
		made.auto_blink = false
		made.position = Vector3(5.0 + index % 6, 0, float(index / 6))
		screen.add_child(made)
		var pick := {}
		for kind: String in ["eye_type", "eye_size", "eye_color"]:
			pick[kind] = str(Assembler.face_pattern_list(kind).pick_random().id)
			made.set_face_pattern(kind, pick[kind])
		crowd.append(made)
		picks.append(pick)
	var own := true
	var meshes := {}
	var skins := {}
	var materials := {}
	for index in crowd.size():
		var made := crowd[index]
		for kind: String in picks[index]: own = own and made.get_face_pattern(kind) == picks[index][kind]
		own = own and made.eye_color.is_equal_approx(Color.html(Assembler.find_face_pattern("eye_color", picks[index].eye_color).color))
		var type_entry: Dictionary = Assembler.find_face_pattern("eye_type", picks[index].eye_type)
		var wanted: String = "%s/%s" % [type_entry.set, made.face_sex()] if type_entry.has("set") else made.eyes.get("eye_set", "")
		own = own and made.eye_set() == wanted
		for plate: MeshInstance3D in made.eye_meshes:
			meshes[plate.mesh] = true
			skins[plate.skin] = true
			materials[plate.material_override] = true
	check(own, "30 characters keep their own patterns")
	check(meshes.size() == 4 and skins.size() == 60 and materials.size() == 30,
		"plate meshes shared per face and side (%d), one Skin per plate (%d), one eye material per character (%d)" % [meshes.size(), skins.size(), materials.size()])
	for made in crowd: made.queue_free()

	# Auto blink.
	character = screen.character
	character.set_head("human_male_001")
	character.blink_interval = Vector2(0.2, 0.3)
	screen.set_auto_blink(true)
	var closed_seen := false
	for frame in 90:
		await process_frame
		closed_seen = closed_seen or character.eye_expression == "closed"
	screen.set_auto_blink(false)
	await create_timer(0.5).timeout
	check(closed_seen and character.eye_expression == "open", "auto blink closes the eyes now and then and opens them again")
	print("FACE_PATTERNS_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


## The face close up (the panel hidden, the animation held), cropped round the eyes and brows.
func _face_shot(yaw_deg: float) -> Image:
	_ui(false)
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = 1.25
	await _settle()
	var character: Node3D = screen.character
	# The plates' rest centre carried by the head bone's pose (the head scale and the idle pose move it).
	var skeleton: Skeleton3D = character.skeleton
	var bone := skeleton.find_bone("head")
	var pose := skeleton.get_bone_global_pose(bone) * skeleton.get_bone_global_rest(bone).affine_inverse()
	var centre := Vector3.ZERO
	for plate: MeshInstance3D in character.eye_meshes:
		centre += skeleton.global_transform * (pose * plate.get_aabb().get_center())
	centre /= maxf(character.eye_meshes.size(), 1)
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	# (The plates' centre lies a little behind and below the eyes seen from the front; the brows above.)
	var corner := Vector2i(at) - CELL / 2 - Vector2i(0, 70)
	corner = corner.clamp(Vector2i.ZERO, image.get_size() - CELL)
	_ui(true)
	return image.get_region(Rect2i(corner, CELL))


func _settle() -> void:
	var player: AnimationPlayer = screen.character.animation_player
	if player != null and (player.current_animation == "idle" or hold > 0.0):
		player.seek(hold, true)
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
