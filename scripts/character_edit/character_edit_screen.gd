extends Node3D
## Character edit screen (samples/JRPGCharacterEdit.tscn): a v2 base body (male or female) on a
## turntable, with UI to choose the sex and set the head-to-body ratio, height, body build (the body's
## shape keys slim / bulky / muscle), neck thickness (shape key neck_thin on body and head), skin tone
## (character_toon.gdshader's skin recolor) and the face: the eye type, the eye size and the eyebrows' thickness, picked from the patterns of
## assets/characters/v2/face_patterns.json (the buttons are built from that file), and the eyes'
## and eyebrows' colours, any colour from a colour picker (the file's colours are its presets; the eyebrows only on a face base
## that draws them, the 002 faces), the lashes' length (0 none .. 1 long; the
## face's own length until set, none on the male) and the contour (the face base's shape
## keys face_length / face_width / jaw_angle, -1..1) and the ears (human / pointed: the shape key ear_pointed), and the
## hairstyle (assets/characters/v2/hair/<id>, unisex; the buttons are built from the folders) and its colour (presets
## and a picker; the hair recolor of character_toon.gdshader, kept across hairstyles) and its fit by hand (up / down,
## front / back, size, width: Assembler.set_hair_adjust; a new hairstyle starts at 0). Two panels: the body on the left, the face and the view on the right.
## Character: scripts/character/v2/character_assembler_v2.gd (body + head on one skeleton).
## Drag on the view to turn the character, wheel to zoom. Recipes save to user://character_edit/.

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const PreviewCharacter := preload("res://scripts/character_edit/preview_character.gd")
const RECIPE_PATH := "user://character_edit/recipe.json"

const RATIO_RANGE := Vector2(5.0, 7.5)
const HEIGHT_RANGE := Vector2(0.85, 1.15)
const SHAPES := [["slim", "細さ"], ["bulky", "太さ"], ["muscle", "筋肉"]]
const CLIPS := [["idle", "待機"], ["walk", "歩く"], ["run", "走る"]]
## id, label (the body and head of each base set: BASES)
const SEXES := [
	["male", "男性"],
	["female", "女性"],
]
## The base sets (assets/characters/v2): id, label, profile. A set's body is base_standard_<sex>_<id> and
## its head human_<sex>_<id>; the two sexes of one set share the profile's neck (001 also the skeleton).
const BASES := [
	["001", "001", "standard"],
]
const DEFAULT_BASE := "001"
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
## name, colour ("" = the texture's own skin)
const SKIN_TONES := [
	["標準", ""],
	["色白", "#fbe6d6"],
	["明るめ", "#f2cfae"],
	["小麦", "#d9a77c"],
	["褐色", "#a8714a"],
	["濃褐色", "#6e4430"],
	["灰白", "#c9cdd6"],
	["青", "#7f9fd4"],
	["緑", "#8fb37c"],
]
## name, colour ("" = the hair texture's own); the first six are natural tones (randomize picks from them)
const HAIR_COLORS := [
	["標準", ""],
	["黒", "#202024"],
	["焦げ茶", "#3b2418"],
	["茶", "#7a4a2e"],
	["金", "#e6bf68"],
	["銀", "#c9ced8"],
	["赤", "#b3302a"],
	["青", "#3a5cb0"],
	["緑", "#3e7f4c"],
	["紫", "#6a3f9a"],
	["桃", "#e897b8"],
	["白", "#f2f0ec"],
]
const DEFAULT := {"head_ratio": 6.0, "height_scale": 1.0, "neck_length": 0.0, "shapes": {}, "skin_color": "", "hair": DEFAULT_HAIR, "hair_color": "", "hair_gradient": []}
## The hair a new recipe starts with ("" none; a missing part falls back to none).
const DEFAULT_HAIR := "hair_001"
const HAIR_LABELS := {
	"hair_001": "束感ショート", "hair_002": "センター分け", "hair_003": "ベリーショート",
	"hair_004": "流し前髪", "hair_006": "アップバング", "hair_007": "ウェーブ",
	"hair_008": "マッシュ", "hair_009": "ボブ", "hair_010": "ポニーテール",
	"hair_011": "ストレートロング", "hair_012": "編み込みシニヨン", "hair_013": "三つ編み",
}
## The face pattern kinds shown, in order: kind, heading, columns.
## kind, label, button columns
const FACE_KINDS := [["eye_type", "目の種類", 3], ["eye_size", "目の大きさ", 5], ["eye_color", "目の色", 3],
	["brow_thickness", "眉の太さ", 5], ["brow_color", "眉の色", 3]]
## The kinds that draw the eyebrows (only on a face base with them: Assembler.has_brows).
const BROW_KINDS := ["brow_thickness", "brow_color"]
## The contour sliders (-1..1; Assembler.FACE_SHAPE_PARAMS): key, label.
const FACE_SHAPES := [["face_length", "縦幅"], ["face_width", "横幅"], ["jaw_angle", "顎の角度"]]
## The hair fit sliders (-1..1; Assembler.HAIR_ADJUST_PARAMS): key, label.
const HAIR_ADJUSTS := [["hair_height", "上下"], ["hair_depth", "前後"], ["hair_size", "大きさ"], ["hair_width", "横幅"]]
## The ear types (Assembler.EAR_TYPES): id, label.
const EAR_TYPES := [["human", "人間"], ["pointed", "尖り耳（エルフ・悪魔）"]]

