extends "res://scripts/world_jrpg/verify_riding.gd"
## Picks every weapon stance from the equipment panel of JRPGWorldSample2 as a mini character:
##   godot --headless --path . -s res://scripts/world_jrpg/verify_field_stances.gd
## -- --capture-dir=<dir> in a windowed run also saves pictures.

func pick(index: int) -> void:
	world.stance_menu.select(index)
	world.stance_menu.item_selected.emit(index)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	var Stances := preload("res://scripts/character_edit/mini_weapon_stances.gd")
	var recipe := mini_recipe("katana")
	recipe.recipe.settings.stance = Stances.ids().find("katana_high") if "katana_high" in Stances.ids() else Stances.ids().find(Stances.of("katana")[1])
	var saved: String = Stances.ids()[recipe.recipe.settings.stance]
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(0.5)
	await become(recipe)
	world.yaw = atan2(player.world_facing.x, player.world_facing.z) + 0.4
	world.distance = 3.5
	world.pitch = 0.25
	check(world.stance_row.visible and player.current_stance() == saved, "Starts in the stance saved with the character")
	for weapon: String in Stances.WEAPONS:
		world._on_weapon_selected(weapon)
		var ids: Array = Stances.of(weapon)
		check(world.stance_row.visible and world.stance_menu.item_count == ids.size() + 1, "%s offers %d stances and its own" % [weapon, ids.size()])
		for index in range(ids.size(), -1, -1):
			pick(index)
			await wait(0.45)
			var id: String = "" if index == 0 else ids[index - 1]
			check(player.mini.stance == id and player.mini._stance() == (Stances.STANCES[id] if id != "" else Stances.STANDARD.get(weapon, {})) and world.stance_menu.selected == index, "%s: %s" % [weapon, world.stance_menu.text])
			if id != "": await shot("stance_" + id)
		pick(1)
	var chosen: String = Stances.of("katana")[0]
	check(player.attack(), "Attacks out of a stance")
	var deadline := Time.get_ticks_msec() + 5000
	while player.attacking and Time.get_ticks_msec() < deadline: await process_frame
	await wait(0.1)
	check(not player.attacking and player.mini.state == "idle" and player.current_stance() == chosen, "and returns to it")
	world._on_sheathe_selected(true)
	check(not world.stance_row.visible, "No choice while the weapon is sheathed")
	world._on_sheathe_selected(false)
	check(world.stance_row.visible and player.current_stance() == chosen, "Drawn again in the same stance")
	world._on_weapon_selected("bow")
	check(player.current_stance() == Stances.of("bow")[0], "Each weapon remembers its own")
	world._on_weapon_selected("greatsword")
	pick(0)
	check(player.play_attack("cast_3_clip"), "The greatsword is planted by a skill")
	deadline = Time.get_ticks_msec() + 8000
	while player.attacking and Time.get_ticks_msec() < deadline: await process_frame
	check(player.mini.settled == "greatsword_planted" and world.stance_menu.selected == 0, "and stays so")
	# As a click on the entry already shown.
	world.stance_menu.get_popup().index_pressed.emit(0)
	check(player.mini.settled == "", "until the same stance is picked again")
	world._on_weapon_selected("none")
	check(not world.stance_row.visible, "Nothing to choose bare-handed")
	world._on_weapon_selected("katana")
	world._call_horse()
	await tap(KEY_E)
	check(player.is_riding() and not world.stance_row.visible, "Nor in the saddle")
	await tap(KEY_E)
	await wait(0.5)
	check(world.stance_row.visible and player.mini._stance() == Stances.STANCES[chosen], "Back in the stance on the ground")
	await become(player.SavedCharacter.Store.default_record())
	check(not world.stance_row.visible, "A standard body has no stances to pick")
	world.queue_free()
	await process_frame
	await process_frame
	print("FIELD STANCES: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
