extends Node3D
## The water's answer to whoever moves in it: rings that spread from every step (drawn by the
## water shaders, open_field_water_surface.gdshaderinc) and drops kicked up by quick movement
## or by stepping in.
const Waterworks = preload("res://scripts/world_jrpg/open_field_waterworks.gd")
## The shader's array size and RIPPLE_LIFE (s).
const MAX_RINGS := 40
const RING_LIFE := 2.6
## Actors farther than this (m) from the explorer leave no rings.
const REACH := 30.0
const SPLASHES := 6
var world: Node3D
var materials: Array[ShaderMaterial] = []
## Rings as [x, z, age, strength], oldest first.
var rings: Array = []
## Per actor instance id: {at, wet, wait, spray}.
var tracks: Dictionary = {}
var splashes: Array[CPUParticles3D] = []
var next_splash := 0

func setup(map: Node3D, waters: Array[ShaderMaterial]) -> void:
	world = map
	materials = waters
	for n in SPLASHES:
		var splash := _make_splash()
		add_child(splash)
		splashes.append(splash)

func _process(delta: float) -> void:
	if world == null or world.player == null: return
	for ring: Array in rings: ring[2] += delta
	while not rings.is_empty() and rings[0][2] > RING_LIFE: rings.pop_front()
	var actors: Array = [world.player, world.sparring_partner]
	actors.append_array(world.enemies)
	for actor in actors:
		if is_instance_valid(actor) and actor is Node3D and actor.is_inside_tree() and actor.is_visible_in_tree(): _follow(actor, delta)
	var packed := PackedVector4Array()
	for ring: Array in rings: packed.append(Vector4(ring[0], ring[1], ring[2], ring[3]))
	var count := packed.size()
	packed.resize(MAX_RINGS)
	for material in materials:
		material.set_shader_parameter("ripple_count", count)
		if count > 0: material.set_shader_parameter("ripples", packed)

func _follow(actor: Node3D, delta: float) -> void:
	var at := actor.global_position
	if at.distance_squared_to(world.player.global_position) > REACH * REACH: return
	var level: float = world._water_level(at.x, at.z)
	var sunk := level - at.y
	var id := actor.get_instance_id()
	var track: Dictionary = tracks.get(id, {})
	if track.is_empty():
		track = {"at": at, "wet": sunk > 0.05, "wait": 0.0, "spray": 0.0}
		tracks[id] = track
	var step: Vector3 = at - (track.at as Vector3)
	track.at = at
	# A jump this long is a teleport, not a stride.
	var speed := Vector2(step.x, step.z).length() / maxf(delta, 0.001)
	if speed > 40.0: speed = 0.0
	var wet := sunk > 0.05
	if wet:
		var surface := Vector3(at.x, level, at.z)
		var force := clampf(sunk / 0.5, 0.35, 1.0)
		if not track.wet:
			_ring(at, 1.0 * force)
			_splash(surface, 2.0 + minf(speed, 6.0) * 0.25, step)
		track.wait -= delta
		# Setting off again cuts the long pause of standing still short.
		if speed > 0.3: track.wait = minf(track.wait, 0.24)
		track.spray -= delta
		if track.wait <= 0.0:
			if speed > 0.3:
				_ring(at, clampf(0.55 + speed * 0.09, 0.0, 1.0) * force)
				track.wait = 0.24
			else:
				# Standing still only stirs the water now and then.
				_ring(at, 0.22 * force)
				track.wait = randf_range(0.9, 1.4)
		if speed > 2.0 and track.spray <= 0.0:
			_splash(surface + step.normalized() * 0.25, 0.9 + minf(speed, 9.0) * 0.22, step)
			track.spray = clampf(1.1 / speed, 0.14, 0.4)
	track.wet = wet

func _ring(at: Vector3, strength: float) -> void:
	if rings.size() >= MAX_RINGS: rings.pop_front()
	rings.append([at.x, at.z, 0.0, strength])

func _splash(at: Vector3, power: float, heading: Vector3) -> void:
	var splash := splashes[next_splash]
	next_splash = (next_splash + 1) % SPLASHES
	splash.global_position = at
	var ahead := Vector3(heading.x, 0, heading.z).normalized() * 0.55
	splash.direction = (Vector3.UP + ahead).normalized()
	splash.initial_velocity_min = power * 0.45
	splash.initial_velocity_max = power * 1.25
	splash.restart()
	splash.emitting = true

func _make_splash() -> CPUParticles3D:
	var splash := CPUParticles3D.new()
	splash.emitting = false
	splash.one_shot = true
	splash.amount = 48
	splash.lifetime = 0.75
	splash.explosiveness = 0.95
	splash.local_coords = false
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	splash.emission_sphere_radius = 0.22
	splash.spread = 48.0
	splash.gravity = Vector3(0, -9.0, 0)
	splash.scale_amount_min = 0.012
	splash.scale_amount_max = 0.042
	# COLOR.r = a random seed, COLOR.a = the life left (open_field_spray.gdshader).
	splash.color_initial_ramp = _ramp(Color(0, 1, 1, 1), Color(1, 1, 1, 1))
	splash.color_ramp = _ramp(Color(1, 1, 1, 1), Color(1, 1, 1, 0))
	var quad := QuadMesh.new()
	quad.material = Waterworks.drop_material()
	splash.mesh = quad
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return splash

static func _ramp(from: Color, to: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.set_color(0, from)
	gradient.set_color(1, to)
	return gradient
