extends RefCounted
## Standard 001 rig. Rows are [seconds, grip xyz, azimuth, elevation, torso yaw, compression].
## The first and last keys share the equipped idle pose.
const POSES := {
	"sword":[0,-0.166,0.646,0.167,-24,47,-14,0.36],
	"greatsword":[0,-0.065,0.683,0.173,-46,49,-19,0.52],
	"dual":[0,-0.202,0.610,0.114,-49,21,-9,0.67],
	"staff":[0,-0.205,0.609,0.096,-67,76,-12,0.16],
}

# The strike, weight transfer, lighting and camera share the same clock in seconds.
const CONTACT := {
	"sword":[0.405,0.492], "greatsword":[0.81,0.825],
	"dual":[0.348,0.543], "staff":[0.765,0.837]
}
const SECOND_CUT := 0.115
const CLIPS := {
	"sword":[
		[0.98, [0.14,-0.218,0.717,0.085,-65,55,-33,0.66],
			[0.265,-0.240,0.801,0.070,-95,68,-41,0.77],
			[0.35,-0.143,0.769,0.223,-41,35,-14,0.91],
			[0.458,0.057,0.603,0.199,57,-19,37,1.06],
			[0.566,0.089,0.555,0.138,87,-28,42,0.88],
			[0.688,0.060,0.580,0.164,69,-23,31,0.76]],
		[1.13, [0.19,-0.252,0.571,0.086,-72,-13,-25,0.80],
			[0.345,-0.238,0.513,0.058,-86,-42,-38,1.12],
			[0.438,-0.183,0.608,0.203,-27,-19,-17,0.88],
			[0.571,-0.035,0.855,0.21,31,63,30,0.12],
			[0.681,-0.065,0.883,0.14,58,83,29,0.03],
			[0.81,-0.089,0.811,0.181,40,68,14,0.19]]
	],
	"greatsword":[
		[1.48, [0.19,-0.106,0.626,0.123,-62,36,-31,0.94],
			[0.50,-0.073,0.871,0.102,-70,84,-29,0.15],
			[0.656,-0.043,0.9,0.107,-24,112,-22,0.04],
			[0.743,-0.014,0.824,0.189,-8,61,-5,0.46],
			[0.86,0.022,0.574,0.193,6,-30,16,1.25],
			[0.935,0.033,0.538,0.17,9,-42,19,1.36],
			[1.107,0.017,0.567,0.158,4,-30,12,1.01]],
		[1.57, [0.36,-0.116,0.685,0.124,-96,26,-39,0.82],
			[0.635,-0.12,0.638,0.082,-118,8,-51,1.16],
			[0.754,-0.081,0.654,0.181,-72,2,-33,0.91],
			[0.908,0.067,0.663,0.194,72,3,37,0.63],
			[1.039,0.112,0.704,0.102,119,19,52,0.39],
			[1.19,0.087,0.711,0.142,104,25,40,0.54]]
	],
	"dual":[
		[1.0, [0.204,-0.261,0.773,0.072,-79,48,-26,0.52],
			[0.30,-0.155,0.739,0.209,-24,17,-7,0.80],
			[0.427,0.013,0.642,0.209,63,-26,21,1.04],
			[0.55,0.001,0.595,0.184,71,-37,-16,0.98],
			[0.70,-0.094,0.560,0.173,27,-40,-12,0.84]],
		[1.28, [0.268,-0.026,0.652,0.181,54,13,9,1.0],
			[0.42,-0.033,0.699,0.182,63,31,19,1.12],
			[0.608,-0.221,0.762,0.176,-52,17,-21,0.58],
			[0.776,-0.3,0.775,0.044,-107,5,16,0.25],
			[0.931,-0.272,0.717,0.078,-98,-9,4,0.37]]
	],
	"staff":[
		[1.45, [0.32,-0.208,0.739,0.087,-74,74,-24,0.4],
			[0.61,-0.228,0.803,0.082,-63,104,-37,0.45],
			[0.765,-0.174,0.708,0.232,3,14,18,0.88],
			[0.846,-0.177,0.678,0.194,5,5,21,0.99],
			[1.06,-0.184,0.709,0.201,6,19,12,0.72]],
		[1.64, [0.42,-0.249,0.817,0.078,-76,56,-15,0.0],
			[0.68,-0.19,0.86,0.12,-3,85,-3,0.08],
			[0.837,-0.182,0.494,0.144,1,88,8,1.15],
			[0.923,-0.181,0.507,0.138,0,90,8,1.20],
			[1.14,-0.18,0.513,0.132,0,90,9,1.0]]
	]
}


