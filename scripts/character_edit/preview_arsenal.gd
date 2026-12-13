extends SkeletonModifier3D
## Preview-only animation layer. All positions are in the standard 001 rig's space.
const Prop := preload("res://scripts/character_edit/fantasy_prop.gd")
const Clips := preload("res://scripts/character_edit/attack_clips.gd")
var weapon := ""
var player: AnimationPlayer
var props: Array[Node3D] = []
var ribbons: Array[MeshInstance3D] = []
var previous := "idle"
var attack := -1
var spell: MeshInstance3D


func setup(ap: AnimationPlayer) -> void:
	player = ap
	Clips.install(player,get_skeleton())
	player.animation_finished.connect(_finished)


func equip(kind: String) -> void:
	if kind == weapon: return
	cancel()
	if spell != null:
		spell.free()
		spell = null
	for node in props: node.free()
	for node in ribbons: node.free()
	props.clear()
	ribbons.clear()
	weapon = kind
	if kind.is_empty(): return
	for i in (2 if kind == "dual" else 1):
		var prop := Prop.new()
		get_skeleton().add_child(prop)
		prop.build(kind)
		props.append(prop)
		var trail := MeshInstance3D.new()
		get_skeleton().add_child(trail)
		trail.mesh = ImmediateMesh.new()
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		trail.material_override = mat
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ribbons.append(trail)
		if kind == "staff":
			spell = MeshInstance3D.new()
			get_skeleton().add_child(spell)
			spell.mesh = ImmediateMesh.new()
			spell.material_override = mat
			spell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spell.visible = false


func perform(index: int) -> void:
	if weapon.is_empty() or index not in [0,1]: return
	if attack < 0: previous = player.current_animation
	attack = index
	player.play("showcase/"+weapon+"_"+str(index+1),0.08)
	player.seek(0,true)


func cancel() -> void:
	if attack < 0: return
	attack = -1
	player.play(previous if previous in ["idle","walk","run","t_pose"] else "idle",0.12)


func _finished(id: StringName) -> void:
	if String(id).begins_with("showcase/"): cancel()


func _frame(seconds: float, offhand: bool) -> Transform3D:
	var pose := Clips.sample(weapon,attack,seconds)
	var center := Vector3(pose[1],pose[2],pose[3])
	var yaw := deg_to_rad(pose[4])
	var pitch := deg_to_rad(pose[5])
	if weapon == "dual":
		# Stagger crossed paths vertically and in depth.
		var cross_weight := smoothstep(-0.17,-0.04,center.x)
		center.y += (-0.042 if offhand else 0.042)*cross_weight
		center.z += (-0.014 if offhand else 0.014)*cross_weight
	if offhand:
		center.x = -center.x
		yaw = -yaw
	var axis := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var across := Vector3(cos(yaw),0,-sin(yaw))
	if weapon == "staff": across = Vector3.RIGHT
	var normal := across.cross(axis).normalized()
	return Transform3D(Basis(axis.cross(normal),axis,normal),center)


func _process_modification() -> void:
	if props.is_empty(): return
	var inspecting := player.current_animation == "t_pose"
	for prop in props: prop.visible = not inspecting
	for ribbon in ribbons: ribbon.visible = not inspecting
	if inspecting:
		if spell != null: spell.visible = false
		return
	var rig := get_skeleton()
	var seconds := player.current_animation_position if attack >= 0 else 0.0
	var hips := rig.get_bone_global_pose(rig.find_bone("mixamorig_Hips")).origin
	var offset := hips-Vector3(0,0.49,0) if attack < 0 else Vector3.ZERO
	for i in props.size():
		var trans := _frame(seconds,i == 1)
		trans.origin += offset
		var grip := _arm(rig,i == 1,trans.origin,trans.basis.y)
		trans.origin = grip
		if weapon == "greatsword":
			_arm(rig,true,grip-trans.basis.y*0.075,trans.basis.y)
		props[i].transform = trans
		_trail(i,seconds)
	if spell != null: _spell(seconds)
	if weapon in ["sword","staff"] and attack >= 0:
		var weight := sin(PI*seconds/player.current_animation_length)
		var gesture := Vector3(0.205,0.55,0.03).lerp(Vector3(0.235,0.705,0.154) if weapon=="staff" else Vector3(0.29,0.654,-0.015),weight)
		_arm(rig,true,gesture,Vector3(0,0.45,1).normalized(),smoothstep(0.0,0.4,weight))


