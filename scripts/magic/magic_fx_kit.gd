extends RefCounted
## Meshes and materials the staff's spells (magic_fx.gd) are put together from. The meshes are made here, each with
## all its crystals, rocks or bolts in one draw call; the shaders in fx/ move them.
## The textures come out of tools/magic_fx/bake.py.

const SPRITE := preload("res://scripts/magic/fx/fx_sprite.gdshader")
const GROUND := preload("res://scripts/magic/fx/fx_ground.gdshader")
const CRYSTAL := preload("res://scripts/magic/fx/fx_crystal.gdshader")
const ROCK := preload("res://scripts/magic/fx/fx_rock.gdshader")
const RIBBON := preload("res://scripts/magic/fx/fx_ribbon.gdshader")
const BEAM := preload("res://scripts/magic/fx/fx_beam.gdshader")
const ORB := preload("res://scripts/magic/fx/fx_orb.gdshader")
const ARROW := preload("res://scripts/magic/fx/fx_arrow.gdshader")
const BLADE := preload("res://scripts/magic/fx/fx_blade.gdshader")
const VEIL := preload("res://scripts/magic/fx/fx_veil.gdshader")
const ZONE := preload("res://scripts/magic/fx/fx_zone.gdshader")
const CURTAIN := preload("res://scripts/magic/fx/fx_curtain.gdshader")
const CORE := preload("res://scripts/magic/fx/fx_core.gdshader")
const AURA := preload("res://scripts/magic/fx/fx_aura.gdshader")
const EMBLEM := preload("res://scripts/magic/fx/fx_emblem.gdshader")
const WARD := preload("res://scripts/magic/fx/fx_ward.gdshader")
const STAFF := preload("res://scripts/magic/fx/fx_staff.gdshader")
const SHADERS := [SPRITE, GROUND, CRYSTAL, ROCK, RIBBON, BEAM, ORB, ARROW, BLADE, VEIL, ZONE, CURTAIN, CORE, AURA, EMBLEM, WARD, STAFF]

## Draws every spell like an illustration: flat tones, clean edges, a white core in a colored glow. false gives back the
## softer, painted light they had before (key I on the magic_fx_stage).
static var illustrated := true

const BLAST := preload("res://assets/fx/magic/blast.png")
const FLAME := preload("res://assets/fx/magic/flame.png")
const PUFF := preload("res://assets/fx/magic/puff.png")
const SPLASH := preload("res://assets/fx/magic/splash.png")
const NOISE := preload("res://assets/fx/magic/noise.png")
const GROUND_MAP := preload("res://assets/fx/magic/ground.png")
const ROCK_MAP := preload("res://assets/fx/magic/rock.png")
const EMBLEMS := preload("res://assets/fx/magic/emblems.png")

## Rings of a crystal and of a slab of rock: height along it, and width there.
const CRYSTAL_RINGS := [Vector2(0.0, 0.8), Vector2(0.14, 1.0), Vector2(0.56, 0.74), Vector2(0.84, 0.36)]
const SLAB_RINGS := [Vector2(0.0, 1.15), Vector2(0.2, 1.0), Vector2(0.42, 0.9), Vector2(0.64, 0.66), Vector2(0.84, 0.42)]

static var _quad: QuadMesh
static var _cylinder: ArrayMesh
static var _sphere: SphereMesh
static var _arrow: ArrayMesh
static var _blade: ArrayMesh
static var _dome: ArrayMesh
static var _sheet: QuadMesh
static var _panes: ArrayMesh
static var _boulders: Array[ArrayMesh] = []


static func quad() -> QuadMesh:
	if _quad == null: _quad = QuadMesh.new()
	return _quad

static func sphere() -> SphereMesh:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 40
		_sphere.rings = 20
	return _sphere

static func material(shader: Shader, parameters: Dictionary) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = shader
	made.set_shader_parameter("noise_map", NOISE)
	made.set_shader_parameter("inked", 1.0 if illustrated else 0.0)
	if shader == GROUND or shader == ZONE: made.set_shader_parameter("ground_map", GROUND_MAP)
	if shader == EMBLEM: made.set_shader_parameter("emblem_map", EMBLEMS)
	if shader == ROCK: made.set_shader_parameter("rock_map", ROCK_MAP)
	for key in parameters: made.set_shader_parameter(key, parameters[key])
	return made