var character: Node3D
var turntable: Node3D
var camera: Camera3D
var info: Label
var status: Label
var sliders := {}
var value_labels := {}
var skin_picker: ColorPickerButton
var skin_label: Label
var hair_picker: ColorPickerButton
var hair_color_label: Label
## The hair colour buttons (disabled without a hair).
var hair_swatches: Array[Button] = []
## The hair gradient: its on/off toggle and the colour pickers at 0 / 25 / 50 / 75 / 100 % (root to tip).
var hair_gradient_toggle: CheckButton
var hair_gradient_pickers: Array[ColorPickerButton] = []
var hair_gradient_rows: Array[Control] = []
var base_label: Label
var sex_buttons := {}
## kind -> {pattern id -> Button} (the pattern kinds; the colour kinds have pickers)
var face_buttons := {}
## ear type id -> Button
var ear_buttons := {}
var ear_note: Label
## hair id ("" none) -> Button
var hair_buttons := {}
## colour kind (eye_color) -> ColorPickerButton / its "#rrggbb" label
var eye_pickers := {}
var eye_color_labels := {}
var brow_controls: Array[Control] = []
var face_note: Label
var contour_note: Label
var closed_button: Button
var blink_check: CheckBox
var auto_blink := true
var sex := "male"
var base := DEFAULT_BASE
var base_buttons := {}
var current_clip := "idle"
var yaw := deg_to_rad(-20.0)
var zoom := 1.0
var framing := "full"
var auto_turn := false
var turn_button: CheckBox
var framing_buttons := {}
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
		character = _make_character(SEXES[0][0], base)
		turntable.add_child(character)
	for entry: Array in SEXES:
		for base_entry: Array in BASES:
			if body_id(entry[0], base_entry[0]) == character.body_id:
				sex = entry[0]
				base = base_entry[0]
	character.auto_blink = auto_blink
	_build_ui()
	apply_recipe(default_recipe())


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
		var motion := event as InputEventMouseMotion
		_dragging = (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if _dragging: yaw += motion.relative.x * 0.01


# --- Recipe ---------------------------------------------------------------------------------------

func recipe() -> Dictionary:
	var shapes := {}
	for shape: Array in SHAPES: shapes[shape[0]] = snappedf(character.get_body_shape(shape[0]), 0.01)
	var face := {}
	for kind: Array in FACE_KINDS: face[kind[0]] = character.get_face_pattern(kind[0])
	var contour := {}
	for shape: Array in FACE_SHAPES: contour[shape[0]] = snappedf(character.get_face_shape(shape[0]), 0.01)
	face["contour"] = contour
	face["ear_type"] = character.ear_type
	# -1: the face's own length (not set), so a recipe follows the face it is put on.
	face["lash_length"] = snappedf(character.lash_length, 0.01) if character.lash_length >= 0.0 else -1.0
	return {"profile": str(_base_entry(base)[2]), "base": base, "sex": sex, "body": character.body_id, "head": character.head_id,
		"head_ratio": snappedf(character.current_ratio(), 0.01), "height_scale": snappedf(character.height_scale, 0.001),
		"shapes": shapes, "neck_thin": snappedf(character.neck_thin, 0.01), "neck_length": snappedf(character.neck_length, 0.01), "skin_color": skin_color_text(), "face": face,
		"hair": character.hair_id, "hair_color": hair_color_text(), "hair_gradient": hair_gradient_text(),
		"hair_adjust": hair_adjust()}


## The hair fit by hand: {param: -1..1} (Assembler.HAIR_ADJUST_PARAMS).
func hair_adjust() -> Dictionary:
	var adjust := {}
	for entry: Array in HAIR_ADJUSTS: adjust[entry[0]] = snappedf(character.get_hair_adjust(entry[0]), 0.01)
	return adjust


## DEFAULT with the face patterns' defaults (face_patterns.json "defaults").
func default_recipe() -> Dictionary:
	var data := DEFAULT.duplicate(true)
	data["face"] = default_face()
	return data


func default_face() -> Dictionary:
	var face := {}
	var defaults: Dictionary = Assembler.load_face_patterns().get("defaults", {})
	for kind: Array in FACE_KINDS: face[kind[0]] = str(defaults.get(kind[0], ""))
	var contour := {}
	for shape: Array in FACE_SHAPES: contour[shape[0]] = 0.0
	face["contour"] = contour
	face["ear_type"] = "human"
	face["lash_length"] = -1.0  # the face's own
	return face


## Back to the defaults; the sex stays, the neck goes back to the body's own.
func reset_recipe() -> void:
	character.set_neck_thin(character.default_neck_thin())
	apply_recipe(default_recipe())


## The hair colour as "#rrggbb", or "" for the hair texture's own.
func hair_color_text() -> String:
	return "#" + character.hair_color.to_html(false) if character.has_hair_color() else ""


## The hair gradient as "#rrggbb" root to tip, or [] when off.
func hair_gradient_text() -> Array:
	var out := []
	for color in character.hair_gradient: out.append("#" + color.to_html(false))
	return out


## The skin tone as "#rrggbb", or "" for the texture's own skin.
func skin_color_text() -> String:
	return "#" + character.skin_color.to_html(false) if character.has_skin_color() else ""


func apply_recipe(data: Dictionary) -> void:
	if data.has("sex") or data.has("base"): _swap_body(str(data.get("sex", sex)), str(data.get("base", base)))
	character.set_neck_length(float(data.get("neck_length", 0.0)))
	character.set_head_ratio(clampf(float(data.get("head_ratio", 6.0)), RATIO_RANGE.x, RATIO_RANGE.y))
	character.set_height_scale(clampf(float(data.get("height_scale", 1.0)), HEIGHT_RANGE.x, HEIGHT_RANGE.y))
	var shapes: Dictionary = data.get("shapes", {})
	for shape: Array in SHAPES: character.set_body_shape(shape[0], clampf(float(shapes.get(shape[0], 0.0)), 0.0, 1.0))
	if data.has("neck_thin"): character.set_neck_thin(float(data.neck_thin))
	if data.has("skin_color"): _set_skin(str(data.skin_color))
	if data.has("hair"): _set_hair(str(data.hair))
	if data.has("hair_color"): _set_hair_color(str(data.hair_color))
	# A recipe that sets the colour without a gradient (an old one, randomize, reset): the gradient off.
	if data.has("hair_color") or data.has("hair_gradient"):
		_set_hair_gradient(data.get("hair_gradient", []) if data.get("hair_gradient") is Array else [])
	# A recipe with a hair and no fit (an old one, randomize, reset): the hair as fitted.
	if data.has("hair") or data.has("hair_adjust"):
		var adjust: Dictionary = data.get("hair_adjust", {}) if data.get("hair_adjust") is Dictionary else {}
		for entry: Array in HAIR_ADJUSTS: character.set_hair_adjust(entry[0], clampf(float(adjust.get(entry[0], 0.0)), -1.0, 1.0))
	# The face only when the data has one (the build presets leave it as it is).
	if data.get("face") is Dictionary:
		for kind: Array in FACE_KINDS:
			if data.face.has(kind[0]): character.set_face_pattern(kind[0], str(data.face[kind[0]]))
		if data.face.get("contour") is Dictionary:
			for shape: Array in FACE_SHAPES:
				character.set_face_shape(shape[0], clampf(float(data.face.contour.get(shape[0], 0.0)), -1.0, 1.0))
		if data.face.has("ear_type"): character.set_ear_type(str(data.face.ear_type))
		# Below 0 (the defaults): the face's own length. None given (an old recipe): kept.
		if data.face.has("lash_length"): character.set_lash_length(float(data.face.lash_length))
	_refresh()


## Switches to the male or female base body (and its head), keeping the build, skin tone and clip.
func set_sex(id: String) -> void:
	if id == sex:
		_refresh()
		return
	var kept := recipe()
	kept.erase("sex")
	kept.erase("neck_thin")  # the new body's own neck
	kept.face.erase("lash_length")  # the new face's own lashes
	_swap_body(id, base)
	apply_recipe(kept)


## Switches to another base set (BASES), keeping the sex, build, face settings, skin tone and clip.
func set_base(id: String) -> void:
	if id == base or _base_entry(id).is_empty():
		_refresh()
		return
	var kept := recipe()
	kept.erase("base")
	kept.erase("neck_thin")  # the new body's own neck
	kept.face.erase("lash_length")  # the new face's own lashes
	_swap_body(sex, id)
	apply_recipe(kept)


static func body_id(sex_id: String, base_id: String) -> String:
	return "base_standard_%s_%s" % [sex_id, base_id]


static func head_id(sex_id: String, base_id: String) -> String:
	return "human_%s_%s" % [sex_id, base_id]


## Replaces the character with the body and head of sex `id` ("male" / "female") in base set `base_id`.
## The recipe's values are not carried over here (apply_recipe sets them).
func _swap_body(id: String, base_id: String) -> void:
	if _sex_entry(id).is_empty() or _base_entry(base_id).is_empty(): return
	if character.body_id == body_id(id, base_id): return
	var old := character
	character = _make_character(id, base_id)
	turntable.remove_child(old)
	old.queue_free()
	turntable.add_child(character)
	sex = id
	base = base_id
	character.play_animation(current_clip)


func _base_entry(id: String) -> Array:
	for entry: Array in BASES:
		if entry[0] == id: return entry
	push_error("unknown base: " + id)
	return []


func _sex_entry(id: String) -> Array:
	for entry: Array in SEXES:
		if entry[0] == id: return entry
	push_error("unknown sex: " + id)
	return []


func _make_character(sex_id: String, base_id: String) -> Node3D:
	var made: Node3D = PreviewCharacter.new()
	made.name = "Character"
	made.body_id = body_id(sex_id, base_id)
	made.head_id = head_id(sex_id, base_id)
	made.character_id = "v2_" + made.body_id
	made.display_name = "素体（人間・%s）" % _sex_entry(sex_id)[1]
	made.head_ratio = 6.0
	made.auto_blink = auto_blink
	return made


## Picks a face pattern (face_patterns.json) for the character.
func set_face_pattern(kind: String, id: String) -> void:
	character.set_face_pattern(kind, id)
	_refresh()


## Picks the ear type (EAR_TYPES).
func set_ear_type(id: String) -> void:
	character.set_ear_type(id)
	_refresh()


## Picks the hairstyle ("" none); its fit by hand starts at 0 (each hair is fitted on its own).
func set_hair(id: String) -> void:
	_set_hair(id)
	for entry: Array in HAIR_ADJUSTS: character.set_hair_adjust(entry[0], 0.0)
	_refresh()


func _set_hair(id: String) -> void:
	character.set_hair(id if id in Assembler.available_hairs() else "")


## "" (or anything that is not a colour) goes back to the hair texture's own colour.
func set_hair_tone(html: String) -> void:
	_set_hair_color(html)
	character.set_hair_gradient(PackedColorArray())  # a single colour: the gradient off
	_refresh()


## Turns the hair gradient on (every stop starting at the current colour) or off.
func set_hair_gradient_on(on: bool) -> void:
	if on:
		var start: Color = character.hair_color if character.has_hair_color() else character.hair_reference()
		var colors := PackedColorArray()
		for stop in Assembler.HAIR_GRADIENT_STOPS: colors.append(start)
		character.set_hair_gradient(colors)
	else:
		character.set_hair_gradient(PackedColorArray())
	_refresh()


## One stop of the hair gradient (0 root .. 4 tip).
func set_hair_gradient_stop(stop: int, color: Color) -> void:
	if not character.has_hair_gradient(): return
	var colors: PackedColorArray = character.hair_gradient.duplicate()
	colors[stop] = color
	character.set_hair_gradient(colors)
	_refresh()


## ["#rrggbb" x 5] root to tip; anything else turns the gradient off.
func _set_hair_gradient(htmls: Array) -> void:
	var colors := PackedColorArray()
	for html: Variant in htmls:
		if Color.html_is_valid(str(html)): colors.append(Color.html(str(html)))
	character.set_hair_gradient(colors)


func _set_hair_color(html: String) -> void:
	character.set_hair_color(Color.html(html) if html != "" and Color.html_is_valid(html) else Color(0, 0, 0, 0))


## The hair back to its fitted placement.
func reset_hair_adjust() -> void:
	for entry: Array in HAIR_ADJUSTS: character.set_hair_adjust(entry[0], 0.0)
	_refresh()


## Opens or closes the eyes (to see the layout keep with the closed texture).
func set_eyes_closed(closed: bool) -> void:
	character.set_eye_expression("closed" if closed else "open")
	_refresh()


func set_auto_blink(on: bool) -> void:
	auto_blink = on
	character.auto_blink = on


## "" (or anything that is not a colour) goes back to the texture's own skin.
func set_skin_tone(html: String) -> void:
	_set_skin(html)
	_refresh()


func _set_skin(html: String) -> void:
	character.set_skin_color(Color.html(html) if html != "" and Color.html_is_valid(html) else Color(0, 0, 0, 0))


func set_value(key: String, value: float) -> void:
	match key:
		"head_ratio": character.set_head_ratio(value)
		"height_scale": character.set_height_scale(value)
		"neck_thin": character.set_neck_thin(value)
		"neck_length": character.set_neck_length(value)
		"lash_length": character.set_lash_length(value)
		_:
			if key in Assembler.FACE_SHAPE_PARAMS: character.set_face_shape(key, value)
			elif Assembler.HAIR_ADJUST_PARAMS.has(key): character.set_hair_adjust(key, value)
			else: character.set_body_shape(key, value)
	_refresh()


func randomize_recipe() -> void:
	var shapes := {"slim": 0.0, "bulky": 0.0, "muscle": randf_range(0.0, 0.8)}
	# slim and bulky pull against each other: pick one.
	if randf() < 0.5: shapes.slim = randf_range(0.0, 0.8)
	else: shapes.bulky = randf_range(0.0, 0.8)
	# Natural tones only (the first six).
	var skin: String = SKIN_TONES[randi_range(0, 5)][1]
	var face := {}
	for kind: Array in FACE_KINDS:
		var entries: Array = Assembler.face_pattern_list(kind[0])
		if not entries.is_empty(): face[kind[0]] = str(entries.pick_random().id)
	var contour := {}
	for shape: Array in FACE_SHAPES: contour[shape[0]] = snappedf(randf_range(-0.6, 0.6), 0.01)
	face["contour"] = contour
	face["lash_length"] = snappedf(randf(), 0.01)
	face["ear_type"] = "pointed" if randf() < 0.3 else "human"
	var hairs := Assembler.available_hairs()
	var hair: String = hairs[randi() % hairs.size()] if not hairs.is_empty() else ""
	var hair_color: String = HAIR_COLORS[randi_range(0, 5)][1]
	apply_recipe({"hair": hair, "hair_color": hair_color, "head_ratio": snappedf(randf_range(5.5, 7.2), 0.1), "height_scale": snappedf(randf_range(0.92, 1.1), 0.01), "shapes": shapes, "skin_color": skin, "face": face})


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
		# A recipe saved before the face patterns: the face's defaults.
		if not data.get("face") is Dictionary: data["face"] = default_face()
		apply_recipe(data)
		status.text = "読み込みました"


func set_framing(mode: String) -> void:
	framing = mode
	zoom = 1.0
	for id: String in framing_buttons:
		framing_buttons[id].set_pressed_no_signal(id == mode)


func face_front() -> void:
	_set_angle(0)


func _set_angle(degrees: float) -> void:
	yaw = deg_to_rad(degrees)
	auto_turn = false
	if turn_button != null: turn_button.set_pressed_no_signal(false)


func play(id: String) -> void:
	current_clip = id
	character.play_animation(id)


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
	light.shadow_opacity = 0.55
	add_child(light)
	var pedestal := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.75
	cylinder.bottom_radius = 0.8
	cylinder.height = 0.08
	pedestal.mesh = cylinder
	pedestal.position.y = -0.04
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.27, 0.32)
	material.roughness = 0.8
	pedestal.material_override = material
	add_child(pedestal)
	camera = Camera3D.new()
	camera.fov = 24.0
	add_child(camera)
	camera.make_current()


