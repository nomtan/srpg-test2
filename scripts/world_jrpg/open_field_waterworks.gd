extends RefCounted
## Builds the open field's water: the lake and sea sheets, the river ribbons, the
## curved waterfalls between them with the crags that frame them, and the spray at their feet
## and along the sea cliffs. JRPGWorldSample2/3/4 share it; the layouts stay in the worlds.
const Props = preload("res://scripts/world_jrpg/open_field_props.gd")
const STILL_SHADER = preload("res://scripts/world_jrpg/open_field_water.gdshader")
const RIVER_SHADER = preload("res://scripts/world_jrpg/open_field_river.gdshader")
const FALL_SHADER = preload("res://scripts/world_jrpg/open_field_waterfall.gdshader")
const SPRAY_SHADER = preload("res://scripts/world_jrpg/open_field_spray.gdshader")
const BURST_SHADER = preload("res://scripts/world_jrpg/open_field_burst.gdshader")
const CELLS = preload("res://assets/terrain/toon/water_cells.png")
const WAVES = preload("res://assets/terrain/nature/water_waves.png")
const FOAM = preload("res://assets/terrain/nature/water_foam.png")
const FLOW = preload("res://assets/terrain/toon/water_flow.png")
## Falls this close together (m along the river) drop as one tall sheet.
const FALL_MERGE := 2
## Gravity (m/s2) of the falling water: a little gentler than life, so the drop reads.
const FALL_GRAVITY := 7.0
## How far (m) the middle of a lip reaches out past its sides.
const LIP_BOW := 0.9
## The falling sheet starts this far (m) up the river, fading in over the ribbon.
const FALL_LEAD := 3.2
## Spray is drawn within this distance (m) of the camera, sea-cliff bursts farther.
const SPRAY_RANGE := 110.0
const BURST_RANGE := 170.0
## Meters between two bursts along the sea cliffs.
const BURST_SPACING := 13.0
## Half the length (m) of wall one burst climbs (HALF_WIDTH in its shader).
const BURST_HALF := 5.5
enum { PUFF, DROP, MIST, BURST }

## Per time of day (morning, day, evening, night): the light on the unshaded spray.
const SPRAY_TINTS := [Color(1.0, 0.95, 0.88), Color(1.0, 1.0, 1.0), Color(1.0, 0.96, 0.92), Color(0.30, 0.38, 0.56)]

static var spray_materials: Dictionary = {}

static func material(shader: Shader) -> ShaderMaterial:
	var built := ShaderMaterial.new()
	built.shader = shader
	built.set_shader_parameter("waves_tex", WAVES)
	built.set_shader_parameter("foam_tex", FOAM)
	if shader == FALL_SHADER:
		built.set_shader_parameter("cells_tex", CELLS)
		built.set_shader_parameter("flow_tex", FLOW)
	# The rivers run in over the lake and the sea, the falls and their foam over the rivers.
	built.render_priority = [STILL_SHADER, RIVER_SHADER, FALL_SHADER].find(shader)
	return built

static func sea_material() -> ShaderMaterial:
	var sea := material(STILL_SHADER)
	sea.set_shader_parameter("absorption", Vector3(0.42, 0.10, 0.075))
	sea.set_shader_parameter("scatter", Color(0.09, 0.38, 0.49))
	sea.set_shader_parameter("wave_size", 1.7)
	sea.set_shader_parameter("wave_height", 0.24)
	sea.set_shader_parameter("surf", 1.0)
	return sea

## Hands the time of day and weather to the water materials and the spray. `sky` is the sky's
## own material, whose colors the water mirrors.
static func sync(materials: Array, time_index: int, weather_index: int, sky: ShaderMaterial) -> void:
	var overcast := weather_index != 0
	var tint: Color = SPRAY_TINTS[time_index]
	if overcast: tint = tint.darkened(0.12)
	for water: ShaderMaterial in materials:
		water.set_shader_parameter("sky_color", sky.get_shader_parameter("horizon"))
		water.set_shader_parameter("sky_zenith", sky.get_shader_parameter("zenith"))
	for kind in [PUFF, DROP, MIST, BURST]: _spray_material(kind).set_shader_parameter("tint", tint)

