extends "res://scripts/magic/magic_fx.gd"
## The support spells (spell_book.gd's SUPPORT): eight that strengthen an ally and six that weaken a foe, 2 to 5 seconds
## each. MagicFx.cast() brings them here. `landed` comes as the state takes hold.
## Kept plain on purpose: light, trails, smoke and sparks alone, no signs or pictures and no magic circle. Each spell is
## told by its color and by how it moves; what strengthens gathers and rises, what weakens closes in and sinks.
## Built from the parts of magic_fx.gd and a film of light of its own (fx_film).

## Heights on a unit 1.6 m tall (m, times `unit`).
const CHEST_AT := 0.75
const HEAD_AT := 1.12
## How far the scene darkens.
const SHADE := {"buff": 0.4, "debuff": 0.5}


static func bestow(parent: Node, cast_spell: Dictionary, from: Vector3, to: Vector3, ground_height := Callable(), size := 1.0) -> Node3D:
	var fx = _prepare(new(), parent, cast_spell, from, to, 1.0, ground_height, size)
	fx.call("_" + cast_spell.id)
	fx._settle()
	fx._begin()
	return fx

## Like _stage(), but the dark stays until the last light has nearly gone.
func _settle() -> void:
	var end := 0.0
	for part in _parts: end = maxf(end, part.born + part.life)
	_stage(SHADE[spell.support], _shake / unit)
	_flash = 0.0
	_dim_end = end - 0.1
	_veil.set_shader_parameter("life", _dim_end)
	_parts.back().life = _dim_end

## Light is soft here, whatever the element.
func _sprites(t: float, life: float, kind: int, count: int, each: Callable, options := {}) -> void:
	if kind in [Sprite.GLOW, Sprite.RAYS, Sprite.GLINT, Sprite.SPARK] and not options.has("inked"): options.inked = 0.0
	super(t, life, kind, count, each, options)

## Waves of pressure are only a breath: a drawn ring would look like a circle of magic.
func _orb(t: float, life: float, kind: int, at: Vector3, size: float, parameters: Dictionary, move := Callable()) -> void:
	if kind == Orb.BUBBLE: parameters.inked = 0.0
	super(t, life, kind, at, size, parameters, move)

## Light and lightning lie over the smoke.
func _ribbon(t: float, life: float, kind: int, lines: Array[Dictionary], parameters: Dictionary) -> void:
	super(t, life, kind, lines, parameters)
	_parts.back().node.material_override.render_priority = 2


# --- For allies ---------------------------------------------------------------------------------------------------

## Bands of light close round the ally from three sides and settle on it as a skin.
func _protes() -> void:
	_land_time = 0.75
	var t := _land_time
	_well_up(0.0, 2.6, 0.8)
	var lines: Array[Dictionary] = []
	for band in 3:
		lines.append({"points": _closing(1.75, 0.62, 1.1, TAU * band / 3.0, 0.3 + 0.45 * band, 0.3 + 0.45 * band), "width": 0.13 * unit, "delay": band * 0.05, "taper": 1.0})
	_threads(0.0, 1.15, lines, _look.glow, 0.72, 0.45, 1.25)
	_film(t - 0.08, 1.95, Vector3(0.68, 1.02, 0.68), 0.16, _look.glow, _look.glow, 1.35)
	_flare(t, _chest(), 1.5, 0.4, _look.glow, false)
	_orb(t, 0.5, Orb.BUBBLE, _chest(), 1.6, {"color": _look.glow, "hot": _look.hot}, _swell(0.4))
	_light_hold = 1.5

## A clear sphere of light is drawn over the ally from the crown down.
func _shell() -> void:
	_land_time = 0.8
	var t := _land_time
	_well_up(0.0, 2.9, 0.6)
	_flare(0.0, _to + Vector3.UP * 2.05 * unit, 0.8, 0.45, _look.hot, false)
	_film(0.05, 3.1, Vector3(1.05, 1.22, 1.05), 0.75, _look.glow, Color("28d8cf"), 1.2)
	_flare(t, _to + Vector3.UP * 0.1 * unit, 1.3, 0.45, _look.glow, false)
	_motes(t, _to, 16, 1.0, 1.9, _look.light)
	_light_hold = 1.8

