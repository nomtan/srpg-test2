extends RefCounted
## Standard 001 has a closed grip baked into the body. Keep the forearm skin
## and fit a mirrored, articulated silhouette to each wrist in bind space.
const SEGMENTS := 12
const SKIN := preload("res://scripts/character_edit/hand_skin.gdshader")
const DIGITS := [
	# Knuckle offset, length, radius, spread, relaxed curl in degrees.
	[20.0, 45.0, 7.4, 1.0, 27.0],
	[6.5, 49.0, 7.6, 0.0, 36.0],
	[-8.0, 45.5, 7.0, -2.0, 45.0],
	[-20.0, 36.0, 6.3, -2.0, 53.0],
]
var parts: Array[MeshInstance3D] = []
var material := ShaderMaterial.new()
var curl := 0.0
var positions := PackedVector3Array()
var normals := PackedVector3Array()
var indices := PackedInt32Array()


static func trim(vertices: PackedVector3Array, triangles: PackedInt32Array) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for i in range(0, triangles.size(), 3):
		if absf(vertices[triangles[i]].x) > 0.357 and absf(vertices[triangles[i+1]].x) > 0.357 and absf(vertices[triangles[i+2]].x) > 0.357:
			continue
		kept.append(triangles[i])
		kept.append(triangles[i+1])
		kept.append(triangles[i+2])
	return kept


func tint(color: Color) -> void:
	material.set_shader_parameter("tone",color if color.a > 0 else Color("#fbdaba"))


func attach(rig: Skeleton3D, female: bool) -> void:
	material.shader = SKIN
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("Curl")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var relaxed := _build(false, female)
	var curled := _build(true, female)
	curled[Mesh.ARRAY_INDEX] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, relaxed, [curled])
	mesh.surface_set_material(0,material)
	for side in ["Left","Right"]:
		var socket := BoneAttachment3D.new()
		rig.add_child(socket)
		socket.bone_name = "mixamorig_" + side + "Hand"
		var hand := MeshInstance3D.new()
		socket.add_child(hand)
		var mirror := 1.0 if side == "Left" else -1.0
		var scale := Vector3(mirror,1,1)*0.001
		var rest := rig.get_bone_global_rest(socket.bone_idx)
		hand.transform = Transform3D(rest.basis.inverse().scaled_local(scale), Vector3.ZERO)
		hand.mesh = mesh
		parts.append(hand)


func pose(running: bool, delta: float, weapon := "") -> void:
	var next := move_toward(curl, 1.0 if running else 0.0, delta*6.0)
	curl = next
	for i in parts.size():
		var holding := weapon in ["dual","greatsword"] or (i == 1 and weapon != "")
		var value := 1.0 if holding else (maxf(0.78,curl) if weapon == "sword" else curl)
		if parts[i].get_blend_shape_value(0) != value:
			parts[i].set_blend_shape_value(0,value)


# Ring centres in thousandths of standing height; Y is the back of the hand.
func _build(closed: bool, female: bool) -> Array:
	positions = PackedVector3Array()
	normals = PackedVector3Array()
	indices = PackedInt32Array()
	var depth := 0.86 if female else 1.0
	_loft([[-10,0,0,7*depth,10],[-3,0,0,14*depth,21],[5,0,0,15*depth,24],[16,-1,0,16*depth,27],
		[32,-3,0,16*depth,30],[45,-5,0,13*depth,31],[50,-6,0,9*depth,28],[54,-7,0,3,19],[55,-7,0,0,0]])
	for digit: Array in DIGITS:
		var path := []
		var radius: float = digit[2] * (0.97 if female else 1.0)
		var origin := Vector3(46 if digit[0] > -20 else 42,-5,digit[0])
		var last := 0.0
		for point in [[0,1.08],[0.17,1.04],[0.40,0.96],[0.50,0.98],[0.69,0.87],[0.81,0.86],[0.92,0.74],[0.98,0.45],[1,0]]:
			var t := float(point[0])
			var angle := deg_to_rad((128.0 if closed else float(digit[4])) * (0.19 + 0.81*smoothstep(0.18,0.95,t)))
			var spread := float(digit[3]) * (0.1 if closed else 1.0)
			origin += Vector3(cos(angle)*digit[1],-sin(angle)*digit[1],spread)*(t-last)
			path.append([origin.x,origin.y,origin.z,radius*point[1],radius*point[1]])
			last = t
		_loft(path)
	var thumb := [[13,-4,12,10,9],[24,-10,18,11,10],[35,-15,25,10,9]]
	if closed:
		thumb.append_array([[45,-22,25,9,8],[55,-26,22,8,8],[63,-28,16,7,7],[67,-29,12,5,5],[69,-29,10,0,0]])
	else:
		thumb.append_array([[44,-19,31,9,8],[54,-22,34,8,8],[64,-23,35,7,7],[68,-23,35,5,5],[70,-23,35,0,0]])
	_loft(thumb)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


func _centre(row: Array) -> Vector3:
	return Vector3(row[0], row[1], row[2])


func _loft(rows: Array) -> void:
	for i in rows.size():
		var row: Array = rows[i]
		var before: Array = rows[maxi(0,i-1)]
		var after: Array = rows[mini(rows.size()-1,i+1)]
		var tangent := _centre(after) - _centre(before)
		var slope := (float(before[3]) - float(after[3])) / tangent.length()
		tangent = tangent.normalized()
		var up := Vector3.BACK.cross(tangent).normalized()
		var side := tangent.cross(up)
		var start := positions.size()
		for j in SEGMENTS:
			var angle := TAU*j/SEGMENTS
			var a := up*cos(angle)
			var b := side*sin(angle)
			positions.append(_centre(row) + a*row[3] + b*row[4])
			normals.append((a + b + tangent*slope).normalized() if row[3] else tangent)
			if i == 0: continue
			var u := start+j
			var v := start+(j+1)%SEGMENTS
			indices.append_array(PackedInt32Array([u-SEGMENTS,u,v, u-SEGMENTS,v,v-SEGMENTS]))
