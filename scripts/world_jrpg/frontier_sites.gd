extends RefCounted
## Places the frontier's landmarks: lists their parts with frontier_structures.gd and their
## footprints with the world's obstacles. Runs once at start-up on the height function alone,
## so no tile has to load for it; the parts are meshed when somebody comes near.
const Structures = preload("res://scripts/world_jrpg/frontier_structures.gd")
const Kit = preload("res://scripts/world_jrpg/frontier_kit.gd")
const VEIL_SHADER = preload("res://scripts/world_jrpg/frontier_veil.gdshader")

## 奈落の墓廊, 5 m a cell: # wall, . floor, C pillar, T tomb, L brazier, A altar. The road
## comes in at the west end of the middle row and leaves at its east end.
const CATACOMB_PLAN := [
	"###################",
	"#L..#....T....#..L#",
	"#.T.#.###.###.#.T.#",
	"#...#.#L...L#.#...#",
	"##.##.#.C.C.#.##.##",
	"#.....#.....#.....#",
	"#.###.#.C.C.#.###.#",
	"..L#....CAC....#L..",
	"#.###.#.C.C.#.###.#",
	"#.....#.....#.....#",
	"##.##.#.C.C.#.##.##",
	"#...#.#L...L#.#...#",
	"#.T.#.###.###.#.T.#",
	"#L..#....T....#..L#",
	"###################",
]
const CATACOMB_CELL := 5.0
const WALL := 5.6

static func lay_out(world: Node3D, s: Structures) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world.world_seed + 9001
	_harps(world, s, rng)
	_aqueduct(world, s, rng)
	_watch(world, s, rng)
	_mere(world, s)
	_city(world, s, rng)
	_oasis(world, s, rng)
	_catacomb(world, s)
	_gate(world, s, rng)
	_citadel(world, s, rng)
	_ribs(world, s, rng)

static func _y(world: Node3D, at: Vector2) -> float:
	return world._expanded_height(at.x, at.y)

static func _at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

## `count` stones around half a circle in the plane of `across` and up: an arch of clear
## width `span` springing at `foot` (its center line), or part of one (from..to, 0..1).
static func _arch(s: Structures, layer: String, stone: String, foot: Vector3, across: Vector3, span: float, thick: float, deep: float, count := 11, from := 0.0, to := 1.0) -> void:
	var radius := span * 0.5 + thick * 0.5
	var depth := across.cross(Vector3.UP).normalized()
	for i in count:
		var t := (i + 0.5) / count
		if t < from or t > to: continue
		var a := PI * t
		var out := across * -cos(a) + Vector3.UP * sin(a)
		var along := across * sin(a) + Vector3.UP * cos(a)
		var key := 1.18 if i == count / 2 else 1.0
		s.block(layer, stone, Transform3D(Basis(along, out, along.cross(out)), foot + out * radius), Vector3(PI * radius / count * 1.03, thick * key, deep * (0.96 + 0.08 * (i % 2))), 0.09, 0.05)

## A fluted column with plinth and capital; `whole` < 1 breaks it off.
static func _column(s: Structures, layer: String, stone: String, at: Vector3, tall: float, radius: float, whole := 1.0) -> void:
	s.block(layer, stone, _at(at.x, at.y + 0.1, at.z), Vector3(radius * 3.0, 0.9, radius * 3.0), 0.1, 0.04)
	var top := tall * whole
	s.turn(layer, stone, _at(at.x, at.y + 0.5, at.z), PackedVector2Array([Vector2(radius * 1.25, 0), Vector2(radius * 1.25, 0.25), Vector2(radius, 0.5), Vector2(radius * 0.95, top * 0.5), Vector2(radius * 0.86, top), Vector2(0.02, top + (0.0 if whole >= 1.0 else 0.35))]), 16, 0.09)
	if whole < 1.0: return
	s.turn(layer, stone, _at(at.x, at.y + 0.5 + top, at.z), PackedVector2Array([Vector2(radius * 0.86, -0.1), Vector2(radius * 1.35, 0.45), Vector2(radius * 1.35, 0.6)]), 16)
	s.block(layer, stone, _at(at.x, at.y + 1.35 + top, at.z), Vector3(radius * 3.0, 0.6, radius * 3.0), 0.08, 0.03)

## A brazier: bowl, flame and a pooled light.
static func _brazier(s: Structures, at: Vector3, glow := "fire") -> void:
	s.turn("near", "bronze", _at(at.x, at.y, at.z), PackedVector2Array([Vector2(0.42, 0), Vector2(0.14, 0.2), Vector2(0.12, 0.9), Vector2(0.55, 1.25), Vector2(0.62, 1.4), Vector2(0.45, 1.38), Vector2(0.01, 1.28)]), 10)
	s.turn("near", glow, _at(at.x, at.y + 1.3, at.z), PackedVector2Array([Vector2(0.36, 0), Vector2(0.40, 0.18), Vector2(0.20, 0.55), Vector2(0.01, 1.0)]), 7)
	s.light(at + Vector3.UP * 2.1, Color("ffb066") if glow == "fire" else (Color("ff5468") if glow == "rift" else Color("8ff0e0")))

# --- 灰風の大草原 --------------------------------------------------------------------

