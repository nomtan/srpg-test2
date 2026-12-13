extends SkeletonModifier3D
## Weapon animation layer for the character edit preview and for the in-game staff (SwordCombat "staff").
## Positions are authored in the standard 001 rig's space; another mixamo rig (the Tripo roster) takes them
## scaled by its hip height and moved to its hips (unit, origin), so standard 001 itself is unchanged.
## Set auto_return off when the owner plays the clips itself (the game): the layer then follows the
## AnimationPlayer's current clip and leaves what plays after an attack to the owner.
const Prop := preload("res://scripts/character_edit/fantasy_prop.gd")
const Clips := preload("res://scripts/character_edit/attack_clips.gd")
const Effects := preload("res://scripts/character_edit/preview_attack_fx.gd")
# Travel, lateral transfer, crouch depth, half-width adjustment, lead, hip angle.
const MOTION := {
	"sword":[0.078,0.039,0.030,0.017,0.075,-16.0],
	"greatsword":[0.066,0.036,0.044,0.044,0.060,-21.0],
	"dual":[0.088,0.050,0.055,0.031,0.086,-12.0],
	"staff":[0.045,0.022,0.019,0.002,0.044,-14.0],
}

var weapon := ""
var player: AnimationPlayer
var props: Array[Node3D] = []
var ribbons: Array[MeshInstance3D] = []
var previous := "idle"
var attack := -1
var guard_phase := 0.0
var effects: Array[Effects] = []
var light: OmniLight3D
var female := false
var drive := 0.0
var load_up := 0.0
var impact := 0.0
var counter := 0.0
var guard := 0.0
var sway := 0.0
var breath := 0.0
## Standard-001 lengths to this rig's, and the rig point under standard 001's hips.
var unit := 1.0
var origin := Vector3.ZERO
var rest_hips := Vector3(0,0.49,0)
var auto_return := true
const STANDARD_HIPS := 0.49


## fit: another rig than standard 001 (male or female), which takes the authored positions scaled to it.
func setup(ap: AnimationPlayer, female_rig: bool, fit := false) -> void:
	female = female_rig
	var rig := get_skeleton()
	rest_hips = rig.get_bone_global_rest(rig.find_bone("mixamorig_Hips")).origin
	if fit:
		unit = rest_hips.y/STANDARD_HIPS
		origin = Vector3(rest_hips.x,0,rest_hips.z)
	else:
		rest_hips = Vector3(0,STANDARD_HIPS,0)
	light = OmniLight3D.new()
	light.visible = false
	light.omni_range = 1.35*unit
	light.shadow_enabled = false
	get_skeleton().add_child(light)
	player = ap
	player.animation_finished.connect(_finished)


func equip(kind: String) -> void:
	if kind == weapon: return
	cancel()
	light.visible = false
	effects.clear()
	for node in props: node.free()
	for node in ribbons: node.free()
	props.clear()
	ribbons.clear()
	weapon = kind
	if kind.is_empty(): return
	# The kind's clips only go on once it is equipped (see Clips.install).
	Clips.install(player,get_skeleton(),kind)
	for i in (2 if kind == "dual" else 1):
		var prop := Prop.new()
		get_skeleton().add_child(prop)
		prop.build(kind)
		prop.unit = unit
		prop.ground = origin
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
		effects.append(Effects.new(trail, prop))


func perform(index: int) -> void:
	if weapon.is_empty() or index not in [0,1]: return
	if attack < 0: previous = player.current_animation
	for fx in effects: fx.reset()
	attack = index
	player.play("showcase/"+weapon+"_"+str(index+1),0.08)
	player.seek(0,true)


func cancel() -> void:
	if attack < 0: return
	light.visible = false
	drive = 0.0
	impact = 0.0
	for fx in effects: fx.reset()
	attack = -1
	if auto_return:
		player.play(previous if previous in ["idle","walk","run","t_pose"] else "idle",0.12)


func _finished(id: StringName) -> void:
	if String(id).begins_with("showcase/"): cancel()


## Follow clips the owner plays itself ("showcase/<weapon>_<n>"), and an owner that moves on mid-attack.
func _follow_player() -> void:
	var current := String(player.current_animation)
	var index := -1
	if current.begins_with("showcase/"+weapon+"_"):
		index = int(current.get_slice("_",current.get_slice_count("_")-1))-1
	if index == attack:
		if index < 0 and not current.is_empty(): previous = current
		return
	if index < 0:
		var keep := auto_return
		auto_return = false
		cancel()
		auto_return = keep
		return
	if attack < 0 and not current.begins_with("showcase/"): previous = current
	for fx in effects: fx.reset()
	attack = index


