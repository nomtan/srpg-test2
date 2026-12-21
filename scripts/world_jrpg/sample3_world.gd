extends "res://scripts/world_jrpg/open_field_world.gd"
## A traversable coastal relief, not a map painted onto a plane. The existing
## explorer, party/weapon controls, time/weather, SRPG mode and HUD remain in use.
const Atlas = preload("res://scripts/world_jrpg/sample3_terrain.gd")
const Buildings = preload("res://scripts/world_jrpg/sample3_landmarks.gd")
const GROUND_SHADER = preload("res://scripts/world_jrpg/sample3_ground.gdshader")
const DELTA_WATER = preload("res://scripts/world_jrpg/sample3_water.gdshader")
const LANE_SHADER = preload("res://scripts/world_jrpg/sample3_lanes.gdshader")
const TRAILHEAD := Vector2(294,386)
const HOUSES := [
	# Market hamlet clustered around a branching lane; rotations face the square.
	Vector3(324,357,1.1),Vector3(337,343,0.28),Vector3(346,353,-0.45),Vector3(356,358,-1.0),
	Vector3(358,368,-1.22),Vector3(343,384,-2.9),Vector3(333,380,2.9),Vector3(320,384,2.6),
	Vector3(307,364,.8),Vector3(302,388,2.1),Vector3(317,347,.52),Vector3(349,340,-.32),
	# Outlying fields and the ferryman's lodge.
	Vector3(189,364,1.78),Vector3(207,416,-1.0),Vector3(253,413,.32),Vector3(373,404,.3),
	Vector3(452,369,-.1),Vector3(473,310,1.5),Vector3(502,283,-1.7),Vector3(153,369,0.7)]
var land: Atlas
var roads_mat: ShaderMaterial
var foliage_mat: ShaderMaterial
var crops_mat: ShaderMaterial
var fall_mat: ShaderMaterial

func _ready() -> void:
	var tick := Time.get_ticks_msec()
	extent = Atlas.EXT.x
	land = Atlas.new()
	terrain_material = _material(GROUND_SHADER)
	roads_mat = _material(LANE_SHADER)
	crops_mat = _material(LANE_SHADER)
	crops_mat.set_shader_parameter("crops",true)
	lake_material = _material(DELTA_WATER)
	fall_mat = _material(DELTA_WATER)
	fall_mat.set_shader_parameter("falls",true)
	_build_relief()
	_build_tide()
	_build_crags()
	_build_headwaters()
	_build_landmark_set()
	_build_lanes()
	_build_crops()
	_build_groves()
	_index_obstacles()
	_setup_view()
	camera.far = 3000.
	field_weather.apply_conditions(1,0,1)
	field_weather.sun.directional_shadow_max_distance = 500.
	_setup_hud()
	_spawn_characters()
	_focus_player()
	yaw=-.45
	pitch=.32
	distance=15
	_update_camera()
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--time="): field_weather.apply_conditions(maxi(0,["morning","day","evening","night"].find(arg.get_slice("=",1))),field_weather.weather_index)
		if arg.begins_with("--weather="): field_weather.apply_conditions(field_weather.time_index,maxi(0,["clear","rain","cloudy","snow"].find(arg.get_slice("=",1))))
		if arg.begins_with("--season="): field_weather.apply_conditions(field_weather.time_index,field_weather.weather_index,maxi(0,["spring","summer","autumn","winter"].find(arg.get_slice("=",1))))
		if arg.begins_with("--spawn="):
			var coords := arg.get_slice("=",1).split_floats(",")
			if coords.size()==2 and is_walkable_at(coords[0],coords[1]):
				player.position=Vector3(coords[0],_surface(coords[0],coords[1])+.05,coords[1])
				_focus_player()
				_update_camera()
	var view_id := "explore"
	for arg in args:
		if arg.begins_with("--view="): view_id=arg.get_slice("=",1)
	if view_id!="explore" and view_id!="spawn": _atlas_view(view_id)
	if "--hide-hud" in args:
		hud.visible=false
		field_weather.controls.visible=false
	print("[JRPGWorld3] Coastal world ready in ",Time.get_ticks_msec()-tick," ms. Spawn: ",player.position)
	if "--sample-capture" in args:
		var dir := "user://"
		for arg in args:
			if arg.begins_with("--capture-dir="): dir=arg.get_slice("=",1)
		await get_tree().create_timer(.45).timeout
		await RenderingServer.frame_post_draw
		var file:=dir.path_join("sample3_%s.png"%view_id)
		var err:=get_viewport().get_texture().get_image().save_png(file)
		print("[JRPGWorld3] Capture ",file,": ",error_string(err))
		get_tree().quit(0 if err==OK else 1)