## Frames the whole body ("full") or the head and shoulders ("upper") or the eyes ("face"), in the middle of the screen.
func _update_camera() -> void:
	if character == null: return
	var height: float = character.standing_height_m()
	var head: float = height / character.current_ratio()
	var target := Vector3(0, height * 0.52, 0)
	var span := height * 1.24
	if framing == "upper":
		target.y = height * 0.82
		span = height * 0.57
	elif framing == "face":
		target.y = height - head * 0.31
		span = head * 1.92
	var distance := span * zoom / (2.0 * tan(deg_to_rad(camera.fov * 0.5)))
	camera.look_at_from_position(target + Vector3(0, distance * 0.04, distance), target)


# --- UI -------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "UI"
	add_child(layer)
	# Two columns, one at each side of the screen: the body on the left, the face and the view on the right.
	var layout := Control.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	var selected := StyleBoxFlat.new()
	selected.bg_color = Color("#384858")
	selected.border_color = Color("#d8b87d")
	selected.border_width_bottom = 2
	selected.set_corner_radius_all(3)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		selected.set_content_margin(side, 5)
	theme.set_stylebox("pressed", "Button", selected)
	theme.set_stylebox("hover_pressed", "Button", selected)
	theme.set_stylebox("tab_selected", "TabContainer", selected)
	layout.theme = theme
	layer.add_child(layout)
	var fit_layout := func() -> void:
		var viewport_size := get_viewport().get_visible_rect().size
		var factor := minf(1.0, viewport_size.x / 1280.0)
		layout.scale = Vector2.ONE * factor
		layout.size = viewport_size / factor
	get_viewport().size_changed.connect(fit_layout)
	fit_layout.call()
	var box := _scroll_column(_column(layout, false))
	var right := _column(layout, true)
	_build_view_controls(right)
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(tabs)
	var hair_box := _scroll_column(tabs, "髪")
	var face_box := _scroll_column(tabs, "顔")

	var title := Label.new()
	title.text = "キャラクターエディット"
	title.add_theme_font_size_override("font_size", 22)
	box.add_child(title)
	base_label = _note("")
	box.add_child(base_label)
	info = Label.new()
	info.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	box.add_child(info)

	box.add_child(_heading("性別"))
	var sexes := HBoxContainer.new()
	box.add_child(sexes)
	var sex_group := ButtonGroup.new()
	for entry: Array in SEXES:
		var button := _button(entry[1], set_sex.bind(entry[0]))
		button.toggle_mode = true
		button.button_group = sex_group
		sexes.add_child(button)
		sex_buttons[entry[0]] = button

	box.add_child(_heading("素体"))
	var bases := HBoxContainer.new()
	box.add_child(bases)
	var base_group := ButtonGroup.new()
	for entry: Array in BASES:
		var button := _button(entry[1], set_base.bind(entry[0]))
		button.toggle_mode = true
		button.button_group = base_group
		bases.add_child(button)
		base_buttons[entry[0]] = button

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
	_slider(box, "neck_thin", "首の細さ", 0.0, 1.0, 0.01)
	_slider(box, "neck_length", "首の長さ", -1.0, 1.0, 0.01)

	box.add_child(_heading("肌の色"))
	var tones := GridContainer.new()
	tones.columns = 3
	box.add_child(tones)
	for tone: Array in SKIN_TONES:
		tones.add_child(_swatch(tone[0], tone[1]))
	var custom := HBoxContainer.new()
	box.add_child(custom)
	var custom_label := Label.new()
	custom_label.text = "任意の色"
	custom_label.custom_minimum_size = Vector2(56, 0)
	custom.add_child(custom_label)
	skin_picker = ColorPickerButton.new()
	skin_picker.edit_alpha = false
	skin_picker.custom_minimum_size = Vector2(0, 28)
	skin_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_picker.color_changed.connect(func(color: Color) -> void: if not _syncing: set_skin_tone("#" + color.to_html(false)))
	custom.add_child(skin_picker)
	skin_label = Label.new()
	skin_label.custom_minimum_size = Vector2(64, 0)
	skin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	custom.add_child(skin_label)

	box.add_child(_heading("レシピ"))
	var actions := GridContainer.new()
	actions.columns = 2
	box.add_child(actions)
	actions.add_child(_button("ランダム", randomize_recipe))
	actions.add_child(_button("リセット", reset_recipe))
	actions.add_child(_button("保存", save_recipe))
	actions.add_child(_button("読み込み", load_recipe))
	status = _note("")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(320, 0)
	box.add_child(status)

	hair_box.add_child(_heading("髪型"))
	var hairs := GridContainer.new()
	hairs.columns = 2
	hair_box.add_child(hairs)
	var hair_group := ButtonGroup.new()
	var hair_ids := PackedStringArray([""])
	hair_ids.append_array(Assembler.available_hairs())
	for id in hair_ids:
		var button := _button(_hair_label(id), set_hair.bind(id))
		button.toggle_mode = true
		button.button_group = hair_group
		hairs.add_child(button)
		hair_buttons[id] = button

	hair_box.add_child(_heading("髪の位置・大きさ"))
	for entry: Array in HAIR_ADJUSTS:
		_slider(hair_box, entry[0], entry[1], -1.0, 1.0, 0.01)
	hair_box.add_child(_button("位置・大きさをリセット", reset_hair_adjust))

	hair_box.add_child(_heading("髪の色"))
	var hair_tones := GridContainer.new()
	hair_tones.columns = 4
	hair_box.add_child(hair_tones)
	for tone: Array in HAIR_COLORS:
		var swatch := _button(tone[0], set_hair_tone.bind(tone[1]))
		_add_chip(swatch, Color.html(tone[1]) if tone[1] != "" else Color.html("#4a2920"))
		hair_tones.add_child(swatch)
		hair_swatches.append(swatch)
	var hair_custom := HBoxContainer.new()
	hair_box.add_child(hair_custom)
	var hair_custom_label := Label.new()
	hair_custom_label.text = "任意の色"
	hair_custom_label.custom_minimum_size = Vector2(56, 0)
	hair_custom.add_child(hair_custom_label)
	hair_picker = ColorPickerButton.new()
	hair_picker.edit_alpha = false
	hair_picker.custom_minimum_size = Vector2(0, 28)
	hair_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tone: Array in HAIR_COLORS:
		if tone[1] != "": hair_picker.get_picker().add_preset(Color.html(tone[1]))
	hair_picker.color_changed.connect(func(color: Color) -> void: if not _syncing: set_hair_tone("#" + color.to_html(false)))
	hair_custom.add_child(hair_picker)
	hair_color_label = Label.new()
	hair_color_label.custom_minimum_size = Vector2(64, 0)
	hair_color_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hair_custom.add_child(hair_color_label)

	hair_gradient_toggle = CheckButton.new()
	hair_gradient_toggle.text = "グラデーション（根元→毛先）"
	hair_gradient_toggle.toggled.connect(func(on: bool) -> void: if not _syncing: set_hair_gradient_on(on))
	hair_box.add_child(hair_gradient_toggle)
	var stop_names := ["根元 0%", "25%", "50%", "75%", "毛先 100%"]
	for stop in Assembler.HAIR_GRADIENT_STOPS:
		var row := HBoxContainer.new()
		hair_box.add_child(row)
		var label := Label.new()
		label.text = stop_names[stop]
		label.custom_minimum_size = Vector2(72, 0)
		row.add_child(label)
		var picker := ColorPickerButton.new()
		picker.edit_alpha = false
		picker.custom_minimum_size = Vector2(0, 28)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for tone: Array in HAIR_COLORS:
			if tone[1] != "": picker.get_picker().add_preset(Color.html(tone[1]))
		picker.color_changed.connect(func(color: Color) -> void: if not _syncing: set_hair_gradient_stop(stop, color))
		row.add_child(picker)
		hair_gradient_pickers.append(picker)
		hair_gradient_rows.append(row)

	face_note = _note("")
	face_box.add_child(face_note)
	for kind: Array in FACE_KINDS:
		var label := Label.new()
		label.text = kind[1]
		face_box.add_child(label)
		if kind[0] in BROW_KINDS: brow_controls.append(label)
		if kind[0] in Assembler.FACE_COLOR_KINDS:
			var picker := _eye_picker(kind[0])
			face_box.add_child(picker)
			if kind[0] in BROW_KINDS: brow_controls.append(picker)
			continue
		var grid := GridContainer.new()
		grid.columns = kind[2]
		face_box.add_child(grid)
		if kind[0] in BROW_KINDS: brow_controls.append(grid)
		var group := ButtonGroup.new()
		face_buttons[kind[0]] = {}
		for entry: Dictionary in Assembler.face_pattern_list(kind[0]):
			var button := _button(str(entry.label), set_face_pattern.bind(kind[0], str(entry.id)))
			button.toggle_mode = true
			button.button_group = group
			if entry.has("color"): _add_chip(button, Color.html(str(entry.color)))
			grid.add_child(button)
			face_buttons[kind[0]][str(entry.id)] = button
	var eyes_row := HBoxContainer.new()
	face_box.add_child(eyes_row)
	closed_button = _button("目を閉じる", func() -> void: set_eyes_closed(closed_button.button_pressed))
	closed_button.toggle_mode = true
	eyes_row.add_child(closed_button)
	blink_check = CheckBox.new()
	blink_check.text = "まばたき"
	blink_check.button_pressed = auto_blink
	blink_check.toggled.connect(set_auto_blink)
	eyes_row.add_child(blink_check)
	_slider(face_box, "lash_length", "まつ毛", 0.0, 1.0, 0.01)
	var contour_label := Label.new()
	contour_label.text = "輪郭"
	face_box.add_child(contour_label)
	for shape: Array in FACE_SHAPES:
		_slider(face_box, shape[0], shape[1], -1.0, 1.0, 0.01)
	contour_note = _note("縦幅・横幅：＋で大きく ／ 顎の角度：＋でシャープ、−で角ばる")
	contour_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	face_box.add_child(contour_note)
	var ear_label := Label.new()
	ear_label.text = "耳"
	face_box.add_child(ear_label)
	var ears := HBoxContainer.new()
	face_box.add_child(ears)
	var ear_group := ButtonGroup.new()
	for entry: Array in EAR_TYPES:
		var button := _button(entry[1], set_ear_type.bind(entry[0]))
		button.toggle_mode = true
		button.button_group = ear_group
		ears.add_child(button)
		ear_buttons[entry[0]] = button
	ear_note = _note("この頭は耳の変更に未対応")
	face_box.add_child(ear_note)

	box.add_child(_heading("アニメーション"))
	var clips := HBoxContainer.new()
	box.add_child(clips)
	for clip: Array in CLIPS: clips.add_child(_button(clip[1], play.bind(clip[0])))


