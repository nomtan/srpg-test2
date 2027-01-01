extends Node3D
## The monster side of the edit screen (samples/JRPGCharacterEdit2.tscn): pick a monster, watch its moves and attacks,
## change its size and what it holds. Shares nothing with the character side (mini_editor.gd) but the switch between
## them. Another monster is one more entry in MONSTERS, plus its effects in monster_fx.gd and its scene in
## field_enemies of samples/JRPGWorldSample2.tscn (check_monster_editor.gd holds the two together).
signal leave

const ModeSwitch := preload("res://scripts/character_edit/edit_mode_switch.gd")
const MonsterFx := preload("res://scripts/monster_edit/monster_fx.gd")
const Floor := preload("res://scripts/character_edit/field_floor.gd")
const ACCENT := Color("f2cd99")
const MUTED := Color("a9adb8")
## scene: an enemy_character.gd scene, as placed on the field. yaw: how it first stands (degrees). view: width and
## height to keep in sight and shadow: half its footprint (metres).
## stances: how it can hold its weapon (enemy_character.gd stance), where there is more than one.
## race: the heading it stands under in the list, next to the others of its kind.
## attacks: [label, clip, note, how much wider the view opens]. fx: its own effects script, where monster_fx.gd is not it.
const ORC_WEAPONS := {"orc_staff": "髑髏の杖", "orc_hammer": "石の大槌", "orc_club": "棍棒", "orc_axe": "戦斧", "none": "なし"}
const ORC_BLOWS := [["振り下ろし", "attack", "通常攻撃。武器を肩の後ろへ振りかぶり、正面へ振り下ろす", 1.35],
	["横薙ぎ", "attack_sweep", "右へ大きくひねり、踏み込んで正面を左へ薙ぎ払う", 1.45],
	["叩きつけ", "attack_slam", "跳び上がって振りかぶり、地面へ叩きつけて衝撃波を放つ", 1.7],
	["スキル発動１", "attack_skill", "身をかがめて溜め、胸を張って咆哮", 1.6]]
