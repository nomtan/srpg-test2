extends Node3D
## Character v2 Step 1: head-to-body ratio test (scenes/dev/character_v2_head_ratio_test.tscn).
## The base body with a swappable head (character_assembler_v2.gd). The ratio slider (4.5-7.5) sets the
## head scale through the sheet's formula; presets for dwarf 5 / human 6 / elf 7; idle / walk / run; male /
## female (body and face base); the heads (the face bases of assets/characters/v2/face, then the whole
## characters' heads of head/); the eyes of a face base: colour, open / closed, blink (once or every few
## seconds); front, side and battle-like cameras, and the face close up (front, oblique, side).
## tools/asset_gen/character_pipeline/capture_character_v2.gd drives the same API for the captures.

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const PRESETS := [["ドワーフ 5", 5.0], ["人間 6", 6.0], ["エルフ 7", 7.0]]
const CLIPS := ["idle", "walk", "run"]
const CAMERAS := ["front", "side", "battle", "face", "face_oblique", "face_side"]
const CAMERA_LABELS := {"front": "正面", "side": "側面", "battle": "戦闘", "face": "顔", "face_oblique": "顔斜め",
	"face_side": "顔横"}
## [id, label, body, face base]
const SEXES := [["male", "男性", "base_standard_male_001", "human_male_001"],
	["female", "女性", "base_standard_female_001", "human_female_001"]]
const BLINK_INTERVAL := 3.0
# The battle camera (scripts/camera/camera_controller.gd): orthographic, seen from a diagonal about 44
# degrees above the horizon, size 12 at its closest zoom.
const BATTLE_DIRECTION := Vector3(1.0, 1.366, 1.0)
const BATTLE_SIZE := 12.0

var character: Node3D
var camera: Camera3D
var camera_mode := "front"
var ratio_slider: HSlider
var scale_slider: HSlider
var info: Label
var head_option: OptionButton
var eye_picker: ColorPickerButton
var auto_blink: CheckBox
var sex := "male"
var _syncing := false
var _blink_wait := BLINK_INTERVAL


func _ready() -> void:
	_build_world()
	character = _make_character(SEXES[0][2], SEXES[0][3], 6.0)
	_build_ui()
	set_ratio(6.0)
	set_camera("front")


func _make_character(body: String, head: String, ratio: float) -> Node3D:
	var made: Node3D = Assembler.new()
	made.name = "CharacterV2"
	made.body_id = body
	made.head_id = head
	made.head_ratio = ratio
	# This scene blinks by its own checkbox (and its captures must not catch a blink).
	made.auto_blink = false
	if eye_picker != null: made.eye_color = eye_picker.color
	add_child(made)
	return made


func _process(delta: float) -> void:
	if auto_blink == null or not auto_blink.button_pressed: return
	_blink_wait -= delta
	if _blink_wait <= 0.0:
		_blink_wait = BLINK_INTERVAL * randf_range(0.7, 1.3)
		character.blink()


func _build_world() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.62, 0.66, 0.72)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.8, 0.8, 0.8)
	add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(6, 6)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.45, 0.5, 0.42)
	ground.material_override = material
	add_child(ground)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.make_current()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(300, 0)
	panel.add_child(box)
	info = Label.new()
	box.add_child(info)

	box.add_child(_label("頭身"))
	ratio_slider = HSlider.new()
	ratio_slider.min_value = 4.5
	ratio_slider.max_value = 7.5
	ratio_slider.step = 0.1
	ratio_slider.value_changed.connect(func(value: float) -> void: if not _syncing: set_ratio(value))
	box.add_child(ratio_slider)
	var presets := HBoxContainer.new()
	box.add_child(presets)
	for preset: Array in PRESETS:
		presets.add_child(_button(preset[0], set_ratio.bind(preset[1])))

	box.add_child(_label("頭の拡大率（直接）"))
	scale_slider = HSlider.new()
	scale_slider.min_value = 0.7
	scale_slider.max_value = 1.5
	scale_slider.step = 0.01
	scale_slider.value_changed.connect(func(value: float) -> void: if not _syncing: set_head_scale(value))
	box.add_child(scale_slider)

	box.add_child(_label("アニメーション"))
	var clips := HBoxContainer.new()
	box.add_child(clips)
	for clip: String in CLIPS:
		clips.add_child(_button(clip, play.bind(clip)))

	box.add_child(_label("性別"))
	var sexes := HBoxContainer.new()
	box.add_child(sexes)
	for entry: Array in SEXES:
		sexes.add_child(_button(entry[1], set_sex.bind(entry[0])))

	box.add_child(_label("頭（顔の土台 / 既存キャラの頭）"))
	head_option = OptionButton.new()
	for id: String in Assembler.available_heads():
		head_option.add_item(id)
	head_option.item_selected.connect(func(index: int) -> void: set_head(head_option.get_item_text(index)))
	box.add_child(head_option)

	box.add_child(_label("目（顔の土台のみ）"))
	var eye_row := HBoxContainer.new()
	box.add_child(eye_row)
	eye_picker = ColorPickerButton.new()
	eye_picker.color = character.eye_color
	eye_picker.custom_minimum_size = Vector2(48, 0)
	eye_picker.color_changed.connect(set_eye_color)
	eye_row.add_child(eye_picker)
	eye_row.add_child(_button("開", set_expression.bind("open")))
	eye_row.add_child(_button("閉", set_expression.bind("closed")))
	eye_row.add_child(_button("まばたき", func() -> void: character.blink()))
	auto_blink = CheckBox.new()
	auto_blink.text = "自動"
	eye_row.add_child(auto_blink)

	box.add_child(_label("カメラ"))
	var cameras := HFlowContainer.new()
	box.add_child(cameras)
	for mode: String in CAMERAS:
		cameras.add_child(_button(CAMERA_LABELS[mode], set_camera.bind(mode)))


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	return button