# --- Still water --------------------------------------------------------------

## Distance (m) to the shore for every point of a depth grid (0 on land): the shoreline is
## placed between the points where the depth changes sign, then spread by a chamfer sweep.
static func shore_distances(depths: PackedFloat32Array, size: Vector2i, step: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(depths.size())
	out.fill(1000.0)
	var w := size.x
	for j in size.y:
		for i in w:
			var k := j * w + i
			var d := depths[k]
			if d <= 0.0:
				out[k] = 0.0
				continue
			for q: Vector2i in [Vector2i(i - 1, j), Vector2i(i + 1, j), Vector2i(i, j - 1), Vector2i(i, j + 1)]:
				if q.x < 0 or q.y < 0 or q.x >= w or q.y >= size.y: continue
				var other := depths[q.y * w + q.x]
				if other <= 0.0: out[k] = minf(out[k], step * d / (d - other))
	var diagonal := step * 1.4142
	for j in size.y:
		for i in w:
			var k := j * w + i
			var best := out[k]
			if i > 0: best = minf(best, out[k - 1] + step)
			if j > 0:
				best = minf(best, out[k - w] + step)
				if i > 0: best = minf(best, out[k - w - 1] + diagonal)
				if i < w - 1: best = minf(best, out[k - w + 1] + diagonal)
			out[k] = best
	for j in range(size.y - 1, -1, -1):
		for i in range(w - 1, -1, -1):
			var k := j * w + i
			var best := out[k]
			if i < w - 1: best = minf(best, out[k + 1] + step)
			if j < size.y - 1:
				best = minf(best, out[k + w] + step)
				if i < w - 1: best = minf(best, out[k + w + 1] + diagonal)
				if i > 0: best = minf(best, out[k + w - 1] + diagonal)
			out[k] = best
	return out

static func new_sheet() -> Dictionary:
	return {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "colors": PackedColorArray(), "uvs": PackedVector2Array(), "indices": PackedInt32Array()}

## Appends the grid lo + (i, j) * step of still water at `level` to `sheet`, leaving out cells
## wholly drier than `dry` and those inside the `hole` rectangle (another grid's ground). With
## `swell` the surface heaves (the shader's swell), calmed toward the grid's own edge.
static func add_grid(sheet: Dictionary, lo: Vector2i, step: int, size: Vector2i, level: float, depths: PackedFloat32Array, fades: PackedFloat32Array, dry: float, hole := Rect2i(), swell := false) -> void:
	var shores := shore_distances(depths, size, step)
	var vertices: PackedVector3Array = sheet.vertices
	var normals: PackedVector3Array = sheet.normals
	var colors: PackedColorArray = sheet.colors
	var uvs: PackedVector2Array = sheet.uvs
	var indices: PackedInt32Array = sheet.indices
	var base := vertices.size()
	for j in size.y:
		for i in size.x:
			var k := j * size.x + i
			var rim := mini(mini(i, size.x - 1 - i), mini(j, size.y - 1 - j)) * step
			vertices.append(Vector3(lo.x + i * step, level, lo.y + j * step))
			normals.append(Vector3.UP)
			colors.append(Color(clampf(depths[k] / 8.0, 0.0, 1.0), fades[k], smoothstep(0.0, 24.0, rim) if swell else 0.0))
			uvs.append(Vector2(shores[k], 0.0))
	for j in size.y - 1:
		for i in size.x - 1:
			if hole.has_area() and hole.encloses(Rect2i(lo + Vector2i(i, j) * step, Vector2i(step, step))): continue
			var k := j * size.x + i
			if maxf(maxf(depths[k], depths[k + 1]), maxf(depths[k + size.x], depths[k + size.x + 1])) < dry: continue
			var a := base + k
			indices.append_array([a, a + 1, a + size.x, a + 1, a + size.x + 1, a + size.x])
	# Packed arrays are values: hand the grown copies back.
	sheet.vertices = vertices
	sheet.normals = normals
	sheet.colors = colors
	sheet.uvs = uvs
	sheet.indices = indices

static func add_sheet(world: Node3D, sheet: Dictionary, water: Material, sheet_name: String) -> void:
	var node := MeshInstance3D.new()
	node.name = sheet_name
	node.mesh = world._array_mesh(sheet.vertices, sheet.normals, sheet.colors, sheet.indices, water, sheet.uvs)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The swell lifts the surface out of its flat bounds.
	node.extra_cull_margin = 1.0
	world.add_child(node)

## Bursts of spray where the sea beats on cliffs: grid points in deep water with high rock
## within two cells, spread BURST_SPACING apart.
static func sea_bursts(world: Node3D, lo: Vector2i, step: int, size: Vector2i, level: float, depths: PackedFloat32Array) -> void:
	var root := Node3D.new()
	root.name = "SeaBursts"
	world.add_child(root)
	var taken := {}
	# The falls into the sea have their own spray: x, z = foot, y = keep-out radius.
	var feet: Array[Vector3] = []
	for river: Dictionary in world.rivers:
		for fall in _falls(river):
			var foot := _frame(world, river, fall.foot)
			feet.append(Vector3(foot.at.x, float(foot.half) + BURST_HALF + 2.0, foot.at.y))
	for j in range(2, size.y - 2):
		for i in range(2, size.x - 2):
			var k := j * size.x + i
			if depths[k] < 0.8 or depths[k] > 6.0: continue
			var toward := Vector2.ZERO
			for q: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				if depths[k + q.y * size.x + q.x] < 0.0 and depths[k + (q.y * size.x + q.x) * 2] < -4.0: toward += Vector2(q)
			if toward == Vector2.ZERO: continue
			var p := Vector2(lo + Vector2i(i, j) * step)
			var cell := Vector2i((p / BURST_SPACING).floor())
			if taken.has(cell): continue
			taken[cell] = true
			toward = toward.normalized()
			# Walk in to the rock face, so the burst sits on the waterline.
			for n in step * 4:
				if world._expanded_height(p.x + toward.x * 0.5, p.y + toward.y * 0.5) > level: break
				p += toward * 0.5
			if feet.any(func(foot: Vector3) -> bool: return Vector2(foot.x, foot.z).distance_to(p) < foot.y): continue
			var node := Node3D.new()
			node.position = Vector3(p.x, level, p.y)
			node.basis = Basis(Vector3(-toward.y, 0, toward.x), Vector3.UP, Vector3(-toward.x, 0, -toward.y))
			root.add_child(node)
			var burst := MeshInstance3D.new()
			burst.name = "Splash"
			burst.mesh = _burst_mesh(world, node, level)
			burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			burst.visibility_range_end = BURST_RANGE
			node.add_child(burst)

## One wave's splash against the rock behind `node` (local +Z out to sea), launched and torn
## apart by open_field_burst.gdshader: two sheets of white water, drops, haze and the foam at
## their foot, all rooted along the true waterline.
static func _burst_mesh(world: Node3D, node: Node3D, level: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([node.position, world.world_seed])
	var seed := rng.randf()
	# Where the water meets the rock, every 0.5 m along the wall.
	var line := PackedFloat32Array()
	var stops := roundi(BURST_HALF * 4.0)
	for n in stops + 1:
		var x := n * 0.5 - BURST_HALF
		var z := 2.5
		while z > -2.5:
			var q := node.position + node.basis * Vector3(x, 0, z - 0.25)
			if world._expanded_height(q.x, q.z) > level: break
			z -= 0.25
		line.append(z)
	for smoothing in 2:
		var soft := line.duplicate()
		for n in range(1, stops): soft[n] = (line[n - 1] + line[n] * 2.0 + line[n + 1]) * 0.25
		line = soft
	var foot := func(x: float) -> Vector3:
		var at := clampf((x + BURST_HALF) * 2.0, 0.0, stops - 0.001)
		return Vector3(x, 0, lerpf(line[int(at)], line[int(at) + 1], at - int(at)))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	# The strips: the foam on the water first, then the sheet on the rock and one before it.
	for strip: Array in [[3, 3, 0.0, 0.0], [0, 8, 0.0, 0.0], [0, 8, 1.0, 0.35]]:
		var across := 44
		var rows: int = strip[1]
		var first := vertices.size()
		for k in across + 1:
			var root: Vector3 = foot.call((float(k) / across * 2.0 - 1.0) * BURST_HALF) + Vector3(0, 0, strip[3])
			for r in rows + 1:
				vertices.append(root)
				normals.append(Vector3.BACK)
				colors.append(Color(strip[2], 0, 0, 0))
				uvs.append(Vector2(float(strip[2]) * 3.7, float(r) / rows))
				uv2s.append(Vector2(strip[0], seed))
			if k == 0: continue
			for r in rows:
				var a := first + (k - 1) * (rows + 1) + r
				indices.append_array([a, a + 1, a + rows + 1, a + 1, a + rows + 2, a + rows + 1])
	for part: Array in [[2, 9], [1, 220]]:
		for n in int(part[1]):
			var root: Vector3 = foot.call(rng.randf_range(-1.0, 1.0) * (BURST_HALF - 0.5)) + Vector3(0, 0, 0.2)
			var chance := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
			var a := vertices.size()
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				vertices.append(root)
				normals.append(Vector3.BACK)
				colors.append(chance)
				uvs.append(corner)
				uv2s.append(Vector2(part[0], seed))
			indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _spray_material(BURST))
	# The shader throws the water far out of the flat mesh.
	mesh.custom_aabb = AABB(Vector3(-BURST_HALF - 3.0, -1.0, -4.0), Vector3(BURST_HALF * 2.0 + 6.0, 8.0, 12.0))
	return mesh

# --- Rivers -------------------------------------------------------------------

## Every river of world.rivers: ribbons over the running reaches, a curved sheet at each fall,
## its framing crags and spray.
static func build_rivers(world: Node3D, river_material: ShaderMaterial, fall_material: ShaderMaterial) -> void:
	var root := Node3D.new()
	root.name = "Rivers"
	world.add_child(root)
	# Four crags for the banks, four boulders for the stream.
	var crags: Array = [[], [], [], [], [], [], [], []]
	var ledges := SurfaceTool.new()
	ledges.begin(Mesh.PRIMITIVE_TRIANGLES)
	for river: Dictionary in world.rivers:
		var falls := _falls(river)
		_ribbon(world, root, river, falls, river_material)
		for fall: Dictionary in falls:
			_fall_sheet(world, root, river, fall, fall_material)
			_fall_ledge(world, river, fall, ledges)
			_fall_crags(world, river, fall, crags)
			_fall_spray(world, root, river, fall)
	for v in 8: world._multimesh(root, Props.mesh("crag" if v < 4 else "rock", v % 4), crags[v], Props.cliff_material(1.0 if v < 4 else 0.35), "FallCrag_%d" % v)
	ledges.generate_normals()
	ledges.set_material(Props.cliff_material(0.12))
	var ledge := MeshInstance3D.new()
	ledge.name = "FallLedges"
	ledge.mesh = ledges.commit()
	root.add_child(ledge)

## The rock a fall drops over: the river's bed carried out under the lip, then a worn wall
## down behind the sheet, where the ground alone would leave a gap below the water.
static func _fall_ledge(world: Node3D, river: Dictionary, fall: Dictionary, st: SurfaceTool) -> void:
	var across := 24
	var depths: PackedFloat32Array = river.depths
	var lip := _frame(world, river, fall.lip)
	var bed: float = clampf(depths[clampi(int(fall.lip) - 3, 0, depths.size() - 1)], 0.3, 1.6) + 0.12
	var rough := FastNoiseLite.new()
	rough.seed = hash([river.name, int(fall.lip)])
	rough.frequency = 0.55
	var drop: float = float(fall.top) - float(fall.bottom)
	# Rows as [m past the lip, m below the water's level there]: up the river, over, down.
	var rows: Array = [[-4.0, bed + 0.25], [-2.6, bed], [-1.4, bed * 0.75], [-0.7, minf(bed * 0.5, 0.45)], [-0.35, 0.36], [-0.22, 0.75]]
	for n in range(1, 8): rows.append([-0.25 - 0.10 * n + 0.12 * (n % 2), 0.75 + (drop + 0.4) * n / 7.0])
	for r in rows.size():
		for k in across + 1:
			var u := float(k) / across * 2.0 - 1.0
			var p: Vector2 = lip.at + lip.side * u * (float(lip.half) + 0.9) + lip.along * (_lip_bow(u, fall.top) + float(rows[r][0]))
			var y: float = float(fall.top) - float(rows[r][1])
			var chip := rough.get_noise_3d(p.x * 2.0, y * 1.4, p.y * 2.0)
			# The banks rise at both ends.
			y += smoothstep(0.86, 1.0, absf(u)) * minf(float(rows[r][1]), bed) * 0.8
			p += lip.along * minf(chip * 0.55, 0.1)
			if r < 4: y += chip * 0.18
			st.set_color(Color(0.9, 0.9, 0.9) if r < 5 else Color(0.62, 0.62, 0.62))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(p.x, y, p.y))
	var first := int(st.get_meta("points", 0))
	st.set_meta("points", first + rows.size() * (across + 1))
	for r in rows.size() - 1:
		for k in across:
			var a := first + r * (across + 1) + k
			var c := a + across + 1
			for index in [a, c, a + 1, a + 1, c, c + 1]: st.add_index(index)

