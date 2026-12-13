extends RefCounted
## Independent plate and mantle layers on the shared standard 001 rig.
const Batch := preload("res://scripts/character_edit/knight_mesh.gd")
const FINISH := preload("res://scripts/character_edit/knight_finish.gdshader")
const IVORY := Color("#f3e9e3")
const SILVER := Color("#c7c0c2")
const PEARL := Color("#fff7ee")
const EDGE := Color("#55505a")
const INK := Color("#272334")
const ENAMEL := Color("#324776")
const HIDE := Color("#60443b")
const FLAP := Color("#836050")
const GOLD := Color("#f0b95c")
const SHADOW := Color("#999999")
const FOLD := Color("#cccccc")
var plate := _material(0)
var cloth := _material(1)
var tabard := _material(2)
var cowl := _material(3)
var armor_nodes: Array[Node3D] = []
var cape_nodes: Array[Node3D] = []
var armor_fit := []
var cape_fit := []
var pauldrons: Array[MeshInstance3D] = []
var speed := 0.0
var phase := 0.0


static func _material(section: int) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("section",section)
	return mat


static func _clear(nodes: Array[Node3D]) -> void:
	for part in nodes: part.free()
	nodes.clear()


func update(rig: Skeleton3D, armor: bool, cape: bool, color: Color, female: bool, heavy: float, muscle: float, slim: float) -> void:
	var width := 1.0 + heavy*0.26 + muscle*0.10 - slim*0.065
	var depth := 1.0 + heavy*0.46 + muscle*0.09 - slim*0.08
	var build := 1.0 + heavy*0.17 + muscle*0.12 - slim*0.06
	var fit := [female,heavy,muscle,slim]
	if armor_fit != fit or armor != (not armor_nodes.is_empty()):
		pauldrons.clear()
		_clear(armor_nodes)
		armor_fit = fit
		if armor:
			_torso(rig,width,depth,female)
			_waist(rig,width,depth)
			for side: int in [-1,1]:
				_arm(rig,side,build,female)
				_leg(rig,side,build,female)
	var mantle_fit := [width,depth,armor,female]
	if cape_fit != mantle_fit or cape != (not cape_nodes.is_empty()):
		_clear(cape_nodes)
		cape_fit = mantle_fit
		if cape: _mantle(rig,width,depth,armor,female)
	if cape:
		cloth.set_shader_parameter("dye",color)
		cowl.set_shader_parameter("dye",color)


func animate(rig: Skeleton3D, clip: String, delta: float, drive := 0.0) -> void:
	if armor_nodes.is_empty() and cape_nodes.is_empty(): return
	for j in pauldrons.size():
		var side := -1.0 if j==0 else 1.0
		var pad := pauldrons[j]
		var bone := (pad.get_parent() as BoneAttachment3D).bone_idx
		var rest := rig.get_bone_global_rest(bone)
		var direction := rig.get_bone_global_pose(bone).basis.y
		var spread := smoothstep(0.25,0.95,absf(direction.x))
		var tilt := Basis(Vector3.BACK,-side*spread*0.54)
		var lift := Vector3(-side*0.018,0.024,0.0)*spread
		pad.transform = rest.affine_inverse()*Transform3D(tilt,rest.origin+lift-tilt*rest.origin)
	var stride := Vector2.ZERO
	for i in 2:
		var id := rig.find_bone("mixamorig_LeftUpLeg" if i==0 else "mixamorig_RightUpLeg")
		var dir := rig.get_bone_pose(id).basis*rig.get_bone_rest(id).basis.inverse()*Vector3.DOWN
		stride[i] = atan2(dir.z,-dir.y)
	var target := 1.0 if clip=="run" else (0.37 if clip=="walk" else 0.0)
	speed = move_toward(speed,maxf(target,drive*0.82),delta*4.0)
	phase = fposmod(phase + delta*(1.55+speed*6.0),TAU*20)
	tabard.set_shader_parameter("stride",stride)
	tabard.set_shader_parameter("flutter",phase)
	if cape_nodes.is_empty(): return
	var hips := rig.find_bone("mixamorig_Hips")
	var chest := rig.find_bone("mixamorig_Spine2")
	var hip_frame := rig.get_bone_global_pose(hips)*rig.get_bone_global_rest(hips).affine_inverse()
	var chest_frame := rig.get_bone_global_pose(chest)*rig.get_bone_global_rest(chest).affine_inverse()
	cloth.set_shader_parameter("chest_to_hip",hip_frame.affine_inverse()*chest_frame)
	cloth.set_shader_parameter("movement",maxf(speed,clampf(-minf(stride.x,stride.y)*2.0,0,1)))
	cloth.set_shader_parameter("flutter",phase)


