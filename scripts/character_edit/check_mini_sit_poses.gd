extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_sit_poses.gd
## Every sitting pose (mini_sit_poses.gd), picked in the menu, at the slider limits: hips, knees and ankles off the
## ground and the legs' reach, the supporting palm on the ground, no jump on the way down, and back to standing.

const STEP := 1. / 60.

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true


func _run() -> void:
	var editor: Node3D = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	var rig: Node3D = editor.combat
	var poses: Dictionary = rig.SitPoses.POSES
	for limits: Vector3 in [Vector3.ONE, Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8)]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in poses:
			var at := "%s %s" % [id, limits]
			var index: int = editor.GESTURES.keys().find(id) + 1
			_check(index > 0 and editor.gesture_menu.get_item_text(index) == poses[id].label, at + ": not in the menu")
			editor.gesture_menu.select(index)
			editor.gesture_menu.item_selected.emit(index)
			var before := Vector3.INF
			for frame in 120:
				editor._process(STEP)
				var head: Vector3 = rig.output.chest * Vector3(0, .64, 0)
				_check(before == Vector3.INF or head.distance_to(before) < .04, at + ": the body jumps")
				before = head
			var material: ShaderMaterial = editor.materials[0]
			for side: String in ["r", "l"]:
				var hip: Vector3 = material.get_shader_parameter("rig_hip_" + side)
				var knee: Vector3 = material.get_shader_parameter("rig_knee_" + side)
				var ankle: Vector3 = material.get_shader_parameter("rig_ankle_" + side)
				_check(hip.y > .06 and knee.y > .035 and ankle.y > .035, "%s: leg in the ground %.3f %.3f %.3f" % [at, hip.y, knee.y, ankle.y])
				if id in ["sit_cross", "sit_zen"]: _check(absf(knee.x) > absf(hip.x) + .04, at + ": knees not spread")
				_check(ankle.distance_to(rig.output["foot_" + side.to_upper()]) < .003, at + ": foot out of reach")
				if poses[id].hands[side.to_upper()].on == "ground":
					var palm: Vector3 = rig._arm_joints(rig.output, side.to_upper())[2]
					print("%s: palm %.3f above the ground" % [at, palm.y])
					_check(palm.y > .02 and (palm.y < .05 or limits != Vector3.ONE), at + ": palm not on the ground")
			_check(material.get_shader_parameter("rig_floor") == 0., at + ": no floor for the cloth")
	editor.gesture_menu.select(0)
	editor.gesture_menu.item_selected.emit(0)
	_check(editor.gesture == "" and not editor.materials[0].get_shader_parameter("rigged"), "Does not stand up again")
	if not failed: print("Mini sitting poses: %d poses at the slider limits passed." % poses.size())
	quit(1 if failed else 0)