## 風哭きの列石: tall stone harps strung with bronze, standing in an opening spiral; the
## prairie wind plays them.
static func _harps(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = world.HARPS
	for k in 9:
		var a := 0.5 + k * 0.62
		var at := center + Vector2(cos(a), sin(a)) * (9.0 + k * 1.9)
		var y := _y(world, at) - 0.6
		var tall := 7.5 + k * 1.05
		var gap := 1.5 + k * 0.16
		var across := Vector3(-sin(a), 0, cos(a))
		var foot := Vector3(at.x, y, at.y)
		s.block("vista", "pale", Transform3D(Basis(across, Vector3.UP, across.cross(Vector3.UP)), foot + Vector3.UP * 0.7), Vector3(gap * 2.0 + 2.6, 1.9, 2.5), 0.2, 0.12)
		for flank: float in [-1.0, 1.0]:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			# One horn of each pair is broken short on a few of them.
			var reach := tall * (0.55 if flank > 0.0 and k in [2, 5] else 1.0)
			for i in 9:
				var t := i / 8.0
				points.append(foot + across * flank * (gap + sin(t * 2.6) * gap * 0.55) + Vector3.UP * (1.2 + reach * t))
				radii.append(lerpf(0.78, 0.16, t))
			s.sweep("vista", "pale", points, radii, 6, 0.16)
		for i in 5:
			var x := (i - 2) * gap * 0.36
			var top := tall * (0.86 - absf(i - 2) * 0.06) * (0.6 if k in [2, 5] else 1.0)
			s.sweep("near", "gold", PackedVector3Array([foot + across * x + Vector3.UP * 1.5, foot + across * x * 1.2 + Vector3.UP * top]), PackedFloat32Array([0.035, 0.035]), 4)
		world._block(at, Vector2(absf(across.x) * (gap + 1.3) + 1.0, absf(across.z) * (gap + 1.3) + 1.0))
	var y := _y(world, center)
	s.turn("near", "pale", _at(center.x, y - 0.5, center.y), PackedVector2Array([Vector2(4.6, 0), Vector2(4.6, 0.75), Vector2(4.3, 0.85), Vector2(3.2, 0.85), Vector2(3.2, 1.25), Vector2(3.0, 1.32), Vector2(0.01, 1.32)]), 28)
	s.turn("near", "gold", _at(center.x, y + 0.8, center.y), PackedVector2Array([Vector2(0.5, 0), Vector2(0.18, 0.4), Vector2(0.16, 1.1), Vector2(0.75, 1.5), Vector2(0.01, 1.62)]), 12)
	world._block(center, Vector2(3.4, 3.4))

## A broken aqueduct of the old dynasty striding down to 灰瀬川.
static func _aqueduct(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var a := Vector2(64, 936)
	var b := Vector2(336, 1012)
	var heading := (b - a).normalized()
	var across := Vector3(heading.x, 0, heading.y)
	var bays := 18
	var step := a.distance_to(b) / bays
	var deck := 0.0
	for i in bays + 1: deck = maxf(deck, _y(world, a + heading * step * i) + 13.0)
	var yaw := atan2(-heading.y, heading.x)
	for i in bays + 1:
		var at := a + heading * step * i
		var y := _y(world, at)
		var broken := i in [5, 6, 11, 14, 15]
		var top := lerpf(y, deck, rng.randf_range(0.3, 0.65)) if broken else deck - 1.4
		var courses := ceili((top - y + 1.0) / 1.9)
		for c in courses:
			s.block("vista", "pale", _at(at.x, y - 1.0 + (c + 0.5) * 1.9, at.y, yaw + rng.randf_range(-0.012, 0.012)), Vector3(3.3 - c * 0.05, 1.94, 3.5 - c * 0.04), 0.13, 0.06)
		world._block(at, Vector2(1.9, 1.9))
		if broken:
			for k in 4:
				var fallen := at + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
				s.block("near", "pale", Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.7, rng.randf() * TAU, rng.randf() * 0.7)), Vector3(fallen.x, _y(world, fallen) + 0.2, fallen.y)), Vector3(rng.randf_range(1.2, 2.4), 1.2, rng.randf_range(1.0, 1.8)), 0.14, 0.12)
		if i == bays or broken or (i + 1) in [5, 6, 11, 14, 15]: continue
		var mid := at + heading * step * 0.5
		_arch(s, "vista", "pale", Vector3(mid.x, deck - 0.5 - (step - 3.2) * 0.5 - 1.1, mid.y), across, step - 3.2, 1.1, 2.7, 13)
		s.block("vista", "pale", _at(mid.x, deck, mid.y, yaw), Vector3(step + 0.1, 1.1, 3.3), 0.12, 0.05)
		for flank: float in [-1.0, 1.0]:
			var edge := mid + Vector2(-heading.y, heading.x) * flank * 1.35
			s.block("vista", "pale", _at(edge.x, deck + 0.9, edge.y, yaw), Vector3(step + 0.1, 0.9, 0.55), 0.09, 0.05)

## A watchtower on the north road, its wall sheared away in a spiral.
static func _watch(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = world.WATCH
	var y := _y(world, center) - 0.8
	var stones := 15
	for course in 17:
		for k in stones:
			var share := (k + 0.5 * (course % 2)) / stones
			if course > 5.0 + 12.0 * absf(share * 2.0 - 1.0) + rng.randf_range(-0.8, 0.8): continue
			if course < 4 and absf(share - 0.5) < 0.07: continue
			var a := share * TAU
			s.block("vista", "pale", _at(center.x + cos(a) * 4.3, y + (course + 0.5) * 0.95, center.y + sin(a) * 4.3, -a), Vector3(1.25, 0.96, 1.84), 0.09, 0.06)
	world._block(center, Vector2(4.4, 4.4))
	for k in 12:
		var a := rng.randf_range(-0.9, 0.9)
		var at := center + Vector2(-cos(a), sin(a)) * rng.randf_range(6.0, 11.0)
		s.block("near", "pale", Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())), Vector3(at.x, _y(world, at) + 0.1, at.y)), Vector3(1.5, 0.9, 1.1), 0.12, 0.1)

