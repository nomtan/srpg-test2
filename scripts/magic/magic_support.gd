extends "res://scripts/magic/magic_fx.gd"
## The support spells (spell_book.gd's SUPPORT): eight that strengthen an ally and six that weaken a foe, 2 to 5 seconds
## each. MagicFx.cast() brings them here. `landed` comes as the state takes hold.
## No magic circle in any of them. Each is told by its own shape and color: shields, a barrier of panes, orbits, the five
## lines of a song, an hourglass, an eye. What strengthens rises, what weakens sinks.
## Built from the parts of magic_fx.gd and three of its own: signs (fx_emblem), panes (fx_ward), a song's band (fx_staff).

## The cells of emblems.png (EMBLEMS in tools/magic_fx/bake.py), and the bubble the shader draws itself.
enum Emblem {SHIELD, NOTE, NOTES, CLEF, SWORD, CHEVRON, HOURGLASS, EYE, WING, SKULL, GEM, BRACKET, DROP, FLAME, LEAF, STAR, BUBBLE}
## Heights on a unit 1.6 m tall (m, times `unit`).
const WAIST := 0.62
const HEAD := 1.12
const CROWN := 1.45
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
	if kind in [Sprite.GLOW, Sprite.RAYS, Sprite.GLINT] and not options.has("inked"): options.inked = 0.0
	super(t, life, kind, count, each, options)


## Waves of pressure are only a breath here: a drawn ring would look like a circle of magic.
func _orb(t: float, life: float, kind: int, at: Vector3, size: float, parameters: Dictionary, move := Callable()) -> void:
	if kind == Orb.BUBBLE: parameters.inked = 0.0
	super(t, life, kind, at, size, parameters, move)

## Light and lightning lie over the smoke.
func _ribbon(t: float, life: float, kind: int, lines: Array[Dictionary], parameters: Dictionary) -> void:
	super(t, life, kind, lines, parameters)
	if kind != Ribbon.TENDRIL: _parts.back().node.material_override.render_priority = 2


# --- For allies ---------------------------------------------------------------------------------------------------

## Four shields close round the ally, then a great one is set before it.
func _protes() -> void:
	_land_time = 0.85
	var t := _land_time
	var gold := Color("ffcf6a")
	_well_up(0.0, 2.9, 0.8)
	_draw_in(0.0, 0.55, _chest(), 1.7, 20, _look.light)
	_emblems(0.05, 2.7, 4, func(i: int) -> Dictionary:
		return {"cell": Emblem.SHIELD, "at": _to + Vector3.UP * 0.72 * unit, "r": 2.1, "r2": 1.0, "turns": 0.85, "phase": TAU * i / 4.0, "size": 0.62, "from": 0.2, "life": 2.5, "delay": i * 0.05},
		{"facing": 1.0, "bulge": 1.0, "ease": 2.6, "close_in": 0.26, "trim": gold, "fill": 0.62, "solid": 0.34, "enter": 0.3, "sheen_every": 1.1, "leave": 0.22})
	_emblems(t - 0.12, 1.75, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.SHIELD, "at": _chest(), "size": 1.12, "from": 2.6, "life": 1.7},
		{"trim": gold, "fill": 0.45, "solid": 0.2, "enter": 0.24, "halo": 1.0, "lift": 1.25 * unit, "sheen_every": 0.85, "leave": 0.34})
	_flare(t, _chest(), 1.7, 0.4, _look.glow)
	_spatter(t, _chest(), 30, 5.0, _look.light)
	_spatter(t, _chest(), 14, 4.0, gold)
	_orb(t, 0.45, Orb.BUBBLE, _chest(), 1.75, {"color": _look.glow, "hot": _look.hot}, _swell(0.4))
	_rise(t + 0.15, 1.5)
	_glints(t + 0.1, 1.6, 12, 1.0)
	_light_hold = 1.7

## A barrier builds itself out of panes, from the crown down.
func _shell() -> void:
	_land_time = 0.95
	var t := _land_time
	var teal := Color("28e0cf")
	_well_up(0.0, 3.1, 0.7)
	_star(0.0, _to + Vector3.UP * 2.15 * unit, 0.9, 0.5, _look.hot)
	_flare(0.02, _to + Vector3.UP * 2.05 * unit, 0.8, 0.35, _look.glow, false)
	var node := _part(0.08, 3.35, Kit.panes(), Kit.WARD, {"color": _look.glow, "second": teal, "hot": _look.hot, "build": 0.8, "leave_at": 2.35, "strength": 0.95})
	node.position = _to + Vector3.UP * 0.82 * unit
	node.scale = Vector3(1.08, 1.3, 1.08) * unit
	node.extra_cull_margin = unit
	node.material_override.render_priority = 1
	var lines: Array[Dictionary] = []
	for thread in 4:
		lines.append({"points": _helix(_to + Vector3.UP * 2.0 * unit, _to + Vector3.UP * 0.05 * unit, 1.18, 1.1, TAU * thread / 4.0), "width": 0.06 * unit, "delay": thread * 0.05, "taper": 0.6})
	_ribbon(0.05, 1.5, Ribbon.THREAD, lines, {"color": teal, "hot": _look.hot, "draw_time": 0.95, "tail": 0.4})
	_flare(t, _chest(), 1.5, 0.45, _look.glow, false)
	_orb(t, 0.5, Orb.BUBBLE, _chest(), 1.7, {"color": teal, "hot": _look.hot}, _swell(0.65))
	_spatter(t, _to + Vector3.UP * 0.1 * unit, 22, 3.6, _look.light, 5.0)
	_motes(0.3, _to, 30, 1.1, 2.6, _look.light)
	_rise(t + 0.2, 1.6)
	# As the panes let go they turn to dust.
	_glints(2.4, 1.1, 34, 1.25)
	_light_hold = 2.0

