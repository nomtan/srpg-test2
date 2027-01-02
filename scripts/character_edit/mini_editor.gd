extends "res://scripts/character_edit/mini_model.gd"

const HORSE_COLORS := Horse.COLORS
var camera := Camera3D.new()
var fields := {}
var column: VBoxContainer
var swatches: Array[Callable] = [] # puts back each colour of the category being built
var panel := PanelContainer.new()
var details := PanelContainer.new()
var height_label: Label
var ear_length_row: Control
var crest_row: Control
var gear_rows: Array[Control] = [] # the colours of the headgear
var outfit_rows := {} # colour -> whether an outfit shows its row
var categories := VBoxContainer.new()
var category_group := ButtonGroup.new()
var human_categories: Array[Button] = []
var outfit_category: Button
var hair_category: Button
var face_category: Button
var pages := TabContainer.new()
var controls := VBoxContainer.new()
var zoom := 1.0
var dragging := false
## Looking down a little by default, so the cells on the floor show.
const PITCH := -.24
var pitch := PITCH
## The outfit page holds the human's rows and the other bodies', one of them shown; the body page has rows of the orcs' own.
var human_outfits: VBoxContainer
var body_outfits: VBoxContainer
## So does the face page: the rows of the human's face, and those of a broad human's own.
var human_features: VBoxContainer
var own_features: VBoxContainer
var scar_row := 0 # its place among the human's
## The face page of a tall human: these, with the rows of the human's eyes and brows among them while it is shown (see _show_tall_rows()).
const TALL_ROWS := ["tall_human_eyes", "tall_eyes", "shape", "eye_type", "tall_iris", "eye", "eye_opening", "eye_scale", "eye_gap", "eye_height", "iris_size", "lash", "liner_color", "lash_color", "wrinkle", "closed_eye", "scar", "tall_brows", "tall_brow_tint", "brow_color", "tall_mouth"]
const WRINKLED := 21 # しわ目, the shape of the human's eyes with wrinkles
var human_rows: Array[Node] = [] # those of the human's face in their order
var human_cut := -1 # put aside while a body is shown that cannot have it
var ground := preload("res://scripts/character_edit/field_floor.gd").new(preload("res://scripts/character_edit/saved_character.gd").FIELD_SCALE)
var sheathe_button := CheckButton.new()
var weapon_index := 0
var stance_menu := OptionButton.new()
var stances := {} # the stance picked for each weapon while editing
static var GESTURES := {"laugh":"笑う", "cross":"腕を組む", "kneel":"ひざまずく", "pray":"祈る", "down":"うつむく", "talk":"話す（手振り）"}.merged(
	preload("res://scripts/character_edit/mini_stand_poses.gd").labels()).merged(
	preload("res://scripts/character_edit/mini_sit_poses.gd").labels())
var gesture_menu := OptionButton.new()
var actions := GridContainer.new()
const EXPRESSION_SECONDS := 1.4
var expression_buttons := {}
var expression_tour := CheckButton.new()
var expression_time := 0.0
## The guardian with the character, and its category.
var guardians := preload("res://scripts/guardian_edit/guardian_page.gd").new()
var monster_editor: Node3D # the other side of the screen, made when first opened

func _ready() -> void:
	_build_model()
	pivot.add_child(ground)
	guardians.screen = self
	pivot.add_child(guardians)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 20
	camera.far = 60.
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("d9dade")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = .76
	var light := DirectionalLight3D.new()
	add_child(light)
	light.rotation_degrees = Vector3(-35,-32,0)
	light.light_energy = .75
	_ui()
	get_viewport().size_changed.connect(_layout)
	_layout()

## Puts this screen away and opens the monster one (scripts/monster_edit/monster_editor.gd), or the other way round.
func show_monsters(on: bool) -> void:
	if on and monster_editor == null:
		monster_editor = load("res://scripts/monster_edit/monster_editor.gd").new()
		add_child(monster_editor)
		monster_editor.leave.connect(show_monsters.bind(false))
	dragging = false
	(panel.get_parent() as CanvasLayer).visible = not on
	pivot.visible = not on
	pivot.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	set_process(not on)
	set_process_unhandled_input(not on)
	if monster_editor: monster_editor.set_active(on)
	if not on: camera.make_current()

