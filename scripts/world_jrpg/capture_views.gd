extends SceneTree
## Batch viewpoint capture for the streamed open fields: everything around each view is
## loaded at once (chunks.warm) and a few frames are drawn, so a set of views takes one
## start-up. Works on a software renderer too.
##   godot --path . -s res://scripts/world_jrpg/capture_views.gd -- --views=hero,plains \
##       --out=/tmp/shots [--scene=res://samples/JRPGWorldSample2.tscn] [--time=day] \
##       [--weather=clear] [--radius=260] [--stats]
## A view is a named shot, x:y:z:tx:ty:tz (from, look-at; y of `from` above the ground), or
## @x:z:yaw:pitch:distance, the play camera behind the explorer standing there.

func _initialize() -> void:
	call_deferred("_run")

func _arg(name: String, fallback: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name): return arg.trim_prefix("--%s=" % name)
	return fallback

func _run() -> void:
	var world: Node3D = (load(_arg("scene", "res://samples/JRPGWorldSample2.tscn")) as PackedScene).instantiate()
	root.add_child(world)
	world.mode = "capture"
	world.hud.visible = false
	world.field_weather.controls.visible = false
	var directory := _arg("out", "user://")
	DirAccess.make_dir_recursive_absolute(directory)
	var radius := float(_arg("radius", "260"))
	for name in _arg("views", "hero").split(","):
		if name.begins_with("@"):
			var v := name.trim_prefix("@").split_floats(":")
			world.yaw = v[2]
			world.pitch = v[3]
			world.distance = v[4]
			world.player.position = Vector3(v[0], world._surface(v[0], v[1]) + 0.05, v[1])
			world._focus_player()
			world._update_camera()
		elif name.contains(":"):
			var v := name.split_floats(":")
			world._frame_view(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		else:
			world._shot(name)
		var at := Vector2(world.camera.position.x, world.camera.position.z)
		# The explorer goes along (out of frame, behind the camera): the world streams around it.
		var back: Vector3 = world.camera.global_basis.z
		var stand := Vector2(world.player.position.x, world.player.position.z) if name.begins_with("@") else (at + Vector2(back.x, back.z).normalized() * 12.0).clamp(Vector2.ONE * 4.0, Vector2.ONE * (world.extent - 4.0))
		world.player.position = Vector3(stand.x, world._surface(stand.x, stand.y), stand.y)
		world.chunks.warm(at, radius)
		if world.get("structures"): world.structures.warm(at)
		world._update_far(true)
		world.biome.flush_maps()
		for time in _arg("time", "day").split("+"):
			world.field_weather.apply_conditions(maxi(0, ["morning", "day", "evening", "night"].find(time)), maxi(0, ["clear", "rain", "cloudy", "snow"].find(_arg("weather", "clear"))))
			for i in 2: await process_frame
			await RenderingServer.frame_post_draw
			var file := "%s_%s.png" % [name.replace(":", "_"), time]
			root.get_texture().get_image().save_png(directory.path_join(file))
			print("CAPTURE %s  draws %d  primitives %d  objects %d" % [file,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	quit()
