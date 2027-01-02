extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_staff.gd
## The staff's spells and skill poses from every stance at the slider limits: the staff stays in the hand and out of the
## ground, leaves the stance and comes back to it without a jump, and the skill poses strike nothing.


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	if "kingdom" in OS.get_cmdline_user_args(): editor._change("weapon_look", 1.)
	if "orc" in OS.get_cmdline_user_args(): editor._change("weapon_look", 2.)
	editor.set_process(false)
	rig = editor.combat
	_check_staff()
	if not failed: print("Mini staff: spells and skill poses from every stance at the slider limits passed.")
	quit(1 if failed else 0)


func _check_staff() -> void:
	_check(Motion.attacks("staff", true).size() == 4, "staff: not two spells and two skill poses")
	for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in [""] + editor.Stances.of("staff"):
			_pick(id if id != "" else editor.Stances.of("staff")[0])
			rig.stance = id
			for i in 60: rig.animate(STEP, 0., 0)
			for entry: Array in Motion.attacks("staff", true):
				var at := "staff '%s' %s %s" % [id, entry[0], limits]
				rig.play(entry[1])
				_check((rig.gear.impact_time(rig.action) < 0.) == entry[1].begins_with("cast_"), at + ": strikes or not")
				var low := INF
				var foot := INF
				var jump := 0.
				var turn := 0.
				var before: Transform3D = rig.staff.transform
				for i in 150:
					if rig.player.is_playing(): rig.player.advance(STEP)
					rig.animate(STEP, 0., 0)
					var staff: Transform3D = rig.staff.transform
					var hand: Vector3 = staff.affine_inverse() * rig.hands.R.position
					_check(Vector2(hand.x, hand.z).length() < .001 and hand.y > -.45 and hand.y < .28, at + ": staff out of the hand")
					low = minf(low, (staff * Vector3(0, rig.tip(), 0)).y)
					foot = minf(foot, (staff * Vector3(0, -rig.staff_foot(), 0)).y)
					if i == 0 or rig.state == "idle":
						jump = maxf(jump, staff.origin.distance_to(before.origin))
						turn = maxf(turn, staff.basis.y.angle_to(before.basis.y))
					before = staff
				if limits == Vector3.ONE: print("%s: head %.3f, foot %.3f, jump %.3f, turn %.2f" % [at, low, foot, jump, turn])
				_check(low > 0., at + ": head in the ground %.3f" % low)
				# 月の波紋 swings its foot through the ground.
				if entry[1].begins_with("cast_"): _check(foot > -.01, at + ": foot in the ground %.3f" % foot)
				_check(jump < .1 and turn < .5, at + ": jumps %.3f, %.2f" % [jump, turn])
				_check(rig.state == "idle", at + ": does not come back")
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
