extends Node3D
## Plays one staff spell (spell_book.gd) from the staff's tip to its target: bold white shapes glowing in the
## element's color (magic_fx.gdshader), laid out in time as short-lived pieces. `landed` tells the caller when the
## blow (or the healing) arrives; the node frees itself after the last piece.
## Shared by the field, the SRPG battle and the tactics battle: it knows nothing of units or grids.

signal landed

const SpellBook := preload("res://scripts/magic/spell_book.gd")
const SHADER := preload("res://scripts/magic/magic_fx.gdshader")
enum {ORB, BOLT, BURST, RING, STAR, CRESCENT, COLUMN, SHARD, ROCK, FLAME, CROWN, CIRCLE, CROSS, SWIRL, CRACK, SLIVER}
## How a piece faces: laid on the ground, toward the camera, or toward it while standing upright.
enum Face {GROUND, CAMERA, UPRIGHT}
## Pieces whose shape stands on the bottom edge of its quad: placed by their foot.
const STANDING := [SHARD, FLAME, CROWN, COLUMN, BOLT]
## Projectile speed (m/s) and the bounds of its flight time.
const SPEED := 17.0
const FLIGHT := Vector2(0.18, 0.7)
## When an area spell's blow lands, after its circle has opened.
const AREA_STRIKE := 0.6
const CHEST := 0.9
const LIGHT_RANGE := 6.0

static var _plane: PlaneMesh
static var _quad: QuadMesh

var spell: Dictionary
## Returns the ground height at (x, z); without it the ground is level with the target.
var ground: Callable
## Size of the whole effect: 1 for units about 1.6 m tall.
var unit := 1.0
var has_landed := false
var _from: Vector3
var _to: Vector3
var _reach := 1.0
var _time := 0.0
var _land_time := 0.0
var _last := 0.0
var _events: Array[Dictionary] = []
var _pieces: Array[Dictionary] = []
var _light: OmniLight3D
var _rng := RandomNumberGenerator.new()


## Lets `cast_spell` loose from `from` (the staff's tip) at the ground point `to`; `reach` is how far around it
## an area spell strikes (m).
static func cast(parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height := Callable(), size := 1.0) -> Node3D:
	var fx = _make(parent, cast_spell, from, to, reach, ground_height, size)
	fx._schedule_spell()
	fx._begin()
	return fx

## The circle that opens under a caster while the staff winds up, `seconds` long.
static func charge(parent: Node, cast_spell: Dictionary, at: Vector3, seconds: float, ground_height := Callable(), size := 1.0) -> Node3D:
	var fx = _make(parent, cast_spell, at, at, 1.0, ground_height, size)
	fx._add(0.0, CIRCLE, Face.GROUND, at, 1.25, seconds + 0.35, {"spin_speed": 1.6, "glow": 0.1})
	for index in 10:
		var start: float = fx._rng.randf_range(0.05, maxf(seconds - 0.2, 0.1))
		fx._add(start, SLIVER, Face.UPRIGHT, at + fx._around(0.5, 1.1) + Vector3.UP * 0.2, 0.3, 0.45, {"param": Vector4(0.1, 0, 0, 0), "drift": Vector3.UP * 2.2, "glow": 0.3})
	fx.has_landed = true
	fx._begin()
	return fx

static func _make(parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height: Callable, size: float) -> Node3D:
	var fx = new()
	fx.name = "MagicFx"
	fx.spell = cast_spell
	fx.ground = ground_height
	fx.unit = size
	fx._from = from
	fx._to = to
	fx._reach = reach
	fx._rng.randomize()
	parent.add_child(fx)
	return fx

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	if _plane == null:
		_plane = PlaneMesh.new()
		_plane.size = Vector2(2, 2)
		_quad = QuadMesh.new()
		_quad.size = Vector2(2, 2)
	_light = OmniLight3D.new()
	_light.light_color = SpellBook.glow(spell)
	_light.omni_range = LIGHT_RANGE * unit
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)

func _begin() -> void:
	_events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	for event in _events: _last = maxf(_last, event.t + event.life)
	_last = maxf(_last, _land_time)
	_process(0.0)

