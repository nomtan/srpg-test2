extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_sword.gd
## The one-handed sword's attacks and guard (mini_sword.gd); its stances are in check_mini_stances.gd.


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	if "kingdom" in OS.get_cmdline_user_args(): editor._change("weapon_look", 1.)
	if "orc" in OS.get_cmdline_user_args(): editor._change("weapon_look", 2.)
	editor.set_process(false)
	rig = editor.combat
	_check_sword()
	if not failed: print("Mini sword: attacks from every stance at the slider limits and the guard passed.")
	quit(1 if failed else 0)


## The one-handed sword at the slider limits: every attack from every stance keeps the blade out of the ground, leaves the
## stance and comes back to it without a jump, and the guard keeps the feet where they stand.
func _check_sword() -> void:
	for weapon: String in ["sword_only", "sword_shield"]:
		for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
			editor._change("arms", limits.x)
			editor._change("legs", limits.y)
			editor._change("build", limits.z)
			for id: String in [""] + editor.Stances.of(weapon):
				_pick(id if id != "" else editor.Stances.of(weapon)[0])
				rig.stance = id
				for i in 60: rig.animate(STEP, 0., 0)
				var planted: bool = rig._stance().get("planted", false)
				for entry: Array in Motion.attacks(weapon, true):
					var at := "%s '%s' %s %s" % [weapon, id, entry[0], limits]
					rig.play(entry[1])
					var length: float = rig.player.current_animation_length
					var low := INF
					var shield := INF
					var before: Vector3 = rig.hands.R.position
					for i in 60:
						if rig.player.is_playing(): rig.player.advance(STEP)
						rig.animate(STEP, 0., 0)
						if i == 0: _check(rig.hands.R.position.distance_to(before) < .1, at + ": the hand jumps")
						# The planted point is drawn out of the ground first and put back at the end.
						if weapon == "sword_shield": shield = minf(shield, (rig.hands.L.transform * Vector3(0, -rig.shield_foot(), 0)).y)
						if not planted or i * STEP > .12 and i * STEP < length: low = minf(low, _weapons()[0][1].y)
					_check(low > 0., at + ": tip in the ground %.3f" % low)
					_check(shield > -.03, at + ": shield in the ground %.3f" % shield)
					_settle(id, entry[0], 40, 0)
					_check(rig.state == "idle", at + ": does not come back")
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
	_pick("sword_shield_shoulder")
	rig.stance = ""
	for i in 60: rig.animate(STEP, 0., 0)
	var stood: Dictionary = rig.output
	rig.play("guard_clip")
	for i in 30:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
		for side: String in ["R", "L"]:
			_check(rig.output["foot_" + side].distance_to(stood["foot_" + side]) < .002, "sword guard: foot slides")
	rig.stop()
