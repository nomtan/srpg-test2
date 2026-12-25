extends SceneTree

const Store := preload("res://scripts/character_edit/character_store.gd")
const Library := preload("res://scripts/character_edit/character_library.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")

func _initialize() -> void:
	run.call_deferred()

func find_library(node: Node) -> Node:
	if node is Library: return node
	for child in node.get_children():
		var found := find_library(child)
		if found: return found
	return null

func run() -> void:
	var map := Node3D.new()
	root.add_child(map)
	for kind in ["standard", "mini"]:
		var scene := "JRPGCharacterEdit2" if kind == "mini" else "JRPGCharacterEdit"
		var editor: Node = load("res://samples/" + scene + ".tscn").instantiate()
		root.add_child(editor)
		await process_frame
		var ui := find_library(editor)
		var title := "テスト_" + str(Time.get_ticks_usec())
		var path := Store.path_for(kind, title)
		assert(not FileAccess.file_exists(path))
		ui.title.text = title
		ui.request_save()
		assert(FileAccess.file_exists(path))
		if kind == "mini":
			editor.fields.cut.select(2)
			editor.fields.weapon.select(1)
			editor.fields.outfit.select(3)
			editor.fields.head_scale.value = 112
		else:
			editor.set_sex("female")
			editor._equip("weapon", "sword_only")
		var expected: Dictionary = editor.recipe()
		ui.request_save()
		assert(ui.confirm.visible)
		ui.confirm.hide()
		ui.confirm.confirmed.emit()
		if kind == "mini": editor.fields.head_scale.value = 88
		else: editor.set_sex("male")
		# Clicking a name in the list switches to that character.
		var listed := range(ui.entries.item_count).filter(func(i): return ui.entries.get_item_text(i) == title)
		assert(listed.size() == 1)
		ui.entries.item_selected.emit(listed[0])
		assert(JSON.stringify(editor.recipe()) == JSON.stringify(expected), ui.message.text)
		var project_path := Store.path_for(kind, title, true)
		assert(not FileAccess.file_exists(project_path))
		ui.destination.select(1)
		ui.request_save()
		assert(FileAccess.file_exists(project_path))
		# Deleting takes the selected character of the chosen destination only, and only once confirmed.
		var doomed := title + "_削除"
		var doomed_path := Store.path_for(kind, doomed, true)
		ui.title.text = doomed
		ui.request_save()
		assert(FileAccess.file_exists(doomed_path))
		assert(ui.selected_name() == doomed)
		ui.request_delete()
		assert(ui.confirm_delete.visible and FileAccess.file_exists(doomed_path))
		ui.confirm_delete.hide()
		ui.confirm_delete.confirmed.emit()
		assert(not FileAccess.file_exists(doomed_path), ui.message.text)
		assert(doomed not in Store.list_names(kind, true) and ui.message.text.begins_with("削除しました"))
		assert(FileAccess.file_exists(project_path) and FileAccess.file_exists(path))
		editor.queue_free()
		await process_frame
		var actor := Actor.spawn(map, path)
		assert(actor.display_name == title)
		assert(actor.play_animation("walk"))
		if kind == "mini":
			assert(actor.model.hairstyles.size() == 1 and actor.model.hairstyles[0].visible)
			assert(is_equal_approx(actor.model.head_scale, 1.12))
		else: assert(actor.model.body_id == expected.body)
		await process_frame
		var second: Node3D = load("res://scenes/characters/SavedCharacter.tscn").instantiate()
		second.recipe_path = project_path
		map.add_child(second)
		assert(second.model != actor.model and second.display_name == title)
		assert(second.play_animation("run"))
		await process_frame
		DirAccess.remove_absolute(project_path)
		DirAccess.remove_absolute(path)
		print("PASS ", kind)
	quit()
