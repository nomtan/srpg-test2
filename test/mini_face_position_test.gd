extends SceneTree
## godot --headless --path . --script res://test/mini_face_position_test.gd

const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const PLACES := {"eye_gap": 88., "eye_height": 78., "brow_gap": 112., "brow_height": 30.}
const KINDS := ["shape", "eye_type", "brow_type", "closed_eye"]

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
	var face: ShaderMaterial = editor.models[1].material_override
	for key: String in PLACES:
		check(face.get_shader_parameter(key) == 1., key + " starts in place")
		editor.fields[key].value = PLACES[key]
		check(is_equal_approx(face.get_shader_parameter(key), PLACES[key] * .01), key + " moves")
	for key: String in KINDS:
		check(editor.fields[key].item_count == editor.OPTION_COUNTS[key], key + " menu matches its count")
		editor.fields[key].select(editor.OPTION_COUNTS[key] - 1)
		editor._change(key, editor.OPTION_COUNTS[key] - 1)
	var path := Store.path_for("mini", "目眉テスト_" + str(Time.get_ticks_usec()))
	check(Store.save(path, "目眉テスト", "mini", editor.recipe()) == OK, "save")
	for key: String in PLACES: editor.fields[key].value = 100.
	editor.apply_recipe(Store.read(path).recipe)
	var map := Node3D.new()
	root.add_child(map)
	var actor := Actor.spawn(map, path)
	for key: String in KINDS:
		check(actor.model.models[1].material_override.get_shader_parameter(key) == editor.OPTION_COUNTS[key] - 1, key + " placed")
	for key: String in PLACES:
		check(editor.fields[key].value == PLACES[key], key + " loaded")
		check(is_equal_approx(actor.model.models[1].material_override.get_shader_parameter(key), PLACES[key] * .01), key + " placed")
	# A character saved before these could be chosen keeps its face.
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for key: String in PLACES: raw.recipe.settings.erase(key)
	raw.recipe.settings.erase("closed_eye")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	var old := Store.read(path)
	check(not old.is_empty(), "old recipe")
	if not old.is_empty(): editor.apply_recipe(old.recipe)
	for key: String in PLACES: check(editor.fields[key].value == 100., "old recipe " + key)
	check(editor.fields.closed_eye.selected == 0 and face.get_shader_parameter("closed_eye") == 0, "old recipe closed_eye")
	DirAccess.remove_absolute(path)
	if not failed: print("PASS mini face position")
	quit(1 if failed else 0)