func _change(key: String, value: Variant) -> void:
	if key == "mount":
		mounted = value == 1
		if mounted and horse == null:
			horse = Horse.new()
			pivot.add_child(horse)
			for id in HORSE_COLORS:
				horse.material.set_shader_parameter(HORSE_COLORS[id], fields[id].color)
		if horse: horse.visible = mounted
		pivot.position.y = 0.0
		gesture_menu.disabled = mounted
		if mounted and gesture != "":
			gesture_menu.select(0)
			_set_gesture("")
		else:
			_change("weapon", weapon_index)
		return
	if key.begins_with("guardian"):
		guardians.change(key, value)
		return
	if key in HORSE_COLORS:
		if horse: horse.material.set_shader_parameter(HORSE_COLORS[key], value)
		return
	if key != "weapon":
		super._change(key, value)
		if key == "base_model" and fields.has("female"):
			var faced := has_human_face()
			for button in human_categories: button.disabled = not (has_human_hair() if button == hair_category else faced or button == face_category and has_patch())
			_offer_cuts()
			human_features.visible = faced
			own_features.visible = has_patch()
			for feature in ["tough_eyes", "tough_mouth"]: fields[feature].get_parent().visible = has_own_features()
			_show_tall_rows()
			# The scars are for all: their row goes along, to a tall human with the others.
			var scars: Node = fields.scar.get_parent()
			var page := own_features if has_own_features() or OrcBody.tall(orc_id()) else human_features
			if scars.get_parent() != page:
				scars.get_parent().remove_child(scars)
				page.add_child(scars)
				if page == human_features: page.move_child(scars, scar_row)
			# A head of its own keeps the features and the ears it has.
			fields.face_style.get_parent().visible = value == 0
			fields.ears.get_parent().visible = value == 0
			ear_length_row.visible = value == 0 and ears == 1
			outfit_category.disabled = value != 0 and not OrcBody.OUTFITS.has(BODIES.keys()[base_model])
			human_outfits.visible = value == 0
			body_outfits.visible = value != 0
			_show_orc_rows()
			_fit_sliders()
			if outfit_category.disabled and outfit_category.button_pressed or human_categories.any(func(button: Button) -> bool: return button.disabled and button.button_pressed):
				categories.get_child(0).button_pressed = true
				pages.current_tab = 0
			fields.female.get_parent().visible = value == 0
			fields.skin.get_parent().visible = has_human_skin()
			fields.body_type.get_parent().visible = value == 0
			fields.body_scale.get_parent().get_parent().visible = value != 0
			_layout()
			# The attacks are laid out for the joints of the body.
			if fields.has("weapon"): _change("weapon", weapon_index)
		if key in ["tall_human_eyes", "tall_eyes", "tall_iris", "tall_brow_tint", "shape"]: _show_tall_rows()
		if key == "orc_tint" or key.ends_with("_outfit"): _show_orc_rows()
		if key.ends_with("_outfit") and fields.has("weapon"): _change("weapon", weapon_index)
		if key == "weapon_look": _change("weapon", weapon_index)
		if key == "ears" and ear_length_row: ear_length_row.visible = value == 1 and base_model == 0
		if key == "outfit": _show_outfit_rows(value)
		if key == "headgear":
			for row in gear_rows: row.visible = value > 0
		if key == "cloak" and crest_row: crest_row.visible = value != SCARF_CLOAK
		if key in ["body_scale","arms","head_scale","neck_offset","torso_offset","legs"]: _layout()
		return
	for button in actions.get_children():
		actions.remove_child(button)
		button.queue_free()
	var id: String = Reference.MINI_WEAPONS.keys()[value]
	combat.materials = materials
	weapon_index = value
	_fill_stances(id)
	if fields.has("weapon_look"): fields.weapon_look.get_parent().visible = Arsenal.choice(id)
	sheathe_button.visible = id not in combat.NOT_WORN
	if not sheathe_button.visible: sheathe_button.set_pressed_no_signal(false)
	if sheathe_button.button_pressed:
		id = "stowed_" + id
	if mounted:
		sheathe_button.hide()
		combat.equip("")
		for flag in ["rigged", "grip_right", "grip_left"]:
			combat._uniform(flag, true)
		_layout()
		return
	if gesture != "":
		combat.equip("")
		combat._uniform("rigged", true)
		combat._uniform("grip_right", false)
		combat._uniform("grip_left", false)
		_layout()
		return
	combat.equip(id)
	for entry in preload("res://scripts/character_edit/character_motion.gd").attacks(id, true):
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(138,38)
		button.pressed.connect(combat.play.bind(entry[1]))
		actions.add_child(button)
	_layout()
	return

