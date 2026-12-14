extends "res://scripts/world_jrpg/wide_field_world.gd"
## Arlis expansion, isolated to Sample4. Coordinates are metres in the existing field.
const A_CITY := Vector2(1180, 1650)
const A_HALF := Vector2(78, 78)
const A_MOUNTAIN := Vector2(748, 1630)
const A_MOUTH := Vector2(830, 1630)
const A_CHAMBER := Vector2(735, 1630)
const A_BEND := Vector2(698, 1600)
const A_EXIT := Vector2(690, 1525)
const A_VOLCANO := Vector2(615, 1600)
const A_RUINS := Vector2(630, 1480)
const A_FLOOR := 17.0
const A_ROADS := [
	[4.0, [Vector2(1050,1640), Vector2(1102,1650), A_CITY, Vector2(1258,1650), Vector2(1478,1600)]],
	[4.0, [Vector2(1180,1510), Vector2(1180,1572), A_CITY, Vector2(1180,1728), Vector2(1180,1840), Vector2(1296,1942)]],
	[2.5, [Vector2(1102,1610), Vector2(1258,1610)]],
	[2.5, [Vector2(1102,1690), Vector2(1258,1690)]],
	[2.5, [Vector2(1140,1572), Vector2(1140,1728)]],
	[2.5, [Vector2(1220,1572), Vector2(1220,1728)]],
	[2.3, [Vector2(1102,1650), Vector2(1010,1660), Vector2(920,1680), Vector2(850,1665), Vector2(835,1645), A_MOUTH]],
	[2.0, [A_MOUTH, A_CHAMBER, A_BEND, A_EXIT, Vector2(675,1495), A_RUINS]],
	[1.8, [A_RUINS, Vector2(650,1520), Vector2(665,1560), Vector2(680,1600), Vector2(665,1640)]],
]
const A_VIEWS := {
	"arlis": [Vector3(1180, 10, 1760), Vector3(1180, 28, 1610)],
	"arlis_falls": [Vector3(875, 5, 1650), Vector3(807, 43, 1630)],
	"arlis_cave": [Vector3(805, 2.5, 1630), Vector3(735, 21, 1630)],
	"arlis_volcano": [Vector3(670, 5, 1660), Vector3(615, 68, 1600)],
	"arlis_ruins": [Vector3(670, 6, 1480), Vector3(610, 25, 1480)],
}

func _init() -> void:
	super._init()
	for row: Array in [[A_CITY, 120.0], [A_MOUTH, 28.0], [A_CHAMBER, 45.0], [A_BEND, 22.0], [A_EXIT, 30.0], [A_VOLCANO, 65.0], [A_RUINS, 72.0]]:
		open_rows.append_array([row[0].x, row[0].y, row[1]])
	plaza_rows.append_array([A_CITY.x, A_CITY.y, 13.0])

func _arlis_cave_distance(p: Vector2) -> float:
	return minf(_segment_distance(p, A_MOUTH, A_CHAMBER), minf(_segment_distance(p, A_CHAMBER, A_BEND), _segment_distance(p, A_BEND, A_EXIT)))

func _ground(p: Vector2) -> float:
	var h := super._ground(p)
	var city := 1.0 - smoothstep(0.0, 22.0, _rect_sdf(p, A_CITY, A_HALF))
	h = lerpf(h, 19.0, city)
	var d := p.distance_to(A_MOUNTAIN)
	h += 105.0 * _dome(d / 112.0) * (0.87 + 0.13 * noise.get_noise_2d(p.x * 2.0, p.y * 2.0))
	var v := p.distance_to(A_VOLCANO)
	if v < 70.0:
		var cone := 67.0 * (1.0 - smoothstep(10.0, 70.0, v))
		cone -= 17.0 * (1.0 - smoothstep(5.0, 19.0, v))
		h += cone * (0.96 + 0.04 * noise.get_noise_2d(p.x * 3.0, p.y * 3.0))
	var ruins := 1.0 - smoothstep(42.0, 65.0, p.distance_to(A_RUINS))
	return lerpf(h, 19.0, ruins)

func _landform_height(x: float, z: float) -> float:
	var h := super._landform_height(x, z)
	var p := Vector2(x, z)
	if not Rect2(670, 1500, 180, 160).has_point(p): return h
	var mask := 1.0 - smoothstep(9.0, 14.0, _arlis_cave_distance(p))
	mask = maxf(mask, 1.0 - smoothstep(25.0, 31.0, p.distance_to(A_CHAMBER)))
	return lerpf(h, A_FLOOR, mask)