const MONSTERS := {
	"boar": {"label": "猪", "scene": "res://scenes/characters/enemies/boar.tscn", "yaw": 58., "view": Vector2(2.5, 1.5), "shadow": Vector2(.45, .86),
		"attacks": [["突進", "attack_charge", "地面を掻いて溜め、高速で駆けて体当たり", 1.8], ["頭突き攻撃", "attack_headbutt", "軽く溜めて踏み込み、頭突きから牙を振り上げる", 1.55],
			["ステップ突進", "attack", "通常攻撃。ひと跳びして鼻先でぶつかる", 1.35]]},
	"goblin": {"label": "ゴブリン", "scene": "res://scenes/characters/enemies/goblin.tscn", "yaw": 42., "view": Vector2(2.2, 1.75), "shadow": Vector2(.55, .45),
		"attacks": [["通常攻撃", "attack", "右手の剣で斬りつける", 1.], ["横２段薙ぎ", "attack_sweep", "右から左、返す刀で左から右", 1.35],
			["３段突き", "attack_thrust", "素早く２回突き、溜めて踏み込み突き", 1.2], ["スキル発動１", "attack_skill", "低く構えて溜め、胸を張って咆哮", 1.4]],
		"weapons": {"scimitar": "曲刀", "hand_axe": "片手斧", "longsword": "ロングソード", "staff": "杖", "none": "なし"},
		"shields": {"round": "円盾", "kite": "カイトシールド", "none": "なし"}},
	"orc_mage": {"race": "オーク族", "label": "魔術師", "scene": "res://scenes/characters/enemies/orc_mage.tscn", "fx": preload("res://scripts/monster_edit/orc_mage_fx.gd"),
		"yaw": 24., "view": Vector2(2.6, 2.3), "shadow": Vector2(.62, .48),
		"attacks": [["杖の殴打", "attack", "通常攻撃。杖を肩の後ろへ振りかぶり、髑髏を正面へ叩きつける", 1.3],
			["炎弾", "attack_fire", "左手の炎を大きく燃え上がらせ、正面へ撃ち出す", 1.75],
			["亡者の呪い", "attack_curse", "杖を掲げて地面へ突き立て、周囲に亡者の炎を呼び起こす", 1.5],
			["スキル発動１", "attack_skill", "身をかがめて溜め、杖と左手を天へ掲げる", 1.6]],
		"stances": {"": "標準", "shoulder": "肩に担ぐ", "tilt": "前に傾ける"}, "weapons": ORC_WEAPONS},
	"orc_warrior1": {"race": "オーク族", "label": "戦士１", "scene": "res://scenes/characters/enemies/orc_warrior1.tscn", "fx": preload("res://scripts/monster_edit/orc_warrior_fx.gd"),
		"yaw": 24., "view": Vector2(2.6, 2.3), "shadow": Vector2(.62, .48), "attacks": ORC_BLOWS, "stances": {"": "標準", "shoulder": "肩に担ぐ"}, "weapons": ORC_WEAPONS},
	"orc_warrior2": {"race": "オーク族", "label": "戦士２", "scene": "res://scenes/characters/enemies/orc_warrior2.tscn", "fx": preload("res://scripts/monster_edit/orc_warrior_fx.gd"),
		"yaw": 24., "view": Vector2(2.6, 2.3), "shadow": Vector2(.62, .48), "attacks": ORC_BLOWS, "stances": {"": "標準", "shoulder": "肩に担ぐ"}, "weapons": ORC_WEAPONS},
	"orc_warrior3": {"race": "オーク族", "label": "戦士３", "scene": "res://scenes/characters/enemies/orc_warrior3.tscn", "fx": preload("res://scripts/monster_edit/orc_warrior_fx.gd"),
		"yaw": 24., "view": Vector2(2.6, 2.3), "shadow": Vector2(.62, .48), "attacks": ORC_BLOWS, "stances": {"": "標準", "shoulder": "肩に担ぐ"}, "weapons": ORC_WEAPONS},
	"orc_warrior4": {"race": "オーク族", "label": "戦士４", "scene": "res://scenes/characters/enemies/orc_warrior4.tscn", "fx": preload("res://scripts/monster_edit/orc_warrior_fx.gd"),
		"yaw": 24., "view": Vector2(3.1, 2.7), "shadow": Vector2(.80, .55), "attacks": ORC_BLOWS, "stances": {"": "標準", "shoulder": "肩に担ぐ"}, "weapons": ORC_WEAPONS},
	"bear_claude": {"label": "熊", "scene": "res://scenes/characters/enemies/bear_claude.tscn", "fx": preload("res://scripts/monster_edit/bear_claude_fx.gd"),
		"yaw": 48., "view": Vector2(2.6, 1.8), "shadow": Vector2(.53, .83),
		"attacks": [["通常攻撃", "attack", "右手を振りかぶって振り下ろす", 1.5],
			["両手叩きつけ", "attack_slam", "立ち上がって両手を振りかぶり、同時に振り下ろす", 1.95],
			["２段攻撃", "attack_double", "両手を振りかぶり、右手、左手の順に振り下ろす", 1.95],
			["スキル発動１", "attack_skill", "低く構えて溜め、立ち上がって両腕を広げ咆哮", 1.6]]},
	"golem": {"label": "ゴーレム", "scene": "res://scenes/characters/enemies/golem.tscn", "fx": preload("res://scripts/monster_edit/golem_fx.gd"),
		"yaw": 38., "view": Vector2(6.1, 4.6), "shadow": Vector2(1.6, 1.1),
		"attacks": [["通常攻撃", "attack", "右の拳を引き、踏み込んで正面へ突き出す", 1.3],
			["衝撃波", "attack_shockwave", "大きく振りかぶり、真下の地面へ拳を打ち込んで周囲へ衝撃波を放つ", 1.95],
			["連続衝撃波", "attack_stomp", "右足を振り上げて３回踏みつけ、そのたびに衝撃波を放つ", 2.05],
			["スキル発動１", "attack_skill", "身をかがめて溜め、胸を張って両腕を開く", 1.9]]},
	"chimera": {"label": "キメラ", "scene": "res://scenes/characters/enemies/chimera.tscn", "fx": preload("res://scripts/monster_edit/chimera_fx.gd"),
		"yaw": -22., "view": Vector2(9.1, 5.85), "shadow": Vector2(1.65, 2.8),
		"attacks": [["右手の攻撃", "attack", "通常攻撃。右手で右斜め上から左斜め下へ薙ぎ払い、右前方をまとめて攻撃する", 1.2],
			["左手の攻撃", "attack_left", "通常攻撃。左手で左斜め上から右斜め下へ薙ぎ払い、左前方をまとめて攻撃する", 1.2],
			["噛みつき", "attack_bite", "前へ踏み込み、獅子の口で噛みつく", 1.2],
			["ヤギの雄たけび", "attack_roar", "ヤギが首を引いて溜め、大きく叫んで周囲へ衝撃波を放つ", 1.65],
			["毒の霧", "attack_poison", "蛇が鎌首をもたげ、口から前方へ毒の霧を吐き出す", 1.65],
			["スキル発動１", "attack_skill", "低く構えて溜め、立ち上がって翼を広げ、３つの頭で咆哮", 1.4]]},
	"zaifer": {"label": "Zaifer", "scene": "res://scenes/characters/enemies/zaifer.tscn", "fx": preload("res://scripts/monster_edit/zaifer_fx.gd"),
		"yaw": 32., "view": Vector2(7.6, 6.0), "shadow": Vector2(1.25, .95), "stances": {"": "標準", "shoulder": "肩に担ぐ"},
		"attacks": [["横薙ぎ", "attack", "右へ大きく振りかぶり、踏み込んで正面を左へ薙ぎ払う", 1.45],
			["横２段薙ぎ", "attack_sweep", "右から左へ薙ぎ払い、返す刀で踏み込みながら左から右へ", 1.45],
			["三連突き", "attack_thrust", "素早く２回突き、大きく引いて深く踏み込み突き", 1.3],
			["スキル発動１", "attack_skill", "剣を抱えて身をかがめ、胸を張って両腕を広げ咆哮", 1.35],
			["スキル発動２", "attack_skill2", "低く溜め、剣を振り上げて天へ掲げる", 2.15]]},
	"zaifer2": {"label": "Zaifer 第２形態", "scene": "res://scenes/characters/enemies/zaifer2.tscn", "fx": preload("res://scripts/monster_edit/zaifer2_fx.gd"),
		"yaw": 28., "view": Vector2(22.5, 11.5), "shadow": Vector2(3.4, 3.2),
		"attacks": [["右手の薙ぎ払い", "attack", "右の爪を大きく振りかぶり、右側から中心線まで地面を薙ぎ払う。右半分の範囲攻撃", 1.5],
			["左手の薙ぎ払い", "attack_left", "左の大鎌を大きく振りかぶり、左側から中心線まで地面を薙ぎ払う。左半分の範囲攻撃", 1.5],
			["ギャリック砲", "attack_beam", "のけぞって口に力を溜め、正面へ極太の光線を放つ。直線の範囲攻撃", 1.75]]},
}
const MOVES := [["待機", "idle"], ["歩く", "walk"], ["走る", "run"]]
const REACTIONS := [["ガード", "guard"], ["被弾", "hit"], ["ダウン", "death"]]
## Seconds a clip's last pose stays before the next thing plays.
const REST := .35
const LIE := 1.4