func _spawn_sparring_partner(spawn:Vector2)->void:
	# Leave the center of the trade road open; the sparring target stands on its shoulder.
	super._spawn_sparring_partner(spawn+Vector2(0,-3.6))

func _material(shader_file: Shader) -> ShaderMaterial:
	var out:=ShaderMaterial.new()
	out.shader=shader_file
	return out

func _expanded_height(x:float,z:float)->float: return land.sample(Vector2(x,z)) if land else 0.0
func _height(x:float,z:float)->float: return _expanded_height(x,z)
func _surface(x:float,z:float)->float:
	if not land: return 0.
	var p:=Vector2(x,z)
	if land.deck(p): return Atlas.EAST_DECK
	if absf(x-Atlas.WEST_BRIDGE.x)<=21 and absf(z-Atlas.WEST_BRIDGE.y)<=2.7: return Atlas.WEST_DECK
	var local:=p-Atlas.CROWN
	var h:=land.sample(p)
	if absf(local.x)<60 and absf(local.y)<47: h+=Buildings.citadel_height_at(local.x,local.y)
	return h
func _water_level(x:float,z:float)->float: return land.water(Vector2(x,z))
func _water_depth(x:float,z:float)->float: return _water_level(x,z)-_surface(x,z)
func get_gameplay_height(x:float,z:float)->float: return _surface(x,z)
func _obstacle_at(p:Vector2)->bool:
	var ward:=p-Vector2(112,302)
	if absf(ward.x)<33 and absf(ward.y)<15 and Buildings.lower_ward_solid_at(ward.x,ward.y): return true
	var rim:=p-Atlas.VILLAGE_AT
	if absf(rim.x)<33 and absf(rim.y)<27 and Buildings.village_rim_solid_at(rim.x,rim.y): return true
	var local:=p-Atlas.CROWN
	if absf(local.x)<=58 and absf(local.y)<=43 and Buildings.citadel_solid_at(local.x,local.y): return true
	return super._obstacle_at(p)
func is_walkable_at(x:float,z:float)->bool:
	return x>=2 and x<Atlas.EXT.x-2 and z>=2 and z<Atlas.EXT.y-2 and _water_depth(x,z)<=WADE_DEPTH and get_slope_at(x,z)<=1.05 and not _obstacle_at(Vector2(x,z))
func get_biome_at(x:float,z:float)->int:
	var p:=Vector2(x,z)
	if p.distance_to(Atlas.VILLAGE_AT)<35 or p.distance_to(Atlas.CROWN)<57: return Biomes.Biome.SETTLEMENT
	if land.field_at(p)>=0: return Biomes.Biome.FARMLAND
	if land.grove(p)>.45: return Biomes.Biome.FOREST
	if _height(x,z)>45: return Biomes.Biome.MOUNTAIN
	if _height(x,z)<3: return Biomes.Biome.LAKESHORE
	return Biomes.Biome.PLAINS
func get_biome_weights(x:float,z:float)->Dictionary: return {get_biome_at(x,z):1.0}
func _field_materials()->Array[ShaderMaterial]:
	var all_mats:=super._field_materials()
	all_mats.append_array([roads_mat,crops_mat])
	if foliage_mat: all_mats.append(foliage_mat)
	return all_mats
