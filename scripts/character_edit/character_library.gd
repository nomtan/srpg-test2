extends VBoxContainer

## A character was saved or deleted.
signal changed

const Store := preload("res://scripts/character_edit/character_store.gd")
var title := LineEdit.new()
var destination := OptionButton.new()
var entries := OptionButton.new()
var message := Label.new()
var confirm := ConfirmationDialog.new()
var confirm_delete := ConfirmationDialog.new()
var delete_name := ""
var kind: String
var capture: Callable
var restore: Callable

func setup(model: String, getter: Callable, setter: Callable) -> void:
	kind = model
	capture = getter
	restore = setter
	destination.add_item("個人用（user://）")
	if OS.has_feature("editor"): destination.add_item("ゲーム制作用（res://）")
	add_child(destination)
	destination.item_selected.connect(func(_index): refresh())
	title.placeholder_text = "キャラクター名"
	title.max_length = 48
	add_child(title)
	var save_button := Button.new()
	save_button.text = "名前を付けて保存"
	save_button.pressed.connect(request_save)
	add_child(save_button)
	entries.fit_to_longest_item = false
	add_child(entries)
	var open := Button.new()
	open.text = "選択したキャラを読み込む"
	open.pressed.connect(load_selected)
	add_child(open)
	var delete_button := Button.new()
	delete_button.text = "選択したキャラを削除"
	delete_button.pressed.connect(request_delete)
	add_child(delete_button)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(message)
	add_child(confirm)
	confirm.title = "上書き保存"
	confirm.confirmed.connect(write)
	add_child(confirm_delete)
	confirm_delete.title = "キャラの削除"
	confirm_delete.ok_button_text = "削除"
	confirm_delete.confirmed.connect(delete_selected)
	refresh()

func refresh(selected := "") -> void:
	entries.clear()
	message.text = ""
	for item in Store.list_names(kind, destination.selected == 1):
		entries.add_item(item)
		if item == selected: entries.select(entries.item_count - 1)
	if entries.item_count == 0: entries.text = "保存データなし"

func path_for(value: String) -> String:
	return Store.path_for(kind, value, destination.selected == 1)

func request_save() -> void:
	title.text = title.text.strip_edges()
	var path := path_for(title.text)
	if path.is_empty():
		message.text = "ファイル名に使える名前を入力してください"
	elif FileAccess.file_exists(path):
		confirm.dialog_text = "「%s」を上書きしますか？" % title.text
		confirm.popup_centered()
	else:
		write()

func write() -> void:
	var path := path_for(title.text)
	var err := Store.save(path, title.text, kind, capture.call())
	if err != OK:
		message.text = "保存失敗 " + error_string(err)
		return
	refresh(title.text)
	message.text = "保存しました " + path
	changed.emit()

func load_selected() -> void:
	if entries.selected < 0:
		message.text = "保存データがありません"
		return
	var record := Store.read(path_for(entries.get_item_text(entries.selected)))
	if record.get("kind") != kind or not _compatible(capture.call(), record.recipe):
		message.text = "データを読み込めませんでした"
		return
	restore.call(record.recipe)
	title.text = record.name
	message.text = "読み込みました " + title.text

func request_delete() -> void:
	if entries.selected < 0:
		message.text = "保存データがありません"
		return
	delete_name = entries.get_item_text(entries.selected)
	confirm_delete.dialog_text = "%sの「%s」を削除しますか？\nファイルはごみ箱に移動します。" % [
		"ゲーム制作用" if destination.selected == 1 else "個人用", delete_name]
	confirm_delete.popup_centered()

## Only the file goes: the character on screen stays and can be saved again.
func delete_selected() -> void:
	var err := Store.delete(path_for(delete_name))
	refresh()
	message.text = "削除しました " + delete_name if err == OK else "削除失敗 " + error_string(err)
	if err == OK: changed.emit()

func _compatible(sample: Dictionary, data: Dictionary) -> bool:
	for key in sample:
		if not data.has(key): return false
		if sample[key] is Dictionary:
			if not data[key] is Dictionary or not _compatible(sample[key], data[key]): return false
		elif typeof(sample[key]) in [TYPE_INT, TYPE_FLOAT]:
			if typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT]: return false
		elif typeof(sample[key]) != typeof(data[key]): return false
	return true
