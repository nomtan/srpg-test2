extends Node3D
## Plays one staff spell or volley of magic arrows (spell_book.gd) from the weapon to its target. `landed` tells the caller when the blow
## (or the healing) arrives; the node frees itself after the last part has died away.
## Shared by the field, the SRPG battle and the tactics battle: it knows nothing of units or grids.
##
## A spell is a list of parts, each a mesh with one of the shaders in fx/ and a time to appear: simulated fire and
## smoke, clear crystals, torn stone, forked lightning, columns of light and what they leave on the ground. The
## shaders move everything from the part's age alone, so nothing is updated here but that age.

signal landed

const SpellBook := preload("res://scripts/magic/spell_book.gd")
const Kit := preload("res://scripts/magic/magic_fx_kit.gd")
## Domains are opened by a script built on this one, so it is loaded when first needed.
const ZONE_PATH := "res://scripts/magic/magic_zone.gd"
## So are the support spells.
const SUPPORT_PATH := "res://scripts/magic/magic_support.gd"
enum Sprite {GLOW, SPARK, GAS, GLINT, SPLASH, DROP, RAYS, LEAF, FIRE}
enum Ground {SIGIL, CRACKS, SHOCK, SCORCH, FROST, RIPPLE, ABYSS, POOL, WHIRL, COALS}
enum Ribbon {BOLT, TENDRIL, THREAD}
enum Beam {LIGHT, WATER, WIND}
enum Orb {FIRE, WATER, VOID, BUBBLE, LIGHT}
## Projectile speed (m/s) and the bounds of its flight time.
const SPEED := 15.0
const FLIGHT := Vector2(0.22, 0.7)
## When an area spell's blow lands, after its circle has opened.
const AREA_STRIKE := 0.6
const CHEST := 0.9
const LIGHT_RANGE := 9.0
## How far the dark's effects lean to the illustrated look (over 0.5; 1 is all the way).
const DARK_INKED := 0.55
## Single spells are drawn this much larger than the unit they strike, to stand up to the big enemies.
const SINGLE_SIZE := 1.35
## How far the scene darkens under a spell (0 leaves it alone) and how hard its blow shakes the camera (m).
const DIM := {"single": 0.42, "area": 0.58, "heal": 0.24}
const SHAKE := {"single": 0.06, "area": 0.13}
## Per element: the light it gives, its glow, its hottest tone.
const COLORS := {
	"fire": {"light": Color("ff8a3c"), "glow": Color("ff5a14"), "hot": Color("ffe2a0")},
	"ice": {"light": Color("9fdcff"), "glow": Color("5cb8ff"), "hot": Color("ecfaff")},
	"thunder": {"light": Color("c9ccff"), "glow": Color("6a6cff"), "hot": Color("fff3c4")},
	"earth": {"light": Color("ffb86a"), "glow": Color("e0791e"), "hot": Color("ffdf9e")},
	"water": {"light": Color("7fc4ff"), "glow": Color("2f8cf0"), "hot": Color("e2f6ff")},
	"wind": {"light": Color("d2fff2"), "glow": Color("4fe0c0"), "hot": Color("f4fffb")},
	"heal": {"light": Color("9cffb4"), "glow": Color("3fdc7c"), "hot": Color("eaffdc")},
	"light": {"light": Color("fff0c0"), "glow": Color("ffc653"), "hot": Color("fffbea")},
	"dark": {"light": Color("a04cff"), "glow": Color("7a1fe0"), "hot": Color("ff8ae0"),
		"arrow": {"color": Color("8a2be8"), "hot": Color("c070ff"), "heart": Color("08000e"), "solid": 1.0}},
}
## The support spells have colors of their own, by id.
const SUPPORT_COLORS := {
	"protes": {"light": Color("9ccbff"), "glow": Color("2f8dff"), "hot": Color("eef8ff")},
	"shell": {"light": Color("c3b4ff"), "glow": Color("7a52ff"), "hot": Color("f1ecff")},
	"haste": {"light": Color("ffb27a"), "glow": Color("ff5c12"), "hot": Color("fff0c4")},
	"madrigal": {"light": Color("ffe39a"), "glow": Color("ff9c0c"), "hot": Color("fff3c8")},
	"minuet": {"light": Color("ff9aa0"), "glow": Color("ff1028"), "hot": Color("ffd8b4")},
	"acumen": {"light": Color("a9b2ff"), "glow": Color("4a48ff"), "hot": Color("e9ecff")},
	"regen": {"light": Color("b8ffb0"), "glow": Color("3fce5c"), "hot": Color("f6ffdc")},
	"mazurka": {"light": Color("a8fff2"), "glow": Color("12c8bc"), "hot": Color("effffb")},
	"slow": {"light": Color("e0b878"), "glow": Color("b8792a"), "hot": Color("ffeec4")},
	"paralyze": {"light": Color("ffe98a"), "glow": Color("ffc400"), "hot": Color("fffde0")},
	"poison": {"light": Color("b8e860"), "glow": Color("74b80e"), "hot": Color("efffb8")},
	"gravity": {"light": Color("8a5cff"), "glow": Color("5a1ee0"), "hot": Color("d9b0ff")},
	"blind": {"light": Color("7a4cb0"), "glow": Color("5a2a96"), "hot": Color("d8b8ff")},
	"fade": {"light": Color("a8c4ee"), "glow": Color("5f8fe0"), "hot": Color("eef5ff")},
}
## Arrows are drawn this large, by how many a volley has.
const ARROW_SIZE := {1: 1.15, 3: 0.95, 7: 0.82}
const ARROW_LENGTH := 1.2

static var _warm := false

var spell: Dictionary
## Returns the ground height at (x, z); without it the ground is level with the target.
var ground: Callable
## Size of the whole effect: 1 for units about 1.6 m tall.
var unit := 1.0
var has_landed := false
var _from: Vector3
var _to: Vector3
var _reach := 1.0
## Sized in meters of ground rather than for the one unit struck.
var _area := false
## Ground points a volley's arrows are shared out among.
var _marks := PackedVector3Array()
var _time := 0.0
var _land_time := 0.0
var _last := 0.0
var _parts: Array[Dictionary] = []
var _look: Dictionary
var _light: OmniLight3D
var _light_hold := 0.0
var _veil: ShaderMaterial
var _dim := 0.0
var _dim_end := 0.0
var _flash := 0.0
var _shake := 0.0
var _shaken: Camera3D
var _shake_offset := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


## Lets `cast_spell` loose from `from` (the staff's tip) at the ground point `to`; `reach` is how far around it
## an area spell strikes (m). A volley's arrows are shared out among `marks`, or scattered in reach without any.
## A domain opens for its first blow alone; magic_zone.gd's deploy() lets it stand longer.
static func cast(parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height := Callable(), size := 1.0, marks := PackedVector3Array()) -> Node3D:
	if SpellBook.is_zone(cast_spell):
		var zone := load(ZONE_PATH)
		return zone.deploy(parent, cast_spell, from, to, reach, ground_height, size, zone.BRIEF)
	if SpellBook.is_support(cast_spell): return load(SUPPORT_PATH).bestow(parent, cast_spell, from, to, ground_height, size)
	var fx = _make(parent, cast_spell, from, to, reach, ground_height, size)
	fx._marks = marks
	fx._schedule_spell()
	fx._begin()
	return fx

## The aura that wells up round a caster while the weapon winds up, `seconds` long.
static func charge(parent: Node, cast_spell: Dictionary, at: Vector3, seconds: float, ground_height := Callable(), size := 1.0) -> Node3D:
	var fx = _make(parent, cast_spell, at, at, 1.0, ground_height, size)
	fx._gather(seconds)
	fx.has_landed = true
	fx._warm_up(at)
	fx._begin()
	return fx

static func _make(parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height: Callable, size: float) -> Node3D:
	return _prepare(new(), parent, cast_spell, from, to, reach, ground_height, size)

static func _prepare(fx: Node3D, parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height: Callable, size: float) -> Node3D:
	fx.name = "MagicFx"
	fx.spell = cast_spell
	fx.ground = ground_height
	var volley := SpellBook.is_arrow(cast_spell)
	fx._area = cast_spell.radius > 0 and not volley
	fx.unit = size * (1.0 if fx._area or volley else SINGLE_SIZE)
	fx._from = from
	fx._to = to
	fx._reach = reach
	fx._look = SUPPORT_COLORS.get(cast_spell.id, COLORS[cast_spell.element])
	fx._rng.randomize()
	parent.add_child(fx)
	return fx

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_light = OmniLight3D.new()
	_light.light_color = _look.light
	_light.omni_range = LIGHT_RANGE * unit + (_reach if _area else 0.0)
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	add_child(_light)

func _begin() -> void:
	for part in _parts: _last = maxf(_last, part.born + part.life)
	_last = maxf(_last, _land_time)
	_process(0.0)

func _process(delta: float) -> void:
	_time += delta
	for index in range(_parts.size() - 1, -1, -1):
		var part: Dictionary = _parts[index]
		var age: float = _time - part.born
		if age < 0.0: continue
		if age >= part.life:
			part.node.queue_free()
			_parts.remove_at(index)
			continue
		if not part.node.visible: part.node.show()
		part.material.set_shader_parameter("time", age)
		if part.has("move"): part.move.call(part.node, age / part.life)
	_shine()
	_darken()
	_quake(delta)
	if not has_landed and _time >= _land_time:
		has_landed = true
		landed.emit()
	if _time >= _last: queue_free()

func _exit_tree() -> void:
	if is_instance_valid(_shaken): _offset_camera(Vector2.ZERO)

## Rides along with a projectile, flares as the spell lands and dies away.
func _shine() -> void:
	if has_landed and _land_time == 0.0:
		_light.visible = false
		return
	var way := clampf(_time / maxf(_land_time, 0.01), 0.0, 1.0)
	_light.position = (_from if _is_thrown() else _to + Vector3.UP * unit).lerp(_to + Vector3.UP * unit, way)
	var after := _time - _land_time
	var tremble := 0.85 + 0.15 * sin(_time * 47.0) * sin(_time * 31.0)
	if after < 0.0: _light.light_energy = 1.3 * way
	else: _light.light_energy = (5.5 * exp(-after * 6.0) + 1.6 * clampf(1.0 - after / maxf(_light_hold, 0.01), 0.0, 1.0)) * tremble

func _is_thrown() -> bool:
	return spell.id in ["fireball", "blizzard", "water", "wind", "dark"] or SpellBook.is_arrow(spell)

## The veil closes as the spell begins, bursts white with the blow and lifts before the last part goes.
func _darken() -> void:
	if _veil == null: return
	var show := clampf(_time / 0.22, 0.0, 1.0) * (1.0 - smoothstep(_dim_end - 0.5, _dim_end, _time))
	var tone: Color = Color(0.008, 0.012, 0.04) if spell.element != "dark" else Color(0.02, 0.0, 0.035)
	_veil.set_shader_parameter("color", Color(tone, _dim * show))
	var after := _time - _land_time
	_veil.set_shader_parameter("flash_amount", _flash * exp(-after * 15.0) if after >= 0.0 else 0.0)
	var camera := get_viewport().get_camera_3d()
	if camera and not camera.is_position_behind(_to):
		_veil.set_shader_parameter("middle", camera.unproject_position(_to + Vector3.UP * unit) / get_viewport().get_visible_rect().size)

func _quake(_delta: float) -> void:
	var after := _time - _land_time
	if _shake <= 0.0 or after < 0.0: return
	var camera := get_viewport().get_camera_3d()
	if camera == null: return
	if camera != _shaken:
		if is_instance_valid(_shaken): _offset_camera(Vector2.ZERO)
		_shaken = camera
		_shake_offset = Vector2.ZERO
	var power := _shake * exp(-after * 7.0)
	_offset_camera(Vector2(sin(after * 83.0), cos(after * 71.0)) * power if power > 0.002 else Vector2.ZERO)

## Moves the camera's frustum by the change since the last time, leaving whatever else shifts it in place.
func _offset_camera(offset: Vector2) -> void:
	_shaken.h_offset += offset.x - _shake_offset.x
	_shaken.v_offset += offset.y - _shake_offset.y
	_shake_offset = offset

## Draws every shader once, too small to see, while the staff winds up: the first blow does not wait for them.
func _warm_up(at: Vector3) -> void:
	if _warm: return
	_warm = true
	for shader in Kit.SHADERS:
		if shader == Kit.VEIL: continue
		var node := _part(0.0, 0.2, Kit.quad(), shader, {})
		node.scale = Vector3.ONE * 0.001
		node.position = at + Vector3.UP * unit


# --- Spells ---------------------------------------------------------------------------------------------------

func _schedule_spell() -> void:
	var area := _area
	var heals := SpellBook.heals(spell)
	if SpellBook.is_arrow(spell):
		_volley()
		area = spell.arrows > 3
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
		"wind": _wind()
		"wind_area": _wind_area()
		"holy": _holy()
		"holy_area": _holy_area()
		"dark": _dark()
		"dark_area": _dark_area()
		"cure": _cure()
		"cure_area": _cure_area()
	_stage(DIM.heal if heals else DIM.area if area else DIM.single, 0.0 if heals else SHAKE.area if area else SHAKE.single)