## Lights race round the ally on tilted orbits, faster than the eye; the air is torn upward after them.
func _haste() -> void:
	_land_time = 0.5
	var t := _land_time
	_well_up(0.0, 2.3, 0.85)
	for wave in 3:
		var lines: Array[Dictionary] = []
		for orbit in 4:
			lines.append({"points": _orbit(_to + Vector3.UP * 0.78 * unit, 0.98 + 0.12 * _rng.randf(), _rng.randf_range(0.25, 0.62), TAU * (orbit + 0.33 * wave) / 4.0, _rng.randf() * TAU, 2.0), "width": 0.11 * unit, "delay": orbit * 0.05, "taper": 1.0})
		_ribbon(wave * 0.5, 0.95 - wave * 0.05, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": 0.62 - 0.12 * wave, "tail": 0.42, "strength": 1.25})
	for gust in 9:
		var out := _spoke(gust * 4, 9, 0.8)
		var side := Vector3(-out.z, 0, out.x).normalized() * unit
		var foot := _to + Vector3.UP * _rng.randf_range(0.2, 0.7) * unit
		_blade(0.15 + gust * 0.17, 0.26, foot + out - side * 0.7, foot + out + side * 0.8 + Vector3.UP * 0.8 * unit, 0.62, _rng.randf_range(0.7, 1.4))
	_streaks(0.1, 2.1, 46, 1.0, _look.light)
	_flare(t, _chest(), 1.7, 0.35, _look.glow)
	_spatter(t, _to + Vector3.UP * 0.2 * unit, 30, 6.0, _look.light)
	_mist(t, _to, 8, 1.0, 0.7, Color("e8c8a8"), 0.4)
	# Three quick beats where the other blessings rise once.
	for beat in 3: _rise(t + beat * 0.32, 0.75, 1.6)
	_light_hold = 1.6

## A song for a sure eye: a sight closes on its mark.
func _madrigal() -> void:
	_land_time = 1.15
	var t := _land_time
	_sing(3.4)
	_emblems(t - 0.42, 2.0, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.BRACKET, "at": _chest(), "size": 1.02, "from": 3.2, "life": 1.95},
		{"fill": 1.0, "solid": 0.6, "enter": 0.44, "lift": 1.25 * unit, "halo": 1.0, "leave": 0.25})
	_emblems(t + 0.02, 1.4, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.BRACKET, "at": _chest(), "size": 0.62, "from": 1.65, "life": 1.3, "bright": 0.8, "lean": PI / 4.0},
		{"fill": 1.0, "solid": 0.5, "enter": 0.3, "lift": 1.25 * unit, "leave": 0.3})
	_star(t, _chest(), 1.15, 0.5, _look.light)
	_star(t + 0.55, _chest(), 0.8, 0.5, _look.light)
	_flare(t, _chest(), 1.0, 0.3, _look.glow)
	_spatter(t, _chest(), 26, 4.6, _look.light)
	_rise(t + 0.2, 1.5)
	_light_hold = 1.5

## A song for the arm: blades of red light rise round the ally and meet in one.
func _minuet() -> void:
	_land_time = 1.2
	var t := _land_time
	_sing(3.4)
	_emblems(0.15, 1.45, 6, func(i: int) -> Dictionary:
		return {"cell": Emblem.SWORD, "at": _to + Vector3.UP * 0.35 * unit, "r": 1.25, "r2": 0.42, "turns": 0.6, "phase": TAU * i / 6.0, "climb": 1.05, "size": 0.52, "from": 0.2, "life": 1.12, "delay": i * 0.03},
		{"fill": 0.9, "solid": 0.45, "ease": 1.6, "close_in": 1.0, "leave": 0.16, "trim": _look.hot})
	_emblems(t, 1.95, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.SWORD, "at": _to + Vector3.UP * 1.12 * unit, "climb": 0.5, "size": 1.25, "from": 0.3, "life": 1.85},
		{"fill": 0.8, "solid": 0.4, "ease": 4.0, "enter": 0.26, "lift": 0.8 * unit, "halo": 1.2, "sheen_every": 0.8, "trim": _look.hot, "leave": 0.32})
	_beam(t - 0.05, 1.3, Beam.LIGHT, _to, 0.62, 3.6, {"color": _look.glow, "hot": _look.hot, "strength": 0.75, "falling": 0.0, "open_time": 0.14, "seed": _rng.randf()})
	_flare(t, _to + Vector3.UP * 1.1 * unit, 1.8, 0.4, _look.glow)
	_spatter(t, _chest(), 34, 5.4, _look.light)
	_streaks(t - 0.1, 1.6, 34, 0.9, Color("ff7a5a"))
	_rise(t + 0.2, 1.4)
	_light_hold = 1.6

## A song for the feet: it runs low and quick, and wings open behind the ally.
func _mazurka() -> void:
	_land_time = 0.95
	var t := _land_time
	_sing(3.2, true)
	var camera := get_viewport().get_camera_3d()
	var right := camera.global_basis.x if camera else Vector3.RIGHT
	for beat in 2:
		_emblems(t - 0.05 + beat * 0.12, 1.95 - beat * 0.12, 2, func(i: int) -> Dictionary:
			var side := 1.0 if i == 0 else -1.0
			return {"cell": Emblem.WING, "at": _to + right * side * (0.72 - 0.1 * beat) * unit + Vector3.UP * (1.2 - 0.22 * beat) * unit, "climb": 0.16, "size": 0.95 - 0.28 * beat, "from": 0.15, "lean": side * (-0.12 - 0.5 * beat), "life": 1.8 - beat * 0.12, "mirror": i == 1},
			{"fill": 0.6, "solid": 0.3, "ease": 3.0, "enter": 0.34, "lift": -0.45 * unit, "halo": 1.0, "trim": _look.hot, "sheen_every": 0.9, "leave": 0.4})
	_flare(t, _chest(), 1.4, 0.4, _look.glow)
	_star(t, _to + Vector3.UP * 0.15 * unit, 1.1, 0.5, _look.hot)
	_mist(t, _to, 9, 1.2, 0.65, Color("c8f4ee"), 0.4)
	# Feathers shaken loose.
	_sprites(t, 1.9, Sprite.LEAF, 20, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.3, 1.1) + Vector3.UP * _rng.randf_range(0.9, 1.9) * unit, "v": Vector3(_rng.randfn() * 0.6, _rng.randf_range(0.2, 1.1), _rng.randfn() * 0.6), "size": _rng.randf_range(0.05, 0.1), "life": _rng.randf_range(1.1, 1.7), "delay": _rng.randf_range(0.0, 0.2), "gravity": 0.9, "drag": 1.4, "spin": _rng.randf_range(-4, 4), "color": Color("d8fff8")}, {"soft": 0.05})
	_streaks(0.5, 1.8, 26, 0.9, _look.light)
	_rise(t + 0.2, 1.3)
	_light_hold = 1.5

