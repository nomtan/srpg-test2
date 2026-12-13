extends SceneTree
## godot --headless --fixed-fps 60 -s scripts/character_edit/check_combat_motion.gd
## Sample the modified skeleton, before Godot restores the player's source tracks.
## The edit's own weapon layer carries the staff only (the other weapons are the game's SwordCombat loadouts:
## check_wardrobe.gd); its sword, greatsword and dual clips stay in attack_clips.gd.
const Clips := preload("res://scripts/character_edit/attack_clips.gd")
var rig: Skeleton3D
var layer: SkeletonModifier3D
var last := {}
var failures := {}
var label := ""
var samples := 0


func _initialize() -> void:
	call_deferred("_test")


func _require(ok: bool, message: String) -> void:
	if ok or failures.has(label+message): return
	failures[label+message] = true
	push_error("%s at %.3fs: %s" % [label,layer.player.current_animation_position,message])


func _measure() -> void:
	if layer.attack < 0: return
	samples += 1
	var foot := rig.find_bone("mixamorig_RightFoot")
	var rear := rig.get_bone_global_pose(foot).origin
	_require(absf(rear.y-rig.get_bone_global_rest(foot).origin.y)<0.0001,"rear ankle off ground")
	if last.has("rear"): _require(rear.distance_to(last.rear)<0.0001,"rear ankle drift")
	last.rear = rear
	for side in ["Left","Right"]:
		var wrist := rig.find_bone("mixamorig_"+side+"Hand")
		var palm := rig.get_bone_global_pose(wrist)
		_require(palm.is_finite(),"invalid wrist")
		var rotation := palm.basis*rig.get_bone_global_rest(wrist).basis.inverse()
		var q := rotation.get_rotation_quaternion()
		if last.has(side):
			_require(q.angle_to(last[side])<deg_to_rad(70),"wrist flip "+side)
		last[side] = q
		var left: bool = side=="Left"
		if left and layer.weapon not in ["dual","greatsword"]: continue
		var center := palm.origin+rotation*Vector3(0.046 if left else -0.046,-0.025,0)
		var prop: Node3D = layer.props[1 if left and layer.weapon=="dual" else 0]
		var grip := prop.transform*(Vector3.DOWN*0.075 if left and layer.weapon=="greatsword" else Vector3.ZERO)
		_require(center.distance_to(grip)<0.002,"lost grip "+side)
	for i in layer.ribbons.size():
		var hit: float = Clips.CONTACT[layer.weapon][layer.attack]+Clips.SECOND_CUT*i
		if absf(layer.player.current_animation_position-hit)<=0.012:
			_require(layer.ribbons[i].mesh.get_surface_count()>0,"missing trail")
			_require(layer.light.visible,"missing flash")


func _test() -> void:
	var editor = load("res://samples/JRPGCharacterEdit.tscn").instantiate()
	root.add_child(editor)
	for sex in ["male","female"]:
		editor.set_sex(sex)
		editor.reset_recipe()
		var player: AnimationPlayer = editor.character.animation_player
		layer = editor.character.arsenal
		rig = editor.character.skeleton
		layer.modification_processed.connect(_measure)
		player.speed_scale = 0
		for kind in ["staff"]:
			editor._equip("weapon",kind)
			player = editor.character.animation_player
			layer = editor.character.arsenal
			rig = editor.character.skeleton
			if not layer.modification_processed.is_connected(_measure): layer.modification_processed.connect(_measure)
			for index in 2:
				label = "%s %s %d" % [sex,kind,index+1]
				editor.play("idle")
				player.seek(0,true)
				await process_frame
				var pose: Transform3D = layer.props[0].transform
				player.seek(player.current_animation_length*0.31,true)
				await process_frame
				_require(not pose.is_equal_approx(layer.props[0].transform),"static guard")
				last.clear()
				samples = 0
				editor.play_attack(index)
				player.speed_scale = 0
				var count := ceili(60*player.current_animation_length)
				for frame in count:
					player.seek(frame/60.0,true)
					await process_frame
				_require(samples>=count,"incomplete sampling")
				editor.play("idle")
				await process_frame
				_require(not layer.light.visible and layer.ribbons[0].mesh.get_surface_count()==0,"residual effects")
	if failures.is_empty(): print("Both rigs passed guard, contact and recovery checks for both staff attacks.")
	quit(0 if failures.is_empty() else 1)
