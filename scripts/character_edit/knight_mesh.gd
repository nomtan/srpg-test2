extends RefCounted
## One draw surface per attachment, modelled in thousandths of standard 001 height.
var node := MeshInstance3D.new()
var mesh := ImmediateMesh.new()
var root: Node3D


func _init(rig: Skeleton3D, bone: String, material: ShaderMaterial) -> void:
	var socket := BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name = "mixamorig_" + bone
	root = socket
	socket.add_child(node)
	node.transform = rig.get_bone_global_rest(socket.bone_idx).affine_inverse()
	node.extra_cull_margin = 0.55
	node.mesh = mesh
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)


func finish() -> Node3D:
	mesh.surface_end()
	return root


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color,
		uv0 := Vector2.ZERO, uv1 := Vector2.ZERO) -> void:
	var normal := (b-a).cross(d-a).normalized()
	if normal.is_zero_approx(): normal = (c-b).cross(d-b).normalized()
	mesh.surface_set_normal(normal)
	mesh.surface_set_color(tint)
	var corners := [a,b,c,d]
	for i in [0,1,2,0,2,3]:
		mesh.surface_set_uv(Vector2(uv0.x if i in [0,3] else uv1.x,uv0.y if i<2 else uv1.y))
		mesh.surface_add_vertex(corners[i]*0.001)


# Rows: height, radii X/Z, colour up to next ring, optional front point, Z/X offsets.
func loft(rows: Array, frame := Transform3D.IDENTITY, steps := 16) -> void:
	var prev := PackedVector3Array()
	for i in rows.size():
		var r: Array = rows[i]
		var ring := PackedVector3Array()
		for j in steps:
			var angle := TAU*j/steps
			var h := float(r[0])
			if r.size()>4: h += r[4]*maxf(0.0,1.0-absf(wrapf(angle,-PI,PI))/1.36)
			var p := Vector3(sin(angle)*r[1],h,cos(angle)*r[2])
			if r.size()>5: p.z += r[5]
			if r.size()>6: p.x += r[6]
			ring.append(frame*p)
		if i>0:
			for j in steps:
				var k := (j+1)%steps
				quad(prev[j],prev[k],ring[k],ring[j],rows[i-1][3])
		prev = ring


# A folded front panel. Rows run from top to bottom.
func panel(rows: Array, frame := Transform3D.IDENTITY, steps := 10) -> void:
	var prev := PackedVector3Array()
	for i in rows.size():
		var r: Array = rows[i]
		var ring := PackedVector3Array()
		for j in steps+1:
			var u := 2.0*j/steps-1.0
			ring.append(frame*Vector3(r[1]*u,r[0]-r[4]*(1.0-absf(u)),r[2]-r[5]*u*u))
		if i>0:
			for j in steps:
				quad(prev[j],prev[j+1],ring[j+1],ring[j],rows[i-1][3],
					Vector2(float(j)/steps,rows[i-1][0]*0.001),Vector2(float(j+1)/steps,r[0]*0.001))
		prev = ring


func box(at: Vector3, size: Vector3, tint: Color, frame := Transform3D.IDENTITY) -> void:
	var h := size*0.5
	var basis := frame.translated_local(at)
	for axis in 3:
		var i := (axis+1)%3
		var j := (axis+2)%3
		var x := basis.basis[i]*h[i]
		var y := basis.basis[j]*h[j]
		for sign_axis: int in [-1,1]:
			var center := basis.origin + basis.basis[axis]*h[axis]*sign_axis
			quad(center-x-y,center+x-y,center+x+y,center-x+y,tint)