## The river's falls as {lip, foot (both positions along the samples), top, bottom}; steps at
## most FALL_MERGE m apart fall as one.
static func _falls(river: Dictionary) -> Array[Dictionary]:
	var falls: Array[Dictionary] = []
	var levels: PackedFloat32Array = river.levels
	var last := -100
	for i in range(1, levels.size()):
		if levels[i] >= levels[i - 1] - 0.01: continue
		if i - last > FALL_MERGE: falls.append({"lip": float(i), "top": levels[i - 1]})
		var fall: Dictionary = falls[-1]
		fall.bottom = levels[i]
		fall.last = i
		fall.foot = i + 0.9 + (float(fall.top) - levels[i]) * 0.09
		last = i
	return falls

## Center, across and downstream directions and half width at a position along the samples.
static func _frame(world: Node3D, river: Dictionary, at: float) -> Dictionary:
	var points: Array = river.points
	var widths: PackedFloat32Array = river.widths
	var i := clampi(floori(at), 0, points.size() - 2)
	var t := at - i
	var side: Vector2 = (world._river_side(points, i) as Vector2).lerp(world._river_side(points, i + 1), clampf(t, 0.0, 1.0)).normalized()
	return {"at": (points[i] as Vector2).lerp(points[i + 1], t), "side": side, "along": Vector2(side.y, -side.x), "half": lerpf(widths[i], widths[i + 1], clampf(t, 0.0, 1.0))}