## A quad with enough columns to be bent into a shield.
static func sheet() -> QuadMesh:
	if _sheet == null:
		_sheet = QuadMesh.new()
		_sheet.subdivide_width = 11
	return _sheet

## Open cylinder of radius 1 standing on y 0..1, UV y 0 at its foot.
static func cylinder() -> ArrayMesh:
	if _cylinder: return _cylinder
	const SIDES := 36
	const ROWS := 6
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		for side in SIDES + 1:
			var angle := TAU * side / SIDES
			var y := pow(float(row) / ROWS, 1.6)
			tool.set_normal(Vector3(cos(angle), 0, sin(angle)))
			tool.set_uv(Vector2(float(side) / SIDES, y))
			tool.add_vertex(Vector3(cos(angle), y, sin(angle)))
	for row in ROWS:
		for side in SIDES:
			var a := row * (SIDES + 1) + side
			var b := a + SIDES + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]: tool.add_index(index)
	_cylinder = tool.commit()
	return _cylinder

## An arrow along +Y, its nock at the origin and its tip at y 1.
static func arrow() -> ArrayMesh:
	if _arrow: return _arrow
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(y: float, r: float, side: int) -> Vector3: return Vector3(cos(TAU * side / 6.0) * r, y, sin(TAU * side / 6.0) * r)
	# Shaft, then a long barbed head: each step as (y, radius).
	var steps := [Vector2(0.0, 0.008), Vector2(0.12, 0.014), Vector2(0.7, 0.014), Vector2(0.64, 0.062), Vector2(0.78, 0.036), Vector2(1.0, 0.0)]
	for step in steps.size() - 1:
		for side in 6:
			var corners := [ring.call(steps[step].x, steps[step].y, side), ring.call(steps[step].x, steps[step].y, side + 1),
				ring.call(steps[step + 1].x, steps[step + 1].y, side), ring.call(steps[step + 1].x, steps[step + 1].y, side + 1)]
			var out: Vector3 = ((corners[0] + corners[1] + corners[2] + corners[3]) * Vector3(1, 0, 1)).normalized()
			for corner in [0, 1, 2, 1, 3, 2]:
				tool.set_normal(out)
				tool.set_uv(Vector2(corners[corner].y, 1.0 if step > 1 else 0.0))
				tool.add_vertex(corners[corner])
	for feather in 3:
		var out := Vector3(cos(TAU * feather / 3.0), 0, sin(TAU * feather / 3.0))
		var corners := [out * 0.012 + Vector3.UP * 0.27, out * 0.085 + Vector3.UP * 0.12, out * 0.085 + Vector3.DOWN * 0.03, out * 0.01 + Vector3.UP * 0.03]
		for corner in [0, 1, 2, 0, 2, 3]:
			tool.set_normal(out.cross(Vector3.UP))
			tool.set_uv(Vector2(clampf(corners[corner].y, 0.0, 1.0), 1.0))
			tool.add_vertex(corners[corner])
	_arrow = tool.commit()
	return _arrow

## A crescent in the xz plane, its cutting edge the outer arc of radius 1 toward +z.
static func blade() -> ArrayMesh:
	if _blade: return _blade
	const STEPS := 28
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for step in STEPS + 1:
		var k := float(step) / STEPS
		var angle := lerpf(-1.25, 1.25, k)
		var way := Vector3(sin(angle), 0, cos(angle))
		var deep := 0.52 * pow(sin(k * PI), 0.8)
		tool.set_uv(Vector2(k, 0))
		tool.add_vertex(way)
		tool.set_uv(Vector2(k, 1))
		tool.add_vertex(way - Vector3(0, 0, deep) - way * 0.02)
	for step in STEPS:
		var a := step * 2
		for index in [a, a + 1, a + 2, a + 1, a + 3, a + 2]: tool.add_index(index)
	_blade = tool.commit()
	return _blade

