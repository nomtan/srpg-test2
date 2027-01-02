extends "res://scripts/character_edit/mini_cast_fx.gd"
## The rifle's shots (mini_rifle.gd, FLASHES): the flash at the muzzle and the smoke that rises from it, in the slash's ink
## and white, with gold. Before the kneeling shot light gathers at the muzzle. No cartridge and no bullet is shown.
const Rifle := preload("res://scripts/character_edit/mini_rifle.gd")
const FLASH := .085
const SMOKE := .55
const CHARGE := .50
const HAZE := Color(.93, .92, .90)
## How large the rifle is (MiniCombat.weapon_size()).
var size := 1.


func _process(_delta: float) -> void:
	var clip := String(player.current_animation) if player != null and player.is_playing() else ""
	if not Rifle.FLASHES.has(clip):
		# The skill poses' light.
		super(_delta)
		return
	if _surface.get_surface_count(): _surface.clear_surfaces()
	var time := player.current_animation_position
	var muzzle: Vector3 = sword.transform * (Rifle.MUZZLE * size)
	var ahead := sword.transform.basis.y.normalized()
	for paint: StandardMaterial3D in [_ink, _glow]:
		var glow := paint == _glow
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
		# Never an empty surface.
		for i in 3: _vertex(Vector3.ZERO, Color(0, 0, 0, 0))
		for shot: Array in Rifle.FLASHES[clip]:
			var age: float = time - shot[0]
			if clip == Rifle.HEAVY and age < 0. and age > -CHARGE: _charge(1. + age / CHARGE, muzzle, glow)
			if age < 0.: continue
			if glow and age < SMOKE: _smoke(age / SMOKE, muzzle, ahead, shot[1])
			if age < FLASH * sqrt(shot[1]): _flash(age / (FLASH * sqrt(shot[1])), muzzle, ahead, shot[1], glow)
			if clip == Rifle.HEAVY and age < .22: _blast(age / .22, muzzle, ahead, glow)
		_surface.surface_end()


## A long tongue ahead and shorter ones round it.
func _flash(way: float, at: Vector3, ahead: Vector3, size: float, glow: bool) -> void:
	var out := (1. - pow(1. - minf(way * 3., 1.), 2.)) * size
	var fade := 1. - way * way
	var side := ahead.cross(Vector3.UP).normalized()
	var up := side.cross(ahead)
	for index in 2:
		var wide: Vector3 = [side, up][index] * .040 * size * fade
		if glow:
			_sliver(at - ahead * .02, at + ahead * .34 * out, wide * 1.5, Color(GOLD, fade))
			_sliver(at - ahead * .02, at + ahead * .24 * out, wide * 1.3, Color(LIGHT, 1.))
		else: _blade(at - ahead * .03, at + ahead * .37 * out, wide * .75, Color(INK, .22 * fade))
	for index in 8:
		var round := index * TAU / 8. + .3
		var way_out := (side * cos(round) + up * sin(round) + ahead * .55).normalized()
		var wide := way_out.cross(ahead).normalized() * .017 * size * fade
		var far := (.17 if index % 2 else .11) * out
		if glow: _sliver(at, at + way_out * far, wide * 1.5, Color(GOLD.lerp(LIGHT, .5), fade))
		else: _blade(at, at + way_out * far * 1.12, wide * .5, Color(INK, .35 * fade))


## Soft puffs drifting ahead and up.
func _smoke(way: float, at: Vector3, ahead: Vector3, size: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var facing := _facing()
	for index in 6:
		var drift := ahead * rng.randf_range(.02, .22) + Vector3(rng.randf_range(-.06, .06), rng.randf_range(.04, .20), rng.randf_range(-.03, .03))
		var center := at + drift * (1. - pow(1. - way, 2.)) * sqrt(size)
		var radius := rng.randf_range(.030, .055) * lerpf(.5, 1.6, sqrt(way)) * sqrt(size)
		var middle := Color(HAZE, .50 * (1. - way) * smoothstep(0., .08, way))
		for step in 12:
			_vertex(center, middle)
			for turn in [step, step + 1]:
				_vertex(center + facing * Vector3(cos(turn * TAU / 12.), sin(turn * TAU / 12.), 0) * radius, Color(HAZE, 0.))


## Light drawn in to the muzzle, a gleam growing on it.
func _charge(way: float, at: Vector3, glow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 29
	for index in 14:
		var from := Vector3(rng.randf_range(-1., 1.), rng.randf_range(-1., 1.), rng.randf_range(-.4, 1.)).normalized()
		var start := rng.randf_range(0., .55)
		var along := clampf((way - start) / .45, 0., 1.)
		if along <= 0. or along >= 1.: continue
		var head := at + from * lerpf(.36, .03, along * along)
		var tail := head + from * .11 * sin(along * PI)
		var side := from.cross(Vector3.UP).normalized() * .006
		if glow: _sliver(head, tail, side * 2., Color(GOLD.lerp(LIGHT, way), 1.))
		else: _blade(head, tail, side * .5, Color(INK, .5))
	if not glow: return
	var facing := _facing()
	for index in 4:
		var out := facing * Vector3.UP.rotated(Vector3.BACK, index * PI / 2.)
		_sliver(at, at + out * (.15 if index % 2 else .10) * way, facing * Vector3.RIGHT.rotated(Vector3.BACK, index * PI / 2.) * .016 * way, Color(LIGHT, way))


## The ring the kneeling shot throws off, square to the barrel.
func _blast(way: float, at: Vector3, ahead: Vector3, glow: bool) -> void:
	var side := ahead.cross(Vector3.UP).normalized()
	var up := side.cross(ahead)
	var center := at + ahead * .10
	var radius := lerpf(.05, .30, 1. - pow(1. - way, 3.))
	var width := .07 * (1. - way)
	var fade := 1. - way
	var inner := radius - width if glow else radius - .004
	var outer := radius if glow else radius + .006 + width * .2
	var inside := Color(GOLD, 0.) if glow else Color(INK, .7 * fade)
	var outside := Color(LIGHT, fade) if glow else Color(INK, 0.)
	for index in 36:
		var a := side * cos(index * TAU / 36.) + up * sin(index * TAU / 36.)
		var b := side * cos((index + 1) * TAU / 36.) + up * sin((index + 1) * TAU / 36.)
		for spot: Array in [[a * inner, inside], [a * outer, outside], [b * inner, inside], [b * inner, inside], [a * outer, outside], [b * outer, outside]]:
			_vertex(center + spot[0], spot[1])


## The camera's axes in this node's space.
func _facing() -> Basis:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	return global_basis.orthonormalized().inverse() * camera.global_basis.orthonormalized() if camera else Basis.IDENTITY