func _process(delta: float) -> void:
	_time += delta
	while not _events.is_empty() and _time >= _events[0].t:
		_spawn(_events.pop_front())
	for index in range(_pieces.size() - 1, -1, -1):
		if not _advance(_pieces[index]):
			_pieces[index].node.queue_free()
			_pieces.remove_at(index)
	_shine()
	if not has_landed and _time >= _land_time:
		has_landed = true
		landed.emit()
	if _time >= _last: queue_free()

## Rides along with a projectile, flares as the spell lands and dies away.
func _shine() -> void:
	if has_landed and _land_time == 0.0:
		_light.visible = false
		return
	var way := clampf(_time / maxf(_land_time, 0.01), 0.0, 1.0)
	_light.position = (_from if _is_thrown() else _to + Vector3.UP * unit).lerp(_to + Vector3.UP * unit, way)
	var after := _time - _land_time
	_light.light_energy = 1.2 * way if after < 0.0 else 4.0 * exp(-after * 5.0)

func _is_thrown() -> bool:
	return spell.id in ["fireball", "blizzard", "water"]


# --- Spells ---------------------------------------------------------------------------------------------------

func _schedule_spell() -> void:
	match spell.id:
		"fireball": _fireball()
		"fire_area": _fire_area()
		"blizzard": _blizzard()
		"blizzard_area": _blizzard_area()
		"thunder": _thunder()
		"thunder_area": _thunder_area()
		"stone": _stone()
		"stone_area": _stone_area()
		"water": _water()
		"water_area": _water_area()
		"cure": _cure()
		"cure_area": _cure_area()

func _fireball() -> void:
	var hit := _throw(0.8, 0.48)
	# Tongues of flame peel off behind the ball.
	for index in 14:
		var k := (index + 0.5) / 14.0
		_add(_land_time * k, FLAME, Face.CAMERA, _from.lerp(hit, k) + _jitter(0.12) - Vector3.UP * 0.35 * unit, _rng.randf_range(0.3, 0.48), 0.32, {"param": Vector4(0.42, 0, 0, 0), "drift": Vector3.UP * 0.8})
	var t := _land_time
	_impact(t, hit, 1.7, 13)
	for index in 7:
		var angle := TAU * index / 7.0 + _rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(angle), 0, sin(angle))
		_add(t + 0.03 + index * 0.012, FLAME, Face.UPRIGHT, _to + out * _rng.randf_range(0.35, 0.85) * unit, _rng.randf_range(0.55, 0.95), _rng.randf_range(0.5, 0.75), {"param": Vector4(0.34, 0, 0, 0), "drift": out * 0.5, "spin": _rng.randf_range(-0.25, 0.25)})
	_ground_ring(t + 0.02, _to, 1.9, 0.45)
	_embers(t, _to, 16, 0.9)

func _fire_area() -> void:
	_land_time = AREA_STRIKE
	_circle()
	var t := _land_time
	# The middle column goes up first, the ring of fire follows it round.
	_add(t - 0.06, COLUMN, Face.UPRIGHT, _to, 2.6, 0.85, {"param": Vector4(0.2, 1.0, 0, 0)})
	_impact(t, _to + Vector3.UP * CHEST * unit, 2.3, 16)
	for index in 10:
		var at := _to + _spoke(index, 10, _reach * 0.72)
		_add(t + index * 0.022, FLAME, Face.UPRIGHT, at, _rng.randf_range(1.0, 1.5), _rng.randf_range(0.65, 0.95), {"param": Vector4(0.3, 0, 0, 0), "spin": _rng.randf_range(-0.2, 0.2)})
	for index in 9:
		_add(t + _rng.randf_range(0.1, 0.45), FLAME, Face.UPRIGHT, _to + _around(0.3, _reach * 0.85), _rng.randf_range(0.5, 0.95), _rng.randf_range(0.5, 0.8), {"param": Vector4(0.36, 0, 0, 0)})
	_ground_ring(t, _to, _reach * 1.15, 0.55)
	_ground_ring(t + 0.12, _to, _reach * 0.85, 0.5)
	_embers(t, _to, 34, _reach * 0.8)