var monsters := {} # id -> its scene, kept once shown
var id := ""
var monster: Node3D
var move := "idle"
var clip := "idle" # what is playing: the move, or an attack / reaction
var repeat := false
var speed := 1.
var pivot := Node3D.new()
var camera := Camera3D.new()
var ground := Floor.new(1., .34)
var layer := CanvasLayer.new()
var panel := PanelContainer.new()
var details := PanelContainer.new()
var controls := VBoxContainer.new()
var column: VBoxContainer
var now_playing: Label
var list_buttons := {}
var clip_buttons := {}
var move_buttons := {}
var zoom := 1.
var pitch := -.24
var dragging := false
var follow := Vector3.ZERO # in the pivot's space, so turning the view turns about the monster
var room := 1.
var _wait := 0.


func _ready() -> void:
	add_child(pivot)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 60.
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("d9dade")
	pivot.add_child(ground)
	_ui()
	get_viewport().size_changed.connect(_frame)
	show_monster(MONSTERS.keys()[0])


## Shows or puts away the whole screen; put away, nothing of it runs.
func set_active(on: bool) -> void:
	visible = on
	layer.visible = on
	dragging = false
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if on: camera.make_current()


func show_monster(next: String) -> void:
	if monster:
		monster.hide()
		monster.process_mode = Node.PROCESS_MODE_DISABLED
	id = next
	if not monsters.has(id): monsters[id] = _bring(id)
	monster = monsters[id]
	monster.show()
	monster.process_mode = Node.PROCESS_MODE_INHERIT
	for key: String in list_buttons: list_buttons[key].set_pressed_no_signal(key == id)
	ground.stand(monster.footprint, monster.footprint_tail)
	ground.bury(monster.rooted)
	_fill_details()
	if not has_clip(move): move = "idle"
	for entry: Array in MOVES: move_buttons[entry[1]].visible = has_clip(entry[1])
	_reset_view()
	play_move(move)


