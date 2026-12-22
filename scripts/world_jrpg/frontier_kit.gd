extends RefCounted
## Shapes the frontier's landmarks are built from. A Mesher gathers any number of parts into
## one surface: dressed blocks with worn, bevelled edges, turned profiles (columns, domes,
## spires) and sweeps along a curve (ribs, horns, roots). It is plain data, so cells mesh
## on worker threads. COLOR.r is ambient occlusion, as the open field's stone expects.
## The native plants of the frontier's biomes are made here too.
const Props = preload("res://scripts/world_jrpg/open_field_props.gd")
static var plants: Dictionary = {}
static var materials: Dictionary = {}

class Mesher:
	static var block_index := _block_indices()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	func vertex(at: Vector3, normal: Vector3, shade: float) -> void:
		vertices.append(at)
		normals.append(normal)
		colors.append(Color(shade, shade, shade))

	## A block of `size` centered on `xf`. `wear` (m) pushes each corner about, so no two
	## stones match; the draw comes from the block's own place.
	func block(xf: Transform3D, size: Vector3, bevel: float, wear: float) -> void:
		var base := vertices.size()
		var half := size * 0.5
		var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.6)
		var seed := hash(xf.origin * 8.0)
		var basis := xf.basis
		var axes := [basis.x.normalized(), basis.y.normalized(), basis.z.normalized()]
		for corner in 8:
			var s := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
			var h := hash(seed + corner * 7919)
			var push := Vector3((h & 255) - 128, ((h >> 8) & 255) - 128, ((h >> 16) & 255) - 128) / 128.0 * wear
			for axis in 3:
				var p := half - Vector3.ONE * cut
				p[axis] = half[axis]
				var normal: Vector3 = axes[axis] * s[axis]
				vertex(xf * (p * s + push), normal, 0.74 if s.y < 0.0 else 1.0)
		for i in block_index: indices.append(base + i)

	## A lathe profile (x = radius, y = height, bottom to top) around xf's up axis.
	func turn(xf: Transform3D, profile: PackedVector2Array, sides: int, flute := 0.0) -> void:
		var base := vertices.size()
		var top := maxf(profile[-1].y, 0.01)
		for r in profile.size():
			var before := profile[maxi(r - 1, 0)]
			var after := profile[mini(r + 1, profile.size() - 1)]
			var slope := (after - before).normalized()
			for i in sides + 1:
				var a := float(i) / sides * TAU
				var out := Vector3(cos(a), 0, sin(a))
				var radius := profile[r].x * (1.0 - flute * float(i % 2))
				vertex(xf * (out * radius + Vector3.UP * profile[r].y), (xf.basis * (out * slope.y - Vector3.UP * slope.x)).normalized(),
					lerpf(0.66, 1.0, smoothstep(0.0, 0.25, profile[r].y / top)) * (1.0 - flute * 1.5 * float(i % 2)))
		_stitch(base, profile.size(), sides)

	## A tapering limb through `points` with a radius at each.
	func sweep(points: PackedVector3Array, radii: PackedFloat32Array, sides: int, rough := 0.0) -> void:
		var base := vertices.size()
		var side := Vector3.RIGHT
		for r in points.size():
			var along := (points[mini(r + 1, points.size() - 1)] - points[maxi(r - 1, 0)]).normalized()
			side = (side - along * side.dot(along))
			if side.length_squared() < 0.01: side = along.cross(Vector3.FORWARD)
			side = side.normalized()
			var other := side.cross(along)
			for i in sides + 1:
				var a := float(i % sides) / sides * TAU
				var out := side * cos(a) + other * sin(a)
				var h := hash(points[r] * 4.0) + (i % sides) * 7919
				var bump := 1.0 + ((hash(h) & 255) / 255.0 - 0.5) * rough
				vertex(points[r] + out * radii[r] * bump, out, lerpf(0.7, 1.0, float(r) / points.size()))
		_stitch(base, points.size(), sides)

	func _stitch(base: int, rows: int, sides: int) -> void:
		for r in rows - 1:
			for i in sides:
				var a := base + r * (sides + 1) + i
				var b := a + 1
				var c := a + sides + 1
				indices.append_array([a, b, c, b, c + 1, c])

	## Another mesh's first surface (its arrays, read on the main thread).
	func mesh(xf: Transform3D, arrays: Array) -> void:
		var base := vertices.size()
		var turned := xf.basis.inverse().transposed()
		var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var shade: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in from.size():
			vertices.append(xf * from[i])
			normals.append((turned * facing[i]).normalized())
			colors.append(shade[i])
		for i: int in arrays[Mesh.ARRAY_INDEX]: indices.append(base + i)

	func surface() -> Array:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		return arrays

	## The bevelled block's triangles over its 24 vertices (corner * 3 + axis), wound clockwise
	## seen from outside.
	static func _block_indices() -> PackedInt32Array:
		var at := func(v: int) -> Vector3:
			var corner := v / 3
			var p := Vector3.ONE * 0.8
			p[v % 3] = 1.0
			return p * Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
		var out: Array[int] = []
		var tri := func(a: int, b: int, c: int) -> void:
			var pa: Vector3 = at.call(a)
			var pb: Vector3 = at.call(b)
			var pc: Vector3 = at.call(c)
			if (pb - pa).cross(pc - pa).dot(pa + pb + pc) > 0.0: out.append_array([a, c, b])
			else: out.append_array([a, b, c])
		for axis in 3:
			var u := 1 << ((axis + 1) % 3)
			var v := 1 << ((axis + 2) % 3)
			for side in 2:
				var c := side << axis
				tri.call(c * 3 + axis, (c | u) * 3 + axis, (c | v) * 3 + axis)
				tri.call((c | u) * 3 + axis, (c | u | v) * 3 + axis, (c | v) * 3 + axis)
			# The four edges running along this axis, between the other two faces.
			var a1 := (axis + 1) % 3
			var a2 := (axis + 2) % 3
			for k in 4:
				var c := (k & 1) * u + (k >> 1) * v
				var d := c | (1 << axis)
				tri.call(c * 3 + a1, d * 3 + a1, c * 3 + a2)
				tri.call(d * 3 + a1, d * 3 + a2, c * 3 + a2)
		for c in 8: tri.call(c * 3, c * 3 + 1, c * 3 + 2)
		return PackedInt32Array(out)