func _sync_conditions()->void:
	if not field_weather: return
	var key:=int((field_weather.season_index*4+field_weather.time_index)*4+field_weather.weather_index)
	if conditions_key==key:return
	conditions_key=key
	var wet:=1.0 if field_weather.weather_index==1 else 0.
	var snow:=0.8 if field_weather.weather_index==3 else 0.
	for material in _field_materials():
		material.set_shader_parameter("season",field_weather.season_index)
		material.set_shader_parameter("wetness",wet)
		material.set_shader_parameter("snow_cover",snow)
	for material in Vegetation.shader_materials(): material.set_shader_parameter("wind_strength",[1.,1.7,1.3,.6][field_weather.weather_index])
	# Thin maritime haze without washing out the distant mountains at the survey camera.
	field_weather.base_fog = [0.0018,0.009,0.0045,0.007][field_weather.weather_index] * .32

func _region()->String:
	var p:=Vector2(player.position.x,player.position.z)
	if p.distance_to(Atlas.CROWN)<80: return "西の砦・白石城"
	if p.distance_to(Atlas.VILLAGE_AT)<47: return "麦畑の宿場"
	if p.y<184 and p.x<240: return "水門の段瀑"
	if p.distance_to(Atlas.BRIDGE_AT)<42: return "潮路の橋"
	if p.distance_to(Vector2(250,197))<93: return "碧鏡湖"
	return "西海岸の丘陵"
func _setup_hud()->void:
	super._setup_hud()
	for label:Label in hud.find_children("*","Label",true,false):
		if label.text.begins_with("WASD"):
			label.text=label.text.replace("5 : 絶景（見晴らしの丘）","1 : 海岸全景　2 : 白石城　3 : 段瀑　4 : 河口　5 : 宿場")
func _process(delta:float)->void:
	super._process(delta)
	if mode=="explore" and prompt_text and not prompt_text.text.begins_with("E /"):
		prompt_text.text="宿場から西の白石城へ。東の石橋を渡ると河口の山道へ続く。"
func _preset(index:int)->void:
	_atlas_view(["overview","citadel","falls","river","hamlet"][clampi(index-1,0,4)])
func _atlas_view(key:String)->void:
	var shots:={
		"overview":[Vector3(332,338,645),Vector3(314,12,260)],
		"citadel":[Vector3(198,102,367),Vector3(115,56,241)],
		"falls":[Vector3(242,58,249),Vector3(191,38,148)],
		"river":[Vector3(508,96,420),Vector3(411,7,257)],
		"hamlet":[Vector3(405,59,445),Vector3(330,11,366)]}
	if not shots.has(key): return
	var pos:Vector3=shots[key][0]
	focus=shots[key][1]
	var v:=pos-focus
	distance=v.length()
	yaw=atan2(v.x,v.z)
	pitch=asin(v.y/distance)
	overview=true
	_update_camera()

func _layer(label:String)->Node3D:
	var out:=Node3D.new()
	out.name=label
	add_child(out)
	return out
func _attach_geometry(parent:Node3D,label:String,verts:PackedVector3Array,norms:PackedVector3Array,colors:PackedColorArray,ids:PackedInt32Array,material:Material,tex:=PackedVector2Array())->MeshInstance3D:
	var inst:=MeshInstance3D.new()
	inst.name=label
	inst.mesh=_array_mesh(verts,norms,colors,ids,material,tex)
	parent.add_child(inst)
	return inst
func _rect_tris(ids:PackedInt32Array,a:int,b:int,c:int,d:int)->void:
	ids.append_array(PackedInt32Array([a,b,c,b,d,c]))