# Stretch a few frames at contact. The player clock and the end of the clip stay unchanged.
static func action_time(kind: String, index: int, seconds: float) -> float:
	var delta := seconds - float(CONTACT[kind][index])
	var window := 0.102 if kind == "greatsword" else 0.064
	var strength := 0.82 if kind == "greatsword" else 0.58
	return seconds - delta*strength*(1.0-smoothstep(0.0,window,absf(delta)))


# Monotone Hermite tangents preserve momentum through contact and stop at reversals.
static func _slope(a: Array, b: Array, c: Array, j: int) -> float:
	var left: float = (b[j]-a[j])/(b[0]-a[0])
	var right: float = (c[j]-b[j])/(c[0]-b[0])
	return 2.0*left*right/(left+right) if left*right > 0.0 else 0.0


static func sample(kind: String, index: int, seconds: float) -> Array:
	var a: Array = POSES[kind]
	if index < 0: return a
	seconds = action_time(kind,index,seconds)
	var keys: Array = CLIPS[kind][index]
	var finish := a.duplicate()
	finish[0] = keys[0]
	for i in range(1,keys.size()+1):
		var b: Array = keys[i] if i < keys.size() else finish
		if seconds <= b[0]:
			var span: float = b[0]-a[0]
			var t := clampf((seconds-a[0])/span,0.0,1.0)
			var result := [seconds]
			for j in range(1,8):
				var start := _slope(keys[i-2] if i>2 else POSES[kind],a,b,j) if i>1 else 0.0
				var end := _slope(a,b,keys[i+1] if i+1<keys.size() else finish,j) if i<keys.size() else 0.0
				result.append(lerpf(a[j],b[j],smoothstep(0,1,t))+span*t*(1-t)*((1-t)*start-t*end))
			return result
		a = b
	return POSES[kind]


# AnimationPlayer owns playback, transitions and completion. Supply a neutral base
# for the modifier so no shoulder or hip motion leaks in from the last walk/run.
# Only the equipped kind's two clips go on ("showcase/<kind>_1", "_2"): Godot 4.6 has crashed when a player that is
# playing takes many more animations (several characters later), so the player keeps the count it had with the
# game's own two attack clips. A kind already installed is left as it is.
static func install(player: AnimationPlayer, rig: Skeleton3D, kind: String) -> void:
	if player.has_animation("showcase/"+kind+"_1"): return
	var library: AnimationLibrary
	if player.has_animation_library("showcase"): library = player.get_animation_library("showcase")
	else: library = AnimationLibrary.new()
	var idle := player.get_animation("idle")
	var path := String(idle.track_get_path(0)).get_slice(":",0)
	for index in 2:
		var anim := _neutral(path,rig)
		anim.length = CLIPS[kind][index][0]
		library.add_animation(kind+"_"+str(index+1),anim)
	if not player.has_animation_library("showcase"): player.add_animation_library("showcase",library)


static func _neutral(path: String, rig: Skeleton3D) -> Animation:
	var base := Animation.new()
	for name in ["Hips","Spine","Spine1","Spine2","Neck","LeftShoulder","RightShoulder",
			"LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot"]:
		var bone := "mixamorig_"+str(name)
		var idx := rig.find_bone(bone)
		if idx < 0: continue
		var rest := rig.get_bone_rest(idx)
		var track := base.add_track(Animation.TYPE_ROTATION_3D)
		base.track_set_path(track,NodePath(path+":"+bone))
		base.rotation_track_insert_key(track,0,rest.basis.get_rotation_quaternion())
		if name == "Hips":
			var pos := base.add_track(Animation.TYPE_POSITION_3D)
			base.track_set_path(pos,NodePath(path+":"+bone))
			base.position_track_insert_key(pos,0,rest.origin)
	return base
