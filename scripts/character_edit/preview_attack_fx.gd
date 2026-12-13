extends RefCounted
## One additive mesh per prop. Work in skeleton space so orbiting the preview
## also rotates the entire wake. Sample actual IK frames, including the lunge.
## Sizes are in standard 001 lengths, scaled by the prop's unit on another rig.
const Prop := preload("res://scripts/character_edit/fantasy_prop.gd")
const SEGMENTS := 18
const LIFE := {"sword":0.145, "greatsword":0.205, "dual":0.124, "staff":0.138}

var mesh: ImmediateMesh
var prop: Prop
var tint: Color
var core: Color
var right: Vector3
var up: Vector3
var focus: Vector3
var eye: Vector3
var times: Array[float] = []
var frames: Array[Transform3D] = []


func _init(trail: MeshInstance3D, item: Prop) -> void:
	mesh = trail.mesh
	prop = item
	tint = item.accent.srgb_to_linear()
	core = tint.lerp(Color.WHITE,0.72)


func reset() -> void:
	times.clear()
	frames.clear()
	mesh.clear_surfaces()


func _sample(time: float, fallback: Callable, correction: Vector3) -> Transform3D:
	# On a seek, fill any missing interval from the authored curve.
	var j := times.bsearch(time)
	if j < times.size() and is_equal_approx(time,times[j]): return frames[j]
	if j > 0 and j < times.size() and times[j]-times[j-1] < 0.085:
		return frames[j-1].interpolate_with(frames[j],inverse_lerp(times[j-1],times[j],time))
	var pose: Transform3D = fallback.call(maxf(time,0.0))
	pose.origin += correction
	return pose


func draw(kind: String, index: int, seconds: float, hit: float, fallback: Callable) -> void:
	mesh.clear_surfaces()
	if not times.is_empty() and seconds <= times.back():
		if seconds < times.back(): reset()
		else:
			times.pop_back()
			frames.pop_back()
	while not times.is_empty() and times[0] < seconds-0.62:
		times.pop_front()
		frames.pop_front()
	times.append(seconds)
	frames.append(prop.transform)
	var dt := seconds-hit
	var magic := kind=="staff"
	var life: float = LIFE[kind]
	if dt < (-0.51 if magic else -life) or dt > (0.55 if magic else 0.37): return
	var camera := prop.get_viewport().get_camera_3d()
	var rig := prop.get_parent_node_3d() as Skeleton3D
	focus = rig.get_bone_global_pose(rig.find_bone("mixamorig_Neck")).origin+Vector3(0,0.066,0.035)*prop.unit
	eye = rig.to_local(camera.global_position) if camera else Vector3(0,0,4)
	var view := Basis.IDENTITY
	if camera:
		view = (prop.get_parent_node_3d().global_basis.inverse()*camera.global_basis).orthonormalized()
	right = view.x
	up = view.y
	var authored: Transform3D = fallback.call(seconds)
	var correction := prop.position-authored.origin
	var energy := smoothstep(-life,0,dt)*(1.0-smoothstep(0.045,life+0.12,dt))
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if energy > 0.0:
		_arc(seconds,life,energy,correction,fallback,kind)
	var tip := prop.transform*(Vector3.UP*prop.reach)
	if magic:
		_spell(dt,index,tip)
	else:
		var point := _sample(minf(hit,seconds),fallback,correction)*(Vector3.UP*prop.reach*0.94)
		var scale := 1.28 if kind=="greatsword" else (0.75 if kind=="dual" else 1.0)
		_star(tip,0.052*scale*prop.unit,energy,0.55+dt*4.0)
		if dt >= 0.0:
			_burst(point,dt/0.37,scale*prop.unit)
	mesh.surface_end()


# Keep the face legible as the camera orbits across the wake.
func _visibility(point: Vector3) -> float:
	var separation := (point-focus).slide((eye-focus).normalized()).length()
	return lerpf(0.08,1.0,smoothstep(0.054*prop.unit,0.148*prop.unit,separation))


