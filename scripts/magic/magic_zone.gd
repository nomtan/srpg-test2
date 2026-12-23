extends "res://scripts/magic/magic_fx.gd"
## Opens an element's domain on the ground (the spell_book.gd spells with a "zone"): "self" round the caster,
## "placed" round an orb of the element set down at the target, both alike under a dome of light. The magic circle written
## into the ground goes once the dome is up. It stands for `hold` seconds and closes.
## `landed` comes as it has opened, `pulsed` with every later wave that runs through it: both are its blows.
## Built from the parts of magic_fx.gd. What must stand the whole time has shaders of its own (fx_zone, fx_curtain,
## fx_core); all else is breathed out anew every second, so that a domain can be closed early at any time.

signal pulsed

enum Element {FIRE, ICE, THUNDER, EARTH, WATER, WIND, LIGHT, DARK, HEAL}
## How long a domain stands out in the field, and as the single blow it is in the turn-based battles (s).
const HOLD := 10.0
const BRIEF := 3.4
## Seconds between its waves.
const BEAT := 2.0
const OPEN := 0.5
const CLOSE := 0.8
const BREATH := 1.0
## Height of the orb's middle over the ground and its radius.
const ORB_HEIGHT := 1.4
const ORB_SIZE := 0.95
## The sheet on the ground is this much larger than the domain (BORDER in fx_zone.gdshader).
const SHEET := 1.0 / 0.88
## How the light over a domain moves, the same for every element: how fast it climbs and how it turns (turns a second).
const FLOW := 0.05
const DRIFT := 0.008
## How many of the streaks of light running over the dome are drawn (1 is all), and how strongly they show: as faint in every element as it is in the dark's.
const STREAM_SHARE := 0.5
const STREAMS := {"fire": 0.62, "ice": 0.31, "thunder": 0.44, "earth": 0.76, "water": 0.58, "wind": 0.6, "light": 0.54, "dark": 1.0, "heal": 0.6}
## Per element: its number in the shader, the light standing over it (fx_curtain) and its orb (fx_core).
const LOOKS := {
	"fire": {"element": Element.FIRE, "curtain": {"grain": 8.0, "cover": 0.2}, "core": {"vein": Color("2a0602"), "flow": 0.2}},
	"ice": {"element": Element.ICE, "curtain": {"grain": 11.0, "shards": 0.9}, "core": {"vein": Color("0c3560"), "flow": 0.03, "veins": 0.6}},
	"thunder": {"element": Element.THUNDER, "curtain": {"grain": 13.0, "shards": 0.6}, "core": {"vein": Color("0a0838"), "flow": 0.4, "flicker": 0.3}},
	"earth": {"element": Element.EARTH, "curtain": {"grain": 7.0, "cover": 0.35, "strength": 0.8}, "core": {"vein": Color("241206"), "flow": 0.04, "veins": 1.0}},
	"water": {"element": Element.WATER, "curtain": {"grain": 9.0, "cover": 0.3}, "core": {"vein": Color("06204e"), "flow": 0.14, "veins": 0.65}},
	"wind": {"element": Element.WIND, "curtain": {"grain": 5.0, "strength": 0.85}, "core": {"vein": Color("0a4a40"), "flow": 0.5, "veins": 0.6}},
	"light": {"element": Element.LIGHT, "curtain": {"grain": 12.0}, "core": {"vein": Color("8a5208"), "flow": 0.06, "veins": 0.45}},
	"dark": {"element": Element.DARK, "curtain": {"grain": 7.0, "cover": 0.95}, "core": {"vein": Color("05000a"), "flow": 0.16, "veins": 1.0, "hollow": 1.0}},
	"heal": {"element": Element.HEAL, "curtain": {"grain": 8.0}, "core": {"vein": Color("0a4a1e"), "flow": 0.08, "veins": 0.6}},
}

## Turned off for now, both ready to come back by setting them to true (F and R switch them on the magic_fx_stage):
## what lies on the ground inside the border (the element's pattern and the magic circle), and what the element
## sends up in the domain (flames, ice, rocks, water, bolts, tendrils and the like).
## The border, the dome, the orb and the waves running outward are always there.
static var show_floor := false
static var show_element := false

