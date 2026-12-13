extends RefCounted
## Each row is [time, prop centre xyz, azimuth, elevation, torso yaw, squat].
## The first and last keys share the equipped idle pose.
const POSES := {
	"sword":[0,-0.19,0.575,0.105,-17,52,0,0],
	"greatsword":[0,-0.018,0.685,0.188,-27,57,0,0],
	"dual":[0,-0.191,0.58,0.103,-26,36,0,0],
	"staff":[0,-0.204,0.565,0.105,-69,82,0,0],
}
const CLIPS := {
	"sword":[
		[0.98, [0.23,-0.235,0.795,0.105,-74,65,-33,0.55],
			[0.36,-0.131,0.748,0.247,-28,27,-10,0.85],
			[0.51,0.064,0.595,0.18,57,-18,36,1.0],
			[0.68,0.053,0.575,0.179,71,-23,32,0.8]],
		[1.13, [0.29,-0.249,0.551,0.084,-61,-34,-24,1.0],
			[0.44,-0.178,0.655,0.195,-23,-11,-12,0.68],
			[0.61,-0.036,0.826,0.202,23,55,26,0.08],
			[0.77,-0.054,0.829,0.186,42,75,18,0.0]]
	],
	"greatsword":[
		[1.48, [0.40,-0.066,0.84,0.144,-69,70,-22,0.22],
			[0.61,-0.038,0.876,0.145,-39,96,-18,0.07],
			[0.78,0,0.74,0.213,0,27,2,0.63],
			[0.91,0.029,0.584,0.159,6,-32,14,1.12],
			[1.08,0.029,0.58,0.156,7,-34,13,1.05]],
		[1.57, [0.42,-0.098,0.69,0.147,-86,24,-42,0.98],
			[0.61,-0.096,0.664,0.161,-102,7,-48,1.0],
			[0.82,-0.008,0.644,0.20,-4,0,0,0.74],
			[1.02,0.09,0.689,0.148,91,13,49,0.45],
			[1.17,0.09,0.702,0.14,100,22,45,0.4]]
	],
	"dual":[
		[1.0, [0.20,-0.213,0.786,0.119,-55,49,0,0.42],
			[0.37,-0.073,0.718,0.212,18,4,0,0.87],
			[0.49,-0.012,0.634,0.213,53,-27,0,1],
			[0.67,-0.11,0.568,0.162,31,-39,0,0.85]],
		[1.28, [0.27,-0.039,0.677,0.183,46,14,0,1.0],
			[0.42,-0.044,0.717,0.182,34,32,0,0.95],
			[0.61,-0.216,0.749,0.188,-42,21,0,0.45],
			[0.76,-0.30,0.781,0.072,-93,4,0,0.08],
			[0.94,-0.285,0.729,0.075,-104,-6,0,0.1]]
	],
	"staff":[
		[1.45, [0.32,-0.208,0.739,0.087,-74,74,-24,0.4],
			[0.58,-0.218,0.79,0.097,-68,88,-29,0.55],
			[0.79,-0.193,0.695,0.216,2,10,16,0.92],
			[1.02,-0.183,0.686,0.218,4,7,17,0.88]],
		[1.64, [0.42,-0.249,0.817,0.078,-76,56,-15,0.0],
			[0.66,-0.188,0.843,0.121,-3,85,-3,0.12],
			[0.83,-0.182,0.518,0.144,1,88,8,1.15],
			[1.14,-0.18,0.513,0.132,0,90,9,1.0]]
	]
}


static func sample(kind: String, index: int, seconds: float) -> Array:
	var a: Array = POSES[kind]
	if index < 0: return a
	var keys: Array = CLIPS[kind][index]
	for i in range(1,keys.size()+1):
		var b: Array = keys[i] if i < keys.size() else POSES[kind]
		var end: float = b[0] if i < keys.size() else keys[0]
		if seconds <= end:
			var t := clampf((seconds-a[0])/(end-a[0]),0.0,1.0)
			t = lerpf(t,smoothstep(0,1,t),0.62)
			var result := [seconds]
			for j in range(1,8): result.append(lerpf(a[j],b[j],t))
			return result
		a = b
	return POSES[kind]


static func install(player: AnimationPlayer, rig: Skeleton3D) -> void:
	var library := AnimationLibrary.new()
	var idle := player.get_animation("idle")
	var path := String(idle.track_get_path(0)).get_slice(":",0)
	for kind: String in CLIPS:
		for index in 2:
			var anim := Animation.new()
			anim.length = CLIPS[kind][index][0]
			var hips := anim.add_track(Animation.TYPE_POSITION_3D)
			anim.track_set_path(hips,NodePath(path+":mixamorig_Hips"))
			var tracks := {}
			for name in ["Hips","Spine","Spine1","Neck","LeftUpLeg","RightUpLeg","LeftLeg","RightLeg","LeftFoot","RightFoot"]:
				var bone := "mixamorig_"+str(name)
				var track := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(track,NodePath(path+":"+bone))
				tracks[name] = [track,rig.get_bone_rest(rig.find_bone(bone)).basis]
			for frame in 49:
				var t := anim.length*frame/48.0
				var pose := sample(kind,index,t)
				var turn := deg_to_rad(pose[6])
				var bend := deg_to_rad(17.0*pose[7])
				var lean := deg_to_rad(9.0*pose[7])
				var height := 0.49-0.396*(1.0-cos(bend))
				anim.position_track_insert_key(hips,t,Vector3(0,height,0.0))
				for key: String in tracks:
					var row: Array = tracks[key]
					var angle := Vector3.ZERO
					match key:
						"Spine": angle = Vector3(lean*0.55,turn*0.56,0)
						"Spine1": angle = Vector3(lean*0.45,turn*0.44,0)
						"Neck": angle = Vector3(-lean*0.6,-turn*0.67,0)
						"LeftUpLeg","RightUpLeg": angle.x = -bend
						"LeftLeg","RightLeg": angle.x = 1.84*bend
						"LeftFoot","RightFoot": angle.x = -0.84*bend
					var local: Basis = row[1]*Basis.from_euler(angle)
					anim.rotation_track_insert_key(row[0],t,local.get_rotation_quaternion())
			library.add_animation(kind+"_"+str(index+1),anim)
	player.add_animation_library("showcase",library)