func _fireball() -> void:
	var hit := _throw()
	var t := _land_time
	_orb(0.0, t, Orb.FIRE, _from, 0.27, {"color": Color("ff5208"), "hot": Color("ffdc7a"), "strength": 1.15}, _fly(_from, hit))
	_halo(0.0, t, _from, hit, 0.95, Color("ff6a1c"))
	# The flame streams off the ball: puffs of fire born along its way.
	var way := hit - _from
	if Kit.illustrated:
		_wisps(0.0, t + 0.5, 14, func(i: int) -> Dictionary:
			var k := (i + 0.5) / 14.0
			return {"at": _from + way * k + _jitter(0.06), "v": way / t * 0.25 / unit + _jitter(0.3) / unit, "size": _rng.randf_range(0.3, 0.44), "life": _rng.randf_range(0.26, 0.4), "delay": maxf(t * k - 0.03, 0.0), "gravity": -1.2})
	else:
		_sprites(0.0, t + 0.5, Sprite.GAS, 26, func(i: int) -> Dictionary:
			var k := (i + 0.5) / 26.0
			return {"at": _from + way * k + _jitter(0.06), "v": way / t * 0.22 + _jitter(0.35), "size": _rng.randf_range(0.34, 0.5), "life": _rng.randf_range(0.26, 0.42), "delay": t * k, "gravity": -1.5, "grow": 1.5, "spin": 1.5, "color": Color(0.26, 0.2, 0.17)},
			{"sheet": Kit.BLAST, "frames": Vector2(2, 34), "heat": 4.0, "cover": 0.55, "soft": 0.2})
	_sprites(0.0, t + 0.7, Sprite.SPARK, 34, func(i: int) -> Dictionary:
		var k := (i + 0.5) / 34.0
		return {"at": _from + way * k + _jitter(0.12), "v": way / t * 0.3 + _jitter(1.4), "size": 0.022, "life": _rng.randf_range(0.25, 0.6), "delay": t * k, "gravity": 2.0, "stretch": 1.6, "color": Color("ff8a30"), "bright": 1.6})
	_explode(t, hit, 1.7)
	_flames(t + (0.2 if Kit.illustrated else 0.05), _to, 7, 0.2, 0.85, 1.0 if Kit.illustrated else 1.05, 1.35 if Kit.illustrated else 1.0)
	if Kit.illustrated: _haze(t + 0.3, _to + Vector3.UP * 0.8 * unit, 4, 0.5, 1.4)
	else: _smoke(t + 0.18, _to + Vector3.UP * 0.5 * unit, 7, 0.7, Color("2a2320"), 0.55, 1.3)
	_ground(t, 3.0 if Kit.illustrated else 2.6, Ground.COALS if Kit.illustrated else Ground.SCORCH, _to, 1.75, {"color": Color("ff5a10"), "hot": Color("ffd080")})
	_ground(t, 0.5, Ground.SHOCK, _to, 2.7, {"color": Color("ff7a28"), "hot": Color("ffe0a8")})
	_light_hold = 1.7 if Kit.illustrated else 1.0

func _fire_area() -> void:
	_land_time = AREA_STRIKE
	var t := _land_time
	_rim_sparks()
	# Embers are drawn in and the ground begins to give before it all goes up.
	_draw_in(0.05, t - 0.05, _to + Vector3.UP * 0.4 * unit, _reach * 1.1, 46, Color("ff8a30"))
	# Molten between the plates: it glows and cools in shades, as the fire over it does.
	_ground(t - 0.22, 2.4, Ground.CRACKS, _to, _reach * 1.25, {"color": Color("ff4a0a"), "hot": Color("ffd27a"), "strength": 1.4, "plates": 1.0, "inked": 0.0})
	_ground(t, 3.4 if Kit.illustrated else 3.0, Ground.COALS if Kit.illustrated else Ground.SCORCH, _to, _reach * 1.3, {"color": Color("ff5a10"), "hot": Color("ffd080")})
	_explode(t, _to + Vector3.UP * 0.9 * unit, 2.5)
	# The pillar in the middle, then fire breaking out round the circle.
	if Kit.illustrated:
		_fire(t + 0.2, 1.8, 1, func(_i: int) -> Dictionary: return {"at": _to, "size": 2.5, "life": 1.7})
	else:
		_sprites(t, 1.35, Sprite.GAS, 5, func(i: int) -> Dictionary:
			return {"at": _to + _around(0.0, 0.3), "size": _rng.randf_range(2.5, 3.3), "life": 1.0 + i * 0.07, "delay": i * 0.03, "color": Color(0.3, 0.24, 0.2)},
			{"sheet": Kit.FLAME, "loop_rate": 34.0, "upright": 1.0, "heat": 0.6, "cover": 0.35, "soft": 0.15, "lift": 0.5 * unit})
	for index in (0 if Kit.illustrated else 8):
		var at := _to + _spoke(index, 8, _reach * 0.72)
		_explode(t + 0.07 + index * 0.035, at + Vector3.UP * 0.4 * unit, _rng.randf_range(0.9, 1.25), false)
	if Kit.illustrated: _flames(t + 0.2, _to, 14, _reach * 0.78 / unit, _reach * 0.95 / unit, 1.6, 1.6)
	else: _flames(t + 0.1, _to, 20, _reach * 0.3 / unit, _reach * 0.95 / unit, 1.35, 1.25)
	if Kit.illustrated: _haze(t + 0.45, _to + Vector3.UP * 1.5 * unit, 8, _reach * 0.5 / unit, 1.8)
	else: _smoke(t + 0.35, _to + Vector3.UP * 1.0 * unit, 14, _reach * 0.7 / unit, Color("241d1a"), 0.9, 1.7)
	_embers(t, _to, 30 if Kit.illustrated else 90, _reach / unit, Color("ff8a30"))
	_ground(t, 0.6, Ground.SHOCK, _to, _reach * 1.6, {"color": Color("ff7a28"), "hot": Color("ffe0a8"), "strength": 1.2})
	_light_hold = 2.1 if Kit.illustrated else 1.6

func _blizzard() -> void:
	# As in the reference: ice breaks out of the ground in a line that runs at the target and ends in the greatest.
	var hit := _throw()
	_land_time = maxf(_land_time, 0.34)
	var t := _land_time
	var start := Vector3(_from.x, _to.y, _from.z)
	var line := _to - start
	var away := maxf(line.length(), 0.01)
	var ahead := line / away
	var aside := ahead.cross(Vector3.UP).normalized()
	var list: Array[Dictionary] = []
	var steps := clampi(int((away - 1.0 * unit) / (0.72 * unit)), 0, 9)
	var feet: Array[Vector3] = []
	for index in steps:
		var k := (index + 0.5) / maxf(steps, 1.0)
		var foot := start + ahead * lerpf(0.95 * unit, away - 0.75 * unit, k) + aside * _rng.randf_range(-0.14, 0.14) * unit
		foot.y = _height(foot)
		feet.append(foot)
		var delay := t * lerpf(0.12, 0.92, k)
		_cluster(list, foot, lerpf(1.0, 1.55, k) * _rng.randf_range(0.9, 1.15), delay, 4, 1.15)
		_ice_break(delay, foot, 0.62 + 0.2 * k)
	_cluster(list, _to, 2.7, t, 8, 1.25)
	_crystals(0.0, list, 1.15)
	_halo(0.0, t, _from, hit, 0.7, Color("8fd4ff"))
	_sprites(0.0, t + 0.5, Sprite.GLINT, 26, func(i: int) -> Dictionary:
		var k := (i + 0.5) / 26.0
		return {"at": _from.lerp(hit, k) + _jitter(0.18), "v": _jitter(0.5), "size": _rng.randf_range(0.08, 0.2), "life": _rng.randf_range(0.25, 0.5), "delay": t * k, "color": Color("a8e0ff"), "bright": 1.3})
	_ice_break(t, _to, 1.7)
	_flare(t, _to + Vector3.UP * 0.35 * unit, 2.1, 0.42, Color("bfe8ff"))
	_mist(t, _to, 12, 1.0, 1.1)
	for foot in feet: _mist(t * 0.6, foot, 3, 0.4, 0.75)
	_ground(t, 2.6, Ground.FROST, _to, 2.1, {"color": Color("7cc6f5"), "hot": Color("e8f8ff"), "seed": _rng.randf()})
	for index in feet.size():
		if index % 2 == 0: _ground(t * 0.5, 2.2, Ground.FROST, feet[index], 1.0, {"color": Color("7cc6f5"), "seed": _rng.randf()})
	_melt(t + 1.15, list)
	_light_hold = 1.5

func _blizzard_area() -> void:
	_land_time = AREA_STRIKE
	var t := _land_time
	_rim_sparks()
	# Snow is swept into the circle, then the ice breaks out from the middle to its rim.
	_swirl(0.05, t + 0.35, _to, _reach * 1.05, 90, Color("cfeeff"))
	_ground(0.2, 3.2, Ground.FROST, _to, _reach * 1.35, {"color": Color("7cc6f5"), "hot": Color("e8f8ff"), "seed": _rng.randf()})
	var list: Array[Dictionary] = []
	_cluster(list, _to, 3.1, t, 8, 1.35)
	for ring in 2:
		var count := 6 + ring * 5
		for index in count:
			var foot := _to + _spoke(index, count, _reach * (0.52 + 0.4 * ring))
			foot.y = _height(foot)
			_cluster(list, foot, _rng.randf_range(1.15, 1.75) - ring * 0.35, t + 0.05 + 0.08 * ring + _rng.randf_range(0.0, 0.04), 3, 1.0, (foot - _to).normalized() * 0.32)
			if (index + ring) % 2 == 0: _ice_break(t + 0.05 + 0.08 * ring, foot, 0.8)
	_crystals(0.0, list, 1.3)
	_ice_break(t, _to, 2.4)
	_flare(t, _to + Vector3.UP * 0.5 * unit, 3.2, 0.5, Color("bfe8ff"))
	_mist(t, _to, 30, _reach / unit, 1.5)
	_ground(t, 0.6, Ground.SHOCK, _to, _reach * 1.6, {"color": Color("7cc6ff"), "hot": Color("f0fbff")})
	_melt(t + 1.35, list)
	_light_hold = 1.8

func _thunder() -> void:
	_land_time = 0.34
	var t := _land_time
	var sky := _to + Vector3(_rng.randf_range(-0.6, 0.6), 7.0, _rng.randf_range(-0.6, 0.6)) * unit
	_cloud(0.0, t + 0.75, sky, 9, 1.0)
	# A feeler finds the way, the great stroke follows it and strikes twice more.
	_bolts(t - 0.12, 0.2, [_stroke(sky, _to, 0.1, 0.0, 2)], 0.45, 0.1)
	_strike(t, sky, _to, 0.46, 9)
	_strike(t + 0.13, sky, _to, 0.34, 6)
	_strike(t + 0.27, sky, _to, 0.17, 4)
	_ground_arcs(t, _to, 1.7, 7)
	_ground_arcs(t + 0.18, _to, 1.4, 5)
	_flare(t, _to + Vector3.UP * 0.25 * unit, 1.9, 0.28, Color("a8a8ff"))
	_spatter(t, _to + Vector3.UP * 0.15 * unit, 46, 6.5, Color("ffe6a0"))
	_ground(t, 0.42, Ground.SHOCK, _to, 2.6, {"color": Color("7a7cff"), "hot": Color.WHITE})
	_ground(t, 2.2, Ground.SCORCH, _to, 1.35, {"color": Color("8a8cff"), "hot": Color("ffffff")})
	_ground(t, 1.0, Ground.CRACKS, _to, 1.7, {"color": Color("5a5cff"), "hot": Color("f4f2ff"), "seed": _rng.randf()})
	_smoke(t + 0.12, _to, 5, 0.4, Color("4a4850"), 0.35, 1.0)
	_light_hold = 0.6

func _thunder_area() -> void:
	_land_time = AREA_STRIKE + 0.1
	var t := _land_time
	_rim_sparks()
	var sky := _to + Vector3.UP * 8.0 * unit
	_cloud(0.0, t + 1.0, sky, 24, _reach * 0.75 / unit)
	# Bolts walk round the circle, then the great one falls in the middle.
	for index in 7:
		var at := _to + _spoke(index * 3, 7, _reach * _rng.randf_range(0.55, 0.9))
		at.y = _height(at)
		var when := 0.2 + index * 0.062
		_strike(when, at + Vector3(_rng.randf_range(-1, 1), 7.4, _rng.randf_range(-1, 1)) * unit, at, 0.16, 3)
		_flare(when, at + Vector3.UP * 0.2 * unit, 1.0, 0.24, Color("a8a8ff"))
		_spatter(when, at + Vector3.UP * 0.1 * unit, 12, 4.0, Color("ffe6a0"))
		_ground(when, 1.6, Ground.SCORCH, at, 0.7, {"color": Color("8a8cff"), "hot": Color.WHITE})
	_strike(t, sky, _to, 0.8, 13)
	_strike(t + 0.11, sky + _jitter(0.8), _to, 0.6, 10)
	_strike(t + 0.24, sky + _jitter(0.8), _to, 0.3, 8)
	_strike(t + 0.4, sky + _jitter(0.8), _to, 0.2, 6)
	for index in 5:
		var at := _to + _spoke(index, 5, _reach * 0.8)
		_strike(t + 0.05 + index * 0.06, sky + _jitter(1.0), Vector3(at.x, _height(at), at.z), 0.13, 3)
	_ground_arcs(t, _to, _reach * 1.25 / unit, 12)
	_ground_arcs(t + 0.2, _to, _reach / unit, 9)
	_flare(t, _to + Vector3.UP * 0.4 * unit, 3.2, 0.34, Color("a8a8ff"))
	_spatter(t, _to + Vector3.UP * 0.2 * unit, 90, 9.0, Color("ffe6a0"))
	_orb(t, 0.4, Orb.BUBBLE, _to + Vector3.UP * 0.3 * unit, _reach * 1.2 / unit, {"color": Color("7a7cff"), "hot": Color.WHITE}, _swell(0.15))
	_ground(t, 0.5, Ground.SHOCK, _to, _reach * 1.7, {"color": Color("7a7cff"), "hot": Color.WHITE, "strength": 1.3})
	_ground(t, 1.3, Ground.CRACKS, _to, _reach * 1.25, {"color": Color("5a5cff"), "hot": Color("f4f2ff"), "seed": _rng.randf(), "strength": 1.3})
	_ground(t, 2.4, Ground.SCORCH, _to, _reach, {"color": Color("8a8cff"), "hot": Color.WHITE})
	_smoke(t + 0.2, _to, 12, _reach * 0.6 / unit, Color("4a4850"), 0.4, 1.4)
	_light_hold = 1.0