# --- Materials ------------------------------------------------------------------------

static func material(kind: String) -> Material:
	if materials.has(kind): return materials[kind]
	var built: Material
	match kind:
		"pale": built = Props.rock_material(Color("a5a398"), 0.8)
		"sand": built = Props.rock_material(Color("ad9477"), 0.6)
		"rose": built = Props.rock_material(Color("93675a"), 0.4)
		"slate": built = Props.rock_material(Color("8b8792"), 0.35)
		"crypt": built = Props.rock_material(Color("8a8590"), 0.0)
		"bone": built = Props.rock_material(Color("aaa191"), 0.0)
		"sandrock": built = Props.rock_material(Color("9c7f6a"), 0.5, true)
		"bark": built = Props.rock_material(Color("6d5641"), 1.0, true)
		"obsidian": built = Props.rock_material(Color("3a3344"), 0.0)
		"gold":
			built = Props.flat(Color("c89a45"), 0.38)
			(built as StandardMaterial3D).metallic = 0.55
		"bronze": built = Props.flat(Color("6d8f7c"), 0.5)
		"fire", "rift", "moon":
			var glow := StandardMaterial3D.new()
			var tone := Color({"fire": "ff9a3c", "rift": "ff2a4d", "moon": "9ff3e6"}[kind])
			glow.albedo_color = Color(0.02, 0.01, 0.02)
			glow.emission_enabled = true
			glow.emission = tone
			glow.emission_energy_multiplier = {"fire": 1.15, "rift": 1.1, "moon": 0.95}[kind]
			built = glow
	materials[kind] = built
	return built

# --- Plants ------------------------------------------------------------------------------

static func plant_material(kind: String) -> Material:
	match kind:
		"fern", "aloe", "husk", "palm": return Props.foliage_material()
		"shard": return material("obsidian")
		"sandrock": return Props.rock_material(Color("9c7f6a"), 0.5, true)
		"glowcap":
			if not materials.has("glowcap"):
				var cap := StandardMaterial3D.new()
				cap.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				cap.vertex_color_use_as_albedo = true
				cap.vertex_color_is_srgb = true
				materials["glowcap"] = cap
			return materials["glowcap"]
	return null