# --- 常夜の樹海 ---------------------------------------------------------------------------

## 月鏡の泉: a moonstone cradled by five root-like ribs on the mere's islet.
static func _mere(world: Node3D, s: Structures) -> void:
	var center: Vector2 = world.MERE
	var y: float = world.PONDS[0][2] + 0.9
	s.turn("vista", "pale", _at(center.x, y - 1.2, center.y), PackedVector2Array([Vector2(5.4, 0), Vector2(5.4, 1.25), Vector2(5.2, 1.36), Vector2(4.0, 1.36), Vector2(4.0, 1.7), Vector2(3.8, 1.78), Vector2(0.01, 1.78)]), 30)
	for k in 5:
		var a := k * TAU / 5.0 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		var lean := Vector3(-sin(a), 0, cos(a))
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 12:
			var t := i / 11.0
			points.append(Vector3(center.x, y, center.y) + out * (4.6 * cos(t * 1.75) + 0.6 * sin(t * PI)) + lean * sin(t * 2.4) * 1.9 + Vector3.UP * (-0.5 + 9.4 * sin(t * 1.62)))
			radii.append(lerpf(0.62, 0.10, t))
		s.sweep("vista", "pale", points, radii, 7, 0.12)
		var at := center + Vector2(out.x, out.z) * 4.5
		world._block(at, Vector2(0.7, 0.7))
	s.turn("vista", "moon", _at(center.x, y + 3.2, center.y), PackedVector2Array([Vector2(0.01, 0), Vector2(0.75, 0.45), Vector2(1.1, 1.2), Vector2(0.75, 1.95), Vector2(0.01, 2.4)]), 8)
	s.light(Vector3(center.x, y + 4.4, center.y), Color("8ff0e0"), 2.4, 20.0)
	world._block(center, Vector2(1.2, 1.2))
	# Lantern stones along the stepping bank and the wood road.
	for at: Vector2 in [Vector2(664, 899), Vector2(676, 905.5), Vector2(687, 900), Vector2(560, 877), Vector2(604, 866), Vector2(655, 856), Vector2(722, 843), Vector2(786, 852), Vector2(842, 824)]:
		var base := _y(world, at)
		s.block("near", "pale", _at(at.x, base + 0.55, at.y, 0.3), Vector3(0.62, 1.5, 0.62), 0.1, 0.05)
		s.block("near", "moon", _at(at.x, base + 1.5, at.y, 0.3), Vector3(0.42, 0.44, 0.42), 0.08, 0.02)
		s.block("near", "pale", _at(at.x, base + 1.92, at.y, 0.3), Vector3(1.0, 0.34, 1.0), 0.12, 0.04)
		s.light(Vector3(at.x, base + 2.3, at.y), Color("8ff0e0"), 1.3, 11.0)
		world._block(at, Vector2(0.35, 0.35))

# --- 琥珀の砂海 ----------------------------------------------------------------------------