func _stone() -> void:
	_land_time = 0.62
	var t := _land_time
	var top := _to + Vector3.UP * 4.3 * unit
	_ground(0.0, 0.9, Ground.CRACKS, _to, 1.1, {"color": Color("d8601a"), "hot": Color("ffc87a"), "strength": 0.8, "plates": 1.0})
	# Stones are torn up and close into a boulder that comes down on the target.
	_rubble(0.0, 0.44, 22, func(i: int) -> Dictionary:
		var at := _to + _around(0.7, 1.7)
		at.y = _height(at)
		var delay := _rng.randf_range(0.0, 0.14)
		var life := 0.42 - delay
		return {"at": at, "v": (top + _jitter(0.35) - at) / life / unit, "size": _rng.randf_range(0.07, 0.22), "life": life * 1.3, "delay": delay, "spin": _rng.randf_range(4, 10)}, 1.6)
	_mist(0.05, _to, 5, 0.9, 0.55, Color("c4a884"))
	var fall := t - 0.44
	_boulder(0.24, t - 0.24, top, 0.92, func(node: Node3D, k: float) -> void:
		var age := k * (t - 0.24)
		var drop := clampf((age - 0.2) / fall, 0.0, 1.0)
		node.position = top.lerp(_to + Vector3.UP * 0.7 * unit, drop * drop)
		node.scale = Vector3.ONE * 0.92 * unit * smoothstep(0.0, 0.16, age))
	_sprites(0.42, fall + 0.3, Sprite.SPARK, 24, func(i: int) -> Dictionary:
		return {"at": top + _jitter(0.7) - Vector3.UP * _rng.randf_range(0, 2.0) * unit, "v": Vector3.DOWN * 13.0, "size": 0.02, "life": 0.22, "delay": _rng.randf_range(0.0, fall), "stretch": 5.0, "color": Color("ffb468"), "bright": 0.7})
	_crash(t, _to, 1.0)
	_ground(t, 2.6, Ground.CRACKS, _to, 2.5, {"color": Color("d8601a"), "hot": Color("ffc87a"), "seed": _rng.randf(), "strength": 0.9, "plates": 1.0})
	var list: Array[Dictionary] = []
	for index in 9:
		var foot := _to + _spoke(index, 9, _rng.randf_range(0.6, 1.0))
		foot.y = _height(foot)
		var out := (foot - _to).normalized()
		list.append({"at": foot, "way": (Vector3.UP + out * _rng.randf_range(0.5, 1.0)).normalized(), "height": _rng.randf_range(0.5, 1.05) * unit, "radius": _rng.randf_range(0.17, 0.3) * unit, "delay": t + _rng.randf_range(0.0, 0.04)})
	_slabs(list, 0.85)
	_light_hold = 0.7

func _stone_area() -> void:
	_land_time = AREA_STRIKE
	var t := _land_time
	_rim_sparks()
	_ground(0.15, 3.0, Ground.CRACKS, _to, _reach * 1.35, {"color": Color("d8601a"), "hot": Color("ffc87a"), "strength": 0.9, "plates": 1.0})
	_rubble(0.1, 0.9, 40, func(i: int) -> Dictionary:
		var at := _to + _around(0.2, _reach * 0.95 / unit)
		at.y = _height(at)
		return {"at": at, "v": Vector3(0, _rng.randf_range(0.8, 2.4), 0), "size": _rng.randf_range(0.03, 0.12), "life": 0.8, "delay": _rng.randf_range(0.0, 0.2), "gravity": 0.5, "spin": _rng.randf_range(1, 5)}, 1.2)
	# Slabs heave up from the middle outward, leaning away from it.
	var list: Array[Dictionary] = []
	for index in 6:
		var foot := _to + _spoke(index, 6, _reach * 0.2)
		foot.y = _height(foot)
		list.append({"at": foot, "way": (Vector3.UP * 2.4 + (foot - _to).normalized() * _rng.randf_range(0.2, 0.9)).normalized(), "height": _rng.randf_range(1.9, 3.0) * unit, "radius": _rng.randf_range(0.4, 0.6) * unit, "delay": t + _rng.randf_range(0.0, 0.04)})
	for ring in 2:
		var count := 10 + ring * 7
		for index in count:
			var foot := _to + _spoke(index, count, _reach * (0.52 + 0.4 * ring))
			foot.y = _height(foot)
			list.append({"at": foot, "way": (Vector3.UP * 1.5 + (foot - _to).normalized() * _rng.randf_range(0.5, 1.2) + _jitter(0.2)).normalized(), "height": (_rng.randf_range(1.0, 1.9) - ring * 0.4) * unit, "radius": _rng.randf_range(0.24, 0.42) * unit, "delay": t + 0.07 + ring * 0.08 + _rng.randf_range(0.0, 0.05)})
	_slabs(list, 1.0)
	_crash(t, _to, 1.7)
	for index in 7:
		var at := _to + _spoke(index, 7, _reach * 0.8)
		at.y = _height(at)
		_mist(t + 0.1 + index * 0.015, at, 3, 0.5, 1.0, Color("c4a884"))
	_ground(t, 0.6, Ground.SHOCK, _to, _reach * 1.6, {"color": Color("c89a62"), "hot": Color("ffe6c0")})
	_light_hold = 1.0

func _water() -> void:
	var hit := _throw()
	var t := _land_time
	_orb(0.0, t, Orb.WATER, _from, 0.34, {"color": Color("3c9cf0"), "hot": Color("e6f8ff"), "bend": 0.07}, _fly(_from, hit))
	_halo(0.0, t, _from, hit, 0.75, Color("3a8cf0"))
	# Two threads of water wind about its path.
	var lines: Array[Dictionary] = []
	for thread in 3: lines.append({"points": _helix(_from, hit, 0.3, 2.2, TAU * thread / 3.0), "width": 0.075 * unit, "delay": 0.0, "taper": 0.8})
	_ribbon(0.0, t + 0.22, Ribbon.THREAD, lines, {"color": Color("4aa4ff"), "hot": Color("e0f5ff"), "draw_time": t + 0.16, "tail": 0.45})
	var way := hit - _from
	_drops(0.0, t + 0.6, 44, func(i: int) -> Dictionary:
		var k := (i + 0.5) / 44.0
		return {"at": _from + way * k + _jitter(0.16), "v": way / t * 0.25 + _jitter(0.9), "size": _rng.randf_range(0.02, 0.055), "life": _rng.randf_range(0.3, 0.55), "delay": t * k, "gravity": 8.0})
	_splash(t, _to, 2.25, 0.95)
	for index in 3:
		var side := _to + _spoke(index, 3, 0.7)
		_splash(t + 0.04 + index * 0.03, Vector3(side.x, _height(side), side.z), _rng.randf_range(1.2, 1.6), 0.8)
	_gush(t, _to + Vector3.UP * 0.3 * unit, 70, 5.4)
	_flare(t, hit, 1.6, 0.22, Color("8fd0ff"), false)
	_mist(t + 0.04, _to, 8, 0.8, 0.9, Color("bfe0ff"), 0.6)
	_orb(t, 0.32, Orb.BUBBLE, hit, 1.6, {"color": Color("5cb0ff"), "hot": Color.WHITE}, _swell(0.2))
	_ground(t, 2.2, Ground.RIPPLE, _to, 2.4, {"color": Color("2f7fd0"), "hot": Color("d8f2ff"), "seed": _rng.randf()})
	_light_hold = 0.7

func _water_area() -> void:
	_land_time = AREA_STRIKE
	var t := _land_time
	_rim_sparks()
	# A whirlpool draws in, then the geysers break out of it.
	_ground(0.05, 2.1, Ground.WHIRL, _to, _reach * 1.2, {"color": Color("2f86e0"), "hot": Color("e0f6ff")})
	_swirl(0.05, t + 0.3, _to, _reach * 1.05, 60, Color("9cd4ff"))
	_beam(t - 0.02, 1.15, Beam.WATER, _to, 0.72, 4.6, {"color": Color("3f97ea"), "hot": Color("eafaff"), "flare": 0.9})
	_beam(t, 1.05, Beam.WATER, _to, 0.45, 5.2, {"color": Color("58aef5"), "hot": Color("ffffff"), "flare": 0.5, "seed": 0.4})
	_splash(t, _to, 3.3, 1.1)
	for index in 7:
		var at := _to + _spoke(index, 7, _reach * 0.75)
		at.y = _height(at)
		var when := t + 0.06 + index * 0.035
		_beam(when, 0.85, Beam.WATER, at, 0.3, _rng.randf_range(1.9, 2.7), {"color": Color("3f97ea"), "hot": Color("eafaff"), "flare": 0.9, "seed": _rng.randf()})
		_splash(when, at, 1.5, 0.85)
	_gush(t, _to + Vector3.UP * 1.0 * unit, 150, 7.0, _reach * 0.25 / unit)
	_mist(t + 0.05, _to, 24, _reach / unit, 1.3, Color("bfe0ff"), 0.6)
	_flare(t, _to + Vector3.UP * 0.8 * unit, 2.8, 0.26, Color("8fd0ff"), false)
	_orb(t, 0.42, Orb.BUBBLE, _to + Vector3.UP * 0.2 * unit, _reach * 1.25 / unit, {"color": Color("5cb0ff"), "hot": Color.WHITE}, _swell(0.2))
	_ground(t + 0.1, 2.4, Ground.RIPPLE, _to, _reach * 1.5, {"color": Color("2f7fd0"), "hot": Color("d8f2ff"), "seed": _rng.randf()})
	_light_hold = 1.0

