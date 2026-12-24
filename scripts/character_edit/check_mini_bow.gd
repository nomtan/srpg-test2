extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_bow.gd
## The bow's skill poses from every stance at the slider limits: they strike and shoot nothing, keep the bow in the left
## hand and off the ground, leave the drawing hand open, and leave the stance and come back to it without a jump.


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	rig = editor.combat
	_check_casts()
	if not failed: print("Mini bow: skill poses from every stance at the slider limits passed.")
	quit(1 if failed else 0)


func _check_casts() -> void:
	var fields: Array = Motion.attacks("bow", true).map(func(entry: Array) -> String: return entry[1])
	_check(fields == ["slash_clip", "overhead_clip", "cast_1_clip", "cast_2_clip", "guard_clip"], "bow: attacks %s" % [fields])
	for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in [""] + editor.Stances.of("bow"):
			_pick(id if id != "" else editor.Stances.of("bow")[0])
			rig.stance = id
			var stood := INF
			for i in 60:
				rig.animate(STEP, 0., 0)
				if i >= 40: stood = minf(stood, _lowest())
			for field: String in ["cast_1_clip", "cast_2_clip"]:
				var at := "bow '%s' %s %s" % [id, field, limits]
				rig.play(field)
				_check(rig.gear.is_attack_clip(rig.action) and rig.gear.impact_time(rig.action) < 0., at + ": strikes or is no attack")
				_check(not rig.Gear.BW_FX.has(rig.action), at + ": shoots an arrow")
				var low := INF
				var jump := 0.
				var turn := 0.
				var before: Transform3D = rig.hands.L.transform
				for i in 150:
					if rig.player.is_playing(): rig.player.advance(STEP)
					rig.animate(STEP, 0., 0)
					var bow: Transform3D = rig.hands.L.transform
					if rig.state == "attack": _check(not editor.materials[0].get_shader_parameter("grip_right"), at + ": the free hand is a fist")
					low = minf(low, _lowest())
					if i == 0 or rig.state == "idle":
						jump = maxf(jump, bow.origin.distance_to(before.origin))
						turn = maxf(turn, bow.basis.y.angle_to(before.basis.y))
					before = bow
				if limits == Vector3.ONE: print("%s: lowest %.3f, jump %.3f, turn %.2f" % [at, low, jump, turn])
				# The bow's plain ready stance itself dips into the ground with the longest arms on the shortest legs.
				_check(low > minf(0., stood - .005), at + ": bow in the ground %.3f, standing %.3f" % [low, stood])
				_check(jump < .1 and turn < .5, at + ": jumps %.3f, %.2f" % [jump, turn])
				_check(rig.state == "idle", at + ": does not come back")
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)


func _lowest() -> float:
	return _weapons().map(func(end: Array) -> float: return (end[1] as Vector3).y).min()
