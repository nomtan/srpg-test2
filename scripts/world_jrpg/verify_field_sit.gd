extends "res://scripts/world_jrpg/verify_riding.gd"
## Sits in JRPGWorldSample2 with real key input and the pose menu, as a mini character and as a standard one:
##   godot --headless --path . -s res://scripts/world_jrpg/verify_field_sit.gd
## -- --capture-dir=<dir> in a windowed run also saves pictures.

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(1.0)
	for weapon: String in ["", "sword_shield", "staff"]:
		await become(mini_recipe(weapon))
		var worn := weapon if weapon != "" else "none"
		check(player.current_weapon() == worn, "Mini with %s" % worn)
		await tap(KEY_C)
		check(player.posture == "down" and player.mini_sit == "sit_cross", "C sits down")
		await wait(1.0)
		check(player.posture == "seated" and world.sit_menu.text == "あぐら", "Seated, the menu shows the pose")
		check(player.mini.kind == "" and player.current_weapon() == worn, "The weapon is put away and remembered")
		await tap(KEY_J)
		await tap(KEY_G)
		await tap(KEY_I)
		check(not player.attacking and not player.guarding and player.posture == "seated", "No attack, guard or spell while seated")
		await tap(KEY_C)
		check(player.mini_sit == "sit_seiza" and player.posture == "seated", "C again changes the pose")
		var at: Vector3 = player.position
		# To and fro, clear of the barrels beside the road.
		var way := KEY_A if weapon == "sword_shield" else KEY_D
		key(way, true)
		await wait(0.2)
		check(player.posture == "up" and player.position == at, "Moving stands up first")
		await wait(1.2)
		key(way, false)
		check(player.posture == "" and player.position.distance_to(at) > 0.5, "Then walks off")
		await wait(0.4)
		check(player.mini.kind == weapon, "The weapon is back in hand")
		check(player.attack() == (weapon != ""), "Attacks again when armed")
		await wait(2.5)
	# Every pose of the menu, changed without standing up.
	world.distance = 5.0
	world.yaw = atan2(player.world_facing.x, player.world_facing.z) + 0.5
	world.pitch = 0.25
	for index in range(1, world.sit_menu.item_count):
		world.sit_menu.select(index)
		world.sit_menu.item_selected.emit(index)
		var id: String = world.sit_menu.get_item_metadata(index)
		var before := Vector3.INF
		var jump := 0.0
		for frame in 60:
			await process_frame
			var head: Vector3 = player.mini.output.get("chest", Transform3D.IDENTITY) * Vector3(0, .64, 0)
			if before != Vector3.INF: jump = maxf(jump, head.distance_to(before))
			before = head
		await wait(0.9)
		check(player.current_sit() == id and player.posture == "seated" and world.sit_menu.selected == index, "Sits: %s (largest step %.3f)" % [world.sit_menu.text, jump])
		await shot("sit_" + id)
	world.sit_menu.item_selected.emit(0)
	await wait(1.2)
	check(player.posture == "" and player.current_weapon() == "staff" and player.mini.kind == "staff", "The menu stands up too")
	await shot("sit_risen")
	await tap(KEY_X)
	check(player.mini_sit == "sit_long", "X stretches the legs out")
	await tap(KEY_C)
	check(player.posture == "up", "C on the way down turns back up")
	await wait(1.2)
	await tap(KEY_C)
	await wait(1.0)
	world._on_weapon_selected("katana")
	check(player.posture == "" and player.mini.kind == "katana", "Another weapon ends the sitting")
	await tap(KEY_C)
	await wait(1.0)
	player.stand_now()
	check(player.posture == "" and player.sword_combat != null and player.mini.kind == "katana", "stand_now gives the weapon back")
	for other: Control in world.hud.get_children():
		if other != world.expression_panel and other.visible:
			check(not other.get_global_rect().intersects(world.expression_panel.get_global_rect()), "The panel stays clear of %s" % other.name)
	var record: Dictionary = player.SavedCharacter.Store.default_record().duplicate(true)
	record.recipe.wardrobe.weapon = "none"
	await become(record)
	check(not world.expression_panel.visible and player.can_sit, "An unarmed standard body can sit")
	await tap(KEY_C)
	await wait(1.4)
	check(player.posture == "seated", "It sits down with C")
	await shot("sit_standard")
	world.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