func _blizzard() -> void:
	var hit := _throw(0.0, 0.0)
	var along := (hit - _from).normalized()
	# Three crystals fly in a cluster, a cold wake turning behind them.
	for index in 3:
		var aside: Vector3 = along.cross(Vector3.UP).normalized() * [0.0, 0.26, -0.26][index] + Vector3.UP * [0.14, -0.1, -0.1][index]
		_add(index * 0.03, STAR, Face.CAMERA, _from + aside * unit, 0.5, _land_time - index * 0.03, {"param": Vector4(0.22, 0, 0, 0), "drift": (hit - _from) / (_land_time - index * 0.03) / unit, "spin_speed": 9.0, "steady": true})
	for index in 10:
		var k := (index + 0.5) / 10.0
		_add(_land_time * k, SWIRL if index % 3 == 0 else STAR, Face.CAMERA, _from.lerp(hit, k) + _jitter(0.2), 0.42 if index % 3 == 0 else 0.22, 0.4, {"param": Vector4(3, 0.5, 0.16, 0) if index % 3 == 0 else Vector4(0.12, 0, 0, 0), "spin_speed": 5.0})
	var t := _land_time
	_impact(t, hit, 1.5, 12)
	# Crystals burst out of the ground around the target's feet.
	for index in 7:
		var lean := (index - 3) / 3.0
		_add(t + absf(lean) * 0.06, SHARD, Face.UPRIGHT, _to + _spoke(index, 7, 0.5), lerpf(1.15, 0.62, absf(lean)) * _rng.randf_range(0.9, 1.1), 0.95, {"param": Vector4(0.2, 1, 0, 0), "spin": lean * 0.34, "priority": 3 - absi(index - 3)})
	_ground_ring(t, _to, 1.7, 0.5)
	_twinkles(t, _to, 14, 1.1)

func _blizzard_area() -> void:
	_land_time = AREA_STRIKE
	_circle()
	var t := _land_time
	# Wind blades sweep round before the ice breaks through.
	for index in 5:
		var angle := TAU * index / 5.0
		_add(0.18 + index * 0.06, CRESCENT, Face.GROUND, _to + Vector3.UP * 0.35 * unit, _reach * _rng.randf_range(0.7, 1.0) / unit, 0.42, {"param": Vector4(0.2, 0.86, 0, 0), "spin": angle, "spin_speed": -7.0, "glow": 0.1})
	_add(0.15, SWIRL, Face.GROUND, _to, _reach / unit, 0.8, {"param": Vector4(4, 0.55, 0.1, 0), "spin_speed": 6.0, "glow": 0.1})
	_impact(t, _to + Vector3.UP * CHEST * unit, 2.1, 14)
	for index in 5:
		_add(t + index * 0.012, SHARD, Face.UPRIGHT, _to + _spoke(index, 5, 0.45), _rng.randf_range(1.3, 1.75), 1.15, {"param": Vector4(0.2, 1, 0, 0), "spin": _rng.randf_range(-0.22, 0.22), "priority": 3})
	for index in 14:
		var ring := 0.55 if index % 2 == 0 else 0.88
		_add(t + 0.06 + ring * 0.14 + index * 0.006, SHARD, Face.UPRIGHT, _to + _spoke(index, 14, _reach * ring), _rng.randf_range(0.6, 1.1), _rng.randf_range(0.85, 1.05), {"param": Vector4(0.22, 1, 0, 0), "spin": _rng.randf_range(-0.34, 0.34)})
	_ground_ring(t, _to, _reach * 1.15, 0.6)
	_twinkles(t, _to, 32, _reach)