## Lights race round the ally on tilted orbits, each lap faster than the last.
func _haste() -> void:
	_land_time = 0.5
	var t := _land_time
	_well_up(0.0, 2.2, 0.8)
	for wave in 3:
		var lines: Array[Dictionary] = []
		for orbit in 3:
			lines.append({"points": _orbit(_middle(), 0.98, 0.42, TAU * orbit / 3.0, TAU * orbit / 3.0 + wave * 0.5, 2.0), "width": 0.1 * unit, "delay": orbit * 0.04, "taper": 1.0})
		_threads(wave * 0.48, 0.95 - wave * 0.05, lines, _look.glow, 0.66 - 0.14 * wave, 0.4, 1.25)
	_streaks(0.2, 1.9, 40, 0.9, _look.light)
	_flare(t, _chest(), 1.4, 0.35, _look.glow, false)
	_light_hold = 1.5

## Gold threads circle in ever narrower and meet in one keen point.
func _madrigal() -> void:
	_land_time = 1.15
	var t := _land_time
	_well_up(0.0, 2.9, 0.7)
	var lines: Array[Dictionary] = []
	for thread in 4:
		lines.append({"points": _closing(1.6, 0.03, 1.5, TAU * thread / 4.0, 0.25 + 0.38 * thread, CHEST_AT + 0.1), "width": 0.08 * unit, "delay": thread * 0.03, "taper": 1.0})
	_threads(0.05, 1.5, lines, _look.glow, 1.0, 0.5, 1.15)
	var point := _to + Vector3.UP * (CHEST_AT + 0.1) * unit
	_flare(t, point, 1.2, 0.35, _look.glow)
	_star(t - 0.03, point, 1.0, 0.9, _look.light)
	_orb(t, 0.6, Orb.BUBBLE, point, 1.6, {"color": _look.glow, "hot": _look.hot}, _swell(0.1))
	_motes(t, _to, 22, 0.9, 1.6, _look.light)
	_light_hold = 1.4

## Red heat gathers at the feet and shoots up through the ally.
func _minuet() -> void:
	_land_time = 0.85
	var t := _land_time
	_well_up(0.0, 2.9, 1.0)
	_draw_in(0.0, t - 0.05, _to + Vector3.UP * 0.3 * unit, 1.5, 30, _look.light)
	_beam(t - 0.05, 1.7, Beam.LIGHT, _to, 0.8, 3.4, {"color": _look.glow, "hot": _look.hot, "strength": 0.85, "falling": 0.0, "open_time": 0.16, "seed": _rng.randf(), "inked": 0.0})
	_flare(t, _to + Vector3.UP * 0.35 * unit, 1.8, 0.4, _look.glow, false)
	_streaks(t - 0.05, 1.9, 70, 0.9, _look.light)
	var lines: Array[Dictionary] = []
	for thread in 3:
		lines.append({"points": _helix(_to + Vector3.UP * 0.05 * unit, _to + Vector3.UP * 2.5 * unit, 0.8, 0.9, TAU * thread / 3.0), "width": 0.12 * unit, "delay": thread * 0.05, "taper": 0.3})
	_threads(t - 0.05, 1.1, lines, _look.glow, 0.6, 0.55, 1.2)
	_light_hold = 1.6

## Stars of thought wind up to the head and light it.
func _acumen() -> void:
	_land_time = 1.0
	var t := _land_time
	var violet := Color("a24cff")
	_well_up(0.0, 2.8, 0.7)
	for pair in 2:
		var lines: Array[Dictionary] = []
		for thread in 2:
			lines.append({"points": _closing(1.15, 0.05, 1.7, PI * thread + PI * 0.5 * pair, 0.05, HEAD_AT), "width": 0.09 * unit, "delay": 0.0, "taper": 0.8})
		_threads(0.05, 1.35, lines, _look.glow if pair == 0 else violet, 0.95, 0.4, 1.2)
	_flare(t, _head(), 1.6, 0.5, violet, false)
	_star(t, _head(), 0.75, 0.6, _look.light)
	_beam(t - 0.03, 1.5, Beam.LIGHT, _to, 0.6, 3.6, {"color": _look.glow, "hot": _look.hot, "strength": 0.6, "falling": 0.0, "open_time": 0.2, "seed": _rng.randf(), "inked": 0.0})
	_motes(t - 0.1, _to, 46, 0.8, 1.9, violet.lightened(0.35))
	_light_hold = 1.7