func _torso(rig: Skeleton3D, w: float, d: float, female: bool) -> void:
	var belly := Batch.new(rig,"Spine",plate)
	var scale := Transform3D(Basis.from_scale(Vector3(w*0.73,1,d*0.78)),Vector3.ZERO)
	belly.loft([[533,103,88,EDGE],[548,104,90,IVORY],[567,102,87,SILVER],[587,97,83,IVORY,-10],
		[610,94,80,EDGE,-12],[614,97,84,PEARL,-12],[620,96,83,IVORY,-12],
		[652,106,88,EDGE,-12],[658,106,89,SILVER,-12],[690,108,87,SILVER]],scale)
	for side: int in [-1,1]:
		var seam := scale*Transform3D(Basis(Vector3.BACK,-side*0.33),Vector3(side*44,594,76))
		belly.panel([[54,11,0,SILVER,0,4],[45,12,0,PEARL,0,4],[-34,9,7,EDGE,0,3],[-38,9,7,EDGE,0,3]],seam,4)
	armor_nodes.append(belly.finish())
	var chest := Batch.new(rig,"Spine2",plate)
	var bust := 10.0 if female else 0.0
	var frame := Transform3D(Basis.from_scale(Vector3(0.78+(w-1.0)*0.65,1,0.75+(d-1.0)*0.59)),Vector3.ZERO)
	chest.loft([[648,94,92,INK,-36],[652,99,97,SILVER,-36],[661,100,98,PEARL,-36],
		[665,100,98,EDGE,-36],[668,100,99,IVORY,-36],
		[714,110,105+bust,IVORY,-11,7],[753,122,96+bust,SILVER,-5,4],
		[779,112,80,IVORY,-4],[802,79,63,EDGE,0,-8],[806,54,54,INK,0,-10]],frame)
	# Enamel spear on the central ridge and a raised gorget.
	chest.panel([[780,6,94+bust,ENAMEL,0,0],[749,7,110+bust,ENAMEL,0,0],[703,7,117+bust,ENAMEL,0,0],
		[672,6,113,ENAMEL,0,0],[665,12,111,ENAMEL,0,0],[644,0,107,ENAMEL,0,0]],frame,2)
	chest.loft([[778,76,63,INK,-12,-10],[786,72,61,SILVER,-10,-10],
		[809,54,53,EDGE,-5,-12],[821,53,52,IVORY,-5,-12],[824,53,52,INK,-5,-12],
		[824,39,39,INK,-5,-12]],frame)
	armor_nodes.append(chest.finish())


