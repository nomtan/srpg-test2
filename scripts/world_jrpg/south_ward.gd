extends RefCounted
## The south gate market and the flower meadows along the lake road.
## Local +Z points out of the shop front. Batch repeated details by neighbourhood.

var world
var root: Node3D
var rng := RandomNumberGenerator.new()
var batches := {}
var shapes := {}
var finish := StandardMaterial3D.new()

func build(field, parent: Node3D) -> void:
	world = field
	root = Node3D.new()
	root.name = "SouthWard"
	parent.add_child(root)
	rng.seed = 91722
	finish.vertex_color_use_as_albedo = true
	finish.roughness = 0.86
	var berry := SphereMesh.new()
	berry.radial_segments = 8
	berry.rings = 4
	var drum := CylinderMesh.new()
	drum.radial_segments = 12
	drum.rings = 1
	shapes = {"box": BoxMesh.new(), "round": berry, "drum": drum}
	# Keep the 205 meridian open from the fork to the south gate.
	for lot in [[194,211,1,1,10], [216,212,-1,3,11], [194,221,1,4,8],
			[215,223,-1,2,9], [193,232,1,2,7], [215,235,-1,1,8],
			[184,245,1,3,8], [213,257,-1,4,9], [153,256,1,2,8],
			[191,277,-1,1,10], [143,282,1,3,8], [173,301,-1,4,8]]:
		var at := Vector2(lot[0], lot[1])
		var key := "house%d" % lot[3]
		var scale_factor: float = world._town_fit(key, Vector2(lot[4], lot[4]))
		world._town_building(root, key, at, lot[2] * PI / 2.0, scale_factor)
	for stall in [[201,211,1,"b84338"], [209,215,-1,"127f89"], [201,221,1,"d89328"], [209,224,-1,"39629c"]]:
		_market(Vector2(stall[0], stall[1]), stall[2], Color(stall[3]))
	_flush(115)
	# Patches of colour framing the view from the player and the fork.
	for patch in [Vector2(150,300), Vector2(161,287), Vector2(175,273), Vector2(187,259), Vector2(198,243)]:
		_meadow(patch)
		_flush(66)

func _piece(kind: String, pose: Transform3D, offset: Vector3, size: Vector3, tint: Color, tilt := Vector3.ZERO) -> void:
	if not batches.has(kind): batches[kind] = []
	var local := Transform3D(Basis.from_euler(tilt).scaled_local(size), offset)
	batches[kind].append([pose * local, tint])

func _flush(limit: float) -> void:
	for kind in batches:
		var entries: Array = batches[kind]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = shapes[kind]
		batch.instance_count = entries.size()
		for i in entries.size():
			batch.set_instance_transform(i, entries[i][0])
			batch.set_instance_color(i, entries[i][1])
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = finish
		node.visibility_range_end = limit
		if limit < 100: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	batches.clear()

func _market(at: Vector2, side: int, cloth: Color) -> void:
	var pose := Transform3D(Basis(Vector3.UP, side * PI / 2), Vector3(at.x, world._height(at.x, at.y), at.y))
	var oak := Color("77422a")
	var pine := Color("bc7941")
	var linen := Color("fff1cd")
	world._block(at, Vector2(0.92, 2.05))
	for x in [-1.84, 1.84]:
		for z in [-0.78, 0.78]:
			var h := 2.85 if z < 0 else 2.32
			_piece("box", pose, Vector3(x,h/2-0.35,z), Vector3(0.11,h+0.7,0.11), oak)
		_piece("box", pose, Vector3(x,2.52,0), Vector3(0.12,0.13,2.2), oak, Vector3(0.32,0,0))
	for i in 11:
		var x := (i-5)*0.38
		var dye := cloth if i%2 == 0 else linen
		_piece("box", pose, Vector3(x,2.65,0), Vector3(0.381,0.05,2.4), dye, Vector3(0.32,0,0))
		_piece("round", pose, Vector3(x,2.25,1.13), Vector3(0.39,0.19,0.07), dye)
	_piece("box", pose, Vector3(0,-0.13,0.51), Vector3(3.55,0.33,0.57), oak)
	for i in 6:
		_piece("box", pose, Vector3(0,i*0.16+0.025,0.51), Vector3(3.6,0.15,0.59), pine.darkened(0.04*(i%3)))
	_piece("box", pose, Vector3(0,0.91,0.47), Vector3(3.87,0.1,1.03), oak)
	for i in 4:
		var x := (i-1.5)*0.89
		var fruit := Color(["be2824","ffb628","85ac37","673968"][i])
		for z in [0.09,0.88]:
			_piece("box", pose, Vector3(x,1.04,z), Vector3(0.84,0.17,0.05), pine)
		for dx in [-0.4,0.4]:
			_piece("box", pose, Vector3(x+dx,1.04,0.48), Vector3(0.05,0.17,0.8), pine)
		for j in 16:
			var pos := Vector3(x+(j%4-1.5)*0.18,rng.randf_range(1.05,1.14),0.21+floorf(j/4.0)*0.18)
			_piece("round", pose, pos, Vector3(0.19,0.1,0.19), fruit.lightened(rng.randf()*0.22))
	var barrel := Vector3(2.51,0.43,0.12)
	var ground := pose * barrel
	barrel.y = world._height(ground.x, ground.z) - pose.origin.y + 0.55
	world._block(at + Vector2(side*0.12,-side*2.51), Vector2(0.44,0.44))
	_piece("drum", pose, barrel, Vector3(0.82,0.57,0.82), pine)
	for y in [-0.4,0,0.4]:
		_piece("drum", pose, barrel+Vector3.UP*y, Vector3(0.85,0.036,0.85), Color("413b38"))

func _meadow(center: Vector2) -> void:
	for i in 26:
		var patch := center + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3,9)
		var dye := Color(["fffcdf","ffce36","86bcff","fbfaf6","f07c55"][i%5])
		for j in 15:
			var p := patch + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0,1.8)
			if world._path_distance(p.x,p.y) < 0.55 or _occupied(p): continue
			var h := rng.randf_range(0.29,0.64)
			var pose := Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(p.x,world._height(p.x,p.y),p.y))
			_piece("box",pose,Vector3(0,h/2,0),Vector3(0.014,h+0.09,0.014),Color("588337"))
			_piece("round",pose,Vector3(0.05,h*0.54,0),Vector3(0.18,0.018,0.055),Color("83ae40"),Vector3(0,0,0.7))
			for k in 3:
				_piece("round",pose,Vector3.UP*h,Vector3(0.138,0.023,0.054),dye,Vector3(0,k*PI/3,0))
			_piece("round",pose,Vector3.UP*(h+0.018),Vector3(0.046,0.021,0.046),Color("ffa921"))

# The global obstacle index isn't populated until all landmarks are built.
func _occupied(p: Vector2) -> bool:
	for rect: Rect2 in world.obstacles:
		if rect.has_point(p): return true
	return false
