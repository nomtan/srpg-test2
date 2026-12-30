extends RefCounted

const Assembler := preload("res://scripts/character/v2/character_assembler_v2.gd")
const RATIO_RANGE := Vector2(5.0, 7.5)
const HEIGHT_RANGE := Vector2(0.85, 1.15)
const SHAPES := [["slim", "細さ"], ["bulky", "太さ"], ["muscle", "筋肉"]]
const FACE_KINDS := [["eye_type", "目の種類", 3], ["eye_size", "目の大きさ", 5], ["eye_color", "目の色", 3],
	["brow_thickness", "眉の太さ", 5], ["brow_color", "眉の色", 3]]
const FACE_SHAPES := [["face_length", "縦幅"], ["face_width", "横幅"], ["jaw_angle", "顎の角度"]]
## The hair fit sliders (-1..1; Assembler.HAIR_ADJUST_PARAMS): key, label.
const HAIR_ADJUSTS := [["hair_height", "上下"], ["hair_depth", "前後"], ["hair_size", "大きさ"], ["hair_width", "横幅"]]
const WARDROBE := {
	"weapon": {"":"なし","sword_only":"片手剣(盾なし)","sword_shield":"片手剣+盾","greatsword":"両手剣",
		"dual_daggers":"短剣","katana":"刀","bow":"弓","staff":"杖"},
	"outfit": {"": "インナー", "ranger": "旅団の戦装束"},
	"gear": {"": "なし", "sentinel": "衛士の鎧", "order":"白銀騎士の鎧"},
	"dye": {"#226471": "青磁", "#8e3044": "紅蓮", "#574685": "菫", "#c0ac87": "砂金"},
	"cape": {"":"なし","mantle":"騎士のマント"},
	"cape_color": {"#344979":"紺青","#9d3042":"深紅","#22604f":"深緑","#393649":"黒紫"}
}
## The weapons of the mini body, the last ones only its own.
static var MINI_WEAPONS: Dictionary = WARDROBE.weapon.merged({"spear": "槍", "fists": "格闘", "greataxe": "斧", "rifle": "銃"})
const START_SET := {"weapon":"", "outfit": "ranger", "gear": "sentinel", "dye": "#226471", "cape":"", "cape_color":"#344979"}

static func apply_appearance(character: Node3D, data: Dictionary) -> void:
	character.set_neck_length(float(data.get("neck_length", character.neck_length)))
	character.set_head_ratio(clampf(float(data.get("head_ratio", 6.0)), RATIO_RANGE.x, RATIO_RANGE.y))
	character.set_height_scale(clampf(float(data.get("height_scale", 1.0)), HEIGHT_RANGE.x, HEIGHT_RANGE.y))
	var shapes: Dictionary = data.get("shapes", {})
	for shape: Array in SHAPES: character.set_body_shape(shape[0], clampf(float(shapes.get(shape[0], 0.0)), 0.0, 1.0))
	if data.has("neck_thin"): character.set_neck_thin(float(data.neck_thin))
	if data.has("skin_color"): set_skin(character, str(data.skin_color))
	if data.has("hair"): set_hair(character, str(data.hair))
	if data.has("hair_color"): set_hair_color(character, str(data.hair_color))
	# A recipe that sets the colour without a gradient (an old one, randomize, reset): the gradient off.
	if data.has("hair_color") or data.has("hair_gradient"):
		set_hair_gradient(character, data.get("hair_gradient", []) if data.get("hair_gradient") is Array else [])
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


static func set_hair(character: Node3D, id: String) -> void:
	character.set_hair(id if id in Assembler.available_hairs() else "")


static func set_hair_gradient(character: Node3D, htmls: Array) -> void:
	var colors := PackedColorArray()
	for html: Variant in htmls:
		if Color.html_is_valid(str(html)): colors.append(Color.html(str(html)))
	character.set_hair_gradient(colors)


static func set_hair_color(character: Node3D, html: String) -> void:
	character.set_hair_color(Color.html(html) if html != "" and Color.html_is_valid(html) else Color(0, 0, 0, 0))


static func set_skin(character: Node3D, html: String) -> void:
	character.set_skin_color(Color.html(html) if html != "" and Color.html_is_valid(html) else Color(0, 0, 0, 0))
