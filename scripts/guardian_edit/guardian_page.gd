extends Node3D
## ガーディアン, a category of the character edit (mini_editor.gd): which guardian goes with the character, where it keeps to it,
## its clips and its expressions. It stays with the character in every other category too. Which one, its place, eyes, size and
## height are saved with the character; clips and expressions are only tried on, like the character's.
const Guardians := preload("res://scripts/guardian_edit/guardians.gd")
const Expressions := preload("res://scripts/character/hades_expressions.gd")
const Saved := preload("res://scripts/character_edit/saved_character.gd")
const EXPRESSION_SECONDS := 1.6
## The edit shows a character smaller than the field does, and the guardian with it.
const METRE := 1. / Saved.FIELD_SCALE
## Following, it goes beside the character here, where it is seen: beside and behind, on foot and beside a horse.
const HEEL := Vector2(.62, -.05)
const HEEL_MOUNTED := Vector2(.98, -.10)

var screen: Node3D # the mini_editor.gd
var id := ""
var guardian: Node3D
var place := "follow"
var eyes := "open"
var size := 1.
var lift := 0.
var repeat := false
## Whether the camera looks at the guardian instead of the character.
var close := false
var wished := "" # the clip picked last, for the repeat
var tab := -1
var rows := VBoxContainer.new() # all that needs a guardian
var about: Label
var note: Label
var clip_buttons := {}
var expression_buttons := {}
var expression_tour := CheckButton.new()
var expression_time := 0.


## Fills the category just opened on the screen.
func build() -> void:
	tab = screen.pages.get_tab_count() - 1
	screen.pages.tab_changed.connect(func(_tab: int) -> void: if close: look_closely(false))
	var page: VBoxContainer = screen.column
	rows.add_theme_constant_override("separation", 8)
	rows.hide()
	screen._pick("ガーディアン", "guardian", Guardians.labels())
	page.add_child(rows)
	screen.column = rows
	about = _note(Guardians.LIST.hades.about)
	screen._pick("居場所", "guardian_place", Guardians.PLACES.values())
	screen._pick("目", "guardian_eyes", Guardians.eye_labels())
	screen._slider("大きさ", "guardian_size", 50, 200)
	screen._slider("乗る高さ", "guardian_lift", -15, 15, 0)
	var views := HBoxContainer.new()
	rows.add_child(views)
	_button(views, "ガーディアンをアップ", look_closely.bind(true))
	_button(views, "全身", look_closely.bind(false))
	_heading("動き・しぐさ")
	var grid := _grid()
	for entry: Array in Guardians.LIST.hades.clips:
		clip_buttons[entry[1]] = _button(grid, entry[0], play_clip.bind(entry[1]))
		clip_buttons[entry[1]].toggle_mode = true
	note = _note("")
	note.custom_minimum_size.y = 38
	var again := CheckButton.new()
	again.text = "くり返し再生"
	again.toggled.connect(func(on: bool) -> void: repeat = on)
	rows.add_child(again)
	_heading("表情")
	expression_tour.text = "順番に再生"
	expression_tour.toggled.connect(func(_on: bool) -> void: expression_time = 0.)
	rows.add_child(expression_tour)
	grid = _grid()
	var labels := {"": "通常"}.merged(Expressions.labels())
	for which: String in labels:
		var button := _button(grid, labels[which], func() -> void:
			expression_tour.button_pressed = false
			set_expression(which))
		button.toggle_mode = true
		button.set_pressed_no_signal(which == "")
		expression_buttons[which] = button
	screen.column = page


func _heading(title: String) -> void:
	rows.add_child(HSeparator.new())
	screen._label(rows, title, 15, screen.ACCENT)


func _note(text: String) -> Label:
	var label: Label = screen._label(rows, text, 13, Color("a9adba"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	rows.add_child(grid)
	return grid


func _button(parent: Control, caption: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_color_override("font_pressed_color", screen.ACCENT)
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


## A setting of the recipe, by the index in its menu or the value of its slider.
func change(key: String, value: Variant) -> void:
	match key:
		"guardian": _bring(Guardians.ids()[int(value)])
		"guardian_place":
			place = Guardians.PLACES.keys()[int(value)]
			if guardian: guardian.attach(screen, place)
			_show_note()
		"guardian_eyes":
			eyes = Guardians.EYES.keys()[int(value)]
			if guardian: guardian.set_eyes(eyes)
		"guardian_size":
			size = value
			if guardian: guardian.set_height(.52 * METRE * size)
		"guardian_lift":
			lift = value
			if guardian: guardian.seat_lift = lift * METRE
	screen._layout()


func _bring(which: String) -> void:
	if which == id: return
	id = which
	rows.visible = id != ""
	close = false
	if guardian:
		remove_child(guardian)
		guardian.queue_free()
		guardian = null
	if id == "": return
	about.text = Guardians.LIST[id].about
	guardian = load(Guardians.LIST[id].scene).instantiate()
	guardian.metre = METRE
	guardian.ground = screen.pivot
	add_child(guardian)
	guardian.set_height(.52 * METRE * size)
	guardian.seat_lift = lift * METRE
	guardian.clip_finished.connect(func(done: String) -> void: if repeat and done == wished: play_clip.call_deferred(done))
	guardian.attach(screen, place, true)
	guardian.set_eyes(eyes)
	set_expression("")
	_show_note()


func play_clip(which: String) -> void:
	if guardian == null: return
	wished = which
	guardian.play(which)
	_show_note()


func set_expression(which: String) -> void:
	if guardian == null or not guardian.set_expression(which): return
	for key: String in expression_buttons: expression_buttons[key].set_pressed_no_signal(key == which)


## The clip asked for, until it goes back to what its place wants.
func _show_note() -> void:
	if note == null: return
	var playing: String = guardian.clip if guardian and guardian.is_acting() else ""
	for key: String in clip_buttons: clip_buttons[key].set_pressed_no_signal(key == playing)
	note.text = {"follow": "歩く・走るに合わせて足取りを変え、止まると座る", "head": "髪型や頭装備の高さに合わせて頭に伏せる",
		"shoulder_r": "右肩に座り、体の動きについていく", "shoulder_l": "左肩に座り、体の動きについていく"}[place]
	if id == "": return
	for entry: Array in Guardians.LIST[id].clips:
		if entry[1] == playing: note.text = entry[2]


func look_closely(on: bool) -> void:
	close = on and guardian != null
	screen.zoom = 1.
	screen.pitch = -.08 if close else screen.PITCH
	screen.pivot.rotation.y = deg_to_rad(24.) if close else 0.
	screen._layout()


## Above the character's own height, what the guardian on its head needs of the picture.
func headroom() -> float:
	return .62 * guardian.height if guardian and place == "head" else 0.


func _process(delta: float) -> void:
	if guardian == null: return
	guardian.heel = HEEL_MOUNTED if screen.mounted else HEEL
	guardian.pace = screen.pace
	if expression_tour.button_pressed:
		expression_time += delta
		if expression_time >= EXPRESSION_SECONDS:
			expression_time = 0.
			var all := expression_buttons.keys()
			set_expression(all[(all.find(guardian.expression) + 1) % all.size()])
	_show_note()
	if close: screen._layout()