func _bring(which: String) -> Node3D:
	var made: Node3D = load(MONSTERS[which].scene).instantiate()
	pivot.add_child(made)
	made.get_node("NameLabel").hide()
	for entry: Array in MOVES:
		for stance: String in MONSTERS[which].get("stances", {"": ""}):
			var kept: String = entry[1] + ("" if stance.is_empty() else "_" + stance)
			if made.animation_player.has_animation(kept): made.animation_player.get_animation(kept).loop_mode = Animation.LOOP_LINEAR
	var player: AnimationPlayer = made.animation_player
	player.animation_finished.connect(func(done: StringName) -> void:
		if monster == made: _wait = LIE if String(done).begins_with("death") else REST)
	var fx: Node3D = MONSTERS[which].get("fx", MonsterFx).new()
	fx.name = "Fx"
	made.get_node("Model").add_child(fx)
	fx.setup(made, which)
	return made


func has_clip(which: String) -> bool:
	return monster.animation_player.has_animation(which)


func play_move(which: String) -> void:
	move = which
	_play(which)


## Holds its weapon that way from here on, in every clip.
func take_stance(which: String) -> void:
	monster.stance = which
	_play(move)


## An attack or a reaction: once, then back to the move (again and again with くり返し).
func play_once(which: String) -> void:
	_play(which)


func _play(which: String) -> void:
	clip = which
	_wait = 0.
	monster.animation_player.speed_scale = speed
	# A move eases in from the end of an attack; an attack starts sharply.
	monster.play_animation(which, .2 if which == move else .08)
	for entry: Array in MOVES: move_buttons[entry[1]].set_pressed_no_signal(entry[1] == which)
	for key: String in clip_buttons: clip_buttons[key].set_pressed_no_signal(key == which)
	now_playing.text = _note(which)


func _note(which: String) -> String:
	for entry: Array in MONSTERS[id].attacks:
		if entry[1] == which: return entry[2]
	return ""