var hold := HOLD
var _placed := false
var _hub: Vector3
var _opens := 0.0
var _end := 0.0
var _next_breath := 0.0
var _next_beat := 0.0
var _closing := false
## The parts that stand until the domain closes.
var _standing: Array[Dictionary] = []


## Opens `zone_spell`'s domain round the ground point `to`, `reach` meters wide; a placed one's orb flies there from `from`.
static func deploy(parent: Node, zone_spell: Dictionary, from: Vector3, to: Vector3, reach: float, ground_height := Callable(), size := 1.0, seconds := HOLD) -> Node3D:
	var fx = _prepare(new(), parent, zone_spell, from, to, reach, ground_height, size)
	fx.name = "MagicZone"
	fx.hold = seconds
	fx._open()
	return fx

## Closes the domain now, or drops it if it has not opened yet.
func dismiss() -> void:
	if _closing: return
	_closing = true
	if _time < _land_time:
		queue_free()
		return
	if _end - _time <= CLOSE: return
	_end = _time + CLOSE
	_last = _end
	for part in _standing:
		var age: float = _time - part.born
		part.life = age + CLOSE
		part.material.set_shader_parameter("life", part.life)
		part.material.set_shader_parameter("break_at", age)
		part.material.set_shader_parameter("sink_at", age)

func is_closing() -> bool:
	return _closing or _time >= _end - CLOSE

func _process(delta: float) -> void:
	super._process(delta)
	if is_queued_for_deletion() or is_closing(): return
	if has_landed and _time >= _next_breath:
		_next_breath = _time + BREATH
		_breathe(_time)
	if has_landed and _time >= _next_beat:
		_next_beat += BEAT
		_surge(_time)
		pulsed.emit()

## A steady light in the domain, brighter with every wave.
func _shine() -> void:
	_light.position = _hub
	var opened := smoothstep(_opens, _opens + OPEN, _time) * (1.0 - smoothstep(_end - CLOSE, _end, _time))
	var after := _time - _land_time
	var wave := exp(-fposmod(after, BEAT) * 3.0) if after >= 0.0 else 0.0
	var tremble := 0.9 + 0.1 * sin(_time * 13.0) * sin(_time * 7.3)
	if spell.element == "thunder": tremble = 0.7 + 0.3 * sin(_time * 47.0) * sin(_time * 31.0)
	_light.light_energy = (1.3 + 1.1 * wave + 3.0 * exp(-maxf(after, 0.0) * 5.0)) * opened * tremble


# --- Opening ------------------------------------------------------------------------------------------------------

func _open() -> void:
	_placed = spell.zone == "placed"
	_to.y = _height(_to) if ground.is_valid() else _to.y
	_hub = _to + Vector3.UP * (ORB_HEIGHT if _placed else 1.2) * unit
	if _placed:
		_opens = clampf(_from.distance_to(_hub) / (SPEED * unit), 0.3, 0.7)
		_land_time = _opens + 0.4
	else:
		_land_time = 0.45
	_end = _land_time + hold
	_next_breath = _land_time
	_next_beat = _land_time + BEAT
	_domain()
	if _placed: _set_orb()
	else:
		_flare(0.02, _hub, 1.9, 0.35, _look.glow)
		_spatter(0.02, _hub, 40, 6.5, _look.light)
	_raise_dome()
	_raise_element()
	_stage(DIM.heal if SpellBook.heals(spell) else 0.36, 0.0 if SpellBook.heals(spell) else 0.05)
	# The scene is dark for the opening alone: what bends it must not stay so.
	for part in _standing: part.material.set_shader_parameter("dimmed", 0.0)
	_begin()
	_last = _end

func _look_with(more: Dictionary) -> Dictionary:
	var parameters := {"color": _look.glow, "hot": _look.hot, "seed": _rng.randf(), "open_time": OPEN, "close_time": CLOSE}
	parameters.merge(more, true)
	return parameters