## Life comes back in three soft waves, each a little fainter than the last.
func _regen() -> void:
	_land_time = 0.55
	var lines: Array[Dictionary] = []
	for thread in 2:
		lines.append({"points": _helix(_to + Vector3.UP * 0.02 * unit, _to + Vector3.UP * 2.3 * unit, 0.85, 2.0, PI * thread), "width": 0.07 * unit, "delay": thread * 0.1, "taper": 0.5})
	_threads(0.1, 3.4, lines, _look.glow, 2.5, 0.35, 0.95)
	for wave in 3:
		var t := _land_time + wave * 0.95
		var weaker := 1.0 - 0.18 * wave
		_ground(t - 0.1, 1.3, Ground.POOL, _to, 1.9, {"color": _look.glow, "hot": _look.hot, "strength": 0.95 * weaker, "inked": 0.0})
		_beam(t - 0.05, 1.15, Beam.LIGHT, _to, 0.75, 2.8, {"color": _look.glow, "hot": _look.hot, "strength": 0.55 * weaker, "falling": 0.0, "open_time": 0.35, "seed": _rng.randf(), "inked": 0.0})
		_flare(t, _chest(), 1.25 * weaker, 0.65, _look.glow, false)
		_motes(t - 0.1, _to, int(34 * weaker), 0.95, 1.5, _look.light)
	_light_hold = 3.0

## A fresh wind runs round the ally's feet and spreads out over the ground.
func _mazurka() -> void:
	_land_time = 0.7
	var t := _land_time
	_well_up(0.0, 2.6, 0.8)
	for wave in 2:
		var lines: Array[Dictionary] = []
		for thread in 3:
			lines.append({"points": _closing(0.6, 1.25, 1.1, TAU * thread / 3.0 + 0.9 * wave, 0.05, 0.55 + 0.3 * thread), "width": 0.09 * unit, "delay": thread * 0.05, "taper": 0.6})
		_threads(0.1 + wave * 0.7, 1.5, lines, _look.glow, 1.0 - 0.15 * wave, 0.42, 1.15)
	_flare(t, _to + Vector3.UP * 0.2 * unit, 1.4, 0.4, _look.glow, false)
	_mist(t, _to, 9, 1.25, 0.6, Color("c8f4ee"), 0.35)
	_streaks(t, 1.6, 26, 0.9, _look.light)
	_light_hold = 1.4


# --- For foes -----------------------------------------------------------------------------------------------------

## Heavy coils sink round the foe ever more slowly, and dust with them.
func _slow() -> void:
	_land_time = 0.8
	var t := _land_time
	_sink_in(0.0, 3.2)
	var lines: Array[Dictionary] = []
	for thread in 3:
		lines.append({"points": _helix(_to + Vector3.UP * 2.0 * unit, _to + Vector3.UP * 0.08 * unit, 0.88, 1.35, TAU * thread / 3.0), "width": 0.15 * unit, "delay": thread * 0.08, "taper": 1.0})
	_threads(0.05, 3.1, lines, _look.glow, 2.95, 0.6, 1.0)
	_sprites(0.2, 2.8, Sprite.SPARK, 70, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.1, 0.85) + Vector3.UP * _rng.randf_range(1.2, 2.2) * unit, "v": Vector3(0, -0.25, 0), "size": _rng.randf_range(0.012, 0.022), "life": _rng.randf_range(0.9, 1.5), "delay": _rng.randf_range(0.0, 1.25), "gravity": 1.1, "drag": 0.8, "stretch": 0.5, "color": Color("ffcf80"), "bright": 1.4}, {"floor_y": _to.y + 0.03})
	_orb(t, 1.0, Orb.BUBBLE, _chest(), 1.5, {"color": _look.glow, "hot": _look.hot, "bend": 0.09}, _shrink(0.45))
	_flare(t, _chest(), 1.2, 0.6, _look.glow, false)
	_light_hold = 1.8

