extends Node3D
## The mini body's spear, built from primitives as fantasy_prop.gd's staff: a wooden shaft, the binding with its cords and
## a leaf-shaped steel head. Local Y points to the tip, the origin is where the rear hand holds it.
## As long as split_weapon_sheet.py makes the kingdom's.
const TIP := .92
const FOOT := .46
const HEAD := .205
const RADIUS := .0125
const WOOD := Color("#7a4d38")
const BINDING := Color("#a58c5f")
const STEEL := Color("#c3c9d2")
const STEEL_DARK := Color("#7f8896")
const CAP := Color("#6d6660")
# Half width of the head at heights along it (0 the socket, 1 the point).
const OUTLINE := [Vector2(0., .008), Vector2(.16, .011), Vector2(.30, .030), Vector2(.42, .029), Vector2(.80, .014), Vector2(1., 0.)]
const THICKNESS := .010


func _init() -> void:
	var neck := TIP - HEAD
	_bar(-FOOT + .02, neck, RADIUS, WOOD)
	_bar(-FOOT, -FOOT + .03, RADIUS * 1.2, CAP)
	_bar(neck - .062, neck - .004, RADIUS * 1.22, BINDING)
	for height: float in [neck - .058, neck - .012]: _bar(height - .006, height + .006, RADIUS * 1.55, BINDING)
	_head(neck - .008)
	for side: float in [-1., 1.]:
		var cord := _bar(neck - .125, neck - .05, .0028, BINDING)
		cord.position += Vector3(side * .010, 0, RADIUS * 1.5)
		cord.rotation.z = side * .16


func _head(base: float) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in OUTLINE.size() - 1:
		var low: Vector2 = OUTLINE[index]
		var high: Vector2 = OUTLINE[index + 1]
		for side: float in [-1., 1.]:
			for face: float in [-1., 1.]:
				var corners := []
				for spot: Vector2 in [low, high]:
					var y := base + spot.x * (HEAD + .008)
					corners.append(Vector3(0, y, face * THICKNESS * (1. - spot.x * .75)))
					corners.append(Vector3(side * spot.y, y, 0))
				tool.set_color((STEEL if side == face else STEEL_DARK).srgb_to_linear())
				tool.set_normal(Vector3(side * .5, .1, face).normalized())
				for corner: int in [0, 1, 2, 1, 3, 2]: tool.add_vertex(corners[corner])
	var head := _part(tool.commit(), Vector3.ZERO, Color.WHITE)
	var paint := head.material_override as StandardMaterial3D
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.metallic = .25
	paint.roughness = .35


func _bar(low: float, high: float, radius: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.radial_segments = 12
	mesh.height = high - low
	return _part(mesh, Vector3.UP * (low + high) * .5, color)


func _part(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = .6
	item.material_override = paint
	add_child(item)
	item.position = at
	return item