## A part that stands from `t` until the domain closes.
func _stand(t: float, mesh: Resource, shader: Shader, parameters: Dictionary, move := Callable()) -> GeometryInstance3D:
	var node := _part(t, _end - t, mesh, shader, parameters, move)
	_standing.append(_parts.back())
	return node

func _domain() -> void:
	var look: Dictionary = LOOKS[spell.element]
	var node := _stand(_opens, Kit.drape(_to, _reach * SHEET, ground), Kit.ZONE, _look_with({"element": look.element, "lift": 0.3 * unit,
		"first_beat": _land_time - _opens, "beat": BEAT, "floor_amount": 1.0 if show_floor else 0.0}))
	node.position = _to
	node.material_override.render_priority = -3
	var curtain := _look_with(look.curtain)
	curtain.merge({"flow": FLOW, "drift": DRIFT})
	curtain.tall = 1.25 * unit
	node = _stand(_opens, Kit.curtain(_to, _reach, ground), Kit.CURTAIN, curtain)
	node.position = _to
	node.extra_cull_margin = 3.0 * unit
	_ground(_opens, 0.7, Ground.SHOCK, _to, _reach * 1.5, {"color": _look.glow, "hot": _look.hot, "strength": 1.1})
	_sprites(_opens, 1.0, Sprite.SPARK, 44, func(i: int) -> Dictionary:
		return {"at": _on_rim(i, 44), "v": Vector3.UP * _rng.randf_range(1.5, 4.5), "size": 0.024, "life": _rng.randf_range(0.3, 0.7), "delay": 0.2 + _rng.randf_range(0.0, 0.15), "stretch": 2.4, "color": _look.light, "bright": 1.3})