static func _ribbon(world: Node3D, root: Node3D, river: Dictionary, falls: Array[Dictionary], water: Material) -> void:
	var across := 14
	var width := across + 1
	var levels: PackedFloat32Array = river.levels
	var depths: PackedFloat32Array = river.depths
	var fades: PackedFloat32Array = river.fades
	var count := levels.size()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	for reach in falls.size() + 1:
		# A reach runs from just behind the fall above it to the lip of the next.
		var above: Dictionary = falls[reach - 1] if reach > 0 else {}
		var next: Dictionary = falls[reach] if reach < falls.size() else {}
		var from := 0.0 if above.is_empty() else float(above.last) - 0.3
		var to := count - 1.0 if next.is_empty() else float(next.lip)
		var level: float = levels[0] if above.is_empty() else above.bottom
		var stops: Array[float] = [from]
		var at := floorf(from) + 1.0
		while at < to - 0.05:
			stops.append(at)
			at += 1.0
		stops.append(to)
		var first := vertices.size() / width
		for r in stops.size():
			var s := stops[r]
			var f := _frame(world, river, s)
			var i := clampi(roundi(s), 0, count - 1)
			# At a lip the bed has already dropped: only the channel itself reaches out over it.
			var hang := smoothstep(1.2, 0.4, to - s) if not next.is_empty() else 0.0
			var half: float = f.half + lerpf(1.6, 0.25, hang)
			var below: float = absf(s - float(above.foot)) if not above.is_empty() else 100.0
			for k in width:
				var u := float(k) / across * 2.0 - 1.0
				var p: Vector2 = f.at + f.side * u * half + f.along * _lip_bow(u, level) * hang
				var bed: float = depths[i] * (1.0 - smoothstep(0.2, 1.0, absf(u) * half / f.half))
				var depth: float = minf(level - world._expanded_height(p.x, p.y), bed + 0.3) if hang > 0.0 else level - world._expanded_height(p.x, p.y)
				vertices.append(Vector3(p.x, level + 0.015, p.y))
				normals.append(Vector3.UP)
				colors.append(Color(clampf(depth / 8.0, 0.0, 1.0), smoothstep(5.0, 0.0, to - s) if not next.is_empty() else 0.0, fades[i], 0.0))
				uvs.append(Vector2(u * half, s))
				uv2s.append(Vector2(f.half, below))
			if r == 0 or maxf(fades[i], fades[clampi(roundi(stops[r - 1]), 0, count - 1)]) <= 0.0: continue
			var row := (first + r - 1) * width
			for k in across:
				var a := row + k
				indices.append_array([a, a + 1, a + width, a + 1, a + width + 1, a + width])
	_add_strip(root, "River_%s" % river.name, vertices, normals, colors, uvs, uv2s, indices, water)

