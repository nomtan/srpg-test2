extends "res://scripts/character_edit/check_mini_stances.gd"
## godot --headless --path . --script scripts/character_edit/check_mini_spear_fists.gd
## The spear and the bare fists from every stance and facing at the slider limits: the spear in both hands and out of the
## ground, no jump on the way into an attack and back; the stabs and blows counted, the leap out of sight and back.
const LIMITS := [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	rig = editor.combat
	rig.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for limits: Vector3 in LIMITS:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in ["spear_low", "fists_karate"]:
			_pick(id)
			for stance: String in [""] + editor.Stances.of(rig.kind):
				rig.stance = stance
				for facing: String in editor.Stances.FACINGS:
					rig.facing = facing
					for i in 40: _step(0)
					for entry: Array in Motion.attacks(rig.kind, true): _check_attack(entry, "%s '%s' %s %s %s" % [rig.kind, stance, facing, entry[0], limits])
					_check_walk("%s '%s' %s %s" % [rig.kind, stance, facing, limits])
	_pick("spear_low")
	rig.stance = ""
	rig.facing = "front"
	_check_stabs("slash_clip", 1)
	_check_stabs("overhead_clip", 3)
	_check_stabs("skill_clip", 6)
	_check_leap()
	_pick("fists_karate")
	_check_blows("slash_clip", ["L", "R"], [])
	_check_blows("overhead_clip", ["L", "R", "R"], [2])
	_check_blows("skill_clip", ["L", "R", "R", "L", "L", "R"], [2, 4, 5])
	_check(not editor.sheathe_button.visible, "fists: can be put away")
	if not failed: print("Mini spear and fists: every attack from every stance and facing at the slider limits passed.")
	quit(1 if failed else 0)


func _step(pace: int, seconds := STEP) -> void:
	if rig.player.is_playing(): rig.player.advance(seconds)
	rig.animate(seconds, 0., pace)


func _check_spear(at: String) -> void:
	if rig.kind != "spear": return
	var spear: Transform3D = rig.hands.R.transform
	var up: float = editor.turner.position.y
	for end: float in [rig.TIPS.spear, -rig.Spear.Prop.FOOT]:
		var low: float = (spear * Vector3(0, end, 0)).y + up
		_check(low > -.012, "%s: %s in the ground %.3f" % [at, "point" if end > 0. else "foot", low])
	var palms := []
	for side: String in ["R", "L"]: palms.append(spear.affine_inverse() * (rig._arm_joints(rig.output, side)[2] as Vector3))
	_check(Vector2(palms[0].x, palms[0].z).length() < .002, at + ": out of the right hand")
	if rig.output.get("free_L", 0.) <= 0.: _check(Vector2(palms[1].x, palms[1].z).length() < .014, "%s: left hand off the shaft %.3f" % [at, Vector2(palms[1].x, palms[1].z).length()])


func _check_attack(entry: Array, at: String) -> void:
	var before: Vector3 = editor.turner.transform * rig._arm_joints(rig.output, "R")[2]
	rig.play(entry[1])
	_check(rig.player.is_playing(), at + ": does not start")
	_check((rig.gear.impact_time(rig.action) < 0.) == (entry[1].begins_with("cast_") or entry[1] == "guard_clip"), at + ": strikes or not")
	var state := ""
	for i in 260:
		_step(0)
		_check_spear("%s at %.2f" % [at, rig.player.current_animation_position if rig.player.is_playing() else -1.])
		var now: Vector3 = editor.turner.transform * rig._arm_joints(rig.output, "R")[2]
		if state != rig.state: _check(now.distance_to(before) < .06, "%s: the hand jumps %.3f" % [at, now.distance_to(before)])
		before = now
		state = rig.state
		if state == "idle" and rig.blend_time > .5: break
	_check(rig.state == "idle" and editor.turner.position == Vector3.ZERO, at + ": does not come back")


func _check_walk(at: String) -> void:
	for pace: int in [1, 2, 0]:
		for i in 40:
			_step(pace)
			_check_spear(at + " walk")


## The point darts out this many times and connects with the last.
func _check_stabs(field: String, wanted: int) -> void:
	for i in 60: _step(0)
	rig.play(field)
	var stabs := []
	var out := false
	var turn := INF
	while rig.player.is_playing():
		_step(0, STEP / 4.)
		if not rig.player.is_playing(): break
		var z: float = _weapons()[0][1].z
		turn = minf(turn, z) if not out else maxf(turn, z)
		if not out and z > turn + .12:
			out = true
			turn = z
		elif out and z < turn - .10:
			out = false
			turn = z
			stabs.append(rig.player.current_animation_position)
	_check(stabs.size() == wanted, "%s: %d stabs at %s" % [field, stabs.size(), stabs])


func _check_leap() -> void:
	for i in 60: _step(0)
	rig.play("jump_clip")
	var lands: float = rig.gear.impact_time(rig.gear.clip_for("jump_clip"))
	var hidden := 0
	var spans := 0
	var was := false
	while rig.player.is_playing():
		_step(0, STEP / 2.)
		var gone: bool = editor.turner.position.y > 100.
		hidden += int(gone)
		spans += int(gone and not was)
		was = gone
		if absf(rig.player.current_animation_position - lands) < .005:
			var tip: Vector3 = editor.turner.position + _weapons()[0][1]
			_check(tip.y < .05 and tip.y > 0., "leap: lands with the point at %s" % tip)
			_check(absf(tip.z - rig.Spear.AHEAD - rig.SpearFx.POINT) < .08, "leap: the shock is off the point at %s" % tip)
	_check(spans == 1 and hidden > 30, "leap: out of sight %d times, %d frames" % [spans, hidden])
	# Broken off, put away or swapped while it is up there, the body is back at once.
	for end: Callable in [func() -> void: rig.stop(), func() -> void: _pick("fists_karate")]:
		_pick("spear_low")
		for i in 60: _step(0)
		rig.play("jump_clip")
		for i in 36: _step(0)
		_check(editor.turner.position.y > 100., "leap: not up")
		end.call()
		for i in 40: _step(0)
		_check(editor.turner.position == Vector3.ZERO, "leap: broken off, stays at %s" % editor.turner.position)


## Each blow lands ahead of the body with its own limb, the kicks by number in kicks.
func _check_blows(field: String, sides: Array, kicks: Array) -> void:
	for i in 60: _step(0)
	rig.play(field)
	var times: Array = {"slash_clip": rig.Fists.PUNCH_HITS, "overhead_clip": rig.Fists.COMBO_HITS, "skill_clip": rig.Fists.RUSH_HITS}[field]
	_check(times.size() == sides.size(), field + ": number of blows")
	for index in times.size():
		_step(0, times[index] - rig.player.current_animation_position)
		var side: String = sides[index]
		var limb: Vector3 = editor.materials[0].get_shader_parameter("rig_ankle_" + side.to_lower()) if index in kicks else rig._arm_joints(rig.output, side)[2]
		if index in kicks:
			var hip: Vector3 = rig.output.hips * rig._hip_rest(side)
			var knee: Vector3 = rig._knee_local(side)
			var out: float = hip.distance_to(rig.output["foot_" + side]) / (knee.length() + knee.distance_to(rig._ankle_local(side)))
			_check(out > .97, "%s: the leg of blow %d only %.2f stretched" % [field, index + 1, out])
		_check(limb.z > .24 and limb.y > .28, "%s: blow %d falls short at %s" % [field, index + 1, limb])
	_check(is_equal_approx(rig.gear.impact_time(rig.action), times[-1]), field + ": connects away from the last blow")
	while rig.player.is_playing(): _step(0)