## A point authored in standard 001's skeleton space, in this rig's.
func _rig(point: Vector3) -> Vector3:
	return origin+point*unit


func _frame(seconds: float, offhand: bool) -> Transform3D:
	if offhand and attack >= 0:
		# Delay the second arc through the crossing, then settle both hands together.
		var t := seconds/player.current_animation_length
		seconds -= Clips.SECOND_CUT*smoothstep(0,0.28,t)*(1.0-smoothstep(0.65,1,t))
	var pose := Clips.sample(weapon,attack,seconds)
	var center := Vector3(pose[1],pose[2],pose[3])
	var yaw: float = pose[4]
	var pitch: float = pose[5]
	var ready := guard if attack >= 0 else 1.0
	if attack >= 0 and previous != "idle":
		ready = 1.0-smoothstep(0,0.18,minf(seconds,player.current_animation_length-seconds))
	var roll := 0.0
	match weapon:
		"sword":
			yaw += (15.0 if female else -5.0)*ready
			pitch += (10.0 if female else -5.0)*ready
			center.y += (0.029 if female else -0.008)*ready
			roll = 0.31
		"greatsword":
			yaw -= (20.0 if female else 4.0)*ready
			pitch += (7.0 if female else -6.0)*ready
			center.x -= 0.017*ready
			roll = 0.78*ready+0.22*(1.0-ready)
		"dual":
			# A high checking hand and a low, trailing hand. Separate the crossed paths.
			var high := 1.0 if offhand != female else -1.0
			var cross_weight := smoothstep(-0.17,-0.04,center.x)
			center.y += (-0.043 if offhand else 0.043)*cross_weight + high*0.051*ready
			center.z += (-0.022 if offhand else 0.022)*cross_weight + high*0.039*ready
			yaw += high*16.0*ready
			pitch += high*28.0*ready
			roll = 0.56
		"staff":
			pitch += (5.0 if female else -3.0)*ready
			center.y += (0.025 if female else -0.020)*ready
	# The two body presets use different lines into and out of the same beat.
	if female and attack >= 0:
		match weapon:
			"sword":
				pitch += (13.0 if attack==0 else -9.0)*load_up-8.0*drive
				center.y += 0.028*drive
			"greatsword":
				yaw -= 19.0*load_up
				pitch += 12.0*drive if attack==1 else 4.0*drive
			"dual":
				pitch += (14.0 if offhand else -12.0)*drive
			"staff":
				yaw -= 15.0*load_up
				center.x += 0.03*drive
	if offhand:
		center.x = -center.x
		yaw = -yaw
		roll = -roll
	if guard > 0.0:
		var pulse := sin(guard_phase*2.0+(1.3 if offhand else 0.0))
		var heft := 0.48 if weapon in ["greatsword","staff"] else 1.0
		pitch += (4.5*pulse+3.0*cos(guard_phase))*heft*ready
		yaw += 6.0*sin(guard_phase-0.7)*ready
		center.z += 0.017*pulse*heft*ready
		center.y += 0.009*sin(guard_phase-0.55)*ready
	yaw = deg_to_rad(yaw)
	pitch = deg_to_rad(pitch)
	var axis := Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var across := Vector3(cos(yaw),0,-sin(yaw))
	if weapon == "staff": across = Vector3.RIGHT
	var normal := across.cross(axis).normalized()
	return Transform3D((Basis(axis,roll)*Basis(axis.cross(normal),axis,normal)).scaled_local(Vector3.ONE*unit),_rig(center))


