extends Node3D
## Streams the frontier's landmarks. frontier_sites.gd only lists parts (plain data); each
## CELL's parts are meshed on a worker thread into one mesh with a surface per material when
## the camera comes near, and dropped again behind it. A city of a thousand stones is a
## handful of draws, and costs nothing from the next region.
## Layers: "near" parts live within NEAR_RANGE; "vista" parts (the silhouettes seen across the
## map) within VISTA_RANGE; "roof" parts like near ones, but lifted (kept only as shadow
## casters) while the explorer is inside the catacomb.
const Kit = preload("res://scripts/world_jrpg/frontier_kit.gd")
const CELL := 64.0
const NEAR_RANGE := 300.0
const VISTA_RANGE := 1150.0
const MARGIN := 40.0
## Real lights are pooled: the nearest few braziers and crystals hold one, however many there are.
const LIGHTS := 6
const LIGHT_RANGE := 70.0

## Layer and cell -> {"parts", "center", "node", "layer"}.
var cells: Dictionary = {}
## The cell being meshed: {"cell", "task", "result"}.
var job: Dictionary = {}
var lights: Array = []
var pool: Array[OmniLight3D] = []
var light_wait := 0.0
var sort_wait := 0.0
var roof_lifted := false
## Slowly turning pieces: [node, axis, rad/s, base height, bob (m)].
var movers: Array = []

func add(layer: String, material: String, part: Array) -> void:
	var at: Vector3 = part[1].origin if part[1] is Transform3D else (part[1] as PackedVector3Array)[0]
	var key := [layer, floori(at.x / CELL), floori(at.z / CELL)]
	if not cells.has(key):
		cells[key] = {"parts": {}, "center": Vector2(key[1] + 0.5, key[2] + 0.5) * CELL, "node": null, "layer": layer}
	(cells[key].parts.get_or_add(material, []) as Array).append(part)

func block(layer: String, material: String, xf: Transform3D, size: Vector3, bevel := 0.08, wear := 0.05) -> void:
	add(layer, material, ["block", xf, size, bevel, wear])

func turn(layer: String, material: String, xf: Transform3D, profile: PackedVector2Array, sides := 12, flute := 0.0) -> void:
	add(layer, material, ["turn", xf, profile, sides, flute])

func sweep(layer: String, material: String, points: PackedVector3Array, radii: PackedFloat32Array, sides := 7, rough := 0.0) -> void:
	add(layer, material, ["sweep", points, radii, sides, rough])

func light(at: Vector3, color: Color, energy := 1.6, reach := 13.0) -> void:
	lights.append([at, color, energy, reach])

func start() -> void:
	for i in LIGHTS:
		var lamp := OmniLight3D.new()
		lamp.visible = false
		add_child(lamp)
		pool.append(lamp)
	for materials: Dictionary in cells.values().map(func(c: Dictionary) -> Dictionary: return c.parts):
		for material: String in materials: Kit.material(material)

func _exit_tree() -> void:
	if not job.is_empty(): WorkerThreadPool.wait_for_task_completion(job.task)
	job = {}

static func _reach(cell: Dictionary) -> float:
	return VISTA_RANGE if cell.layer == "vista" else NEAR_RANGE

static func _away(cell: Dictionary, eye: Vector2) -> float:
	var half := Vector2.ONE * CELL * 0.5
	return eye.distance_to(eye.clamp(cell.center - half, cell.center + half))

## Worker task (or called directly by warm): the cell's surfaces, one per material.
static func _mesh_cell(cell: Dictionary, result: Dictionary) -> void:
	var surfaces := {}
	for material: String in cell.parts:
		var mesher := Kit.Mesher.new()
		for part: Array in cell.parts[material]:
			match part[0]:
				"block": mesher.block(part[1], part[2], part[3], part[4])
				"turn": mesher.turn(part[1], part[2], part[3], part[4])
				"sweep": mesher.sweep(part[1], part[2], part[3], part[4])
		surfaces[material] = mesher.surface()
	result.surfaces = surfaces

func _attach(cell: Dictionary, result: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	for material: String in result.surfaces:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result.surfaces[material])
		mesh.surface_set_material(mesh.get_surface_count() - 1, Kit.material(material))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	add_child(node)
	cell.node = node
	if cell.layer == "roof": _sync_roof(node)

func _sync_roof(node: MeshInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if roof_lifted else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Once a frame: `eye` is the camera's ground point, `stand` the explorer's.
func update(eye: Vector2, stand: Vector2, delta: float) -> void:
	if not job.is_empty() and WorkerThreadPool.is_task_completed(job.task):
		WorkerThreadPool.wait_for_task_completion(job.task)
		_attach(job.cell, job.result)
		job = {}
	sort_wait -= delta
	if job.is_empty() and sort_wait <= 0.0:
		var next := {}
		var best := INF
		for cell: Dictionary in cells.values():
			var d := _away(cell, eye)
			if cell.node != null:
				if d > _reach(cell) + MARGIN:
					cell.node.queue_free()
					cell.node = null
			elif d < _reach(cell) and d < best:
				best = d
				next = cell
		if next.is_empty(): sort_wait = 0.25
		else:
			var result := {}
			job = {"cell": next, "result": result, "task": WorkerThreadPool.add_task(_mesh_cell.bind(next, result), false, "Frontier cell")}
	var inside: bool = get_parent().get_parent().in_catacomb(stand)
	if inside != roof_lifted:
		roof_lifted = inside
		for cell: Dictionary in cells.values():
			if cell.layer == "roof" and cell.node != null: _sync_roof(cell.node)
	light_wait -= delta
	if light_wait <= 0.0:
		light_wait = 0.2
		_share_lights(stand)
	var now := Time.get_ticks_msec() * 0.001
	for m: Array in movers:
		var node: Node3D = m[0]
		if m[2] != 0.0: node.rotate(m[1], delta * m[2])
		node.position.y = m[3] + sin(now * 0.5 + m[3] * 3.0 + node.position.z) * m[4]

func _share_lights(stand: Vector2) -> void:
	var near: Array = []
	for entry: Array in lights:
		var at: Vector3 = entry[0]
		var d := stand.distance_to(Vector2(at.x, at.z))
		if d < LIGHT_RANGE: near.append([d, entry])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in pool.size():
		pool[i].visible = i < near.size()
		if i >= near.size(): continue
		var entry: Array = near[i][1]
		pool[i].position = entry[0]
		pool[i].light_color = entry[1]
		# The farthest lamp of the pool fades out, so a hand-over never pops.
		pool[i].light_energy = entry[2] * (1.0 - smoothstep(LIGHT_RANGE * 0.6, LIGHT_RANGE, near[i][0]))
		pool[i].omni_range = entry[3]

## Meshes everything in reach of `at` before returning (fast travel, captures).
func warm(at: Vector2) -> void:
	if not job.is_empty():
		WorkerThreadPool.wait_for_task_completion(job.task)
		_attach(job.cell, job.result)
		job = {}
	for cell: Dictionary in cells.values():
		if cell.node == null and _away(cell, at) < _reach(cell):
			var result := {}
			_mesh_cell(cell, result)
			_attach(cell, result)

func stats() -> Dictionary:
	var loaded := 0
	for cell: Dictionary in cells.values():
		if cell.node != null: loaded += 1
	return {"cells": cells.size(), "loaded": loaded, "lights": lights.size()}
