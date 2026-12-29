class_name SkillMenu
extends PanelContainer

signal skill_selected(skill: SkillData)
signal cancelled
@onready var list: VBoxContainer = $VBox/SkillList
@onready var description: Label = $VBox/Description

func _ready() -> void: $VBox/CancelButton.pressed.connect(func() -> void: cancelled.emit())

func open(unit: BattleUnit, skills: Array[SkillData]) -> void:
	for child in list.get_children(): child.queue_free()
	var first: Button = null
	# A staff's spells or a bow's arrows make the list long: columns keep it on screen.
	var holder: Container = list
	if skills.size() > 7:
		holder = GridContainer.new()
		(holder as GridContainer).columns = 4 if skills.size() > 30 else 3 if skills.size() > 20 else 2
		list.add_child(holder)
	for skill in skills:
		var button := Button.new()
		button.icon = skill.get_icon()
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 24)
		button.text = "%s  AP %d" % [skill.skill_name, skill.ap_cost]
		button.disabled = unit.ap < skill.ap_cost
		button.pressed.connect(func() -> void: skill_selected.emit(skill))
		button.mouse_entered.connect(func() -> void: description.text = "%s\n射程 %d-%d / 範囲 %d / AP %d" % [skill.skill_name, skill.min_range, skill.max_range, skill.area_radius, skill.ap_cost])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		holder.add_child(button)
		if not first and not button.disabled: first = button
	visible = true
	if first: first.grab_focus()

func close() -> void: visible = false