func _process(delta: float) -> void:
	if _wait > 0.:
		_wait -= delta * speed
		if _wait <= 0.: _play(clip if repeat else move)
	var wider := 1.
	for entry: Array in MONSTERS[id].attacks:
		if entry[1] == clip: wider = entry[3]
	room = lerpf(room, wider, 1. - exp(-6. * delta))
	var body := _body()
	# A little behind the body, so a charge is seen to pull away.
	follow = follow.lerp(body, 1. - exp(-7. * delta))
	ground.shade(body, MONSTERS[id].shadow * monster.scale.x)
	_frame()


## Over which spot of the floor the body is.
func _body() -> Vector3:
	var skeleton: Skeleton3D = monster.skeleton
	var hips := skeleton.find_bone("Hips")
	var moved := skeleton.get_bone_global_pose(hips).origin - skeleton.get_bone_global_rest(hips).origin
	var at := pivot.global_basis.inverse() * (skeleton.global_basis * moved)
	return Vector3(at.x, 0, at.z)


func _reset_view() -> void:
	zoom = 1.
	pitch = -.24
	pivot.rotation.y = deg_to_rad(MONSTERS[id].yaw)
	follow = Vector3.ZERO
	room = 1.
	_frame()


func _frame() -> void:
	if monster == null: return
	var size := get_viewport().get_visible_rect().size
	panel.position = Vector2(18, 18)
	panel.size = Vector2(252, size.y - 36)
	details.position = Vector2(panel.get_rect().end.x + 12, 18)
	details.size = Vector2(352, size.y - 36)
	var sidebar := details.get_rect().end.x + 18.
	controls.position = Vector2((size.x + sidebar) * .5 - controls.get_combined_minimum_size().x * .5, size.y - 82)
	var grown: float = monster.scale.x
	var view: Vector2 = MONSTERS[id].view * maxf(grown, .6)
	camera.size = maxf((view.y + .35) * size.y / maxf(size.y - 100., 1.), view.x * size.y / maxf(size.x - sidebar, 1.)) * room / zoom
	camera.rotation = Vector3(pitch, 0, 0)
	var target := pivot.basis * follow + Vector3.UP * view.y * .42
	# Behind everything in sight, also where a giant's attack comes toward it.
	var back := maxf(20., view.x * 2.6)
	camera.far = back * 3.
	camera.position = target + camera.basis * Vector3(-sidebar * .5 * camera.size / size.y, -30. * camera.size / size.y, back)
	ground.look(follow, camera.size)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT: dragging = event.pressed
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: zoom = minf(3., zoom * 1.12)
				MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(.4, zoom / 1.12)
				MOUSE_BUTTON_RIGHT: _reset_view()
	if event is InputEventMouseMotion and dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pivot.rotation.y += event.relative.x * .012
		pitch = clampf(pitch - event.relative.y * .009, -PI * .48, 0.)


# --- The panels --------------------------------------------------------------------------------