func _timing(seconds: float, ready: bool) -> void:
	drive = 0.0
	load_up = 0.0
	impact = 0.0
	counter = 0.0
	guard = 0.0
	if ready:
		guard_phase = TAU*player.current_animation_position/player.current_animation_length
		guard = 1.0
	elif attack >= 0:
		var contact: float = Clips.CONTACT[weapon][attack]
		var delta := seconds-contact
		var heavy := weapon == "greatsword"
		var wind := 0.26 if heavy else 0.17
		var follow := 0.22 if heavy or weapon == "dual" else 0.14
		var push := smoothstep(-wind,0.008,delta)
		load_up = smoothstep(0,contact-wind,seconds)*(1.0-push)
		drive = push-smoothstep(contact+follow,player.current_animation_length-0.04,seconds)
		impact = smoothstep(-0.042,0.012,delta)*(1.0-smoothstep(0.012,0.16,delta))
		if weapon == "dual":
			counter = smoothstep(0,Clips.SECOND_CUT,delta)*drive
			impact += smoothstep(0.062,0.115,delta)*(1.0-smoothstep(0.115,0.235,delta))
		if previous == "idle":
			guard = 1.0-smoothstep(0,0.18,seconds)
			if seconds > contact:
				guard_phase = 0.0
				guard = smoothstep(contact+follow,player.current_animation_length,seconds)
	sway = (sin(guard_phase)-0.32*sin(2*guard_phase))*guard
	breath = (sin(2*guard_phase)+0.55*sin(guard_phase))*guard


func _footwork(rig: Skeleton3D, seconds: float, weight: float) -> Vector3:
	var style: Array = MOTION[weapon]
	var step_in := 0.0
	var step_out := 0.0
	var pose := Clips.sample(weapon,attack,seconds)
	var turn: float = pose[6]
	if attack >= 0:
		var contact: float = Clips.CONTACT[weapon][attack]
		var lead := (0.055 if weapon == "greatsword" else 0.032)*smoothstep(0,0.12,seconds)
		turn = Clips.sample(weapon,attack,seconds+lead)[6]
		step_in = smoothstep(contact-0.24,contact-0.045,seconds)
		step_out = smoothstep(contact+0.19,player.current_animation_length-0.045,seconds)
	var heave: float = pose[7]-Clips.POSES[weapon][7]
	var shift := Vector3(style[1]*(drive-0.82*load_up+0.46*sway-0.62*counter),
		-style[2]-0.018*load_up-0.034*drive-0.022*heave+0.009*breath,
		style[0]*(drive-0.52*load_up+0.24*sway))
	if weapon == "greatsword": shift.y -= 0.012*impact
	var hips := rig.find_bone("mixamorig_Hips")
	var goal := rig.get_bone_global_rest(hips)
	var twist: float = style[5]-13.0*load_up+26.0*drive+4.0*sway-19.0*counter
	if female:
		twist -= 7.0*(1.0-drive)
		shift.x -= 0.012*(1.0-drive)
		shift.z += 0.008*drive
	goal.basis = Basis(Vector3.UP,deg_to_rad(twist))*goal.basis
	var width: float = style[3]-(0.012 if female else 0.0)
	var stride: float = style[4]+(0.012 if female else 0.0)
	var front := Vector3(width,0,stride+style[0]*1.12*(step_in-step_out))
	front.y = 0.032*sin(PI*step_in)+0.021*sin(PI*step_out)
	var rear := Vector3(-width,0,-stride*0.8)
	shift *= unit
	front *= unit
	rear *= unit
	# Limit pelvis height before solving, so even the far ankle stays planted.
	for side in ["Left","Right"]:
		var prefix := "mixamorig_"+str(side)
		var thigh := rig.get_bone_global_rest(rig.find_bone(prefix+"UpLeg")).origin
		var knee := rig.get_bone_global_rest(rig.find_bone(prefix+"Leg")).origin
		var ankle := rig.get_bone_global_rest(rig.find_bone(prefix+"Foot")).origin
		var span := thigh.distance_to(knee)+knee.distance_to(ankle)-0.002
		var socket := goal*(rig.get_bone_global_rest(hips).affine_inverse()*thigh)
		var delta := socket+shift-ankle-(front if side=="Left" else rear)
		shift.y -= maxf(0.0,delta.y-sqrt(maxf(0.0,span*span-delta.x*delta.x-delta.z*delta.z)))
	goal.origin += shift
	rig.set_bone_global_pose(hips,rig.get_bone_global_pose(hips).interpolate_with(goal,weight))
	_plant(rig,"Left",front,weight)
	_plant(rig,"Right",rear,weight)
	var tilt: float = 4.0+8.0*pose[7]+7.0*drive-4.0*load_up+1.9*breath
	var bank := 5.0*load_up-6.0*drive+6.0*counter-2.0*sway
	if female: bank += 4.0*drive-3.0*load_up
	if attack == 1 and weapon=="sword": tilt -= 13.0*drive
	var angles := Vector3(tilt,turn+3.5*sway,bank)*PI/180.0
	_orient(rig,"Spine",angles*0.55,weight)
	_orient(rig,"Spine1",angles*0.45,weight)
	_orient(rig,"Neck",-angles*0.78-Vector3.UP*deg_to_rad(twist)*0.85,weight)
	return (shift*Vector3(1,0.74,1)+Vector3(0,0.009*breath,0.014*sway)*unit)


