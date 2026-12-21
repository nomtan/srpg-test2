extends SceneTree
## Walks JRPGWorldSample4 with real key input as the three-heads-tall base body.
## Run it --headless: a window also takes the real keyboard and stick, which move the explorer too.
## --capture-dir=<dir> (windowed run) also saves pictures.
var failed := false
var directory := ""
var world: Node3D

func check(condition: bool, message: String) -> void:
	if condition: print("PASS: ", message)
	else:
		failed = true
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func shot(label: String) -> void:
	if directory.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("mini_%s.png" % label))

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	world = load("res://samples/JRPGWorldSample4.tscn").instantiate()
	root.add_child(world)
	await wait(1.0)
	var player: Node3D = world.player
	check(player.model.character_id == "base_mini_male", "Starts as the male base body")
	check(is_zero_approx(player.model.pace), "Stands still at first")
	if not directory.is_empty():
		for layer in world.find_children("*", "CanvasLayer", true, false): layer.hide()
		# Clear of the character row and the enemies.
		player.position = Vector3(1086, world._surface(1086, 2035) + 0.05, 2035)
		world.distance = 5.0
		world._focus_player()
		world._update_camera()
	await wait(0.3)
	await shot("idle")
	for step: Array in [["male", KEY_S, false], ["male", KEY_D, true], ["female", KEY_A, false]]:
		if step[0] == "female" and player.model.character_id != "base_mini_female":
			key(KEY_V, true)
			key(KEY_V, false)
			await wait(0.2)
			check(player.model.character_id == "base_mini_female", "V switches to the female base body")
		var start: Vector3 = player.position
		key(step[1], true)
		if step[2]: key(KEY_SHIFT, true)
		await wait(0.8)
		var model: Node3D = player.model
		var phase: float = model.phase
		check(player.position.distance_to(start) > 1.0, "%s moves %.1f m" % [step[0], player.position.distance_to(start)])
		check(is_equal_approx(model.pace, 2.0 if step[2] else 1.0), "Stride matches the gait")
		await wait(0.1)
		check(not is_equal_approx(model.phase, phase), "Legs are cycling")
		var heading := Vector3(player.position.x - start.x, 0, player.position.z - start.z).normalized()
		var front: Vector3 = model.get_node("Model").global_basis.z.normalized()
		check(front.dot(heading) > 0.9, "Faces the way it goes")
		check(absf(player.position.y - world._surface(player.position.x, player.position.z)) < 0.1, "Feet stay on the ground")
		await shot("%s_%s" % [step[0], "run" if step[2] else "walk"])
		key(step[1], false)
		key(KEY_SHIFT, false)
		await wait(0.6)
		check(is_zero_approx(model.pace), "Stops in the standing pose (pace %.2f, clip %s, %.0f fps)" % [model.pace, model.animation_player.current_animation, Engine.get_frames_per_second()])
	# Without a skeleton nothing can be held, swung or sat with: the keys must do nothing.
	for code: Key in [KEY_J, KEY_K, KEY_C, KEY_X, KEY_G]:
		key(code, true)
		await wait(0.1)
		key(code, false)
	player.set_weapon("sword_shield")
	await wait(0.1)
	check(not player.attacking and not player.guarding and player.posture == "" and player.current_weapon() == "none", "Attack, guard, sit and equip are ignored")
	key(KEY_F4, true)
	key(KEY_F4, false)
	await wait(1.5)
	check(world.mode == "srpg" and world.srpg_battle != null, "SRPG mode starts")
	key(KEY_F4, true)
	key(KEY_F4, false)
	await wait(0.5)
	check(world.mode == "explore", "SRPG mode ends")
	key(KEY_V, true)
	key(KEY_V, false)
	await wait(0.3)
	check(player.model.character_id == "charcter001" or player.sword_combat != null, "V goes on to the other characters")
	world.queue_free()
	await process_frame
	await process_frame
	quit(1 if failed else 0)