## Current runs all over the foe and holds it fast.
func _paralyze() -> void:
	_land_time = 0.3
	var t := _land_time
	var violet := Color("9a4cff")
	_sink_in(0.0, 2.7)
	_bolts(t - 0.03, 0.4, [_stroke(_to + Vector3(0.5, 4.6, -0.3) * unit, _chest(), 0.18, 0.0, 4)], 1.0, 0.03)
	_flare(t, _chest(), 1.7, 0.35, _look.glow, false)
	_spatter(t, _chest(), 30, 5.4, _look.light)
	for flash in 10:
		var when := t + flash * 0.2
		var ebb := 1.0 - 0.45 * flash / 10.0
		var lines: Array[Dictionary] = []
		for band in 2: lines.append(_fetter(_to + Vector3.UP * [0.35, 1.0][band] * unit, [0.66, 0.58][band], 0.08 * ebb))
		_ribbon(when, 0.34, Ribbon.BOLT, lines, {"color": _look.glow if flash % 4 != 3 else violet, "hot": _look.hot, "strength": 1.1 * ebb, "draw_time": 0.05, "seed": _rng.randf()})
		_arc(when + 0.08, _on_body(), _on_body(), 0.05, _look.glow, 1)
		if flash % 3 == 0: _spatter(when, _on_body(), 8, 3.2, _look.light)
	_light_hold = 2.0
	_shake = 0.03

## Foul vapor wells up round the foe, thick with drops that swell and rise.
func _poison() -> void:
	_land_time = 0.8
	var t := _land_time
	var purple := Color("7a2ac0")
	_ground(0.0, 3.4, Ground.POOL, _to, 1.7, {"color": _look.glow, "hot": _look.glow, "strength": 0.75, "inked": 0.0})
	_fumes(0.0, 3.1, 12, 0.9, Color("36590e", 0.5), 0.85)
	_fumes(0.3, 2.9, 10, 0.65, Color("3a1558", 0.55), 0.9)
	_sprites(0.1, 3.2, Sprite.DROP, 46, func(i: int) -> Dictionary:
		var own := _rng.randf_range(0.9, 1.5)
		return {"at": _to + _around(0.1, 0.9), "v": Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(0.5, 1.2), _rng.randf_range(-0.15, 0.15)), "size": _rng.randf_range(0.03, 0.1), "grow": 1.5, "life": own, "delay": _rng.randf_range(0.0, 3.1 - own), "gravity": -0.3, "drag": 0.4, "color": _look.glow if i % 3 else purple.lightened(0.2), "bright": 1.1})
	_flare(t, _chest(), 1.3, 0.55, _look.glow, false)
	_motes(0.3, _to, 26, 0.85, 2.7, _look.light)
	_light_hold = 2.0

