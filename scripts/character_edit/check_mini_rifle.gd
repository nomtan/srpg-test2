extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_rifle.gd [-- 0 to 4]
## The rifle from every stance and facing at the slider limits (or on one of the five bodies only, to run them side by
## side): both palms on it and its point off the ground, the butt on the ground when it stands there, the shots level and
## straight ahead, the stab with the point, the skill poses without a blow, the eye shut only to aim, no jump of the hand, and the rifle on the back.
const LIMITS := [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	rig = editor.combat
	rig.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var bodies: Array = LIMITS
	if not OS.get_cmdline_user_args().is_empty(): bodies = [LIMITS[int(OS.get_cmdline_user_args()[0])]]
	var fields: Array = Motion.attacks("rifle", true).map(func(entry: Array) -> String: return entry[1])
	_check(fields == ["slash_clip", "overhead_clip", "skill_clip", "thrust_clip", "cast_1_clip", "cast_2_clip"], "rifle: attacks %s" % [fields])
	for limits: Vector3 in bodies:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		_pick("rifle_port")
		_check(editor.Stances.of("rifle") == ["rifle_port", "rifle_shoulder", "rifle_planted"], "rifle: stances")
		for stance: String in [""] + editor.Stances.of("rifle"):
			for facing: String in editor.Stances.FACINGS:
				rig.stance = stance
				rig.facing = facing
				var at := "rifle '%s' %s %s" % [stance, facing, limits]
				for i in 60: _step(0, at)
				if stance == "rifle_planted": _check(absf((rig.hands.R.transform * Vector3(0, -rig.Rifle.FOOT, 0)).y) < .001, at + ": butt off the ground")
				for field: String in fields: _check_attack(field, at + " " + field)
				for pace: int in [1, 2, 0]:
					for i in 40: _step(pace, at + " walk")
		editor.sheathe_button.set_pressed_no_signal(true)
		editor._change("weapon", editor.weapon_index)
		for i in 10: rig.animate(STEP, 0., 0)
		var low: float = (rig.hands.R.transform * Vector3(.06, -rig.Rifle.FOOT, 0)).y
		_check(low > 0., "rifle put away %s: butt in the ground %.3f" % [limits, low])
		_check(rig.gear.clip_for("slash_clip") == "", "rifle put away: can still shoot")
		editor.sheathe_button.set_pressed_no_signal(false)
		editor._change("weapon", editor.weapon_index)
	_check(rig.gear.is_ranged() and rig.gear.is_ranged(rig.Rifle.SHOT) and not rig.gear.is_ranged(rig.Rifle.THRUST), "rifle: range")
	# An eye the recipe keeps shut stays so.
	editor._change("closed_eye", 1)
	rig.play("slash_clip")
	for i in 18: _step(0, "one eye")
	_check(editor.materials[0].get_shader_parameter("closed_eye") == 1, "rifle: the shut eye opens to aim")
	if not failed: print("Mini rifle: every attack from every stance and facing passed on %d bodies." % bodies.size())
	quit(1 if failed else 0)


func _step(pace: int, at: String, seconds := STEP) -> void:
	if rig.player.is_playing(): rig.player.advance(seconds)
	rig.animate(seconds, 0., pace)
	var gun: Transform3D = rig.hands.R.transform
	var tip: float = (gun * Vector3(0, rig.tip(), 0)).y
	_check(tip > -.001, "%s: point in the ground %.3f" % [at, tip])
	var spots := {"R": rig.output.at_R, "L": rig.output.at_L}
	for side: String in spots:
		if side == "L" and rig.output.get("free_L", 0.) > 0.: continue
		var gap: float = (gun * (spots[side] as Vector3)).distance_to(rig._arm_joints(rig.output, side)[2])
		_check(gap < .014, "%s: %s hand off the rifle %.3f" % [at, side, gap])


func _check_attack(field: String, at: String) -> void:
	rig.play(field)
	_check(rig.player.is_playing(), at + ": does not start")
	var clip: String = rig.action
	var shots: Array = rig.Rifle.FLASHES.get(clip, []).map(func(shot: Array) -> float: return shot[0])
	var casts: bool = rig.Rifle.CASTS.has(clip)
	_check(is_equal_approx(rig.gear.impact_time(clip), -1. if casts else shots[-1] if shots else rig.Rifle.THRUST_TIME), at + ": hits away from the last shot")
	var before: Vector3 = editor.turner.transform * rig._arm_joints(rig.output, "R")[2]
	var state := ""
	for i in 260:
		var next: float = rig.player.current_animation_position + STEP if rig.player.is_playing() else INF
		for shot: float in [] if casts else shots if shots else [rig.Rifle.THRUST_TIME]:
			if next < shot or next - STEP >= shot: continue
			# The very moment, then the rest of the step.
			_step(0, at, shot - next + STEP)
			var gun: Transform3D = editor.turner.transform * rig.hands.R.transform
			_check(gun.basis.y.normalized().angle_to(Vector3.BACK) < deg_to_rad(5.), "%s: points %.0f degrees off" % [at, rad_to_deg(gun.basis.y.angle_to(Vector3.BACK))])
			_check(gun.basis.x.normalized().y < -.98, at + ": the rifle is tilted")
			_check((editor.materials[0].get_shader_parameter("closed_eye") == 2) == not shots.is_empty(), at + ": the eye")
		_step(0, at)
		var now: Vector3 = editor.turner.transform * rig._arm_joints(rig.output, "R")[2]
		if state != rig.state: _check(now.distance_to(before) < .06, "%s: the hand jumps %.3f" % [at, now.distance_to(before)])
		before = now
		state = rig.state
		if state == "idle" and rig.blend_time > .5: break
	_check(rig.state == "idle" and editor.materials[0].get_shader_parameter("closed_eye") == 0, at + ": does not come back")