static func plant(mesh_key: String) -> Mesh:
	if plants.has(mesh_key): return plants[mesh_key]
	var variant := int(mesh_key.get_slice("_", 1))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(mesh_key)
	var built: Mesh
	match mesh_key.get_slice("_", 0):
		"sandrock": built = Props.mesh("rock", variant)
		"shard": built = _shard(rng)
		"husk": built = _husk(rng)
		"aloe": built = _leaves(rng, 15, 0.9, 0.17, Color("5f7352"), Color("a3a86a"), 0.35, 0.0)
		"fern": built = _leaves(rng, 9, 1.0, 0.20, Color("1f4a36"), Color("4f8a4c"), 1.15, 0.5)
		"palm": built = _palm(rng)
		"glowcap": built = _glowcap(rng)
		_: return null
	plants[mesh_key] = built
	return built

static func _tri(st: SurfaceTool, points: Array, normal: Vector3, tones: Array, wind: Array) -> void:
	for i in 3:
		st.set_color(tones[i])
		st.set_uv(Vector2(wind[i], 1.0))
		st.set_normal(normal)
		st.add_vertex(points[i])

## A rosette of folded blades. `droop` bends the tips down, `wind` lets them sway.
static func _leaves(rng: RandomNumberGenerator, count: int, reach: float, width: float, dark: Color, light: Color, droop: float, wind: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in count: _blade(st, Vector3.ZERO, k * 2.399 + rng.randf_range(-0.2, 0.2), lerpf(1.25, 0.45, float(k) / count) , reach * rng.randf_range(0.75, 1.1), width, dark, light, droop, wind)
	return st.commit()

static func _blade(st: SurfaceTool, root: Vector3, turn: float, rise: float, reach: float, width: float, dark: Color, light: Color, droop: float, wind: float) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var side := Vector3(-out.z, 0, out.x)
	var spine: Array = []
	for i in 5:
		var t := i / 4.0
		spine.append(root + (out * cos(rise) + Vector3.UP * sin(rise)) * reach * t - Vector3.UP * droop * reach * t * t * 0.6)
	for i in 4:
		var t0 := i / 4.0
		var t1 := (i + 1) / 4.0
		var w0 := width * reach * (0.35 + 1.3 * t0) * (1.0 - t0) + 0.01
		var w1 := width * reach * (0.35 + 1.3 * t1) * (1.0 - t1)
		var a: Vector3 = spine[i]
		var b: Vector3 = spine[i + 1]
		var c0 := dark.lerp(light, t0)
		var c1 := dark.lerp(light, t1)
		for flank: float in [-1.0, 1.0]:
			var lift := Vector3.UP * width * reach * 0.35
			var n := (Vector3.UP + side * flank * 0.5).normalized()
			_tri(st, [a, b, a + side * flank * w0 + lift * (1.0 - t0)], n, [c0, c1, c0.lightened(0.08)], [wind * t0, wind * t1, wind * t0])
			_tri(st, [b, b + side * flank * w1 + lift * (1.0 - t1), a + side * flank * w0 + lift * (1.0 - t0)], n, [c1, c1.lightened(0.08), c0.lightened(0.08)], [wind * t1, wind * t1, wind * t0])

static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, tone: Color) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.FORWARD if absf(along.z) < 0.8 else Vector3.RIGHT).normalized()
	var other := side.cross(along)
	for i in 6:
		var u := side * cos(i * TAU / 6.0) + other * sin(i * TAU / 6.0)
		var v := side * cos((i + 1) * TAU / 6.0) + other * sin((i + 1) * TAU / 6.0)
		var shade := tone.darkened(0.14 * float(i % 2))
		_tri(st, [a + u * r0, a + v * r0, b + u * r1], (u + v).normalized(), [shade, shade, shade], [0, 0, 0])
		_tri(st, [a + v * r0, b + v * r1, b + u * r1], (u + v).normalized(), [shade, shade, shade], [0, 0, 0])