## Light shoots up from the middle and comes down all round as a dome.
func _raise_dome() -> void:
	var look := _look_with(LOOKS[spell.element].curtain)
	look.merge({"dome": true, "stream": STREAMS[spell.element], "share": STREAM_SHARE, "grain": look.grain + 3.0, "flow": -FLOW * 0.6 - 0.08, "drift": DRIFT, "cover": look.cover * 0.6 if look.has("cover") else 0.1}, true)
	var node := _stand(_opens, Kit.dome(), Kit.CURTAIN, look)
	node.position = _to
	node.scale = Vector3(_reach, minf(_reach * 0.78, 3.9 * unit), _reach)
	var lines: Array[Dictionary] = []
	var top := node.scale.y
	var count := roundi(14 * STREAM_SHARE)
	for index in count:
		var out := _spoke(index, count, 1.0).normalized()
		var points := PackedVector3Array()
		for step in 25:
			var angle := PI * 0.5 * step / 24.0
			points.append(_to + out * sin(angle) * _reach + Vector3.UP * cos(angle) * top)
		lines.append({"points": points, "width": _rng.randf_range(0.04, 0.09) * unit, "delay": _rng.randf_range(0.0, 0.12), "taper": 0.6})
	_ribbon(_opens + 0.05, 0.95, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": 0.7, "tail": 0.5, "strength": 0.9 * STREAMS[spell.element], "inked": 0.0})

## The seed of the orb flies from the staff, stops over its place and swells; the domain pours down from it.
func _set_orb() -> void:
	var core := _look_with(LOOKS[spell.element].core)
	core.merge({"first_beat": _land_time, "beat": BEAT})
	var rise := Vector3.UP * minf(_from.distance_to(_hub) * 0.18, 1.6) * unit
	var node := _stand(0.0, Kit.quad(), Kit.CORE, core, func(orb: Node3D, _k: float) -> void:
		var way := clampf(_time / _opens, 0.0, 1.0)
		orb.position = _from.lerp(_hub, way) + rise * sin(way * PI)
		if way >= 1.0: orb.position += Vector3.UP * sin((_time - _opens) * 1.5) * 0.09 * unit
		var grown := clampf((_time - _opens) / 0.42, 0.0, 1.0)
		var swell := 1.0 - pow(1.0 - grown, 3.0) + 0.22 * sin(grown * PI)
		orb.scale = Vector3.ONE * ORB_SIZE * unit * lerpf(0.26, 1.0, swell) * (1.0 + 0.35 * smoothstep(_end - CLOSE, _end, _time)))
	node.extra_cull_margin = 2.0 * unit
	node.material_override.render_priority = 1
	_flare(0.0, _from, 0.75, 0.2, _look.light)
	var way := _hub - _from
	_sprites(0.0, _opens + 0.6, Sprite.SPARK, 26, func(i: int) -> Dictionary:
		var k := (i + 0.5) / 26.0
		return {"at": _from + way * k + rise * sin(k * PI) + _jitter(0.1), "v": _jitter(0.9), "size": 0.024, "life": _rng.randf_range(0.25, 0.55), "delay": _opens * k, "stretch": 1.5, "color": _look.light, "bright": 1.5})
	_flare(_opens, _hub, 1.9, 0.4, _look.glow)
	_star(_opens, _hub, 1.7, 0.5, _look.hot)
	_pour(_opens, 12, 0.85)

## Threads of light running from the orb down to the border.
func _pour(t: float, count: int, life: float) -> void:
	var lines: Array[Dictionary] = []
	for index in count:
		var foot := _on_rim(index, count) + Vector3.UP * 0.05 * unit
		var high := _hub + (foot - _hub) * Vector3(0.55, 0.0, 0.55) + Vector3.UP * 0.5 * unit
		var points := PackedVector3Array()
		for step in 21:
			var k := step / 20.0
			points.append(_hub.lerp(high, k).lerp(high.lerp(foot, k), k))
		lines.append({"points": points, "width": _rng.randf_range(0.035, 0.07) * unit, "delay": _rng.randf_range(0.0, 0.15), "taper": 0.7, "root": 0.2})
	_ribbon(t, life, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": life * 0.75, "tail": 0.45, "strength": 0.85})

## What of the element stands in the domain the whole time.
func _raise_element() -> void:
	if not show_element: return
	var t := _opens + 0.3
	var stay := _end - t - 0.5
	var list: Array[Dictionary] = []
	match spell.element:
		"ice":
			var count := 17
			for index in count:
				var foot := _on_rim(index, count, _rng.randf_range(0.9, 1.0))
				_cluster(list, foot, _rng.randf_range(0.5, 1.0), t + _rng.randf_range(0.0, 0.12), 3, 1.15, (foot - _to).normalized() * 0.35)
			_crystals(0.0, list, stay)
			_standing.append(_parts.back())
			_melt(t, list)
		"earth":
			var count := 20
			for index in count:
				var foot := _on_rim(index, count, _rng.randf_range(0.92, 1.02))
				var out := (foot - _to).normalized()
				list.append({"at": foot, "way": (Vector3.UP * 1.5 + out * _rng.randf_range(0.2, 0.8) + _jitter(0.15) / unit).normalized(), "height": _rng.randf_range(0.4, 1.05) * unit, "radius": _rng.randf_range(0.16, 0.3) * unit, "delay": t + _rng.randf_range(0.0, 0.1)})
			_slabs(list, stay)
			_standing.append(_parts.back())
			_mist(t, _to, 18, _reach / unit, 0.8, Color("c4a884"), 0.7)


# --- While it stands ----------------------------------------------------------------------------------------------

## A second of the element's own stirring.
func _breathe(t: float) -> void:
	if not show_element: return
	var wide := _reach / unit
	match spell.element:
		"fire":
			_rim_flames(t, 20)
			_embers(t, _to, 34, wide * 0.95, Color("ff8a30"))
		"ice":
			_flurry(t, 46)
			_mist(t, _to, 7, wide * 0.8, 0.7, Color("e4f3ff"), 0.35)
		"thunder":
			for index in 4: _stray_bolt(t + index * BREATH / 4.0)
			_spatter(t + 0.3, _on_rim(_rng.randi() % 12, 12), 10, 3.6, Color("ffe6a0"))
		"earth":
			_rubble(t, 1.9, 20, func(_i: int) -> Dictionary:
				var at := _to + _around(wide * 0.25, wide * 0.95)
				at.y = _height(at)
				return {"at": at, "v": Vector3(0, _rng.randf_range(0.7, 1.7), 0), "size": _rng.randf_range(0.03, 0.12), "life": _rng.randf_range(1.2, 1.8), "gravity": 0.9, "spin": _rng.randf_range(1, 4)}, 1.1)
			_motes(t, _to, 14, wide * 0.9, 1.5, Color("ffb468"))
		"water":
			_drops(t, 1.6, 46, func(i: int) -> Dictionary:
				return {"at": _on_rim(i, 46), "v": Vector3.UP * _rng.randf_range(1.6, 3.6) + _jitter(0.3), "size": _rng.randf_range(0.018, 0.05), "life": _rng.randf_range(0.5, 0.8), "delay": _rng.randf_range(0.0, 0.8), "gravity": 7.0})
			_sprites(t, 1.9, Sprite.GLOW, 16, func(_i: int) -> Dictionary:
				return {"at": _to + _around(0.2, wide * 0.9), "v": Vector3.UP * _rng.randf_range(0.5, 1.1), "size": _rng.randf_range(0.06, 0.14), "life": _rng.randf_range(0.9, 1.4), "delay": _rng.randf_range(0.0, 0.5), "color": Color("8fd0ff"), "bright": 1.3})
		"wind":
			_swirl(t, 1.3, _to, _reach, 54, Color("d8fff4"))
			_leaves(t, _to, 14, wide * 0.85, 1.5)
			_whirl_ring(t, 1.4, 7)
		"light":
			for index in 4:
				var foot := _on_rim(_rng.randi() % 16, 16, _rng.randf_range(0.4, 0.95))
				_beam(t + index * 0.24, 1.2, Beam.LIGHT, foot, 0.16, 3.4, {"color": _look.glow, "hot": _look.hot, "strength": 0.7, "falling": 0.0, "open_time": 0.25, "seed": _rng.randf()})
			_motes(t, _to, 38, wide * 0.95, 1.8, Color("ffe08a"))
		"dark":
			_tendrils_on_rim(t, 5)
			_draw_in(t, t + 1.2, _hub if _placed else _to + Vector3.UP * 0.4 * unit, _reach * 0.95, 34, Color("c070ff"))
			_smoke(t, _to, 7, wide * 0.85, Color("120818"), 0.4, 1.3)
		"heal":
			_motes(t, _to, 42, wide * 0.95, 1.9, Color("8effa8"))
			_sprites(t, 1.5, Sprite.GLINT, 12, func(_i: int) -> Dictionary:
				return {"at": _to + _around(0.2, wide * 0.9) + Vector3.UP * _rng.randf_range(0.2, 1.6) * unit, "v": Vector3.UP * 0.4, "size": _rng.randf_range(0.12, 0.28), "life": _rng.randf_range(0.5, 0.8), "delay": _rng.randf_range(0.0, 0.7), "color": Color("c8ffc8"), "bright": 1.1})

## A wave of the domain: its blow on everyone inside.
func _surge(t: float) -> void:
	if _placed:
		_flare(t, _hub, 1.5, 0.35, _look.glow, false)
		_pour(t, 8, 0.7)
	if not show_element: return
	match spell.element:
		"fire":
			_flames(t, _to, 16, _reach * 0.15 / unit, _reach * 0.85 / unit, 1.15, 0.6)
			_spatter(t, _to + Vector3.UP * 0.2 * unit, 40, 6.5, Color("ff9a3c"))
		"ice": _swirl(t, 0.8, _to, _reach, 40, Color("cfeeff"))
		"thunder":
			for index in 3:
				var foot := _on_rim(index, 3, _rng.randf_range(0.25, 0.75))
				_strike(t + index * 0.07, _hub if _placed else foot + (Vector3.UP * 4.5 + _jitter(0.8)) * unit, foot, 0.17, 3)
				_flare(t + index * 0.07, foot + Vector3.UP * 0.15 * unit, 0.8, 0.22, Color("a8a8ff"))
		"earth": _mist(t, _to, 12, _reach / unit, 0.7, Color("c4a884"), 0.6)
		"water":
			for index in 5: _splash(t + index * 0.04, _on_rim(index, 5, _rng.randf_range(0.35, 0.8)), _rng.randf_range(0.8, 1.2), 0.8)
		"wind": _slashes(t, _to + Vector3.UP * 0.8 * unit, 7, _reach * 0.6 / unit)
		"light", "heal": _star(t, _hub if _placed else _to + Vector3.UP * 2.7 * unit, 1.4, 0.6, _look.hot)
		"dark": _spatter(t, _hub if _placed else _to + Vector3.UP * 0.3 * unit, 34, 5.5, Color("c878ff"), 1.0)

## Point `index` of `count` on the border (or `way` out to it), on the ground.
func _on_rim(index: int, count: int, way := 1.0) -> Vector3:
	var at := _to + _spoke(index, count, _reach * way)
	at.y = _height(at)
	return at

func _rim_flames(t: float, count: int) -> void:
	_sprites(t, 1.7, Sprite.GAS, count, func(i: int) -> Dictionary:
		return {"at": _on_rim(i, count, _rng.randf_range(0.93, 1.0)), "size": _rng.randf_range(0.42, 0.8), "life": _rng.randf_range(1.1, 1.5), "delay": _rng.randf_range(0.0, 0.2), "color": Color(0.3, 0.24, 0.2)},
		{"sheet": Kit.FLAME, "loop_rate": 36.0, "upright": 1.0, "heat": 0.55, "cover": 0.3, "soft": 0.12, "lift": 0.1 * unit})

## Snow carried slowly round.
func _flurry(t: float, count: int) -> void:
	_sprites(t, 2.0, Sprite.GLOW, count, func(_i: int) -> Dictionary:
		var out := _around(0.3, _reach / unit)
		return {"at": _to + out + Vector3.UP * _rng.randf_range(0.6, 2.6) * unit, "v": Vector3(-out.z, 0, out.x).normalized() * _rng.randf_range(0.4, 1.2) + Vector3.DOWN * 0.5, "size": _rng.randf_range(0.035, 0.08), "life": _rng.randf_range(1.0, 1.5), "delay": _rng.randf_range(0.0, 0.5), "color": Color("dff4ff"), "bright": 1.8})

## Lightning hopping along the border, or from the orb to it.
func _stray_bolt(t: float) -> void:
	var index := _rng.randi() % 14
	var foot := _on_rim(index, 14) + Vector3.UP * 0.08 * unit
	var start := _hub if _placed and _rng.randf() < 0.6 else _on_rim(index + 2, 14) + Vector3.UP * _rng.randf_range(0.1, 0.9) * unit
	_bolts(t, 0.32, [_stroke(start, foot, 0.075, 0.0, 2, 30)], 0.9, 0.04)

## Threads of air running round over the border.
func _whirl_ring(t: float, life: float, count: int) -> void:
	var lines: Array[Dictionary] = []
	for thread in count:
		var phase := _rng.randf() * TAU
		var r := _reach * _rng.randf_range(0.55, 1.02)
		var high := _rng.randf_range(0.15, 1.3) * unit
		var points := PackedVector3Array()
		for step in 33:
			var angle := phase - TAU * 0.6 * step / 32.0
			var at := _to + Vector3(cos(angle), 0, sin(angle)) * r
			points.append(Vector3(at.x, _height(at) + high + 0.35 * unit * step / 32.0, at.z))
		lines.append({"points": points, "width": _rng.randf_range(0.025, 0.055) * unit, "delay": _rng.randf_range(0.0, life * 0.4), "taper": 0.7})
	_ribbon(t, life, Ribbon.THREAD, lines, {"color": _look.glow, "hot": _look.hot, "draw_time": life * 0.6, "tail": 0.5, "strength": 0.8})

## Arms of darkness groping up out of the border, a few at a place.
func _tendrils_on_rim(t: float, count: int) -> void:
	for index in count:
		_tendrils(t + _rng.randf_range(0.0, 0.4), 1.5, _on_rim(index, count, _rng.randf_range(0.8, 0.95)), 3, 0.32, _rng.randf_range(1.0, 1.7))