func set_ratio(value: float) -> void:
	character.set_head_ratio(value)
	_refresh()


func set_head_scale(value: float) -> void:
	character.set_head_scale(value)
	_refresh()


func play(clip: String) -> void:
	character.play_animation(clip)


func set_head(id: String) -> void:
	character.set_head(id)
	for index in head_option.item_count:
		if head_option.get_item_text(index) == id: head_option.select(index)
	_refresh()


## Swaps body and face base for the other sex, keeping the ratio, the clip and the eyes.
func set_sex(id: String) -> void:
	var entry: Array = []
	for candidate: Array in SEXES:
		if candidate[0] == id: entry = candidate
	if entry.is_empty() or (id == sex and character.body_id == entry[2]): return
	sex = id
	var ratio: float = character.current_ratio()
	var clip := "idle"
	if character.animation_player != null and character.animation_player.current_animation != "":
		clip = character.animation_player.current_animation
	var expression: String = character.eye_expression
	remove_child(character)
	character.queue_free()
	character = _make_character(entry[2], entry[3], ratio)
	character.set_eye_expression(expression)
	character.play_animation(clip)
	set_head(entry[3])


func set_eye_color(color: Color) -> void:
	character.set_eye_color(color)
	if eye_picker != null and eye_picker.color != color: eye_picker.color = color


func set_expression(expression: String) -> void:
	character.set_eye_expression(expression)
	_refresh()


func _refresh() -> void:
	_syncing = true
	ratio_slider.value = character.current_ratio()
	scale_slider.value = character.head_scale
	_syncing = false
	var height: float = character.standing_height()
	var eye_text := "目: %s / %s" % [character.eye_set(), character.eye_expression] if character.has_eyes() else "目: なし（既存キャラの頭）"
	info.text = "頭身 %.2f / 頭の拡大率 %.3f\n全身の高さ %.3f（素体比）= %.2f m\n頭: %s（skin: %s）\n%s" % [
		character.current_ratio(), character.head_scale, height, height * character.model_scale,
		character.head_id, character.bind_report.get(character.head_id, "-"), eye_text]
	if camera_mode != "battle": set_camera(camera_mode)


## front / side frame the whole body; battle is the game's camera angle and zoom. "neck" frames the
## seam close up (side: "neck_side").
func set_camera(mode: String) -> void:
	camera_mode = mode
	var height: float = character.standing_height() * character.model_scale
	var target := Vector3(0, height * 0.5, 0)
	match mode:
		"front":
			camera.size = height * 1.15
			camera.look_at_from_position(target + Vector3(0, 0, 6), target)
		"side":
			camera.size = height * 1.15
			camera.look_at_from_position(target + Vector3(6, 0, 0), target)
		"battle":
			camera.size = BATTLE_SIZE
			camera.look_at_from_position(target + BATTLE_DIRECTION.normalized() * 30.0, target)
		"neck", "neck_side":
			# Follows the head bone (at the chin, just above the seam) through the clips.
			var skeleton: Skeleton3D = character.skeleton
			var head := skeleton.find_bone(character.profile.get("head_scale_pivot_bone", "head"))
			var neck := skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
			neck.y -= 0.03
			camera.size = 0.45
			var offset := Vector3(0, 0.05, 6) if mode == "neck" else Vector3(6, 0.05, 0)
			camera.look_at_from_position(neck + offset, neck)
		"face", "face_oblique", "face_side":
			# Follows the head bone; frames the face (its size goes with the head scale).
			var skeleton: Skeleton3D = character.skeleton
			var head := skeleton.find_bone(character.profile.get("head_scale_pivot_bone", "head"))
			var chin := skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
			var size: float = character.head_height() * character.head_scale * character.model_scale * character.height_scale
			var face := chin + Vector3.UP * size * 0.55
			camera.size = size * 1.1
			# The character faces +Z.
			var direction := Vector3(0, 0, 1)
			if mode == "face_oblique": direction = Vector3(0.6, 0.05, 0.8)
			elif mode == "face_side": direction = Vector3(1, 0.02, 0)
			camera.look_at_from_position(face + character.global_transform.basis * direction.normalized() * 3.0, face)
