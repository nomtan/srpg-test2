extends MeshInstance3D
## What goes off with the mini sword's two skill poses (mini_sword.gd, CAST_ROAR and CAST_RAISE): light drawn in while the
## body gathers itself, then rings along the ground and shards of light rising round the feet; the roar throws rays out
## from the chest, the raised sword sends a pillar up from its point. In the slash's ink and white, with gold.
## Follows the clip's clock, in the actor's space (+Z forward, feet at the origin).
const LIGHT := Color(1., .97, .86)
const GOLD := Color(1., .74, .22)
const INK := Color(.04, .035, .05)
## Seconds the light gathers before the burst, and the burst lasts.
const GATHER := .24
const BURST := .85
const CHEST := Vector3(0, .52, .06)

var player: AnimationPlayer
## The sword's frame, Y toward the point.
var sword: Node3D
## From the grip to the sword's point.
var reach := .8
## Clip -> the time of its burst.
var bursts := {}
## The clip whose burst sends up the pillar; the others throw rays.
var pillar_clip := ""
## The clip that drives the sword into the ground: its light gathers at the hilt and stands up out of the ground.
var plant_clip := ""
var _surface := ImmediateMesh.new()
var _ink := _paint(0)
var _glow := _paint(1)

func _init() -> void:
	mesh = _surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Mixed, not added: added light would vanish against a bright sky.
static func _paint(priority: int) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.render_priority = priority
	paint.disable_fog = true
	return paint

func _process(_delta: float) -> void:
	if _surface.get_surface_count(): _surface.clear_surfaces()
	if player == null or not player.is_playing(): return
	var clip := String(player.current_animation)
	if not bursts.has(clip): return
	var age: float = player.current_animation_position - bursts[clip]
	if age < -GATHER or age > BURST: return
	for paint: StandardMaterial3D in [_ink, _glow]:
		_surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint)
		# Never an empty surface.
		for i in 3: _vertex(Vector3.ZERO, Color(0, 0, 0, 0))
		if age < 0.: _gather(1. + age / GATHER, paint == _glow, sword.position if clip == plant_clip else CHEST)
		else:
			_rings(age, paint == _glow)
			_shards(age, paint == _glow)
			if clip == pillar_clip: _pillar(age, paint == _glow)
			elif clip == plant_clip: _pillar(age, paint == _glow, true)
			else: _rays(age, paint == _glow)
		_surface.surface_end()

func _vertex(p: Vector3, color: Color) -> void:
	_surface.surface_set_color(color)
	_surface.surface_add_vertex(p)

## A sliver pointed at both ends, widest a third of the way from a.
func _sliver(a: Vector3, b: Vector3, side: Vector3, color: Color) -> void:
	var middle := a.lerp(b, .35)
	var dim := Color(color, 0.)
	for way: float in [-1., 1.]:
		_vertex(a, dim)
		_vertex(middle, color)
		_vertex(middle + side * way, dim)
		_vertex(b, dim)
		_vertex(middle, color)
		_vertex(middle + side * way, dim)

## Solid, for ink.
func _blade(a: Vector3, b: Vector3, side: Vector3, color: Color) -> void:
	var middle := a.lerp(b, .35)
	for corners: Array in [[a, middle + side, middle - side], [b, middle + side, middle - side]]:
		for corner: Vector3 in corners: _vertex(corner, color)

func _band(inner: float, outer: float, height: float, inside: Color, outside: Color) -> void:
	for index in 48:
		var a := Vector3.BACK.rotated(Vector3.UP, index * TAU / 48.)
		var b := Vector3.BACK.rotated(Vector3.UP, (index + 1) * TAU / 48.)
		var up := Vector3.UP * height
		_vertex(a * inner + up, inside)
		_vertex(a * outer + up, outside)
		_vertex(b * inner + up, inside)
		_vertex(b * inner + up, inside)
		_vertex(a * outer + up, outside)
		_vertex(b * outer + up, outside)

