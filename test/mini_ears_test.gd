extends SceneTree
## godot --headless --path . --script res://test/mini_ears_test.gd

const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Ears := preload("res://scripts/character_edit/mini_ears.gd")

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	printerr("FAIL ", what)
	failed = true

func run() -> void:
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	var fields: Dictionary = editor.fields
	check(fields.ears.selected == 0 and not editor.ear_length_row.visible, "starts with the standard ears")
	for sex in 2:
		editor._change("female", sex)
		var base: Mesh = editor.base_meshes[sex]
		check(editor.models[sex].mesh == base, "standard ears keep the mesh")
		var started := Time.get_ticks_msec()
		editor._change("ears", 1)
		print("made in ", Time.get_ticks_msec() - started, " ms")
		check(editor.ear_length_row.visible, "length shown")
		var made: Array = editor.models[sex].mesh.surface_get_arrays(0)
		var points: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
		var grown: PackedFloat32Array = made[Mesh.ARRAY_CUSTOM1]
		var narrowest := 1.
		var highest := 0.
		var reach := {-1.: 0., 1.: 0.}
		for i in points.size():
			var growth := Vector3(grown[i*3], grown[i*3+1], grown[i*3+2])
			check(growth.is_finite(), "finite")
			if growth == Vector3.ZERO: continue
			narrowest = minf(narrowest, absf(points[i].x))
			highest = maxf(highest, absf(points[i].y - .76))
			reach[signf(points[i].x)] = maxf(reach[signf(points[i].x)], growth.length())
		print(points.size() - base.surface_get_array_len(0), " new vertices, moved from x ", narrowest, ", y within ", highest)
		check(narrowest > .11 and highest < .05, "only the ears move")
		check(reach[-1.] > .04 and absf(reach[-1.] - reach[1.]) < .004, "both sides alike %s" % reach)
		editor._change("ears", 0)
		check(editor.models[sex].mesh == base and not editor.ear_length_row.visible, "standard ears back")
	var data: Dictionary = editor.recipe()
	data.settings.ears = 1
	data.settings.ear_length = 1.4
	editor.apply_recipe(data)
	check(fields.ears.selected == 1 and fields.ear_length.value == 140., "recipe applied")
	var path := Store.path_for("mini", "耳テスト_" + str(Time.get_ticks_usec()))
	check(Store.save(path, "耳テスト", "mini", editor.recipe()) == OK, "save")
	var map := Node3D.new()
	root.add_child(map)
	var actor := Actor.spawn(map, path)
	check(actor.model.models[0].mesh == Ears.elf(actor.model.base_meshes[0], false), "placed with elf ears")
	check(is_equal_approx(actor.model.models[0].material_override.get_shader_parameter("ear_length"), 1.4), "length placed")
	# A character saved before the ears could be chosen.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	raw.recipe.settings.erase("ears")
	raw.recipe.settings.erase("ear_length")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	var old := Store.read(path)
	check(not old.is_empty() and old.recipe.settings.ears == 0 and old.recipe.settings.ear_length == 1., "old recipe")
	raw.recipe.settings.ears = 2
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	check(Store.read(path).is_empty(), "unknown ears refused")
	DirAccess.remove_absolute(path)
	if not failed: print("PASS mini ears")
	quit(1 if failed else 0)