func _thunder() -> void:
	_land_time = 0.3
	var sky := _to + Vector3.UP * 5.6 * unit
	_add(0.0, RING, Face.GROUND, sky, 1.4, 0.45, {"param": Vector4(0.9, 0.35, 0.09, 0.4), "spin_speed": 6.0})
	_add(0.05, CIRCLE, Face.GROUND, _to, 1.15, 0.7, {"spin_speed": 3.0, "glow": 0.1})
	var t := _land_time
	_strike(t - 0.04, _to, 3.0, 0.3)
	_strike(t + 0.1, _to, 3.0, 0.24)
	_impact(t, _to + Vector3.UP * 0.5 * unit, 1.8, 11)
	_sparks_on_ground(t, _to, 1.7, 5)
	_ground_ring(t, _to, 1.7, 0.35)
	_add(t + 0.02, STAR, Face.CAMERA, _to + Vector3.UP * 0.5 * unit, 1.6, 0.35, {"param": Vector4(0.1, 0, 0, 0)})

func _thunder_area() -> void:
	_land_time = AREA_STRIKE + 0.1
	_circle()
	var t := _land_time
	# Bolts walk round the circle, then the great one falls in the middle.
	for index in 6:
		var at := _to + _spoke(index * 2 + index / 3, 6, _reach * _rng.randf_range(0.55, 0.85))
		var when := 0.24 + index * 0.065
		_strike(when, at, 2.6, 0.26)
		_add(when + 0.03, BURST, Face.CAMERA, at + Vector3.UP * 0.25 * unit, 0.8, 0.28, {"param": Vector4(9, 0.18, 0.09, 0)})
	for repeat in 3: _strike(t - 0.04 + repeat * 0.1, _to, 3.6, 0.28, 0.055)
	_impact(t, _to + Vector3.UP * 0.6 * unit, 2.8, 15)
	_sparks_on_ground(t, _to, _reach * 1.1, 8)
	_sparks_on_ground(t + 0.16, _to, _reach * 0.85, 6)
	_ground_ring(t, _to, _reach * 1.2, 0.45)
	_ground_ring(t + 0.1, _to, _reach * 0.8, 0.4)

func _stone() -> void:
	_land_time = 0.62
	var t := _land_time
	_add(0.0, CIRCLE, Face.GROUND, _to, 1.15, 0.75, {"spin_speed": -1.5, "glow": 0.1})
	# Rubble gathers overhead into a boulder that drops on the target.
	var top := _to + Vector3.UP * 3.6 * unit
	for index in 8:
		var start := _to + _spoke(index, 8, 1.2)
		_add(0.02 * index, ROCK, Face.CAMERA, start, _rng.randf_range(0.16, 0.28), 0.34, {"param": Vector4(0.75, 0, 0, 0), "drift": (top - start) / 0.34 / unit, "spin_speed": 5.0, "steady": true, "glow": 0.2})
	var fall := (_to + Vector3.UP * 0.9 * unit - top) / unit
	_add(0.3, ROCK, Face.CAMERA, top, 0.95, 0.16, {"param": Vector4(0.8, 0, 0, 0), "spin_speed": 1.5, "steady": true, "grow_from": 0.3, "priority": 3})
	_add(0.46, ROCK, Face.CAMERA, top, 0.95, t - 0.46, {"param": Vector4(0.8, 0, 0, 0), "drift": fall / (t - 0.46), "spin_speed": 1.5, "steady": true, "priority": 3})
	for index in 4:
		_add(0.48 + index * 0.02, SLIVER, Face.UPRIGHT, top + _jitter(0.6), 0.9, 0.22, {"param": Vector4(0.05, 0, 0, 0), "drift": fall * 2.5})
	_impact(t, _to + Vector3.UP * 0.6 * unit, 1.7, 10)
	_add(t, CRACK, Face.GROUND, _to, 2.1, 0.9, {"param": Vector4(8, 0.06, 0, 0), "glow": 0.1})
	_ground_ring(t, _to, 1.8, 0.45)
	_rubble(t, _to + Vector3.UP * 0.5 * unit, 12, 0.3)