func _build_relief()->void:
	var terraces:=_layer("TerracesAndMountainChain")
	var verts:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var colors:=PackedColorArray()
	var ids:=PackedInt32Array()
	for iz in Atlas.ROWS:
		for ix in Atlas.COLS:
			var p:=Vector2(ix*Atlas.STEP,iz*Atlas.STEP)
			var h:=land.heightgrid[iz*Atlas.COLS+ix]
			verts.append(Vector3(p.x,h,p.y))
			var left:=land.heightgrid[iz*Atlas.COLS+maxi(ix-1,0)]
			var right:=land.heightgrid[iz*Atlas.COLS+mini(ix+1,Atlas.COLS-1)]
			var back:=land.heightgrid[maxi(iz-1,0)*Atlas.COLS+ix]
			var front:=land.heightgrid[mini(iz+1,Atlas.ROWS-1)*Atlas.COLS+ix]
			normals.append(Vector3(left-right,2*Atlas.STEP,back-front).normalized())
			var alpine:=maxf(1.-smoothstep(121.,166.,p.y),smoothstep(463.,538.,p.x)*(1.-smoothstep(295,332,p.y)))
			if absf(p.x-188)<58 and p.y>93 and p.y<193: alpine*=.25
			colors.append(Color(alpine,0,0,1))
			if ix<Atlas.COLS-1 and iz<Atlas.ROWS-1:
				var k:=iz*Atlas.COLS+ix
				_rect_tris(ids,k,k+1,k+Atlas.COLS,k+Atlas.COLS+1)
	_attach_geometry(terraces,"SurveyedRelief",verts,normals,colors,ids,terrain_material)

func _build_tide()->void:
	var root:=_layer("TidalWater")
	var vs:=PackedVector3Array()
	var ns:=PackedVector3Array()
	var cs:=PackedColorArray()
	var ids:=PackedInt32Array()
	# An opaque blue ocean extends past the map. The coastal grid itself is clipped
	# to submerged cells, so it does not cover low roads or overlap inland pools.
	var xs:=[-1900.,-280.,-18.]
	var zs:=[-1800.,-280.,-18.]
	for i in Atlas.COLS: xs.append(i*Atlas.STEP)
	for i in Atlas.ROWS: zs.append(i*Atlas.STEP)
	xs.append_array([680.,1050.,2500.]); zs.append_array([548.,910.,2400.])
	for iz in zs.size():
		for ix in xs.size():
			var p:=Vector2(xs[ix],zs[iz])
			var h:=land.sample(p)
			vs.append(Vector3(p.x,0,p.y)); ns.append(Vector3.UP); cs.append(Color(clampf(-h/24.,0,1),0,0,1))
			if ix+1<xs.size() and iz+1<zs.size():
				if h>1. and land.sample(Vector2(xs[ix+1],p.y))>1. and land.sample(Vector2(p.x,zs[iz+1]))>1. and land.sample(Vector2(xs[ix+1],zs[iz+1]))>1.:continue
				var k:=iz*xs.size()+ix
				_rect_tris(ids,k,k+1,k+xs.size(),k+xs.size()+1)
	var sea:=_attach_geometry(root,"SeaLakeAndEstuary",vs,ns,cs,ids,lake_material)
	sea.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_headwaters()->void:
	var root:=_layer("CascadeHeadwaters")
	var vs:=PackedVector3Array();var ns:=PackedVector3Array();var cs:=PackedColorArray();var ids:=PackedInt32Array()
	var cuts:=12
	for i in 179:
		var z:=101.+i*.5
		var cx:=land.stream_x(z);var y:=land.stream_level(z)
		for j in cuts+1:
			var u:=float(j)/cuts
			var x:=cx+(u*2.-1.)*land.stream_width(z)
			var depth:=maxf(.1,y-land.sample(Vector2(x,z)))
			vs.append(Vector3(x,y+.16,z));ns.append(Vector3(0,1,-(land.stream_level(z+.25)-land.stream_level(z-.25))/.5).normalized())
			cs.append(Color(depth/24.,0,0,1))
			if i<178 and j<cuts:
				var k:=i*(cuts+1)+j
				_rect_tris(ids,k,k+1,k+cuts+1,k+cuts+2)
	_attach_geometry(root,"TwinFalls",vs,ns,cs,ids,fall_mat).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _place_feature(node:Node3D,parent:Node3D,p:Vector2,face:=0.0,at_y:=NAN)->void:
	parent.add_child(node)
	node.position=Vector3(p.x,_height(p.x,p.y) if is_nan(at_y) else at_y,p.y)
	node.rotation.y=face