func _biome_signals(x: float, z: float, h: float) -> PackedFloat32Array:
	var s := super._biome_signals(x, z, h)
	var p := Vector2(x, z)
	var city := 1.0 - smoothstep(0.0, 12.0, _rect_sdf(p, A_CITY, A_HALF))
	var ruins := 1.0 - smoothstep(45.0, 60.0, p.distance_to(A_RUINS))
	var volcanic := 1.0 - smoothstep(45.0, 70.0, p.distance_to(A_VOLCANO))
	var cave := 1.0 - smoothstep(9.0, 16.0, _arlis_cave_distance(p))
	s[Biomes.Landform.SETTLEMENT] = maxf(s[Biomes.Landform.SETTLEMENT], city)
	s[Biomes.Landform.RUINS] = maxf(s[Biomes.Landform.RUINS], maxf(ruins, maxf(volcanic, cave)))
	s[Biomes.Landform.FOREST] *= 1.0 - maxf(city, maxf(ruins, volcanic))
	s[Biomes.Landform.DEEP] *= 1.0 - maxf(city, maxf(ruins, volcanic))
	return s

func _build_paths() -> void:
	super._build_paths()
	for path: Array in A_ROADS:
		var dense := _smooth(path[1])
		path_points.append(dense)
		for i in dense.size() - 1:
			var a: Vector2 = dense[i]
			var b: Vector2 = dense[i + 1]
			var lo := Vector2i(floori(minf(a.x,b.x)-8.0), floori(minf(a.y,b.y)-8.0))
			var hi := Vector2i(ceili(maxf(a.x,b.x)+8.0), ceili(maxf(a.y,b.y)+8.0))
			_bucket(path_buckets, path_rows.size() / PATH_ROW, lo, hi)
			path_rows.append_array([lo.x,lo.y,hi.x,hi.y,a.x,a.y,b.x,b.y,path[0]])

func _build_rivers() -> void:
	# Append before the parent indexes all rivers. The first reach is a shallow ford
	# below the waterfall; the deep downstream channel joins the existing lake.
	var points := _resample(_smooth([Vector2(821,1630), Vector2(845,1630), Vector2(865,1600), Vector2(890,1550), Vector2(925,1500), Vector2(955,1440)]), 1.0)
	var widths := PackedFloat32Array()
	var levels := PackedFloat32Array()
	var depths := PackedFloat32Array()
	var foams := PackedFloat32Array()
	var fades := PackedFloat32Array()
	for i in points.size():
		var p: Vector2 = points[i]
		var t := float(i) / float(points.size()-1)
		widths.append(lerpf(5.0, 7.0, t))
		levels.append(maxf(LAKE, 17.0 - floorf(t * 8.0)))
		depths.append(lerpf(0.35, 2.0, smoothstep(12.0, 35.0, float(i))))
		foams.append(0.9 * (1.0 - smoothstep(0.0, 30.0, float(i))))
		fades.append(smoothstep(0.76, 1.0, _lake_e(p)))
	rivers.append({"name":"アーリス川", "points":points, "widths":widths, "levels":levels, "depths":depths, "foams":foams, "fades":fades, "slope":0.55, "valley":12.0, "ford":0.0})
	super._build_rivers()

func _landmark_tiles() -> Array[Vector2i]:
	var keys := super._landmark_tiles()
	for area: Rect2 in [Rect2(A_CITY-A_HALF-Vector2(8,8), A_HALF*2+Vector2(16,16)), Rect2(680,1510,160,145), Rect2(545,1410,155,245)]:
		for z in range(floori(area.position.y/CHUNK), floori(area.end.y/CHUNK)+1):
			for x in range(floori(area.position.x/CHUNK), floori(area.end.x/CHUNK)+1):
				var key := Vector2i(x,z)
				if chunks.in_field(key) and not key in keys: keys.append(key)
	return keys

func _build_w_town(parent: Node3D) -> void:
	super._build_w_town(parent)
	var root := Node3D.new()
	root.name = "ArlisRegion"
	parent.add_child(root)
	_arlis_city(root)
	_arlis_cavern(root)
	_arlis_volcano(root)
	_arlis_ruins(root)