## A sheet of half side `r` round `middle`, following the ground; its vertices are relative to `middle`.
static func drape(middle: Vector3, r: float, ground: Callable) -> ArrayMesh:
	var steps := 14 if ground.is_valid() else 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in steps + 1:
		for x in steps + 1:
			var uv := Vector2(x, z) / steps * 2.0 - Vector2.ONE
			var at := Vector3(uv.x * r, 0.0, uv.y * r)
			if ground.is_valid():
				# A cliff beside the target is not climbed: the sheet bends with the ground, within reason.
				at.y = clampf(float(ground.call(middle.x + at.x, middle.z + at.z)) - middle.y, -r * 0.6, r * 0.6)
			at.y += 0.03
			tool.set_uv(uv)
			tool.add_vertex(at)
	for z in steps:
		for x in steps:
			var a := z * (steps + 1) + x
			var b := a + steps + 1
			for index in [a, a + 1, b, a + 1, b + 1, b]: tool.add_index(index)
	return tool.commit()

## Half a ball of radius 1 over y 0, UV = (way round, height along it from foot to crown).
static func dome() -> ArrayMesh:
	if _dome: return _dome
	const SIDES := 48
	const ROWS := 14
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		var up := PI * 0.5 * row / ROWS
		for side in SIDES + 1:
			var angle := TAU * side / SIDES
			var at := Vector3(cos(angle) * cos(up), sin(up), sin(angle) * cos(up))
			tool.set_normal(at)
			tool.set_uv(Vector2(float(side) / SIDES, float(row) / ROWS))
			tool.add_vertex(at)
	_index_rows(tool, SIDES, ROWS)
	_dome = tool.commit()
	return _dome

## A strip round `middle` at `r`, every column's foot on its own ground; the shader raises it by UV y (0..1).
static func curtain(middle: Vector3, r: float, ground: Callable) -> ArrayMesh:
	const SIDES := 72
	const ROWS := 5
	var feet := PackedVector3Array()
	for side in SIDES + 1:
		var angle := TAU * (side % SIDES) / SIDES
		var at := Vector3(cos(angle), 0, sin(angle)) * r
		if ground.is_valid(): at.y = clampf(float(ground.call(middle.x + at.x, middle.z + at.z)) - middle.y, -r * 0.6, r * 0.6)
		feet.append(at)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		for side in SIDES + 1:
			tool.set_normal((feet[side] * Vector3(1, 0, 1)).normalized())
			tool.set_uv(Vector2(float(side) / SIDES, float(row) / ROWS))
			tool.add_vertex(feet[side])
	_index_rows(tool, SIDES, ROWS)
	return tool.commit()