## Gems of thought circle upward and give themselves to the mind, which catches fire.
func _acumen() -> void:
	_land_time = 1.15
	var t := _land_time
	var violet := Color("b04cff")
	_well_up(0.0, 2.9, 0.8)
	_emblems(0.05, 1.25, 3, func(i: int) -> Dictionary:
		return {"cell": Emblem.GEM, "at": _to + Vector3.UP * 0.1 * unit, "r": 1.25, "r2": 0.12, "turns": 1.35, "phase": TAU * i / 3.0, "climb": HEAD + 0.05, "size": 0.4, "from": 0.1, "life": 1.12, "bright": 1.15},
		{"fill": 0.95, "solid": 0.5, "ease": 1.25, "close_in": 1.0, "leave": 0.1, "trim": _look.hot, "halo": 1.1})
	var lines: Array[Dictionary] = []
	for thread in 3:
		var points := PackedVector3Array()
		for step in 49:
			var k := step / 48.0
			var gone := 1.0 - pow(1.0 - k, 1.25)
			var angle := TAU * thread / 3.0 + TAU * 1.35 * gone
			points.append(_to + Vector3(cos(angle), 0, sin(angle)) * lerpf(1.25, 0.12, smoothstep(0.0, 1.0, k)) * unit + Vector3.UP * (0.1 + (HEAD + 0.05) * gone) * unit)
		lines.append({"points": points, "width": 0.09 * unit, "delay": 0.0, "taper": 1.0})
	_ribbon(0.05, 1.6, Ribbon.THREAD, lines, {"color": violet, "hot": _look.hot, "draw_time": 1.55, "tail": 0.42, "strength": 1.1})
	# Blue fire without heat, about the feet and then all the way up.
	_mind_fire(0.2, 1.3, 7, 0.75, 0.62)
	_mind_fire(t, 1.5, 9, 0.62, 1.05)
	_emblems(t, 1.8, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.FLAME, "at": _to + Vector3.UP * (CROWN + 0.38) * unit, "climb": 0.22, "size": 0.62, "from": 0.2, "life": 1.7},
		{"fill": 0.85, "solid": 0.35, "ease": 3.0, "enter": 0.3, "lift": 0.4 * unit, "halo": 1.3, "trim": _look.hot, "sheen_every": 0.8, "leave": 0.4})
	_flare(t, _head(), 1.4, 0.38, violet)
	_star(t, _head(), 1.0, 0.5, _look.hot)
	_spatter(t, _head(), 26, 4.4, _look.light, 3.0)
	_beam(t - 0.03, 1.3, Beam.LIGHT, _to, 0.75, 4.0, {"color": _look.glow, "hot": _look.hot, "strength": 0.6, "falling": 0.0, "open_time": 0.2, "seed": _rng.randf()})
	_motes(t, _to, 34, 0.9, 1.6, violet.lightened(0.3))
	_rise(t + 0.25, 1.3)
	_light_hold = 1.7

## Life comes back in waves, each softer than the last: leaves of light rise with every one.
func _regen() -> void:
	_land_time = 0.55
	var gold := Color("ffe27a")
	_ground(0.0, 4.1, Ground.POOL, _to, 1.9, {"color": _look.glow, "hot": _look.hot, "strength": 0.6})
	for pair in 2:
		var lines: Array[Dictionary] = []
		for thread in 2:
			lines.append({"points": _helix(_to + Vector3.UP * 0.02 * unit, _to + Vector3.UP * 2.5 * unit, 0.88, 2.1, TAU * (thread * 0.5 + pair * 0.25)), "width": 0.07 * unit, "delay": thread * 0.15, "taper": 0.5})
		_ribbon(0.1 + 0.9 * pair, 2.7, Ribbon.THREAD, lines, {"color": _look.glow if pair == 0 else gold, "hot": _look.hot, "draw_time": 1.9, "tail": 0.4, "strength": 0.95})
	for wave in 3:
		var t := _land_time + wave * 0.92
		var weaker := 1.0 - 0.14 * wave
		_ground(t - 0.05, 1.1, Ground.POOL, _to, 2.0, {"color": _look.glow, "hot": _look.hot, "strength": 0.95 * weaker})
		_emblems(t - 0.1, 1.7, 7, func(i: int) -> Dictionary:
			return {"cell": Emblem.LEAF, "at": _to + Vector3.UP * 0.05 * unit, "r": 0.55, "r2": 0.98, "turns": 0.42, "phase": TAU * (i + wave * 0.5) / 7.0, "climb": _rng.randf_range(1.35, 2.0), "size": _rng.randf_range(0.17, 0.25), "from": 0.1, "lean": _rng.randf_range(-0.5, 0.5), "life": 1.45, "delay": _rng.randf_range(0.0, 0.18), "color": _look.glow if i % 3 else gold},
			{"fill": 0.95, "solid": 0.5, "ease": 1.7, "leave": 0.4, "trim": _look.hot, "halo": 1.0})
		_beam(t - 0.05, 1.0, Beam.LIGHT, _to, 0.7, 2.9, {"color": _look.glow, "hot": _look.hot, "strength": 0.5 * weaker, "falling": 0.0, "open_time": 0.3, "seed": _rng.randf()})
		_flare(t, _chest(), 1.35 * weaker, 0.6, _look.glow, false)
		_star(t, _chest() + _jitter(0.25), 0.95 * weaker, 0.6, _look.hot)
	_motes(0.1, _to, 80, 1.0, 3.8, _look.light)
	_glints(0.4, 3.3, 26, 1.0)
	_light_hold = 3.2