## 砂葬都市ザハル: the turning pyramid (each terrace set a few degrees round from the one
## below), its processional avenue, and the drowned quarters on either side.
static func _city(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = world.CITY
	var ground: float = world.CITY_LEVEL
	var heart := center + Vector2(0, -42)
	var y := ground - 2.5
	var halves := [29.0, 23.5, 18.5, 13.5, 9.0]
	for tier in 5:
		var half: float = halves[tier]
		var tall := 7.2 - tier * 0.45
		var yaw := deg_to_rad(5.5 * tier)
		var basis := Basis(Vector3.UP, yaw)
		var middle := Vector3(heart.x, y + tall * 0.5, heart.y)
		s.block("vista", "sand", Transform3D(basis, middle), Vector3(half * 2.0, tall, half * 2.0), 0.35, 0.1)
		s.block("vista", "rose", Transform3D(basis, middle + Vector3.UP * (tall * 0.5 - 0.35)), Vector3(half * 2.0 + 1.3, 0.8, half * 2.0 + 1.3), 0.2, 0.06)
		s.block("vista", "rose", Transform3D(basis, middle - Vector3.UP * (tall * 0.5 - (2.9 if tier == 0 else 0.5))), Vector3(half * 2.0 + 0.9, 0.9, half * 2.0 + 0.9), 0.2, 0.06)
		var piers := 9 - tier
		for face in 4:
			var out := basis * Vector3(sin(face * PI / 2.0), 0, cos(face * PI / 2.0))
			var along := basis * Vector3(cos(face * PI / 2.0), 0, -sin(face * PI / 2.0))
			for k in piers:
				var x := ((k + 0.5) / piers - 0.5) * 2.0 * half * 0.96
				if face == 0 and absf(x) < 4.6: continue
				s.block("vista", "sand", Transform3D(Basis(along, Vector3.UP, out), middle + out * half + along * x), Vector3(half * 0.62 / piers * 1.6, tall - 0.6, 1.1), 0.14, 0.07)
		# The stair climbs the south face, twisting with the terraces.
		for step in 9:
			var t := (step + 0.5) / 9.0
			var out := basis * Vector3(0, 0, 1)
			s.block("vista", "rose", Transform3D(basis, middle - Vector3.UP * tall * 0.5 + Vector3.UP * tall * t * 0.5 + out * (half + 0.4 + 5.0 * (1.0 - t))), Vector3(7.4, tall * t, 0.68), 0.06, 0.03)
		y += tall
	var crown := Basis(Vector3.UP, deg_to_rad(27.5))
	for k in 4:
		var corner := crown * Vector3(4.6 if k & 1 else -4.6, 0, 4.6 if k & 2 else -4.6)
		_column(s, "vista", "sand", Vector3(heart.x, y, heart.y) + corner, 6.2, 0.75)
	s.block("vista", "rose", Transform3D(crown, Vector3(heart.x, y + 8.9, heart.y)), Vector3(12.6, 1.2, 12.6), 0.2, 0.05)
	s.turn("vista", "gold", Transform3D(crown, Vector3(heart.x, y + 9.4, heart.y)), PackedVector2Array([Vector2(4.7, 0), Vector2(4.4, 1.4), Vector2(3.3, 2.9), Vector2(1.6, 4.0), Vector2(0.5, 4.6), Vector2(0.28, 6.4), Vector2(0.01, 9.0)]), 20)
	s.turn("vista", "fire", _at(heart.x, y + 1.2, heart.y), PackedVector2Array([Vector2(0.01, 0), Vector2(1.1, 1.2), Vector2(0.01, 3.4)]), 6)
	world._block(heart, Vector2(32, 32))
	# Avenue: paired columns, a third of them broken, up to the great door.
	for k in 9:
		for flank: float in [-1.0, 1.0]:
			var at := Vector2(center.x + flank * 10.5, center.y + 80.0 - k * 9.0)
			var whole := 1.0 if rng.randf() > 0.36 else rng.randf_range(0.2, 0.75)
			_column(s, "vista", "sand", Vector3(at.x, _y(world, at) - 0.5, at.y), 9.0, 0.95, whole)
			world._block(at, Vector2(1.3, 1.3))
			if whole < 0.6 and k > 0:
				var fallen := at + Vector2(flank * 4.5, rng.randf_range(-2, 2))
				var lying := Basis(Vector3(cos(k), 0, sin(k)), Vector3(-sin(k), 0.06, cos(k)).normalized(), Vector3.DOWN).orthonormalized()
				s.turn("near", "sand", Transform3D(lying, Vector3(fallen.x, _y(world, fallen) + 0.45, fallen.y)), PackedVector2Array([Vector2(0.02, -0.1), Vector2(0.95, 0), Vector2(0.9, 5.2), Vector2(0.02, 5.4)]), 16, 0.09)
	for k in 4:
		for flank: float in [-1.0, 1.0]: _brazier(s, Vector3(center.x + flank * 6.8, _y(world, Vector2(center.x + flank * 6.8, center.y + 70.0 - k * 20.0)), center.y + 70.0 - k * 20.0))
	# The south gate: two battered pylons and the arch between them.
	var door := center + Vector2(0, 92)
	var sill := _y(world, door) - 1.0
	for flank: float in [-1.0, 1.0]:
		for c in 8:
			s.block("vista", "sand", _at(door.x + flank * (9.6 + c * 0.10), sill + 1.1 + c * 2.2, door.y), Vector3(7.6 - c * 0.38, 2.24, 6.4 - c * 0.32), 0.16, 0.07)
		s.block("vista", "rose", _at(door.x + flank * 10.4, sill + 18.4, door.y), Vector3(6.2, 1.2, 5.2), 0.2, 0.05)
		s.turn("vista", "gold", _at(door.x + flank * 10.4, sill + 19.0, door.y), PackedVector2Array([Vector2(1.5, 0), Vector2(1.2, 0.9), Vector2(0.2, 1.7), Vector2(0.01, 3.4)]), 12)
		world._block(door + Vector2(flank * 9.8, 0), Vector2(4.0, 3.4))
	_arch(s, "vista", "rose", Vector3(door.x, sill + 7.2, door.y), Vector3.RIGHT, 11.0, 1.7, 4.6, 15)
	# Drowned quarters: domes, roofs and leaning spires rising out of the sand.
	for k in 34:
		var a := rng.randf() * TAU
		var at := center + Vector2(cos(a), sin(a) * 0.95) * rng.randf_range(44.0, 96.0)
		if absf(at.x - center.x) < 21.0 and at.y > center.y - 6.0: continue
		if at.distance_to(heart) < 46.0: continue
		var foot := _y(world, at)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.09, 0.09), rng.randf() * TAU, rng.randf_range(-0.09, 0.09)))
		var wide := rng.randf_range(5.0, 9.0)
		var tall := rng.randf_range(2.4, 6.0)
		var xf := Transform3D(tilt, Vector3(at.x, foot + tall * 0.5 - 1.2, at.y))
		s.block("vista", "sand", xf, Vector3(wide, tall + 1.2, wide * 0.85), 0.18, 0.14)
		s.block("vista", "rose", xf * Transform3D(Basis(), Vector3.UP * (tall * 0.5 + 0.6)), Vector3(wide + 0.7, 0.6, wide * 0.85 + 0.7), 0.14, 0.08)
		if k % 3 == 0:
			s.turn("vista", "sand", xf * Transform3D(Basis(), Vector3.UP * (tall * 0.5 + 0.8)), PackedVector2Array([Vector2(wide * 0.40, 0), Vector2(wide * 0.42, wide * 0.10), Vector2(wide * 0.34, wide * 0.27), Vector2(wide * 0.16, wide * 0.39), Vector2(0.18, wide * 0.44), Vector2(0.01, wide * 0.62)]), 18)
		else:
			# An upper storey set back from the street, with its parapet.
			var upper := xf * _at(wide * 0.12 * (1.0 if k % 2 else -1.0), tall * 0.5 + 2.1, -wide * 0.08)
			s.block("vista", "sand", upper, Vector3(wide * 0.62, 2.7, wide * 0.55), 0.14, 0.10)
			for m in 4: s.block("near", "rose", upper * _at((m - 1.5) * wide * 0.19, 1.6, wide * 0.24), Vector3(wide * 0.10, 0.6, 0.5), 0.07, 0.04)
			s.block("near", "obsidian", upper * _at(0, 0.1, wide * 0.275), Vector3(0.8, 1.3, 0.14), 0.04, 0.0)
		# Buttresses, a deep doorway and beam ends break up every front.
		for m in 4:
			s.block("near", "sand", xf * _at((m - 1.5) * wide * 0.32, -0.3, wide * 0.425 + 0.2), Vector3(0.7, tall + 0.3, 0.6), 0.1, 0.06)
			s.block("near", "bark", xf * _at((m - 1.5) * wide * 0.25, tall * 0.5 - 0.25, wide * 0.425 + 0.45), Vector3(0.24, 0.24, 1.0), 0.03, 0.02)
		s.block("near", "obsidian", xf * _at(0, tall * 0.5 - 1.9, wide * 0.425), Vector3(1.2, 2.0, 0.16), 0.04, 0.0)
		s.block("near", "rose", xf * _at(0, tall * 0.5 - 0.75, wide * 0.425 + 0.15), Vector3(1.9, 0.36, 0.5), 0.06, 0.03)
		world._block(at, Vector2(wide, wide) * 0.62)
	for spot: Array in [[Vector2(-62, 30), 31.0, 0.10], [Vector2(58, 14), 26.0, -0.13], [Vector2(-54, -52), 36.0, -0.06], [Vector2(64, -58), 29.0, 0.09], [Vector2(40, 66), 19.0, 0.2]]:
		var at: Vector2 = center + spot[0]
		var tall: float = spot[1]
		var xf := Transform3D(Basis.from_euler(Vector3(spot[2] * 0.6, 0, spot[2])), Vector3(at.x, _y(world, at) - 1.5, at.y))
		s.turn("vista", "sand", xf, PackedVector2Array([Vector2(3.0, 0), Vector2(2.4, tall * 0.35), Vector2(2.0, tall * 0.70), Vector2(2.7, tall * 0.73), Vector2(2.7, tall * 0.76), Vector2(1.7, tall * 0.77), Vector2(1.6, tall * 0.84), Vector2(2.1, tall * 0.87), Vector2(1.5, tall * 0.94), Vector2(0.2, tall), Vector2(0.01, tall + 3.0)]), 16, 0.05)
		s.turn("vista", "rose", xf * Transform3D(Basis(), Vector3.UP * tall * 0.36), PackedVector2Array([Vector2(2.4, 0), Vector2(2.75, 0.2), Vector2(2.75, 0.9), Vector2(2.3, 1.1)]), 16)
		world._block(at, Vector2(2.8, 2.8))
	# Wind-cut arches out on the dunes.
	for spot: Array in [[Vector2(1350, 330), 0.7, 24.0, 17.0], [Vector2(1128, 602), 2.2, 19.0, 13.0], [Vector2(985, 440), 1.2, 27.0, 20.0]]:
		var at: Vector2 = spot[0]
		var across := Vector2(cos(spot[1]), sin(spot[1]))
		var points := PackedVector3Array()
		var radii := PackedFloat32Array()
		for i in 19:
			var t := i / 18.0
			var p := at - across * cos(t * PI) * float(spot[2]) * 0.5
			points.append(Vector3(p.x, 0, p.y) + Vector3.UP * (lerpf(_y(world, at - across * spot[2] * 0.5), _y(world, at + across * spot[2] * 0.5), t) - 2.5 + sin(t * PI) * (spot[3] + 2.5) + sin(t * 9.0) * 0.5))
			radii.append(lerpf(4.3, 1.9, sin(t * PI)) * (1.0 + 0.12 * sin(t * 23.0)))
		s.sweep("vista", "sandrock", points, radii, 11, 0.24)
		for flank: float in [-1.0, 1.0]: world._block(at + across * flank * float(spot[2]) * 0.5, Vector2(3.6, 3.6))

