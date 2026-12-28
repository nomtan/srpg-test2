extends SceneTree
## The area attacks of Zaifer's second form (JRPGWorldSample2's boss) in SRPG mode: which cells each strikes, which one it
## picks, that it announces it and it falls after so many turns on whoever is there then, and that the field is left as it was.
## godot --headless --path . --script scripts/world_jrpg/verify_srpg_boss.gd
## Pictures: drop --headless and append -- --capture-dir=<dir>.
var failed := 0
var capture_dir := ""
var world: Node
var battle: Node
var boss
var hero
var partner

func _initialize() -> void: _go.call_deferred()

func check(good: bool, what: String) -> void:
	print("PASS: " if good else "FAIL: ", what)
	if not good: failed += 1

func shot(title: String) -> void:
	if capture_dir.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_dir.path_join("boss_%s.png" % title))

## The cell `left` and `ahead` of the boss's middle (as in AREA_ATTACKS).
func cell(left: int, ahead: int) -> Vector2i:
	var area: Rect2i = battle._area(boss)
	var front := Vector2(boss.facing)
	return Vector2i((Vector2(area.position) + Vector2(area.size) * 0.5 + Vector2(front.y, -front.x) * (left + 0.5) + front * (ahead + 0.5)).floor())

func stand(unit, at: Vector2i) -> void:
	unit.corner = at
	unit.hp = unit.max_hp
	battle._place(unit)

func blow(clip: String) -> Dictionary:
	return boss.areas.filter(func(entry: Dictionary) -> bool: return entry.clip == clip)[0]

