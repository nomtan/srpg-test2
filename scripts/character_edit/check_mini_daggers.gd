extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_daggers.gd
## The dual daggers' attacks and guard (mini_daggers.gd) from every stance; the stances are in check_mini_stances.gd.


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	if "kingdom" in OS.get_cmdline_user_args(): editor._change("weapon_look", 1.)
	editor.set_process(false)
	rig = editor.combat
	for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in [""] + editor.Stances.of("dual_daggers"):
			_pick(id if id != "" else "daggers_guard")
			rig.stance = id
			for entry: Array in Motion.attacks("dual_daggers", true):
				_check_attack(id, entry, "'%s' %s %s" % [id, entry[0], limits])
	_check_moves()
	_check_guard()
	if not failed: print("Mini daggers: attacks from every stance at the slider limits, the stabs, the spin and the guard passed.")
	quit(1 if failed else 0)


## Both tips out of the ground, no jump of either hand, and back to the stance, the hands already in its grip.
func _check_attack(id: String, entry: Array, at: String) -> void:
	for i in 40: rig.animate(STEP, 0., 0)
	var before := [rig.hands.R.position, rig.hands.L.position]
	var held: Dictionary = rig.wrists.duplicate()
	var last: String = rig.state
	rig.play(entry[1])
	_check(not rig.action.is_empty(), at + ": does not start")
	var low := INF
	for i in 90:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
		if last == "attack" and rig.state == "idle" and entry[1] != "guard_clip":
			for side: String in ["R", "L"]:
				_check((rig.wrists[side] as Quaternion).angle_to(held[side]) < deg_to_rad(45.), at + ": hand %s turns over after the attack" % side)
		last = rig.state
		for weapon: Array in _weapons(): low = minf(low, weapon[1].y)
		if i == 0:
			for index in 2: _check(_weapons()[index][0].origin.distance_to(before[index]) < .1, at + ": the hand jumps")
	_check(low > 0., at + ": tip in the ground %.3f" % low)
	_settle(id, entry[0], 130, 0)
	_check(rig.state == "idle", at + ": does not come back")


## Two stabs of the left hand, then two of the right one; the spin goes twice round, arms wide.
func _check_moves() -> void:
	rig.stance = ""
	for i in 40: rig.animate(STEP, 0., 0)
	rig.play_clip(rig.Daggers.THRUST)
	var stabs := []
	var out := {"R": false, "L": false}
	for time in range(0, 400, 5):
		var pose: Dictionary = rig._clip_pose(time * .001)
		for side: String in ["L", "R"]:
			var arm: Vector3 = rig._arm_joints(pose, side)[2] - rig._shoulders(pose)
			var reached: bool = arm.z > 1. * rig._arm_length()
			if reached and not out[side]: stabs.append(side)
			if reached or arm.z < .7 * rig._arm_length(): out[side] = reached
	_check(stabs == ["L", "L", "R", "R"], "quad thrust: stabs %s" % [stabs])
	rig.stop()
	rig.play_clip(rig.Daggers.SPIN)
	var turned := 0.
	var last := 0.
	for time in range(0, 961, 5):
		var pose: Dictionary = rig._clip_pose(time * .001)
		var facing: Vector3 = pose.hips.basis.z
		var angle := atan2(facing.x, facing.z)
		if time > 0: turned += angle_difference(last, angle)
		last = angle
		if time < 270 or time > 480: continue
		for side: String in ["R", "L"]:
			_check((pose["fore_" + side] as Vector3).dot(pose.chest.basis.x * rig._s(side)) > .9, "spin: arm not spread at %d ms" % time)
	_check(absf(turned - 2. * TAU) < .02, "spin: turns %.2f times" % (turned / TAU))
	rig.stop()


## The guard keeps the crouch and the feet of the stance, and the blades crossed.
func _check_guard() -> void:
	for i in 60: rig.animate(STEP, 0., 0)
	var stood: Dictionary = rig.output
	rig.play("guard_clip")
	for i in 30:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
		_check(rig.output.hips.origin.y < stood.hips.origin.y + .006, "guard: rises out of the crouch")
		for side: String in ["R", "L"]:
			_check(rig.output["foot_" + side].distance_to(stood["foot_" + side]) < .002, "guard: foot slides")
	var blades := _weapons()
	var ends := Geometry3D.get_closest_points_between_segments(blades[0][0].origin, blades[0][1], blades[1][0].origin, blades[1][1])
	_check(ends[0].distance_to(ends[1]) < .03, "guard: blades not crossed %.3f" % ends[0].distance_to(ends[1]))
	rig.stop()
