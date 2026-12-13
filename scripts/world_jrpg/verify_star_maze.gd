extends SceneTree
## Run headless against the actual Sample4 landmark obstacle index.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world = load("res://samples/JRPGWorldSample4.tscn").instantiate()
	root.add_child(world)
	var route := [Vector2(1900, 633), Vector2(1900, 623), Vector2(1910, 623),
		Vector2(1910, 613), Vector2(1900, 613), Vector2(1900, 593),
		Vector2(1910, 593), Vector2(1910, 603), Vector2(1920, 603),
		Vector2(1920, 593), Vector2(1938, 593)]
	var p: Vector2 = route[0]
	for target: Vector2 in route:
		while p != target:
			p = p.move_toward(target, 0.5)
			for rect: Rect2 in world.obstacles:
				if rect.grow(0.35).has_point(p):
					push_error("Maze route blocked at %s" % p)
					quit(1)
					return
	if p.distance_to(world.W_SHRINE) >= 2.5 or not world.star_shard.visible or world.shrine_star.visible:
		push_error("Invalid shrine position or initial state")
		quit(1)
		return
	print("PASS: maze entrance to altar, crystal initial state")
	quit()