func _arm(rig: Skeleton3D, side: int, size: float, female: bool) -> void:
	var prefix := "Left" if side==1 else "Right"
	var arm := Batch.new(rig,prefix+"Arm",plate)
	var s := size * (0.79 if female else 0.83)
	var axis := Basis(Vector3.FORWARD,side*(PI/2.0+0.15)).scaled_local(Vector3(s,1,s))
	var base := Transform3D(axis,Vector3(125*side,778,-22))
	# Overlapping lamellae, dark piping and an enamel channel.
	arm.loft([[-49,12,17,EDGE],[-42,39,37,IVORY],[-19,63,62,IVORY,-8],
		[6,69,69,SILVER,-7],[11,71,71,EDGE,-7],[14,71,71,INK,-7],
		[16,64,64,PEARL,-7],[21,66,66,ENAMEL,-7],[33,69,69,PEARL,-8],
		[39,71,71,INK,-8],[43,71,71,SILVER,-8],[44,59,59,IVORY,-8],
		[55,62,62,EDGE,-7],[59,62,62,INK,-7],[59,37,37,INK,-7]],base,12)
	arm.panel([[19,33,66,EDGE,9,9],[15,33,68,PEARL,9,9],[-5,37,68,IVORY,10,10],
		[-23,30,62,SILVER,6,10],[-28,28,58,EDGE,6,10]],base,4)
	pauldrons.append(arm.node)
	armor_nodes.append(arm.finish())
	arm = Batch.new(rig,prefix+"Arm",plate)
	arm.loft([[7,39,40,IVORY],[69,43,42,SILVER,-7],[74,44,44,EDGE,-7],
		[77,42,42,IVORY,-7],[100,40,38,INK,-8],[104,39,38,INK,-8]],base,12)
	armor_nodes.append(arm.finish())
	var cuff := Batch.new(rig,prefix+"ForeArm",plate)
	var fore := Transform3D(Basis(Vector3.FORWARD,side*(PI/2.0+0.09)).scaled_local(Vector3(s,1,s)),Vector3(250*side,757,-25))
	cuff.loft([[8,33,32,INK],[13,47,43,IVORY,-6],[33,42,40,EDGE,3],
		[36,43,41,INK,3],[39,40,39,IVORY,2],[81,29,34,SILVER,4],
		[87,28,33,EDGE,3],[89,31,36,IVORY],[99,30,36,INK],[101,20,23,INK]],fore,12)
	# A raised, faceted dorsal plate above the narrower bracer.
	cuff.panel([[90,16,36,EDGE,0,5],[86,17,37,IVORY,0,5],[47,29,48,PEARL,3,9],
		[36,34,51,IVORY,7,10],[34,34,51,EDGE,8,10],[30,33,50,EDGE,8,10]],fore,4)
	armor_nodes.append(cuff.finish())
	var glove := Batch.new(rig,prefix+"Hand",plate)
	var hand := Transform3D(Basis(Vector3.FORWARD,side*PI/2.0),Vector3(350*side,748,-22))
	glove.loft([[1,21,31,EDGE],[5,22,32,SILVER],[10,20,32,IVORY],[30,16,32,EDGE,5,0,side*2],
		[33,15,32,INK,5,0,side*3]],hand,12)
	var knuckles := Transform3D(Basis(Vector3.UP,side*PI/2.0),Vector3(351*side,748,-22))
	glove.panel([[18,22,5,IVORY,0,3],[16,24,33,SILVER,0,6],[10,23,49,EDGE,0,8],[7,22,49,EDGE,0,8]],knuckles,4)
	armor_nodes.append(glove.finish())


func _leg(rig: Skeleton3D, side: int, size: float, female: bool) -> void:
	var prefix := "Left" if side==1 else "Right"
	var leg := Batch.new(rig,prefix+"Leg",plate)
	var ankle := 94.0 if female else 100.0
	var base := Transform3D(Basis.from_scale(Vector3(size*0.77,1,size*0.83)),Vector3(ankle*side,0,-19))
	var shift := -side*15.0
	leg.loft([[48,29,32,INK],[62,33,34,IVORY,-8],[92,30,32,SILVER,-6],
		[109,29,31,IVORY,-7],[182,40,42,IVORY,-10,0,shift*0.54],
		[232,46,49,EDGE,-17,0,shift*0.75],[237,47,50,INK,-17,0,shift*0.75],
		[243,49,52,IVORY,-17,0,shift*0.75],[267,45,50,EDGE,-15,3,shift*0.9],
		[272,47,50,INK,-15,4,shift*0.9],[278,48,54,SILVER,-15,6,shift],
		[301,49,58,PEARL,-7,9,shift],[320,48,53,IVORY,9,11,shift],
		[335,45,50,EDGE,10,13,shift],[338,44,49,INK,10,13,shift]],base,8)
	leg.panel([[241,33,48,EDGE,23,12],[236,32,50,IVORY,23,13],[110,19,34,SILVER,0,9],
		[90,19,34,EDGE,0,8]],base*Transform3D(Basis(Vector3.BACK,side*0.09),Vector3(side*8,0,0)),2)
	var poleyn := base.translated_local(Vector3(shift,0,0))
	leg.panel([[327,38,60,PEARL,0,16],[309,42,71,IVORY,9,19],
		[284,34,65,SILVER,25,17],[277,34,64,EDGE,24,17],[274,34,63,EDGE,24,17]],poleyn,4)
	armor_nodes.append(leg.finish())
	var foot := Batch.new(rig,prefix+"Foot",plate)
	var shoe := Transform3D(Basis(Vector3.UP,side*0.055).scaled_local(Vector3(size,1,0.86)),Vector3((ankle+1)*side,0,-16))
	var shoe_width := 0.66 if female else 0.70
	shoe.basis = shoe.basis.scaled_local(Vector3(shoe_width,1,1))
	foot.loft([[-1,51,93,INK,0,27],[7,52,94,EDGE,0,27],[11,52,94,SILVER,0,27],
		[23,51,91,IVORY,-5,27],[37,47,79,PEARL,-10,21],[43,43,68,INK,-7,18],
		[47,44,69,IVORY,-7,18],[59,41,57,EDGE,-7,10],[62,41,58,PEARL,-7,10],
		[67,39,55,IVORY,-7,9],[80,34,41,INK,-9,2],[82,25,33,INK,-8,0]],shoe,8)
	# Pointed overlapping sabatons. The middle ridge runs down to the toe.
	for i in 3:
		var at := shoe.translated_local(Vector3(0,-24*i,26*i))
		foot.panel([[99,35,27,EDGE, -12,13],[96,36,31,IVORY,-12,14],
			[78,44,65,SILVER,-18,19],[75,44,66,INK,-18,19],[71,44,66,INK,-18,19]],at,2)
	armor_nodes.append(foot.finish())