static func _oasis(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var pond: Array = world.PONDS[1]
	var groups := [[], [], [], []]
	for k in 26:
		var a := k * TAU / 26.0 + rng.randf_range(-0.1, 0.1)
		var at: Vector2 = pond[0] + Vector2(cos(a), sin(a)) * pond[1] * rng.randf_range(1.45, 1.95)
		var size := rng.randf_range(0.85, 1.3)
		groups[k % 4].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(at.x, _y(world, at), at.y)))
		world._block(at, Vector2(0.4, 0.4))
	for v in 4: world._multimesh(s, Kit.plant("palm_%d" % v), groups[v], Kit.plant_material("palm"), "Palms_%d" % v, true, 420.0)

# --- 奈落の墓廊 ------------------------------------------------------------------------------

static func plan_at(column: int, row: int) -> String:
	if row < 0 or column < 0 or row >= CATACOMB_PLAN.size() or column >= CATACOMB_PLAN[0].length(): return "."
	return CATACOMB_PLAN[row][column]

static func _catacomb(world: Node3D, s: Structures) -> void:
	var rows := CATACOMB_PLAN.size()
	var columns: int = CATACOMB_PLAN[0].length()
	var c := CATACOMB_CELL
	var corner: Vector2 = world.CATACOMB - Vector2(columns, rows) * c * 0.5
	var y: float = world.CATACOMB_FLOOR
	for row in rows:
		var column := 0
		while column < columns:
			var at := corner + (Vector2(column, row) + Vector2(0.5, 0.5)) * c
			var mark := plan_at(column, row)
			if mark == "#":
				# A run of wall cells: footing, three courses of long stones, a coping.
				var run := 1
				while plan_at(column + run, row) == "#" and column + run < columns: run += 1
				var middle := at + Vector2((run - 1) * c * 0.5, 0)
				world._block(middle, Vector2(run * c, c) * 0.5 - Vector2.ONE * 0.3)
				for k in run:
					var x := at.x + k * c
					for course in 3: s.block("near", "crypt", _at(x + (0.0 if course % 2 == 0 else 0.04), y + (course + 0.5) * WALL / 3.0 - 0.1, at.y), Vector3(c - (0.0 if course % 2 == 0 else 0.10), WALL / 3.0 + 0.02, c - (0.0 if course % 2 == 0 else 0.10)), 0.11, 0.03)
					s.block("near", "crypt", _at(x, y + 0.22, at.y), Vector3(c + 0.34, 0.62, c + 0.34), 0.1, 0.02)
					s.block("near", "crypt", _at(x, y + WALL + 0.05, at.y), Vector3(c + 0.4, 0.44, c + 0.4), 0.1, 0.02)
				column += run
				continue
			var spot := Vector3(at.x, y, at.y)
			match mark:
				"C":
					_column(s, "near", "slate", spot - Vector3.UP * 0.3, WALL - 1.9, 0.62)
					world._block(at, Vector2(0.75, 0.75))
				"L":
					_brazier(s, spot)
					world._block(at, Vector2(0.4, 0.4))
				"T":
					s.block("near", "pale", _at(at.x, y + 0.25, at.y), Vector3(3.6, 0.5, 2.2), 0.08, 0.02)
					s.block("near", "slate", _at(at.x, y + 0.95, at.y), Vector3(3.0, 1.0, 1.5), 0.09, 0.03)
					s.block("near", "pale", _at(at.x + 0.12, y + 1.6, at.y, 0.05), Vector3(3.3, 0.34, 1.8), 0.1, 0.03)
					world._block(at, Vector2(1.6, 0.95))
				"A":
					s.turn("near", "pale", _at(at.x, y, at.y), PackedVector2Array([Vector2(2.1, 0), Vector2(2.1, 0.3), Vector2(1.6, 0.34), Vector2(1.6, 0.7), Vector2(0.01, 0.72)]), 24)
					s.turn("near", "rift", _at(at.x, y + 1.5, at.y), PackedVector2Array([Vector2(0.01, 0), Vector2(0.55, 0.8), Vector2(0.01, 2.2)]), 5)
					s.light(spot + Vector3.UP * 2.8, Color("ff5468"), 2.0, 15.0)
					world._block(at, Vector2(1.4, 1.4))
			column += 1
	# The roof: ribbed slabs, three shallow domes, and rubble along the eaves.
	for row in rows:
		for k in ceili(columns / 2.0):
			var wide := c * (2.0 if k * 2 + 1 < columns else 1.0)
			s.block("roof", "slate", _at(corner.x + k * c * 2.0 + wide * 0.5, y + WALL + 0.75, corner.y + (row + 0.5) * c), Vector3(wide + 0.04, 0.95, c + 0.04), 0.16, 0.05)
	# A raised nave down the middle, buttressed, carries the domes.
	var hub := Vector3(world.CATACOMB.x, y + WALL + 1.1, world.CATACOMB.y)
	s.block("roof", "slate", Transform3D(Basis(), hub + Vector3.UP * 1.5), Vector3(82.0, 3.2, 25.0), 0.25, 0.05)
	s.block("roof", "pale", Transform3D(Basis(), hub + Vector3.UP * 3.3), Vector3(83.4, 0.7, 26.4), 0.16, 0.05)
	for k in 13:
		for flank: float in [-1.0, 1.0]:
			s.block("roof", "pale", Transform3D(Basis(Vector3.RIGHT, flank * 0.5), hub + Vector3((k - 6) * 6.4, 1.0, flank * 14.4)), Vector3(1.3, 1.1, 6.6), 0.12, 0.05)
			s.block("roof", "pale", Transform3D(Basis(), hub + Vector3((k - 6) * 6.4, 1.2, flank * 17.2)), Vector3(1.7, 3.4, 1.7), 0.14, 0.05)
	for spot: Array in [[0.0, 9.0], [-30.0, 5.5], [30.0, 5.5]]:
		var r: float = spot[1]
		s.turn("roof", "pale", _at(world.CATACOMB.x + spot[0], y + WALL + 4.5, world.CATACOMB.y), PackedVector2Array([Vector2(r + 0.7, 0), Vector2(r + 0.7, 0.8), Vector2(r, 0.9), Vector2(r * 0.93, r * 0.24), Vector2(r * 0.70, r * 0.44), Vector2(r * 0.36, r * 0.57), Vector2(0.6, r * 0.62), Vector2(0.4, r * 0.62 + 1.6), Vector2(0.01, r * 0.62 + 2.6)]), 26)
	# A porch at either end: three nested arches stepping in to the dark.
	for flank: float in [-1.0, 1.0]:
		var x: float = world.CATACOMB.x + flank * (world.CATACOMB_HALF.x + 1.2)
		for ring in 3:
			var out := x + flank * ring * 1.7
			var span := 5.4 + ring * 1.5
			_arch(s, "vista", "pale" if ring % 2 == 0 else "slate", Vector3(out, y + 2.9, world.CATACOMB.y), Vector3(0, 0, 1), span, 1.0, 1.7, 13)
			for side: float in [-1.0, 1.0]:
				var z: float = world.CATACOMB.y + side * (span * 0.5 + 0.5)
				s.block("vista", "pale" if ring % 2 == 0 else "slate", _at(out, y + 1.3, z), Vector3(1.7, 3.4, 1.05), 0.1, 0.04)
				world._block(Vector2(out, z), Vector2(0.9, 0.6))
		for side: float in [-1.0, 1.0]:
			var at := Vector2(x + flank * 7.5, world.CATACOMB.y + side * 4.4)
			_brazier(s, Vector3(at.x, _y(world, at), at.y))
			world._block(at, Vector2(0.4, 0.4))