## The idle stances of the weapon, each with its index in Stances.ids() as the item's id.
func _fill_stances(weapon: String) -> void:
	stance_menu.clear()
	stance_menu.add_item("標準", 0)
	for id: String in Stances.of(weapon): stance_menu.add_item(Stances.STANCES[id].label, Stances.ids().find(id))
	_select_stance(stances.get(weapon, 0))
	stance_menu.get_parent().visible = stance_menu.item_count > 1
	if fields.has("facing"): fields.facing.get_parent().visible = weapon != ""

func _select_stance(index: int) -> void:
	# Another weapon's stance, from a recipe edited by hand: the loadout's own.
	stance_menu.select(maxi(0, stance_menu.get_item_index(index)))
	_change("stance", stance_menu.get_selected_id())

func _label(parent: Control, caption: String, size := 16, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",color)
	parent.add_child(label)
	return label

## Shows the colours of the outfit's own parts in place of the shared cloth colour.
func _show_outfit_rows(outfit: int) -> void:
	for key: String in outfit_rows:
		fields[key].get_parent().visible = outfit_rows[key].call(outfit)

## Only the cuts fitted to it can be picked on a body with a head of its own. One that is not gives way to the first, and comes back with the human.
func _offer_cuts() -> void:
	var fitted := body_cuts()
	var broad := not fitted.is_empty()
	fields.beard.get_parent().visible = has_human_beard()
	# The painted beards are drawn with the human's face.
	for i in range(1, PAINTED_BEARDS.size()): fields.beard.set_item_disabled(i, not has_human_face())
	var menu: OptionButton = fields.cut
	for i in MINI_CUTS.size(): menu.set_item_disabled(i, MINI_CUTS.keys()[i] not in fitted if broad else MINI_CUTS.keys()[i] in TALL_ONLY)
	var wanted := menu.selected
	if menu.is_item_disabled(wanted) and (broad or human_cut < 0):
		if human_cut < 0 and broad and MINI_CUTS.keys()[wanted] not in TALL_ONLY: human_cut = wanted
		wanted = MINI_CUTS.keys().find(fitted.keys()[0]) if broad else 0
	elif base_model == 0 and human_cut >= 0:
		wanted = human_cut
		human_cut = -1
	if wanted == menu.selected: return
	menu.select(wanted)
	_change("cut", wanted)

## A body with proportions of its own can be made as large, and at least as small, as the sliders make its model.
func _fit_sliders() -> void:
	for key: String in OrcBody.PROPORTIONS:
		var slider: HSlider = fields[key]
		var made: float = OrcBody.proportion(BODIES.keys()[base_model], key)
		var limits: Vector2 = slider.get_meta("range")
		slider.min_value = minf(limits.x, roundf(limits.x / made))
		slider.max_value = roundf(limits.y / made)

## The colour of an orc's skin when it has one of its own, and what a body that is no subspecies can take from them.
func _show_orc_rows() -> void:
	if OrcBody.PARTED.all(func(body: String) -> bool: return fields.has(body + "_lower")):
		for body: String in OrcBody.OUTFITS: fields[body + "_outfit"].get_parent().visible = body == BODIES.keys()[base_model]
		for body: String in OrcBody.PARTED: fields[body + "_lower"].get_parent().visible = body == OrcBody.wearer(orc_id())
	if not fields.has("orc_tail"): return
	var own := OrcBody.DONORS.has(BODIES.keys()[base_model])
	fields.orc_tint.get_parent().visible = not has_human_skin()
	fields.orc_skin.get_parent().visible = not has_human_skin() and orc_tint
	for key in ["orc_horns", "orc_spikes", "orc_tail"]: fields[key].get_parent().visible = own
	if OrcBody.wearer(orc_id()) != "": fields.orc_spikes.get_parent().hide()

## The row of a field on its page.
func _row_of(key: String) -> Control:
	return fields[key].get_parent().get_parent() if fields[key] is HSlider else fields[key].get_parent()

## Lends a tall human the rows of the human's eyes and brows, and shows those that change something on the eyes it has.
func _show_tall_rows() -> void:
	if human_rows.is_empty(): return # the page is not made yet
	var tall := OrcBody.tall(orc_id())
	for i in TALL_ROWS.size():
		var row := _row_of(TALL_ROWS[i])
		var page := own_features if tall or row not in human_rows or TALL_ROWS[i] == "scar" and has_own_features() else human_features
		if row.get_parent() != page:
			row.get_parent().remove_child(row)
			page.add_child(row)
		if tall: own_features.move_child(row, i)
		row.visible = tall or row in human_rows
	if not tall:
		for i in human_rows.size():
			if human_rows[i].get_parent() == human_features: human_features.move_child(human_rows[i], i)
		return
	var human: bool = tall_human_eyes > 0
	var drawn: bool = human or tall_eyes > 0 # the eyes painted on its model are only as they are
	_row_of("tall_eyes").visible = not human
	_row_of("tall_iris").visible = tall_eyes > 0 and not human
	_row_of("eye").visible = human or tall_eyes > 0 and tall_iris > 0
	for key: String in ["shape", "eye_type", "liner_color", "lash_color"]: _row_of(key).visible = human
	for key: String in ["eye_opening", "eye_scale", "eye_gap", "eye_height", "iris_size", "lash"]: _row_of(key).visible = drawn
	_row_of("wrinkle").visible = human and fields.shape.selected == WRINKLED
	_row_of("brow_color").visible = tall_brow_tint > 0

func _row(title: String, field: Control) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_label(row,title).custom_minimum_size.x = 112
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 36
	row.add_child(field)

func _pick(title: String,key: String,options: Array,initial := 0) -> void:
	var menu := OptionButton.new()
	fields[key] = menu
	for option in options:
		menu.add_item(option)
	menu.selected = initial
	menu.item_selected.connect(func(i): _change(key,i))
	_row(title,menu)
	_change(key,initial)

func _slider(title: String,key: String,low: int,high: int,start := 100) -> void:
	var slider := HSlider.new()
	fields[key] = slider
	slider.min_value = low
	slider.max_value = high
	slider.set_meta("range", Vector2(low, high))
	slider.value = start
	var box := HBoxContainer.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(slider)
	var number := _label(box,"%d%%" % start,14,ACCENT)
	number.custom_minimum_size.x = 45
	slider.value_changed.connect(func(v):
		number.text = "%d%%" % v
		_change(key,v*.01))
	_row(title,box)
	_change(key,start*.01)

func _color(title: String,key: String,hex: String) -> void:
	var picker := ColorPickerButton.new()
	fields[key] = picker
	picker.edit_alpha = false
	picker.color = Color(hex)
	picker.color_changed.connect(func(c): _change(key,c))
	_row(title,picker)
	_change(key,picker.color)
	swatches.append(func():
		picker.color = Color(hex)
		_change(key,picker.color))

# Put every colour of the current category back to its initial value.
func _color_reset() -> void:
	var resets := swatches.duplicate()
	swatches.clear()
	var button := Button.new()
	button.text = "色をリセット"
	button.custom_minimum_size.y = 38
	button.pressed.connect(func():
		for reset: Callable in resets:
			reset.call())
	column.add_child(button)

func _category(title: String) -> void:
	var index := pages.get_tab_count()
	var button := Button.new()
	button.text = "%02d    %s" % [index + 1, title]
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 48
	button.toggle_mode = true
	button.button_group = category_group
	button.button_pressed = index == 0
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.pressed.connect(func(): pages.current_tab = index)
	categories.add_child(button)
	if title in ["顔", "表情", "ヘア"]: human_categories.append(button)
	if title == "ヘア": hair_category = button
	if title == "顔": face_category = button
	if title == "衣装": outfit_category = button

	var stack := VBoxContainer.new()
	pages.add_child(stack)
	_label(stack,title,23,ACCENT)
	stack.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	scroll.add_child(column)

func _ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(panel)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("262932")
	bg.set_corner_radius_all(18)
	bg.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel",bg)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var mode := preload("res://scripts/character_edit/edit_mode_switch.gd").new()
	mode.setup(false)
	mode.picked.connect(show_monsters)
	stack.add_child(mode)
	_label(stack,"CHARACTER   /   02",14,ACCENT)
	_label(stack,"キャラクターエディット",17)
	height_label = _label(stack,"",17,ACCENT)
	stack.add_child(HSeparator.new())
	categories.add_theme_constant_override("separation",8)
	stack.add_child(categories)
	layer.add_child(details)
	details.add_theme_stylebox_override("panel",bg)
	pages.tabs_visible = false
	pages.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	details.add_child(pages)
	_category("体型")
	_pick("素体","base_model",BODIES.values())
	_slider("体の大きさ","body_scale",100,200)
	fields.body_scale.get_parent().get_parent().hide()
	_pick("性別","female",["男性","女性"])
	_pick("体型","body_type",["標準","パワー型","細身","がっしり","下半身太め","ぽっちゃり"])
	_pick("オークの肌","orc_tint",["元の色","色を選ぶ"])
	_color("オークの肌の色","orc_skin",ORC_SKIN)
	_pick("角","orc_horns",["なし","巻き角＋小角","小角","巻き角"])
	_pick("背中のトゲ","orc_spikes",["なし","あり"])
	_pick("しっぽ","orc_tail",["なし","あり"])
	_show_orc_rows()
	_slider("頭の大きさ","head_scale",80,120)
	_slider("首の長さ","neck_offset",80,150)
	_slider("首の太さ","neck_width",70,150)
	_slider("胴体の長さ","torso_offset",80,150)
	_slider("肩幅","build",80,250)
	_slider("腰幅","waist_width",80,150)
	_slider("腰 - ぽっちゃり","waist_round",0,100,0)
	_slider("腰 - がっしり","waist_solid",0,100,0)
	_slider("胴体 - ぽっちゃり","torso_round",0,100,0)
	_slider("胴体 - がっしり","torso_solid",0,100,0)
	_slider("手の長さ","arms",80,150)
	_slider("腕の太さ","arm_width",80,150)
	_slider("足の太さ","leg_width",80,150)
	_slider("足の長さ","legs",80,150)
	_color("肌の色","skin","ffcaa8")
	_color_reset()
	_category("顔")
	var face_page := column
	own_features = VBoxContainer.new()
	human_features = VBoxContainer.new()
	for rows: VBoxContainer in [own_features, human_features]:
		rows.add_theme_constant_override("separation",8)
		face_page.add_child(rows)
	own_features.hide()
	column = own_features
	_pick("目","tough_eyes",["白目"] + OrcBody.EYES.map(func(eyes: Dictionary) -> String: return eyes.label))
	var designs := func(list: Array[Dictionary]) -> Array: return ["素体のまま"] + list.map(func(design: Dictionary) -> String: return design.label)
	_pick("目の種類","tall_human_eyes",["長身の目","人間の目"])
	_pick("目","tall_eyes",["素体のまま（調整なし）"] + OrcBody.TALL_EYES.map(func(design: Dictionary) -> String: return design.label))
	_pick("瞳の色","tall_iris",["絵のまま","色を選ぶ"])
	_pick("眉","tall_brows",designs.call(OrcBody.TALL_BROWS))
	_pick("眉の色","tall_brow_tint",["絵のまま","色を選ぶ"])
	_pick("口","tall_mouth",designs.call(OrcBody.TALL_MOUTHS))
	_pick("眼帯","tough_patch",["なし","右目","左目"])
	_pick("口","tough_mouth",["両方八重歯","左八重歯","右八重歯","なし"] + OrcBody.MOUTHS.map(func(mouth: Dictionary) -> String: return mouth.label))
	_pick("耳の種類","tough_ears",Ears.LABELS)
	column = human_features
	_pick("顔立ち","face_style",["ノーマル","少し大人","まあまあ大人","かなり大人","大人"],1)
	_slider("しわ","wrinkle",0,100,0)
	_pick("目の傷","scar",["なし","右目","左目","両目"])
	scar_row = fields.scar.get_parent().get_index()
	_pick("閉じた目","closed_eye",["なし","右目","左目"])
	_pick("耳の種類","ears",Ears.LABELS)
	_slider("耳の長さ","ear_length",roundi(Ears.LENGTHS.x*100.),roundi(Ears.LENGTHS.y*100.))
	ear_length_row = column.get_child(-1)
	ear_length_row.hide()
	_pick("目の形","shape",["ノーマル","丸目","ツリ目","猫目","大人し目","タレ目","キツネ目","不気味目",
		"ツリ目三白眼","キレ目","四白眼","切れ長クール目","ジト目","死んだ魚の目","眠たげタレジト目","見下しツリ半目",
		"半月ツリ目","極細目","縁取り目","重い半目","しょぼくれ目","しわ目","線のみ半目","線のみツリ半目",
		"線のみ切れ長目","線のみ伏せ目","線のみ半月目","線のみぱっちり目","線のみ老け目","線のみ角目","線のみ大目"])
	_pick("瞳の種類","eye_type",["標準","糸目","竜眼","魔族","魔眼","悪魔","渦巻き","星眼","白濁","異形","点","同心円"])
	_color("目の色","eye","8c8894")
	_pick("眉毛の種類","brow_type",["ノーマル","太眉","細眉","つり眉","困り眉","麻呂眉","一文字眉","への字眉","三日月眉","ボサボサ眉","剣眉","炎眉","極太アーチ眉","直線眉","細直線眉（しわ付き）","極太アーチ眉（しわ付き）","つり直線眉（しわ付き）",
		"先細つり眉（しわ付き）","折れ線眉（しわ付き）","波形眉（しわ付き）","細線眉","かすれ眉（しわ付き）","稲妻じわ（眉なし）","つながり眉（しわ付き）"])
	_slider("眉毛の間隔","brow_gap",80,120)
	_slider("眉毛の高さ","brow_height",30,130)
	_color("眉毛の色","brow_color","b46851")
	_color("アイラインの色","liner_color","431e19")
	_color("まつ毛の色","lash_color","1f0c09")
	_slider("目の大きさ","eye_scale",80,120)
	_slider("目の間隔","eye_gap",80,120)
	_slider("目の高さ","eye_height",70,130)
	_slider("目の開き","eye_opening",0,100,40)
	_slider("瞳の大きさ","iris_size",60,140)
	_slider("まつ毛の長さ","lash",0,100,40)
	_pick("口の形","mouth_shape",["ノーマル","すまし","逆三角形","ニヤリ","ギザ歯","舌出し","ぽかん","むっ","への字","波口","大口","牙の大口（白黒）"])
	_color_reset()
	human_rows = human_features.get_children()
	column = face_page
	_category("表情")
	_expression_page()
	_category("ヘア")
	_pick("髪型","cut",MINI_CUTS.keys() + ["なし"])
	_pick("髭","beard",PAINTED_BEARDS + BEARDS.keys())
	_color("髪の色","hair","e18a50")
	_pick("染め方","gradient_on",["単色","グラデーション"])
	_color("毛先の色","tips","783a50")
	_pick("インナー染め","two_tone",["なし","あり"])
	_color("髪の内側","under","774756")
	_color_reset()
	_category("衣装")
	var page := column
	body_outfits = VBoxContainer.new()
	human_outfits = VBoxContainer.new()
	for rows: VBoxContainer in [body_outfits, human_outfits]:
		rows.add_theme_constant_override("separation",8)
		page.add_child(rows)
	body_outfits.hide()
	column = body_outfits
	for body: String in OrcBody.OUTFITS:
		_pick(BODIES[body] + "の衣装",body + "_outfit",["なし（素体）"] + OrcBody.OUTFITS[body].values().map(func(id: String) -> String: return OrcBody.VARIANTS[id].label))
	for body: String in OrcBody.PARTED:
		_pick("腰から下",body + "_lower",["上と同じ"] + OrcBody.OUTFITS[body].values().map(func(id: String) -> String: return OrcBody.VARIANTS[id].label))
	column = human_outfits
	_color("インナー","inner","544150")
	_pick("服装・装備","outfit",["インナー","旅装","旅装＋スカーフ","鎧 0001","鎧 0002","鎧 0003","鎧 0005","セシリーローブ","神官ローブ","騎士団の鎧",
		"教会騎士の鎧","研究者のローブ","戦士の鎧","王国騎士の鎧","王国騎士の鎧（マントあり）",
		"商業ギルドの装束","村人A","次女","密偵"])
	_color("服の色","cloth","456199")
	_color("鎧・ベース","armor_base","f8e9dc")
	_color("鎧・装飾","armor_trim","efb171")
	_color("鎧・革","armor_leather","82482f")
	_color("布（0002・ローブ・騎士団・教会騎士・戦士・王国騎士・商業ギルド・村人・次女・密偵）","suit_cloth",SUIT_CLOTH)
	_color("フード","robe_hood",SCHOLAR_HOOD)
	_color("ローブの内側","robe_inner",SCHOLAR_INNER)
	outfit_rows = {"suit_cloth": func(outfit): return outfit != SCHOLAR_ROBE,
		"robe_hood": func(outfit): return outfit == SCHOLAR_ROBE, "robe_inner": func(outfit): return outfit == SCHOLAR_ROBE}
	_show_outfit_rows(fields.outfit.selected)
	_pick("頭装備","headgear",["なし"] + HEADGEAR.keys())
	_color("頭装備の色","gear_base",GEAR_BASE)
	_color("房・縁の色","gear_trim",GEAR_TRIM)
	for key in ["gear_base","gear_trim"]: gear_rows.append(fields[key].get_parent())
	for row in gear_rows: row.hide()
	_pick("マント","cloak",["なし","マント 0001","マント 0002","スカーフ"])
	_pick("マントの紋章","cloak_crest",["なし","王国軍","教会","帝国軍","商業ギルド"],KINGDOM_CREST)
	crest_row = column.get_child(-1)
	_color("マントの色","cloak_color","315db0")
	_color_reset()
	column = page
	_category("武器・攻撃プレビュー")
	# The menu follows the weapon, so it has to be there before the first one is picked.
	fields.stance = stance_menu
	_row("待機の構え", stance_menu)
	stance_menu.item_selected.connect(func(_index: int) -> void:
		stances[Reference.MINI_WEAPONS.keys()[weapon_index]] = stance_menu.get_selected_id()
		_change("stance", stance_menu.get_selected_id()))
	_pick("武器","weapon",Reference.MINI_WEAPONS.values())
	_pick("武器の見た目","weapon_look",Arsenal.LABELS.values())
	column.move_child(stance_menu.get_parent(), -1)
	_pick("体の向き","facing",Stances.FACINGS.values().map(func(way: Dictionary) -> String: return way.label),Stances.FACINGS.keys().find("front"))
	sheathe_button.text = "納刀"
	sheathe_button.hide()
	sheathe_button.toggled.connect(func(_on: bool) -> void: _change("weapon", weapon_index))
	column.add_child(sheathe_button)
	actions.columns = 2
	column.add_child(actions)
	_category("馬")
	_pick("騎乗","mount",["なし","馬 0001"])
	_color("体の色","horse_color","ffffff")
	_color("たてがみの色","horse_mane",Horse.HAIR_COLOR)
	_color("尻尾の色","horse_tail",Horse.HAIR_COLOR)
	_color_reset()
	_label(column,"騎乗中は両手で手綱を持ちます。",14)
	_label(column,"武器としぐさは降馬後に使えます。",14)
	_category("ガーディアン")
	guardians.build()
	_category("保存・読み込み")
	var library := preload("res://scripts/character_edit/character_library.gd").new()
	column.add_child(library)
	library.setup("mini", recipe, apply_recipe)
	layer.add_child(controls)
	var bar := HBoxContainer.new()
	controls.add_child(bar)
	var group := ButtonGroup.new()
	group.allow_unpress = true
	for title in ["待機","歩く","走る","全力疾走"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size = Vector2(80,40)
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = bar.get_child_count()==0
		bar.add_child(button)
		button.pressed.connect(func():
			button.button_pressed = true
			if gesture != "":
				gesture_menu.select(0)
				_set_gesture("")
			pace = button.get_index()
		)
	gesture_menu.add_item("しぐさ")
	for title in GESTURES.values(): gesture_menu.add_item(title)
	bar.add_child(gesture_menu)
	gesture_menu.item_selected.connect(func(index: int):
		if index == 0:
			bar.get_child(0).button_pressed = true
			_set_gesture("")
		else:
			if group.get_pressed_button(): group.get_pressed_button().button_pressed = false
			_set_gesture(GESTURES.keys()[index-1]))
	_label(controls,"ドラッグで回転    /    ホイールで拡大    /    右クリックで戻す    /    升目＝フィールドの1マス",13,Color("444855")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# Expressions are only tried on here, like the gestures: a saved character does not store one.
func _expression_page() -> void:
	var views := HBoxContainer.new()
	column.add_child(views)
	for view: Array in [["顔をアップ", 2.6, 0.], ["全身", 1., PITCH]]:
		var button := Button.new()
		button.text = view[0]
		button.custom_minimum_size.y = 38
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func():
			zoom = view[1]
			pivot.rotation.y = 0.
			pitch = view[2]
			_layout())
		views.add_child(button)
	expression_tour.text = "順番に再生"
	expression_tour.toggled.connect(func(_on: bool) -> void: expression_time = 0.)
	column.add_child(expression_tour)
	var grid := GridContainer.new()
	grid.columns = 2
	column.add_child(grid)
	var group := ButtonGroup.new()
	var labels := {"": "通常"}.merged(Expressions.labels())
	for id: String in labels:
		var button := Button.new()
		button.text = labels[id]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = id == ""
		button.custom_minimum_size.y = 36
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_color_override("font_pressed_color", ACCENT)
		button.pressed.connect(func():
			expression_tour.button_pressed = false
			set_expression(id))
		grid.add_child(button)
		expression_buttons[id] = button

func set_expression(id: String) -> bool:
	if not super.set_expression(id): return false
	expression_buttons[id].button_pressed = true
	return true

func _tour_expressions(delta: float) -> void:
	expression_time += delta
	if expression_time < EXPRESSION_SECONDS: return
	expression_time = 0.
	var ids := expression_buttons.keys()
	set_expression(ids[(ids.find(expression) + 1) % ids.size()])

func _set_gesture(id: String) -> void:
	gesture = id
	gesture_time = 0.
	pace = 0
	visual_pace = 0.0
	_change("pace", 0.)
	_change("blink", 0.)
	_change("mouth_shape", mouth)
	_change("brow_type", brow)
	_change("blush", 0.)
	_change("sweat", 0.)
	_change("weapon", weapon_index)

func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	height_label.text = "身長  %.1f cm" % (standing_height_m() * 100.)
	panel.position = Vector2(18,18)
	panel.size = Vector2(252,size.y-36)
	details.position = Vector2(panel.get_rect().end.x+12,18)
	details.size = Vector2(352,size.y-36)
	var sidebar := details.get_rect().end.x+18.
	var center := (size.x+sidebar)*.5
	controls.position = Vector2(center-controls.get_combined_minimum_size().x*.5,size.y-82)
	var height := 1.14+.33*(leg_ratio-combat.own_legs)+combat.torso_offset+combat.neck_offset
	# A weapon reaches well past the body (the greatsword stands over the head): pull back and look a little higher.
	var armed := 0. if combat.kind.is_empty() else 1.
	var span := (1.15 + .9 * maxf(combat.reach - 1.15, 0.)) * size_ratio()
	height *= size_ratio()
	if mounted:
		height += Horse.SIZE * Horse.SEAT - combat.HIP.y * leg_ratio * size_ratio()
		span = 1.70
	var headroom: float = guardians.headroom()
	camera.size = maxf((height+headroom+.30)*size.y/maxf(size.y-90,1.),span*size.y/maxf(size.x-sidebar,1.))*(1.+.25*armed)/zoom
	# Pulled back less than a larger orc grows, so that its size shows.
	camera.size *= pow(size_ratio(), -.25)
	# Orbit around the torso at normal zoom and the face at close range.
	var focus := lerpf((height+headroom)*(.5+.08*armed),height-(.33-.155*(head_scale-1.))*size_ratio(),clampf(zoom-1.,0.,1.))
	camera.rotation = Vector3(pitch, 0., 0.)
	var target := Vector3(0,focus,0)
	if guardians.close:
		target = guardians.guardian.global_position + Vector3.UP*guardians.guardian.height*.42
		camera.size = guardians.guardian.height*2.1/zoom
	camera.position = target + camera.basis * Vector3(-sidebar*.5*camera.size/size.y,-42.*camera.size/size.y,20.)
	ground.look(Vector3.ZERO, camera.size)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: zoom = minf(3.,zoom*1.12)
				MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(.4,zoom/1.12)
				MOUSE_BUTTON_RIGHT:
					guardians.close = false
					zoom = 1.
					pivot.rotation.y = 0
					pitch = PITCH
			_layout()
	if event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pivot.rotation.y += event.relative.x*.012
		pitch = clampf(pitch-event.relative.y*.009,-PI*.48,PI*.48)
		_layout()


func recipe() -> Dictionary:
	var settings := {}
	for key in fields:
		var field: Control = fields[key]
		if field is OptionButton: settings[key] = field.get_selected_id() if key == "stance" else field.selected
		if field is HSlider: settings[key] = field.value * 0.01
		if field is ColorPickerButton: settings[key] = field.color.to_html(false)
	return {"settings": settings, "sheathed": sheathe_button.button_pressed}

func apply_recipe(data: Dictionary) -> void:
	human_cut = -1
	gesture_menu.select(0)
	_set_gesture("")
	sheathe_button.set_pressed_no_signal(data.sheathed)
	stances = {Reference.MINI_WEAPONS.keys()[int(data.settings.weapon)]: int(data.settings.get("stance", 0))}
	for key in fields:
		if key == "stance": continue # picked with the weapon
		var field: Control = fields[key]
		var value: Variant = data.settings.get(key, "ffffff" if key == "horse_color" else GEAR_BASE if key == "gear_base" else ORC_SKIN if key == "orc_skin" else GEAR_TRIM if key == "gear_trim" else Horse.HAIR_COLOR if key in HORSE_COLORS else Stances.FACINGS.keys().find("front") if key == "facing" else 1. if key in ["body_scale", "ear_length", "eye_gap", "eye_height", "brow_gap", "brow_height"] else KINGDOM_CREST if key == "cloak_crest" else 1. if key == "guardian_size" else 0)
		if field is OptionButton:
			field.select(int(value))
			_change(key, int(value))
		elif field is HSlider:
			field.value = round(value * 100)
		elif field is ColorPickerButton:
			field.color = Color.html(value)
			_change(key, field.color)

func _process(delta: float) -> void:
	super._process(delta)
	if expression_tour.button_pressed: _tour_expressions(delta)