func _wind() -> void:
	var hit := _throw()
	var t := _land_time
	# Three blades of air cross on the target, one close behind the other.
	for index in 3: _blade(0.05 * index, t - 0.02, _from, hit, 1.0 + 0.14 * index, [0.5, -0.65, 0.05][index])
	var lines: Array[Dictionary] = []
	for thread in 3: lines.append({"points": _helix(_from, hit, 0.42, 1.8, TAU * thread / 3.0), "width": 0.045 * unit, "delay": thread * 0.02, "taper": 0.9})
	_ribbon(0.0, t + 0.25, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": t + 0.18, "tail": 0.5, "strength": 0.8})
	# They cut as they meet, and the air closes behind them in a whirl.
	_slashes(t, hit, 6, 1.3)
	_beam(t, 0.95, Beam.WIND, _to, 1.05, 2.9, {"color": Color("7fd8c4"), "hot": _look.hot, "falling": 0.0, "open_time": 0.14, "seed": _rng.randf()})
	_beam(t + 0.03, 0.8, Beam.WIND, _to, 0.65, 2.4, {"color": Color("a8f0e0"), "hot": Color.WHITE, "falling": 0.0, "open_time": 0.12, "seed": _rng.randf()})
	_whirl_threads(t, 0.75, _to, 0.95, 2.4, 6)
	_mist(t, _to, 9, 1.0, 0.85, Color("d8cfae"), 0.5)
	_leaves(t, _to, 34, 0.9, 0.95)
	_flare(t, hit, 1.5, 0.2, _look.glow, false)
	_orb(t, 0.34, Orb.BUBBLE, hit, 1.8, {"color": _look.glow, "hot": Color.WHITE}, _swell(0.2))
	_ground(t, 0.5, Ground.SHOCK, _to, 2.6, {"color": Color("9fe8d8"), "hot": Color.WHITE})
	_light_hold = 0.6

func _wind_area() -> void:
	_land_time = AREA_STRIKE
	var t := _land_time
	_rim_sparks()
	# Dust and leaves are drawn round, then the whirlwind stands up out of the circle and throws its blades.
	_swirl(0.05, t + 0.7, _to, _reach * 1.05, 110, Color("d8fff4"))
	_leaves(0.1, _to, 40, _reach * 0.8 / unit, 0.9)
	_beam(t - 0.05, 1.55, Beam.WIND, _to, _reach * 0.62 / unit, 6.4, {"color": Color("7fd8c4"), "hot": _look.hot, "falling": 0.0, "open_time": 0.2, "seed": 0.1})
	_beam(t - 0.05, 1.45, Beam.WIND, _to, _reach * 0.42 / unit, 5.8, {"color": Color("a8f0e0"), "hot": Color.WHITE, "falling": 0.0, "open_time": 0.16, "seed": 0.6})
	_beam(t, 1.3, Beam.WIND, _to, _reach * 0.95 / unit, 2.6, {"color": Color("c4bfa0"), "hot": Color("efe8cf"), "falling": 0.0, "open_time": 0.2, "seed": 0.35})
	_whirl_threads(t, 1.15, _to, _reach * 0.6 / unit, 5.6, 12)
	for index in 9:
		var out := _spoke(index, 9, 1.0).normalized()
		var from := _to + out * _reach * 0.25 + Vector3.UP * _rng.randf_range(0.4, 1.7) * unit
		_blade(t + index * 0.055, 0.34, from, from + out * _reach * 1.05, 1.3, _rng.randf_range(-0.7, 0.7))
	_slashes(t, _to + Vector3.UP * 0.9 * unit, 12, _reach * 0.7 / unit)
	_leaves(t, _to, 90, _reach * 0.75 / unit, 1.4)
	_mist(t, _to, 22, _reach / unit, 1.35, Color("d8cfae"), 0.55)
	_flare(t, _to + Vector3.UP * unit, 2.6, 0.24, _look.glow, false)
	_ground(t, 0.6, Ground.SHOCK, _to, _reach * 1.7, {"color": Color("9fe8d8"), "hot": Color.WHITE, "strength": 1.2})
	_ground(t + 0.18, 0.6, Ground.SHOCK, _to, _reach * 1.4, {"color": Color("9fe8d8"), "hot": Color.WHITE})
	_light_hold = 1.1

func _holy() -> void:
	_land_time = 0.55
	var t := _land_time
	var gold := Color("ffc653")
	# Threads of light wind down onto the target, then the sky opens over it.
	var lines: Array[Dictionary] = []
	for thread in 5:
		var angle := TAU * thread / 5.0
		var high := _to + Vector3(cos(angle) * 1.7, 5.4, sin(angle) * 1.7) * unit
		lines.append({"points": _helix(high, _to + Vector3.UP * 0.6 * unit, 0.5, 1.2, angle, true), "width": 0.07 * unit, "delay": thread * 0.02, "taper": 0.6})
	_ribbon(0.0, t + 0.1, Ribbon.THREAD, lines, {"color": gold, "hot": Color("fffbe8"), "draw_time": t, "tail": 0.42, "strength": 1.2})
	_draw_in(0.05, t, _to + Vector3.UP * CHEST * unit, 2.0, 36, Color("ffe08a"))
	_orb(0.1, t - 0.08, Orb.LIGHT, _to + Vector3.UP * CHEST * unit, 0.3, {"color": gold, "hot": Color("fffef4")}, func(node: Node3D, k: float) -> void: node.scale = Vector3.ONE * 0.3 * unit * sin(k * PI * 0.5) * (1.0 - smoothstep(0.86, 1.0, k)))
	_beam(t - 0.06, 1.05, Beam.LIGHT, _to, 0.95, 9.0, {"color": Color("ffc24a"), "hot": Color("fffdf2"), "strength": 1.15, "flare": 0.3})
	_beam(t - 0.06, 0.8, Beam.LIGHT, _to, 0.42, 9.0, {"color": Color("ffe8a8"), "hot": Color.WHITE, "strength": 1.3})
	_flare(t, _to + Vector3.UP * CHEST * unit, 3.2, 0.55, Color("ffe08a"))
	_star(t, _to + Vector3.UP * CHEST * unit, 2.6, 0.6, Color("fff0c0"))
	_orb(t, 0.5, Orb.BUBBLE, _to + Vector3.UP * CHEST * unit, 2.1, {"color": gold, "hot": Color.WHITE, "strength": 1.4}, _swell(0.15))
	_ground(t, 0.6, Ground.SHOCK, _to, 3.0, {"color": Color("ffcf62"), "hot": Color("fffbe8"), "strength": 1.2})
	_ground(t, 1.5, Ground.POOL, _to, 2.6, {"color": gold, "hot": Color("fffbe8"), "strength": 1.1})
	_spatter(t, _to + Vector3.UP * CHEST * unit, 40, 6.0, Color("ffe6a0"), 2.0)
	_motes(t, _to, 46, 1.2, 1.3, Color("ffe08a"))
	_light_hold = 1.1

func _holy_area() -> void:
	_land_time = AREA_STRIKE + 0.12
	var t := _land_time
	var gold := Color("ffc653")
	_rim_sparks()
	_ground(0.1, 2.0, Ground.POOL, _to, _reach * 1.5, {"color": gold, "hot": Color("fffbe8"), "strength": 0.8})
	_draw_in(0.05, t, _to + Vector3.UP * 1.4 * unit, _reach * 1.2, 60, Color("ffe08a"))
	# Spears of light fall round the circle one after another; the last is the heaven's whole weight.
	for index in 8:
		var at := _to + _spoke(index * 3, 8, _reach * 0.78)
		at.y = _height(at)
		var when := 0.16 + index * 0.06
		_beam(when, 0.75, Beam.LIGHT, at, 0.27, 8.0, {"color": gold, "hot": Color("fffdf2"), "strength": 1.1, "open_time": 0.07, "flare": 0.6})
		_flare(when + 0.05, at + Vector3.UP * 0.15 * unit, 1.1, 0.3, Color("ffe08a"))
		_ground(when + 0.05, 0.5, Ground.SHOCK, at, 1.1, {"color": Color("ffcf62"), "hot": Color("fffbe8")})
		_spatter(when + 0.05, at + Vector3.UP * 0.1 * unit, 9, 3.6, Color("ffe6a0"), 3.0)
	_beam(t - 0.06, 1.35, Beam.LIGHT, _to, _reach * 0.82 / unit, 11.0, {"color": Color("ffb840"), "hot": Color("ffe9b0"), "strength": 0.75, "flare": 0.2})
	_beam(t - 0.06, 1.15, Beam.LIGHT, _to, _reach * 0.34 / unit, 11.0, {"color": Color("ffe8a8"), "hot": Color.WHITE, "strength": 1.3, "flare": 0.4})
	_flare(t, _to + Vector3.UP * 1.2 * unit, 5.2, 0.65, Color("ffe08a"))
	_star(t, _to + Vector3.UP * 1.2 * unit, 4.2, 0.75, Color("fff0c0"))
	_orb(t, 0.65, Orb.BUBBLE, _to, _reach * 1.4 / unit, {"color": gold, "hot": Color.WHITE, "strength": 1.5}, _swell(0.1))
	_ground(t, 0.7, Ground.SHOCK, _to, _reach * 1.8, {"color": Color("ffcf62"), "hot": Color("fffbe8"), "strength": 1.4})
	_ground(t + 0.14, 0.7, Ground.SHOCK, _to, _reach * 1.4, {"color": Color("ffcf62"), "hot": Color("fffbe8")})
	_spatter(t, _to + Vector3.UP * unit, 80, 8.5, Color("ffe6a0"), 2.0)
	_motes(t, _to, 110, _reach / unit, 1.7, Color("ffe08a"))
	_light_hold = 1.6

func _dark() -> void:
	var hit := _throw()
	var flight := _land_time
	_land_time += 0.36
	var t := _land_time
	var violet := Color("8a2be8")
	# A seed of darkness flies out, opens on the target, drags the light in and bursts.
	_orb(0.0, flight, Orb.VOID, _from, 0.34, {"color": violet, "hot": Color("ffb0ec"), "bend": 0.05}, _fly(_from, hit))
	var way := hit - _from
	_sprites(0.0, flight + 0.6, Sprite.GAS, 24, func(i: int) -> Dictionary:
		var k := (i + 0.5) / 24.0
		return {"at": _from + way * k + _jitter(0.07), "v": _jitter(0.4), "size": _rng.randf_range(0.3, 0.46), "life": _rng.randf_range(0.35, 0.55), "delay": flight * k, "grow": 1.5, "spin": 2.0, "color": Color(0.05, 0.012, 0.09, 0.8)},
		_shadow_fire({"sheet": Kit.BLAST, "frames": Vector2(3, 40), "soft": 0.2}))
	_orb(flight, t - flight + 0.05, Orb.VOID, hit, 1.0, {"color": violet, "hot": Color("ffb0ec"), "bend": 0.12, "strength": 1.3}, func(node: Node3D, k: float) -> void: node.scale = Vector3.ONE * unit * (1.05 * smoothstep(0.0, 0.45, k) + 0.34) * (1.0 - pow(k, 9.0)))
	_draw_in(flight - 0.05, t, hit, 2.4, 60, Color("c070ff"))
	_ground(flight - 0.05, 1.9, Ground.ABYSS, _to, 2.0, {"color": violet, "hot": Color("ff9ae8")})
	_tendrils(flight, t - flight + 0.65, _to, 8, 1.15, 1.9)
	_shadow_burst(t, hit, 1.75)
	_spatter(t, hit, 44, 6.5, Color("c878ff"), 1.0)
	_ground(t, 0.55, Ground.SHOCK, _to, 2.8, {"color": violet, "hot": Color("f0b8ff"), "strength": 1.2})
	_orb(t, 0.36, Orb.BUBBLE, hit, 2.0, {"color": violet, "hot": Color("f0c8ff"), "strength": 1.2}, _swell(0.2))
	_smoke(t + 0.1, _to + Vector3.UP * 0.4 * unit, 8, 0.8, Color("120818"), 0.6, 1.3)
	_motes(t, _to, 26, 1.1, 1.1, Color("b45cff"))
	_light_hold = 0.8

func _dark_area() -> void:
	_land_time = AREA_STRIKE + 0.2
	var t := _land_time
	var violet := Color("8a2be8")
	var core := _to + Vector3.UP * 2.1 * unit
	_rim_sparks()
	# The ground falls away into the abyss; what lives in it reaches up, and the black sun over it collapses.
	_ground(0.12, 2.5, Ground.ABYSS, _to, _reach * 1.4, {"color": violet, "hot": Color("ff9ae8"), "strength": 1.2})
	_tendrils(0.3, t + 0.5, _to, 14, _reach * 0.85 / unit, 3.0)
	_orb(0.15, t - 0.1, Orb.VOID, core, 1.0, {"color": violet, "hot": Color("ffb0ec"), "bend": 0.16, "strength": 1.4}, func(node: Node3D, k: float) -> void: node.scale = Vector3.ONE * unit * 1.75 * smoothstep(0.0, 0.7, k) * (1.0 - pow(k, 10.0)) + Vector3.ONE * 0.01)
	_draw_in(0.1, t, core, _reach * 1.35, 130, Color("c070ff"))
	_sprites(t, 1.5, Sprite.GAS, 7, func(i: int) -> Dictionary:
		return {"at": _to + _around(0.0, 0.7), "size": _rng.randf_range(2.6, 3.9), "life": 1.05 + i * 0.06, "delay": i * 0.03, "color": Color(0.05, 0.012, 0.09)},
		_shadow_fire({"sheet": Kit.FLAME, "loop_rate": 34.0, "upright": 1.0, "cover": 1.0, "soft": 0.15, "lift": 0.4 * unit}))
	_shadow_burst(t, _to + Vector3.UP * 1.1 * unit, 2.7)
	for index in 7:
		var at := _to + _spoke(index, 7, _reach * 0.75)
		at.y = _height(at)
		_shadow_burst(t + 0.05 + index * 0.03, at + Vector3.UP * 0.4 * unit, _rng.randf_range(0.85, 1.15), false)
	# Thorns of black glass stand up all round.
	var list: Array[Dictionary] = []
	for index in 15:
		var foot := _to + _spoke(index, 15, _reach * _rng.randf_range(0.5, 0.98))
		foot.y = _height(foot)
		list.append({"at": foot, "way": (Vector3.UP * 1.8 + (_to - foot).normalized() * _rng.randf_range(-0.2, 0.9)).normalized(), "height": _rng.randf_range(1.1, 2.3) * unit, "radius": _rng.randf_range(0.12, 0.2) * unit, "delay": t + 0.03 + _rng.randf_range(0.0, 0.1)})
	_crystals(0.0, list, 0.85, {"color": Color("4a1490"), "deep": Color("05010a"), "hot": Color("b070f0"), "clarity": 0.1, "root_light": 0.2})
	_melt(t + 0.85, list, Color("c070ff"))
	_spatter(t, core, 80, 8.5, Color("c878ff"), 1.0)
	_ground(t, 0.65, Ground.SHOCK, _to, _reach * 1.75, {"color": violet, "hot": Color("f0b8ff"), "strength": 1.4})
	_orb(t, 0.5, Orb.BUBBLE, core, _reach * 1.15 / unit, {"color": violet, "hot": Color("f0c8ff"), "strength": 1.3}, _swell(0.15))
	_smoke(t + 0.15, _to + Vector3.UP * 0.6 * unit, 18, _reach * 0.8 / unit, Color("120818"), 0.8, 1.6)
	_light_hold = 1.2

func _cure() -> void:
	_land_time = 0.45
	_heal_on(_to, 1.0)

func _cure_area() -> void:
	_land_time = AREA_STRIKE
	_rim_sparks()
	_heal_on(_to, 1.2)
	_ground(0.1, 2.0, Ground.POOL, _to, _reach * 1.45, {"color": _look.glow, "hot": _look.hot, "strength": 0.8})
	for index in 7:
		var at := _to + _spoke(index, 7, _reach * 0.74)
		at.y = _height(at)
		_beam(0.22 + index * 0.05, 1.35, Beam.LIGHT, at, 0.3, 3.0, {"color": _look.glow, "hot": _look.hot, "strength": 0.75, "falling": 0.0, "open_time": 0.35, "seed": _rng.randf()})
	_motes(0.2, _to, 90, _reach / unit, 1.7, Color("8effa8"))
	_ground(_land_time, 0.8, Ground.SHOCK, _to, _reach * 1.5, {"color": _look.glow, "hot": _look.hot, "strength": 0.8})
	_light_hold = 1.4

## Soft light wells up round the healed one, threads of it winding upward.
func _heal_on(at: Vector3, size: float) -> void:
	var t := _land_time
	_ground(0.1, 1.7, Ground.POOL, at, 2.1 * size, {"color": _look.glow, "hot": _look.hot})
	_beam(0.12, 1.55, Beam.LIGHT, at, 0.85 * size, 4.2, {"color": _look.glow, "hot": _look.hot, "strength": 0.6, "falling": 0.0, "open_time": 0.35})
	var lines: Array[Dictionary] = []
	for thread in 4:
		lines.append({"points": _helix(at + Vector3.UP * 0.05 * unit, at + Vector3.UP * 2.9 * unit, 0.78 * size, 1.6, TAU * thread / 4.0), "width": 0.085 * unit, "delay": thread * 0.09, "taper": 0.5})
	_ribbon(0.1, 1.5, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": 1.05, "tail": 0.38, "strength": 1.1})
	_motes(0.1, at, 52, 0.95 * size, 1.6, Color("8effa8"))
	_sprites(0.2, 1.5, Sprite.GLINT, 18, func(i: int) -> Dictionary:
		return {"at": at + _around(0.2, 0.95 * size) + Vector3.UP * _rng.randf_range(0.2, 1.9) * unit, "v": Vector3.UP * 0.5, "size": _rng.randf_range(0.14, 0.34), "life": _rng.randf_range(0.4, 0.7), "delay": _rng.randf_range(0.0, 0.8), "color": Color("c8ffc8"), "bright": 1.2})
	_flare(t, at + Vector3.UP * CHEST * unit, 1.7 * size, 0.55, _look.glow, false)
	_star(t, at + Vector3.UP * CHEST * unit, 1.3 * size, 0.6, _look.hot)
	_light_hold = maxf(_light_hold, 1.1)


# --- Magic arrows -----------------------------------------------------------------------------------------------

## One arrow straight at its mark, three fanning out and closing in, or seven loosed high to rain down.
func _volley() -> void:
	var count: int = spell.arrows
	var size: float = ARROW_SIZE[count]
	var level := (_to - _from) * Vector3(1, 0, 1)
	var away := maxf(level.length(), 0.5)
	var ahead := level.normalized() if level.length() > 0.01 else Vector3.RIGHT
	var right := ahead.cross(Vector3.UP)
	var flight := 0.68
	if count == 1: flight = clampf(away / (24.0 * unit), 0.16, 0.45)
	elif count == 3: flight = clampf(away / (15.0 * unit), 0.32, 0.6)
	var paths: Array[Dictionary] = []
	for index in count:
		var side := 0.0 if count == 1 else (index - (count - 1) * 0.5) / ((count - 1) * 0.5)
		var foot := _marks[index % _marks.size()] if not _marks.is_empty() else _to
		# Arrows after a mark's first come down round it.
		if index >= maxi(_marks.size(), 1): foot += _around(0.2, 0.55) if not _marks.is_empty() else _around(0.3, _reach * 0.8 / unit)
		foot.y = _height(foot)
		var rise := Vector3.UP * unit
		var hit := foot + rise * (CHEST if count < 7 else _rng.randf_range(0.35, 0.95))
		var a := _from.lerp(hit, 0.35) + rise * 0.12
		var b := _from.lerp(hit, 0.7) + rise * 0.1
		if count == 3:
			a = _from + ahead * away * 0.3 + right * side * 1.7 * unit + rise * (0.25 if side == 0.0 else 0.8)
			b = hit - ahead * away * 0.28 + right * side * 1.5 * unit + rise * 0.35
		elif count == 7:
			a = _from + ahead * away * 0.12 + right * side * 1.5 * unit + rise * (away * 0.25 + 3.0)
			b = hit - ahead * away * 0.1 + right * side * 0.7 * unit + rise * (away * 0.2 + 3.4)
		paths.append({"points": PackedVector3Array([_from, a, b, hit]), "start": 0.0 if count < 7 else 0.045 * ((index * 3) % count), "hit": hit, "foot": foot})
	for path in paths: _land_time = maxf(_land_time, path.start + flight)
	_loose(ahead, count)
	var length := ARROW_LENGTH * size * unit
	for path in paths:
		var node := _part(path.start, flight, Kit.arrow(), Kit.ARROW, _look.get("arrow", {"color": _look.glow, "hot": _look.hot}), func(arrow: Node3D, k: float) -> void:
			var way := (_along(path, minf(k + 0.03, 1.03)) - _along(path, k - 0.01)).normalized()
			var turned := Basis(Quaternion(Vector3.UP, way)) if way.y > -0.999 else Basis(Vector3.RIGHT, PI)
			arrow.transform = Transform3D(turned.scaled(Vector3.ONE * length), _along(path, k) - way * length))
		node.extra_cull_margin = unit
	_wake(paths, flight, size)
	for path in paths: _arrow_hit(path.start + flight, path.hit, path.foot, size)
	_light_hold = 0.5

func _along(path: Dictionary, k: float) -> Vector3:
	var p: PackedVector3Array = path.points
	return p[0].bezier_interpolate(p[1], p[2], p[3], k)

## The bow's own burst: circles standing in the line of fire that the arrows break through.
func _loose(ahead: Vector3, count: int) -> void:
	_flare(0.0, _from, 0.8, 0.2, _look.light, count > 1)
	_spatter(0.0, _from, 10 + count * 2, 3.0, _look.light)
	var way := ahead if count < 7 else (ahead + Vector3.UP * 0.9).normalized()
	var side := Vector3.UP.cross(way).normalized()
	for ring in (1 if count == 1 else 2):
		var node := _part(0.04 * ring, 0.5, Kit.drape(Vector3.ZERO, (0.62 + 0.16 * mini(count, 4)) * (1.0 - 0.35 * ring) * unit, Callable()), Kit.GROUND,
			{"kind": Ground.SIGIL, "color": _look.glow, "hot": _look.hot, "lift": 0.0, "quick": 3.5})
		node.transform = Transform3D(Basis(side, way, side.cross(way)), _from + way * (0.35 + 0.4 * ring) * unit)

## Light drawn out behind every arrow, and what its element sheds on the way.
func _wake(paths: Array[Dictionary], flight: float, size: float) -> void:
	const TAIL := 0.55
	var lines: Array[Dictionary] = []
	for path in paths:
		var points := PackedVector3Array()
		for step in 25: points.append(_along(path, step / 24.0))
		lines.append({"points": points, "width": 0.13 * size * unit, "delay": path.start, "taper": 1.0})
	_ribbon(0.0, _land_time + 0.35, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot if spell.element != "dark" else Color("b060ff"), "draw_time": flight * (1.0 + TAIL), "tail": TAIL, "strength": 0.95})
	var count := paths.size()
	var each := 26 if count == 1 else 18 if count == 3 else 13
	var total := each * count
	# Something left hanging at a point of the way, from the moment the arrow passed it.
	var shed := func(i: int, spread: float, more: Dictionary) -> Dictionary:
		var path: Dictionary = paths[i % count]
		var k := minf((i / count + _rng.randf()) / each, 1.0)
		var one := {"at": _along(path, k) + _jitter(spread), "delay": path.start + flight * k, "v": _jitter(0.5) / unit}
		one.merge(more, true)
		return one
	match spell.element:
		"fire":
			if Kit.illustrated: _wisps(0.0, _land_time + 0.5, total, func(i: int) -> Dictionary: return shed.call(i, 0.04, {"size": _rng.randf_range(0.26, 0.42) * size, "life": _rng.randf_range(0.25, 0.42), "gravity": -1.2}))
			else:
				_sprites(0.0, _land_time + 0.5, Sprite.GAS, total, func(i: int) -> Dictionary: return shed.call(i, 0.04, {"size": _rng.randf_range(0.26, 0.42) * size, "life": _rng.randf_range(0.22, 0.4), "gravity": -1.5, "grow": 1.7, "spin": 1.5, "color": Color(0.26, 0.2, 0.17)}),
					{"sheet": Kit.BLAST, "frames": Vector2(9, 44), "heat": 5.0, "cover": 0.4, "soft": 0.1})
			_shed_sparks(shed, total, Color("ff8a30"))
		"ice":
			_sprites(0.0, _land_time + 0.6, Sprite.GLINT, total, func(i: int) -> Dictionary: return shed.call(i, 0.12, {"size": _rng.randf_range(0.08, 0.2), "life": _rng.randf_range(0.25, 0.55), "gravity": 1.0, "color": Color("a8e0ff"), "bright": 1.4}))
			_shed_gas(shed, total / 2, Color("dff2ff"), 0.45, size)
		"thunder":
			var strokes := []
			for path in paths:
				for piece in 3: strokes.append(_stroke(_along(path, piece / 3.0), _along(path, (piece + 1) / 3.0), 0.09 * size, path.start + flight * (piece + 0.7) / 3.0, 1, 30))
			_bolts(0.0, _land_time + 0.3, strokes, 1.0, 0.03)
			_shed_sparks(shed, total, Color("ffe6a0"))
		"earth":
			_rubble(0.0, _land_time + 0.8, total, func(i: int) -> Dictionary: return shed.call(i, 0.08, {"size": _rng.randf_range(0.02, 0.055) * size, "life": 0.7, "gravity": 9.0, "spin": _rng.randf_range(4, 12)}), 1.6)
			_shed_gas(shed, total / 2, Color("c4a884"), 0.5, size)
		"water":
			_drops(0.0, _land_time + 0.6, total * 2, func(i: int) -> Dictionary: return shed.call(i % total, 0.08, {"size": _rng.randf_range(0.016, 0.045), "life": _rng.randf_range(0.3, 0.55), "gravity": 7.0}))
			_wound(paths, flight, 2, 0.13 * size, Color("e0f5ff"))
		"wind":
			_wound(paths, flight, 3, 0.2 * size, Color.WHITE)
			_sprites(0.0, _land_time + 0.5, Sprite.SPARK, total, func(i: int) -> Dictionary: return shed.call(i, 0.2, {"size": 0.02, "life": 0.3, "stretch": 2.0, "v": _jitter(2.2) / unit, "color": Color("d2fff2")}))
		"light":
			_sprites(0.0, _land_time + 0.8, Sprite.GLOW, total * 2, func(i: int) -> Dictionary: return shed.call(i % total, 0.12, {"size": _rng.randf_range(0.05, 0.11), "life": _rng.randf_range(0.4, 0.8), "gravity": 0.5, "color": Color("ffe08a"), "bright": 1.8}))
			_sprites(0.0, _land_time + 0.5, Sprite.GLINT, total / 2, func(i: int) -> Dictionary: return shed.call(i, 0.1, {"size": _rng.randf_range(0.16, 0.32), "life": 0.4, "color": Color("fff0c0"), "bright": 1.3}))
		"dark":
			_sprites(0.0, _land_time + 0.6, Sprite.GAS, total, func(i: int) -> Dictionary: return shed.call(i, 0.05, {"size": _rng.randf_range(0.28, 0.46) * size, "life": _rng.randf_range(0.3, 0.5), "grow": 1.6, "spin": 2.0, "color": Color(0.05, 0.012, 0.09, 0.9)}),
				_shadow_fire({"sheet": Kit.BLAST, "frames": Vector2(9, 48), "soft": 0.1}))
			_shed_sparks(shed, total, Color("c070ff"))

func _shed_sparks(shed: Callable, count: int, color: Color) -> void:
	_sprites(0.0, _land_time + 0.6, Sprite.SPARK, count, func(i: int) -> Dictionary: return shed.call(i, 0.06, {"v": _jitter(1.6) / unit, "size": 0.022, "life": _rng.randf_range(0.2, 0.5), "gravity": 3.0, "stretch": 1.6, "color": color, "bright": 1.6}))

func _shed_gas(shed: Callable, count: int, color: Color, opacity: float, size: float) -> void:
	_sprites(0.0, _land_time + 0.6, Sprite.GAS, count, func(i: int) -> Dictionary: return shed.call(i, 0.05, {"size": _rng.randf_range(0.16, 0.28) * size, "life": _rng.randf_range(0.35, 0.6), "grow": 1.9, "spin": 1.0, "color": Color(color, opacity)}),
		{"sheet": Kit.PUFF, "frames": Vector2(8, 60), "heat": 0.0, "soft": 0.1})

## Threads wound about every arrow's way.
func _wound(paths: Array[Dictionary], flight: float, threads: int, r: float, hot: Color) -> void:
	var lines: Array[Dictionary] = []
	for path in paths:
		for thread in threads:
			var points := PackedVector3Array()
			for step in 33:
				var k := step / 32.0
				var way := (_along(path, k + 0.02) - _along(path, k - 0.02)).normalized()
				var side := way.cross(Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT).normalized()
				var angle := TAU * (thread / float(threads) + k * 3.0)
				points.append(_along(path, k) + (side * cos(angle) + side.cross(way) * sin(angle)) * r * smoothstep(0.0, 0.15, k) * unit)
			lines.append({"points": points, "width": 0.032 * unit, "delay": path.start, "taper": 1.0})
	_ribbon(0.0, _land_time + 0.35, Ribbon.THREAD, lines, {"color": _look.glow, "hot": hot, "draw_time": flight * 1.5, "tail": 0.5, "strength": 0.9})

## What one arrow does where it strikes: its element's blow, small enough for seven of them.
func _arrow_hit(t: float, hit: Vector3, foot: Vector3, size: float) -> void:
	var lone: bool = spell.arrows == 1
	var few: bool = spell.arrows < 7
	_flare(t, hit, 0.95 * size, 0.2, _look.glow, few)
	_spatter(t, hit, 18 if lone else 9, 4.6 * size, _look.light)
	if few: _ground(t, 0.4, Ground.SHOCK, foot, 1.5 * size, {"color": _look.glow, "hot": _look.hot, "strength": 0.9})
	match spell.element:
		"fire":
			_explode(t, hit, 1.05 * size, false)
			if few: _explode(t + 0.04, hit + _jitter(0.3), 0.75 * size, false)
			_flames(t + 0.05, foot, 3 if lone else 2, 0.05, 0.4, 0.75 * size, 0.7)
			_ground(t, 1.8, Ground.COALS if Kit.illustrated else Ground.SCORCH, foot, 0.95 * size, {"color": Color("ff5a10"), "hot": Color("ffd080")})
		"ice":
			var list: Array[Dictionary] = []
			_cluster(list, foot, 1.85 * size, t, 7 if lone else 5, 1.3)
			_crystals(0.0, list, 0.7)
			_melt(t + 0.7, list)
			_mist(t, foot, 6 if lone else 3, 0.6, 0.7 * size)
			_ground(t, 1.7, Ground.FROST, foot, 1.15 * size, {"color": Color("7cc6f5"), "hot": Color("e8f8ff"), "seed": _rng.randf()})
		"thunder":
			_strike(t, hit + (Vector3.UP * 4.2 + _jitter(0.8)) * size, foot, 0.2 * size, 4)
			_ground_arcs(t, foot, 1.1 * size, 5 if lone else 3)
			_ground(t, 1.3, Ground.SCORCH, foot, 0.8 * size, {"color": Color("8a8cff"), "hot": Color.WHITE})
		"earth":
			var list: Array[Dictionary] = []
			var stones := 6 if lone else 4
			for index in stones:
				var at := foot + _spoke(index, stones, 0.3 * size)
				at.y = _height(at)
				list.append({"at": at, "way": (Vector3.UP * 1.3 + (at - foot).normalized() * _rng.randf_range(0.3, 0.9)).normalized(), "height": _rng.randf_range(0.6, 1.15) * size * unit, "radius": _rng.randf_range(0.13, 0.22) * size * unit, "delay": t + _rng.randf_range(0.0, 0.03)})
			_slabs(list, 0.6)
			_rubble(t, 1.2, 14 if lone else 8, func(_i: int) -> Dictionary:
				var out := _around(1.0, 1.0).normalized()
				return {"at": hit, "v": out * _rng.randf_range(0.8, 2.8) + Vector3.UP * _rng.randf_range(1.5, 4.5), "size": _rng.randf_range(0.03, 0.1) * size, "life": _rng.randf_range(0.8, 1.2), "gravity": 13.0, "spin": _rng.randf_range(4, 14)})
			_mist(t, foot, 7 if lone else 4, 0.7, 0.8 * size, Color("c4a884"), 0.85)
		"water":
			_splash(t, foot, 1.55 * size, 0.8)
			_gush(t, hit, 22 if lone else 12, 3.8 * size)
			_mist(t, foot, 4 if lone else 2, 0.5, 0.6 * size, Color("bfe0ff"), 0.5)
			_ground(t, 1.5, Ground.RIPPLE, foot, 1.4 * size, {"color": Color("2f7fd0"), "hot": Color("d8f2ff"), "seed": _rng.randf()})
		"wind":
			_slashes(t, hit, 5 if lone else 3, 0.95 * size)
			_beam(t, 0.7, Beam.WIND, foot, 0.7 * size, 2.1 * size, {"color": Color("8fe2d0"), "hot": Color.WHITE, "falling": 0.0, "open_time": 0.1, "seed": _rng.randf()})
			_leaves(t, foot, 14 if lone else 7, 0.6 * size, 0.8)
			_mist(t, foot, 4 if lone else 2, 0.6, 0.6 * size, Color("d8cfae"), 0.45)
		"light":
			_beam(t - 0.03, 0.65, Beam.LIGHT, foot, 0.36 * size, 5.5, {"color": Color("ffc24a"), "hot": Color("fffdf2"), "strength": 1.1, "flare": 0.7, "open_time": 0.06})
			_star(t, hit, 1.5 * size, 0.45, Color("fff0c0"))
			_ground(t, 0.9, Ground.POOL, foot, 1.4 * size, {"color": Color("ffc653"), "hot": Color("fffbe8")})
			_motes(t, foot, 16 if lone else 9, 0.6 * size, 0.9, Color("ffe08a"))
		"dark":
			_orb(t, 0.3, Orb.VOID, hit, 0.6 * size, {"color": Color("8a2be8"), "hot": Color("ffb0ec"), "bend": 0.08, "strength": 1.2}, func(node: Node3D, k: float) -> void: node.scale = Vector3.ONE * 0.6 * size * unit * maxf(sin(minf(k * 1.15, 1.0) * PI), 0.01))
			_shadow_burst(t + 0.12, hit, 1.1 * size, false)
			_ground(t, 1.2, Ground.ABYSS, foot, 1.1 * size, {"color": Color("8a2be8"), "hot": Color("ff9ae8")})
			_tendrils(t, 0.7, foot, 4 if lone else 3, 0.55 * size, 1.2 * size)


# --- What spells are made of -------------------------------------------------------------------------------------

## The clear aura of the element welling up from a caster's feet, points of light rising in it.
func _gather(seconds: float) -> void:
	# As large round the caster whatever the spell.
	var size := 1.0 if _area or SpellBook.is_arrow(spell) else 1.0 / SINGLE_SIZE
	var last := seconds + 0.55
	for layer in 2:
		var node := _part(0.0, last, Kit.cylinder(), Kit.AURA, {"color": _look.glow, "hot": _look.hot, "seed": _rng.randf(), "gather": seconds,
			"strength": 1.0 - 0.3 * layer, "cover": 0.8 if spell.element == "dark" else 0.12, "stroke_life": 0.8 + 0.15 * layer})
		node.position = _to
		node.scale = Vector3(1.05 + 0.4 * layer, 2.3 - 0.7 * layer, 1.05 + 0.4 * layer) * size * unit
		node.extra_cull_margin = unit
	_ground(0.0, last, Ground.POOL, _to, 1.5 * size, {"color": _look.glow, "hot": _look.glow, "strength": 0.45})
	_motes(0.0, _to, 24, 0.95 * size, last, _look.light)
	_draw_in(0.0, seconds, _to + Vector3.UP * 1.3 * size * unit, 1.5 * size, 16, _look.light)

## Sets the flight of a projectile from the staff to the target's chest, and the flash it leaves with.
func _throw() -> Vector3:
	var hit := _to + Vector3.UP * CHEST * unit
	_land_time = clampf(_from.distance_to(hit) / (SPEED * unit), FLIGHT.x, FLIGHT.y)
	_flare(0.0, _from, 0.75, 0.2, _look.light)
	_spatter(0.0, _from, 12, 2.6, _look.light)
	return hit

## Sparks running round the edge of where an area spell is about to fall.
func _rim_sparks() -> void:
	_sprites(0.0, 0.9, Sprite.SPARK, 34, func(i: int) -> Dictionary:
		return {"at": _to + _spoke(i, 34, _reach * 1.13), "v": Vector3.UP * _rng.randf_range(1.5, 4.0), "size": 0.022, "life": _rng.randf_range(0.3, 0.6), "delay": 0.34 * i / 34.0, "stretch": 2.6, "color": _look.light, "bright": 1.2})

## A fireball going up: rolling fire turning to smoke, its flash, sparks and pressure.
func _explode(t: float, at: Vector3, size: float, whole := true) -> void:
	if Kit.illustrated:
		_blow_up(t, at, size, whole)
		return
	_sprites(t, 1.15, Sprite.GAS, 1, func(_i: int) -> Dictionary:
		return {"at": at + Vector3.UP * 0.15 * size * unit, "size": size, "life": 1.05, "grow": 1.18, "color": Color(0.3, 0.26, 0.24)},
		{"sheet": Kit.BLAST, "frames": Vector2(4, 48), "heat": 3.4, "lift": 0.6 * size * unit, "soft": 0.5})
	if whole:
		_sprites(t, 1.0, Sprite.GAS, 6, func(i: int) -> Dictionary:
			var out := _spoke(i, 6, 1.0) / (1.0 if _area else unit)
			return {"at": at + out * 0.35 * size * unit, "v": out * size * 1.3 + Vector3.UP * _rng.randf_range(0.1, 0.9), "size": size * _rng.randf_range(0.5, 0.72), "life": _rng.randf_range(0.6, 0.9), "delay": 0.02 + i * 0.012, "drag": 3.0, "grow": 1.3, "spin": _rng.randf_range(-0.5, 0.5), "color": Color(0.3, 0.26, 0.24)},
			{"sheet": Kit.BLAST, "frames": Vector2(3, 48), "heat": 3.2, "soft": 0.5})
		_orb(t, 0.3, Orb.BUBBLE, at, size * 1.35, {"color": Color("ff9a50"), "hot": Color("fff0d0")}, _swell(0.25))
	_flare(t, at, size * 1.3, 0.22, Color("ff9a48"), false)
	_spatter(t, at, int(26 * size), 5.0 * sqrt(size), Color("ff9a3c"))
	if whole: _embers(t, at - Vector3.UP * 0.6 * unit, int(24 * size), size * 0.7, Color("ff8a30"))

## The drawn one: a ball of fire, smaller ones flung out of it, their glow on the air, and thin smoke that follows them up.
func _blow_up(t: float, at: Vector3, size: float, whole: bool) -> void:
	var middle := at + Vector3.UP * maxf(size - 1.7, 0.0) * 0.45 * unit
	_glow(t, middle, size * 2.1, 0.9)
	_wisps(t, 0.95, 1, func(_i: int) -> Dictionary: return {"at": middle, "v": Vector3.UP * 0.5 * size, "size": size * 1.05, "life": 0.8, "drag": 2.0}, 0.5 * size)
	var flung := 6 if whole else 3
	_wisps(t + 0.03, 0.9, flung, func(i: int) -> Dictionary:
		var out := (_spoke(i, flung, 1.0) * Vector3(1, 0, 1)).normalized() + Vector3.UP * _rng.randf_range(0.15, 1.0)
		return {"at": middle + out * 0.2 * size * unit, "v": out * size * _rng.randf_range(1.7, 2.6), "size": size * _rng.randf_range(0.36, 0.56), "life": _rng.randf_range(0.5, 0.8), "delay": _rng.randf_range(0.0, 0.06), "drag": 3.4, "gravity": -0.8}, 0.4 * size)
	if whole:
		_haze(t + 0.35, middle, int(3 * size), 0.35 * size, 1.3)
		_embers(t, at - Vector3.UP * 0.6 * unit, int(16 * size), size * 0.6, Color("ff8a30"))
	_flare(t, at, size, 0.16, Color("ff9a48"), false)
	_spatter(t, at, int(14 * size), 4.5 * sqrt(size), Color("ff9a3c"))

## The light of a fire on the air round it.
func _glow(t: float, at: Vector3, size: float, life: float) -> void:
	_sprites(t, life, Sprite.GLOW, 1, func(_i: int) -> Dictionary: return {"at": at, "size": size, "life": life, "color": Color("c23c08"), "bright": 0.9}, {"soft": 0.8})
	_parts.back().node.material_override.render_priority = 0

## Smoke over a drawn fire: thin and brown, lit from below, with more of the cloud it was simulated as than of the drawing.
func _haze(t: float, at: Vector3, count: int, spread: float, life: float) -> void:
	_smoke(t, at, count, spread, Color("4a3a32"), 0.34, life)
	_parts.back().material.set_shader_parameter("inked", 0.25)

## Drawn flames standing on the ground.
## Sprites of one cloud are not sorted by the engine: those behind the middle, at it and before it are drawn in turn.
func _fire(t: float, life: float, count: int, each: Callable, lift := 0.3) -> void:
	var camera := get_viewport().get_camera_3d()
	var toward := ((camera.global_position - _to) * Vector3(1, 0, 1)).normalized() if camera else Vector3.BACK
	var layers := [[], [], []]
	for index in count:
		var one: Dictionary = each.call(index)
		one.near = (one.at - _to).dot(toward)
		layers[0 if one.near < -0.35 * unit else 1 if one.near < 0.35 * unit else 2].append(one)
	for layer in 3:
		var list: Array = layers[layer]
		if list.is_empty(): continue
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.near < b.near)
		_sprites(t, life, Sprite.FIRE, list.size(), func(i: int) -> Dictionary: return list[i], {"upright": 1.0, "soft": 0.1, "lift": lift * unit, "heat_low": Color("d63208"), "heat_mid": Color("ff8412"), "heat_high": Color("fff6cc")})
		_parts.back().node.material_override.render_priority = 2 + layer