# Two-segment IK for the preview rig. Orient each palm along the prop's local Y.
func _arm(rig: Skeleton3D, left: bool, target: Vector3, axis: Vector3, weight := 1.0) -> Vector3:
	var side := "mixamorig_Left" if left else "mixamorig_Right"
	var mirror := 1.0 if left else -1.0
	var arm := rig.find_bone(side+"Arm")
	var fore := rig.find_bone(side+"ForeArm")
	var hand := rig.find_bone(side+"Hand")
	var original := [rig.get_bone_pose(arm),rig.get_bone_pose(fore),rig.get_bone_pose(hand)] if weight < 1.0 else []
	var start := rig.get_bone_global_pose(arm).origin
	var upper := rig.get_bone_global_rest(fore).origin-rig.get_bone_global_rest(arm).origin
	var lower := rig.get_bone_global_rest(hand).origin-rig.get_bone_global_rest(fore).origin
	var along := (target-start).slide(axis)
	if along.length_squared() < 0.0001: along = Vector3.BACK.slide(axis)
	var x := along.normalized()*mirror
	var palm := Basis(x,axis.cross(x),axis)
	var centre := palm*Vector3(0.046*mirror,-0.025,0)
	var line := target-centre-start
	var distance := clampf(line.length(),0.05,upper.length()+lower.length()-0.001)
	var direction := line.normalized()
	var wrist := start+direction*distance
	var pole := Vector3(mirror*0.65,-1,-0.6).slide(direction).normalized()
	var projection := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
	var elbow := start+direction*projection+pole*sqrt(maxf(0,upper.length_squared()-projection*projection))
	var shoulder_turn := Basis(Quaternion(upper.normalized(),(elbow-start).normalized()))
	var elbow_turn := Basis(Quaternion((shoulder_turn*lower).normalized(),(wrist-elbow).normalized()))*shoulder_turn
	rig.set_bone_global_pose(arm,Transform3D(shoulder_turn*rig.get_bone_global_rest(arm).basis,start))
	rig.set_bone_global_pose(fore,Transform3D(elbow_turn*rig.get_bone_global_rest(fore).basis,elbow))
	rig.set_bone_global_pose(hand,Transform3D(palm*rig.get_bone_global_rest(hand).basis,wrist))
	if weight < 1.0:
		var chain := [arm,fore,hand]
		for i in 3:
			rig.set_bone_pose(chain[i],original[i].interpolate_with(rig.get_bone_pose(chain[i]),weight))
	return wrist+centre


func _trail(i: int, seconds: float) -> void:
	var prop := props[i] as Prop
	var mesh := ribbons[i].mesh as ImmediateMesh
	mesh.clear_surfaces()
	prop.flash.visible = false
	if attack < 0: return
	var t := seconds/player.current_animation_length
	var energy := smoothstep(0.17,0.38,t)*(1.0-smoothstep(0.62,0.82,t))
	if energy < 0.01: return
	prop.flash.visible = true
	prop.flash.scale = Vector3.ONE * energy * (1.05 if weapon=="staff" else 0.50)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for j in 13:
		var age := j/12.0
		var pose := _frame(maxf(0,seconds-age*0.12),i == 1)
		for radius in [0.5,1.0]:
			var color := prop.accent.srgb_to_linear()
			color.a = (1.0-age)*energy*(0.58 if radius==1.0 else 0.0)
			mesh.surface_set_color(color)
			mesh.surface_add_vertex(pose.origin+pose.basis.y*prop.reach*radius)
	mesh.surface_end()


# Expanding glyphs: a vertical star at the focus, or ripples across the stage.
func _spell(seconds: float) -> void:
	spell.visible = false
	if attack < 0: return
	var t := seconds/player.current_animation_length
	var progress := clampf((t-0.48)/0.40,0.0,1.0)
	if progress <= 0 or progress >= 1: return
	var mesh := spell.mesh as ImmediateMesh
	mesh.clear_surfaces()
	spell.visible = true
	var staff := props[0] as Prop
	var centre := Vector3(0,0.009,0)
	var up := Vector3.BACK
	if attack == 0:
		centre = staff.transform * (Vector3.UP*staff.reach) + Vector3.BACK*0.09*progress
		up = Vector3.UP
	var alpha := sin(PI*progress)
	var radius := lerpf(0.04,0.22 if attack==0 else 0.53,1.0-pow(1.0-progress,2.0))
	for ring in 3:
		var steps := 5 if ring==2 else 48
		var color := Color(0.72,0.47,1,alpha*0.82)
		var r := radius * [1.0,0.81,0.78][ring] as float
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in steps+1:
			var angle := TAU*j/steps*(2 if ring==2 else 1) + progress*2.4
			var dir := Vector3.RIGHT*cos(angle)+up*sin(angle)
			mesh.surface_set_color(color)
			mesh.surface_add_vertex(centre + dir*r)
			mesh.surface_add_vertex(centre + dir*(r+0.009))
		mesh.surface_end()
