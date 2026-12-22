extends RefCounted
## The air of each frontier region: fog, haze, sky and light lean toward the region's own
## palette as the explorer walks into it, on top of whatever hour and weather FieldWeather
## has set (its values are read whenever they change and never lost). Each region's motes
## (seed fluff, spores, dust, embers) drift only while it holds the explorer.
const MOTE_SHADER = preload("res://scripts/world_jrpg/frontier_mote.gdshader")
## air: fog and horizon; top: zenith; sun: light tint; light / shade: sun and ambient scale;
## thick: fog density scale; pull: how far the palette takes over; motes: color, count, rise, size.
const REGIONS := [
	{"air": Color("d3cfb4"), "top": Color("5f86a0"), "sun": Color("fff0d0"), "light": 1.0, "shade": 1.0, "thick": 0.95, "pull": 0.35, "motes": [Color(0.96, 0.95, 0.86, 0.7), 60, 0.15, 0.05]},
	{"air": Color("7fa79a"), "top": Color("3d6470"), "sun": Color("e6f2c4"), "light": 0.85, "shade": 1.15, "thick": 2.6, "pull": 0.75, "motes": [Color(0.62, 1.0, 0.86, 0.85), 90, 0.25, 0.06]},
	{"air": Color("d9bfae"), "top": Color("55799f"), "sun": Color("fff0dc"), "light": 0.98, "shade": 1.05, "thick": 0.85, "pull": 0.70, "motes": [Color(0.93, 0.80, 0.60, 0.5), 110, 0.0, 0.045]},
	{"air": Color("6e3946"), "top": Color("1d1626"), "sun": Color("ff9f8a"), "light": 0.62, "shade": 0.95, "thick": 1.7, "pull": 0.92, "motes": [Color(1.0, 0.36, 0.28, 0.9), 120, 0.7, 0.05]},
	{"air": Color("2b2730"), "top": Color("2b2730"), "sun": Color("aab4d8"), "light": 0.45, "shade": 1.0, "thick": 3.0, "pull": 0.85, "motes": [Color(0.8, 0.75, 0.65, 0.35), 40, 0.05, 0.035]},
]
var shares := PackedFloat32Array([0, 0, 0, 0, 0])
var base := {}
var base_key := ""
var motes: Array[CPUParticles3D] = []
var settled := false

func _snapshot(world: Node3D) -> void:
	var weather: Node = world.field_weather
	# FieldWeather writes plain values; read them back right after it does.
	weather.apply_conditions(weather.time_index, weather.weather_index)
	var env: Environment = world.world_environment
	var sky: ShaderMaterial = weather.sky_material
	base = {"fog": env.fog_light_color, "fog_energy": env.fog_light_energy, "ambient": env.ambient_light_color, "ambient_energy": env.ambient_light_energy,
		"sun": weather.sun.light_color, "sun_energy": weather.sun.light_energy, "zenith": sky.get_shader_parameter("zenith"),
		"horizon": sky.get_shader_parameter("horizon"), "cloud_lit": sky.get_shader_parameter("cloud_lit"), "cloud_shade": sky.get_shader_parameter("cloud_shade"),
		"haze": world.terrain_material.get_shader_parameter("haze_color"), "density": weather.base_fog, "sky_affect": env.fog_sky_affect}

func update(world: Node3D, delta: float) -> void:
	var weather: Node = world.field_weather
	var key := "%d_%d_%d" % [weather.time_index, weather.weather_index, weather.season_index]
	if key != base_key:
		base_key = key
		_snapshot(world)
		settled = false
	if motes.is_empty(): _build_motes(world)
	var focus: Vector3 = world.camera.position if world.overview else world.player.position
	var p := Vector2(focus.x, focus.z)
	var away := 1.0 - float(world._home(p))
	var r: Vector3 = world._regions(p)
	var under := 1.0 if world.in_catacomb(p) else 0.0
	var open := away * (1.0 - under)
	var targets := [open * maxf(1.0 - r.x - r.y - r.z, 0.0), open * r.x, open * r.y, open * r.z, under]
	var step := 1.0 if world.mode == "capture" else 1.0 - exp(-delta * 1.1)
	var moved := false
	for i in shares.size():
		var next := lerpf(shares[i], targets[i], step)
		if absf(next - targets[i]) < 0.002: next = targets[i]
		if absf(next - shares[i]) > 0.00001: moved = true
		shares[i] = next
	for i in motes.size():
		var on: bool = shares[i] > 0.35 and weather.weather_index in [0, 2]
		if motes[i].emitting != on: motes[i].emitting = on
		motes[i].visible = shares[i] > 0.05
		if motes[i].visible: motes[i].global_position = world.camera.global_position - world.camera.global_basis.z * 11.0
	# Nothing to write while the air stands still (FieldWeather only touches the fog density).
	if moved or not settled:
		settled = not moved
		_apply(world, weather)