## Drawn balls of fire in the air.
func _wisps(t: float, life: float, count: int, each: Callable, lift := 0.2) -> void:
	_sprites(t, life, Sprite.FIRE, count, each, {"soft": 0.2, "lift": lift * unit,
		"heat_low": Color("d63208"), "heat_mid": Color("ff8412"), "heat_high": Color("fff6cc")})

## Darkness going up the same way, its fire violet over black smoke.
func _shadow_burst(t: float, at: Vector3, size: float, whole := true) -> void:
	_sprites(t, 1.3, Sprite.GAS, 6 if whole else 1, func(i: int) -> Dictionary:
		var out := (_spoke(i, 5, 1.0) / (1.0 if _area else unit)) if i > 0 else Vector3.ZERO
		return {"at": at + out * 0.3 * size * unit, "v": out * size * 1.3, "size": size * (1.0 if i == 0 else _rng.randf_range(0.5, 0.72)), "life": _rng.randf_range(0.9, 1.2), "delay": i * 0.012, "drag": 3.0, "grow": 1.25, "spin": 0.0 if i == 0 else 0.5, "color": Color(0.05, 0.012, 0.09)},
		_shadow_fire({"sheet": Kit.BLAST, "frames": Vector2(4, 48), "lift": 0.5 * size * unit}))
	_flare(t, at, size * 1.3, 0.26, Color("a050ff"), false)