func _waist(rig: Skeleton3D, w: float, d: float) -> void:
	var hips := Batch.new(rig,"Hips",plate)
	var frame := Transform3D(Basis.from_scale(Vector3(w*0.74,1,d*0.80)),Vector3.ZERO)
	hips.loft([[491,120,97,INK],[496,120,99,HIDE],[518,116,98,INK],
		[522,117,99,FLAP],[528,116,99,HIDE],[546,112,98,EDGE],[551,111,98,INK],
		[551,82,74,INK]],frame)
	hips.box(Vector3(0,529,100),Vector3(47,34,7),SILVER,frame)
	hips.box(Vector3(0,529,105),Vector3(36,24,5),HIDE,frame)
	hips.box(Vector3(12,529,109),Vector3(16,4,4),GOLD,frame)
	for side: int in [-1,1]:
		var pouch := frame*Transform3D(Basis(Vector3.UP,side*0.61),Vector3(112*side,0,94))
		hips.box(Vector3(0,492,5),Vector3(54,69,27),HIDE,pouch)
		hips.panel([[535,22,4,INK,0,3],[528,24,14,HIDE,0,3],[461,25,26,INK,5,4],
			[456,24,25,INK,5,4]],pouch)
		hips.panel([[525,24,16,FLAP,0,4],[504,26,23,EDGE,9,4],[501,26,24,INK,9,4]],pouch)
		hips.box(Vector3(0,506,26),Vector3(7,7,4),GOLD,pouch)
		# Side skirts follow their respective thigh.
		var skirt := Batch.new(rig,"LeftUpLeg" if side==1 else "RightUpLeg",plate)
		var at := Transform3D(Basis(Vector3.BACK,side*0.14).scaled_local(Vector3(w,1,d)),Vector3(73*side*w,477,0))
		skirt.loft([[-120,61,74,INK,-20],[-116,62,76,PEARL,-20],[-107,61,74,IVORY,-20],
			[-72,55,70,EDGE,-15],[-70,63,78,INK,-15],[-66,63,78,SILVER,-15],
			[-59,62,77,IVORY,-15],[12,52,72,IVORY,0],[27,44,62,INK]],at,12)
		armor_nodes.append(skirt.finish())
	armor_nodes.append(hips.finish())
	var banner := Batch.new(rig,"Hips",tabard)
	banner.panel([[509,49,73,IVORY,0,11],[483,50,105,IVORY,0,9],[447,52,110,IVORY,0,8],
		[408,54,111,IVORY,0,7],[363,56,113,IVORY,0,7],[314,58,115,IVORY,0,7],
		[270,61,119,SILVER,22,6],[267,61,119,PEARL,22,6],[259,62,120,EDGE,22,6],
		[256,62,120,INK,22,6]],Transform3D(Basis.from_scale(Vector3(w,1,d)),Vector3.ZERO),16)
	armor_nodes.append(banner.finish())


