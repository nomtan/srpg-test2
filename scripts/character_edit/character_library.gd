extends VBoxContainer

const Store := preload("res://scripts/character_edit/character_store.gd")
var title := LineEdit.new()
var destination := OptionButton.new()
var entries := ItemList.new()
var active := "" # the save last written or loaded, marked in the list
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
	var heading := Label.new()
	heading.text = "保存済みキャラ（クリックで切り替え）"
	add_child(heading)
	entries.auto_height = true
	entries.allow_reselect = true # clicking the active character again goes back to its save
	entries.add_theme_constant_override("v_separation", 12)
	entries.item_selected.connect(func(_index): load_selected())
	add_child(entries)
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

func refresh() -> void:
	entries.clear()
	message.text = ""
	for item in Store.list_names(kind, destination.selected == 1):
		entries.add_item(item)
		if path_for(item) == active: entries.select(entries.item_count - 1)
	if entries.item_count == 0: entries.add_item("保存データなし", null, false)

## The name marked in the list, or "" for none.
func selected_name() -> String:
	var items := entries.get_selected_items()
	return "" if items.is_empty() else entries.get_item_text(items[0])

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
	active = path
	refresh()
	message.text = "保存しました " + path

func load_selected() -> void:
	if selected_name().is_empty():
		message.text = "一覧からキャラを選んでください"
		return
	var path := path_for(selected_name())
	var record := Store.read(path)
	if record.get("kind") != kind or not _compatible(capture.call(), record.recipe):
		message.text = "データを読み込めませんでした"
		return
	restore.call(record.recipe)
	active = path
	title.text = record.name
	message.text = "読み込みました " + title.text

func request_delete() -> void:
	delete_name = selected_name()
	if delete_name.is_empty():
		message.text = "一覧からキャラを選んでください"
		return
	confirm_delete.dialog_text = "%sの「%s」を削除しますか？\nファイルはごみ箱に移動します。" % [
		"ゲーム制作用" if destination.selected == 1 else "個人用", delete_name]
	confirm_delete.popup_centered()

## Only the file goes: the character on screen stays and can be saved again.
func delete_selected() -> void:
	var err := Store.delete(path_for(delete_name))
	refresh()
	message.text = "削除しました " + delete_name if err == OK else "削除失敗 " + error_string(err)

func _compatible(sample: Dictionary, data: Dictionary) -> bool:
	for key in sample:
		if not data.has(key): return false
		if sample[key] is Dictionary:
			if not data[key] is Dictionary or not _compatible(sample[key], data[key]): return false
		elif typeof(sample[key]) in [TYPE_INT, TYPE_FLOAT]:
			if typeof(data[key]) not in [TYPE_INT, TYPE_FLOAT]: return false
		elif typeof(sample[key]) != typeof(data[key]): return false
	return true