## A black star swallows the foe, is crushed flat and leaves its weight behind.
func _gravity() -> void:
	_land_time = 1.05
	var t := _land_time
	_sink_in(0.0, 3.1)
	_draw_in(0.0, 0.95, _chest(), 2.6, 46, _look.light)
	var high := _to + Vector3.UP * 0.85 * unit
	var low := _to + Vector3.UP * 0.1 * unit
	_orb(0.05, 1.22, Orb.VOID, high, 1.5, {"color": _look.glow, "hot": _look.hot, "bend": 0.14, "strength": 1.35}, func(node: Node3D, k: float) -> void:
		# Opens, trembles, and falls in on itself as a flat disc.
		var open := 1.0 - pow(1.0 - clampf(k / 0.42, 0.0, 1.0), 3.0)
		var crush := pow(clampf((k - 0.66) / 0.17, 0.0, 1.0), 2.0)
		var gone := clampf((k - 0.86) / 0.14, 0.0, 1.0)
		var tremble := 1.0 + 0.03 * sin(k * 90.0) * smoothstep(0.4, 0.66, k)
		node.scale = Vector3(1.0 + 0.35 * crush, 1.0 - 0.93 * crush, 1.0 + 0.35 * crush) * maxf(open * tremble * (1.0 - gone * gone), 0.01) * 1.5 * unit
		node.position = high.lerp(low, crush))
	_ground(t, 2.0, Ground.CRACKS, _to, 1.8, {"color": _look.glow, "hot": _look.hot, "strength": 1.3, "plates": 1.0, "seed": _rng.randf()})
	_flare(t, low, 2.0, 0.35, _look.glow, false)
	_mist(t, _to, 12, 1.3, 0.7, Color("6a5c86"), 0.7)
	# The weight that stays: the air itself comes down.
	_sprites(t + 0.05, 1.9, Sprite.SPARK, 90, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.1, 1.15) + Vector3.UP * _rng.randf_range(1.8, 2.8) * unit, "v": Vector3(0, -4.5, 0), "size": _rng.randf_range(0.018, 0.036), "life": _rng.randf_range(0.35, 0.55), "delay": _rng.randf_range(0.0, 1.3), "gravity": 6.0, "stretch": 1.1, "color": _look.light, "bright": 1.3}, {"floor_y": _to.y + 0.03})
	_light_hold = 1.6
	_shake = 0.09

## Darkness streams in from all round and closes over the foe's head.
func _blind() -> void:
	_land_time = 0.85
	var t := _land_time
	_sink_in(0.0, 3.0)
	_sprites(0.0, 1.35, Sprite.GAS, 26, func(i: int) -> Dictionary:
		var out := _spoke(i, 26, 1.9) + Vector3.UP * _rng.randf_range(-0.5, 0.6) * unit
		var round_way := Vector3(-out.z, 0, out.x) * 0.7
		return {"at": _head() + out, "v": (-out * 1.5 + round_way) / unit, "size": _rng.randf_range(0.3, 0.5), "life": _rng.randf_range(0.85, 1.05), "delay": _rng.randf_range(0.0, 0.28), "drag": 0.7, "grow": 0.8, "spin": 0.8, "color": Color(0.055, 0.015, 0.09, 0.85)},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 58), "heat": 0.0})
	_sprites(t - 0.25, 2.4, Sprite.GAS, 14, func(i: int) -> Dictionary:
		var out := _spoke(i, 14, 0.3)
		return {"at": _head() + out + Vector3.UP * _rng.randf_range(-0.14, 0.2) * unit, "v": Vector3(-out.z, 0, out.x) * 1.1 + Vector3.UP * 0.06, "size": _rng.randf_range(0.36, 0.52), "life": _rng.randf_range(1.6, 2.2), "delay": _rng.randf_range(0.0, 0.2), "drag": 0.5, "grow": 1.35, "spin": 0.8, "color": Color(0.03, 0.008, 0.055, 0.95)},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 60), "heat": 0.0, "lift": 0.35 * unit})
	_draw_in(0.1, t, _head(), 1.7, 26, _look.light)
	_flare(t, _head(), 1.5, 0.45, _look.glow, false)
	_motes(t, _to, 20, 0.8, 1.7, _look.light)
	_light_hold = 1.3