func _shadow_fire(options: Dictionary) -> Dictionary:
	options.merge({"heat": 3.0 if options.sheet == Kit.BLAST else 0.4, "heat_low": Color("3a0a8c"), "heat_mid": Color("a02cf0"), "heat_high": Color("ff9af0")})
	return options

## What small fires give off while they burn down: sparks that ride up on the heat, and a thread of smoke as they go out.
func _afterglow(t: float, life: float, feet: Array[Vector3], size: float) -> void:
	_sprites(t + 0.15, life + 1.4, Sprite.SPARK, feet.size() * 6, func(i: int) -> Dictionary:
		return {"at": feet[i % feet.size()] + _around(0.0, 0.25 * size) + Vector3.UP * 0.15 * unit, "v": Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf_range(0.7, 1.7), _rng.randf_range(-0.35, 0.35)), "size": _rng.randf_range(0.012, 0.026), "life": _rng.randf_range(0.6, 1.2), "delay": _rng.randf_range(0.0, life), "gravity": -0.3, "drag": 0.8, "stretch": 0.35, "color": Color("ff8a30"), "bright": 1.7})
	_sprites(t + life * 0.6, 1.9, Sprite.GAS, feet.size() * 2, func(i: int) -> Dictionary:
		return {"at": feet[i % feet.size()] + Vector3.UP * 0.3 * size * unit, "v": Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf_range(0.5, 0.8), _rng.randf_range(-0.12, 0.12)), "size": size * _rng.randf_range(0.26, 0.36), "life": _rng.randf_range(1.1, 1.5), "delay": (i / feet.size()) * 0.22 + _rng.randf_range(0.0, 0.15), "drag": 0.4, "grow": 2.0, "spin": _rng.randf_range(-0.3, 0.3), "color": Color(Color("5a4c44"), 0.3)},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 63), "heat": 0.0, "soft": 0.5, "inked": 0.2})

## Fire standing on the ground between `inner` and `outer` (m, times unit).
func _flames(t: float, at: Vector3, count: int, inner: float, outer: float, size: float, life: float) -> void:
	if Kit.illustrated:
		# Fewer than the painted ones, set apart round the circle: a tall flame with one or two low ones about its foot.
		count = maxi(roundi(count * 0.4), 2)
		var feet: Array[Vector3] = []
		var fires: Array[Dictionary] = []
		for index in count:
			var foot := at + _spoke(index, count, 1.0).normalized() * _rng.randf_range(maxf(inner, outer * 0.6), outer) * unit
			foot.y = _height(foot)
			feet.append(foot)
			var tall := size * _rng.randf_range(0.6, 1.05)
			var lasts := life * _rng.randf_range(0.8, 1.15)
			fires.append({"at": foot, "size": tall, "life": lasts, "delay": _rng.randf_range(0.0, 0.2)})
			for more in _rng.randi_range(1, 2):
				var by := foot + _around(tall * 0.3, tall * 0.55)
				by.y = _height(by)
				fires.append({"at": by, "size": tall * _rng.randf_range(0.32, 0.5), "life": lasts * _rng.randf_range(0.65, 1.1), "delay": _rng.randf_range(0.05, 0.3)})
			# Out on the circle there is no burnt ground yet for it to stand on.
			if outer > 1.5: _ground(t, life + 1.2, Ground.COALS, foot, tall * 0.8, {"color": Color("ff4e0c"), "hot": Color("ffc46a"), "seed": _rng.randf()})
		_fire(t, life * 1.3 + 0.3, fires.size(), func(i: int) -> Dictionary: return fires[i])
		_afterglow(t, life, feet, size)
		return
	_sprites(t, life + 0.45, Sprite.GAS, count, func(i: int) -> Dictionary:
		var foot := at + _around(inner, outer)
		foot.y = _height(foot)
		return {"at": foot, "size": size * _rng.randf_range(0.65, 1.15), "life": life * _rng.randf_range(0.75, 1.1), "delay": _rng.randf_range(0.0, 0.25), "color": Color(0.3, 0.24, 0.2)},
		{"sheet": Kit.FLAME, "loop_rate": 36.0, "upright": 1.0, "heat": 0.55, "cover": 0.3, "soft": 0.12, "lift": 0.3 * unit})