# --- For foes -----------------------------------------------------------------------------------------------------

## Time thickens: the sand runs out, and everything about the foe sinks and drags.
func _slow() -> void:
	_land_time = 0.8
	var t := _land_time
	var dusk := Color("6a4a8c")
	_sink_in(0.0, 3.5)
	_emblems(0.1, 3.0, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.HOURGLASS, "at": _to + Vector3.UP * (CROWN + 0.62) * unit, "climb": -0.22, "size": 0.78, "from": 1.9, "life": 2.9},
		{"fill": 0.6, "solid": 0.4, "enter": 0.45, "lift": 0.5 * unit, "halo": 0.9, "trim": Color("ffd98a"), "leave": 0.3})
	# Coils let down ever more slowly.
	for pair in 2:
		var lines: Array[Dictionary] = []
		for thread in 3:
			lines.append({"points": _helix(_to + Vector3.UP * 2.1 * unit, _to + Vector3.UP * 0.08 * unit, 0.86 + 0.16 * pair, 1.5, TAU * (thread / 3.0 + 0.16 * pair), false), "width": 0.12 * unit, "delay": thread * 0.12, "taper": 1.0})
		_ribbon(0.25 + pair * 0.75, 2.5 - 0.2 * pair, Ribbon.THREAD, lines, {"color": _look.glow if pair == 0 else dusk, "hot": _look.hot if pair == 0 else Color("c9a8e8"), "draw_time": 1.7 + 0.4 * pair, "tail": 0.6, "strength": 0.95})
	# Sand.
	_sprites(0.3, 2.9, Sprite.SPARK, 90, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.0, 0.75) + Vector3.UP * _rng.randf_range(1.3, 2.3) * unit, "v": Vector3(0, -0.25, 0), "size": _rng.randf_range(0.012, 0.022), "life": _rng.randf_range(0.9, 1.5), "delay": _rng.randf_range(0.0, 1.35), "gravity": 1.3, "drag": 0.8, "stretch": 0.6, "color": Color("ffcf80"), "bright": 1.4}, {"floor_y": _to.y + 0.03})
	for ring in 3:
		_orb(t + ring * 0.5, 0.75, Orb.BUBBLE, _chest(), 1.5, {"color": _look.glow, "hot": _look.hot, "bend": 0.09}, _shrink(0.45))
	_flare(t, _chest(), 1.3, 0.6, _look.glow, false)
	_smoke(t, _to, 6, 0.9, dusk.darkened(0.55), 0.32, 2.0)
	_fall(t + 0.1, 1.7)
	_light_hold = 2.0

## Needles of current run all over the foe and hold it fast.
func _paralyze() -> void:
	_land_time = 0.4
	var t := _land_time
	var violet := Color("9a4cff")
	_sink_in(0.0, 2.9)
	_draw_in(0.0, t, _chest(), 1.8, 26, _look.light)
	_bolts(t - 0.03, 0.4, [_stroke(_to + Vector3(0.5, 4.6, -0.3) * unit, _chest(), 0.2, 0.0, 5)], 1.0, 0.03)
	for spark in 4: _arc(0.08 * spark, _chest() + _spoke(spark, 4, 2.1) + Vector3.UP * _rng.randf_range(0.3, 1.4) * unit, _chest(), 0.09, _look.glow, 2)
	_flare(t, _chest(), 2.0, 0.35, _look.glow)
	_spatter(t, _chest(), 40, 6.0, _look.light)
	_ground_sparks(t, 7, 1.5)
	# Fetters of lightning, drawn anew again and again.
	for flash in 11:
		var when := t + flash * 0.2
		var ebb := 1.0 - 0.45 * flash / 11.0
		var lines: Array[Dictionary] = []
		for band in 3:
			if (band + flash) % 3 == 2 and flash > 2: continue
			lines.append(_fetter(_to + Vector3.UP * [0.28, 0.75, 1.2][band] * unit, [0.62, 0.7, 0.55][band], 0.11 * ebb))
		_ribbon(when, 0.34, Ribbon.BOLT, lines, {"color": _look.glow if flash % 4 != 3 else violet, "hot": _look.hot, "strength": 1.1 * ebb, "draw_time": 0.05, "seed": _rng.randf()})
		for spark in 2:
			var a := _on_body()
			var b := _on_body()
			_arc(when + 0.05 + spark * 0.07, a, b, 0.055, _look.glow if (spark + flash) % 3 else violet, 1)
		if flash % 2 == 0:
			var burst := _on_body()
			_flare(when, burst, 0.55, 0.2, _look.glow)
			_spatter(when, burst, 9, 3.4, _look.light)
		if flash in [4, 8]: _ground_sparks(when, 4, 1.15)
	_glints(t, 2.2, 16, 0.75)
	_fall(t + 0.25, 1.6)
	_light_hold = 2.2
	_shake = 0.03