## A ball of radius 1 out of six-sided panes (and the twelve five-sided ones it cannot do without), each its own flat
## piece for fx_ward to move: UV x = 0 in its middle and 1 at its edge, UV2 = (its height, luck), CUSTOM0 = its middle.
static func panes() -> ArrayMesh:
	if _panes: return _panes
	const FINE := 4
	var golden := (1.0 + sqrt(5.0)) / 2.0
	var corners: Array[Vector3] = []
	for a: float in [-1.0, 1.0]:
		for b: float in [-golden, golden]:
			corners.append_array([Vector3(a, b, 0).normalized(), Vector3(0, a, b).normalized(), Vector3(b, 0, a).normalized()])
	var side := corners[0].distance_to(corners[1])
	for corner in corners: side = minf(side, corners[0].distance_to(corner) if corner != corners[0] else side)
	# Every face of the icosahedron split into FINE x FINE triangles; the panes are what lies round each of their points.
	var around := {}
	for i in 12:
		for j in range(i + 1, 12):
			for l in range(j + 1, 12):
				if maxf(corners[i].distance_to(corners[j]), maxf(corners[j].distance_to(corners[l]), corners[i].distance_to(corners[l]))) > side * 1.1: continue
				var point := func(u: int, v: int) -> Vector3: return (corners[i] * (FINE - u - v) + corners[j] * u + corners[l] * v).normalized()
				for u in FINE:
					for v in FINE - u:
						_note_face(around, [point.call(u, v), point.call(u + 1, v), point.call(u, v + 1)])
						if u + v < FINE - 1: _note_face(around, [point.call(u + 1, v), point.call(u + 1, v + 1), point.call(u, v + 1)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	for pane: Dictionary in around.values():
		var out: Vector3 = pane.at
		var right := out.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var up := right.cross(out)
		var rim: Array = pane.rim
		rim.sort_custom(func(a: Vector3, b: Vector3) -> bool: return atan2(a.dot(up), a.dot(right)) < atan2(b.dot(up), b.dot(right)))
		var middle := Vector3.ZERO
		for corner: Vector3 in rim: middle += corner / rim.size()
		tool.set_normal(out)
		tool.set_uv2(Vector2(out.y, rng.randf()))
		tool.set_custom(0, Color(middle.x, middle.y, middle.z))
		for index in rim.size():
			for corner: Array in [[middle, 0.0], [rim[(index + 1) % rim.size()], 1.0], [rim[index], 1.0]]:
				tool.set_uv(Vector2(corner[1], 0.0))
				tool.add_vertex(corner[0])
	_panes = tool.commit()
	return _panes

static func _note_face(around: Dictionary, face: Array) -> void:
	var middle: Vector3 = ((face[0] + face[1] + face[2]) / 3.0).normalized()
	for corner: Vector3 in face:
		var key := Vector3i((corner * 1000.0).round())
		if not around.has(key): around[key] = {"at": corner, "rim": []}
		around[key].rim.append(middle)

## A band `wide` (half its height) along `points`, standing upright. UV = (across it -1..1, along it 0..1).
static func band(points: PackedVector3Array, wide: float) -> ArrayMesh:
	const ROWS := 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		var across := lerpf(-1.0, 1.0, float(row) / ROWS)
		for index in points.size():
			tool.set_uv(Vector2(across, float(index) / (points.size() - 1)))
			tool.add_vertex(points[index] + Vector3.UP * across * wide)
	_index_rows(tool, points.size() - 1, ROWS)
	return tool.commit()

static func _index_rows(tool: SurfaceTool, sides: int, rows: int) -> void:
	for row in rows:
		for side in sides:
			var a := row * (sides + 1) + side
			var b := a + sides + 1
			for index in [a, b, a + 1, a + 1, b, b + 1]: tool.add_index(index)

## Crystals or slabs standing out of the ground, all in one mesh. Each: at (its foot), way (unit vector it points
## along), height, radius, delay.
static func spikes(list: Array[Dictionary], slabs: bool, rng: RandomNumberGenerator) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	var rings: Array = SLAB_RINGS if slabs else CRYSTAL_RINGS
	for spike in list:
		var sides: int = rng.randi_range(5, 6) if slabs else rng.randi_range(5, 7)
		var way: Vector3 = spike.way
		var right := way.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		var front := right.cross(way)
		var foot: Vector3 = spike.at
		var height: float = spike.height
		var spike_seed := rng.randf()
		var turned := rng.randf() * TAU
		var spread: Array[float] = []
		var reach: Array[float] = []
		for side in sides:
			spread.append(turned + TAU * (side + rng.randf_range(-0.3, 0.3)) / sides)
			reach.append(rng.randf_range(0.72, 1.18))
		# Points of every ring, then the tip, a little off the axis.
		var points: Array[PackedVector3Array] = []
		for ring: Vector2 in rings:
			var row := PackedVector3Array()
			var rough := 0.2 if slabs else 0.07
			for side in sides:
				var r: float = spike.radius * ring.y * reach[side] * rng.randf_range(1.0 - rough, 1.0 + rough)
				var up := height * (ring.x + (rng.randf_range(-0.07, 0.07) if ring.x > 0.0 else -0.12))
				row.append(foot + way * up + (right * cos(spread[side]) + front * sin(spread[side])) * r)
			points.append(row)
		var tip: Vector3 = foot + way * height + (right * rng.randf_range(-1, 1) + front * rng.randf_range(-1, 1)) * spike.radius * (0.4 if slabs else 0.18)
		tool.set_custom(0, Color(foot.x, foot.y, foot.z, spike.delay))
		for row in rings.size():
			for side in sides:
				var next := (side + 1) % sides
				var a := points[row][side]
				var b := points[row][next]
				if row == rings.size() - 1:
					_facet(tool, [a, b, tip], foot, way, height, spike_seed)
				else:
					var c := points[row + 1][side]
					var d := points[row + 1][next]
					# Each face is split along either diagonal, which gives the facets their irregular cut.
					if rng.randf() < 0.5:
						_facet(tool, [a, b, c], foot, way, height, spike_seed)
						_facet(tool, [b, d, c], foot, way, height, spike_seed)
					else:
						_facet(tool, [a, d, c], foot, way, height, spike_seed)
						_facet(tool, [a, b, d], foot, way, height, spike_seed)
	return tool.commit()

static func _facet(tool: SurfaceTool, corners: Array, foot: Vector3, way: Vector3, height: float, spike_seed: float) -> void:
	var normal: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0]).normalized()
	var middle: Vector3 = (corners[0] + corners[1] + corners[2]) / 3.0 - foot
	# Outward, away from the axis; Godot's front faces wind clockwise.
	if normal.dot(middle - way * middle.dot(way)) < 0.0: normal = -normal
	else: corners = [corners[0], corners[2], corners[1]]
	for corner: Vector3 in corners:
		tool.set_normal(normal)
		tool.set_uv(Vector2(clampf((corner - foot).dot(way) / height, 0.0, 1.0), spike_seed))
		tool.set_uv2(Vector2(height, 0.0))
		tool.add_vertex(corner)