# --- 冥蝕の荒野 -----------------------------------------------------------------------------

## 蝕環の門: a ring of black stone 100 m tall, broken where the demon realm tore through; its
## missing quarter hangs in the air beside it.
static func _gate(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = world.GATE
	var ground: float = world.GATE_LEVEL
	var middle := Vector3(center.x, ground + 44.0, center.y)
	var radius := 41.0
	var count := 34
	for i in count:
		var a := -PI * 0.5 + (i + 0.5) / count * TAU
		var out := Vector3(0, sin(a), cos(a))
		var along := Vector3(0, cos(a), -sin(a))
		var gone := i >= 20 and i <= 26
		var basis := Basis(Vector3.RIGHT, out, along)
		if basis.determinant() < 0.0: basis = Basis(Vector3.RIGHT, out, -along)
		var length := TAU * radius / count
		if gone:
			# Adrift: farther out toward the middle of the break, slowly bobbing.
			var drift := 5.0 + 9.0 * sin((i - 19.5) / 7.0 * PI)
			var mesher := Kit.Mesher.new()
			mesher.block(Transform3D(), Vector3(7.0, 7.4, length * 0.82), 0.7, 0.8)
			mesher.block(Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(1.0, 4.6, 0.8)), Vector3(2.6, 3.4, 2.4), 0.4, 0.5)
			var node := MeshInstance3D.new()
			node.mesh = ArrayMesh.new()
			(node.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesher.surface())
			node.material_override = Kit.material("obsidian")
			node.transform = Transform3D(basis.rotated(Vector3(rng.randf(), rng.randf(), rng.randf()).normalized(), rng.randf_range(-0.5, 0.5)), middle + out * (radius + drift) + Vector3(rng.randf_range(-6, 6), 0, 0))
			node.visibility_range_end = 1150.0
			s.add_child(node)
			s.movers.append([node, Vector3(0.3, 1, 0.2).normalized(), 0.03 * (1.0 if i % 2 else -1.0), node.position.y, 1.4])
			continue
		s.block("vista", "obsidian", Transform3D(basis, middle + out * radius), Vector3(7.6, 7.0 + (i % 2) * 0.8, length * 1.04), 0.55, 0.28)
		s.block("vista", "slate", Transform3D(basis, middle + out * (radius + 4.0)), Vector3(4.4, 1.6, length * 0.9), 0.3, 0.2)
		s.block("vista", "rift", Transform3D(basis, middle + out * (radius - 3.75)), Vector3(1.7, 0.5, length * 0.72), 0.12, 0.0)
		for face: float in [-1.0, 1.0]: s.block("vista", "rift", Transform3D(basis, middle + out * radius + Vector3.RIGHT * face * 3.85), Vector3(0.3, 3.1, 0.5), 0.1, 0.0)
		if i % 4 == 1:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			var bend := along * (1.0 if i < count / 2 else -1.0)
			for k in 7:
				var t := k / 6.0
				points.append(middle + out * (radius + 3.0 + 15.0 * t) + bend * 5.0 * t * t)
				radii.append(lerpf(2.2, 0.08, t))
			s.sweep("vista", "obsidian", points, radii, 6, 0.2)
	# The veil still stretched across the ring.
	var veil := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * (radius - 3.5) * 2.0
	veil.mesh = sheet
	var material := ShaderMaterial.new()
	material.shader = VEIL_SHADER
	veil.material_override = material
	veil.position = middle
	veil.rotation.y = PI * 0.5
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.visibility_range_end = 900.0
	s.add_child(veil)
	# Claws of rock hold the ring to a stepped dais.
	s.turn("vista", "slate", _at(center.x, ground - 3.0, center.y), PackedVector2Array([Vector2(19, 0), Vector2(19, 3.6), Vector2(18.4, 3.9), Vector2(15, 3.9), Vector2(15, 4.7), Vector2(14.5, 5.0), Vector2(0.01, 5.0)]), 40)
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for k in 10:
				var t := k / 9.0
				points.append(Vector3(center.x + lean * lerpf(15.0, 3.0, sin(t * PI * 0.5)), ground - 3.0 + 31.0 * t, center.y + side * (9.0 + 27.0 * sin(t * 1.35))))
				radii.append(lerpf(4.2, 0.9, t))
			s.sweep("vista", "obsidian", points, radii, 8, 0.3)
			world._block(Vector2(center.x + lean * 14.0, center.y + side * 11.0), Vector2(4.0, 4.5))
	world._block(center, Vector2(18.5, 14.0))
	for k in 10:
		var a := k * TAU / 10.0 + 0.3
		var at := center + Vector2(cos(a), sin(a)) * 31.0
		if absf(at.y - center.y) < 5.0: continue
		_brazier(s, Vector3(at.x, _y(world, at), at.y), "rift")
		world._block(at, Vector2(0.4, 0.4))
	for x: float in [1200.0, 1226.0, 1250.0]:
		for side: float in [-1.0, 1.0]:
			var at := Vector2(x, 1323.0 + side * 6.0)
			var y := _y(world, at)
			s.sweep("near", "obsidian", PackedVector3Array([Vector3(at.x, y - 1, at.y), Vector3(at.x, y + 3.0, at.y + side * 0.5), Vector3(at.x, y + 6.2, at.y - side * 0.6)]), PackedFloat32Array([0.9, 0.6, 0.05]), 6, 0.2)
			world._block(at, Vector2(0.8, 0.8))