func _mantle(rig: Skeleton3D, w: float, d: float, armor: bool, female: bool) -> void:
	var back := Batch.new(rig,"Hips",cloth)
	var prev := PackedVector3Array()
	const COLS := 56
	const ROWS := 32
	for i in ROWS+1:
		var t := float(i)/ROWS
		var row := PackedVector3Array()
		for j in COLS+1:
			var u := 2.0*j/COLS-1.0
			var spread := (112.0+151.0*t+12.0*sin(PI*t))*w
			var x := u*spread - signf(u)*smoothstep(0.89,1.0,absf(u))*18.0*t
			var y := 800.0-630.0*t-16.0*absf(u)-11.0*t*sin(11.0*u+0.3)-18.0*t*smoothstep(0.74,1.0,absf(u))
			var z := -110.0-93.0*t+pow(absf(u),2.7)*(38.0+110.0*t)
			z += (6.0+10.0*t)*cos(u*13.0+t*0.45)+3.0*sin(u*24.0)
			row.append(Vector3(x,y,z*d))
		if i>0:
			for j in COLS:
				back.quad(prev[j],prev[j+1],row[j+1],row[j],Color.WHITE,
					Vector2(float(j)/COLS,float(i-1)/ROWS),Vector2(float(j+1)/COLS,t))
		prev = row
	cape_nodes.append(back.finish())
	var hood := Batch.new(rig,"Spine2",cowl)
	var frame := Transform3D(Basis.from_scale(Vector3(w,1,d)),Vector3.ZERO)
	hood.loft([[761,110,83,SHADOW,-18,-8],[776,124,94,FOLD,-22,-7],
		[798,111,91,Color.WHITE,-26,-6],[812,100,88,SHADOW,-30,-6],
		[813,94,84,FOLD,-27,-6],[828,83,75,Color.WHITE,-29,-8],
		[835,64,65,SHADOW,-32,-9],[827,42,48,SHADOW,-31,-9]],frame,24)
	var rear := frame*Transform3D(Basis(Vector3.UP,PI),Vector3(0,0,-13))
	hood.panel([[829,65,81,FOLD,12,22],[808,78,103,Color.WHITE,20,25],
		[800,85,120,SHADOW,41,24],[784,79,122,FOLD,47,22],
		[767,71,128,Color.WHITE,60,19],[740,57,132,FOLD,65,20],
		[719,41,128,SHADOW,65,14],[688,22,129,SHADOW,38,9]],rear,16)
	var brooch := Batch.new(rig,"Spine2",plate)
	# The clasps sit closer together and farther back without the cuirass.
	var front := (87.0 if female else 82.0) if armor else (88.0 if female else 80.0)
	var span := 54.0 if armor else 47.0
	var peak := front + (8.0 if armor else 14.0)
	for i in 17:
		var t := (i-8)/8.0
		var clasp := Vector3(span*t,731+22*t*t,peak-12*t*t)
		var link := frame*Transform3D(Basis(Vector3.BACK,0.66*t),clasp)
		brooch.box(Vector3.ZERO,Vector3(8,7,5),HIDE,link)
		brooch.box(Vector3(0,1,3),Vector3(4,4,2),GOLD if i%2==0 else FLAP,link)
	for side: int in [-1,1]:
		var fold := frame*Transform3D(Basis(Vector3.BACK,side*0.40),Vector3(side*(span+3),760,front-3))
		var scarf := frame*Transform3D(Basis(Vector3.BACK,-side*0.39),Vector3(-side*23,794,(69 if armor else 80)+side*4))
		hood.panel([[16,74,0,FOLD,2,32],[9,80,7,Color.WHITE,2,33],
			[-6,83,13,FOLD,2,35],[-11,77,13,SHADOW,2,34],[-13,75,11,SHADOW,2,33]],scarf,16)
		hood.panel([[26,16,-27,Color.WHITE,0,5],[7,16,-4,Color.WHITE,0,5],[-27,16,12,FOLD,0,5],
			[-75,17,12,SHADOW,4,5],[-79,17,12,SHADOW,4,5]],fold)
		var badge := frame*Transform3D(Basis(Vector3.RIGHT,PI/2),Vector3(span*side,761,front))
		brooch.loft([[-23,18,18,EDGE],[2,24,24,INK],[5,24,24,PEARL],
			[9,21,21,SILVER],[10,20,20,IVORY],[11,1,1,IVORY]],badge,20)

		for j in 4:
			brooch.box(Vector3(0,14,0),Vector3(7,4,7),GOLD,
				badge.translated_local(Vector3(cos(j*PI/2)*11,0,sin(j*PI/2)*11)).rotated_local(Vector3.UP,PI/4))
		brooch.box(Vector3(0,13,0),Vector3(6,5,29),GOLD,badge)
		brooch.box(Vector3(0,13,0),Vector3(26,5,6),GOLD,badge)
	cape_nodes.append(hood.finish())
	cape_nodes.append(brooch.finish())