func _arc(seconds: float, life: float, energy: float, correction: Vector3, fallback: Callable, kind: String) -> void:
	var width := 0.57 if kind=="greatsword" else (0.18 if kind=="staff" else 0.43)
	var last := prop.transform
	var last_power := energy*_visibility(prop.transform*(Vector3.UP*prop.reach))
	for j in range(1,SEGMENTS+1):
		var age := float(j)/SEGMENTS
		var current := _sample(seconds-life*age,fallback,correction)
		var edge_a := last.origin+last.basis.y*prop.reach
		var edge_b := current.origin+current.basis.y*prop.reach
		var power := energy*(1.0-age*age)*_visibility(edge_b)
		var da := last.basis.y*prop.reach
		var db := current.basis.y*prop.reach
		var tail := width*(1.0-0.7*age)
		# Soft body, hot leading filament, detached secondary glint.
		_band(edge_a,edge_b,edge_a-da*tail,edge_b-db*tail,tint,last_power*0.7,power*0.7,0.0)
		_band(edge_a,edge_b,edge_a-da*0.044,edge_b-db*0.044,core,last_power,power,0.12)
		_band(edge_a+da*0.043,edge_b+db*0.043,edge_a+da*0.03,edge_b+db*0.03,tint,last_power*0.65,power*0.65,0.5)
		last = current
		last_power = power


func _vertex(point: Vector3, color: Color, opacity: float) -> void:
	mesh.surface_set_color(Color(color,opacity))
	mesh.surface_add_vertex(point)


func _band(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, start: float, end: float, fade: float) -> void:
	_vertex(a,color,start)
	_vertex(b,color,end)
	_vertex(c,color,start*fade)
	_vertex(c,color,start*fade)
	_vertex(b,color,end)
	_vertex(d,color,end*fade)


func _star(at: Vector3, size: float, strength: float, angle: float) -> void:
	strength *= _visibility(at)
	for j in 8:
		var theta := angle+TAU*j/8
		var ray := right*cos(theta)+up*sin(theta)
		var wing := (up*cos(theta)-right*sin(theta))*size*0.13
		var tip := at+ray*size*(1.0 if j%2==0 else 0.43)
		_vertex(at-wing,tint,0)
		_vertex(at,core,strength)
		_vertex(tip,tint,0)
		_vertex(at,core,strength)
		_vertex(at+wing,tint,0)
		_vertex(tip,tint,0)


func _burst(at: Vector3, t: float, scale: float) -> void:
	var fade := 1.0-t
	_star(at,scale*0.145*fade,fade*fade,0.31+t)
	for i in 12:
		var a := i*2.4
		var dir := Vector3(cos(a),sin(a),0.65*sin(i*4.7)).normalized()
		var speed := scale*(0.14+0.035*(i%5))
		var p := at+dir*speed*(1-fade*fade)-Vector3.UP*t*t*0.12*prop.unit
		var width := (up*cos(a)-right*sin(a))*scale*0.006*fade
		_vertex(p,core,fade)
		_vertex(p-dir*speed*0.22*fade+width,tint,0.0)
		_vertex(p-dir*speed*0.22*fade-width,tint,0.6*fade)


func _spell(dt: float, index: int, tip: Vector3) -> void:
	var charge := smoothstep(-0.51,-0.04,dt)
	var release := clampf(dt/0.55,0,1)
	var fade := 1.0-smoothstep(0.4,1,release)
	var u := prop.unit
	var orb := tip+Vector3.BACK*release*0.4*u
	var centre := orb if index==0 else prop.ground+Vector3(0,0.012,0)*u
	var vertical := Vector3.UP if index==0 else Vector3.BACK
	var radius := ((0.062+0.085*charge+0.06*release) if index==0 else (0.09+0.35*(1.0-pow(1.0-release,3))))*u
	var power := charge*fade
	_star(tip,(0.048+0.065*charge)*u,power,dt*3.4)
	if index==0: _star(orb,0.145*fade*u,power,0.1-dt*2)
	# Counter-rotating broken rings, inscribed points and orbiting sparks.
	for j in 64:
		var a := TAU*j/64+dt*1.9
		var b := a+TAU/64
		var v := Vector3.RIGHT*cos(a)+vertical*sin(a)
		var w := Vector3.RIGHT*cos(b)+vertical*sin(b)
		_band(centre+v*radius,centre+w*radius,centre+v*radius*0.88,centre+w*radius*0.88,tint,power,power,0)
		if j%8 < 6:
			_band(centre+v*radius*1.09,centre+w*radius*1.09,centre+v*radius*1.065,centre+w*radius*1.065,core,power,power,0.2)
	for j in 8:
		var a := TAU*j/8-dt*1.4
		var v := Vector3.RIGHT*cos(a)+vertical*sin(a)
		var w := Vector3.RIGHT*cos(a+PI/2)+vertical*sin(a+PI/2)
		_band(centre+v*radius*0.85,centre+w*radius*0.85,centre+v*radius*0.81,centre+w*radius*0.81,tint,power,power,0.1)
		var p := centre+v*radius*1.17
		if index==1: p.y += release*(0.08+0.04*(j%4))*u
		_star(p,0.032*u,power,a)