func _label(parent: Control, caption: String, size := 16, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, height: float, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.toggle_mode = true
	button.add_theme_color_override("font_pressed_color", ACCENT)
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


func _ui() -> void:
	add_child(layer)
	var back := StyleBoxFlat.new()
	back.bg_color = Color("262932")
	back.set_corner_radius_all(18)
	back.set_content_margin_all(20)
	for side: PanelContainer in [panel, details]:
		side.add_theme_stylebox_override("panel", back)
		layer.add_child(side)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	panel.add_child(stack)
	var mode := ModeSwitch.new()
	mode.setup(true)
	mode.picked.connect(func(_monsters: bool) -> void: leave.emit())
	stack.add_child(mode)
	_label(stack, "MONSTER   /   01", 14, ACCENT)
	_label(stack, "モンスターエディット", 17)
	stack.add_child(HSeparator.new())
	var group := ButtonGroup.new()
	var race := ""
	for key: String in MONSTERS:
		var kin: String = MONSTERS[key].get("race", "")
		if kin != race and not kin.is_empty(): _label(stack, kin, 15, ACCENT)
		race = kin
		var parent: Control = stack
		if not kin.is_empty():
			parent = MarginContainer.new()
			parent.add_theme_constant_override("margin_left", 16)
			stack.add_child(parent)
		var button := _button(parent, "%02d    %s" % [list_buttons.size() + 1, MONSTERS[key].label], 48, show_monster.bind(key))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.button_group = group
		list_buttons[key] = button
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	details.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	# Clear of the scroll bar.
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_right", 14)
	scroll.add_child(margin)
	margin.add_child(column)
	layer.add_child(controls)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_child(bar)
	for entry: Array in MOVES:
		var button := _button(bar, entry[0], 40, play_move.bind(entry[1]))
		button.custom_minimum_size.x = 96
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		move_buttons[entry[1]] = button
	_label(controls, "ドラッグで回転    /    ホイールで拡大    /    右クリックで戻す    /    升目＝フィールドの1マス", 13, Color("444855")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _section(title: String) -> void:
	column.add_child(HSeparator.new())
	_label(column, title, 15, ACCENT)


func _row(title: String, field: Control) -> void:
	var row := HBoxContainer.new()
	column.add_child(row)
	_label(row, title).custom_minimum_size.x = 112
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size.y = 36
	row.add_child(field)


func _percent(title: String, low: int, high: int, start: float, changed: Callable) -> void:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 5
	slider.value = roundf(start * 100.)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := HBoxContainer.new()
	box.add_child(slider)
	var number := _label(box, "%d%%" % slider.value, 14, ACCENT)
	number.custom_minimum_size.x = 45
	slider.value_changed.connect(func(value: float) -> void:
		number.text = "%d%%" % value
		changed.call(value * .01))
	_row(title, box)


func _pick(title: String, options: Dictionary, current: String, changed: Callable) -> void:
	var menu := OptionButton.new()
	for key: String in options: menu.add_item(options[key])
	menu.select(options.keys().find(current))
	menu.item_selected.connect(func(index: int) -> void: changed.call(options.keys()[index]))
	_row(title, menu)


func _fill_details() -> void:
	for old in column.get_children():
		column.remove_child(old)
		old.queue_free()
	clip_buttons.clear()
	var info: Dictionary = MONSTERS[id]
	_label(column, (info.get("race", "") + "　" + info.label).lstrip("　"), 23, ACCENT)
	if info.has("stances"):
		_section("構え")
		var ways := HBoxContainer.new()
		column.add_child(ways)
		var only := ButtonGroup.new()
		for key: String in info.stances:
			var way := _button(ways, info.stances[key], 40, take_stance.bind(key))
			way.button_group = only
			way.set_pressed_no_signal(key == monster.stance)
	_section("攻撃アニメーション")
	for entry: Array in info.attacks: clip_buttons[entry[1]] = _button(column, entry[0], 44, play_once.bind(entry[1]))
	now_playing = _label(column, "", 13, MUTED)
	now_playing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	now_playing.custom_minimum_size.y = 38
	_section("リアクション")
	var row := HBoxContainer.new()
	column.add_child(row)
	for entry: Array in REACTIONS: clip_buttons[entry[1]] = _button(row, entry[0], 38, play_once.bind(entry[1]))
	_section("再生")
	var again := CheckButton.new()
	again.text = "くり返し再生"
	again.button_pressed = repeat
	again.toggled.connect(func(on: bool) -> void: repeat = on)
	column.add_child(again)
	_percent("再生速度", 10, 150, speed, func(value: float) -> void:
		speed = value
		monster.animation_player.speed_scale = value)
	_section("見た目")
	_percent("大きさ", 50, 200, monster.scale.x, func(value: float) -> void: monster.scale = Vector3.ONE * value)
	if info.has("weapons"): _pick("武器", info.weapons, monster.weapon_id, func(key: String) -> void: monster.set_weapon(key))
	if info.has("shields"): _pick("盾", info.shields, monster.shield_id, func(key: String) -> void: monster.set_shield(key))
