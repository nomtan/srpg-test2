extends "res://scripts/world_jrpg/verify_riding.gd"
## Picks every expression from the panel of JRPGWorldSample2 as a mini character:
##   godot --headless --path . -s res://scripts/world_jrpg/verify_field_expressions.gd
## -- --capture-dir=<dir> in a windowed run also saves pictures.

func worn(key: String) -> Variant:
	return player.model.model.materials[0].get_shader_parameter(key)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	var Expressions := preload("res://scripts/character_edit/mini_expressions.gd")
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(1.0)
	await become(mini_recipe("staff"))
	await wait(0.5)
	var panel: Control = world.expression_panel
	check(panel.visible and world.expression_buttons.size() == Expressions.LIST.size() + 1, "Offers every expression and the plain face")
	check(world.expression_buttons[""].button_pressed, "Starts with the plain face")
	for other: Control in world.hud.get_children():
		if other != panel and other.visible:
			check(not other.get_global_rect().intersects(panel.get_global_rect()), "Clear of %s %s" % [other.name, other.get_global_rect()])
	check(not world.field_weather.controls.get_global_rect().intersects(panel.get_global_rect()) if world.field_weather.controls is Control else true, "Clear of the weather panel")
	await shot("expression_far")
	world._view_face()
	for id: String in world.expression_buttons:
		world.expression_buttons[id].pressed.emit()
		var look := Expressions.uniforms(id)
		var lit: Array = world.expression_buttons.keys().filter(func(key: String) -> bool: return world.expression_buttons[key].button_pressed)
		check(player.model.model.expression == id and worn("ex_mouth") == look.ex_mouth and lit == [id], "Makes the face: %s" % world.expression_buttons[id].text)
		if id in ["", "joy", "fury", "crying"]:
			await wait(0.3)
			await shot("expression_" + (id if id != "" else "plain"))
	# Talking moves the mouth alone, over any face.
	check(world.talk_buttons.keys() == ["", "normal", "shout"] and world.talk_buttons[""].button_pressed, "Offers the ways of talking, silent at first")
	check(world.talk_row.get_index() == world.expression_grid.get_index() + 1 and world.sit_row.get_index() == world.talk_row.get_index() + 1, "Between the expressions and the sitting poses")
	for id: String in ["normal", "shout"]:
		world._on_expression_selected("joy" if id == "normal" else "anger")
		world.talk_buttons[id].pressed.emit()
		var mouths := {}
		for i in 40:
			await wait(0.05)
			mouths[worn("ex_mouth")] = true
			if i in [2, 5, 8]: await shot("talk_%s_%d" % [id, i])
		var look := Expressions.uniforms(player.expression)
		check(mouths.size() >= 4 and not mouths.has(look.ex_mouth) and world.talk_buttons[id].button_pressed, "Talks: %s, %d mouths" % [world.talk_buttons[id].text, mouths.size()])
		check(look.keys().all(func(key: String) -> bool: return key == "ex_mouth" or worn(key) == look[key]), "The rest of the face stays")
	world._on_weapon_selected("katana")
	check(player.talk == "shout" and player.model.model.talk == "shout", "Goes on with another weapon")
	world._on_talk_selected("")
	check(worn("ex_mouth") == Expressions.uniforms("anger").ex_mouth, "The mouth of the expression comes back")
	world._on_talk_selected("normal")
	world._on_weapon_selected("staff")
	world._on_expression_selected("anger")
	world._on_talk_selected("")
	world._on_weapon_selected("katana")
	check(player.model.model.expression == "anger" and worn("ex_mouth") == Expressions.uniforms("anger").ex_mouth and world.expression_buttons["anger"].button_pressed, "Keeps it with another weapon")
	await become(mini_recipe("bow"))
	check(player.expression == "" and player.talk == "" and world.expression_buttons[""].button_pressed, "Another character starts with its own face")
	await become(player.SavedCharacter.Store.default_record())
	check(not panel.visible, "A standard body has no expressions to pick")
	world.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