## The light of the foe's magic flares up once, turns to ash and runs away into the ground.
func _fade() -> void:
	_land_time = 0.95
	var t := _land_time
	var ash := Color("9aa3b8")
	_ground(0.0, 3.1, Ground.POOL, _to, 1.7, {"color": _look.glow, "hot": _look.glow, "strength": 0.5, "inked": 0.0})
	_draw_in(0.0, 0.8, _chest(), 1.3, 30, _look.light)
	_well_up(0.0, 1.5, 0.9)
	_beam(0.05, 1.3, Beam.LIGHT, _to, 0.65, 2.4, {"color": _look.glow, "hot": _look.hot, "strength": 0.7, "falling": 0.0, "open_time": 0.3, "seed": _rng.randf(), "inked": 0.0})
	_flare(t - 0.05, _chest(), 1.6, 0.5, _look.glow, false)
	var lines: Array[Dictionary] = []
	for thread in 4:
		lines.append({"points": _helix(_to + Vector3.UP * 1.6 * unit, _to + Vector3.UP * 0.04 * unit, 0.8, 0.8, TAU * thread / 4.0), "width": 0.09 * unit, "delay": thread * 0.08, "taper": 0.3})
	_threads(t, 2.0, lines, _look.glow.lerp(ash, 0.55), 1.8, 0.55, 0.95)
	_sprites(t, 2.0, Sprite.GLOW, 46, func(_i: int) -> Dictionary:
		return {"at": _on_body(), "v": Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(-0.1, 0.5), _rng.randf_range(-0.5, 0.5)), "size": _rng.randf_range(0.05, 0.11), "life": _rng.randf_range(0.9, 1.6), "delay": _rng.randf_range(0.0, 0.35), "gravity": 0.9, "drag": 0.8, "color": _look.light.lerp(ash, _rng.randf_range(0.3, 1.0)), "bright": 1.6})
	_smoke(t, _chest(), 7, 0.5, Color("565d70"), 0.42, 1.7)
	_light_hold = 0.9


# --- What they are made of ----------------------------------------------------------------------------------------

func _chest() -> Vector3: return _to + Vector3.UP * CHEST_AT * unit
func _head() -> Vector3: return _to + Vector3.UP * HEAD_AT * unit
func _middle() -> Vector3: return _to + Vector3.UP * 0.8 * unit

## A point on the skin of the one struck, about.
func _on_body() -> Vector3:
	var angle := _rng.randf() * TAU
	var up := _rng.randf_range(0.1, 1.4)
	return _to + Vector3(cos(angle), 0, sin(angle)) * 0.42 * sin(clampf(up / 1.5, 0.1, 0.95) * PI) * unit + Vector3.UP * up * unit

## Soft trails of light with a bright head.
func _threads(t: float, life: float, lines: Array[Dictionary], color: Color, draw_time: float, tail: float, strength: float) -> void:
	_ribbon(t, life, Ribbon.THREAD, lines, {"color": color, "hot": _look.hot, "draw_time": draw_time, "tail": tail, "strength": strength, "inked": 0.0, "tip": 1.0})

## A film of light over the unit; `size` is its half width, height and depth.
func _film(t: float, life: float, size: Vector3, draw_time: float, color: Color, second: Color, strength: float) -> void:
	var node := _part(t, life, Kit.sphere(), Kit.FILM, {"color": color, "second": second, "hot": _look.hot, "draw_time": draw_time, "strength": strength, "seed": _rng.randf()})
	node.position = _middle()
	node.scale = size * unit
	node.material_override.render_priority = 1

## Soft light on the ground and rising from it, under every blessing.
func _well_up(t: float, life: float, strength: float) -> void:
	_ground(t, life, Ground.POOL, _to, 1.8, {"color": _look.glow, "hot": _look.hot, "strength": strength, "inked": 0.0})
	var aura := _part(t, minf(life, 1.9), Kit.cylinder(), Kit.AURA, {"color": _look.glow, "hot": _look.hot, "seed": _rng.randf(), "gather": minf(life, 1.9) - 0.55, "strength": 0.8, "stroke_life": 0.7, "inked": 0.0})
	aura.position = _to
	aura.scale = Vector3(0.95, 1.9, 0.95) * unit
	aura.extra_cull_margin = unit
	_motes(t + 0.1, _to, 20, 0.95, life - 0.1, _look.light)

## The same for a curse: a dull stain, and thin smoke.
func _sink_in(t: float, life: float) -> void:
	_ground(t, life, Ground.POOL, _to, 1.7, {"color": _look.glow, "hot": _look.glow, "strength": 0.5, "inked": 0.0})
	_smoke(t + 0.1, _to, 6, 0.8, Color("1c1428"), 0.42, 1.5)