## 黒曜の砦: horned towers crowding a table of burnt rock.
static func _citadel(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	var center := Vector2(1448, 1452)
	for spot: Array in [[Vector2(4, 4), 46.0, 6.4], [Vector2(-17, -10), 30.0, 4.4], [Vector2(21, -12), 34.0, 4.8], [Vector2(-14, 17), 25.0, 4.0], [Vector2(24, 16), 27.0, 4.2]]:
		var at: Vector2 = center + spot[0]
		var y := _y(world, at) - 2.0
		var tall: float = spot[1]
		var r: float = spot[2]
		s.turn("vista", "obsidian", _at(at.x, y, at.y), PackedVector2Array([Vector2(r * 1.35, 0), Vector2(r, tall * 0.16), Vector2(r * 0.82, tall * 0.58), Vector2(r * 1.12, tall * 0.66), Vector2(r * 1.12, tall * 0.72), Vector2(r * 0.7, tall * 0.75), Vector2(r * 0.42, tall * 0.92), Vector2(0.05, tall * 1.28)]), 12, 0.07)
		for k in 5:
			var a := k * TAU / 5.0 + tall
			var out := Vector3(cos(a), 0, sin(a))
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			for i in 7:
				var t := i / 6.0
				points.append(Vector3(at.x, y + tall * (0.66 + 0.42 * t), at.y) + out * r * (1.0 + 1.0 * sin(t * PI * 0.8)))
				radii.append(lerpf(r * 0.22, 0.05, t))
			s.sweep("vista", "obsidian", points, radii, 6, 0.15)
		for level in 4:
			for k in 6:
				var a := k * TAU / 6.0 + level * 0.5
				var h := tall * (0.24 + level * 0.1)
				var reach := lerpf(r, r * 0.82, 0.3 + level * 0.2) * 0.97
				s.block("vista", "rift", Transform3D(Basis(Vector3.UP, -a), Vector3(at.x + cos(a) * reach, y + h, at.y + sin(a) * reach)), Vector3(0.7, 1.9, 0.5), 0.1, 0.0)
		world._block(at, Vector2(r, r) * 1.2)
	for k in 22:
		var a := k * TAU / 22.0
		var at := center + Vector2(cos(a) * 36.0, sin(a) * 28.0)
		if at.distance_to(Vector2(1428, 1438)) < 9.0: continue
		s.block("vista", "slate", _at(at.x, _y(world, at) + 2.4, at.y, -a), Vector3(2.6, 8.0 + (k % 2) * 2.2, 8.6), 0.3, 0.2)
		world._block(at, Vector2(3.4, 3.4))

## The ribs of something vast, arching over the road to the gate.
static func _ribs(world: Node3D, s: Structures, rng: RandomNumberGenerator) -> void:
	for k in 8:
		var x := 1098.0 + k * 9.5
		var swell := sin((k + 1.2) / 9.2 * PI)
		var road := 1313.0 + (x - 1085.0) * 0.133
		for side: float in [-1.0, 1.0]:
			var whole := 0.62 if k in [2, 6] and side > 0.0 else 1.0
			var points := PackedVector3Array()
			var radii := PackedFloat32Array()
			var foot := Vector2(x, road + side * (8.5 + 4.0 * swell))
			var y := _y(world, foot) - 2.0
			for i in 11:
				var t := i / 10.0 * whole
				points.append(Vector3(x + sin(t * 2.0) * 2.0, y + (11.0 + 9.0 * swell) * sin(t * 1.65), road + side * (8.5 + 4.0 * swell) * (cos(t * 1.5) + 0.42 * sin(t * PI))))
				radii.append(lerpf(1.05, 0.22, i / 10.0))
			s.sweep("vista", "bone", points, radii, 7, 0.14)
			world._block(foot, Vector2(1.2, 1.2))
	for k in 9:
		var x := 1094.0 + k * 9.0
		var at := Vector2(x, 1313.0 + (x - 1085.0) * 0.133 + 13.0 + rng.randf_range(-1, 4))
		s.block("near", "bone", Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))), Vector3(at.x, _y(world, at) + 0.5, at.y)), Vector3(2.4, 1.7, 2.0), 0.5, 0.3)
