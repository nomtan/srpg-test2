extends SceneTree
## Rides the horse of JRPGWorldSample2 with real key input:
##   godot --headless --path . -s res://scripts/world_jrpg/verify_riding.gd
## A window also takes the real keyboard and stick, which move the explorer too; a windowed run with
## -- --capture-dir=<dir> also saves pictures.
var failed := false
var directory := ""
var world: Node3D
var player: Node3D

func check(condition: bool, message: String) -> void:
	if condition: print("PASS: ", message)
	else:
		failed = true
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("run")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func tap(code: Key) -> void:
	key(code, true)
	await wait(0.05)
	key(code, false)
	await wait(0.1)

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func shot(label: String) -> void:
	if directory.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("riding_%s.png" % label))

## The first rideable (or not) character of the roster, a mini one in the given weapon.
func become(recipe: Dictionary) -> void:
	var scene: PackedScene = world._saved_scene("res://verify.json", recipe)
	world.character_roster = [scene] as Array[PackedScene]
	await tap(KEY_V)

func mini_recipe(weapon: String) -> Dictionary:
	var Mini := preload("res://scripts/character_edit/mini_model.gd")
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	var data: Dictionary = editor.recipe()
	editor.free()
	data.settings.weapon = Mini.Reference.WARDROBE.weapon.keys().find(weapon)
	data.settings.horse_color = "c08050"
	return {"version": 1, "name": "騎手", "kind": "mini", "recipe": data}

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	var rider := mini_recipe("sword_shield")
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(1.0)
	await become(rider)
	world.distance = 6.0
	var horse: Node3D = world.horse
	check(player.can_ride(), "A mini character can ride")
	check(horse.position.distance_to(player.position) < 2.6, "The horse waits beside the start")
	check(absf(horse.position.y - world._surface(horse.position.x, horse.position.z)) < 0.1, "It stands on the ground")
	check(world.prompt_text.text.contains("馬に乗る"), "The prompt offers the ride")
	check((horse.material.get_shader_parameter("tint") as Color).is_equal_approx(Color.html("c08050")), "It wears the character's colours")
	check(player.current_weapon() == "sword_shield", "Starts armed")
	await shot("beside")

	key(KEY_E, true)
	await wait(0.15)
	await shot("hop")
	key(KEY_E, false)
	await wait(0.5)
	check(player.is_riding() and player.position.distance_to(horse.position) < 0.2, "E gets on")
	var rider_model: Node3D = player.model.model
	check(rider_model.pivot.global_position.y > horse.global_position.y + 0.5, "Sits up in the saddle")
	check(player.current_weapon() == "sword_shield" and rider_model.combat.kind == "", "The weapon is put away and remembered")
	await shot("seated")
	await tap(KEY_J)
	await tap(KEY_G)
	check(not player.attacking and not player.guarding, "No attack or guard in the saddle")

	for step: Array in [["walk", KEY_D, false, 1], ["gallop", KEY_D, true, 3], ["back", KEY_A, true, 3]]:
		var start: Vector3 = player.position
		key(step[1], true)
		if step[2]: key(KEY_SHIFT, true)
		await wait(1.0)
		var way: Vector3 = (player.position - start) * Vector3(1, 0, 1)
		check(way.length() > 3.0, "%s covers %.1f m in a second" % [step[0], way.length()])
		check(rider_model.pace == step[3], "%s has its own gait (%d)" % [step[0], rider_model.pace])
		check(horse.global_position.distance_to(player.position) < 0.5, "The horse carries the rider")
		check(horse.global_basis.z.normalized().dot(way.normalized()) > 0.75, "It faces the way it goes")
		await shot(step[0])
		key(step[1], false)
		key(KEY_SHIFT, false)
		await wait(0.3)

	player.set_weapon("staff")
	await wait(0.2)
	check(player.is_riding() and player.current_weapon() == "staff" and not player.has_magic(), "Another weapon is taken along without getting off")

	var place := horse.global_position
	await tap(KEY_E)
	await wait(0.6)
	check(not player.is_riding() and player.position.distance_to(place) > 0.9, "E gets off beside the horse")
	check(horse.global_position.distance_to(place) < 0.05, "The horse stays there")
	check(player.current_weapon() == "staff" and player.has_magic(), "The weapon is back in hand")
	check(player.model.model.pivot.position.is_zero_approx(), "Feet back on the ground")
	await shot("off")

	# On foot the horse is solid, but there is a way out.
	var side: Vector3 = (player.position - horse.position) * Vector3(1, 0, 1)
	var near: Vector3 = horse.position + side.normalized() * 0.85
	check(not world._can_walk(near - side.normalized() * 0.1, near) and world._can_walk(near + side.normalized() * 0.1, near), "On foot the horse blocks the way in, not out")

	world.travel_to(Vector2(214, 838))
	check(horse.position.distance_to(player.position) < 2.6, "Fast travel brings the horse")
	horse.position += Vector3(40, 0, 0)
	await tap(KEY_E)
	check(not player.is_riding(), "Out of reach, E does nothing")
	await tap(KEY_F)
	check(horse.position.distance_to(player.position) < 2.6, "F calls it back")
	await tap(KEY_E)
	check(player.is_riding(), "Gets on again")
	world.travel_to(Vector2(150, 300))
	await wait(0.1)
	check(player.is_riding() and horse.position.distance_to(player.position) < 0.2, "Fast travel in the saddle")

	await tap(KEY_F4)
	await wait(1.0)
	check(world.mode == "srpg" and not player.is_riding() and not horse.visible, "Battles are fought on foot, the horse out of sight")
	await tap(KEY_F4)
	await wait(0.5)
	check(world.mode == "explore" and horse.visible, "It is back after the battle")

	await tap(KEY_F)
	await tap(KEY_E)
	check(player.is_riding(), "In the saddle for the switch")
	await become(player.SavedCharacter.Store.default_record())
	await wait(0.2)
	check(not player.is_riding() and player.position.distance_to(horse.position) > 0.9, "A body that cannot ride ends up beside the horse")
	check(world.prompt_text.text == world.NO_RIDER, "and is told so")
	await tap(KEY_E)
	check(not player.is_riding() and player.model.visible, "and stays on foot")

	world.queue_free()
	await process_frame
	await process_frame
	print("RIDING: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