## The falling sheet: it leaves the river FALL_LEAD m above the lip, bends over it, arcs out
## along a parabola and lands at `foot`; a second layer of loose strands hangs in front of it.
static func _fall_sheet(world: Node3D, root: Node3D, river: Dictionary, fall: Dictionary, water: Material) -> void:
	var across := 24
	var down := 20
	var lead := 6
	var width := across + 1
	var drop: float = float(fall.top) - float(fall.bottom)
	var fade: float = (river.fades as PackedFloat32Array)[clampi(int(fall.lip), 0, (river.fades as PackedFloat32Array).size() - 1)]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var indices := PackedInt32Array()
	var lip := _frame(world, river, fall.lip)
	var fall_time := sqrt(2.0 * drop / FALL_GRAVITY)
	# The pattern leaves the river at the speed it goes over the lip with.
	var speed := maxf((float(fall.foot) - float(fall.lip)) / fall_time, 0.6)
	for layer in 2:
		var first := vertices.size()
		var before := lead if layer == 0 else 0
		var rows := before + down + 1
		for r in rows:
			# Even steps in time, so the rows crowd where the sheet bends.
			var time := maxf(float(r - before) / down, 0.0)
			var back := FALL_LEAD * maxf(float(before - r) / lead, 0.0)
			var v := time * time
			var f := _frame(world, river, lerpf(fall.lip, fall.foot, time) - back)
			var side: Vector2 = f.side if back > 0.0 else lip.side
			for k in width:
				var u := float(k) / across * 2.0 - 1.0
				var ripple := sin(u * 9.0 + layer * 2.0 + drop) * 0.10 + sin(u * 21.0 + drop * 3.0) * 0.05
				var out := _lip_bow(u, fall.top) + (0.25 * (1.0 - u * u) + ripple + layer * 0.22) * time
				var half: float = ((f.half if back > 0.0 else lip.half) + 0.25) * (1.0 + 0.05 * v)
				var p: Vector2 = f.at + side * u * half + lip.along * out
				vertices.append(Vector3(p.x, float(fall.top) + 0.02 - (drop + 0.06) * v, p.y))
				colors.append(Color(layer, clampf(drop / 16.0, 0.0, 1.0), fade, smoothstep(FALL_LEAD, FALL_LEAD * 0.15, back)))
				uvs.append(Vector2(u * half, time * fall_time - back / speed))
				uv2s.append(Vector2(u, v))
			if r == 0: continue
			for k in across:
				var a := first + (r - 1) * width + k
				indices.append_array([a, a + 1, a + width, a + 1, a + width + 1, a + width])
		# Normals off the grid itself, so the light runs around the bend.
		for r in rows:
			for k in width:
				var du := vertices[first + r * width + mini(k + 1, across)] - vertices[first + r * width + maxi(k - 1, 0)]
				var dv := vertices[first + mini(r + 1, rows - 1) * width + k] - vertices[first + maxi(r - 1, 0) * width + k]
				var normal := du.cross(dv).normalized()
				var outward := Vector3(lip.along.x, 1.0, lip.along.y)
				normals.append(normal if normal.dot(outward) >= 0.0 else -normal)
	_add_strip(root, "Fall_%s_%d" % [river.name, int(fall.lip)], vertices, normals, colors, uvs, uv2s, indices, water)

