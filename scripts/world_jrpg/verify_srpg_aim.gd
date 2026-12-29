extends SceneTree
## Aiming in SRPG mode: while a range shows, the cursor keeps to its cells by mouse and by key, and whoever would be
## struck (or healed) from there stands in a focus ring as wide as all its cells.
## godot --headless --path . --script scripts/world_jrpg/verify_srpg_aim.gd
## Pictures: drop --headless and append -- --capture-dir=<dir>.
const SpellBook = preload("res://scripts/magic/spell_book.gd")
var failed := 0
var capture_dir := ""
var world: Node
var battle: Node
var hero

func _initialize() -> void: _go.call_deferred()

func check(good: bool, what: String) -> void:
	print("PASS: " if good else "FAIL: ", what)
	if not good: failed += 1

func shot(title: String) -> void:
	if capture_dir.is_empty(): return
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture_dir.path_join("aim_%s.png" % title))

func rings() -> int:
	return world.terrain_material.get_shader_parameter("grid_focus_count")

func ring() -> Vector4:
	return world.terrain_material.get_shader_parameter("grid_focus")[0]

## The pointer over the middle of `cell`, moved or clicked.
func point(cell: Vector2i, click := false) -> void:
	var at: Vector2 = world.camera.unproject_position(battle._block_center(cell, 1))
	if battle._pick(at) != cell: check(false, "The pointer finds %s (%s)" % [cell, battle._pick(at)])
	var event: InputEventMouse
	if click:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = true
	else: event = InputEventMouseMotion.new()
	event.position = at
	battle.handle_input(event)
	await process_frame
	await process_frame

## Every cell the direction keys lead to from the cursor.
func walked() -> Dictionary:
	var began: Vector2i = battle.cursor
	var seen := {began: true}
	var frontier: Array[Vector2i] = [began]
	while not frontier.is_empty():
		var at: Vector2i = frontier.pop_front()
		for step: Vector2i in battle.DIRECTIONS:
			battle.cursor = at
			battle._direction(step)
			if not seen.has(battle.cursor):
				seen[battle.cursor] = true
				frontier.append(battle.cursor)
	battle._set_cursor(began, true)
	return seen

func open(command: int) -> void:
	hero.moved = false
	hero.acted = false
	battle._select(hero)
	battle.command = command
	battle._decide()

