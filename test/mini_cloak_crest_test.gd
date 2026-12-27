extends SceneTree
## godot --headless --path . --script res://test/mini_cloak_crest_test.gd

const Store := preload("res://scripts/character_edit/character_store.gd")
const Mini := preload("res://scripts/character_edit/mini_model.gd")

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	printerr("FAIL ", what)
	failed = true

func write(path: String, record: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()

func check_crest(model: Node, crest: int, what: String) -> void:
	var pieces: Array = model.cloak + model.shoulder_cloak
	check(not pieces.is_empty(), what + ": has a cloak")
	for piece: MeshInstance3D in pieces:
		check(piece.material_override.get_shader_parameter("cloak_crest") == Mini.CLOAK_CRESTS[crest], what)
	# The lion is raised on the mesh of cloak 0001 as well.
	for piece: MeshInstance3D in model.cloak:
		check((piece.mesh == Mini.Cloak.marked) == (crest == Mini.KINGDOM_CREST), "relief, " + what)

func run() -> void:
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	check(Mini.CLOAK_CRESTS.size() == Mini.OPTION_COUNTS.cloak_crest, "a texture for each crest")
	check(editor.fields.cloak_crest.item_count == Mini.CLOAK_CRESTS.size(), "a menu entry for each crest")
	check_crest(editor, Mini.KINGDOM_CREST, "first crest")
	var path := Store.path_for("mini", "紋章テスト_" + str(Time.get_ticks_usec()))
	for cloak in [1, 2]:
		for crest in Mini.CLOAK_CRESTS.size():
			var what := "cloak %d, crest %d" % [cloak, crest]
			var data: Dictionary = editor.recipe()
			data.settings.merge({"cloak": cloak, "cloak_crest": crest}, true)
			check(Store.save(path, "紋章テスト", "mini", data) == OK, "save " + what)
			var saved: Dictionary = Store.read(path).recipe
			editor.apply_recipe(saved)
			check(editor.fields.cloak_crest.selected == crest, "menu, " + what)
			check_crest(editor, crest, "editor, " + what)
			var model := Mini.new()
			root.add_child(model)
			model.build(saved)
			check_crest(model, crest, "in game, " + what)
			model.free()
	# The scarf has no crest to pick, and only a colour.
	var plain: Dictionary = editor.recipe()
	plain.settings.merge({"cloak": Mini.SCARF_CLOAK, "cloak_color": "2f8a4a"}, true)
	check(Store.save(path, "紋章テスト", "mini", plain) == OK, "save scarf")
	var scarfed: Dictionary = Store.read(path).recipe
	editor.apply_recipe(scarfed)
	check(editor.fields.cloak.selected == Mini.SCARF_CLOAK, "menu, scarf")
	check(not editor.fields.cloak_crest.get_parent().visible, "no crest for the scarf")
	check(editor.fields.cloak_color.get_parent().visible, "a colour for the scarf")
	var worn := Mini.new()
	root.add_child(worn)
	worn.build(scarfed)
	check(worn.scarf_cloak.size() == 1 and worn.scarf_cloak[0].visible and worn.cloak.is_empty(), "scarf in game")
	var box: AABB = worn.scarf_cloak[0].mesh.get_aabb()
	check(box.position.y > .15 and box.end.y < .72 and box.size.x < .42, "only the scarf is left of its source")
	worn.free()
	editor._change("cloak", 1)
	check(editor.fields.cloak_crest.get_parent().visible, "crest again for the cloak")
	# Characters saved before keep the lion.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	raw.recipe.settings.erase("cloak_crest")
	write(path, raw)
	check(int(Store.read(path).recipe.settings.cloak_crest) == Mini.KINGDOM_CREST, "old character keeps the lion")
	raw.recipe.settings.cloak_crest = Mini.CLOAK_CRESTS.size()
	write(path, raw)
	check(Store.read(path).is_empty(), "unknown crest is refused")
	DirAccess.remove_absolute(path)
	editor.queue_free()
	await process_frame
	print("FAILED" if failed else "OK")
	quit(int(failed))
