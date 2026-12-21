extends SceneTree

const Store := preload("res://scripts/character_edit/character_store.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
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
	var original_count: int = world.character_roster.size()
	root.add_child(world)
	for path in paths: DirAccess.remove_absolute(path)
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.pressed = true
	var count := 0
	for i in world.character_roster.size() - original_count + 1:
		world._input(event)
		var actor: Node = world.player.model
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
		count += 1
		await process_frame
	assert(count == 2)
	assert(world.player.model.get("recipe_path") == null)
	print("PASS JRPGWorldSample2")
	quit()