func _arlis_city(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ArlisCity"
	parent.add_child(root)
	var stone := Props.rock_material(Color("c1b39b"), 0.35)
	var slate := Props.flat(Color("3c5965"), 0.8)
	var wood := Props.flat(Color("634735"), 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 904
	# Four gates, connected by a cross of avenues. Four distinct neighbourhoods.
	var wall_runs: Array = []
	for side in [-1, 1]:
		var x: float = A_CITY.x + side * A_HALF.x
		var z: float = A_CITY.y + side * A_HALF.y
		wall_runs.append([Vector2(x,A_CITY.y-78), Vector2(x,A_CITY.y-6)])
		wall_runs.append([Vector2(x,A_CITY.y+6), Vector2(x,A_CITY.y+78)])
		wall_runs.append([Vector2(A_CITY.x-78,z), Vector2(A_CITY.x-6,z)])
		wall_runs.append([Vector2(A_CITY.x+6,z), Vector2(A_CITY.x+78,z)])
		for offset: int in [-78, -8, 8, 78]:
			_round_tower(root, Vector2(x,A_CITY.y+offset), 2.8, 11.0, stone, slate)
		for offset: int in [-8, 8]:
			_round_tower(root, Vector2(A_CITY.x+offset,z), 2.8, 11.0, stone, slate)
	_arlis_wall_batch(root,wall_runs,stone)
	# Gate lintels and roofed entry towers leave the full road opening clear.
	for side: int in [-1,1]:
		for east_west: bool in [false,true]:
			var at := A_CITY + (Vector2(side*78,0) if east_west else Vector2(0,side*78))
			var gate := _anchor(root,at,PI/2 if east_west else 0.0)
			_part(gate,"box",Vector3(13,2.0,3.4),Vector3(0,7.0,0),stone)
			_part(gate,"prism",Vector3(14,2.8,4.6),Vector3(0,9.4,0),slate)
			for flank: int in [-1,1]:
				_part(gate,"box",Vector3(1.4,6.0,3.0),Vector3(flank*5.6,3,0),stone)
				_block(at+(Vector2(0,flank*5.6) if east_west else Vector2(flank*5.6,0)),Vector2(1.6,0.8) if east_west else Vector2(0.8,1.6))
	for sx: int in [-1,1]:
		for sz: int in [-1,1]:
			for ix in 4:
				for iz in 3:
					var at := A_CITY + Vector2(sx*(17+ix*16),sz*int([20,52,68][iz]))
					if ix == 0 and iz == 0: continue
					var house_key: String = TOWN_HOUSES[rng.randi_range(0,TOWN_HOUSES.size()-1)]
					if iz == 0 and ix == 1: house_key = "shop1"
					_house(root, at, PI if sz > 0 else 0.0, house_key, 7.0, 7.0)
	_fountain(root, A_CITY, stone)
	_cathedral(root, A_CITY+Vector2(-17,-20), stone, slate)
	_manor(root, A_CITY+Vector2(17,-20), PI)
	_town_building(root, "well1", A_CITY+Vector2(-17,20), 0.0, 3.0)
	var cloths := [Props.flat(Color("a94f44")), Props.flat(Color("cfb36b")), Props.flat(Color("567f85"))]
	for i in 4:
		var at := A_CITY+Vector2(11.0+i*5.0, 12.0)
		var stall := _anchor(root, at)
		_part(stall,"box",Vector3(3.4,0.2,2.0),Vector3(0,1.0,0),wood)
		for sx in [-1,1]:
			for sz in [-1,1]:
				_part(stall,"box",Vector3(0.13,2.6,0.13),Vector3(sx*1.55,1.3,sz*0.9),wood)
		_part(stall,"box",Vector3(3.8,0.18,2.5),Vector3(0,2.65,0),cloths[i%3],Vector3(0,0,0.08))
		_block(at,Vector2(1.8,1.1))
	for i in range(-60,61,15):
		if absi(i)<15: continue
		for side: int in [-1,1]:
			_lamp(root,A_CITY+Vector2(i,side*5))
			_lamp(root,A_CITY+Vector2(side*5,i))

# All eight wall runs are exactly 72 m long. The flat city terrace makes
# the same wall and crenellation meshes reusable across the full perimeter.
func _arlis_wall_batch(parent: Node3D, runs: Array, stone: Material) -> void:
	var walls: Array = []
	var caps: Array = []
	for run: Array in runs:
		var a: Vector2 = run[0]
		var b: Vector2 = run[1]
		var yaw_angle := atan2(-(b.y-a.y),b.x-a.x)
		var basis := Basis(Vector3.UP,yaw_angle)
		for i in 24:
			var p := a.lerp(b,(float(i)+0.5)/24.0)
			var h := _height(p.x,p.y)
			walls.append(Transform3D(basis,Vector3(p.x,h+1.2,p.y)))
			for j in 2:
				var q := a.lerp(b,(float(i)+(float(j)+0.5)/2.0)/24.0)
				caps.append(Transform3D(basis,Vector3(q.x,h+4.5,q.y)))
			for k in 3:
				_block(a.lerp(b,(float(i)+(float(k)+0.5)/3.0)/24.0),Vector2(0.8,0.8))
	_multimesh(parent,_shape("box",Vector3(3.05,6.0,1.3)),walls,stone,"ArlisWallSections")
	_multimesh(parent,_shape("box",Vector3(0.72,0.65,1.45)),caps,stone,"ArlisBattlements")

func _arlis_cavern(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ArlisWaterfallCavern"
	parent.add_child(root)
	var rock := Props.rock_material(Color("626873"), 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 905
	# Heightfield cut supplies the floor and walls; the roof is separate geometry.
	# Roof segments follow the corridor and widen across the central chamber.
	for segment in [[Vector2(812,1630),Vector2(735,1630)], [A_CHAMBER,A_BEND], [A_BEND,Vector2(692,1548)]]:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var axis := (b-a).normalized()
		var heading := atan2(axis.x,axis.y)
		var count := ceili(a.distance_to(b)/6.0)
		for i in count+1:
			var p := a.lerp(b,float(i)/float(count))
			var half := 32.0 if p.distance_to(A_CHAMBER)<24.0 else 16.0
			var roof_y := 31.0 + rng.randf_range(-0.7,0.7)
			_part(root,"box",Vector3(half*2,8.0,8.5),Vector3(p.x,roof_y,p.y),rock,Vector3(0,heading,0))
	# The roof is dressed with irregular rock silhouettes; the high mountain terrain
	# remains on both sides of the cut. Instancing avoids a draw call per boulder.
	var slabs: Array = [[],[],[],[]]
	for segment: Array in [[Vector2(812,1630),A_CHAMBER],[A_CHAMBER,A_BEND],[A_BEND,Vector2(692,1548)]]:
		var a: Vector2 = segment[0]
		var b: Vector2 = segment[1]
		var axis := (b-a).normalized()
		var side := Vector2(-axis.y,axis.x)
		var count := ceili(a.distance_to(b)/7.0)
		for i in count+1:
			var p := a.lerp(b,float(i)/float(count))
			var width := 25.0 if p.distance_to(A_CHAMBER)<24.0 else 12.0
			for j in 3:
				var q := p+side*(j-1)*width*0.67
				var basis := Basis(Vector3.UP,rng.randf()*TAU)*Basis.from_scale(Vector3(width*0.52,rng.randf_range(4.0,8.0),7.0))
				slabs[rng.randi_range(0,3)].append(Transform3D(basis,Vector3(q.x,34.5,q.y)))
	for variant in 4:
		_multimesh(root,Props.mesh("rock",variant),slabs[variant],rock,"ArlisVaultRock_%d"%variant)
	# Restore the visible mountain surface over the excavated corridor. This
	# is a visual cap, not a second walkable floor: the heightfield still
	# supplies the continuous path through the cavern underneath.
	_arlis_mountain_cap(root,rock)
	# Rock lip and waterfall curtain in front of the cave mouth. No solid obstacle
	# is registered for the curtain, so the shallow ford remains traversable.
	_part(root,"box",Vector3(10,6,24),Vector3(810,43,1630),rock)
	for side: int in [-1,1]:
		_part(root,"box",Vector3(12,27,6),Vector3(815,30.5,1630+side*12),rock)
		_block(Vector2(815,1630+side*12),Vector2(6,3))
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix;
void fragment() {
	float a = sin(UV.x * 91.0 + sin(UV.y * 18.0 - TIME * 5.0) * 1.7);
	float b = sin(UV.y * 75.0 + TIME * 13.0 + sin(UV.x * 67.0));
	float foam = smoothstep(0.2, 0.92, a * 0.65 + b * 0.35);
	float edge = smoothstep(0.0, 0.09, UV.x) * (1.0 - smoothstep(0.91, 1.0, UV.x));
	ALBEDO = mix(vec3(0.19,0.59,0.70),vec3(0.91,0.98,1.0),foam);
	ALPHA = edge * (0.48 + foam * 0.40);
}
"""
	var water := ShaderMaterial.new()
	water.shader = shader
	var curtain := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(20,28)
	curtain.mesh = plane
	curtain.material_override = water
	curtain.position = Vector3(822,31,1630)
	curtain.rotation.y = PI/2
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curtain)
	# Turbulent whitewater at the foot, using the same animated curtain material
	# on a horizontal sheet; the river itself is generated by the existing system.
	var splash := MeshInstance3D.new()
	var foam_plane := QuadMesh.new()
	foam_plane.size = Vector2(13,21)
	splash.mesh = foam_plane
	splash.material_override = water
	splash.rotation.x = -PI/2
	splash.position = Vector3(825,17.08,1630)
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(splash)
	var crystal := Props.flat(Color("70c6d3"),0.25,Color("319aab"))
	crystal.emission_energy_multiplier = 1.8
	for center: Vector2 in [A_CHAMBER, A_BEND, Vector2(780,1630), Vector2(698,1568)]:
		for side: int in [-1,1]:
			var at: Vector2 = center+Vector2(0,side*7) if center.y==1630 else center+Vector2(side*7,0)
			var base := _anchor(root,at,0.0,A_FLOOR)
			for j in 3:
				var tall := rng.randf_range(1.8,4.0)
				_part(base,"cone",Vector3(0.55,tall,0),Vector3(j*0.7,tall*0.5,0),crystal,Vector3(0,0,(j-1)*0.18))
			_block(at+Vector2(0.7,0),Vector2(1.5,0.7))
		var light := OmniLight3D.new()
		light.position = Vector3(center.x,A_FLOOR+5,center.y)
		light.light_color = Color("72d4e0")
		light.light_energy = 1.6
		light.omni_range = 20.0
		root.add_child(light)

func _arlis_roof_contains(p: Vector2) -> bool:
	if p.x>810.0 or p.y<1550.0: return false
	return _arlis_cave_distance(p)<13.5 or p.distance_to(A_CHAMBER)<30.5

func _arlis_mountain_cap(parent: Node3D, rock: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(1549,1661,3):
		for x in range(667,811,3):
			var center := Vector2(x+1.5,z+1.5)
			if not _arlis_roof_contains(center): continue
			var corners: Array[Vector2] = [Vector2(x,z),Vector2(x+3,z),Vector2(x,z+3),Vector2(x+3,z+3)]
			for k: int in [0,1,2,1,3,2]:
				var p := corners[k]
				var h := maxf(35.0,super._landform_height(p.x,p.y))
				surface.set_uv(p*0.15)
				surface.add_vertex(Vector3(p.x,h,p.y))
	surface.generate_normals()
	var cap := MeshInstance3D.new()
	cap.name = "ArlisMountainCanopy"
	cap.mesh = surface.commit()
	cap.material_override = rock
	parent.add_child(cap)

func _arlis_volcano(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ArlisVolcano"
	parent.add_child(root)
	var basalt := Props.rock_material(Color("393238"),0.65)
	var lava_shader := Shader.new()
	lava_shader.code = """
shader_type spatial;
render_mode cull_disabled;
void fragment() {
	vec2 p = UV * vec2(8.0, 15.0);
	float flow = sin(p.y * 2.2 - TIME * 1.4 + sin(p.x * 3.2));
	float veins = abs(sin(p.x * 2.7 + flow * 1.2 + sin(p.y)));
	float hot = 1.0 - smoothstep(0.10, 0.48, veins);
	vec3 base = mix(vec3(0.16,0.035,0.02),vec3(1.0,0.27,0.025),hot);
	ALBEDO = base;
	EMISSION = base * (0.4 + hot * 2.7);
	ROUGHNESS = 0.74;
}
"""
	var lava := ShaderMaterial.new()
	lava.shader = lava_shader
	var crater_y := _height(A_VOLCANO.x,A_VOLCANO.y)+1.0
	_part(root,"cylinder",Vector3(8,0.35,8),Vector3(A_VOLCANO.x,crater_y,A_VOLCANO.y),lava)
	# The crater is a hazard, not walkable terrain.
	_block(A_VOLCANO,Vector2(8,8))
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed+906
	for i in 24:
		var angle := float(i)*TAU/24.0
		var p := A_VOLCANO+Vector2(cos(angle),sin(angle))*rng.randf_range(53,64)
		var h := _height(p.x,p.y)
		_part(root,"cone",Vector3(1.5,4,0),Vector3(p.x,h+1.7,p.y),basalt,Vector3(0,angle,0.2))
		_block(p,Vector2(1.3,1.3))
	# Basalt outcrops on the slopes, conforming to the terrain. Batch the meshes.
	var outcrops: Array = [[],[],[],[]]
	for i in 85:
		var angle := rng.randf()*TAU
		var radius := rng.randf_range(23.0,63.0)
		var p := A_VOLCANO+Vector2(cos(angle),sin(angle))*radius
		# Keep the route around the eastern flank clear.
		if p.x>A_VOLCANO.x+37 and absf(p.y-A_VOLCANO.y)<42: continue
		var scale_factor := rng.randf_range(1.0,3.7)
		var basis := Basis(Vector3.UP,angle)*Basis.from_scale(Vector3(scale_factor,scale_factor*1.4,scale_factor))
		outcrops[i%4].append(Transform3D(basis,Vector3(p.x,_height(p.x,p.y)-0.2,p.y)))
		_block(p,Vector2.ONE*scale_factor*0.55)
	for variant in 4:
		_multimesh(root,Props.mesh("rock",variant),outcrops[variant],basalt,"Basalt_%d"%variant)
	# Two lava tongues down the remote western flank. The terrain-conforming
	# ribbons are separate from the heightfield and their cells are blocked.
	for angle in [2.4,3.35]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 26:
			var inner := 12.0+float(i)*1.8
			var outer := inner+1.8
			var pts: Array[Vector3] = []
			for radius: float in [inner,outer]:
				var direction := Vector2(cos(float(angle)+sin(radius*0.17)*0.13),sin(float(angle)+sin(radius*0.17)*0.13))
				var side := Vector2(-direction.y,direction.x)
				var middle := A_VOLCANO+direction*radius
				var half_width := lerpf(1.7,0.65,smoothstep(32.0,59.0,radius))
				for flank: int in [-1,1]:
					var p := middle+side*half_width*flank
					pts.append(Vector3(p.x,_height(p.x,p.y)+0.28,p.y))
				_block(middle,Vector2.ONE*(half_width+0.5))
			for k: int in [0,2,1,1,2,3]:
				surface.set_uv(Vector2(float(k%2),(float(i)+floorf(float(k)/2.0))*0.05))
				surface.add_vertex(pts[k])
		surface.generate_normals()
		var flow := MeshInstance3D.new()
		flow.mesh = surface.commit()
		flow.material_override = lava
		flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(flow)
	# Small emissive fissures on the crater rim, with a safe route outside.
	for i in 9:
		var p := A_VOLCANO+Vector2(cos(i*0.7),sin(i*0.7))*12.0
		_part(root,"box",Vector3(1.0,0.3,2.5),Vector3(p.x,_height(p.x,p.y)+0.1,p.y),lava,Vector3(0,i*0.7,0))

func _arlis_ruins(parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "ArlisAncientCity"
	parent.add_child(root)
	var stone := Props.rock_material(Color("a79c80"),0.45)
	var dark := Props.rock_material(Color("625e54"),0.5)
	var glow := Props.flat(Color("71c4b7"),0.3,Color("307d79"))
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed+907
	# Processional avenue, ruined residential blocks and a monumental colonnade.
	for side: int in [-1,1]:
		for row in 4:
			var at := A_RUINS+Vector2(side*float(12+row*9),-15)
			var h := _height(at.x,at.y)
			var tall := rng.randf_range(3.0,8.0)
			_part(root,"cylinder",Vector3(1.25,0.65,1.25),Vector3(at.x,h+0.3,at.y),dark)
			_part(root,"cylinder",Vector3(0.8,tall,0.68),Vector3(at.x,h+tall*0.5+0.65,at.y),stone)
			_block(at,Vector2(1.2,1.2))
		for row in 3:
			var at := A_RUINS+Vector2(side*30,8+row*12)
			var h := _height(at.x,at.y)
			_part(root,"box",Vector3(9,0.5,8),Vector3(at.x,h+0.1,at.y),dark)
			for flank: int in [-1,1]:
				var wall_at := at+Vector2(flank*4,0)
				var tall := rng.randf_range(2.0,4.5)
				_part(root,"box",Vector3(0.7,tall,8),Vector3(wall_at.x,h+tall/2,wall_at.y),stone)
				_block(wall_at,Vector2(0.5,4.0))
	# Ruined terraces and broken perimeter walls create a layered skyline while
	# leaving north/south and east/west access to the central ritual court.
	for side: int in [-1,1]:
		for row in 5:
			var at := A_RUINS+Vector2(side*47,-32+row*15)
			if row==2: continue
			var h := _height(at.x,at.y)
			var tall := rng.randf_range(1.5,5.5)
			_part(root,"box",Vector3(1.5,tall,10.0),Vector3(at.x,h+tall*0.5,at.y),stone)
			_block(at,Vector2(0.85,5))
		for row in 3:
			var at := A_RUINS+Vector2(side*(14+row*12),-35)
			var h := _height(at.x,at.y)
			_part(root,"box",Vector3(8,1.0,7),Vector3(at.x,h+0.3,at.y),dark)
			_part(root,"box",Vector3(7,3.0,1),Vector3(at.x,h+2,at.y-3),stone)
			_block(at+Vector2(0,-3),Vector2(3.6,0.6))
	var temple := A_RUINS+Vector2(0,-32)
	var y := _height(temple.x,temple.y)
	for side: int in [-1,1]:
		var at := temple+Vector2(side*9,0)
		_part(root,"box",Vector3(3,13,4),Vector3(at.x,y+6.5,at.y),stone)
		_part(root,"box",Vector3(0.35,7,0.4),Vector3(at.x,y+7,at.y+2.05),glow)
		_block(at,Vector2(1.5,2))
	_part(root,"box",Vector3(21,2,4),Vector3(temple.x,y+13,temple.y),dark)
	for i in 8:
		var at := A_RUINS+Vector2(cos(i*TAU/8),sin(i*TAU/8))*8
		_part(root,"box",Vector3(1.5,0.2,1.5),Vector3(at.x,_height(at.x,at.y)+0.1,at.y),glow,Vector3(0,i*TAU/8,0))

func _build_labels(parent: Node3D) -> void:
	super._build_labels(parent)
	for entry in [["アーリスの街",A_CITY,20.0],["アーリス大瀑布",A_MOUTH,32.0],["水晶の大洞窟",A_CHAMBER,7.0],["黒焔火山",A_VOLCANO,14.0],["古代文明の街",A_RUINS,16.0]]:
		var label := Label3D.new()
		label.text = entry[0]
		var p: Vector2 = entry[1]
		label.position = Vector3(p.x,_height(p.x,p.y)+entry[2],p.y)
		label.font_size = 42
		label.pixel_size = 0.03
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color("fff2cb")
		label.outline_modulate = Color("243e47")
		label.visibility_range_end = 250.0
		parent.add_child(label)

func _region() -> String:
	var p := Vector2(player.position.x,player.position.z)
	if Rect2(A_CITY-A_HALF,A_HALF*2).has_point(p): return "アーリスの街"
	if p.distance_to(A_RUINS)<55: return "古代文明の街"
	if p.distance_to(A_VOLCANO)<70: return "黒焔火山"
	if p.distance_to(A_MOUTH)<23: return "アーリス大瀑布"
	if _arlis_cave_distance(p)<10 or p.distance_to(A_CHAMBER)<28: return "水晶の大洞窟"
	if p.distance_to(A_MOUNTAIN)<112: return "アーリス山"
	return super._region()

func _ready() -> void:
	super._ready()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view=") and A_VIEWS.has(arg.get_slice("=",1)):
			var shot: Array = A_VIEWS[arg.get_slice("=",1)]
			var from: Vector3 = shot[0]
			from.y += _height(from.x,from.z)
			var direction := ((shot[1] as Vector3)-from).normalized()
			overview = true
			distance = 20.0
			focus = from+direction*distance
			yaw = atan2(-direction.x,-direction.z)
			pitch = asin(-direction.y)
			_update_camera()