## The lip's outline: worn back at the banks, tongues of water reaching out between.
static func _lip_bow(u: float, level: float) -> float:
	return LIP_BOW * (1.0 - u * u) + (sin(u * 7.0 + level * 1.7) * 0.22 + sin(u * 15.0 + level) * 0.08) * (1.0 - absf(u))

static func _add_strip(root: Node3D, strip_name: String, vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, uv2s: PackedVector2Array, indices: PackedInt32Array, water: Material) -> void:
	if indices.is_empty(): return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, water)
	var node := MeshInstance3D.new()
	node.name = strip_name
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)

## Crags shoulder the sheet on both banks and boulders break the water at its foot.
static func _fall_crags(world: Node3D, river: Dictionary, fall: Dictionary, crags: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([river.name, int(fall.lip), world.world_seed])
	var drop: float = float(fall.top) - float(fall.bottom)
	var f := _frame(world, river, float(fall.last) + 0.35)
	var foot := _frame(world, river, float(fall.foot) + 0.3)
	for flank in [-1.0, 1.0]:
		for n in 2:
			var radius := rng.randf_range(1.3, 1.8) if n == 0 else rng.randf_range(1.5, 2.2)
			var p: Vector2 = f.at + f.side * flank * (f.half + 0.35 + radius * 0.75 + n * 2.1) + f.along * rng.randf_range(-0.5, 0.1)
			var height := drop + rng.randf_range(0.5, 1.1) + n * 0.5 + 0.9
			_crag(crags, rng, p, float(fall.bottom) - 0.9, radius, height)
			world._block(p, Vector2.ONE * radius * 0.7)
	# A boulder or two stand in the lip and part the sheet.
	var lip := _frame(world, river, fall.lip)
	for n in (2 if lip.half > 5.0 else 1):
		var u := rng.randf_range(0.18, 0.55) * (-1.0 if n == 0 else 1.0)
		var radius := rng.randf_range(0.55, 0.85)
		var p: Vector2 = lip.at + lip.side * u * lip.half + lip.along * (_lip_bow(u, fall.top) - radius * 0.35)
		_boulder(crags, rng, p, float(fall.top) - radius * 0.75, radius * 1.15, rng.randf_range(0.95, 1.3))
	for flank in [-1.0, 1.0]:
		for n in 2:
			var radius := rng.randf_range(0.5, 0.95)
			var p: Vector2 = foot.at + foot.side * flank * foot.half * rng.randf_range(0.72, 1.02) + foot.along * rng.randf_range(-0.2, 2.2)
			_boulder(crags, rng, p, float(fall.bottom) - radius * 0.55, radius * 1.2, rng.randf_range(0.8, 1.2))

static func _crag(crags: Array, rng: RandomNumberGenerator, p: Vector2, base: float, radius: float, height: float) -> void:
	# The rows of a scaled basis: a turn first, then the stretch along the world axes.
	var basis := Basis.from_scale(Vector3(radius, height, radius)) * Basis(Vector3.UP, rng.randf() * TAU)
	(crags[rng.randi_range(0, 3)] as Array).append(Transform3D(basis, Vector3(p.x, base, p.y)))

static func _boulder(crags: Array, rng: RandomNumberGenerator, p: Vector2, base: float, radius: float, tall: float) -> void:
	var basis := Basis.from_scale(Vector3(radius, radius * tall, radius)) * Basis(Vector3.UP, rng.randf() * TAU)
	(crags[rng.randi_range(4, 7)] as Array).append(Transform3D(basis, Vector3(p.x, base, p.y)))

static func _fall_spray(world: Node3D, root: Node3D, river: Dictionary, fall: Dictionary) -> void:
	var f := _frame(world, river, fall.foot)
	var drop: float = float(fall.top) - float(fall.bottom)
	var node := Node3D.new()
	node.name = "Spray_%s_%d" % [river.name, int(fall.lip)]
	node.position = Vector3(f.at.x, float(fall.bottom), f.at.y)
	node.basis = Basis(Vector3(f.side.x, 0, f.side.y), Vector3.UP, Vector3(f.along.x, 0, f.along.y))
	root.add_child(node)
	var half: float = f.half
	var power := sqrt(clampf(drop, 1.0, 12.0) / 5.0)
	node.add_child(_spray(PUFF, int(half * 11.0), Vector3(half * 0.95, 0.05, 0.35), Vector2(0.9, 2.3) * power, 30.0, 1.15))
	node.add_child(_spray(DROP, int(half * 16.0), Vector3(half * 0.95, 0.1, 0.3), Vector2(2.2, 4.2) * power, 34.0, 0.95))
	node.add_child(_spray(MIST, int(half * 3.0), Vector3(half, 0.4, 0.8), Vector2(0.2, 0.7), 40.0, 3.4))

# --- Spray --------------------------------------------------------------------

## The drops of open_field_water_touch.gd.
static func drop_material() -> ShaderMaterial: return _spray_material(DROP)

static func _spray_material(kind: int) -> ShaderMaterial:
	if not spray_materials.has(kind):
		var built := ShaderMaterial.new()
		built.shader = BURST_SHADER if kind == BURST else SPRAY_SHADER
		built.render_priority = 3
		built.set_shader_parameter("cells_tex", CELLS)
		if kind == BURST:
			built.set_shader_parameter("flow_tex", FLOW)
		else:
			built.set_shader_parameter("kind", kind)
			built.set_shader_parameter("opacity", [0.5, 0.85, 0.20][kind])
		spray_materials[kind] = built
	return spray_materials[kind]

## One emitter: `box` half extents, launch speeds (m/s) up and a little toward local +Z.
static func _spray(kind: int, amount: int, box: Vector3, speed: Vector2, spread: float, lifetime: float) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box
	process.direction = Vector3(0, 1, 0.45)
	process.spread = spread
	process.initial_velocity_min = speed.x
	process.initial_velocity_max = speed.y
	process.gravity = [Vector3(0, -3.6, 0), Vector3(0, -8.5, 0), Vector3(0, 0.15, 0)][kind]
	process.damping_min = [0.4, 0.0, 0.2][kind]
	process.damping_max = [1.0, 0.0, 0.4][kind]
	process.scale_min = [0.6, 0.03, 2.6][kind]
	process.scale_max = [1.4, 0.08, 5.0][kind]
	process.lifetime_randomness = 0.35
	var curve := Curve.new()
	for point: Vector2 in [[Vector2(0, 0.35), Vector2(0.25, 0.9), Vector2(1, 1.0)], [Vector2(0, 1), Vector2(0.7, 0.9), Vector2(1, 0.2)], [Vector2(0, 0.6), Vector2(1, 1)]][kind]: curve.add_point(point)
	var scale_curve := CurveTexture.new()
	scale_curve.curve = curve
	process.scale_curve = scale_curve
	# COLOR.r = a random seed per particle, COLOR.a = the life left.
	process.color_initial_ramp = _ramp(Color(0, 1, 1, 1), Color(1, 1, 1, 1))
	process.color_ramp = _ramp(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	var quad := QuadMesh.new()
	quad.material = _spray_material(kind)
	var particles := GPUParticles3D.new()
	particles.name = ["Puffs", "Drops", "Mist"][kind]
	particles.amount = maxi(amount, 2)
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.randomness = 0.6
	particles.process_material = process
	particles.draw_pass_1 = quad
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-box.x - 3.0, -2.0, -4.0), Vector3(box.x * 2.0 + 6.0, 9.0, 9.0))
	particles.visibility_range_end = SPRAY_RANGE
	return particles

static func _ramp(from: Color, to: Color) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 32
	return texture
