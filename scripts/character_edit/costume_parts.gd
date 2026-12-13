extends RefCounted
## Profiles in standard-001 rest coordinates. Rings are [height, width, depth, colour to next ring].
const METAL := Color("#536882")
const GOLD := Color("#e3b568")
const DARK := Color("#27334a")
const LEATHER := Color("#623834")
var pieces: Array[BoneAttachment3D] = []
var current := []
var hem: ShaderMaterial


func follow_legs(rig: Skeleton3D) -> void:
	if hem == null: return
	var stride := Vector2.ZERO
	for i in 2:
		var leg := rig.find_bone("mixamorig_LeftUpLeg" if i == 0 else "mixamorig_RightUpLeg")
		var turn := rig.get_bone_pose(leg).basis * rig.get_bone_rest(leg).basis.inverse()
		var direction := turn * Vector3.DOWN
		stride[i] = atan2(direction.z, -direction.y)
	hem.set_shader_parameter("stride",stride)


func update(rig: Skeleton3D, tunic: bool, guards: bool, dye: Color, female: bool, heavy: float, muscle: float, slim: float, mantle := false) -> void:
	var bulk := heavy + 0.5 * muscle
	var fit := [tunic, guards, dye, heavy, muscle, slim, mantle]
	if current == fit: return
	current = fit
	for part in pieces:
		part.free()
	pieces.clear()
	hem = null
	if guards:
		for side in [-1,1]:
			var arm := "LeftArm" if side == 1 else "RightArm"
			var radius := (0.048 if female else 0.056) + bulk * 0.009
			var axis := Basis(Vector3.FORWARD, side * PI/2)
			_rings(rig, arm, Transform3D(axis,Vector3(side*0.125,0.778,-0.022)), [
				[-0.035,0.018,0.018,DARK],[-0.021,0.80,0.87,METAL],
				[0.0,1.0,1.04,METAL],[0.029,1.02,1.06,GOLD],[0.034,1.04,1.08,DARK],
				[0.036,0.90,0.94,METAL],[0.055,0.95,0.98,GOLD],[0.06,0.96,0.99,DARK],
				[0.062,0.55,0.56,DARK]],radius)
	if tunic and not mantle:
		var scarf := dye.lightened(0.18)
		_rings(rig,"Spine2",Transform3D(Basis.IDENTITY,Vector3(0,0,-0.013)),[
			[0.771,0.094,0.076,DARK],[0.79,0.099,0.083,GOLD],[0.794,0.099,0.083,scarf],
			[0.815,0.077,0.068,dye],[0.819,0.071,0.065,scarf],[0.835,0.067,0.063,dye],
			[0.839,0.054,0.053,DARK],[0.831,0.031,0.031,DARK]],1.0,0.025)
	if tunic:
		var width := 1.0 + heavy*0.29 + muscle*0.085 - slim*0.07
		var depth := 1.0 + heavy*0.54 + muscle*0.08 - slim*0.09
		var flare := 0.009 if female else 0.0
		_rings(rig,"Hips",Transform3D.IDENTITY,[
			[0.395,0.143,0.113,DARK],[0.405,0.141,0.111,GOLD],[0.411,0.140,0.110,dye],
			[0.421,0.139,0.109,GOLD],[0.424,0.138,0.108,dye],
			[0.456,0.132+flare,0.103,dye],[0.49,0.122+flare,0.099,dye],
			[0.515,0.114+flare,0.096,dye],[0.531,0.109+flare,0.093,LEATHER],
			[0.538,0.11+flare,0.094,GOLD],[0.542,0.11+flare,0.094,LEATHER],[0.571,0.099,0.086,GOLD],
			[0.575,0.098,0.085,LEATHER],[0.577,0.048,0.041,DARK]],width,0.0,true,depth)
		# Diamond clasp on the front of the belt.
		var belt := pieces.back() as BoneAttachment3D
		for layer in 3:
			var clasp := MeshInstance3D.new()
			var box := BoxMesh.new()
			var size := 0.042 - 0.011 * layer
			box.size = Vector3(size,size,0.009)
			var finish := StandardMaterial3D.new()
			finish.albedo_color = [GOLD,DARK,dye.lightened(0.35)][layer]
			box.material = finish
			clasp.mesh = box
			belt.add_child(clasp)
			clasp.transform = rig.get_bone_global_rest(belt.bone_idx).affine_inverse() * Transform3D(
				Basis(Vector3.BACK,PI/4),Vector3(0,0.554,0.092*depth + layer*0.005))


func _rings(rig: Skeleton3D, bone: String, frame: Transform3D, rows: Array, radius: float, dip := 0.0, split := false, depth := 1.0) -> void:
	var socket := BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name = "mixamorig_" + bone
	pieces.append(socket)
	var item := MeshInstance3D.new()
	socket.add_child(item)
	item.transform = rig.get_bone_global_rest(socket.bone_idx).affine_inverse() * frame
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.58
	if split:
		hem = ShaderMaterial.new()
		hem.shader = preload("res://scripts/character_edit/hem.gdshader")
		item.material_override = hem
		follow_legs(rig)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,mat)
	for i in range(rows.size()-1):
		for j in 41:
			var angle := TAU * (j % 40)/40.0
			var radial := Vector3(sin(angle),0,cos(angle))
			for k in [i,i+1]:
				var row: Array = rows[k]
				var h: float = row[0]
				if split:
					h += maxf(0,0.53-h)*pow(maxf(0,radial.z),8)*0.32
				else:
					h -= dip*maxf(radial.z,0)*clampf((0.84-h)/0.05,0,1)
				var slope := Vector3((rows[i+1][1]-rows[i][1])*radius,rows[i+1][0]-rows[i][0],0)
				mesh.surface_set_normal((radial*slope.y-Vector3.UP*slope.x).normalized())
				mesh.surface_set_color((rows[i][3] as Color).srgb_to_linear())
				var z := radial.z * float(row[2]) * (depth if split else radius)
				if split and z < 0:
					z *= 1.0 + 0.11 * (1.0 - smoothstep(0.0,0.065,absf(h-0.513)))
				mesh.surface_add_vertex(Vector3(radial.x*row[1]*radius,h,z))
	mesh.surface_end()
	item.mesh = mesh