func _apply(world: Node3D, weather: Node) -> void:
	var air := Color(0, 0, 0)
	var top := Color(0, 0, 0)
	var sun := Color(0, 0, 0)
	var pull := 0.0
	var light := 1.0
	var shade := 1.0
	var thick := 1.0
	for i in shares.size():
		var region: Dictionary = REGIONS[i]
		var w: float = shares[i] * region.pull
		pull += w
		air += region.air * w
		top += region.top * w
		sun += region.sun * w
		light += (region.light - 1.0) * shares[i]
		shade += (region.shade - 1.0) * shares[i]
		thick += (region.thick - 1.0) * shares[i]
	if pull > 0.0:
		air /= pull
		top /= pull
		sun /= pull
	# The palettes are daylight colors: dusk and night dim them by the hour's own brightness.
	var hour := clampf((base.horizon as Color).get_luminance() / 0.80, 0.16, 1.0)
	var dim := func(c: Color) -> Color: return Color(c.r * hour, c.g * hour, c.b * hour)
	var env: Environment = world.world_environment
	var sky: ShaderMaterial = weather.sky_material
	env.fog_light_color = (base.fog as Color).lerp(dim.call(air), pull)
	env.fog_light_energy = lerpf(base.fog_energy, 0.85, pull * hour)
	env.fog_sky_affect = lerpf(base.sky_affect, 0.35, pull * clampf(thick - 1.0, 0.0, 1.0))
	env.ambient_light_color = (base.ambient as Color).lerp(air.lightened(0.35), pull * 0.55)
	env.ambient_light_energy = base.ambient_energy * shade
	weather.sun.light_color = (base.sun as Color).lerp(sun, pull * 0.6)
	weather.sun.light_energy = base.sun_energy * light
	weather.base_fog = base.density * thick
	sky.set_shader_parameter("zenith", (base.zenith as Color).lerp(dim.call(top), pull))
	sky.set_shader_parameter("horizon", (base.horizon as Color).lerp(dim.call(air.lightened(0.12)), pull))
	sky.set_shader_parameter("cloud_lit", (base.cloud_lit as Color).lerp(dim.call(air.lightened(0.45)), pull * 0.75))
	sky.set_shader_parameter("cloud_shade", (base.cloud_shade as Color).lerp(dim.call(air.lerp(top, 0.35)), pull * 0.75))
	var haze: Vector3 = base.haze
	var tone: Color = dim.call(air)
	world.terrain_material.set_shader_parameter("haze_color", haze.lerp(Vector3(tone.r, tone.g, tone.b), pull))

func _build_motes(world: Node3D) -> void:
	for region: Dictionary in REGIONS:
		var look: Array = region.motes
		var p := CPUParticles3D.new()
		p.emitting = false
		p.amount = look[1]
		p.lifetime = 7.0
		p.preprocess = 5.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(15, 7, 15)
		p.direction = Vector3(1.0, look[2] * 2.0, 0.4)
		p.spread = 35.0
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 1.5
		p.gravity = Vector3(0.15, look[2] * 0.4, 0.05)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.5
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE * float(look[3]) * 2.0
		var material := ShaderMaterial.new()
		material.shader = MOTE_SHADER
		material.set_shader_parameter("tint", look[0])
		quad.material = material
		p.mesh = quad
		world.add_child(p)
		motes.append(p)
