extends SceneTree
## godot --headless --path . --script res://test/mini_headgear_test.gd

const Store := preload("res://scripts/character_edit/character_store.gd")
const Mini := preload("res://scripts/character_edit/mini_model.gd")

var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	printerr("FAIL ", what)
	failed = true

func shown(items: Array) -> Array:
	return items.filter(func(item: MeshInstance3D) -> bool: return item.visible)

func check_worn(model: Node, index: int, what: String) -> void:
	var worn := shown(model.headgears)
	check(worn.size() == (0 if index == 0 else 1), what + ": one piece at most")
	if worn.size() == 1: check(worn[0].get_meta("index") == index, what + ": the chosen one")
	var hood: bool = index > 0 and Mini.HEADGEAR.values()[index - 1] in Mini.HOODS
	check(shown(model.hairstyles).size() == (1 if index == 0 else 0), what + ": hair only without headgear")
	check(shown(model.beards).size() == (1 if index == 0 or hood else 0), what + ": beard unless in a helmet")
	for i in 2:
		var body: ShaderMaterial = model.models[i].material_override
		check(body.get_shader_parameter("head_cover") == (0 if index == 0 else 2 if hood else 1), what + ": cover")
	for body: MeshInstance3D in shown(model.models.slice(0, 2)):
		check(body.material_override.get_shader_parameter("elf_ears") == (index == 0), what + ": long ears only without headgear")

func write(path: String, record: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()

func run() -> void:
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	var menu: OptionButton = editor.fields.headgear
	check(menu.selected == 0 and menu.item_count == Mini.HEADGEAR.size() + 1, "menu starts at none")
	check(editor.headgears.size() == Mini.HEADGEAR.size(), "all models loaded")
	for row: Control in editor.gear_rows: check(not row.visible, "no colours without headgear")
	for item: MeshInstance3D in editor.headgears:
		var box := item.mesh.get_aabb()
		var low := .56 if Mini.HEADGEAR.values()[item.get_meta("index") - 1] in Mini.HOODS else .60
		check(box.position.y > low and box.end.y > .98 and box.end.y < 1.3 and box.size.x < .65, "only a head is left of its source %s" % box)
	var path := Store.path_for("mini", "頭装備テスト_" + str(Time.get_ticks_usec()))
	for index in menu.item_count:
		var data: Dictionary = editor.recipe()
		data.settings.merge({"headgear": index, "gear_base": "805040", "gear_trim": "c03030", "beard": Mini.PAINTED_BEARDS.size(), "ears": 1}, true)
		check(Store.save(path, "頭装備テスト", "mini", data) == OK, "save %d" % index)
		var saved: Dictionary = Store.read(path).recipe
		editor.apply_recipe(saved)
		check(menu.selected == index, "menu %d" % index)
		check_worn(editor, index, "editor %d" % index)
		for row: Control in editor.gear_rows: check(row.visible == (index > 0), "colours %d" % index)
		var model := Mini.new()
		root.add_child(model)
		model.build(saved)
		check(model.headgears.size() == mini(index, 1), "only the worn piece is loaded %d" % index)
		check_worn(model, index, "in game %d" % index)
		if index > 0:
			var dye: Vector3 = model.headgears[0].material_override.get_shader_parameter("gear_trim")
			check(dye.is_equal_approx(Vector3(0xc0, 0x30, 0x30) / 255.), "dyed %d" % index)
		model.free()
	# Another hair or beard picked meanwhile stays under the helmet, and is there once it is off.
	editor._change("headgear", 1)
	editor._change("cut", 3)
	check(shown(editor.hairstyles).is_empty(), "hair stays hidden")
	editor._change("headgear", 0)
	check(shown(editor.hairstyles).size() == 1 and shown(editor.hairstyles)[0].get_meta("index") == 3, "hair is back")
	# Characters saved before have none, and an unknown one is refused.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(raw.recipe.settings.headgear == Mini.HEADGEAR.values()[-1], "saved by id")
	for key in ["headgear", "gear_base", "gear_trim"]: raw.recipe.settings.erase(key)
	write(path, raw)
	var old := Store.read(path)
	check(not old.is_empty() and old.recipe.settings.headgear == 0 and old.recipe.settings.gear_base == Mini.GEAR_BASE, "old character")
	raw.recipe.settings.headgear = "9999"
	write(path, raw)
	check(Store.read(path).is_empty(), "unknown headgear is refused")
	DirAccess.remove_absolute(path)
	editor.queue_free()
	await process_frame
	print("FAILED" if failed else "OK")
	quit(int(failed))
