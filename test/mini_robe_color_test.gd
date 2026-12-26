extends SceneTree
## godot --headless --path . --script res://test/mini_robe_color_test.gd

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

func run() -> void:
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	for outfit in Mini.OPTION_COUNTS.outfit:
		editor._change("outfit", outfit)
		var robe: bool = outfit == Mini.SCHOLAR_ROBE
		for key in ["robe_hood", "robe_inner"]:
			check(editor.fields[key].get_parent().visible == robe, "%s row, outfit %d" % [key, outfit])
		check(editor.fields.suit_cloth.get_parent().visible != robe, "cloth row, outfit %d" % outfit)
	var data: Dictionary = editor.recipe()
	data.settings.merge({"outfit": Mini.SCHOLAR_ROBE, "robe_hood": "aa2030", "robe_inner": "208040"}, true)
	var path := Store.path_for("mini", "ローブ色テスト_" + str(Time.get_ticks_usec()))
	check(Store.save(path, "ローブ色テスト", "mini", data) == OK, "save")
	editor.apply_recipe(Store.read(path).recipe)
	check(editor.fields.robe_hood.color.to_html(false) == "aa2030", "hood loaded")
	check(editor.fields.robe_inner.color.to_html(false) == "208040", "inner loaded")
	check(editor.fields.robe_hood.get_parent().visible, "rows follow a loaded character")
	# Characters saved before keep the look they had.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	raw.recipe.settings.erase("robe_hood")
	raw.recipe.settings.erase("robe_inner")
	write(path, raw)
	check(Store.read(path).recipe.settings.robe_hood == Mini.SCHOLAR_HOOD, "undyed robe stays as painted")
	raw.recipe.settings.suit_cloth = "ff2020"
	write(path, raw)
	var old: Dictionary = Store.read(path).recipe.settings
	check(old.robe_hood == "ff2020" and old.robe_inner == "ff2020", "dyed robe keeps its colour")
	DirAccess.remove_absolute(path)
	editor.queue_free()
	await process_frame
	print("FAILED" if failed else "OK")
	quit(int(failed))