func _stone_area() -> void:
	_land_time = AREA_STRIKE
	_circle()
	var t := _land_time
	for index in 7:
		_add(0.12 + index * 0.05, ROCK, Face.CAMERA, _to + _around(0.4, _reach * 0.8), _rng.randf_range(0.12, 0.22), 0.4, {"param": Vector4(0.75, 0, 0, 0), "drift": Vector3.UP * 1.6, "spin_speed": 3.0, "glow": 0.2})
	_add(t - 0.05, CRACK, Face.GROUND, _to, _reach * 1.15 / unit, 1.1, {"param": Vector4(10, 0.05, 0, 0), "glow": 0.08})
	# Slabs heave up from the middle outward.
	for index in 4:
		_add(t + index * 0.015, SHARD, Face.UPRIGHT, _to + _spoke(index, 4, 0.45), _rng.randf_range(1.1, 1.5), 1.1, {"param": Vector4(0.4, 0.8, 0, 0), "spin": _rng.randf_range(-0.3, 0.3), "priority": 3})
	for index in 12:
		var ring := 0.5 if index % 2 == 0 else 0.85
		_add(t + 0.05 + ring * 0.2, SHARD, Face.UPRIGHT, _to + _spoke(index, 12, _reach * ring), _rng.randf_range(0.5, 0.95), _rng.randf_range(0.8, 1.0), {"param": Vector4(0.42, 0.8, 0, 0), "spin": _rng.randf_range(-0.4, 0.4)})
	_impact(t, _to + Vector3.UP * 0.7 * unit, 2.2, 11)
	_ground_ring(t, _to, _reach * 1.2, 0.5)
	_rubble(t, _to + Vector3.UP * 0.6 * unit, 24, 0.32)

func _water() -> void:
	var hit := _throw(0.72, 0.44)
	for index in 12:
		var k := (index + 0.5) / 12.0
		var at := _from.lerp(hit, k)
		_add(_land_time * k, SWIRL if index % 2 == 0 else ORB, Face.CAMERA, at + _jitter(0.14), 0.5 if index % 2 == 0 else 0.2, 0.32, {"param": Vector4(2, 0.7, 0.24, 0) if index % 2 == 0 else Vector4(0.55, 0, 0, 0), "spin_speed": 8.0, "drift": Vector3.DOWN * 0.6})
	var t := _land_time
	_impact(t, hit, 1.35, 9)
	_add(t, CROWN, Face.UPRIGHT, _to, 1.5, 0.7, {"param": Vector4(0.75, 1.5, 0, 0)})
	_add(t + 0.07, CROWN, Face.UPRIGHT, _to, 1.1, 0.6, {"param": Vector4(0.8, 1.6, 0, 0)})
	for index in 3: _ground_ring(t + index * 0.1, _to, 1.9 - index * 0.35, 0.55)
	_drops(t, _to + Vector3.UP * 0.4 * unit, 16)

func _water_area() -> void:
	_land_time = AREA_STRIKE
	_circle()
	var t := _land_time
	# A whirlpool draws in, then the geysers break out of it.
	_add(0.1, SWIRL, Face.GROUND, _to, _reach * 1.05 / unit, 1.15, {"param": Vector4(3, 0.8, 0.16, 0), "spin_speed": 7.0, "glow": 0.1})
	_add(t - 0.05, COLUMN, Face.UPRIGHT, _to, 2.4, 0.8, {"param": Vector4(0.26, 0.8, 0, 0)})
	_add(t, CROWN, Face.UPRIGHT, _to, 2.4, 0.85, {"param": Vector4(0.8, 1.35, 0, 0), "priority": 3})
	for index in 7:
		var at := _to + _spoke(index, 7, _reach * 0.7)
		_add(t + 0.04 + index * 0.03, COLUMN, Face.UPRIGHT, at, _rng.randf_range(1.0, 1.4), 0.65, {"param": Vector4(0.26, 0.9, 0, 0)})
		_add(t + 0.08 + index * 0.03, CROWN, Face.UPRIGHT, at, 0.8, 0.55, {"param": Vector4(0.8, 1.3, 0, 0)})
	_impact(t, _to + Vector3.UP * CHEST * unit, 1.9, 9)
	for index in 3: _ground_ring(t + index * 0.13, _to, _reach * (1.25 - index * 0.2), 0.65)
	_drops(t, _to + Vector3.UP * 0.8 * unit, 34)

func _cure() -> void:
	_land_time = 0.45
	_heal_on(_to, 1.0)