## Light shot straight upward.
func _streaks(t: float, life: float, count: int, spread: float, color: Color) -> void:
	_sprites(t, life, Sprite.SPARK, count, func(_i: int) -> Dictionary:
		var own := _rng.randf_range(0.3, 0.55)
		return {"at": _to + _around(0.35, spread) + Vector3.UP * _rng.randf_range(0.0, 0.5) * unit, "v": Vector3.UP * _rng.randf_range(2.6, 5.2), "size": _rng.randf_range(0.018, 0.036), "life": own, "delay": _rng.randf_range(0.0, life - own), "stretch": 1.3, "color": color, "bright": 1.5})

## A line wound round the unit whose distance goes from `r` to `r2` and its height from `low` to `high`.
func _closing(r: float, r2: float, turns: float, phase: float, low: float, high: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for step in 65:
		var k := step / 64.0
		var eased := k * k * (3.0 - 2.0 * k)
		var angle := phase + TAU * turns * k
		points.append(_to + Vector3(cos(angle), 0, sin(angle)) * lerpf(r, r2, eased) * unit + Vector3.UP * lerpf(low, high, eased) * unit)
	return points

## A circle through the air, tipped by `tilt` toward `lean_way`, gone round `turns` times.
func _orbit(at: Vector3, r: float, tilt: float, start: float, lean_way: float, turns: float) -> PackedVector3Array:
	var basis_of := Basis(Vector3(cos(lean_way), 0, sin(lean_way)), tilt)
	var points := PackedVector3Array()
	for step in 73:
		var k := step / 72.0
		var angle := start + TAU * turns * k
		points.append(at + basis_of * Vector3(cos(angle), 0, sin(angle)) * r * unit * lerpf(1.1, 0.85, k) + Vector3.UP * lerpf(-0.25, 0.35, k) * unit)
	return points

## Slow coils of colored vapor rising.
func _fumes(t: float, life: float, count: int, spread: float, color: Color, size: float) -> void:
	_sprites(t, life, Sprite.GAS, count, func(_i: int) -> Dictionary:
		var out := _around(0.1, spread)
		var own := _rng.randf_range(1.1, 1.7)
		return {"at": _to + out + Vector3.UP * 0.2 * unit, "v": Vector3(-out.z, 0, out.x) * 0.5 / unit + Vector3.UP * _rng.randf_range(0.35, 0.95), "size": size * _rng.randf_range(0.6, 1.0), "life": own, "delay": _rng.randf_range(0.0, life - own), "drag": 0.5, "grow": 1.6, "spin": _rng.randf_range(-0.6, 0.6), "color": color},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 60), "heat": 0.0, "soft": 0.5})

## One small stroke of current.
func _arc(t: float, from: Vector3, to: Vector3, width: float, color: Color, branches: int) -> void:
	var lines := Kit.bolt(from, to, width * unit * 1.9, 0.0, branches, _rng, 0.2, 24)
	_ribbon(t, 0.3, Ribbon.BOLT, lines, {"color": color, "hot": _look.hot, "strength": 1.0, "draw_time": 0.04, "seed": _rng.randf()})

## Current closed round the body in a jagged hoop.
func _fetter(at: Vector3, r: float, width: float) -> Dictionary:
	var points := PackedVector3Array()
	var start := _rng.randf() * TAU
	var tip := Vector3(_rng.randf_range(-0.22, 0.22), 0, _rng.randf_range(-0.22, 0.22))
	for step in 25:
		var angle := start + TAU * 1.04 * step / 24.0
		var way := Vector3(cos(angle), 0, sin(angle))
		points.append(at + way * r * _rng.randf_range(0.86, 1.14) * unit + Vector3.UP * (way.dot(tip) + _rng.randf_range(-0.07, 0.07)) * unit)
	return {"points": points, "width": width * 1.9 * unit, "delay": 0.0, "taper": 0.9}

## Closes from all of its size down to `end` of it.
func _shrink(end: float) -> Callable:
	return func(node: Node3D, k: float) -> void: node.scale = node.get_meta("size") * lerpf(1.0, end, k * k * (3.0 - 2.0 * k))