## A burnt, leafless tree, wrung round by the wind that killed it.
static func _husk(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tone := Color("3d3338")
	var at := Vector3(0, -0.3, 0)
	var heading := Vector3(rng.randf_range(-0.2, 0.2), 1, rng.randf_range(-0.2, 0.2))
	var radius := 0.34
	for k in 6:
		heading = (heading + Vector3(rng.randf_range(-0.45, 0.45), 0.25, rng.randf_range(-0.45, 0.45))).normalized()
		var next := at + heading * rng.randf_range(0.8, 1.15)
		_limb(st, at, next, radius, radius * 0.78, tone)
		if k >= 2:
			var branch := (Vector3(rng.randf_range(-1, 1), rng.randf_range(0.1, 0.7), rng.randf_range(-1, 1))).normalized()
			var mid := next + branch * rng.randf_range(0.8, 1.5)
			_limb(st, next, mid, radius * 0.5, radius * 0.24, tone)
			_limb(st, mid, mid + (branch + Vector3.UP * rng.randf_range(-0.3, 0.9)).normalized() * 0.9, radius * 0.24, 0.015, tone)
		at = next
		radius *= 0.78
	return st.commit()

static func _palm(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := Vector3(0, -0.3, 0)
	var lean := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
	for k in 7:
		var next := at + Vector3(0, 0.95, 0) + lean * (0.3 + k * 0.16)
		_limb(st, at, next, 0.24 - k * 0.018, 0.21 - k * 0.018, Color("85694a").darkened(0.12 * float(k % 2)))
		at = next
	for k in 13: _blade(st, at, k * 2.399, rng.randf_range(-0.05, 0.95), rng.randf_range(2.3, 3.0), 0.16, Color("3f6b3a"), Color("8fa552"), 1.0, 0.7)
	return st.commit()

## A cluster of split volcanic glass.
static func _shard(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var tall := rng.randf_range(1.5, 2.3) if k > 0 else rng.randf_range(2.9, 4.3)
		var foot := Vector3(rng.randf_range(-0.7, 0.7), -1.0, rng.randf_range(-0.7, 0.7)) if k > 0 else Vector3(0, -1.0, 0)
		var tip := foot + Vector3(foot.x * 0.7 + rng.randf_range(-0.3, 0.3), tall, foot.z * 0.7 + rng.randf_range(-0.3, 0.3))
		var wide := tall * 0.17
		for i in 5:
			var u := Vector3(cos(i * TAU / 5.0), 0, sin(i * TAU / 5.0)) * wide
			var v := Vector3(cos((i + 1) * TAU / 5.0), 0, sin((i + 1) * TAU / 5.0)) * wide
			var shoulder := foot.lerp(tip, 0.68)
			var n := (u + v).normalized()
			var low := Color(0.5, 0.5, 0.5)
			_tri(st, [foot + u, foot + v, shoulder + u * 0.85], n, [low, low, Color.WHITE], [0, 0, 0])
			_tri(st, [foot + v, shoulder + v * 0.85, shoulder + u * 0.85], n, [low, Color.WHITE, Color.WHITE], [0, 0, 0])
			_tri(st, [shoulder + u * 0.85, shoulder + v * 0.85, tip], (n + Vector3.UP * 0.5).normalized(), [Color.WHITE, Color.WHITE, Color.WHITE], [0, 0, 0])
	return st.commit()

static func _glowcap(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var foot := Vector3(rng.randf_range(-0.45, 0.45), -0.05, rng.randf_range(-0.45, 0.45))
		var tall := rng.randf_range(0.22, 0.75)
		var wide := tall * rng.randf_range(0.42, 0.6)
		_limb(st, foot, foot + Vector3.UP * tall, 0.035, 0.028, Color("8fae9d"))
		var top := foot + Vector3.UP * (tall + wide * 0.55)
		for i in 9:
			var u := foot + Vector3(cos(i * TAU / 9.0) * wide, tall, sin(i * TAU / 9.0) * wide)
			var v := foot + Vector3(cos((i + 1) * TAU / 9.0) * wide, tall, sin((i + 1) * TAU / 9.0) * wide)
			_tri(st, [u, v, top], Vector3.UP, [Color("49c9b4"), Color("49c9b4"), Color("2a6f78")], [0, 0, 0])
			_tri(st, [v, u, foot + Vector3.UP * tall], Vector3.DOWN, [Color("b8fff0"), Color("b8fff0"), Color("5fdcc6")], [0, 0, 0])
	return st.commit()
