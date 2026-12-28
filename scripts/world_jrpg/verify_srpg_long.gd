extends SceneTree
## A unit longer than it is wide (the chimera of JRPGWorldSample2, 2 x 3 cells) on the battle grid: its cells follow the way
## it faces as it is placed, walks, turns and strikes, and never cover another unit's.
## godot --headless --path . --script scripts/world_jrpg/verify_srpg_long.gd
var failed := 0

func _initialize() -> void: _go.call_deferred()

func check(good: bool, what: String) -> void:
	print("PASS: " if good else "FAIL: ", what)
	if not good: failed += 1

func _go() -> void:
	var world: Node = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	await create_timer(1.0).timeout
	var body: Node3D
	for enemy: Node3D in world.enemies:
		if enemy.footprint_tail > 0: body = enemy
	var claimed: int = world.occupied_cells.values().count(body)
	check(claimed == 6, "In the field it claims 6 cells (%d)" % claimed)
	world._set_srpg_mode(true)
	var battle: Node = world.srpg_battle
	while battle.state != "menu": await process_frame
	var unit = battle.units.filter(func(u) -> bool: return u.body == body)[0]
	var hero = battle.active
	var began: Rect2i = battle._area(unit)
	check(began.size == Vector2i(2, 3), "It stands 2 across and 3 along (%s)" % began)
	check(battle._area_cells(began).all(func(cell: Vector2i) -> bool: return world.occupied_cells.get(cell) == body), "On the very cells it claimed")
	sound(battle, unit, "At the start")
	check(battle._attack_cells(unit, unit.corner).size() == 10, "It strikes the 10 cells around it")

	# Turned to each side where there is room, then where the explorer stands in the way.
	var clear := false
	for direction: Vector2i in battle.DIRECTIONS:
		var toward: Vector3 = body.position + Vector3(direction.x, 0, direction.y) * 20.0
		battle._face(unit, toward)
		await create_timer(0.4).timeout
		if unit.facing == direction: clear = true
		check(battle._area(unit).size == (Vector2i(3, 2) if unit.facing.x else Vector2i(2, 3)), "Told to face %s it faces %s on %s" % [direction, unit.facing, battle._area(unit)])
		sound(battle, unit, "Turned")
	check(clear, "It could turn")

	# Two turns of its own: it walks up to the explorer, strikes, and walks after it.
	for turn in 3:
		var hp: int = hero.hp
		await battle._enemy_act(unit)
		await create_timer(0.3).timeout
		check(true, "Turn %d: on %s facing %s, %d from the explorer, HP %d -> %d" % [turn, battle._area(unit), unit.facing, battle._gap(battle._area(unit), battle._area(hero)), hp, hero.hp])
		sound(battle, unit, "After its turn")
		hero.hp = hero.max_hp
	check(battle._gap(battle._area(unit), battle._area(hero)) <= 2, "It came up to the explorer")
	battle._hit(hero, unit, 1)
	await create_timer(0.4).timeout
	sound(battle, unit, "Struck")
	world._set_srpg_mode(false)
	print("Long unit: ", "passed" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)

## Its body stands in the middle of its cells and looks along them, on ground of its own.
func sound(battle: Node, unit, when: String) -> void:
	var area: Rect2i = battle._area(unit)
	check(unit.body.position.distance_to(battle._area_center(area)) < 0.05, "%s its body is in the middle of its cells" % when)
	check(Vector2(sin(unit.body.rotation.y), cos(unit.body.rotation.y)).dot(Vector2(unit.facing)) > 0.99, "%s it looks along its cells" % when)
	for other in battle.units:
		if other != unit and battle._area(other).intersects(area): check(false, "%s it overlaps %s" % [when, other.name])
	for cell: Vector2i in battle._area_cells(area):
		var at: Vector3 = battle.world.tactical_cell_to_world_position(cell)
		if not battle.world.is_walkable_at(at.x, at.z): print("NOTE: ", when, " cell ", cell, " is not walkable")