## Foul bubbles well up out of the ground, and death shows its face in the fumes.
func _poison() -> void:
	_land_time = 0.8
	var t := _land_time
	var purple := Color("8a2fd0")
	# Rot creeping out over the ground in veins.
	_ground(0.0, 3.5, Ground.FROST, _to, 1.55, {"color": Color("1a2e06"), "pale": Color("55801a"), "hot": _look.glow, "seed": _rng.randf()})
	_ground(0.1, 3.2, Ground.POOL, _to, 1.8, {"color": purple, "hot": purple, "strength": 0.7})
	_fumes(0.1, 2.9, 10, 0.95, Color("4c7a14", 0.6), 0.8)
	_fumes(0.35, 2.7, 9, 0.7, Color("4a1a70", 0.65), 0.85)
	_emblems(0.1, 3.3, 34, func(i: int) -> Dictionary:
		var own := _rng.randf_range(0.9, 1.6)
		return {"cell": Emblem.BUBBLE, "at": _to + _around(0.15, 0.95), "r": 0.0, "r2": _rng.randf_range(0.05, 0.25), "turns": _rng.randf_range(-0.8, 0.8), "phase": _rng.randf() * TAU, "climb": _rng.randf_range(0.7, 2.0), "size": _rng.randf_range(0.07, 0.24), "from": 0.1, "life": own, "delay": _rng.randf_range(0.0, 3.2 - own) * sqrt(_rng.randf()), "color": _look.glow if i % 3 else purple},
		{"enter": 0.25})
	_emblems(t, 2.2, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.SKULL, "at": _to + Vector3.UP * 0.95 * unit, "climb": 0.95, "size": 0.72, "from": 0.35, "life": 2.1},
		{"fill": 0.75, "solid": 0.5, "ease": 2.4, "enter": 0.4, "lift": 0.9 * unit, "halo": 1.3, "trim": Color("240838"), "leave": 0.5})
	_flare(t, _chest(), 1.4, 0.5, _look.glow, false)
	_drops(t, 1.4, 26, func(_i: int) -> Dictionary:
		var out := Vector3(_rng.randfn() * 0.6, absf(_rng.randfn()) * 0.6 + 0.6, _rng.randfn() * 0.6).normalized()
		return {"at": _chest(), "v": out * _rng.randf_range(1.4, 3.6), "size": _rng.randf_range(0.025, 0.06), "life": _rng.randf_range(0.7, 1.2), "gravity": 8.0, "color": _look.glow})
	_motes(0.4, _to, 30, 0.9, 2.6, _look.light)
	_fall(t + 0.3, 1.6)
	_light_hold = 2.2

## A black star swallows the foe, is crushed flat and leaves its weight behind.
func _gravity() -> void:
	_land_time = 1.05
	var t := _land_time
	_sink_in(0.0, 3.4)
	_draw_in(0.0, 0.95, _chest(), 2.6, 60, _look.light)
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
	for pull in 3:
		_orb(0.1 + pull * 0.26, 0.55, Orb.BUBBLE, high, 2.5, {"color": _look.glow, "hot": _look.hot, "bend": 0.12}, _shrink(0.45))
	_ground(t, 2.3, Ground.CRACKS, _to, 1.9, {"color": _look.glow, "hot": _look.hot, "strength": 1.4, "plates": 1.0, "seed": _rng.randf()})
	_flare(t, low, 2.2, 0.35, _look.glow, false)
	_mist(t, _to, 14, 1.3, 0.75, Color("6a5c86"), 0.75)
	_rubble(t, 1.3, 26, func(_i: int) -> Dictionary:
		var out := _around(1.0, 1.0).normalized()
		return {"at": _to + out * _rng.randf_range(0.5, 1.0) * unit + Vector3.UP * 0.1 * unit, "v": out * _rng.randf_range(0.6, 2.2) + Vector3.UP * _rng.randf_range(1.0, 3.2), "size": _rng.randf_range(0.03, 0.1), "life": _rng.randf_range(0.8, 1.25), "gravity": 14.0, "spin": _rng.randf_range(3, 9)})
	# The weight that stays: the very air comes down in bars.
	for press in 3:
		var when := t + 0.12 + press * 0.42
		_pressing(when, 0.75, 9, 0.95)
		_ground(when + 0.16, 0.6, Ground.POOL, _to, 1.7, {"color": _look.glow, "hot": _look.hot, "strength": 0.8})
	_sprites(t + 0.1, 1.8, Sprite.SPARK, 60, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.1, 1.15) + Vector3.UP * _rng.randf_range(1.8, 2.8) * unit, "v": Vector3(0, -4.5, 0), "size": _rng.randf_range(0.016, 0.03), "life": _rng.randf_range(0.35, 0.55), "delay": _rng.randf_range(0.0, 1.2), "gravity": 6.0, "stretch": 0.9, "color": _look.light, "bright": 1.3}, {"floor_y": _to.y + 0.03})
	_fall(t + 0.1, 0.75, 1.5)
	_fall(t + 0.7, 0.75, 1.5)
	_light_hold = 1.8
	_shake = 0.09

