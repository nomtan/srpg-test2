extends Node3D
## Character v2 Step 1: head-to-body ratio test (scenes/dev/character_v2_head_ratio_test.tscn).
## The base body with a swappable head (character_assembler_v2.gd). The ratio slider (4.5-7.5) sets the
## head scale through the sheet's formula; presets for dwarf 5 / human 6 / elf 7; idle / walk / run; the
## heads of assets/characters/v2/head; front, side and battle-like cameras.
## tools/asset_gen/character_pipeline/capture_character_v2.gd drives the same API for the captures.

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const PRESETS := [["ドワーフ 5", 5.0], ["人間 6", 6.0], ["エルフ 7", 7.0]]
const CLIPS := ["idle", "walk", "run"]
const CAMERAS := ["front", "side", "battle"]
const CAMERA_LABELS := {"front": "正面", "side": "側面", "battle": "戦闘カメラ"}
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
var _syncing := false


func _ready() -> void:
	_build_world()
	character = Assembler.new()
	character.name = "CharacterV2"
	character.head_ratio = 6.0
	add_child(character)
	_build_ui()
	set_ratio(6.0)
	set_camera("front")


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

	box.add_child(_label("頭"))
	head_option = OptionButton.new()
	for id: String in Assembler.available_heads():
		head_option.add_item(id)
	head_option.item_selected.connect(func(index: int) -> void: set_head(head_option.get_item_text(index)))
	box.add_child(head_option)

	box.add_child(_label("カメラ"))
	var cameras := HBoxContainer.new()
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


func _refresh() -> void:
	_syncing = true
	ratio_slider.value = character.current_ratio()
	scale_slider.value = character.head_scale
	_syncing = false
	var height: float = character.standing_height()
	info.text = "頭身 %.2f / 頭の拡大率 %.3f\n全身の高さ %.3f（素体比）= %.2f m\n頭: %s（skin: %s）" % [
		character.current_ratio(), character.head_scale, height, height * character.model_scale,
		character.head_id, character.bind_report.get(character.head_id, "-")]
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
