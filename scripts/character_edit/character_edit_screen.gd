extends Node3D
## Character edit screen (samples/JRPGCharacterEdit.tscn): the v2 male base body on a turntable, with
## UI to set the head-to-body ratio, height and body build (the body's shape keys slim / bulky / muscle).
## Character: scripts/character/v2/character_assembler_v2.gd (body + head on one skeleton).
## Drag on the view to turn the character, wheel to zoom. Recipes save to user://character_edit/.

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const RECIPE_PATH := "user://character_edit/recipe.json"

const RATIO_RANGE := Vector2(5.0, 7.5)
const HEIGHT_RANGE := Vector2(0.85, 1.15)
const SHAPES := [["slim", "細さ"], ["bulky", "太さ"], ["muscle", "筋肉"]]
const CLIPS := [["idle", "待機"], ["walk", "歩く"], ["run", "走る"]]
## name, head ratio, height scale, {shape: value}
const PRESETS := [
	["標準", 6.0, 1.0, {}],
	["細身", 6.5, 1.02, {"slim": 0.8}],
	["がっしり", 6.0, 1.0, {"bulky": 0.5, "muscle": 0.6}],
	["筋肉質", 6.2, 1.03, {"muscle": 1.0}],
	["太め", 5.8, 0.98, {"bulky": 0.9}],
	["ドワーフ風", 5.0, 0.86, {"bulky": 0.6, "muscle": 0.5}],
	["エルフ風", 7.0, 1.08, {"slim": 0.6}],
]
const DEFAULT := {"head_ratio": 6.0, "height_scale": 1.0, "shapes": {}}

var character: Node3D
var turntable: Node3D
var camera: Camera3D
var info: Label
var status: Label
var sliders := {}
var value_labels := {}
var yaw := deg_to_rad(-20.0)
var zoom := 1.0
var framing := "full"
var auto_turn := false
var _dragging := false
var _syncing := false


func _ready() -> void:
	_build_world()
	# The character placed in the scene (Turntable/Character, character_assembler_v2.gd); one is made
	# here only if the scene has none.
	turntable = get_node_or_null("Turntable") as Node3D
	if turntable == null:
		turntable = Node3D.new()
		turntable.name = "Turntable"
		add_child(turntable)
	character = turntable.get_node_or_null("Character") as Node3D
	if character == null:
		character = Assembler.new()
		character.name = "Character"
		turntable.add_child(character)
	_build_ui()
	apply_recipe(DEFAULT)


func _process(delta: float) -> void:
	if auto_turn: yaw += delta * 0.6
	turntable.rotation.y = yaw
	_update_camera()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT: _dragging = button.pressed
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed: zoom = clampf(zoom * 0.9, 0.35, 1.4)
		elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed: zoom = clampf(zoom / 0.9, 0.35, 1.4)
	elif event is InputEventMouseMotion and _dragging:
		yaw += (event as InputEventMouseMotion).relative.x * 0.01


# --- Recipe ---------------------------------------------------------------------------------------

func recipe() -> Dictionary:
	var shapes := {}
	for shape: Array in SHAPES: shapes[shape[0]] = snappedf(character.get_body_shape(shape[0]), 0.01)
	return {"profile": "standard", "body": character.body_id, "head": character.head_id,
		"head_ratio": snappedf(character.current_ratio(), 0.01), "height_scale": snappedf(character.height_scale, 0.001),
		"shapes": shapes}


func apply_recipe(data: Dictionary) -> void:
	character.set_head_ratio(clampf(float(data.get("head_ratio", 6.0)), RATIO_RANGE.x, RATIO_RANGE.y))
	character.set_height_scale(clampf(float(data.get("height_scale", 1.0)), HEIGHT_RANGE.x, HEIGHT_RANGE.y))
	var shapes: Dictionary = data.get("shapes", {})
	for shape: Array in SHAPES: character.set_body_shape(shape[0], clampf(float(shapes.get(shape[0], 0.0)), 0.0, 1.0))
	_refresh()


func set_value(key: String, value: float) -> void:
	match key:
		"head_ratio": character.set_head_ratio(value)
		"height_scale": character.set_height_scale(value)
		_: character.set_body_shape(key, value)
	_refresh()


func randomize_recipe() -> void:
	var shapes := {"slim": 0.0, "bulky": 0.0, "muscle": randf_range(0.0, 0.8)}
	# slim and bulky pull against each other: pick one.
	if randf() < 0.5: shapes.slim = randf_range(0.0, 0.8)
	else: shapes.bulky = randf_range(0.0, 0.8)
	apply_recipe({"head_ratio": snappedf(randf_range(5.5, 7.2), 0.1), "height_scale": snappedf(randf_range(0.92, 1.1), 0.01), "shapes": shapes})


func save_recipe() -> void:
	DirAccess.make_dir_recursive_absolute(RECIPE_PATH.get_base_dir())
	var file := FileAccess.open(RECIPE_PATH, FileAccess.WRITE)
	if file == null:
		status.text = "保存できませんでした"
		return
	file.store_string(JSON.stringify(recipe(), "  "))
	status.text = "保存しました: " + ProjectSettings.globalize_path(RECIPE_PATH)


