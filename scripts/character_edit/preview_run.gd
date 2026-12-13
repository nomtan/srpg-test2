extends RefCounted
## In-place running cycle for standard 001. The two legs share a periodic
## sagittal curve, staggered by half a stride. +Z is the direction of travel.
const PERIOD := 0.68
const SAMPLES := 64
# Thigh and shin angles forward from vertical, foot pitch (toe down), degrees.
# Strike, load, push, flight, heel recovery, knee drive, reach.
const LEG := [
	Vector3(28,6,-6), Vector3(28,-11,-1), Vector3(22,-22,2), Vector3(10,-30,9),
	Vector3(-3,-34,23), Vector3(-15,-35,43), Vector3(-22,-42,60), Vector3(-20,-56,70),
	Vector3(-11,-74,77), Vector3(4,-89,80), Vector3(23,-84,73), Vector3(39,-65,56),
	Vector3(51,-40,32), Vector3(53,-15,9), Vector3(47,4,-3), Vector3(36,11,-8),
]
const PREFIX := "mixamorig_"


static func install(player: AnimationPlayer, rig: Skeleton3D, body: MeshInstance3D) -> void:
	if not player or not player.has_animation("run"): return
	# Keep all other clips and imported libraries unmodified.
	var source := player.get_animation_library("")
	var library := AnimationLibrary.new()
	for id in source.get_animation_list():
		if id != &"run": library.add_animation(id,source.get_animation(id))
	var run := player.get_animation("run").duplicate() as Animation
	var tracks := {}
	var hip_track := -1
	for track in run.get_track_count():
		if run.track_get_path(track).get_subname_count() == 0: continue
		var name := String(run.track_get_path(track).get_subname(0))
		if name == PREFIX+"Hips" and run.track_get_type(track) == Animation.TYPE_POSITION_3D:
			hip_track = track
		elif run.track_get_type(track) == Animation.TYPE_ROTATION_3D and (name.begins_with(PREFIX) or name == "head"):
			tracks[name.trim_prefix(PREFIX)] = track
		else: continue
		while run.track_get_key_count(track): run.track_remove_key(track,0)
	if hip_track == -1: return
	run.length = PERIOD
	var soles := PackedVector3Array()
	for p: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.y < 0.045 and p.x > 0: soles.append(p)
	for frame in SAMPLES+1:
		_sample(run,rig,tracks,hip_track,soles,frame)
	# Round off the transition from flight to contact with a symmetric 5-tap filter.
	var heights := PackedFloat32Array()
	for i in SAMPLES: heights.append(run.track_get_key_value(hip_track,i).y)
	for i in SAMPLES+1:
		var key: Vector3 = run.track_get_key_value(hip_track,i)
		key.y = (heights[(i-2)%SAMPLES] + 4*heights[(i-1)%SAMPLES] + 6*heights[i%SAMPLES] + 4*heights[(i+1)%SAMPLES] + heights[(i+2)%SAMPLES])/16.0
		run.track_set_key_value(hip_track,i,key)
	library.add_animation("run",run)
	player.remove_animation_library("")
	player.add_animation_library("",library)
	player.play("idle",0.0)


static func _sample(run: Animation, rig: Skeleton3D, tracks: Dictionary, hip_track: int, soles: PackedVector3Array, frame: int) -> void:
	var time := PERIOD*frame/SAMPLES
	var phase := float(frame % SAMPLES)/SAMPLES
	var swing := cos(TAU*phase-0.20)
	var roll := sin(TAU*phase)
	var hips := _angles(3,-6*swing,1.3*roll)
	var chest := _angles(13+cos(2*TAU*phase),7*swing,-2*roll)
	var world := {
		"Hips":hips, "Spine":_angles(9,0,0), "Spine1":chest,
		"Neck":_angles(6,2*swing,0), "head":_angles(3,0,0)
	}
	var ground := -1.0
	for side in ["Left","Right"]:
		var sign_x := 1.0 if side == "Left" else -1.0
		var step := fposmod(phase+(0.0 if side=="Left" else 0.5),1.0)*LEG.size()
		var i := int(step)
		var angles: Vector3 = LEG[i].cubic_interpolate(LEG[(i+1)%16],LEG[(i+15)%16],LEG[(i+2)%16],step-i)
		var thigh := _angles(-angles.x-1.6,-2*sign_x,-4*sign_x)
		var shin := _angles(-angles.y-4,0,-4*sign_x)
		var foot := _angles(angles.z,-10*sign_x,0)
		world[side+"UpLeg"] = thigh
		world[side+"Leg"] = shin
		world[side+"Foot"] = foot
		world[side+"ToeBase"] = foot
		var arm := swing*sign_x
		world[side+"Arm"] = _angles(13+37*arm,4*sign_x,-73*sign_x)
		world[side+"ForeArm"] = _angles(-72+34*arm,-12*sign_x,-84*sign_x)
		world[side+"Hand"] = _angles(-75+34*arm,-12*sign_x,-84*sign_x)
		if step < 8:
			# Predict the lowest point of the planted foot in hip space.
			var ankle := hips*Vector3(0.085*sign_x,-0.020,0) + thigh*Vector3(0.005*sign_x,-0.18,-0.005) + shin*Vector3(0.028*sign_x,-0.215,-0.015)
			var sole := 0.0
			for p in soles:
				sole = minf(sole, (foot*(p-Vector3(0.118,0.075,-0.02))).y)
			ground = -ankle.y-sole
	# Ballistic rise after toe-off. Blend back into contact as the lead heel descends.
	var beat := fposmod(phase,0.5)*16.0
	var flight := 0.501 - 0.0059*pow(beat-5.6,2.0)
	var height := lerpf(ground, maxf(ground,flight),smoothstep(3.75,5.5,beat))
	run.position_track_insert_key(hip_track,time,Vector3(0.005*roll,height,0))
	for key: String in tracks:
		if not world.has(key): continue
		var name := "head" if key=="head" else PREFIX+key
		var bone := rig.find_bone(name)
		var parent := rig.get_bone_parent(bone)
		var ancestor := parent
		var parent_turn := Basis.IDENTITY
		while ancestor >= 0:
			var label := String(rig.get_bone_name(ancestor)).trim_prefix(PREFIX)
			if world.has(label):
				parent_turn = world[label]
				break
			ancestor = rig.get_bone_parent(ancestor)
		var local: Basis = (parent_turn*rig.get_bone_global_rest(parent).basis).inverse()*world[key]*rig.get_bone_global_rest(bone).basis
		run.rotation_track_insert_key(tracks[key],time,local.orthonormalized().get_rotation_quaternion())


static func _angles(pitch: float, yaw: float, roll: float) -> Basis:
	return Basis.from_euler(Vector3(pitch,yaw,roll)*PI/180.0)
