extends SceneTree

## JRPGWorldSample2 with the characters of both edit screens: only they can be played, against one goblin, and every
## attack the edit screens list plays, connects and ends on the field.
## godot --headless --fixed-fps 60 --path . --script res://test/saved_world_test.gd [-- standard | mini]
## (fixed-fps runs the clips faster than real time; standard / mini fights with that body alone).
const Store := preload("res://scripts/character_edit/character_store.gd")
const Motion := preload("res://scripts/character_edit/character_motion.gd")
const Saved := preload("res://scripts/character_edit/saved_character.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var only: String = args[0] if not args.is_empty() else "all"
	var paths := []
	for kind in ["standard", "mini"]:
		var title := "フィールド確認_" + str(Time.get_ticks_usec())
		var path := Store.path_for(kind, title, kind == "mini")
		assert(not FileAccess.file_exists(path))
		var scene := "JRPGCharacterEdit2" if kind == "mini" else "JRPGCharacterEdit"
		var editor: Node = load("res://samples/" + scene + ".tscn").instantiate()
		root.add_child(editor)
		if kind == "standard": editor._equip("weapon", "sword_only")
		var err := Store.save(path, title, kind, editor.recipe())
		assert(err == OK)
		paths.append(path)
		editor.queue_free()
		await process_frame
	var world: Node = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	world.startup_radius = 32.0
	assert(world.character_roster.is_empty() and world.player_model == null)
	root.add_child(world)
	# Before any check: a failed one stops here and would leave them among the saved characters.
	for path in paths: DirAccess.remove_absolute(path)
	assert(world.enemies.size() == 1 and world.enemies[0].enemy_id == "goblin")
	assert(world.sparring_partner == null and world.npcs.is_empty())
	assert(world.player.model is Saved)
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.pressed = true
	var count := 0
	for i in world.character_roster.size():
		world._input(event)
		var actor: Node = world.player.model
		assert(actor is Saved)
		assert(not world.body_panel.visible and not world.face_panel.visible)
		assert(world.weapon_buttons.greataxe.visible == (world.player.mini != null) and world.weapon_buttons.sword_only.visible)
		if actor.get("recipe_path") not in paths: continue
		assert(actor.model.scale.is_equal_approx(Vector3.ONE * 1.5))
		assert(actor.display_name in world.character_text.text)
		world.player.walking = true
		world.player._update_model()
		if actor.recipe_path == paths[0]:
			for mesh in [actor.model.body_mesh, actor.model.head_mesh, actor.model.hair_mesh]:
				var mat: ShaderMaterial = mesh.get_surface_override_material(0)
				assert(mat.get_shader_parameter("shade_strength") == 1.0)
				assert(not mat.get_shader_parameter("preview_form_strength"))
			assert(world.player.current_weapon() == "sword_only")
			assert(world.player.animation_player.current_animation == world.player.walk_clip)
		else:
			assert(actor.model.pace == 1)
			assert(actor.model.materials[0].get_shader_parameter("field_toon"))
			actor.model._process(0.2)
			assert(actor.model.visual_pace == 1.0)
			world.player.walking = false
			world.player._update_model()
			actor.model._process(0.05)
			assert(actor.model.visual_pace > 0 and actor.model.visual_pace < 1)
			actor.model._process(0.2)
			assert(actor.model.visual_pace == 0.0)
			world.player.set_weapon("sword_only")
			assert(world.player.current_weapon() == "sword_only")
			world.player.set_sheathed(true)
			assert(world.player.is_sheathed())
			world.player.set_sheathed(false)
		if only == "all" or (only == "mini") == (world.player.mini != null): await _fight(world)
		count += 1
		await process_frame
	assert(count == 2)
	print("PASS JRPGWorldSample2 ", only)
	quit()

func _fight(world: Node) -> void:
	var player: Node3D = world.player
	var mini: bool = player.mini != null
	var impacts := []
	var note := func(clip: String) -> void: impacts.append(clip)
	player.attack_impact.connect(note)
	var goblin: Node3D = world.enemies[0]
	player.position = goblin.position - Vector3(0, 0, 1.2)
	player.world_facing = Vector3(0, 0, 1)
	for loadout: String in (Store.Appearance.MINI_WEAPONS if mini else Store.Appearance.WARDROBE.weapon):
		if loadout == "": continue
		world._on_weapon_selected(loadout)
		assert(player.current_weapon() == loadout and not player.is_sheathed())
		var entries: Array = Motion.attacks(loadout, mini).filter(func(entry: Array) -> bool: return entry[1] != "guard_clip")
		assert(world.attack_grid.get_children().map(func(button: Button) -> String: return button.text) == entries.map(func(entry: Array) -> String: return entry[0]))
		for button: Button in world.attack_grid.get_children():
			goblin.hp = goblin.max_hp
			impacts.clear()
			button.pressed.emit()
			assert(player.attacking, "%s %s starts" % [loadout, button.text])
			var clip: String = player.animation_player.current_animation
			for frame in 6000:
				if not player.attacking: break
				await process_frame
			assert(not player.attacking, "%s %s ends" % [loadout, button.text])
			# The skill poses strike nothing.
			var strikes: bool = player.sword_combat.impact_time(clip) >= 0.0
			assert(strikes or button.text.begins_with("スキル発動"))
			assert(impacts == ([clip] if strikes else []), "%s %s connects %s" % [loadout, button.text, impacts])
			# The goblin may guard a blow, so only its reach is certain.
			assert(world._within_strike(goblin))
			# A melee blow or spell freezes on contact with its hit effect; the bow and the sword skill have their own.
			assert(player.sword_combat.slows_on_hit(clip) == (strikes and loadout != "bow" and clip != "sword/skill"), "%s %s shows its hit" % [loadout, button.text])
			if mini: assert(player.mini.action.is_empty())
			print("  ", "mini " if mini else "standard ", loadout, " ", button.text, " -> ", clip)
		if not player.sword_combat.guard_clip.is_empty():
			# world.gd reads the key every frame: hold it off here.
			world.set_process(false)
			player.set_guard(true)
			await create_timer(1.6).timeout
			assert(player.guarding and (not mini or player.mini.state == "attack"), loadout + " guard holds")
			player.set_guard(false)
			await create_timer(0.1).timeout
			assert(not mini or player.mini.state == "idle")
			world.set_process(true)
		player.attack()
		player.cancel_attack()
		assert(not player.attacking and (not mini or player.mini.action.is_empty()))
		if player.can_sheathe():
			player.set_sheathed(true)
			assert(player.is_sheathed() and not player.attack() and player.attack_list().is_empty())
			player.set_sheathed(false)
			assert(not player.is_sheathed())
	player.attack_impact.disconnect(note)
	world._on_weapon_selected("none")
	assert(player.current_weapon() == "none" and not player.attack())