## Streaks rushing in to the chest, a ring closing round the feet.
func _gather(way: float, glow: bool, center: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var near := 1. - way
	if glow: _band(.30 + .5 * near, .36 + .5 * near, .012, Color(GOLD, 0.), Color(GOLD, .9 * way))
	for index in 16:
		var from := Vector3(rng.randf_range(-1., 1.), rng.randf_range(-.45, .9), rng.randf_range(-1., 1.)).normalized()
		var start := rng.randf_range(0., .45)
		var along := clampf((way - start) / (1. - start), 0., 1.)
		if along <= 0. or along >= 1.: continue
		var head := center + from * lerpf(.95, .16, along * along)
		var tail := head + from * .26 * sin(along * PI)
		var side := from.cross(Vector3.UP).normalized() * .010
		if glow: _sliver(head, tail, side * 2., Color(GOLD.lerp(LIGHT, way), 1.))
		else: _blade(head, tail, side * .5, Color(INK, .55))

## Two rings along the ground, the second after the first; ink under white-gold rims.
func _rings(age: float, glow: bool) -> void:
	for spec: Array in [[0., 1.55, .34], [.10, 1.05, .42]]:
		var way := clampf((age - spec[0]) / spec[2], 0., 1.)
		if way <= 0. or way >= 1.: continue
		var radius := lerpf(.18, spec[1], 1. - pow(1. - way, 3.))
		var width := .20 * (1. - way)
		var fade := 1. - way * way
		if glow:
			_band(radius - width * .8, radius - width * .2, .014, Color(GOLD, 0.), Color(GOLD, .9 * fade))
			_band(radius - width * .2, radius + .012, .016, Color(GOLD, .9 * fade), Color(LIGHT, fade))
		else: _band(radius - .02, radius + .02 + width * .22, .012, Color(INK, .8 * fade), Color(INK, 0.))

## Shards of light rising round the feet, one after another for as long as the pose holds.
func _shards(age: float, glow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	for index in 22:
		var out := Vector3.BACK.rotated(Vector3.UP, (index + rng.randf_range(-.4, .4)) * TAU / 11.)
		var life := rng.randf_range(.28, .46)
		var way := (age - rng.randf_range(0., .38)) / life
		var from := out * rng.randf_range(.46, .78)
		var height := rng.randf_range(.18, .42)
		var climb := rng.randf_range(.45, 1.05)
		# None in front of the body, where they would cross it.
		if way <= 0. or way >= 1. or out.z > .8: continue
		var low := from + Vector3.UP * climb * (1. - pow(1. - way, 2.))
		var high := low + Vector3.UP * height * sin(way * PI)
		for side: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			if glow: _sliver(low, high, side * .024, Color(GOLD.lerp(LIGHT, .35), 1. - way * way))

## Rays thrown out from the chest all round, the shout made visible.
func _rays(age: float, glow: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	for index in 26:
		var turn := index * TAU / 26. + rng.randf_range(-.1, .1)
		var out := Vector3(sin(turn), rng.randf_range(-.12, .75), cos(turn)).normalized()
		var way := clampf((age - rng.randf_range(0., .05)) / rng.randf_range(.20, .34), 0., 1.)
		var far := rng.randf_range(.75, 1.25)
		if way <= 0. or way >= 1.: continue
		var tip := CHEST + out * lerpf(.3, far, 1. - pow(1. - way, 3.))
		var tail := CHEST + out * lerpf(.28, far, way * way)
		var side := out.cross(Vector3.UP).normalized() * .016 * (1. - way * .6)
		if glow: _sliver(tip, tail, side * 1.7, Color(GOLD.lerp(LIGHT, .6), 1. - way * way))
		else: _blade(tip, tail, side * .75, Color(INK, .8 * (1. - way)))

## Light standing up from the sword's point, and a four-pointed gleam on it; planted, from the ground along the sword with
## the gleam on its pommel.
func _pillar(age: float, glow: bool, planted := false) -> void:
	var tip := sword.transform * Vector3(0, reach, 0)
	if planted: tip = sword.position + Vector3.UP * .16
	var grow := 1. - pow(1. - clampf(age / .09, 0., 1.), 3.)
	var fade := 1. - smoothstep(.22, .55, age)
	if fade > 0.:
		var foot := sword.transform * Vector3(0, reach * .15, 0)
		if planted: foot = Vector3(tip.x, .02, tip.z)
		var top := tip + (tip - foot).normalized() * 1.5 * grow
		for index in 6:
			var side := Vector3.RIGHT.rotated(Vector3.UP, index * PI / 6.)
			if glow:
				_sliver(foot, top, side * .09 * fade, Color(GOLD, .4 * fade))
				_sliver(foot, top, side * .035 * fade, Color(LIGHT, .8 * fade))
			elif index % 3 == 0: _blade(foot, top, side * .012 * fade, Color(INK, .35 * fade))
	var gleam := sin(clampf(age / .42, 0., 1.) * PI)
	if not glow or gleam <= 0.: return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing := (global_basis.orthonormalized().inverse() * camera.global_basis.orthonormalized()) if camera else Basis.IDENTITY
	for index in 4:
		var out := facing * Vector3.UP.rotated(Vector3.BACK, index * PI / 2. + age * .8)
		var side := facing * Vector3.RIGHT.rotated(Vector3.BACK, index * PI / 2. + age * .8)
		_sliver(tip, tip + out * (.42 if index % 2 == 0 else .28) * gleam, side * .035 * gleam, Color(LIGHT, 1.))