func _smoke(t: float, at: Vector3, count: int, spread: float, color: Color, opacity: float, life: float) -> void:
	_sprites(t, life + 0.3, Sprite.GAS, count, func(i: int) -> Dictionary:
		return {"at": at + _around(0.0, spread) + Vector3.UP * _rng.randf_range(0.0, 0.5) * unit, "v": Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.6, 1.5), _rng.randf_range(-0.4, 0.4)), "size": _rng.randf_range(0.6, 1.0), "life": life * _rng.randf_range(0.75, 1.0), "delay": _rng.randf_range(0.0, 0.25), "drag": 1.0, "grow": 1.8, "spin": _rng.randf_range(-0.4, 0.4), "color": Color(color, opacity)},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 63), "heat": 0.0, "soft": 0.7})

## Cold fog or dust rolling out over the ground.
func _mist(t: float, at: Vector3, count: int, spread: float, size: float, color := Color("e4f3ff"), opacity := 0.8) -> void:
	_sprites(t, 1.7, Sprite.GAS, count, func(i: int) -> Dictionary:
		var out := _spoke(i, count, 1.0) / (1.0 if _area else unit)
		return {"at": at + out * spread * 0.4 * unit + Vector3.UP * 0.18 * size * unit, "v": out * spread * _rng.randf_range(1.2, 2.6) + Vector3.UP * _rng.randf_range(0.1, 0.5), "size": size * _rng.randf_range(0.6, 0.95), "life": _rng.randf_range(0.9, 1.6), "drag": 2.8, "grow": 1.9, "spin": _rng.randf_range(-0.5, 0.5), "color": Color(color, opacity)},
		{"sheet": Kit.PUFF, "frames": Vector2(8, 63), "heat": 0.0, "soft": 0.8})

## A dark lid of cloud that a storm gathers under.
func _cloud(t: float, life: float, at: Vector3, count: int, spread: float) -> void:
	_sprites(t, life, Sprite.GAS, count, func(i: int) -> Dictionary:
		var out := _around(0.0, spread)
		return {"at": at + out, "v": Vector3(-out.z, 0, out.x) * 0.6 / unit, "size": _rng.randf_range(1.0, 1.7), "life": life * _rng.randf_range(0.85, 1.0), "grow": 1.35, "spin": 0.4, "color": Color(0.14, 0.14, 0.2, 0.75)},
		{"sheet": Kit.PUFF, "frames": Vector2(14, 60), "heat": 0.0, "soft": 0.0})

## A flash of light and the needles it throws.
func _flare(t: float, at: Vector3, size: float, life: float, color: Color, rays := true) -> void:
	_sprites(t, life, Sprite.GLOW, 2, func(i: int) -> Dictionary: return {"at": at, "size": size * (1.0 if i == 0 else 0.5), "life": life * (1.0 if i == 0 else 0.6), "color": color, "bright": 1.15}, {"soft": 0.0, "lift": size * 0.9 * unit})
	if rays: _sprites(t, life * 1.25, Sprite.RAYS, 2, func(i: int) -> Dictionary: return {"at": at, "size": size * (1.1 - 0.35 * i), "life": minf(life, 0.32), "color": color, "bright": 1.0, "grow": 1.3}, {"soft": 0.0, "lift": size * 1.2 * unit})

## The long four-pointed gleam of light and healing.
func _star(t: float, at: Vector3, size: float, life: float, color: Color) -> void:
	_sprites(t, life, Sprite.GLINT, 1, func(_i: int) -> Dictionary: return {"at": at, "size": size, "life": life, "color": color, "bright": 1.5, "grow": 1.2}, {"inked": 0.0, "soft": 0.0, "lift": size * 0.5 * unit})

func _halo(t: float, life: float, from: Vector3, to: Vector3, size: float, color: Color) -> void:
	# Its light would fade over its life: several, one taking over from another.
	_sprites(t, life, Sprite.GLOW, 7, func(i: int) -> Dictionary:
		var k := i / 7.0
		return {"at": from.lerp(to, k), "v": (to - from) / life / unit, "size": size, "life": life * 0.34, "delay": life * k, "color": color, "bright": 1.1}, {"lift": 0.2 * unit})

## Sparks bursting out of a point, falling back and skidding over the ground.
func _spatter(t: float, at: Vector3, count: int, speed: float, color: Color, gravity := 9.0) -> void:
	_sprites(t, 1.0, Sprite.SPARK, count, func(_i: int) -> Dictionary:
		var out := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9 + 0.1, _rng.randfn()).normalized()
		return {"at": at, "v": out * speed * _rng.randf_range(0.35, 1.25), "size": _rng.randf_range(0.018, 0.042), "life": _rng.randf_range(0.3, 0.85), "gravity": gravity, "drag": 2.2, "stretch": 2.4, "color": color, "bright": 1.6}, {"floor_y": _to.y + 0.03, "soft": 0.0})

func _embers(t: float, at: Vector3, count: int, spread: float, color: Color) -> void:
	_sprites(t, 1.9, Sprite.SPARK, count, func(_i: int) -> Dictionary:
		return {"at": at + _around(0.0, spread) + Vector3.UP * _rng.randf_range(0.0, 0.8) * unit, "v": Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(1.4, 3.8), _rng.randf_range(-0.9, 0.9)), "size": _rng.randf_range(0.02, 0.042), "life": _rng.randf_range(0.6, 1.5), "delay": _rng.randf_range(0.0, 0.35), "gravity": -0.4, "drag": 1.1, "stretch": 0.5, "color": color, "bright": 1.7})

## Points of light drifting up.
func _motes(t: float, at: Vector3, count: int, spread: float, life: float, color: Color) -> void:
	_sprites(t, life, Sprite.GLOW, count, func(_i: int) -> Dictionary:
		var own := life * _rng.randf_range(0.4, 0.75)
		return {"at": at + _around(0.1, spread) + Vector3.UP * _rng.randf_range(0.0, 1.2) * unit, "v": Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(0.5, 1.6), _rng.randf_range(-0.3, 0.3)), "size": _rng.randf_range(0.05, 0.13), "life": own, "delay": _rng.randf_range(0.0, life - own), "color": color, "bright": 1.9})

## Light streaming into a point from all round.
func _draw_in(t: float, until: float, at: Vector3, spread: float, count: int, color: Color) -> void:
	var span := maxf(until - t, 0.1)
	_sprites(t, span, Sprite.SPARK, count, func(_i: int) -> Dictionary:
		var out := Vector3(_rng.randfn(), _rng.randfn() * 0.6 + 0.2, _rng.randfn()).normalized() * spread * _rng.randf_range(0.6, 1.1) * (1.0 if _area else unit)
		var delay := span * _rng.randf_range(0.0, 0.62)
		var own := minf(span - delay, _rng.randf_range(0.22, 0.4))
		return {"at": at + out, "v": -out / own / unit * 0.94, "size": _rng.randf_range(0.02, 0.04), "life": own, "delay": delay, "stretch": 1.5, "color": color, "bright": 1.5})

## Flakes or spray swept round the circle in short arcs, closing in.
func _swirl(t: float, life: float, at: Vector3, r: float, count: int, color: Color) -> void:
	_sprites(t, life, Sprite.SPARK, count, func(i: int) -> Dictionary:
		var out := _spoke(i, count, _rng.randf_range(0.35, 1.05) * r)
		var round_way := Vector3(-out.z, 0, out.x).normalized()
		return {"at": at + out + Vector3.UP * _rng.randf_range(0.05, 1.3) * unit, "v": (round_way * 5.5 - out.normalized() * 1.8 + Vector3.UP * 0.6), "size": _rng.randf_range(0.018, 0.034), "life": _rng.randf_range(0.2, 0.36), "delay": _rng.randf_range(0.0, life - 0.36), "stretch": 1.1, "color": color, "bright": 1.0})

func _splash(t: float, at: Vector3, size: float, life: float) -> void:
	_sprites(t, life, Sprite.SPLASH, 1, func(_i: int) -> Dictionary: return {"at": at, "size": size, "life": life, "color": Color("6cb8f4")},
		{"sheet": Kit.SPLASH, "cells": Vector2(8, 6), "frames": Vector2(5, 47), "upright": 1.0, "soft": 0.15, "lift": 0.6 * unit})

func _gush(t: float, at: Vector3, count: int, speed: float, spread := 0.2) -> void:
	_drops(t, 1.2, count, func(_i: int) -> Dictionary:
		var out := Vector3(_rng.randfn() * 0.5, absf(_rng.randfn()) * 0.6 + 0.7, _rng.randfn() * 0.5).normalized()
		return {"at": at + _around(0.0, spread), "v": out * speed * _rng.randf_range(0.5, 1.15), "size": _rng.randf_range(0.02, 0.07), "life": _rng.randf_range(0.6, 1.1), "gravity": 10.0})

func _drops(t: float, life: float, count: int, each: Callable) -> void:
	_sprites(t, life, Sprite.DROP, count, func(i: int) -> Dictionary:
		var drop: Dictionary = each.call(i)
		drop.merge({"stretch": 0.32, "color": Color("9ad4ff"), "bright": 1.1})
		return drop, {"floor_y": _to.y + 0.02, "soft": 0.0})

## A crescent of air flying from `from` to `to`, `lean` (radians) out of level.
func _blade(t: float, life: float, from: Vector3, to: Vector3, size: float, lean: float) -> void:
	var way := (to - from).normalized()
	var right := (Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT).cross(way).normalized()
	var turned := Basis(way, lean) * Basis(right, way.cross(right), way)
	_part(t, life, Kit.blade(), Kit.BLADE, {"color": _look.glow, "hot": _look.hot, "seed": _rng.randf(), "strength": 1.2}, func(node: Node3D, k: float) -> void:
		var wide := size * unit * (0.55 + 0.45 * smoothstep(0.0, 0.5, k))
		node.transform = Transform3D(turned.scaled(Vector3.ONE * wide), from.lerp(to, k) - way * wide * 0.8))

## Cuts flashing through a point in all directions.
func _slashes(t: float, at: Vector3, count: int, size: float) -> void:
	for index in count:
		var way := Vector3(_rng.randfn(), _rng.randf_range(-0.5, 0.5), _rng.randfn()).normalized() * size * unit
		_blade(t + index * 0.028, 0.2, at - way * 0.55 + _jitter(0.15 * size), at + way * 0.75, size * _rng.randf_range(0.5, 0.8), _rng.randf_range(-1.3, 1.3))

## Threads of air wound up a whirlwind's funnel.
func _whirl_threads(t: float, life: float, at: Vector3, r: float, tall: float, count: int) -> void:
	var lines: Array[Dictionary] = []
	for thread in count:
		var phase := _rng.randf() * TAU
		var base := _rng.randf_range(0.0, 0.35)
		var points := PackedVector3Array()
		for step in 41:
			var k := step / 40.0
			var up := minf(base + 0.65 * k, 1.0)
			var wide := r * lerpf(0.32, 1.05, up) * unit
			var angle := phase - TAU * 1.6 * k
			points.append(at + Vector3(cos(angle) * wide, up * tall * unit, sin(angle) * wide))
		lines.append({"points": points, "width": _rng.randf_range(0.03, 0.07) * unit, "delay": _rng.randf_range(0.0, life * 0.45), "taper": 0.7})
	_ribbon(t, life, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": life * 0.55, "tail": 0.45, "strength": 0.85})

## Torn leaves carried round and up.
func _leaves(t: float, at: Vector3, count: int, r: float, life: float) -> void:
	const GREENS := [Color("6f9a3c"), Color("93b552"), Color("b9a24a"), Color("557f35")]
	_sprites(t, life, Sprite.LEAF, count, func(_i: int) -> Dictionary:
		var out := _around(r * 0.3, r)
		var own := life * _rng.randf_range(0.5, 0.95)
		return {"at": at + out + Vector3.UP * _rng.randf_range(0.1, 0.8) * unit, "v": Vector3(-out.z, 0, out.x).normalized() * _rng.randf_range(1.5, 4.5) + Vector3.UP * _rng.randf_range(1.0, 4.5), "size": _rng.randf_range(0.035, 0.075), "life": own, "delay": _rng.randf_range(0.0, life - own), "gravity": 2.5, "drag": 1.4, "spin": _rng.randf_range(-11, 11), "color": GREENS[_rng.randi() % 4]}, {"soft": 0.05})

## A tall crystal and smaller ones leaning away round its foot. `size` is its height.
func _cluster(list: Array[Dictionary], foot: Vector3, size: float, delay: float, around: int, girth := 1.0, lean := Vector3.ZERO) -> void:
	list.append({"at": foot, "way": (Vector3.UP + lean + _jitter(0.07) / unit).normalized(), "height": size * unit, "radius": size * 0.135 * girth * unit, "delay": delay})
	for index in around:
		var angle := TAU * (index + _rng.randf_range(-0.3, 0.3)) / around
		var out := Vector3(cos(angle), 0, sin(angle))
		var tall := size * _rng.randf_range(0.26, 0.56)
		var at := foot + out * size * _rng.randf_range(0.12, 0.24) * unit
		at.y = _height(at)
		list.append({"at": at, "way": (Vector3.UP + lean + out * _rng.randf_range(0.35, 0.85)).normalized(), "height": tall * unit, "radius": tall * _rng.randf_range(0.15, 0.22) * unit, "delay": delay + _rng.randf_range(0.015, 0.07)})

## Raises `list` (delays counted from `t`); the crystals stand for `hold` seconds, then go from the tip down.
func _crystals(t: float, list: Array[Dictionary], hold: float, look := {}) -> void:
	var last := 0.0
	for spike in list: last = maxf(last, spike.delay)
	var parameters := {"break_at": hold, "break_time": 0.6}
	parameters.merge(look, true)
	for spike in list: spike.at -= _to
	var node := _part(t, last + hold + 0.65, Kit.spikes(list, false, _rng), Kit.CRYSTAL, parameters)
	for spike in list: spike.at += _to
	node.position = _to
	node.material_override.render_priority = -1

## Sparkling dust where crystals go.
func _melt(t: float, list: Array[Dictionary], color := Color("bfe8ff")) -> void:
	_sprites(t, 1.35, Sprite.GLINT, mini(list.size() * 7, 220), func(i: int) -> Dictionary:
		var spike: Dictionary = list[i % list.size()]
		var up := _rng.randf_range(0.1, 1.0)
		return {"at": spike.at + spike.way * spike.height * up + _jitter(0.1), "v": Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.1, 0.7), _rng.randf_range(-0.25, 0.25)), "size": _rng.randf_range(0.05, 0.15), "life": _rng.randf_range(0.35, 0.75), "delay": (1.0 - up) * 0.45 + _rng.randf_range(0.0, 0.15), "gravity": 0.6, "color": color, "bright": 1.4})