func _cure_area() -> void:
	_land_time = AREA_STRIKE
	_circle(1.6)
	_heal_on(_to, 1.15)
	for index in 6:
		var at := _to + _spoke(index, 6, _reach * 0.7)
		_add(0.25 + index * 0.05, COLUMN, Face.UPRIGHT, at, 1.0, 0.9, {"param": Vector4(0.13, 0.7, 0, 0)})
		_add(0.3 + index * 0.05, CROSS, Face.CAMERA, at + Vector3.UP * 0.5 * unit, 0.36, 1.0, {"param": Vector4(0.2, 0, 0, 0), "drift": Vector3.UP * 1.1, "glow": 0.3})
	_ground_ring(_land_time, _to, _reach * 1.1, 0.7)
	_twinkles(0.3, _to, 26, _reach * 0.9)

## Rings of light climb the healed one, with crosses and sparks floating off.
func _heal_on(at: Vector3, size: float) -> void:
	_add(0.0, CIRCLE, Face.GROUND, at, 1.3 * size, 1.3, {"spin_speed": 1.2, "glow": 0.1})
	_add(0.12, COLUMN, Face.UPRIGHT, at, 1.5 * size, 1.05, {"param": Vector4(0.3, 0.75, 0, 0), "opacity": 0.45})
	for index in 4:
		_add(0.1 + index * 0.13, RING, Face.GROUND, at + Vector3.UP * 0.1 * unit, 0.95 * size, 0.75, {"param": Vector4(0.88, 0.62, 0.06, 0.7), "drift": Vector3.UP * 2.4, "spin_speed": 5.0, "glow": 0.2})
	for index in 7:
		_add(0.2 + index * 0.08, CROSS, Face.CAMERA, at + _around(0.35, 0.95) + Vector3.UP * _rng.randf_range(0.2, 0.9) * unit, _rng.randf_range(0.2, 0.34), 0.95, {"param": Vector4(0.2, 0, 0, 0), "drift": Vector3.UP * _rng.randf_range(0.7, 1.3), "glow": 0.3})
	_add(_land_time, STAR, Face.CAMERA, at + Vector3.UP * CHEST * unit, 1.15 * size, 0.5, {"param": Vector4(0.13, 0, 0, 0)})
	_add(_land_time, RING, Face.CAMERA, at + Vector3.UP * CHEST * unit, 1.3 * size, 0.5, {"param": Vector4(0.2, 0.85, 0.05, 0.3)})
	_twinkles(0.15, at, 12, 0.9)


# --- Building blocks -------------------------------------------------------------------------------------------

## A projectile from the staff to the target's chest, setting the moment it lands; `size` 0 leaves the ball out.
func _throw(size: float, core: float) -> Vector3:
	var hit := _to + Vector3.UP * CHEST * unit
	_land_time = clampf(_from.distance_to(hit) / (SPEED * unit), FLIGHT.x, FLIGHT.y)
	_add(0.0, BURST, Face.CAMERA, _from, 0.75, 0.25, {"param": Vector4(10, 0.15, 0.08, 0)})
	_add(0.0, RING, Face.CAMERA, _from, 0.8, 0.3, {"param": Vector4(0.15, 0.85, 0.07, 0.3)})
	if size > 0.0:
		_add(0.0, ORB, Face.CAMERA, _from, size, _land_time, {"param": Vector4(core, 0, 0, 0), "drift": (hit - _from) / _land_time / unit, "steady": true, "glow": 0.3, "priority": 3})
	return hit

## The spiky flash and the brushed ring where the blow lands.
func _impact(t: float, at: Vector3, size: float, rays: int) -> void:
	# Near enough to the camera that the ground does not cut off its lower half.
	var lift := maxf(0.8, size * 1.2)
	_add(t, BURST, Face.CAMERA, at, size, 0.38, {"param": Vector4(rays, 0.26, 0.07, 0), "priority": 4, "lift": lift})
	_add(t + 0.02, RING, Face.CAMERA, at, size * 1.05, 0.42, {"param": Vector4(0.25, 0.86, 0.075, 0.6), "priority": 2, "lift": lift})
	for index in rays:
		var out := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.3, 1), _rng.randf_range(-1, 1)).normalized()
		_add(t + 0.03, STAR, Face.CAMERA, at + out * 0.3 * size * unit, _rng.randf_range(0.1, 0.22), _rng.randf_range(0.3, 0.5), {"param": Vector4(0.3, 0, 0, 0), "drift": out * size * 1.8, "glow": 0.35})

