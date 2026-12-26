extends RefCounted
## The south gate market and the flower meadows along the lake road.
## Local +Z points out of the shop front. Batch repeated details by neighbourhood.

const LOTS := [[175,210,1,1,10], [231,211,-1,3,11], [194,221,1,4,8],
			[215,223,-1,2,9], [193,232,1,2,7], [215,235,-1,1,8],
			[184,245,1,3,8], [213,257,-1,4,9], [153,256,1,2,8],
			[191,277,-1,1,10], [143,282,1,3,8], [173,301,-1,4,8],
			[166,248,1,4,7], [228,260,-1,3,8], [205,272,-1,2,7],
			[147,242,1,1,9], [250,212,-1,4,9], [148,222,1,3,8],
			[132,276,1,1,9], [185,295,-1,2,8]]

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
	for lot in LOTS:
		var at := Vector2(lot[0], lot[1])
		world.build_cottage(root, at, lot[2] * PI / 2.0, lot[4], lot[3])
	for stall in [[201,211,1,"b84338"], [209,215,-1,"127f89"], [201,221,1,"d89328"], [209,224,-1,"39629c"]]:
		_market(Vector2(stall[0], stall[1]), stall[2], Color(stall[3]))
	_flush(150)
	_orchard()
	_palace()
	_flush(380)
	# A flattened octahedron gives the petals a lit upper and lower face.
	var petal := SurfaceTool.new()
	petal.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*PI/2)*0.5
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*PI/2)*0.5
		for v: Vector3 in [Vector3.UP*0.5,b,a,Vector3.DOWN*0.5,a,b]:
			petal.set_normal(v.normalized())
			petal.add_vertex(v)
	shapes["round"] = petal.commit()
	# Patches of colour framing the view from the player and the fork.
	for patch in [Vector2(146,309), Vector2(156,302), Vector2(150,300), Vector2(161,287), Vector2(175,273), Vector2(187,259), Vector2(198,243)]:
		_meadow(patch)
		_flush(56)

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
	for i in 380:
		var point := center + Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())*11
		if world._path_distance(point.x,point.y) < 0.12 or _occupied(point): continue
		var base := Transform3D(Basis(Vector3.UP,rng.randf()*TAU),Vector3(point.x,world._height(point.x,point.y),point.y))
		for j in 3:
			var tip := rng.randf_range(0.16,0.36)
			_piece("box",base,Vector3((j-1)*0.09,tip*0.34,0),Vector3(0.038,tip,0.017),Color("9bbd39").darkened(rng.randf()*0.34),Vector3(0,0,(1-j)*0.58))
	for i in 35:
		var patch := center + Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(3,9)
		var dye := Color(["fffcdf","ffce36","86bcff","fbfaf6","f07c55"][i%5])
		for j in 12:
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


# Trees in loose shelter belts leave the line from the hill to the keep open.
const Trees = preload("res://scripts/world_jrpg/open_field_vegetation.gd")

func _orchard() -> void:
	var groves := {"card_round": [], "card_lean": [], "card_blossom": []}
	for at in [Vector2(171,192),Vector2(173,183),Vector2(166,187),Vector2(177,165),Vector2(175,151),Vector2(173,158),Vector2(235,152),Vector2(236,166),Vector2(244,185),Vector2(237,194),Vector2(134,294),Vector2(144,290),Vector2(167,295),Vector2(178,288),
			Vector2(143,275),Vector2(151,278),Vector2(185,273),Vector2(194,265),
			Vector2(209,266),Vector2(160,252),Vector2(155,244),Vector2(172,253),
			Vector2(222,241),Vector2(234,254),Vector2(237,228),Vector2(178,215),
			Vector2(179,219),Vector2(225,218),Vector2(198,227),Vector2(212,230)]:
		if _occupied(at) or world._path_distance(at.x,at.y) < 1.7: continue
		var h := rng.randf_range(4.6, 8.3)
		var pose := Transform3D(Basis.IDENTITY,Vector3(at.x,world._height(at.x,at.y),at.y))
		world._block(at, Vector2(0.38,0.38))
		var species: String = groves.keys()[rng.randi_range(0,2)]
		var scale_factor := h / Trees.lod_meshes(species)[0].get_aabb().size.y
		pose.basis = Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale_factor)
		pose.origin.y -= 0.12
		groves[species].append(pose)
	for species in groves:
		Trees.add_tree_chunk(root,species,groves[species])

# A tall copper lantern and two unequal wings above the existing curtain wall.
func _palace() -> void:
	var pose := Transform3D(Basis.IDENTITY,Vector3(205,44,121))
	var ivory := Color("f6e3be")
	var roof := Color("bd4925")
	var ink := Color("343951")
	var brass := Color("f4b744")
	for side in [-1,1]:
		var x: float = 6.8*side
		var y := 12.0 if side < 0 else 15.0
		var pos := Vector3(x,0,-3)
		_piece("box",pose,pos+Vector3.UP*(y+5)*0.5,Vector3(4.5,y-5,9),ivory)
		for sign_x in [-1,1]:
			_piece("box",pose,pos+Vector3(sign_x*1.3,y+1.55,0),Vector3(4.35,0.32,10),roof,Vector3(0,0,-sign_x*0.92))
		for floor_y in [y-3.4,y-0.45]:
			_piece("box",pose,pos+Vector3.UP*floor_y,Vector3(4.85,0.32,9.4),Color("d9b188"))
		for i in 3:
			_piece("box",pose,pos+Vector3((i-1)*1.2,y-1.9,4.5),Vector3(0.58,1.83,0.16),ink)
		for j in 6:
			_piece("box",pose,pos+Vector3(2.25*side,y-1.9,j*1.45-3.6),Vector3(0.16,1.83,0.59),ink)
	for i in 8:
		var angle := (i+0.5)*TAU/8
		var pos := Vector3(cos(angle),0,sin(angle))*11
		for y in [4.65,7.88]:
			_piece("drum",pose,pos+Vector3.UP*y,Vector3(3.56,0.13,3.56),Color("d4b590"))
		_piece("drum",pose,pos+Vector3.UP*12.9,Vector3(0.12,0.74,0.12),brass)
		_piece("box",pose,pos+Vector3(0.73,13.28,0),Vector3(1.42,0.57,0.07),Color("a22732"))