## Ice breaking out at `at`: light at the root, needles, chips flying.
func _ice_break(t: float, at: Vector3, size: float) -> void:
	_flare(t, at + Vector3.UP * 0.12 * unit, size, 0.36, Color("bfe8ff"))
	_spatter(t, at + Vector3.UP * 0.1 * unit, int(14 * size), 3.4 * sqrt(size), Color("d8f2ff"), 6.0)

func _slabs(list: Array[Dictionary], hold: float) -> void:
	var last := 0.0
	for spike in list: last = maxf(last, spike.delay)
	for spike in list: spike.at -= _to
	var node := _part(0.0, last + hold + 0.5, Kit.spikes(list, true, _rng), Kit.ROCK, {"sink_at": hold, "glow": 2.2})
	node.position = _to
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _boulder(t: float, life: float, at: Vector3, size: float, move: Callable) -> void:
	var node := _part(t, life, Kit.boulder(0), Kit.ROCK, {"sink_at": 99.0, "glow": 2.6, "grain": 0.4}, move)
	node.position = at
	node.scale = Vector3.ONE * size * unit
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _rubble(t: float, life: float, count: int, each: Callable, glow := 0.8) -> void:
	for kind in 2:
		var node := _part(t, life, _cloud_of(Kit.boulder(kind), int(ceil(count / 2.0)), each), Kit.ROCK, {"flying": true, "glow": glow, "floor_y": _to.y + 0.05 * unit, "grain": 0.9})
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Something heavy coming down: stones and dust thrown out all round.
func _crash(t: float, at: Vector3, size: float) -> void:
	_rubble(t, 1.7, int(46 * size), func(_i: int) -> Dictionary:
		var out := _around(1.0, 1.0).normalized()
		return {"at": at + out * 0.4 * size * unit + Vector3.UP * 0.4 * unit, "v": out * _rng.randf_range(1.0, 4.6) * sqrt(size) + Vector3.UP * _rng.randf_range(2.2, 6.4), "size": _rng.randf_range(0.035, 0.17), "life": _rng.randf_range(1.1, 1.7), "gravity": 14.0, "spin": _rng.randf_range(4, 14)})
	_mist(t, at, int(16 * size), size * 1.15, 1.25, Color("c4a884"), 0.9)
	_smoke(t + 0.03, at + Vector3.UP * 0.4 * unit, int(7 * size), 0.6 * size, Color("a88c6c"), 0.7, 1.3)
	_flare(t, at + Vector3.UP * 0.3 * unit, 1.7 * size, 0.2, Color("ffc88a"), false)
	_spatter(t, at + Vector3.UP * 0.3 * unit, int(24 * size), 5.0, Color("ffb468"))
	if size <= 1.0: _ground(t, 0.5, Ground.SHOCK, at, 2.8, {"color": Color("c89a62"), "hot": Color("ffe6c0")})

## One stroke's lines from `from` down to `to`.
func _stroke(from: Vector3, to: Vector3, width: float, delay: float, branches: int, fine := 60) -> Array[Dictionary]:
	return Kit.bolt(from, to, width * unit, delay, branches, _rng, 0.13, fine)

func _strike(t: float, from: Vector3, to: Vector3, width: float, branches: int) -> void:
	_bolts(t, 0.36, [_stroke(from, to, width, 0.0, branches)], 1.0, 0.025)

func _bolts(t: float, life: float, strokes: Array, strength: float, draw_time: float) -> void:
	var lines: Array[Dictionary] = []
	for stroke in strokes: lines.append_array(stroke)
	# Drawn lightning has broad white shapes in it, and its glow round them.
	if Kit.illustrated:
		for line in lines: line.width *= 1.9
	_ribbon(t, life, Ribbon.BOLT, lines, {"color": _look.glow, "hot": Color("e6e2ff"), "strength": strength, "draw_time": draw_time, "seed": _rng.randf()})

## Lightning crawling away over the ground, in low hops.
func _ground_arcs(t: float, at: Vector3, size: float, count: int) -> void:
	var strokes := []
	for index in count:
		var end := at + _spoke(index, count, 1.0).normalized() * size * _rng.randf_range(0.65, 1.1) * unit
		end.y = _height(end) + 0.06 * unit
		var stroke := _stroke(at + Vector3.UP * 0.12 * unit, end, 0.1, _rng.randf_range(0.0, 0.08), 2, 30)
		for line in stroke:
			for point in line.points.size():
				line.points[point].y = maxf(line.points[point].y, _height(line.points[point]) + 0.05 * unit)
		strokes.append(stroke)
	_bolts(t, 0.45, strokes, 0.9, 0.07)

## Arms of darkness rising out of the ground, bending in over the target.
func _tendrils(t: float, life: float, at: Vector3, count: int, r: float, tall: float) -> void:
	var lines: Array[Dictionary] = []
	for index in count:
		var foot := at + _spoke(index, count, 1.0).normalized() * r * _rng.randf_range(0.7, 1.1) * unit
		foot.y = _height(foot) - 0.1 * unit
		var inward := (at - foot) * Vector3(1, 0, 1)
		var bend := inward.cross(Vector3.UP).normalized() * _rng.randf_range(-0.8, 0.8) * unit
		var high := tall * _rng.randf_range(0.7, 1.15) * unit
		var points := PackedVector3Array()
		for step in 25:
			var k := step / 24.0
			# Up and outward first, then hooked inward at the end.
			points.append(foot + Vector3.UP * high * (1.0 - pow(1.0 - k, 1.7)) + inward * (0.95 * pow(k, 2.4) - 0.35 * sin(k * PI)) + bend * sin(k * PI * 1.3) * k)
		lines.append({"points": points, "width": _rng.randf_range(0.11, 0.21) * unit, "delay": _rng.randf_range(0.0, 0.14), "taper": 0.1, "root": 0.12})
	_ribbon(t, life, Ribbon.TENDRIL, lines, {"color": Color("8a2be8"), "hot": Color("ff9ae8"), "draw_time": 0.3, "seed": _rng.randf()})

## A line winding from one point to another; `closing` narrows it to nothing on the way.
func _helix(from: Vector3, to: Vector3, r: float, turns: float, phase: float, closing := false) -> PackedVector3Array:
	var along := (to - from).normalized()
	var right := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := right.cross(along)
	var points := PackedVector3Array()
	for step in 49:
		var k := step / 48.0
		var angle := phase + TAU * turns * k
		var wide := r * unit * ((1.0 - k) if closing else (0.55 + 0.45 * sin(k * PI)))
		points.append(from.lerp(to, k) + (right * cos(angle) + up * sin(angle)) * wide)
	return points

func _fly(from: Vector3, to: Vector3) -> Callable:
	return func(node: Node3D, k: float) -> void: node.position = from.lerp(to, k)

## Swells from `start` of its size to all of it, fast at first.
func _swell(start: float) -> Callable:
	return func(node: Node3D, k: float) -> void: node.scale = node.get_meta("size") * lerpf(start, 1.0, 1.0 - pow(1.0 - k, 3.0))


# --- Parts -------------------------------------------------------------------------------------------------------

## A mesh with one of the shaders in fx/, shown from `t` for `life` seconds. `move` (node, 0..1) places it each frame.
func _part(t: float, life: float, mesh: Resource, shader: Shader, parameters: Dictionary, move := Callable()) -> GeometryInstance3D:
	var node: GeometryInstance3D
	if mesh is MultiMesh:
		node = MultiMeshInstance3D.new()
		node.multimesh = mesh
	else:
		node = MeshInstance3D.new()
		node.mesh = mesh
	var material := Kit.material(shader, parameters)
	material.set_shader_parameter("life", life)
	# The dark is only half drawn: it keeps the depth of its smoke and its fire.
	if Kit.illustrated and spell.element == "dark" and not parameters.has("inked"): material.set_shader_parameter("inked", DARK_INKED)
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	var part := {"node": node, "material": material, "born": maxf(t, 0.0), "life": life}
	if move.is_valid(): part.move = move
	_parts.append(part)
	return node

func _ground(t: float, life: float, kind: int, at: Vector3, size: float, parameters: Dictionary) -> void:
	var middle := Vector3(at.x, _height(at), at.z)
	parameters.kind = kind
	parameters.lift = 0.3 * unit
	# Single spells are sized for a unit; area spells in meters.
	var r := size * (1.0 if _area and size > _reach * 0.9 else unit)
	var node := _part(t, life, Kit.drape(middle, r, ground), Kit.GROUND, parameters)
	node.position = middle
	# Burns and holes under the light that lies on them.
	node.material_override.render_priority = -3 if kind in [Ground.SCORCH, Ground.COALS, Ground.ABYSS, Ground.FROST, Ground.WHIRL, Ground.RIPPLE] else -2

func _orb(t: float, life: float, kind: int, at: Vector3, size: float, parameters: Dictionary, move := Callable()) -> void:
	parameters.kind = kind
	var node := _part(t, life, Kit.sphere(), Kit.ORB, parameters, move)
	node.position = at
	node.scale = Vector3.ONE * size * unit
	node.set_meta("size", node.scale)

func _beam(t: float, life: float, kind: int, at: Vector3, r: float, tall: float, parameters: Dictionary) -> void:
	parameters.kind = kind
	var node := _part(t, life, Kit.cylinder(), Kit.BEAM, parameters)
	node.position = at
	node.scale = Vector3(r, tall, r) * unit
	node.extra_cull_margin = r * unit

func _ribbon(t: float, life: float, kind: int, lines: Array[Dictionary], parameters: Dictionary) -> void:
	parameters.kind = kind
	parameters.lift = 0.25 * unit
	var node := _part(t, life, Kit.ribbons(lines), Kit.RIBBON, parameters)
	node.extra_cull_margin = unit

## `each` gives a sprite's at, v, size, life, delay, gravity, drag, spin, grow, stretch, seed, color and bright;
## lengths but `at` are times `unit`.
func _sprites(t: float, life: float, kind: int, count: int, each: Callable, options := {}) -> void:
	options.kind = kind
	# Light keeps the soft cross and burst it flashes with, the dark and fire their soft glow.
	if spell.element == "light" and kind in [Sprite.GLOW, Sprite.RAYS, Sprite.GLINT] or spell.element in ["dark", "fire"] and kind == Sprite.GLOW: options.inked = 0.0
	if options.has("soft"): options.soft *= unit
	else: options.soft = 0.25 * unit
	var node := _part(t, life, _cloud_of(Kit.quad(), count, each), Kit.SPRITE, options)
	node.material_override.render_priority = 2 if kind == Sprite.FIRE or kind == Sprite.RAYS or kind == Sprite.GLINT or kind == Sprite.GLOW else 1

func _cloud_of(mesh: Mesh, count: int, each: Callable) -> MultiMesh:
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.use_colors = true
	cloud.use_custom_data = true
	cloud.mesh = mesh
	cloud.instance_count = count
	for index in count:
		var one: Dictionary = each.call(index)
		cloud.set_instance_transform(index, Transform3D(Basis((one.get("v", Vector3.ZERO) as Vector3) * unit, Vector3(one.size * unit, one.life, one.get("delay", 0.0)), Vector3(one.get("gravity", 0.0) * unit, one.get("drag", 0.0), one.get("spin", 0.0))), one.at))
		cloud.set_instance_color(index, one.get("color", Color.WHITE))
		cloud.set_instance_custom_data(index, Color(one.get("seed", _rng.randf()), one.get("grow", 1.0), one.get("stretch", 0.0) / unit, one.get("bright", 1.0)))
	# The shader flies them: the engine cannot tell where they are.
	var room := (_reach + 12.0) * maxf(unit, 0.5)
	cloud.custom_aabb = AABB(_to - Vector3.ONE * room, Vector3.ONE * room * 2.0).expand(_from)
	return cloud

## Ground height under a point: the target's own level where the caller knows no ground.
func _height(at: Vector3) -> float:
	return float(ground.call(at.x, at.z)) if ground.is_valid() else _to.y

## Darkens the scene for the length of the spell and sets how its blow is felt.
func _stage(dim: float, shake: float) -> void:
	_dim = dim
	_shake = shake * unit
	_flash = 0.0 if SpellBook.heals(spell) else 0.3 if _area else 0.16
	for part in _parts:
		_dim_end = maxf(_dim_end, part.born + part.life)
		if part.material.shader in [Kit.ORB, Kit.CRYSTAL]: part.material.set_shader_parameter("dimmed", dim * 0.65)
	_dim_end = minf(_dim_end, _land_time + (1.9 if _area else 1.5))
	var node := _part(0.0, _dim_end, Kit.quad(), Kit.VEIL, {})
	node.extra_cull_margin = 16384.0
	_veil = node.material_override
	_veil.render_priority = -100

func _around(inner: float, outer: float) -> Vector3:
	var angle := _rng.randf() * TAU
	var r := sqrt(_rng.randf_range(inner * inner, outer * outer)) * unit
	return Vector3(cos(angle) * r, 0, sin(angle) * r)

## Point `index` of `count` round a circle of `r`, a little off its place.
func _spoke(index: int, count: int, r: float) -> Vector3:
	var angle := TAU * (index + _rng.randf_range(-0.25, 0.25)) / count
	return Vector3(cos(angle), 0, sin(angle)) * r * (1.0 if _area else unit)

func _jitter(amount: float) -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * amount * unit