func _build_view_controls(parent: VBoxContainer) -> void:
	var view := HBoxContainer.new()
	parent.add_child(view)
	var group := ButtonGroup.new()
	for entry: Array in [["full", "全身"], ["upper", "上半身"], ["face", "顔アップ"]]:
		var button := _button(entry[1], set_framing.bind(entry[0]))
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(entry[0] == framing)
		framing_buttons[entry[0]] = button
		view.add_child(button)
	var angles := HBoxContainer.new()
	parent.add_child(angles)
	for entry: Array in [[0, "正面"], [90, "側面"], [180, "背面"]]:
		angles.add_child(_button(entry[1], _set_angle.bind(entry[0])))
	turn_button = CheckBox.new()
	turn_button.text = "自動回転"
	turn_button.toggled.connect(func(on: bool) -> void: auto_turn = on)
	angles.add_child(turn_button)
	parent.add_child(_note("ドラッグで回転　ホイールでズーム"))


static func _hair_label(id: String) -> String:
	if id == "": return "坊主・なし"
	return HAIR_LABELS.get(id, id)


## One scrolling column of the panel (left or right edge of the screen); returns its box.
func _column(layout: Control, right: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.anchor_bottom = 1.0
	if right:
		panel.anchor_left = 1.0
		panel.anchor_right = 1.0
		panel.offset_left = -372
		panel.offset_right = -12
		panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	else:
		panel.offset_left = 12
	panel.offset_top = 12
	panel.offset_bottom = -12
	panel.custom_minimum_size = Vector2(360, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#202731")
	style.set_corner_radius_all(8)
	style.set_border_width_all(1)
	style.border_color = Color("#47515e")
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 8)
	panel.add_theme_stylebox_override("panel", style)
	layout.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)
	return outer