func _build_landmark_set()->void:
	var root:=_layer("CitadelMarketAndCrossings")
	_place_feature(Buildings.citadel(),root,Atlas.CROWN,0.,Atlas.CASTLE_DECK)
	_place_feature(Buildings.lower_ward(),root,Vector2(112,302),0.,33.)
	var vh:=_height(Atlas.VILLAGE_AT.x,Atlas.VILLAGE_AT.y)
	_place_feature(Buildings.village_rim(func(x:float,z:float)->float: return _height(Atlas.VILLAGE_AT.x+x,Atlas.VILLAGE_AT.y+z)-vh),root,Atlas.VILLAGE_AT)
	_place_feature(Buildings.ruins(),root,Vector2(land.stream_x(108.),108),.03,64.)
	_place_feature(Buildings.bridge(40.,6.3),root,Atlas.BRIDGE_AT,PI*.5,Atlas.EAST_DECK)
	_place_feature(Buildings.bridge(42.,5.4),root,Atlas.WEST_BRIDGE,0.,Atlas.WEST_DECK)
	var mortar:=StandardMaterial3D.new()
	mortar.albedo_color=Color("655f50")
	mortar.roughness=1.0
	for i in HOUSES.size():
		var row:Vector3=HOUSES[i]
		var p:=Vector2(row.x,row.y)
		var house:=Buildings.house(i%3)
		_place_feature(house,root,p,row.z)
		# Old cottages have a short stone plinth. Continue it below the floor
		# into the hillside rather than leaving the downhill corner floating.
		var footprint:=Vector2(6.48 if i%3==2 else 7.58,6.38 if i%3==1 else 5.58)
		var base:=_part(house,"box",Vector3(footprint.x,4.,footprint.y),Vector3(0,-2.,0),mortar)
		base.name="BuriedFoundation"
		_block(p,Vector2(3.6,2.8))
	# The restored headgate piers straddle the mountain spring.
	_block(Vector2(land.stream_x(108.)-7,108),Vector2(2,2))
	_block(Vector2(land.stream_x(108.)+7,108),Vector2(2,2))

