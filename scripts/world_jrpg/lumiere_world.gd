extends "res://scripts/world_jrpg/frontier_world.gd"

const SouthWard = preload("res://scripts/world_jrpg/south_ward.gd")

func _build_roadside(parent: Node3D) -> void:
	super._build_roadside(parent)
	SouthWard.new().build(self, parent)

func _build_castle(parent: Node3D) -> void:
	super._build_castle(parent)
	var keep := parent.get_node("LumiereCastle")
	var tile := Props.flat(Color("bd5231"), 0.78)
	var gold := Props.flat(Color("edb650"), 0.4)
	var trim := Props.rock_material(Color("f5e3c0"), 0.22)
	var glass := Props.flat(Color("284464"))
	var center := Vector3(CRAG.x, CRAG_TOP, CRAG.y)
	for piece in keep.get_children():
		if piece is MeshInstance3D and (piece.mesh is PrismMesh or (piece.mesh is CylinderMesh and piece.mesh.top_radius == 0.0)):
			piece.material_override = tile
	# Deep eaves, a clerestory at each setback and a gilded lantern finial.
	for tier in [Vector3(4.55, 12, 10.5), Vector3(3.48, 19, 17.2), Vector3(2.52, 24, 22.5)]:
		_part(keep, "cylinder", Vector3(tier.x, 0.42, tier.x + 0.18), center + Vector3.UP * tier.y, trim)
		_part(keep, "cone", Vector3(tier.x + 0.37, 5, 0), center + Vector3.UP * (tier.y + 2.7), tile)
		if tier.y == 12: continue
		for i in 10:
			var a := TAU * i / 10.0
			var pos := center + Vector3(sin(a) * (tier.x - 0.25), tier.z, cos(a) * (tier.x - 0.25))
			_part(keep, "box", Vector3(0.48, 1.45, 0.37), pos, glass, Vector3.UP * a)
	_part(keep, "cylinder", Vector3(0.22, 3, 0.07), center + Vector3.UP * 37, gold)
	_part(keep, "dome", Vector3(0.44, 0.64, 0), center + Vector3.UP * 36.5, gold)

# Carry the town cobbles through the arch, tapering into the farm road.
func _plaza_weight(p: Vector2) -> float:
	var original := super._plaza_weight(p)
	if p.y < 194 or p.y > 234 or absf(p.x - 205) > 9: return original
	var edge := maxf(absf(p.x - 205) - 6.2, absf(p.y - 214) - 17.0)
	return maxf(original, 1.0 - smoothstep(-0.8, 2.0, edge))

var enabled_fxaa := false

func _exit_tree() -> void:
	if enabled_fxaa and get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA:
		get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	super._exit_tree()

func _sync_conditions() -> void:
	var previous := conditions_key
	super._sync_conditions()
	if previous != conditions_key:
		cottage_style.material.set_shader_parameter("after_dark",field_weather.time_index == 3)

func _ready() -> void:
	super._ready()
	var custom_time := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="): custom_time = true
	if not custom_time:
		field_weather.apply_conditions(1,field_weather.weather_index)
	terrain_material.set_shader_parameter("lumiere", true)
	field_weather.sky_material.set_shader_parameter("lumiere", true)
	world_environment.tonemap_exposure = 0.91
	var viewport := get_viewport()
	if viewport.msaa_3d == Viewport.MSAA_DISABLED and viewport.screen_space_aa == Viewport.SCREEN_SPACE_AA_DISABLED:
		enabled_fxaa = true
		viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view=") or arg.begins_with("--spawn="): return
	# Leave sky above the keep and lead the eye up the diagonal road.
	pitch = 0.20
	camera.fov = 58
	yaw = -0.39
	_update_camera()

# Keep the existing lake and ramp masks. Ease the road into a shallow valley
# with raised pastures on both sides and level building pads.
func _base(p: Vector2) -> float:
	var old := super._base(p)
	if p.y < 201 or p.y > 344 or p.x < 110 or p.x > 265: return old
	var h := _pasture(p, old)
	for lot in SouthWard.LOTS:
		var delta := (p - Vector2(lot[0], lot[1])).abs()
		var edge := maxf(delta.x, delta.y) - float(lot[4]) * 0.5
		if edge >= 4.0: continue
		var at := Vector2(lot[0], lot[1])
		var pad := _pasture(at, super._base(at))
		h = lerpf(pad, h, smoothstep(0.1, 4.0, edge))
	return h

func _pasture(p: Vector2, old: float) -> float:
	var blend := smoothstep(208, 233, p.y) * (1.0 - smoothstep(313, 343, p.y))
	blend *= smoothstep(110, 138, p.x) * (1.0 - smoothstep(232, 265, p.x))
	var rise := 12.0 * smoothstep(250, 312, p.y)
	var hill := 5.8 * exp(-pow((p.x - 146) / 20, 2) - pow((p.y - 242) / 22, 2))
	hill += 5.0 * exp(-pow((p.x - 214) / 23, 2) - pow((p.y - 283) / 18, 2))
	return lerpf(old, 13.5 + rise + hill + 0.85 * sin(p.x * 0.12 + p.y * 0.09), blend)

const Cottage = preload("res://scripts/world_jrpg/lumiere_cottage.gd")
var cottage_style := Cottage.new()

func build_cottage(parent: Node3D, at: Vector2, angle: float, width: float, style: int) -> void:
	var half := Vector2(width * 0.47, width * (0.38 + 0.02 * style))
	var pad := _plinth(parent, at, angle, half)
	cottage_style.build(pad, half, style, int(at.x * 311 + at.y), absf(at.x - 205) < 14 and at.y < 240)

func _house(parent: Node3D, at: Vector2, yaw_angle: float, key: String, w: float, d: float) -> void:
	if at.x > 270:
		super._house(parent, at, yaw_angle, key, w, d)
		return
	build_cottage(parent, at, yaw_angle, clampf(w * 2.5, 8, 11), 1 + int(at.x + at.y) % 4)
