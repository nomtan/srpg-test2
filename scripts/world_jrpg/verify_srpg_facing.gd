extends SceneTree
## SRPG mode facing in JRPGWorldSample2: units look where they walk, and turn to whoever struck them.
## Run for an edit screen's mini and standard character as the explorer, and for a plain scene.
## godot --headless --path . --script scripts/world_jrpg/verify_srpg_facing.gd
## One explorer only (to run them side by side): append -- --kind=mini | standard | scene.
## Rendered frames: drop --headless and append -- --capture-dir=<dir>.
const SAMPLE = preload("res://samples/JRPGWorldSample2.tscn")
const Saved := preload("res://scripts/character_edit/saved_character.gd")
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
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(capture_dir.path_join("facing_%s.png" % name))

## An edited explorer's face looks along the +Z of the model it wraps; everyone else's along Model's.
func front(unit) -> Vector3:
	var node: Node3D = unit.visual.model if unit.visual is Saved else unit.visual.get_node_or_null("Model")
	return (node if node else unit.visual).global_basis.z.normalized()

func looks_at(unit, to: Vector3) -> bool:
	to.y = 0.0
	return front(unit).dot(to.normalized()) > 0.99

func run() -> void:
	var kinds: Array = ["mini", "standard", "scene"]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kind="): kinds = [arg.get_slice("=", 1)]
		if arg.begins_with("--capture-dir="): capture_dir = arg.get_slice("=", 1)
	for kind: String in kinds:
		await check_explorer(kind)
	quit(1 if failed else 0)

func check_explorer(kind: String) -> void:
	var world := SAMPLE.instantiate()
	world.place_sparring_partner = true
	if kind == "scene":
		world.player_model = load("res://scenes/characters/standalone/test.tscn")
	else:
		var record: Dictionary = Saved.Store.default_record()
		for project in [false, true]:
			for title in Saved.Store.list_names(kind, project):
				record = Saved.Store.read(Saved.Store.path_for(kind, title, project))
		check(record.kind == kind, "%s: a saved character to test with" % kind)
		world.player_model = world._saved_scene("", record)
	root.add_child(world)
	await create_timer(1.0).timeout
	world._set_srpg_mode(true)
	var battle: Node = world.srpg_battle
	while battle.state != "menu": await process_frame
	battle.state = "busy"
	battle.hud.hide_menu()
	var hero = battle.units[0]
	var partner = battle.units[1]
	var goblin = battle.units[2]
	for unit in [hero, partner, goblin]:
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			var path: Array[Vector2i] = [unit.corner, unit.corner + step]
			battle._walk(unit, path)
			await create_timer(0.2).timeout
			check(looks_at(unit, Vector3(step.x, 0, step.y)), "%s: %s looks %s while walking there" % [kind, unit.name, step])
			if unit == hero: await shot("%s_walk_%d_%d" % [kind, step.x, step.y])
			await create_timer(0.4).timeout
	# Struck from each side while looking away: turns to the attacker.
	for pair in [[goblin, hero], [goblin, partner], [hero, goblin]]:
		var attacker = pair[0]
		var target = pair[1]
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
			target.hp = target.max_hp
			attacker.corner = target.corner + step
			battle._place(attacker)
			var from: Vector3 = attacker.body.position - target.body.position
			battle._face(target, target.body.position - from)
			await process_frame
			await process_frame
			check(looks_at(target, -from), "%s: %s starts with its back turned" % [kind, target.name])
			await battle._strike(attacker, target, false)
			check(looks_at(attacker, -from), "%s: %s looks at its target" % [kind, attacker.name])
			check(looks_at(target, from), "%s: %s struck from %s turns there" % [kind, target.name, step])
			if target == hero: await shot("%s_hit_%d_%d" % [kind, step.x, step.y])
	world._set_srpg_mode(false)
	await create_timer(3.5).timeout
	world.queue_free()
	await process_frame