func _go() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	var lineup: Array[PackedScene] = []
	for kind in ["grimm", "goblin"]: lineup.append(load("res://scenes/characters/enemies/%s.tscn" % kind))
	world.field_enemies = lineup
	world.field_boss = null
	world.place_sparring_partner = true
	root.add_child(world)
	await create_timer(1.0).timeout
	world._set_srpg_mode(true)
	battle = world.srpg_battle
	while battle.state != "menu": await process_frame
	hero = battle.units[0]
	hero.spells = []
	hero.reach = 1
	var partner = battle.units[1]
	var grimm = battle.units[2]
	check(grimm.size == 3, "The foe takes 3 x 3 cells")

	# 移動, with the partner standing in the range.
	partner.corner = battle._free_cell_near(hero.corner + Vector2i(1, 0), partner)
	battle._place(partner)
	open(battle.MOVE)
	await create_timer(1.5).timeout
	var cells: Dictionary = battle._selectable()
	check(cells.size() > 4 and not cells.has(partner.corner), "移動: %d cells to choose from, not the partner's" % cells.size())
	var keyed := walked()
	check(cells.has_all(keyed.keys()) and keyed.size() == cells.size(), "移動: the keys reach all of them and nothing else (%d)" % keyed.size())
	var inside: Vector2i = cells.keys()[2]
	await point(inside)
	check(battle.cursor == inside, "移動: the pointer moves the cursor in the range")
	await point(partner.corner)
	check(battle.cursor == inside, "移動: not onto the partner")
	await point(hero.corner + Vector2i(hero.move + 1, 0))
	check(battle.cursor == inside, "移動: nor out of the range")
	await point(hero.corner + Vector2i(hero.move + 1, 0), true)
	check(battle.cursor == inside and battle.state == "move", "移動: a click out there does nothing")
	check(rings() == 0, "移動: no focus ring")

	# 攻撃, beside the middle of the big foe's side.
	partner.corner = battle._free_cell_near(hero.corner + Vector2i(-8, 0), partner)
	battle._place(partner)
	for spot: Vector2i in [Vector2i(-1, 1), Vector2i(3, 1), Vector2i(1, -1), Vector2i(1, 3)]:
		if battle._free_for(hero, grimm.corner + spot):
			hero.corner = grimm.corner + spot
			break
	battle._place(hero)
	battle._face(hero, grimm.body.position)
	open(battle.ATTACK)
	await create_timer(1.5).timeout
	cells = battle._selectable()
	var touched: Vector2i = battle.cursor
	check(cells.size() == 4 and cells.has(touched) and battle._occupant(touched) == grimm, "攻撃: the cursor starts on the foe's cell in reach")
	var middle: Vector3 = battle._area_center(battle._area(grimm))
	var drawn := ring()
	check(rings() == 1 and Vector2(drawn.x, drawn.y).distance_to(Vector2(middle.x, middle.z)) < 0.01 and drawn.w == 0.0, "攻撃: a red ring round it")
	check(battle._area_cells(battle._area(grimm)).all(func(cell: Vector2i) -> bool:
		var at: Vector3 = battle._block_center(cell, 1)
		return Vector2(at.x, at.z).distance_to(Vector2(drawn.x, drawn.y)) < drawn.z), "攻撃: with all its cells inside")
	await shot("attack_foe")
	keyed = walked()
	check(cells.has_all(keyed.keys()) and keyed.size() == 4, "攻撃: the keys go round the cells in reach")
	var away: Vector2i = hero.corner * 2 - touched
	await point(away)
	check(battle.cursor == away and rings() == 0, "攻撃: no ring from a cell without a foe")
	await shot("attack_empty")
	battle._decide()
	check(battle.state == "attack", "攻撃: and nothing to strike there")
	await point(hero.corner + (away - hero.corner) * 3)
	check(battle.cursor == away, "攻撃: the pointer does not leave the range")
	battle._set_cursor(touched, true)
	check(rings() == 1, "攻撃: back on the foe the ring returns")
	battle._cancel()
	check(battle.state == "menu" and rings() == 0, "Cancelled, the ring goes")
	open(battle.ATTACK)
	var hp: int = grimm.hp
	battle._decide()
	check(battle.state == "busy" and rings() == 0, "Struck, the ring goes")
	while battle.state == "busy": await process_frame
	check(grimm.hp < hp, "And the foe is hurt")

	# Magic: a spell on an area rings everyone it strikes, healing in green; a volley no more than its arrows.
	var goblin = battle.units[3]
	battle.state = "busy"
	goblin.corner = battle._free_cell_near(grimm.corner + Vector2i(-1, -1), goblin)
	battle._place(goblin)
	hero.spells = SpellBook.all().filter(func(entry: Dictionary) -> bool: return entry.id in ["fire_area", "cure"])
	hero.mp = 99
	for entry: Dictionary in hero.spells:
		hero.hp = 50
		battle.spell_index = hero.spells.find(entry)
		open(battle.SKILL)
		battle._decide()
		check(battle.state == "attack" and battle._selectable().has(battle.cursor), "%s: the cursor starts in the range" % entry.name)
		check(rings() > 0 and ring().w == (1.0 if SpellBook.heals(entry) else 0.0), "%s: %d ring(s) in its color" % [entry.name, rings()])
		await create_timer(0.3).timeout
		await shot(entry.id)
		battle._cancel()
		check(rings() == 0, "%s: back in the list the ring goes" % entry.name)
	var volley: Dictionary = {"arrows": 1, "range": 6, "radius": 2, "power": 1.0, "element": "fire", "mp": 1}
	check(battle._spell_struck(hero, volley, grimm.corner).size() == 1 and battle._spell_targets(hero, volley, grimm.corner).size() >= 1, "One arrow, one target")

	# Nobody in reach: the cursor is in the range all the same.
	battle.state = "busy"
	hero.spells = []
	hero.corner = battle._free_cell_near(partner.corner + Vector2i(-3, 0), hero)
	battle._place(hero)
	open(battle.ATTACK)
	check(battle._selectable().has(battle.cursor) and rings() == 0, "Nobody in reach: the cursor starts beside the unit, without a ring")
	battle._cancel()
	battle._cancel()
	var from: Vector2i = battle.cursor
	battle._direction(Vector2i.UP)
	check(battle.state == "free" and battle.cursor != from, "Roaming, the cursor goes anywhere")
	world._set_srpg_mode(false)
	check(rings() == 0, "Left, no ring stays")
	print("Aim: ", "passed" if failed == 0 else "%d FAILED" % failed)
	quit(1 if failed else 0)
