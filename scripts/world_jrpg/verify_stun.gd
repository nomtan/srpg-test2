extends "res://scripts/world_jrpg/verify_riding.gd"
## The shield bash of a mini character in JRPGWorldSample2 stuns the enemies it reaches:
##   godot --headless --path . -s res://scripts/world_jrpg/verify_stun.gd
## -- --capture-dir=<dir> in a windowed run also saves pictures.

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(0.5)
	await become(mini_recipe("sword_shield"))
	var enemy: Node3D = world.enemies[0]
	enemy.demo = false
	enemy.max_hp = 20
	enemy.hp = 20
	var front: Vector3 = enemy.global_basis.z
	front.y = 0
	player.position = enemy.position + front.normalized() * 1.7
	player.position.y = world._surface(player.position.x, player.position.z) + 0.05
	player.face_direction(-front) if player.has_method("face_direction") else player.set("world_facing", -front.normalized())
	world.yaw = atan2(front.x, front.z) + 1.25
	world.distance = 5.0
	world.pitch = 0.22
	world._focus_player()
	await wait(0.3)
	check(player.attack_list().any(func(entry: Array) -> bool: return entry == ["シールドバッシュ", "bash_clip"]), "The bash is among the attack buttons")
	var plain: float = player.sword_combat.stun_time(player.sword_combat.slash_clip)
	var bash: String = player.sword_combat.clip_for("bash_clip")
	var seconds: float = player.sword_combat.stun_time(bash)
	check(plain == 0.0 and seconds > 1.0, "Only the bash stuns (%.1f s)" % seconds)
	check(player.play_attack("bash_clip"), "The bash starts")
	var hp: int = enemy.hp
	var waited := 0.0
	while not enemy.is_stunned() and waited < 2.0:
		await process_frame
		waited += 1.0 / 60.0
	check(enemy.is_stunned() and enemy.hp >= hp - 1, "The struck enemy is stunned")
	check(enemy.get_node_or_null("StunStars") != null, "Stars circle its head")
	await shot("bash_hit")
	await wait(0.7)
	check(not player.attacking or player.mini.state == "attack", "The bash plays on after the hit-stop")
	await shot("stunned")
	await wait(0.6)
	check(enemy.animation_player.current_animation == "idle" and enemy.animation_player.speed_scale < 0.5, "Dazed: it only reels (%s at %.2f)" % [enemy.animation_player.current_animation, enemy.animation_player.speed_scale])
	check(not enemy.get_node("Model").rotation.is_zero_approx(), "and sways")
	var guarded := false
	for i in 24:
		enemy.hp = 20
		enemy.take_hit()
		guarded = guarded or enemy.animation_player.current_animation == "guard" or enemy.hp != 19
	check(not guarded, "It cannot guard while stunned")
	await shot("dazed")
	waited = 0.0
	while enemy.is_stunned() and waited < seconds + 2.0:
		await wait(0.1)
		waited += 0.1
	await wait(0.5)
	check(not enemy.is_stunned() and enemy.get_node("Model").rotation.is_zero_approx() and is_equal_approx(enemy.animation_player.speed_scale, 1.0), "It comes round upright")
	check(enemy.get_node_or_null("StunStars") == null, "The stars are gone")
	enemy.stun(3.0)
	enemy.wake()
	check(not enemy.is_stunned() and enemy.animation_player.current_animation == "idle", "wake ends it at once")
	enemy.stun(3.0)
	enemy.fall()
	check(not enemy.is_stunned() and enemy.animation_player.current_animation == "death" and is_equal_approx(enemy.animation_player.speed_scale, 1.0), "A stunned enemy still falls")
	enemy.stun(3.0)
	check(not enemy.is_stunned(), "The fallen cannot be stunned")
	if world.sparring_partner == null: world._spawn_sparring_partner(Vector2(player.position.x, player.position.z))
	world._daze_partner(0.5)
	check(world.sparring_partner.get_node_or_null("StunStars") != null, "The sparring partner sees stars too")
	await wait(0.8)
	check(world.sparring_partner.get_node_or_null("StunStars") == null, "and shakes them off")
	world.queue_free()
	await process_frame
	await process_frame
	print("STUN: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