# Solve both segments against a fixed ankle target, keeping the sole level.
func _plant(rig: Skeleton3D, side: String, stride: Vector3, weight: float) -> void:
	var prefix := "mixamorig_"+side
	var thigh := rig.find_bone(prefix+"UpLeg")
	var shin := rig.find_bone(prefix+"Leg")
	var foot := rig.find_bone(prefix+"Foot")
	var hip := rig.get_bone_global_pose(thigh).origin
	var a := rig.get_bone_global_rest(thigh)
	var b := rig.get_bone_global_rest(shin)
	var c := rig.get_bone_global_rest(foot)
	var upper := b.origin-a.origin
	var lower := c.origin-b.origin
	c.origin += stride
	c.basis = Basis(Vector3.UP,0.06 if side == "Left" else -0.41)*c.basis
	c = rig.get_bone_global_pose(foot).interpolate_with(c,weight)
	var line := c.origin-hip
	var axis := line.normalized()
	var d := minf(line.length(),upper.length()+lower.length()-0.0001)
	var reach := (upper.length_squared()-lower.length_squared()+d*d)/(2*d)
	var pole := Vector3(0.22 if side=="Left" else -0.56,0,1).slide(axis).normalized()
	var knee := hip+axis*reach+pole*sqrt(maxf(0,upper.length_squared()-reach*reach))
	c.origin = hip+axis*d
	a.basis = Basis(Quaternion(upper.normalized(),(knee-hip).normalized()))*a.basis
	b.basis = Basis(Quaternion(lower.normalized(),(c.origin-knee).normalized()))*b.basis
	rig.set_bone_global_pose(thigh,Transform3D(a.basis,hip))
	rig.set_bone_global_pose(shin,Transform3D(b.basis,knee))
	rig.set_bone_global_pose(foot,c)


func _orient(rig: Skeleton3D, bone: String, angles: Vector3, weight: float) -> void:
	var idx := rig.find_bone("mixamorig_"+bone)
	var goal := rig.get_bone_rest(idx).basis.get_rotation_quaternion()*Quaternion.from_euler(angles)
	rig.set_bone_pose_rotation(idx,rig.get_bone_pose_rotation(idx).slerp(goal,weight))


func _process_modification() -> void:
	if props.is_empty(): return
	_follow_player()
	var inspecting := player.current_animation == "t_pose"
	for prop in props: prop.visible = not inspecting
	for ribbon in ribbons: ribbon.visible = not inspecting
	light.visible = false
	if inspecting:
		drive = 0.0
		impact = 0.0
		return
	var rig := get_skeleton()
	var seconds := player.current_animation_position if attack >= 0 else 0.0
	var hips := rig.get_bone_global_pose(rig.find_bone("mixamorig_Hips")).origin
	var offset := hips-rest_hips
	var ready := player.current_animation == "idle"
	_timing(seconds,ready)
	if ready or attack >= 0:
		var blend := 1.0
		if attack >= 0 and previous != "idle":
			blend = smoothstep(0,0.12,seconds)*(1.0-smoothstep(player.current_animation_length-0.13,player.current_animation_length,seconds))
		offset = offset.lerp(_footwork(rig,seconds,blend),blend)
	for i in props.size():
		var trans := _frame(seconds,i == 1)
		trans.origin += offset
		var axis := trans.basis.y.normalized()
		if weapon == "greatsword":
			# Project both grip points into reach before committing either wrist.
			var spacing := axis*0.075*unit
			for iteration in 3:
				trans.origin = _arm(rig,false,trans.origin,axis,false)
				trans.origin = _arm(rig,true,trans.origin-spacing,axis,false)+spacing
			_arm(rig,true,trans.origin-spacing,axis)
		trans.origin = _arm(rig,i == 1,trans.origin,axis)
		props[i].transform = trans
		if attack >= 0:
			var hit: float = Clips.CONTACT[weapon][attack]+i*Clips.SECOND_CUT
			effects[i].draw(weapon,attack,seconds,hit,_frame.bind(i == 1))
	if weapon in ["sword","staff"] and (attack >= 0 or ready):
		_free_hand(rig,offset)
	if attack >= 0:
		var prop := props[0] as Prop
		var energy := impact
		if weapon == "staff": energy += 0.52*load_up+0.32*drive
		light.visible = energy > 0.01
		light.light_color = prop.accent
		light.light_energy = energy*(1.45 if weapon=="staff" else 0.86)
		light.position = prop.transform*(Vector3.UP*prop.reach*0.76)


