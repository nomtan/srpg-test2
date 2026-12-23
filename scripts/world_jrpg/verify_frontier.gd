extends SceneTree
## Checks for JRPGWorldSample2's frontier (frontier_world.gd).
##   godot --headless --path . -s res://scripts/world_jrpg/verify_frontier.gd
## Every way-point stands on open ground in the region it names; the explorer can walk every
## frontier road end to end (hills, fords and the gate of the city included) and through the
## catacomb from porch to porch; landmarks stream in and out; the catacomb's roof lifts only
## inside; the pooled lights stay within their number.
const SCENE := "res://samples/JRPGWorldSample2.tscn"
const Sites = preload("res://scripts/world_jrpg/frontier_sites.gd")
var world: Node3D
var failed := false

func check(condition: bool, message: String) -> void:
	if condition: print("PASS: ", message)
	else:
		failed = true
		push_error("FAIL: " + message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	world = (load(SCENE) as PackedScene).instantiate()
	root.add_child(world)
	world.mode = "capture"
	for stone: Array in world.WAYSTONES:
		var at: Vector2 = stone[1]
		world.travel_to(at)
		check(world.is_walkable_at(at.x, at.y), "%s: the way-point is open ground (%s)" % [stone[0], world._region()])
	for i in world.F_PATHS.size(): _walk_road(i, world._smooth(world.F_PATHS[i][1]))
	_walk_catacomb()
	await _check_structures()
	print("Frontier: ", "FAILED" if failed else "OK")
	quit(1 if failed else 0)

## Steps along a road like the movement code, letting the explorer drift a few metres to
## either side of the line, as a player would round a stone.
func _walk_road(index: int, line: Array) -> void:
	var offsets := [0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5]
	var blocked: Array = []
	var warmed := Vector2.INF
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		if warmed.distance_to(a) > 40.0:
			world.chunks.warm(a, 60.0)
			warmed = a
		var side := (b - a).normalized().orthogonal()
		var open := false
		for offset: float in offsets:
			var ok := true
			var last := a + side * offset
			for s in 8:
				var p := (a.lerp(b, (s + 1) / 8.0)) + side * offset
				if not world._can_walk(Vector3(p.x, 0, p.y), Vector3(last.x, 0, last.y)):
					ok = false
					break
				last = p
			if ok:
				open = true
				break
		if not open: blocked.append("%s (h %.1f, water %.1f)" % [a.round(), world._surface(a.x, a.y), world._water_depth(a.x, a.y)])
	check(blocked.is_empty(), "frontier road %d is walkable over %d steps%s" % [index, line.size(), "" if blocked.is_empty() else ", blocked at " + ", ".join(PackedStringArray(blocked.slice(0, 6)))])

## Floods the catacomb on a 0.5 m lattice from the west porch and looks for the east one.
func _walk_catacomb() -> void:
	var center: Vector2 = world.CATACOMB
	world.chunks.warm(center, 80.0)
	var goal := Vector2i(120, 0)
	var queue: Array[Vector2i] = [Vector2i(-120, 0)]
	var seen := {queue[0]: true}
	while not queue.is_empty() and not seen.has(goal):
		var cell: Vector2i = queue.pop_front()
		for step: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + step
			if seen.has(next) or absi(next.x) > 124 or absi(next.y) > 74: continue
			# Outside the walls only the cut the road runs in counts.
			if absi(next.x) > 95 and absi(next.y) > 12: continue
			var p := center + Vector2(next) * 0.5
			var from := center + Vector2(cell) * 0.5
			if world._can_walk(Vector3(p.x, 0, p.y), Vector3(from.x, 0, from.y)):
				seen[next] = true
				queue.append(next)
	check(seen.has(goal), "the catacomb leads from its west porch to its east one (%d cells reached)" % seen.size())

func _check_structures() -> void:
	var s: Node3D = world.structures
	world.travel_to(world.CITY + Vector2(0, 60))
	await process_frame
	var here: int = s.stats().loaded
	check(here > 0, "the city's landmarks are in (%d of %d cells)" % [here, s.stats().cells])
	world.travel_to(Vector2(150, 300))
	for i in 200:
		await process_frame
		if i > 20 and s.job.is_empty(): break
	var kept := 0
	for cell: Dictionary in s.cells.values():
		if cell.node != null and s._away(cell, Vector2(world.camera.position.x, world.camera.position.z)) > s._reach(cell) + s.MARGIN: kept += 1
	check(kept == 0, "and are let go again from far away (%d kept too long)" % kept)
	var lit := 0
	for lamp: OmniLight3D in s.pool: lit += int(lamp.visible)
	check(lit <= s.LIGHTS, "at most %d landmark lights burn at once (%d)" % [s.LIGHTS, lit])
	world.travel_to(Vector2(695, 1330))
	await process_frame
	check(s.roof_lifted, "the catacomb's roof lifts inside")
	world.travel_to(Vector2(650, 1330))
	await process_frame
	check(not s.roof_lifted, "and closes again outside")