func _build_lanes()->void:
	var road_root:=_layer("TradeRoads")
	var vs:=PackedVector3Array();var ns:=PackedVector3Array();var cs:=PackedColorArray()
	var uvs:=PackedVector2Array();var ids:=PackedInt32Array()
	for line in Atlas.ROADS:
		var width:float=line[0]
		var knots:Array=line[1]
		var curve:=Curve2D.new()
		for i in knots.size():
			var delta:Vector2=(knots[mini(i+1,knots.size()-1)]-knots[maxi(i-1,0)])*.10
			curve.add_point(knots[i],-delta,delta)
		curve.bake_interval=.56
		var points:=curve.get_baked_points()
		var base:=vs.size()
		for j in points.size():
			var t:Vector2=(points[mini(j+1,points.size()-1)]-points[maxi(0,j-1)]).normalized()
			var across:=Vector2(t.y,-t.x)
			var mid:=points[j]
			for k in 11:
				var u:=k*.10
				var p:=mid+across*(2.*u-1.)*(width+.40*land.detail.get_noise_2dv(mid*.7))
				vs.append(Vector3(p.x,_height(p.x,p.y)+.100,p.y));ns.append(_ground_normal(p.x,p.y));cs.append(Color.WHITE);uvs.append(Vector2(u,float(j)))
			if j==points.size()-1 or land.deck(mid) or (absf(mid.x-201)<21. and absf(mid.y-242)<3.): continue
			for k in 10:
				var a:=base+j*11+k
				_rect_tris(ids,a,a+1,a+11,a+12)
	var path:=_attach_geometry(road_root,"PackedEarthLanes",vs,ns,cs,ids,roads_mat,uvs)
	path.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_crops()->void:
	var root:=_layer("StripFields")
	var vs:=PackedVector3Array();var ns:=PackedVector3Array();var cs:=PackedColorArray()
	var uv:=PackedVector2Array();var ids:=PackedInt32Array()
	var palette:=[Color("bca659"),Color("a9a45b"),Color("897947"),Color("9caa64"),Color("c1af69"),Color("9f8b55")]
	for idx in Atlas.FIELDS.size():
		var row:Array=Atlas.FIELDS[idx]
		var center:Vector2=row[0];var half:Vector2=row[1];var rot:float=row[2]
		var nx:=ceili(half.x);var nz:=ceili(half.y)
		var start:=vs.size()
		for z in nz+1:
			for x in nx+1:
				var side:=float(x)/nx*2.-1.;var along:=float(z)/nz*2.-1.
				var local:=Vector2(side*half.x*(1.0-.09*along)+1.7*sin(along*1.8+idx),along*half.y)
				var p:=center+local.rotated(rot)
				vs.append(Vector3(p.x,_height(p.x,p.y)+.115,p.y))
				ns.append(_ground_normal(p.x,p.y));cs.append(palette[idx%palette.size()]);uv.append(local)
				if x<nx and z<nz:
					var k:=start+z*(nx+1)+x
					_rect_tris(ids,k,k+1,k+nx+1,k+nx+2)
	_attach_geometry(root,"CroppedParcels",vs,ns,cs,ids,crops_mat,uv).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_groves()->void:
	var root:=_layer("WindwardWoods")
	var meadow:=_layer("WaysideGrass")
	var rng:=RandomNumberGenerator.new()
	rng.seed=world_seed+521
	var groups:={}
	var paths_clear:=true
	for iz in range(11,Atlas.EXT.y-7,4):
		for ix in range(9,Atlas.EXT.x-8,4):
			var p:=Vector2(ix+rng.randf()*3.7,iz+rng.randf()*3.7)
			var h:=land.sample(p)
			if h<2.1 or h>72.: continue
			var dense:=land.grove(p)
			var island:=false
			for at:Vector4 in Atlas.ISLES:
				if p.distance_to(Vector2(at.x,at.y))<at.w*.76: island=true;break
			if not island and rng.randf()>.025+.81*dense: continue
			if island and rng.randf()>.18:continue
			if land.field_at(p)>=0 or land.road_distance(p)<2.5 or _slope(p.x,p.y)>.8:continue
			var dc:=(p-Atlas.CROWN).abs()
			if dc.x<60. and dc.y<42.:continue
			if p.distance_to(Atlas.VILLAGE_AT)<42 or p.distance_to(TRAILHEAD)<9:continue
			if absf(p.x-land.stream_x(p.y))<land.stream_width(p.y)+4 and p.y<188:continue
			paths_clear=true
			for house:Vector3 in HOUSES:
				if p.distance_squared_to(Vector2(house.x,house.y))<64:paths_clear=false;break
			if not paths_clear:continue
			var ever:=h>27. or (p.x>390 and p.y<300)
			var choices:=["toon_spruce","toon_fir","toon_tall"] if ever else ["toon_round","toon_oak","toon_tall","toon_umbrella"]
			var species:String=choices[rng.randi()%choices.size()]
			if not groups.has(species):groups[species]=[]
			var size:=rng.randf_range(.73,1.23)
			groups[species].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size),Vector3(p.x,h-.10,p.y)))
			_block(p,Vector2.ONE*.45*size)
			cover_cells[Vector2i(floori(p.x/CELL_SIZE),floori(p.y/CELL_SIZE))]="TREE"
	for species:String in groups:
		Vegetation.add_tree_chunk(root,species,groups[species])
	# Reuse the authored tree mesh/LODs, tint only this scene's instances.
	foliage_mat = _material(preload("res://scripts/world_jrpg/sample3_foliage.gdshader"))
	for tree: MultiMeshInstance3D in root.find_children("*","MultiMeshInstance3D",true,false): tree.material_override=foliage_mat
	# Keep close-range groundcover as real project grass. Group cells permit distance culling.
	for iz in range(70,475,36):
		for ix in range(25,613,36):
			var patches:=[];var norms:=[]
			for j in 62:
				var p:=Vector2(ix+rng.randf()*36.,iz+rng.randf()*36.)
				var h:=land.sample(p)
				if h<1.2 or h>46. or _slope(p.x,p.y)>.53 or land.field_at(p)>=0: continue
				if land.road_distance(p)<1.0:continue
				if absf(p.x-Atlas.CROWN.x)<57 and absf(p.y-Atlas.CROWN.y)<42:continue
				if p.distance_to(Atlas.VILLAGE_AT)<30:continue
				var norm:=_ground_normal(p.x,p.y)
				patches.append(Meadow.patch_transform(Vector3(p.x,h-.025,p.y),norm,rng.randf_range(.43,.77),rng.randf()*TAU))
				norms.append(norm)
			if not patches.is_empty(): Meadow.add_cell(meadow,patches,norms,"Grass_%d_%d"%[ix,iz])

