extends SceneTree
## The staff's spells and the bow's magic arrows (scripts/magic): cast out in the field from the weapon in hand,
## through the SRPG battle's 魔法 / マジックアロー list, and granted to their bearers in the tactics battle's SkillDatabase.
## godot --headless --fixed-fps 60 --path . --script scripts/world_jrpg/verify_magic.gd
## Rendered frames: drop --headless and append -- --capture-dir=<dir>.
const SAMPLE = preload("res://samples/JRPGWorldSample2.tscn")
const SpellBook = preload("res://scripts/magic/spell_book.gd")
const MagicFx = preload("res://scripts/magic/magic_fx.gd")
const MagicZone = preload("res://scripts/magic/magic_zone.gd")
const StaffProp = preload("res://scripts/character_edit/fantasy_prop.gd")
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
	RenderingServer.render_loop_enabled = true
	for frame in 2: await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(capture_dir.path_join("magic_%s.png" % name))
	RenderingServer.render_loop_enabled = false

func wait_until(done: Callable, seconds := 20.0) -> bool:
	var waited := 0.0
	while not done.call() and waited < seconds:
		await process_frame
		waited += 1.0 / 60.0
	return done.call()

func effects(world: Node) -> Array:
	return world.get_children().filter(func(node: Node) -> bool: return node.get_script() in [MagicFx, MagicZone])

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	# Only the frames kept are drawn: a software renderer gets through them in minutes.
	if not capture_dir.is_empty(): RenderingServer.render_loop_enabled = false
	check(SpellBook.SPELLS.size() == 18, "Eighteen spells")
	check(SpellBook.staff().size() == 36 and SpellBook.staff().filter(SpellBook.is_centered).size() == 9 and SpellBook.staff().filter(SpellBook.is_zone).size() == 18, "And two domains for each of nine elements")
	check(SpellBook.arrows().size() == 24 and not SpellBook.arrows().any(SpellBook.heals), "Eight elements of arrows by one, three and seven, none healing")
	for volley in SpellBook.VOLLEYS:
		for count in range(1, volley.arrows + 1):
			var shares := range(count).map(func(index: int) -> int: return SpellBook.hits(volley, index, count))
			check(shares.reduce(func(sum: int, share: int) -> int: return sum + share) == volley.arrows and shares.min() > 0, "%d arrows shared among %d" % [volley.arrows, count])
	_check_tactics()
	await _check_support()
	var world := SAMPLE.instantiate()
	var lineup: Array[PackedScene] = []
	for kind in ["goblin", "wolf", "skeleton"]: lineup.append(load("res://scenes/characters/enemies/%s.tscn" % kind))
	world.field_enemies = lineup
	world.field_boss = null
	world.place_sparring_partner = true
	world.player_model = load("res://scenes/characters/tripo_roster/charcter003.tscn")
	root.add_child(world)
	await create_timer(1.0).timeout
	var player: Node3D = world.player

	# The field: magic comes and goes with the staff.
	world._on_weapon_selected("sword_shield")
	check(not player.has_magic() and not world.spell_panel.visible and not player.cast("fireball"), "No magic with a sword in hand")
	world._on_weapon_selected("staff")
	check(player.has_magic() and world.spell_panel.visible and world.spell_buttons.size() == 36, "The staff brings the spell panel")
	check(not player.cast("fire_arrow_1"), "The staff looses no arrows")
	world._choose_spell(0)
	world._unhandled_input(key(KEY_O))
	check(world.spell_index == 1, "O chooses the next spell")
	world._unhandled_input(key(KEY_U))
	check(world.spell_index == 0, "U chooses the one before")
	await _check_field(world, SpellBook.staff())
	await _check_limits(world)
	world._on_weapon_selected("bow")
	check(world.spell_panel.visible and world.spell_buttons.size() == 24 and not player.cast("fireball"), "The bow brings its arrows instead")
	await _check_field(world, SpellBook.arrows())
	world._on_weapon_selected("staff")
	await _check_battle(world, SpellBook.staff())
	world._on_weapon_selected("bow")
	await _check_battle(world, SpellBook.arrows())
	print("MAGIC: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)

## The support spells: found by id, landing once, over in 2 to 5 seconds, no magic circle in any of them.
func _check_support() -> void:
	check(SpellBook.SUPPORT.size() == 14 and SpellBook.SUPPORT.filter(func(spell: Dictionary) -> bool: return spell.support == "buff").size() == 8, "Eight blessings and six curses")
	for spell in SpellBook.SUPPORT:
		check(SpellBook.find(spell.id) == spell and spell not in SpellBook.all(), "%s: found by its id, in no weapon's list" % spell.name)
		var fx = MagicFx.cast(root, spell, Vector3.ZERO, Vector3.ZERO, 1.0)
		fx.set_process(false)
		var landed := [0]
		fx.landed.connect(func() -> void: landed[0] += 1)
		var circles: Array = fx._parts.filter(func(part: Dictionary) -> bool: return part.material.shader == MagicFx.Kit.GROUND and part.material.get_shader_parameter("kind") == MagicFx.Ground.SIGIL)
		var lasted := 0.0
		while not fx.is_queued_for_deletion() and lasted < 6.0:
			fx._process(1.0 / 60.0)
			lasted += 1.0 / 60.0
		check(landed[0] == 1 and lasted >= 2.0 and lasted <= 5.0 and circles.is_empty(), "%s: lands once and is over in %.1f s, without a circle" % [spell.name, lasted])
		await process_frame

func _check_field(world: Node3D, spells: Array[Dictionary]) -> void:
	var player: Node3D = world.player
	var target: Node3D = world.enemies[0]
	for index in spells.size():
		var spell := spells[index]
		var arrow := SpellBook.is_arrow(spell)
		await wait_until(func() -> bool: return target.can_take_hit() and effects(world).is_empty())
		target.hp = target.max_hp
		var away: Vector3 = (world.sparring_partner.position - target.position) * Vector3(1, 0, 1)
		player.position = target.position - away.normalized() * 4.0
		player.position.y = world._surface(player.position.x, player.position.z) + 0.05
		player.world_facing = away.normalized()
		await process_frame
		var struck := [0]
		var count := func(node: Node) -> void:
			if node.name.begins_with("DamageNumber"): struck[0] += 1
		world.child_entered_tree.connect(count)
		var released := [""]
		var on_release := func(id: String) -> void: released[0] = id
		player.spell_released.connect(on_release)
		world._choose_spell(index)
		world._unhandled_input(key(KEY_I))
		check(player.attacking and player.casting == spell.id, "%s: the explorer casts" % spell.name)
		if arrow: check(player._bow_shot()._spirits.size() == mini(spell.arrows, 3), "%s: arrows of light on the string" % spell.name)
		else: check(player._staff_prop().accent == SpellBook.glow(spell), "%s: the staff takes its color" % spell.name)
		await wait_until(func() -> bool: return released[0] != "", 3.0)
		var fx: Node = effects(world).back()
		check(released[0] == spell.id and not fx.has_landed, "%s leaves the weapon" % spell.name)
		if arrow: check(player._bow_shot()._flights.is_empty(), "%s: no wooden arrow flies" % spell.name)
		await wait_until(func() -> bool: return fx.has_landed, 3.0)
		await process_frame
		var healing_orb: bool = SpellBook.is_zone(spell) and SpellBook.heals(spell) and not SpellBook.is_centered(spell)
		if healing_orb:
			# It is set down ahead: whoever walks into it is healed by the next wave.
			struck[0] = 0
			player.position = fx._to + Vector3.UP * 0.05
			await wait_until(func() -> bool: return struck[0] > 0, 3.0)
		check(struck[0] > 0, "%s lands on %d target(s)" % [spell.name, struck[0]])
		await create_timer(0.12).timeout
		await shot("field_" + spell.id)
		if SpellBook.is_zone(spell):
			var before: int = struck[0]
			target.hp = target.max_hp
			check(await wait_until(func() -> bool: return struck[0] > before, 5.0), "%s strikes again while it stands" % spell.name)
			await shot("stands_" + spell.id)
			fx.dismiss()
		check(await wait_until(func() -> bool: return not player.attacking and effects(world).is_empty(), 5.0), "%s clears away" % spell.name)
		if arrow: check(player.casting == "" and player._bow_shot()._spirits.is_empty(), "%s: the bow is itself again" % spell.name)
		else: check(player.casting == "" and player._staff_prop().accent == StaffProp.GEMS.staff, "%s: the staff is itself again" % spell.name)
		player.spell_released.disconnect(on_release)
		world.child_entered_tree.disconnect(count)

## A domain closes by itself in its time, gives way to the next of its kind and is gone in SRPG mode.
func _check_limits(world: Node3D) -> void:
	var player: Node3D = world.player
	var at: Vector3 = player.position
	for spell in [SpellBook.find("fire_field"), SpellBook.find("fire_orb")]:
		var limit: int = world.ZONE_LIMIT[spell.zone]
		for count in limit + 1:
			world._open_zone(spell, at, 3.0)
			await create_timer(1.5).timeout
		var open: Array = world.zones.filter(func(zone) -> bool: return is_instance_valid(zone) and not zone.is_closing() and zone.spell.zone == spell.zone)
		check(open.size() == limit, "%s: %d at a time" % [spell.name, limit])
	check(await wait_until(func() -> bool: return effects(world).is_empty(), 14.0), "Domains close by themselves")
	world._open_zone(SpellBook.find("ice_orb"), at, 3.0)
	await create_timer(1.5).timeout
	world._set_srpg_mode(true)
	check(await wait_until(func() -> bool: return effects(world).is_empty(), 2.0), "SRPG mode closes them")
	world._set_srpg_mode(false)

func _check_battle(world: Node3D, spells: Array[Dictionary]) -> void:
	var title := "マジックアロー" if SpellBook.is_arrow(spells[0]) else "魔法"
	world._set_srpg_mode(true)
	var battle: Node = world.srpg_battle
	check(await wait_until(func() -> bool: return battle.state == "menu"), "The battle opens")
	var hero = battle.active
	check(hero.spells.size() == spells.size() and battle.hud.menu_rows[2].text.contains(title), "スキル is %s" % title)
	var foe = battle.units.filter(func(unit) -> bool: return unit.enemy)[0]
	foe.max_hp = 9999
	foe.hp = 9999
	for index in spells.size():
		var spell := spells[index]
		var heals := SpellBook.heals(spell)
		hero.acted = false
		hero.moved = false
		hero.mp = hero.max_mp
		hero.hp = 50
		hero.corner = battle._free_cell_near(foe.corner + Vector2i(-2 if SpellBook.is_centered(spell) else -3, 0), hero)
		battle._place(hero)
		battle._select(hero)
		battle.command = battle.SKILL
		battle._decide()
		check(battle.state == "spells" and battle.hud.menu_rows.size() == spells.size() and battle.hud.menu.get_combined_minimum_size().y < 620.0, "%s: the list opens and fits" % spell.name)
		battle.spell_index = index
		battle.hud.highlight_command(index)
		battle._paint()
		if index == 1:
			await create_timer(0.6).timeout
			await shot("srpg_list_" + spell.id)
		battle._decide()
		check(battle.state == "attack" and battle.cursor == (hero.corner if heals or SpellBook.is_centered(spell) else foe.corner), "%s: the cursor starts on its target" % spell.name)
		if index == 1:
			await create_timer(0.8).timeout
			await shot("srpg_aim_" + spell.id)
		var foe_hp: int = foe.hp
		battle._decide()
		check(hero.mp == hero.max_mp - spell.mp, "%s costs MP %d" % [spell.name, spell.mp])
		await wait_until(func() -> bool: return hero.hp > 50 or foe.hp < foe_hp, 6.0)
		await create_timer(0.15).timeout
		await shot("srpg_" + spell.id)
		check(hero.hp > 50 if heals else foe.hp < foe_hp, "%s %s" % [spell.name, "restores %d HP" % (hero.hp - 50) if heals else "deals %d" % (foe_hp - foe.hp)])
		check(await wait_until(func() -> bool: return battle.state == "menu", 6.0) and hero.acted, "%s uses up the action" % spell.name)
	# Out of MP: nothing to cast.
	hero.acted = false
	hero.mp = SpellBook.cheapest(spells) - 1
	battle._select(hero)
	check(not battle._enabled(battle.SKILL), "魔法 is closed without the MP")
	hero.mp = SpellBook.cheapest(spells)
	battle.spell_index = 1
	battle._open_spells()
	check(hero.spells[battle.spell_index].mp <= hero.mp, "Spells beyond the MP left are skipped")
	hero.mp = hero.max_mp
	battle.spell_index = 0
	var columns := SpellBook.columns(spells)
	battle._direction(Vector2i(0, 1))
	check(battle.spell_index == columns, "Down keeps to the column")
	battle._direction(Vector2i(1, 0))
	check(battle.spell_index == columns + 1, "Right goes to the next")
	battle._cancel()
	check(battle.state == "menu", "Cancel goes back to the commands")
	world._set_srpg_mode(false)

func _check_tactics() -> void:
	var skills := SkillDatabase.new()
	var equipment := EquipmentDatabase.new()
	root.add_child(skills)
	root.add_child(equipment)
	skills.equipment_database = equipment
	var unit := BattleUnit.new()
	unit.equipped_weapon_id = "wooden_staff"
	check(skills.get_skills_for_unit(unit).size() == 36, "Tactics battle: a staff grants the spells")
	unit.equipped_weapon_id = "short_bow"
	check(skills.get_skills_for_unit(unit).size() == 24, "Tactics battle: a bow grants its arrows")
	unit.team = "enemy"
	check(skills.get_skills_for_unit(unit).is_empty(), "Tactics battle: enemy archers have none")
	unit.team = "player"
	unit.equipped_weapon_id = "iron_sword"
	check(skills.get_skills_for_unit(unit).is_empty(), "Tactics battle: a sword does not")
	for spell in SpellBook.all():
		var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/admin/skills/%s.json" % spell.id))
		var skill := skills.get_skill(spell.id)
		check(record.name == skill.skill_name and int(record.power) == skill.power and int(record.apCost) == skill.ap_cost and int(record.minRange) == skill.min_range and int(record.maxRange) == skill.max_range and int(record.areaRadius) == skill.area_radius,
			"%s matches the admin master data" % spell.name)
	unit.free()
	skills.free()
	equipment.free()