func _go() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	var nobody: Array[PackedScene] = []
	world.field_enemies = nobody
	world.place_sparring_partner = true
	root.add_child(world)
	await create_timer(1.0).timeout
	var body: Node3D = world.enemies[0]
	var front: Vector3 = body.global_basis.z
	world.player.position = body.position + front * 12.0
	world._set_srpg_mode(true)
	battle = world.srpg_battle
	while battle.state != "menu": await process_frame
	boss = battle.units.filter(func(u) -> bool: return u.body == body)[0]
	hero = battle.units[0]
	partner = battle.units[1]
	check(Vector3(boss.facing.x, 0, boss.facing.y).dot(front) > 0.99, "It faces %s" % boss.facing)
	battle.state = "busy"
	battle.hud.hide_menu()

	# Its cells, against the model's own sides.
	var sides := {"attack": -1.0, "attack_left": 1.0}
	for clip: String in sides:
		var cells: Dictionary = battle._blow_cells(boss, blow(clip))
		check(cells.size() == 64 - 25 and cells.keys().all(func(at: Vector2i) -> bool:
			var here: Vector3 = body.to_local(battle._block_center(at, 1))
			return here.x * sides[clip] > 0.0 and here.z > 0.0), "%s: the front half on that hand's side (%d cells)" % [clip, cells.size()])
	var beam: Dictionary = battle._blow_cells(boss, blow("attack_beam"))
	check(beam.size() == 4 * 13 and beam.keys().all(func(at: Vector2i) -> bool:
		var here: Vector3 = body.to_local(battle._block_center(at, 1))
		return absf(here.x) < 3.0 and here.z > 7.5), "The beam: a line straight ahead (%d cells)" % beam.size())
	# How far the drawn beam goes, against its cells.
	var fx: Node3D = boss.fx
	body.play_animation("attack_beam", 0.0)
	body.animation_player.seek(2.0, true)
	var tip: float = (fx._mouth().z + fx.BEAM) * 14.0 / 1.5
	check(absf(tip - 18.0) < 1.0, "Drawn, it ends %.1f cells from the middle" % tip)
	body.play_animation("idle", 0.0)

	# [explorer, partner, clip expected, who is struck]
	var cases := [
		[cell(-6, 6), cell(6, 6), ["attack", "attack_left"], 1, "one on each side"],
		[cell(-7, 1), cell(-4, 7), ["attack"], 2, "both on its right"],
		[cell(7, 1), cell(4, 7), ["attack_left"], 2, "both on its left"],
		[cell(1, 17), cell(-1, 6), ["attack_beam"], 2, "both ahead"],
	]
	for case: Array in cases:
		stand(hero, case[0])
		stand(partner, case[1])
		var picked: Dictionary = battle._best_blow(boss)
		check(picked.get("clip", "") in case[2], "%s: it picks %s" % [case[4], picked.get("name", "nothing")])
		var cells: Dictionary = battle._blow_cells(boss, picked)
		var meant := [hero, partner].filter(func(u) -> bool: return cells.has(u.corner))
		check(meant.size() == case[3], "%s: %d on its cells" % [case[4], meant.size()])
		var mp: int = boss.mp
		var view: float = world.srpg_distance
		battle.active = boss
		battle._announce(boss, picked)
		await create_timer(1.5).timeout
		await shot(picked.clip + "_warning")
		while battle.follow: await process_frame
		check(hero.hp == hero.max_hp and partner.hp == partner.max_hp and boss.mp == mp - picked.mp and boss.charge.count == picked.after, "%s: announced, %d turns ahead, nobody is hurt yet" % [case[4], picked.after])
		# The partner walks out from under the last one.
		if case == cases[-1]:
			stand(partner, cell(5, 7))
			meant = [hero]
		battle._release(boss)
		await create_timer(battle.AREA_LEAD + picked.struck + 0.1).timeout
		await shot(picked.clip + "_blow")
		for unit in [hero, partner]: check((unit.hp < unit.max_hp) == (unit in meant), "%s: %s %d / %d" % [case[4], unit.name, unit.hp, unit.max_hp])
		while battle.follow: await process_frame
		check(boss.charge.is_empty() and world.srpg_distance == view and battle.follow_offset == Vector3.ZERO and body.animation_player.current_animation == "idle", "%s: the view and the boss go back" % case[4])
	boss.mp = 0
	check(battle._best_blow(boss).get("clip", "") in ["attack", "attack_left"], "Without MP it sweeps")

	# Behind it no area reaches: the plain blow, only from beside it.
	stand(hero, cell(0, -6))
	stand(partner, cell(0, -12))
	check(battle._best_blow(boss).is_empty(), "Behind it no area reaches")
	await battle._enemy_act(boss)
	check(hero.hp < hero.max_hp and partner.hp == partner.max_hp and boss.charge.is_empty(), "It strikes the one beside it there")
	var danger: Dictionary = battle._danger_cells()
	check(danger.has(cell(7, 1)) and danger.has(cell(-7, 1)) and not danger.has(cell(1, 17)), "The danger view has the sweeps, and no beam without MP")

	# In turns: announced, then counted down by whoever acts, and falling where the order said it would.
	for clip: String in ["attack_beam", "attack"]:
		boss.mp = 60 if clip == "attack_beam" else 0
		stand(hero, cell(0, 9) if clip == "attack_beam" else cell(-3, 7))
		stand(partner, cell(1, 8) if clip == "attack_beam" else cell(-4, 7))
		boss.ap = 100.0
		hero.ap = 20.0
		partner.ap = 0.0
		battle.state = "enemy"
		battle._next_turn()
		while battle.state != "menu": await process_frame
		check(not boss.charge.is_empty() and boss.charge.blow.clip == clip and absf(boss.ap - 30.0) < 0.01, "In turns: it announces %s for 70 AP" % clip)
		await create_timer(0.6).timeout
		await shot("turns_" + clip)
		# The allies step aside, then wait it out.
		var count: int = boss.charge.count
		var passed := 0
		while not boss.charge.is_empty():
			var order: Array = battle.upcoming()
			var falls := order.find_custom(func(entry: Dictionary) -> bool: return not entry.blow.is_empty())
			check(falls == boss.charge.count and order[falls].unit == boss, "%d turns to go, and the order shows it in place %d" % [boss.charge.count, falls])
			stand(battle.active, cell(0, -12) if battle.active == hero else cell(1, -12))
			passed += 1
			battle._end_unit()
			while battle.state != "menu": await process_frame
		check(passed == count and hero.hp == hero.max_hp and partner.hp == partner.max_hp, "%s falls after %d turns, on nobody" % [clip, passed])
	# Leaving in the middle of a blow.
	boss.mp = 60
	battle.state = "busy"
	stand(hero, cell(0, 9))
	await battle._announce(boss, blow("attack_beam"))
	battle._release(boss)
	await create_timer(1.5).timeout
	world._set_srpg_mode(false)
	await create_timer(0.5).timeout
	check(not is_instance_valid(fx) and body.animation_player.current_animation == "idle", "Left halfway, the boss is as it was")

	# Felled with a blow announced: it never falls.
	world._set_srpg_mode(true)
	battle = world.srpg_battle
	while battle.state != "menu": await process_frame
	boss = battle.units.filter(func(u) -> bool: return u.body == body)[0]
	hero = battle.units[0]
	partner = battle.units[1]
	boss.mp = 0
	stand(hero, cell(-3, 7))
	stand(partner, cell(-4, 7))
	battle.state = "busy"
	await battle._announce(boss, blow("attack"))
	battle._hit(hero, boss, 9999)
	check(boss.charge.is_empty() and battle._check_end(), "Felled, what it announced comes to nothing")
	print("Boss: ", "passed" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)
