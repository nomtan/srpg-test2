extends HBoxContainer
## キャラクター | モンスター, at the top of the left panel of both edit screens (mini_editor.gd, monster_editor.gd).
signal picked(monsters: bool)
const ACCENT := Color("f2cd99")


func setup(monsters: bool) -> void:
	add_theme_constant_override("separation", 6)
	for entry: Array in [["キャラクター", false], ["モンスター", true]]:
		var here: bool = entry[1] == monsters
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size.y = 40
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.button_pressed = here
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_pressed_color", ACCENT)
		button.pressed.connect(func() -> void:
			# Each screen keeps showing its own side; the other screen has the other one pressed.
			button.set_pressed_no_signal(here)
			if not here: picked.emit(entry[1]))
		add_child(button)
