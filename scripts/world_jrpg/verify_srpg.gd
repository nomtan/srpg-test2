extends SceneTree
## SRPG mode in JRPGWorldSample2 (F4): the explore HUD gives way to the battle screen, an ally moves
## and strikes through the command menu, the enemies take their turn, the camera turns
## freely with the direction keys following it, and leaving puts everything back.
## godot --headless --path . --script scripts/world_jrpg/verify_srpg.gd
## Rendered frames: drop --headless and append -- --capture-dir=<dir>.
const SAMPLE = preload("res://samples/JRPGWorldSample2.tscn")
var failed := false
var capture_dir := ""

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func shot(name: String) -> void:
	if capture_dir.is_empty(): return
	await create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(capture_dir.path_join("srpg_%s.png" % name))

func wait_for(battle: Node, states: Array, seconds := 20.0) -> bool:
	var waited := 0.0
	while not battle.state in states and waited < seconds:
		await process_frame
		waited += 1.0 / 60.0
	return battle.state in states

func press(key: Key, battle: Node) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	battle.handle_input(event)

## Holds `key` for 0.3 s; `now` flushes the press so that the very next frame sees it.
func hold(key: Key, now := false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		if now: Input.flush_buffered_events()
		if down: await create_timer(0.3).timeout
	await process_frame
	await process_frame

func hero_is_due(battle: Node) -> bool:
	return absf(battle.active.ap - 100.0) < 0.01 and battle.units.all(func(u) -> bool: return u.ap <= 100.0)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	var world := SAMPLE.instantiate()
	# The sample has one goblin, no ally and no armed explorer of its own.
	var lineup: Array[PackedScene] = []
	for kind in ["goblin", "goblin_axe", "goblin_longsword", "goblin_staff", "wolf", "grimm", "skeleton"]:
		lineup.append(load("res://scenes/characters/enemies/%s.tscn" % kind))
	world.field_enemies = lineup
	world.field_boss = null
	world.place_sparring_partner = true
	world.player_model = load("res://scenes/characters/standalone/test.tscn")
	root.add_child(world)
	await process_frame
	await create_timer(1.0).timeout
	var player_start: Vector3 = world.player.position
	var enemy_starts: Array = world.enemies.map(func(e: Node3D) -> Vector3: return e.position)
	world._set_srpg_mode(true)
	var battle: Node = world.srpg_battle
	check(not world.hud.visible and not world.field_weather.controls.visible, "SRPG mode hides the explore HUD and the weather panel")
	check(await wait_for(battle, ["menu"]), "The battle opens on the command menu")
	check(battle.units.size() == 2 + world.enemies.size(), "Explorer, sparring partner and every field enemy take part (%d)" % battle.units.size())
	check(battle.active.body == world.player and battle.hud.menu.visible, "The explorer is the first ally to act, with the menu beside it")
	check(hero_is_due(battle), "Its AP is full, nobody's is beyond that")
	check(battle.hud.menu_rows.size() == 5 and battle.hud.menu_rows[0].text.contains("移動"), "Menu: 移動 / 攻撃 / スキル / アイテム / 待機")
	await shot("menu")

	# 移動: walk to the free cell of the move range nearest the enemies.
	var hero = battle.active
	battle.command = battle.MOVE
	battle._decide()
	check(battle.state == "move" and battle.reach.size() > 1, "移動 shows the move range (%d cells)" % battle.reach.size())
	var goal: Vector2i = hero.corner
	var enemy_unit = battle.units[2]
	for corner: Vector2i in battle.reach:
		if battle._free_for(hero, corner) and battle._distance(corner, 1, enemy_unit.corner, enemy_unit.size) < battle._distance(goal, 1, enemy_unit.corner, enemy_unit.size):
			goal = corner
	battle._set_cursor(goal, true)
	await shot("move")
	battle._decide()
	check(await wait_for(battle, ["menu"]), "The explorer walks there and the menu comes back")
	check(hero.corner == goal and hero.moved and not battle._enabled(battle.MOVE), "It stands on the chosen cell and cannot move again (%s)" % [hero.corner])
	check(world.player.position.distance_to(battle._block_center(goal, 1)) < 0.2, "The explorer's body is on that cell")

	# 攻撃: stand it beside a goblin and strike.
	var spot: Vector2i = battle._free_cell_near(enemy_unit.corner + Vector2i.LEFT, hero)
	for direction: Vector2i in battle.DIRECTIONS:
		var cell: Vector2i = enemy_unit.corner + direction
		if battle._free_for(hero, cell):
			spot = cell
			break
	hero.corner = spot
	battle._place(hero)
	battle.command = battle.ATTACK
	battle._decide()
	check(battle.state == "attack" and battle.cursor == enemy_unit.corner, "攻撃 shows the attack range with the cursor on the goblin beside it")
	check(battle.hud.enemy_card.panel.visible and battle.hud.enemy_card.name.text == enemy_unit.name, "The targeted enemy's card shows")
	await shot("attack")
	var hp: int = enemy_unit.hp
	battle._decide()
	check(await wait_for(battle, ["menu", "enemy", "over"]), "The blow plays out")
	check(enemy_unit.hp < hp, "The goblin loses HP (%d -> %d)" % [hp, enemy_unit.hp])
	check(battle.active != hero and hero.ap < 60.0, "Moved and acted, its turn is over and cost it its AP (%.0f left)" % hero.ap)

	# Turns go by AP: whoever comes next is who the order along the top said, and enemies walk up in between.
	var before: Array = battle.units.map(func(u) -> Vector2i: return u.corner)
	var turns := {}
	var told := true
	while battle.actions < 24 and battle.state != "over":
		if not await wait_for(battle, ["menu", "over"], 60.0) or battle.state == "over": break
		# Everyone but the one who waits here takes the turn the order counts on, or a lighter one.
		var order: Array = battle.upcoming()
		told = told and order[0].unit == battle.active and order.size() == battle.ORDER_SHOWN
		turns[battle.active] = turns.get(battle.active, 0) + 1
		for unit in battle.units:
			if not unit.enemy: unit.hp = unit.max_hp
		var waiting = battle.active
		var ap: float = waiting.ap
		press(KEY_T, battle)
		check(waiting.ap >= ap - 40.0 - 0.01, "%s waits for 40 AP" % waiting.name)
	check(told, "The order along the top begins with the acting unit")
	check(turns.get(hero, 0) > 0 and turns.size() == 2, "Both allies come round again (%s)" % [turns.values()])
	var after: Array = battle.units.map(func(u) -> Vector2i: return u.corner)
	check(before != after, "Enemies walk toward the allies")
	check(await wait_for(battle, ["menu"], 60.0), "An ally's turn again")
	# Speed alone: with full turns all round, how often each acts.
	for unit in battle.units: unit.ap = 0.0
	var often := {}
	for entry: Dictionary in battle.upcoming(400): often[entry.unit] = often.get(entry.unit, 0) + 1
	var wolf = battle.units.filter(func(u) -> bool: return u.speed == 14)[0]
	var grimm = battle.units.filter(func(u) -> bool: return u.speed == 7)[0]
	check(absf(float(often[wolf]) / often[grimm] - 2.0) < 0.15, "Twice the speed, twice the turns (%d to %d)" % [often[wolf], often[grimm]])
	await shot("later")

	# Camera: 1-4 look along the grid diagonals, where "up" steps to the upper right.
	var ups := [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]
	for index in 4:
		world.set_srpg_quarter(index)
		check(absf(angle_difference(world.srpg_yaw, PI * (0.25 + 0.5 * index))) < 0.001 and world.srpg_grid_step(Vector2i.UP) == ups[index], "Camera angle %d" % index)
	# Any angle, both ways round: four distinct steps, each within 55 degrees of the pressed direction.
	var worst := 0.0
	var distinct := true
	for turn in [1.0, -1.0]:
		for i in 720:
			world.turn_srpg_camera(deg_to_rad(turn))
			var steps := {}
			for step: Vector2i in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
				var cell: Vector2i = world.srpg_grid_step(step)
				steps[cell] = true
				worst = maxf(worst, absf(Vector2(step).rotated(-world.srpg_yaw).angle_to(Vector2(cell))))
			distinct = distinct and steps.size() == 4
	check(distinct and worst < deg_to_rad(55.1), "The direction keys follow the view all the way round (worst %.1f deg)" % rad_to_deg(worst))
	# Wobbling about a diagonal does not flip them.
	world.set_srpg_quarter(0)
	var steady := true
	for turn in [5.0, -10.0, 10.0, -5.0]:
		world.turn_srpg_camera(deg_to_rad(turn))
		steady = steady and world.srpg_grid_step(Vector2i.UP) == Vector2i.UP
	check(steady, "Small turns about a diagonal keep the direction keys")
	# Facing the grid squarely, up goes up and right goes right on the real camera.
	world.turn_srpg_camera(-PI * 0.25)
	await create_timer(1.5).timeout
	check(absf(world.yaw - world.srpg_yaw) < 0.01, "The turn eases to its target")
	battle.state = "free"
	for step: Vector2i in [Vector2i.UP, Vector2i.RIGHT]:
		var from: Vector2i = battle.cursor
		battle._direction(step)
		var moved := Vector2(battle.cursor - from)
		var basis: Basis = world.camera.global_basis
		var seen := Vector2(moved.dot(Vector2(basis.x.x, basis.x.z)), moved.dot(Vector2(basis.z.x, basis.z.z).normalized()))
		check(seen.distance_to(Vector2(step)) < 0.05, "Squarely on, %s steps that way on screen" % step)
	battle.state = "menu"
	# E held turns the camera smoothly.
	var turned: float = world.srpg_yaw
	await hold(KEY_E)
	check(world.srpg_yaw > turned + 0.2, "Holding E turns the camera (%.2f rad)" % (world.srpg_yaw - turned))
	turned = world.srpg_yaw
	await create_timer(0.2).timeout
	check(is_equal_approx(world.srpg_yaw, turned), "Letting go stops it")
	# Turns go round the acting unit while it aims, round the cursor while that picks a destination or roams.
	var unit_at: Vector3 = battle.active.body.position + Vector3.UP
	var far: Vector2i = battle.active.corner + Vector2i(3, 2)
	var far_at: Vector3 = battle._block_center(far, 1) + Vector3.UP
	for aiming in ["move", "attack"]:
		battle.state = aiming
		battle._set_cursor(far, true)
		check(battle.focus_point().is_equal_approx(far_at), "%s: the view follows the cursor" % aiming)
		await hold(KEY_E)
		var pivot := far_at if aiming == "move" else unit_at
		check(battle.focus_point().is_equal_approx(pivot) and battle.cursor == far, "%s: turning goes round the %s, the cursor stays" % [aiming, "cursor" if aiming == "move" else "acting unit"])
	battle._set_cursor(far, true)
	press(KEY_2, battle)
	check(battle.focus_point().is_equal_approx(unit_at), "1-4 go round the acting unit too")
	for roaming in ["move", "free"]:
		battle.state = roaming
		battle.focus_target = unit_at
		battle._set_cursor(far, false)
		battle.mouse_at = Vector2(5, 5)
		battle.mouse_moved = true
		await hold(KEY_Q, true)
		check(battle.cursor == far and battle.focus_point().is_equal_approx(far_at), "%s: turning goes round a cursor the mouse placed" % roaming)
	await create_timer(1.0).timeout
	check(world.focus.distance_to(far_at) < 0.05, "The camera settles on that cursor")
	battle._cancel()
	check(battle.state == "menu" and battle.focus_point().is_equal_approx(unit_at), "Back in the menu the view returns to the unit")
	var near: float = world.distance
	world.zoom_srpg_camera(0.5)
	world.tilt_srpg_camera(0.3)
	await create_timer(0.1).timeout
	check(world.distance < near - 0.1 and world.distance > world.srpg_distance + 0.1, "Zoom eases in rather than jumping (%.2f -> %.2f of %.2f)" % [near, world.distance, world.srpg_distance])
	await create_timer(1.5).timeout
	check(absf(world.distance - world.srpg_distance) < 0.05, "Zoom settles on its target")
	check(absf(world.pitch - world.srpg_pitch) < 0.01 and world.pitch > world.SRPG_PITCH + 0.25, "Tilt raises the camera and settles (%.2f)" % world.pitch)
	await create_timer(0.5).timeout
	await shot("angle")

	world._set_srpg_mode(false)
	check(world.hud.visible and world.field_weather.controls.visible and world.mode == "explore", "Leaving restores the explore HUD")
	check(world.player.position.distance_to(player_start) < 0.05, "The explorer is back where SRPG mode began")
	await create_timer(4.0).timeout
	var home: Array = world.enemies.map(func(e: Node3D) -> bool: return e.position.distance_to(enemy_starts[world.enemies.find(e)]) < 0.2 and not e.is_dead())
	check(not home.has(false), "Every enemy is back on its spot, alive (%s)" % [home])
	check(not is_instance_valid(battle), "The battle frees itself")
	quit(1 if failed else 0)