## An eye opens before the foe; the dark comes over it from both sides and it shuts.
func _blind() -> void:
	_land_time = 1.0
	var t := _land_time
	_sink_in(0.0, 3.2)
	_emblems(0.1, 1.55, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.EYE, "at": _head() + Vector3.UP * 0.05 * unit, "size": 0.95, "from": 0.3, "life": 1.3},
		{"fill": 0.75, "solid": 0.6, "enter": 0.3, "lift": 1.1 * unit, "halo": 1.3, "trim": _look.hot, "shut_at": t - 0.24, "leave": 0.12})
	# Smoke streams in from far round and closes about the head.
	_sprites(0.1, 1.4, Sprite.GAS, 22, func(i: int) -> Dictionary:
		var out := _spoke(i, 22, 1.9) + Vector3.UP * _rng.randf_range(-0.5, 0.6) * unit
		var round_way := Vector3(-out.z, 0, out.x) * 0.55
		return {"at": _head() + out, "v": (-out * 1.45 + round_way) / unit, "size": _rng.randf_range(0.3, 0.5), "life": _rng.randf_range(0.85, 1.1), "delay": _rng.randf_range(0.0, 0.25), "drag": 0.7, "grow": 0.8, "spin": 0.8, "color": Color(0.055, 0.015, 0.09, 0.85)},
		_shadow_fire({"sheet": Kit.PUFF, "frames": Vector2(6, 58), "heat": 0.0}))
	_sprites(t - 0.25, 2.3, Sprite.GAS, 12, func(i: int) -> Dictionary:
		var out := _spoke(i, 12, 0.3)
		return {"at": _head() + out + Vector3.UP * _rng.randf_range(-0.12, 0.2) * unit, "v": Vector3(-out.z, 0, out.x) * 0.9 + Vector3.UP * 0.06, "size": _rng.randf_range(0.36, 0.5), "life": _rng.randf_range(1.5, 2.1), "delay": _rng.randf_range(0.0, 0.25), "drag": 0.6, "grow": 1.35, "spin": 0.7, "color": Color(0.03, 0.008, 0.055, 0.95)},
		{"sheet": Kit.PUFF, "frames": Vector2(6, 60), "heat": 0.0, "lift": 0.35 * unit})
	# A blindfold wound of the dark itself.
	var lines: Array[Dictionary] = []
	for thread in 3:
		var points := PackedVector3Array()
		var phase := TAU * thread / 3.0
		for step in 49:
			var k := step / 48.0
			var angle := phase + TAU * 1.9 * k
			points.append(_head() + Vector3(cos(angle), 0, sin(angle)) * lerpf(0.85, 0.4, 1.0 - pow(1.0 - k, 2.4)) * unit + Vector3.UP * (0.45 * pow(1.0 - k, 1.5) * sin(phase + 1.0) + 0.1 * (thread - 1)) * unit)
		lines.append({"points": points, "width": 0.11 * unit, "delay": thread * 0.07, "taper": 0.8, "root": 0.3})
	_ribbon(0.35, 2.3, Ribbon.TENDRIL, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": 0.65, "seed": _rng.randf()})
	_flare(t, _head(), 1.3, 0.35, _look.glow)
	_orb(t, 0.5, Orb.BUBBLE, _head(), 1.4, {"color": _look.glow, "hot": _look.hot}, _shrink(0.3))
	_motes(t, _to, 24, 0.9, 1.7, _look.light)
	_fall(t + 0.2, 1.5)
	_light_hold = 1.4

## The gem of the foe's magic is drawn out, loses its color and breaks.
func _fade() -> void:
	_land_time = 1.15
	var t := _land_time
	var middle := _to + Vector3.UP * 1.35 * unit
	_sink_in(0.0, 3.3)
	# Its power is drawn out of the body into the gem...
	_draw_in(0.05, 0.75, middle, 1.2, 40, _look.light)
	_streaks(0.05, 1.0, 40, 0.7, _look.light)
	_mind_fire(0.05, 1.05, 8, 0.6, 0.75)
	_emblems(0.15, 2.5, 1, func(_i: int) -> Dictionary:
		return {"cell": Emblem.GEM, "at": middle, "climb": 0.12, "size": 0.95, "from": 0.2, "life": 2.0},
		{"fill": 0.9, "solid": 0.45, "enter": 0.35, "lift": 1.15 * unit, "halo": 1.0, "trim": _look.hot, "drain": 1.0, "shatter": 1.0, "crack_at": 0.5, "room": 2.0, "sheen_every": 0.75})
	_flare(0.3, middle, 1.3, 0.4, _look.glow, false)
	# ...and with it runs away into the ground.
	var ash := Color("a8b0c4")
	_flare(t, middle, 1.5, 0.3, ash)
	_spatter(t, middle, 34, 4.2, ash, 7.0)
	_sprites(t, 1.6, Sprite.GLINT, 26, func(_i: int) -> Dictionary:
		var out := Vector3(_rng.randfn(), _rng.randfn() * 0.8, _rng.randfn()).normalized()
		return {"at": middle + out * 0.25 * unit, "v": out * _rng.randf_range(0.6, 2.0), "size": _rng.randf_range(0.06, 0.16), "life": _rng.randf_range(0.7, 1.4), "gravity": 2.2, "drag": 1.2, "color": ash, "bright": 1.1})
	var lines: Array[Dictionary] = []
	for thread in 5:
		lines.append({"points": _helix(_to + Vector3.UP * 1.5 * unit, _to + Vector3.UP * 0.04 * unit, 0.72, 0.9, TAU * thread / 5.0), "width": 0.07 * unit, "delay": thread * 0.1, "taper": 0.3})
	_ribbon(t - 0.1, 1.7, Ribbon.THREAD, lines, {"color": _look.glow.lerp(ash, 0.5), "hot": Color("dfe6f4"), "draw_time": 1.05, "tail": 0.5, "strength": 0.85})
	_smoke(t, _chest(), 9, 0.55, Color("565d70"), 0.55, 1.7)
	_ground(t, 1.8, Ground.POOL, _to, 1.8, {"color": ash.darkened(0.3), "hot": ash, "strength": 0.6})
	_fall(t + 0.15, 1.5)
	_light_hold = 1.0


# --- What they are made of ----------------------------------------------------------------------------------------

func _chest() -> Vector3: return _to + Vector3.UP * 0.75 * unit
func _head() -> Vector3: return _to + Vector3.UP * HEAD * unit

## A point on the skin of the one struck, about.
func _on_body() -> Vector3:
	var angle := _rng.randf() * TAU
	var up := _rng.randf_range(0.1, 1.4)
	return _to + Vector3(cos(angle), 0, sin(angle)) * 0.42 * sin(clampf(up / 1.5, 0.1, 0.95) * PI) * unit + Vector3.UP * up * unit

## Signs flown by fx_emblem. `each` gives a sign's cell, at, size, life, and if need be delay, r and r2 (its distance from
## `at` at first and in the end), turns, phase, climb, lean, from (times its size as it comes in), mirror, color, bright.
func _emblems(t: float, life: float, count: int, each: Callable, options := {}) -> void:
	var cloud := MultiMesh.new()
	cloud.transform_format = MultiMesh.TRANSFORM_3D
	cloud.use_colors = true
	cloud.use_custom_data = true
	cloud.mesh = Kit.sheet() if options.get("facing", 0.0) > 0.0 else Kit.quad()
	cloud.instance_count = count
	for index in count:
		var one: Dictionary = each.call(index)
		cloud.set_instance_transform(index, Transform3D(Basis(Vector3(one.get("r", 0.0) * unit, one.get("r2", 0.0) * unit, one.get("turns", 0.0)),
			Vector3(one.size * unit, one.life, one.get("delay", 0.0)), Vector3(one.get("climb", 0.0) * unit, one.get("phase", 0.0), one.get("lean", 0.0))), one.at))
		cloud.set_instance_color(index, one.get("color", _look.glow))
		cloud.set_instance_custom_data(index, Color(one.cell, _rng.randf(), one.get("from", 0.4), one.get("bright", 1.0) * (-1.0 if one.get("mirror", false) else 1.0)))
	cloud.custom_aabb = AABB(_to - Vector3.ONE * 5.0 * unit, Vector3.ONE * 10.0 * unit)
	if not options.has("hot"): options.hot = _look.hot
	var node := _part(t, life, cloud, Kit.EMBLEM, options)
	node.material_override.render_priority = 3 if options.get("lift", 0.0) > 0.0 else 1

## Soft light on the ground and rising from it, under every blessing.
func _well_up(t: float, life: float, strength: float) -> void:
	_ground(t, life, Ground.POOL, _to, 1.8, {"color": _look.glow, "hot": _look.hot, "strength": strength})
	var aura := _part(t, minf(life, 1.9), Kit.cylinder(), Kit.AURA, {"color": _look.glow, "hot": _look.hot, "seed": _rng.randf(), "gather": minf(life, 1.9) - 0.55, "strength": 0.8, "stroke_life": 0.7, "inked": 0.0})
	aura.position = _to
	aura.scale = Vector3(0.95, 1.9, 0.95) * unit
	aura.extra_cull_margin = unit
	_motes(t + 0.1, _to, 26, 0.95, life - 0.1, _look.light)

## The same for a curse: a dull stain, and thin smoke.
func _sink_in(t: float, life: float, vapor := Color("1c1428")) -> void:
	_ground(t, life, Ground.POOL, _to, 1.75, {"color": _look.glow, "hot": _look.glow, "strength": 0.55})
	_smoke(t + 0.1, _to, 6, 0.8, vapor, 0.42, 1.5)

## Arrowheads rising past the ally: what this does is upward.
func _rise(t: float, life: float, climb := 1.35) -> void:
	_emblems(t, life + 0.2, 3, func(i: int) -> Dictionary:
		return {"cell": Emblem.CHEVRON, "at": _to + Vector3.UP * 0.25 * unit, "r": 0.92, "r2": 0.92, "turns": 0.0, "phase": _to_side() + TAU * i / 3.0, "climb": climb, "size": 0.2, "from": 0.4, "life": life, "delay": i * 0.06},
		{"fill": 1.0, "solid": 0.5, "ease": 2.0, "leave": 0.45, "halo": 1.0})

## The other way round, for the foe.
func _fall(t: float, life: float, drop := 1.25) -> void:
	_emblems(t, life + 0.2, 3, func(i: int) -> Dictionary:
		return {"cell": Emblem.CHEVRON, "at": _to + Vector3.UP * 1.6 * unit, "r": 0.92, "r2": 0.92, "turns": 0.0, "phase": _to_side() + TAU * i / 3.0, "climb": -drop, "size": 0.2, "from": 0.4, "lean": PI, "life": life, "delay": i * 0.06},
		{"fill": 1.0, "solid": 0.5, "ease": 1.6, "leave": 0.45, "halo": 1.0})

## The way round a unit that lies to the right of the picture.
func _to_side() -> float:
	var camera := get_viewport().get_camera_3d()
	return atan2(camera.global_basis.x.z, camera.global_basis.x.x) + 0.15 if camera else 0.0

## A song: its five lines wind round the ally, clef first, and the notes ride on them.
func _sing(life: float, low := false) -> void:
	_well_up(0.0, life - 0.4, 0.75)
	var turns := 2.0 if low else 1.65
	var top := 0.95 if low else 1.65
	for voice in 2:
		var wide := 0.21 if voice == 0 else 0.13
		var r := 1.12 if voice == 0 else 1.38
		var points := PackedVector3Array()
		var phase := _to_side() - 0.9 + PI * voice
		for step in 97:
			var k := step / 96.0
			var angle := phase - TAU * turns * k
			points.append(_to + Vector3(cos(angle), 0, sin(angle)) * r * (1.0 - 0.18 * k) * unit + Vector3.UP * (0.22 + top * k * k * (3.0 - 2.0 * k) * (1.0 if voice == 0 else 0.8)) * unit)
		var node := _part(0.05 + voice * 0.2, life - 0.25, Kit.band(points, wide * unit), Kit.STAFF, {"color": _look.glow, "hot": _look.hot, "draw_time": life * (0.52 if low else 0.6), "tail": 0.62, "seed": _rng.randf(), "strength": 1.0 - 0.3 * voice, "wave": 0.07 * unit})
		node.extra_cull_margin = unit
		node.material_override.render_priority = 1
	# The notes keep pace with the band; some let go of it and float up.
	_emblems(0.1, life, 11, func(i: int) -> Dictionary:
		var k := i / 11.0
		return {"cell": Emblem.CLEF if i == 0 else [Emblem.NOTE, Emblem.NOTES][i % 2], "at": _to + Vector3.UP * (0.28 + top * 0.25 * k) * unit, "r": 1.16, "r2": 0.98, "turns": -turns * 0.8, "phase": _to_side() - 0.9 - 0.9 * k, "climb": top * _rng.randf_range(0.75, 1.15), "size": 0.42 if i == 0 else _rng.randf_range(0.2, 0.29), "from": 0.2, "lean": _rng.randf_range(-0.2, 0.2), "life": life * 0.72, "delay": life * 0.24 * k},
		{"fill": 1.0, "solid": 0.75, "ease": 1.15, "enter": 0.2, "leave": 0.3, "halo": 0.9})
	_emblems(0.6, life - 0.6, 10, func(i: int) -> Dictionary:
		return {"cell": Emblem.NOTE if i % 3 else Emblem.NOTES, "at": _to + Vector3.UP * _rng.randf_range(0.2, 0.9) * unit, "r": _rng.randf_range(0.7, 1.0), "r2": _rng.randf_range(1.2, 1.7), "turns": _rng.randf_range(-0.35, -0.1), "phase": TAU * i / 10.0, "climb": _rng.randf_range(1.0, 1.7), "size": _rng.randf_range(0.12, 0.2), "from": 0.2, "lean": _rng.randf_range(-0.35, 0.35), "life": 1.35, "delay": _rng.randf_range(0.0, life - 2.0), "color": _look.light},
		{"fill": 1.0, "solid": 0.6, "ease": 1.4, "leave": 0.4})
	_glints(0.3, life - 0.8, 18, 1.2)

func _glints(t: float, life: float, count: int, spread: float) -> void:
	_sprites(t, life + 0.1, Sprite.GLINT, count, func(_i: int) -> Dictionary:
		return {"at": _to + _around(0.25, spread) + Vector3.UP * _rng.randf_range(0.1, 1.9) * unit, "v": Vector3.UP * 0.35, "size": _rng.randf_range(0.1, 0.27), "life": _rng.randf_range(0.35, 0.65), "delay": _rng.randf_range(0.0, maxf(life - 0.65, 0.0)), "color": _look.hot, "bright": 1.2})

## Light shot straight upward.
func _streaks(t: float, life: float, count: int, spread: float, color: Color) -> void:
	_sprites(t, life, Sprite.SPARK, count, func(_i: int) -> Dictionary:
		var own := _rng.randf_range(0.3, 0.55)
		return {"at": _to + _around(0.35, spread) + Vector3.UP * _rng.randf_range(0.0, 0.5) * unit, "v": Vector3.UP * _rng.randf_range(2.6, 5.2), "size": _rng.randf_range(0.016, 0.032), "life": own, "delay": _rng.randf_range(0.0, life - own), "stretch": 1.3, "color": color, "bright": 1.5})

## A circle through the air, tipped by `tilt` toward `lean_way`, gone round `turns` times.
func _orbit(at: Vector3, r: float, tilt: float, start: float, lean_way: float, turns: float) -> PackedVector3Array:
	var basis_of := Basis(Vector3(cos(lean_way), 0, sin(lean_way)), tilt)
	var points := PackedVector3Array()
	for step in 73:
		var k := step / 72.0
		var angle := start + TAU * turns * k
		points.append(at + basis_of * Vector3(cos(angle), 0, sin(angle)) * r * unit * lerpf(1.1, 0.85, k) + Vector3.UP * lerpf(-0.25, 0.35, k) * unit)
	return points

## Magic burning blue and violet about the feet.
func _mind_fire(t: float, life: float, count: int, r: float, size: float) -> void:
	_sprites(t, life + 0.3, Sprite.FIRE, count, func(i: int) -> Dictionary:
		var foot := _to + _spoke(i, count, r)
		foot.y = _height(foot)
		return {"at": foot, "size": size * _rng.randf_range(0.7, 1.1), "life": life * _rng.randf_range(0.8, 1.05), "delay": _rng.randf_range(0.0, 0.2)},
		{"upright": 1.0, "soft": 0.1, "lift": 0.0, "soot": Vector3(0.03, 0.03, 0.12), "heat_low": _look.glow.darkened(0.15), "heat_mid": _look.glow.lerp(_look.hot, 0.35), "heat_high": _look.hot})
	_parts.back().node.material_override.render_priority = 0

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

func _ground_sparks(t: float, count: int, size: float) -> void:
	for index in count:
		var end := _to + _spoke(index, count, size * _rng.randf_range(0.7, 1.1))
		end.y = _height(end) + 0.06 * unit
		_arc(t + _rng.randf_range(0.0, 0.07), _to + Vector3.UP * 0.12 * unit, end, 0.06, _look.glow, 1)

## Bars of shadow and light driven into the ground.
func _pressing(t: float, life: float, count: int, r: float) -> void:
	var lines: Array[Dictionary] = []
	for index in count:
		var foot := _to + _spoke(index, count, r)
		foot.y = _height(foot)
		var points := PackedVector3Array()
		for step in 9: points.append(foot + Vector3.UP * lerpf(2.7, 0.0, step / 8.0) * unit)
		lines.append({"points": points, "width": _rng.randf_range(0.07, 0.13) * unit, "delay": _rng.randf_range(0.0, 0.14), "taper": 1.0})
	_ribbon(t, life, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": 0.34, "tail": 0.7, "strength": 1.0})

## Closes from all of its size down to `end` of it.
func _shrink(end: float) -> Callable:
	return func(node: Node3D, k: float) -> void: node.scale = node.get_meta("size") * lerpf(1.0, end, k * k * (3.0 - 2.0 * k))