# The empty hand has its own line of action. It opens to cast and pulls back on a cut.
func _free_hand(rig: Skeleton3D, offset: Vector3) -> void:
	var casting := weapon == "staff"
	var wrist := Vector3(0.147,0.673,0.135) if casting else Vector3(0.159,0.667,0.129)
	var fingers := Vector3(-0.55,0.76,0.30)
	if casting:
		wrist += Vector3(-0.077,0.046,0.042)*load_up
		wrist += (Vector3(-0.069,0.069,0.085) if attack==0 else Vector3(0.133,-0.086,-0.033))*drive
		fingers = Vector3(-0.34,0.85,0.3).lerp(Vector3(0.24,0.32,1.0) if attack==0 else Vector3(1,-0.24,0.13),drive)
	else:
		wrist += Vector3(0.022,0.074,0.087)*load_up+Vector3(0.082,-0.103,-0.22)*drive
		fingers = fingers.lerp(Vector3(0.7,-0.64,-0.37),drive)+Vector3.BACK*0.72*sin(PI*drive)
	var x := fingers.normalized()
	var normal := Vector3(0.8,0.12,-0.63) if casting else Vector3(0.73,0.68,0.0)
	var back := normal.slide(x).normalized()
	_arm(rig,true,_rig(wrist)+offset,Vector3.ZERO,true,Basis(x,back,x.cross(back)))


# Solve the elbow in the shoulder plane. For an empty hand, target is the wrist itself.
func _arm(rig: Skeleton3D, left: bool, target: Vector3, axis: Vector3, apply := true, palm := Basis.IDENTITY) -> Vector3:
	var side := "mixamorig_Left" if left else "mixamorig_Right"
	var mirror := 1.0 if left else -1.0
	var arm := rig.find_bone(side+"Arm")
	var fore := rig.find_bone(side+"ForeArm")
	var hand := rig.find_bone(side+"Hand")
	var start := rig.get_bone_global_pose(arm).origin
	var upper := rig.get_bone_global_rest(fore).origin-rig.get_bone_global_rest(arm).origin
	var lower := rig.get_bone_global_rest(hand).origin-rig.get_bone_global_rest(fore).origin
	var centre := Vector3.ZERO
	if axis != Vector3.ZERO:
		# A crossing dagger can point straight down the shoulder-to-grip line.
		# Bias its palm towards the elbow to avoid flipping at that singularity.
		var bias := (Vector3(mirror*0.025,-0.095,0.03) if weapon=="dual" else Vector3.ZERO)*unit
		var along := (target-start+bias).slide(axis)
		if along.length_squared() < 0.0001: along = Vector3(mirror,-1.0,0.5).slide(axis)
		var x := along.normalized()*mirror
		palm = Basis(x,axis.cross(x),axis)
		centre = palm*Vector3(0.046*mirror,-0.025,0)*unit
	var line := target-centre-start
	var distance := clampf(line.length(),0.05*unit,upper.length()+lower.length()-0.001)
	var direction := line.normalized()
	var wrist := start+direction*distance
	if not apply: return wrist+centre
	var pole := Vector3(mirror*0.78,-1,-0.32).slide(direction).normalized()
	var projection := (upper.length_squared()-lower.length_squared()+distance*distance)/(2.0*distance)
	var elbow := start+direction*projection+pole*sqrt(maxf(0,upper.length_squared()-projection*projection))
	var shoulder_turn := Basis(Quaternion(upper.normalized(),(elbow-start).normalized()))
	var elbow_turn := Basis(Quaternion((shoulder_turn*lower).normalized(),(wrist-elbow).normalized()))*shoulder_turn
	rig.set_bone_global_pose(arm,Transform3D(shoulder_turn*rig.get_bone_global_rest(arm).basis,start))
	rig.set_bone_global_pose(fore,Transform3D(elbow_turn*rig.get_bone_global_rest(fore).basis,elbow))
	rig.set_bone_global_pose(hand,Transform3D(palm*rig.get_bone_global_rest(hand).basis,wrist))
	return wrist+centre