func load_recipe() -> void:
	if not FileAccess.file_exists(RECIPE_PATH):
		status.text = "保存したレシピがありません"
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(RECIPE_PATH))
	if data is Dictionary:
		apply_recipe(data)
		status.text = "読み込みました"


func set_framing(mode: String) -> void:
	framing = mode
	zoom = 1.0


func face_front() -> void:
	yaw = 0.0


func play(clip: String) -> void:
	character.play_animation(clip)


# --- World ----------------------------------------------------------------------------------------

func _build_world() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.20, 0.22, 0.27)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55, 35, 0)
	light.shadow_enabled = true
	add_child(light)
	var pedestal := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.75
	cylinder.bottom_radius = 0.8
	cylinder.height = 0.08
	pedestal.mesh = cylinder
	pedestal.position.y = -0.04
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.36, 0.38, 0.44)
	material.roughness = 0.8
	pedestal.material_override = material
	add_child(pedestal)
	camera = Camera3D.new()
	camera.fov = 30.0
	add_child(camera)
	camera.make_current()


## Frames the whole body ("full") or the head and shoulders ("upper"), with the panel on the left.
func _update_camera() -> void:
	if character == null: return
	var height: float = character.standing_height_m()
	var target := Vector3(0, height * 0.52, 0)
	var distance := height * 2.3
	if framing == "upper":
		target = Vector3(0, height * 0.86, 0)
		distance = height * 0.9
	distance *= zoom
	# The UI panel covers the left of the screen: aim a little left of the character so it sits right of centre.
	var side := Vector3(-0.18 * distance * tan(deg_to_rad(camera.fov * 0.5)) * 2.0, 0, 0)
	camera.look_at_from_position(target + side + Vector3(0, distance * 0.08, distance), target + side)


# --- UI -------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	panel.offset_left = 12
	panel.offset_top = 12
	panel.offset_bottom = -12
	panel.custom_minimum_size = Vector2(360, 0)
	layer.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 10)
	scroll.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	margin.add_child(box)

	var title := Label.new()
	title.text = "キャラクターエディット"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	box.add_child(_note("素体: 人間・男性（standard）"))
	info = Label.new()
	info.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	box.add_child(info)

	box.add_child(_heading("プリセット"))
	var presets := GridContainer.new()
	presets.columns = 3
	box.add_child(presets)
	for preset: Array in PRESETS:
		var data := {"head_ratio": preset[1], "height_scale": preset[2], "shapes": preset[3]}
		presets.add_child(_button(preset[0], apply_recipe.bind(data)))

	box.add_child(_heading("体格"))
	_slider(box, "head_ratio", "頭身", RATIO_RANGE.x, RATIO_RANGE.y, 0.1)
	_slider(box, "height_scale", "身長", HEIGHT_RANGE.x, HEIGHT_RANGE.y, 0.01)
	for shape: Array in SHAPES:
		_slider(box, shape[0], shape[1], 0.0, 1.0, 0.01)

	box.add_child(_heading("アニメーション"))
	var clips := HBoxContainer.new()
	box.add_child(clips)
	for clip: Array in CLIPS: clips.add_child(_button(clip[1], play.bind(clip[0])))

	box.add_child(_heading("表示"))
	var view := HBoxContainer.new()
	box.add_child(view)
	view.add_child(_button("全身", set_framing.bind("full")))
	view.add_child(_button("上半身", set_framing.bind("upper")))
	view.add_child(_button("正面", face_front))
	var turn := CheckBox.new()
	turn.text = "回転"
	turn.toggled.connect(func(on: bool) -> void: auto_turn = on)
	view.add_child(turn)
	box.add_child(_note("ドラッグで回転、ホイールでズーム"))

	box.add_child(_heading("レシピ"))
	var actions := GridContainer.new()
	actions.columns = 2
	box.add_child(actions)
	actions.add_child(_button("ランダム", randomize_recipe))
	actions.add_child(_button("リセット", apply_recipe.bind(DEFAULT)))
	actions.add_child(_button("保存", save_recipe))
	actions.add_child(_button("読み込み", load_recipe))
	status = _note("")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(320, 0)
	box.add_child(status)


func _slider(parent: Control, key: String, text: String, low: float, high: float, step: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(56, 0)
	row.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(value: float) -> void: if not _syncing: set_value(key, value))
	row.add_child(slider)
	var value := Label.new()
	value.custom_minimum_size = Vector2(64, 0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	sliders[key] = slider
	value_labels[key] = value


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.55))
	return label


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.78))
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	return button


func _refresh() -> void:
	_syncing = true
	var values := {"head_ratio": character.current_ratio(), "height_scale": character.height_scale}
	for shape: Array in SHAPES: values[shape[0]] = character.get_body_shape(shape[0])
	for key: String in sliders:
		sliders[key].value = values[key]
	_syncing = false
	value_labels["head_ratio"].text = "%.1f 頭身" % values.head_ratio
	value_labels["height_scale"].text = "%.2f m" % character.standing_height_m()
	for shape: Array in SHAPES: value_labels[shape[0]].text = "%d%%" % roundi(values[shape[0]] * 100.0)
	info.text = "身長 %.2f m ／ %.1f 頭身 ／ 頭の拡大率 %.2f" % [character.standing_height_m(), character.current_ratio(), character.head_scale]