## One of three chipped stones of radius about 1: a ball with flat pieces struck off it.
static func boulder(index: int) -> ArrayMesh:
	if _boulders.is_empty():
		for made in 3: _boulders.append(_chip_boulder(made))
	return _boulders[index % 3]

static func _chip_boulder(index: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91 + index
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 18
	ball.rings = 10
	var faces := ball.get_faces()
	var cuts: Array[Plane] = []
	for cut in 13:
		cuts.append(Plane(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.6, 0.86)))
	var stretch := Vector3(rng.randf_range(0.85, 1.15), rng.randf_range(0.75, 0.95), rng.randf_range(0.9, 1.15))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in faces.size() / 3:
		var corners := PackedVector3Array()
		for corner in 3:
			var at := faces[face * 3 + corner]
			for cut in cuts:
				var over := cut.distance_to(at)
				if over > 0.0: at -= cut.normal * over
			corners.append(at * stretch)
		var normal := (corners[2] - corners[0]).cross(corners[1] - corners[0])
		if normal.length() < 1e-5: continue
		for corner in corners:
			tool.set_normal(normal.normalized())
			tool.add_vertex(corner)
	return tool.commit()

## Lines in one mesh. Each: points (PackedVector3Array), width (half, m), delay, taper (how thin the far end gets).
static func ribbons(lines: Array[Dictionary]) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := 0
	for line in lines:
		var points: PackedVector3Array = line.points
		var count := points.size()
		for index in count:
			var along := (points[mini(index + 1, count - 1)] - points[maxi(index - 1, 0)]).normalized()
			var k := float(index) / (count - 1)
			var width: float = line.width * lerpf(1.0, line.get("taper", 0.35), k) * smoothstep(-0.02, line.get("root", 0.0), k)
			for side in [-1.0, 1.0]:
				tool.set_normal(along)
				tool.set_uv(Vector2(side, k))
				tool.set_uv2(Vector2(width, line.delay))
				tool.add_vertex(points[index])
		for index in count - 1:
			var a := first + index * 2
			for corner in [a, a + 1, a + 2, a + 1, a + 3, a + 2]: tool.add_index(corner)
		first += count * 2
	return tool.commit()

## A stroke of lightning from `from` to `to` and its branches, broken up finer and finer about the straight way
## until it has `fine` points.
static func bolt(from: Vector3, to: Vector3, width: float, delay: float, branches: int, rng: RandomNumberGenerator, sway := 0.13, fine := 60) -> Array[Dictionary]:
	var points := PackedVector3Array([from, to])
	# Drawn: a few wide bends rather than many small ones.
	var throw := from.distance_to(to) * sway * (1.35 if illustrated else 1.0)
	while points.size() < fine:
		var finer := PackedVector3Array()
		for index in points.size() - 1:
			finer.append(points[index])
			finer.append((points[index] + points[index + 1]) * 0.5 + Vector3(rng.randfn(), rng.randfn() * 0.4, rng.randfn()) * throw * 0.5)
		finer.append(points[-1])
		points = finer
		throw *= 0.4 if illustrated else 0.53
	var lines: Array[Dictionary] = [{"points": points, "width": width, "delay": delay, "taper": 0.75}]
	for branch in branches:
		var start := rng.randi_range(6, points.size() - 14)
		var way := (to - from) * rng.randf_range(0.14, 0.36) * (1.0 - float(start) / points.size() * 0.5)
		way += Vector3(rng.randfn(), rng.randfn() * 0.25, rng.randfn()) * way.length() * 0.62
		for line in bolt(points[start], points[start] + way, width * rng.randf_range(0.3, 0.55), delay + 0.012, 0, rng, 0.17, 15):
			line.taper = 0.1
			lines.append(line)
	return lines
