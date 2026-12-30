extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_katana.gd
## The katana's attacks and guard (mini_katana.gd) from every stance at the slider limits, the half crouches, the whirl
## into the scabbard and the hands on the handle; the stances are in check_mini_stances.gd.
## -- kingdom checks the kingdom's katana (mini_arsenal.gd). -- 0 to -- 4 checks the attacks on one of the five bodies only, to run them side by side.


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	rig = editor.combat
	var bodies := [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]
	var picked := Array(OS.get_cmdline_user_args())
	if "kingdom" in picked: editor._change("weapon_look", 1.)
	picked.erase("kingdom")
	if not picked.is_empty(): bodies = [bodies[int(picked[0])]]
	for limits: Vector3 in bodies:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in [""] + editor.Stances.of("katana"):
			_pick(id if id != "" else "katana_chudan")
			rig.stance = id
			_check_wrists("'%s' %s" % [id, limits])
			for entry: Array in Motion.attacks("katana", true): _check_attack(id, entry, "'%s' %s %s" % [id, entry[0], limits])
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
	_check_crouch()
	_check_iai()
	_check_casts()
	if not failed: print("Mini katana: wrists, attacks from every stance at the slider limits, the crouches, the whirl and the draw-cut passed.")
	quit(1 if failed else 0)


## Standing, neither wrist is wrung nor turns over with the breath.
func _check_wrists(at: String) -> void:
	for i in 60: rig.animate(STEP, 0., 0)
	for side: String in ["R", "L"]:
		var key := "rig_fore_" + side.to_lower()
		var before: Basis = editor.materials[0].get_shader_parameter(key)
		for i in 210:
			rig.animate(STEP, 0., 0)
			var now: Basis = editor.materials[0].get_shader_parameter(key)
			_check(before.get_rotation_quaternion().angle_to(now.get_rotation_quaternion()) < .03, at + ": forearm turns over")
			var wrist: Vector4 = editor.materials[0].get_shader_parameter("sword_wrist" if side == "R" else "left_wrist")
			_check(2. * acos(clampf(absf(wrist.w), 0., 1.)) < deg_to_rad(51.), at + ": wrist wrung")
			before = now


func _check_attack(id: String, entry: Array, at: String) -> void:
	for i in 40: rig.animate(STEP, 0., 0)
	rig.play(entry[1])
	_check(not rig.action.is_empty(), at + ": does not start")
	var low := INF
	var off := 0.
	for i in 110:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
		if rig.blade_out: low = minf(low, _weapons()[0][1].y)
		if rig.state != "attack" or not rig.player.is_playing() or rig.blend_time < rig.blend_length: continue
		var both: float = rig._key_weight(rig.player.current_animation_position, func(key: Dictionary) -> float: return 0. if key.get("one_hand", false) else 1.)
		if both < 1.: continue
		var blade: Vector3 = rig.output.grip_R.y
		off = maxf(off, rig._arm_joints(rig.output, "L")[2].distance_to(rig._arm_joints(rig.output, "R")[2] - blade * rig.Gear.GS_HAND_SPACING))
	_check(low > 0., at + ": tip in the ground %.3f" % low)
	_check(off < .03, at + ": left hand off the handle %.3f" % off)
	rig.stop()
	_settle(id, entry[0], 60, 0)
	_check(rig.state == "idle", at + ": does not come back")


## The loadout's own stance and the guard are half crouches.
func _check_crouch() -> void:
	rig.stance = ""
	for i in 60: rig.animate(STEP, 0., 0)
	_check(rig.output.hips.origin.y < -.06 and not rig.blade_out, "standard: not a sheathed crouch")
	rig.play("guard_clip")
	for i in 30:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
	_check(rig.output.hips.origin.y < -.06 and rig.blade_out, "guard: not a crouch behind the blade")
	rig.stop()


## The skill poses strike nothing, burst while the blade is out and leave the left hand open.
func _check_casts() -> void:
	for id: String in ["", "katana_chudan", "katana_shoulder"]:
		for field: String in ["cast_1_clip", "cast_2_clip"]:
			rig.stance = id
			for i in 60: rig.animate(STEP, 0., 0)
			rig.play(field)
			var at := "'%s' %s" % [id, field]
			var burst: float = rig.Katana.CASTS.get(rig.action, INF)
			_check(rig.gear.is_attack_clip(rig.action) and rig.gear.impact_time(rig.action) < 0., at + ": strikes or is no attack")
			while rig.player.is_playing() and rig.player.current_animation_position < burst:
				rig.player.advance(STEP)
				rig.animate(STEP, 0., 0)
			_check(rig.player.is_playing() and rig.blade_out and not editor.materials[0].get_shader_parameter("grip_left"), at + ": no burst with the blade out and the left hand open")
			rig.stop()


## The draw-cut whirls the blade home once: after the cut when it was sheathed, before the charge when it was out.
func _check_iai() -> void:
	for id: String in ["", "katana_chudan"]:
		rig.stance = id
		for i in 60: rig.animate(STEP, 0., 0)
		rig.play("slash_clip")
		var hit: float = rig.gear.impact_time(rig.action)
		_check(rig.gear.is_attack_clip(rig.action) and hit > 0., "draw-cut '%s': no attack to the field" % id)
		var turned := 0.
		var last := 0.
		var whirled := INF
		var time := 0.
		while time < rig.player.get_animation(rig.action).length:
			var now: float = rig._clip_pose(time).whirl
			turned += angle_difference(last, now)
			if now != 0. and whirled == INF: whirled = time
			last = now
			time += .002
		_check(absf(absf(turned) - TAU * rig.Katana.WHIRL_TURNS) < .01, "draw-cut '%s': whirls %.2f times" % [id, turned / TAU])
		_check((whirled > hit) == (id == ""), "draw-cut '%s': whirls at the wrong time" % id)
		rig.stop()
		for i in 60: rig.animate(STEP, 0., 0)