func _scroll_column(parent: Control, tab_name := "") -> VBoxContainer:
	var scroll := ScrollContainer.new()
	if tab_name != "": scroll.name = tab_name
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]: margin.add_theme_constant_override("margin_" + side, 4)
	scroll.add_child(margin)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	return column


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


## The colour picker of a colour kind (eye_color), with face_patterns.json's colours as its
## presets and the colour's "#rrggbb" beside it.
func _eye_picker(kind: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var picker := ColorPickerButton.new()
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(0, 28)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for entry: Dictionary in Assembler.face_pattern_list(kind):
		if entry.has("color"): picker.get_picker().add_preset(Color.html(str(entry.color)))
	picker.color_changed.connect(func(color: Color) -> void: if not _syncing: set_face_pattern(kind, "#" + color.to_html(false)))
	row.add_child(picker)
	var text := Label.new()
	text.custom_minimum_size = Vector2(72, 0)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(text)
	eye_pickers[kind] = picker
	eye_color_labels[kind] = text
	return row


## A button for one skin tone, showing the colour beside its name.
func _swatch(text: String, html: String) -> Button:
	var button := _button(text, set_skin_tone.bind(html))
	_add_chip(button, Color.html(html) if html != "" else Color(0.96, 0.83, 0.71))
	return button


## A small colour chip at the button's right end (the text moves left).
func _add_chip(button: Button, color: Color) -> void:
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var chip := ColorRect.new()
	chip.color = color
	chip.custom_minimum_size = Vector2(14, 14)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	chip.offset_left = -20
	chip.offset_right = -6
	chip.offset_top = -7
	chip.offset_bottom = 7
	button.add_child(chip)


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
	for id: String in sex_buttons:
		sex_buttons[id].set_pressed_no_signal(id == sex)
	for id: String in base_buttons:
		base_buttons[id].set_pressed_no_signal(id == base)
	if base_label != null:
		base_label.text = "人間・%s　素体 %s" % [_sex_entry(sex)[1], base]
	var values := {"head_ratio": character.current_ratio(), "height_scale": character.height_scale,
		"neck_thin": character.neck_thin, "neck_length": character.neck_length}
	for shape: Array in SHAPES: values[shape[0]] = character.get_body_shape(shape[0])
	for shape: Array in FACE_SHAPES: values[shape[0]] = character.get_face_shape(shape[0])
	for entry: Array in HAIR_ADJUSTS: values[entry[0]] = character.get_hair_adjust(entry[0])
	values["lash_length"] = character.get_lash_length()
	for key: String in sliders:
		sliders[key].value = values[key]
	if skin_picker != null:
		skin_picker.color = character.skin_color if character.has_skin_color() else Color(0.96, 0.83, 0.71)
	var hair_ok: bool = character.hair_id != ""
	var hair_color_ok: bool = hair_ok
	if hair_picker != null:
		hair_picker.color = character.hair_color if character.has_hair_color() else character.hair_reference()
		hair_picker.disabled = not hair_color_ok
		hair_picker.modulate.a = 1.0 if hair_color_ok else 0.35
		hair_color_label.text = "グラデ" if character.has_hair_gradient() else hair_color_text() if character.has_hair_color() else "標準"
	if hair_gradient_toggle != null:
		var gradient_on: bool = character.has_hair_gradient()
		hair_gradient_toggle.set_pressed_no_signal(gradient_on)
		hair_gradient_toggle.disabled = not hair_ok
		for stop in hair_gradient_pickers.size():
			hair_gradient_rows[stop].visible = gradient_on
			if gradient_on: hair_gradient_pickers[stop].color = character.hair_gradient[stop]
			hair_gradient_pickers[stop].disabled = not hair_ok
	for swatch in hair_swatches: swatch.disabled = not hair_color_ok
	for entry: Array in HAIR_ADJUSTS:
		sliders[entry[0]].editable = hair_ok
		value_labels[entry[0]].text = "%+d" % roundi(values[entry[0]] * 100.0) if hair_ok else "－"
	var eyes_ok: bool = character.has_eyes()
	for control in brow_controls: control.visible = character.has_brows()
	for kind: String in eye_pickers:
		var color: Color = character.get(kind)
		eye_pickers[kind].color = color
		eye_pickers[kind].disabled = not (character.has_brows() if kind in BROW_KINDS else eyes_ok)
		# (A disabled ColorPickerButton looks the same: faded out instead.)
		eye_pickers[kind].modulate.a = 0.35 if eye_pickers[kind].disabled else 1.0
		eye_color_labels[kind].text = "#" + color.to_html(false)
	_syncing = false
	if skin_label != null: skin_label.text = skin_color_text() if character.has_skin_color() else "標準"
	for kind: String in face_buttons:
		var chosen: String = character.get_face_pattern(kind)
		for id: String in face_buttons[kind]:
			var button: Button = face_buttons[kind][id]
			button.set_pressed_no_signal(id == chosen)
			# The eye size moves the eye cavities: only a face base with the layout keys.
			button.disabled = not (character.has_eye_layout() if kind == "eye_size" else character.has_brows() if kind in BROW_KINDS else eyes_ok)
	if closed_button != null:
		closed_button.set_pressed_no_signal(character.eye_expression == "closed")
		closed_button.disabled = not character.has_eyes()
	if face_note != null:
		face_note.text = "" if eyes_ok else "この頭は目の変更に未対応"
		face_note.visible = not eyes_ok
	value_labels["head_ratio"].text = "%.1f 頭身" % values.head_ratio
	value_labels["height_scale"].text = "%.2f m" % character.standing_height_m()
	for shape: Array in SHAPES: value_labels[shape[0]].text = "%d%%" % roundi(values[shape[0]] * 100.0)
	value_labels["neck_thin"].text = "%d%%" % roundi(values.neck_thin * 100.0)
	value_labels["neck_length"].text = "%+d%%" % roundi(values.neck_length * 100.0)
	value_labels["lash_length"].text = ("なし" if values.lash_length <= 0.0 else "%d%%" % roundi(values.lash_length * 100.0)) if eyes_ok else "－"
	sliders["lash_length"].editable = eyes_ok
	var contour_ok: bool = character.has_face_shape()
	for shape: Array in FACE_SHAPES:
		value_labels[shape[0]].text = "%+d" % roundi(values[shape[0]] * 100.0) if contour_ok else "－"
		sliders[shape[0]].editable = contour_ok
	var ears_ok: bool = character.has_ear_shape()
	for id: String in ear_buttons:
		ear_buttons[id].set_pressed_no_signal(id == character.ear_type)
		ear_buttons[id].disabled = not ears_ok
	if ear_note != null: ear_note.visible = not ears_ok
	for id: String in hair_buttons:
		hair_buttons[id].set_pressed_no_signal(id == character.hair_id)
	info.text = "身長 %.2f m　／　%.1f 頭身" % [character.standing_height_m(), character.current_ratio()]