# Weathered rock fins lean ENE along the fault. Three unequal rings instead
# of upward cones give each crag a cleft face, broken shoulder and knife edge.
func _build_crags()->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=2523
	var geo:=SurfaceTool.new()
	geo.begin(Mesh.PRIMITIVE_TRIANGLES)
	geo.set_material(terrain_material)
	var colors:=[Color("49474a"),Color("555254"),Color("5d5959"),Color("646061"),Color("514d4e"),Color("75716a")]
	for summit:Vector4 in Atlas.RIDGELINE:
		if summit.z<49:continue
		for shard in rng.randi_range(2,5):
			var p:=Vector2(summit.x,summit.y)+Vector2(rng.randf_range(-14,12),rng.randf_range(-14,13))
			var h:=land.sample(p)
			var radius:=rng.randf_range(6.0,12.0)*sqrt(summit.z/78.)
			var rise:=rng.randf_range(10.,26.)*(summit.z/85.)
			var az:=rng.randf_range(-.6,.65)
			var tilt:=Vector2(rise*rng.randf_range(.15,.54),rise*rng.randf_range(-.17,.08))
			var rings:Array=[]
			var sides:=rng.randi_range(4,6)
			for level in 3:
				var ring:=PackedVector3Array()
				for j in sides:
					var th:=TAU*j/sides
					var radial:=Vector2(cos(th)*radius,sin(th)*radius*.52).rotated(az)
					radial*=([1.55,.86,.24][level] as float)*rng.randf_range(.82,1.1)
					var fp:=p+radial+tilt*([0.,.21,.83][level] as float)
					var elev:=h+rise*([-.7,.12,.78][level] as float)+rng.randf_range(-1.3,2.)
					if level==0:elev=minf(elev,land.sample(fp)-1.5)
					ring.append(Vector3(fp.x,elev,fp.y))
				rings.append(ring)
			var cap:=Vector3(p.x+tilt.x,h+rise,p.y+tilt.y)
			for j in sides:
				var k:=(j+1)%sides
				var tint:Color=colors[rng.randi()%colors.size()]
				for tier in 2:
					_rock_face(geo,rings[tier][j],rings[tier][k],rings[tier+1][j],tint)
					_rock_face(geo,rings[tier][k],rings[tier+1][k],rings[tier+1][j],tint.lightened(.018))
				_rock_face(geo,rings[2][j],rings[2][k],cap,tint.lightened(.04))
	var obj:=MeshInstance3D.new()
	obj.name="FaultRidgeFins"
	obj.mesh=geo.commit()
	add_child(obj)

func _rock_face(geo:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,tint:Color)->void:
	var n:=(c-a).cross(b-a).normalized()
	for v:Vector3 in [a,b,c]:
		geo.set_color(Color(1.,clampf((tint.r-.23)*3.2,.15,.95),1.,1.));geo.set_normal(n);geo.add_vertex(v)