func _circle(life := 1.15) -> void:
	_add(0.0, CIRCLE, Face.GROUND, _to, _reach * 1.08 / unit, life, {"spin_speed": 1.4, "glow": 0.07})
	for index in 10:
		_add(_rng.randf_range(0.1, 0.45), SLIVER, Face.UPRIGHT, _to + _spoke(index, 10, _reach * 0.95), 0.45, 0.4, {"param": Vector4(0.07, 0, 0, 0), "drift": Vector3.UP * 2.0, "glow": 0.25})

func _ground_ring(t: float, at: Vector3, size: float, life: float) -> void:
	_add(t, RING, Face.GROUND, at, size / unit if spell.radius > 0 else size, life, {"param": Vector4(0.2, 0.88, 0.07, 0.5), "glow": 0.1})

func _strike(t: float, at: Vector3, height: float, life: float, width := 0.045) -> void:
	_add(t, BOLT, Face.UPRIGHT, at, height, life, {"param": Vector4(width, 0.17, 11, 0.45), "glow": 0.09, "priority": 3})

## Lightning crawling out over the ground.
func _sparks_on_ground(t: float, at: Vector3, size: float, count: int) -> void:
	_add(t, CRACK, Face.GROUND, at, size / unit if spell.radius > 0 else size, 0.4, {"param": Vector4(count, 0.07, 0, 0), "glow": 0.1})

func _embers(t: float, at: Vector3, count: int, spread: float) -> void:
	for index in count:
		_add(t + _rng.randf_range(0.0, 0.35), ORB if index % 3 else STAR, Face.CAMERA, at + _around(0.1, spread) + Vector3.UP * _rng.randf_range(0.1, 0.9) * unit, _rng.randf_range(0.07, 0.15), _rng.randf_range(0.5, 0.9),
			{"param": Vector4(0.4, 0, 0, 0), "drift": Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(1.4, 3.0), _rng.randf_range(-0.5, 0.5)), "glow": 0.45})

func _twinkles(t: float, at: Vector3, count: int, spread: float) -> void:
	for index in count:
		_add(t + _rng.randf_range(0.0, 0.7), STAR, Face.CAMERA, at + _around(0.1, spread) + Vector3.UP * _rng.randf_range(0.1, 1.9) * unit, _rng.randf_range(0.12, 0.3), _rng.randf_range(0.35, 0.6), {"param": Vector4(0.14, 0, 0, 0), "drift": Vector3.UP * 0.3, "glow": 0.25})

func _rubble(t: float, at: Vector3, count: int, size: float) -> void:
	for index in count:
		var out := _around(1.0, 1.0).normalized()
		_add(t, ROCK, Face.CAMERA, at + out * 0.3 * unit, size * _rng.randf_range(0.4, 1.0), _rng.randf_range(0.55, 0.85), {"param": Vector4(0.75, 0, 0, 0), "drift": out * _rng.randf_range(1.5, 4.0) + Vector3.UP * _rng.randf_range(2.5, 5.5), "gravity": 13.0, "spin_speed": _rng.randf_range(-8, 8), "glow": 0.2})

func _drops(t: float, at: Vector3, count: int) -> void:
	for index in count:
		var out := _around(1.0, 1.0).normalized()
		_add(t + _rng.randf_range(0.0, 0.12), ORB, Face.CAMERA, at + out * 0.3 * unit, _rng.randf_range(0.08, 0.2), _rng.randf_range(0.5, 0.8), {"param": Vector4(0.5, 0, 0, 0), "drift": out * _rng.randf_range(0.8, 3.0) + Vector3.UP * _rng.randf_range(2.5, 5.0), "gravity": 11.0, "glow": 0.4})

func _around(inner: float, outer: float) -> Vector3:
	var angle := _rng.randf() * TAU
	var r := sqrt(_rng.randf_range(inner * inner, outer * outer)) * (1.0 if spell.radius > 0 else unit)
	return Vector3(cos(angle) * r, 0, sin(angle) * r)

