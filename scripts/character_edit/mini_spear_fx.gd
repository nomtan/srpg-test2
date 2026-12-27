extends "res://scripts/character_edit/mini_cast_fx.gd"
## The spear's leap (mini_spear.gd, JUMP) beside its skill poses' light: dust and a streak where the body leaves the
## ground, a light closing in on the place it comes down on while it is out of sight, and the shock of the landing.
const Spear := preload("res://scripts/character_edit/mini_spear.gd")
const DUST := Color(.93, .91, .86)
const TAKE_OFF := .26
const DUST_TIME := .34
## The point of the spear in the ground, ahead of the feet.
const POINT := 1.05
const SHOCK := .60


func _process(delta: float) -> void:
	position = Vector3.ZERO
	super._process(delta)
	if player == null or not player.is_playing() or String(player.current_animation) != Spear.JUMP: return
	var time := player.current_animation_position
	var off := time - TAKE_OFF
	var down := time - Spear.LANDS
	if off < 0. or down > SHOCK: return
	# On the ground the body left, not carried along with it.
	var body := (get_parent() as Node3D).get_parent() as Node3D
	position = -body.position
	for paint: StandardMaterial3D in [_ink, _glow]:
		var glow := paint == _glow
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
		for i in 3: _vertex(Vector3.ZERO, Color(0, 0, 0, 0))
		if off < DUST_TIME: _leave(off / DUST_TIME, glow)
		if down >= 0.: _shock(down / SHOCK, glow)
		elif time > Spear.GONE.x: _mark(inverse_lerp(Spear.GONE.x, Spear.LANDS, time), glow)
		_surface.surface_end()


func _leave(way: float, glow: bool) -> void:
	var fade := 1. - way
	var radius := lerpf(.12, .62, 1. - pow(fade, 3.))
	if glow: _band(radius - .16 * fade, radius, .012, Color(DUST, 0.), Color(DUST, .9 * fade))
	else: _band(radius - .01, radius + .025 * fade, .010, Color(INK, .5 * fade), Color(INK, 0.))
	var low := Vector3.UP * lerpf(.1, 2.2, way * way)
	var high := Vector3.UP * lerpf(.5, 3.2, 1. - pow(fade, 2.))
	for index in 5:
		var out := Vector3(sin(index * 1.26), 0, cos(index * 1.26)) * .13
		var side := Vector3.RIGHT if index % 2 else Vector3.BACK
		if glow: _sliver(high + out, low + out, side * .026 * fade, Color(LIGHT, fade))
		else: _blade(high + out, low + out, side * .010 * fade, Color(INK, .7 * fade))


## The place it comes down on.
func _mark(way: float, glow: bool) -> void:
	var at := Vector3(0, 0, Spear.AHEAD + POINT)
	var radius := lerpf(.55, .10, way)
	if glow: _ring_at(at, radius - .05, radius, Color(GOLD, 0.), Color(GOLD, .8 * way))
	else: _ring_at(at, radius, radius + .014, Color(INK, .6 * way), Color(INK, 0.))


func _shock(way: float, glow: bool) -> void:
	var at := Vector3(0, 0, Spear.AHEAD + POINT)
	var fade := 1. - way
	for spec: Array in [[1.25, 1.], [.8, .75]]:
		var grown := clampf(way / spec[1], 0., 1.)
		var radius := lerpf(.10, spec[0], 1. - pow(1. - grown, 3.))
		var width := .24 * (1. - grown)
		if glow: _ring_at(at, radius - width, radius, Color(GOLD, 0.), Color(LIGHT, .95 * (1. - grown)))
		else: _ring_at(at, radius - .01, radius + .02 + width * .2, Color(INK, .8 * (1. - grown)), Color(INK, 0.))
	# Splinters thrown up and out of the ground.
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for index in 18:
		var turn := index * TAU / 18. + rng.randf_range(-.12, .12)
		var out := Vector3(sin(turn), rng.randf_range(.5, 1.5), cos(turn)).normalized()
		var far := rng.randf_range(.45, .95)
		var tip := at + out * lerpf(.10, far, 1. - pow(fade, 3.))
		var tail := at + out * lerpf(.06, far, way * way)
		var side := out.cross(Vector3.UP).normalized() * .020 * fade
		if glow: _sliver(tip, tail, side * 1.6, Color(DUST.lerp(LIGHT, .5), fade))
		else: _blade(tip, tail, side * .7, Color(INK, .85 * fade))


func _ring_at(at: Vector3, inner: float, outer: float, inside: Color, outside: Color) -> void:
	for index in 36:
		var a := Vector3.BACK.rotated(Vector3.UP, index * TAU / 36.)
		var b := Vector3.BACK.rotated(Vector3.UP, (index + 1) * TAU / 36.)
		var up := at + Vector3.UP * .013
		for spot: Array in [[a * inner, inside], [a * outer, outside], [b * inner, inside], [b * inner, inside], [a * outer, outside], [b * outer, outside]]:
			_vertex(up + spot[0], spot[1])