## Point `index` of `count` round a circle of `r`, a little off its place.
func _spoke(index: int, count: int, r: float) -> Vector3:
	var angle := TAU * (index + _rng.randf_range(-0.25, 0.25)) / count
	return Vector3(cos(angle), 0, sin(angle)) * r * (1.0 if spell.radius > 0 else unit)

func _jitter(amount: float) -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * amount * unit

## One piece from time `t`: `size` is half its quad's side. Options: param (the shape's knobs), drift (m/s), gravity,
## spin, spin_speed, glow (its width), opacity, priority, steady (keeps its shape for its whole life), grow_from, lift.
func _add(t: float, mode: int, face: int, at: Vector3, size: float, life: float, options := {}) -> void:
	_events.append({"t": maxf(t, 0.0), "mode": mode, "face": face, "at": at, "size": size, "life": life, "options": options})


# --- Pieces ----------------------------------------------------------------------------------------------------

func _spawn(event: Dictionary) -> void:
	var options: Dictionary = event.options
	var laid: bool = event.face == Face.GROUND
	var mesh := MeshInstance3D.new()
	mesh.mesh = _plane if laid else _quad
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var colors: Dictionary = SpellBook.ELEMENTS[spell.element]
	material.set_shader_parameter("mode", event.mode)
	material.set_shader_parameter("billboard", event.face)
	material.set_shader_parameter("seed", _rng.randf_range(0.0, 50.0))
	material.set_shader_parameter("param", options.get("param", Vector4.ZERO))
	material.set_shader_parameter("glow_size", options.get("glow", 0.16))
	material.set_shader_parameter("glow_color", colors.glow)
	material.set_shader_parameter("edge_color", colors.edge)
	material.set_shader_parameter("opacity", options.get("opacity", 1.0))
	material.set_shader_parameter("lift", options.get("lift", 0.45 if laid else 0.15) * unit)
	material.render_priority = options.get("priority", 0 if laid else 1)
	mesh.material_override = material
	var at: Vector3 = event.at
	var size: float = event.size * unit
	var tilt := Basis.IDENTITY
	# Whatever starts at the target's feet follows the ground where it stands.
	if ground.is_valid() and absf(at.y - _to.y) < 0.02:
		at.y = ground.call(at.x, at.z) + 0.05 * unit
		if laid: tilt = _ground_basis(at, size * 0.6)
	if event.mode in STANDING and event.face == Face.UPRIGHT: at.y += size
	add_child(mesh)
	var piece := {"node": mesh, "material": material, "born": event.t, "life": event.life, "at": at, "size": size, "tilt": tilt, "options": options}
	_pieces.append(piece)

func _ground_basis(at: Vector3, r: float) -> Basis:
	var x := Vector3(2.0 * r, float(ground.call(at.x + r, at.z)) - float(ground.call(at.x - r, at.z)), 0.0).normalized()
	var z := Vector3(0.0, float(ground.call(at.x, at.z + r)) - float(ground.call(at.x, at.z - r)), 2.0 * r).normalized()
	var up := z.cross(x).normalized()
	return Basis(x, up, x.cross(up).normalized())

func _advance(piece: Dictionary) -> bool:
	var age: float = _time - piece.born
	var k: float = age / piece.life
	if k >= 1.0: return false
	var options: Dictionary = piece.options
	var at: Vector3 = piece.at + (options.get("drift", Vector3.ZERO) as Vector3) * unit * age
	at.y -= 0.5 * options.get("gravity", 0.0) * unit * age * age
	var size: float = piece.size * lerpf(options.get("grow_from", 1.0), 1.0, k)
	(piece.node as Node3D).global_transform = Transform3D((piece.tilt as Basis).scaled_local(Vector3.ONE * size), at)
	var material: ShaderMaterial = piece.material
	material.set_shader_parameter("progress", 0.38 if options.get("steady", false) else k)
	material.set_shader_parameter("spin", options.get("spin", 0.0) + options.get("spin_speed", 0.0) * age)
	return true
