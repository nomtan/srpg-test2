extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_stances.gd
## Every weapon stance (mini_weapon_stances.gd) at the slider limits: the weapon in the hand, its tip on or above the
## ground (the planted swords' in it, at full size), planted ones still while the body breathes; the planted
## greatsword's wrist and armour 0005's knees. Then the way to the attacks, the walk and back, and the recipe.

const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Motion := preload("res://scripts/character_edit/character_motion.gd")
const STEP := 1. / 60.

var failed := false
var editor: Node3D
var rig: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true


func _pick(id: String) -> void:
	var weapon: String = editor.Stances.STANCES[id].weapon
	editor.fields.weapon.select(editor.Reference.MINI_WEAPONS.keys().find(weapon))
	editor._change("weapon", editor.fields.weapon.selected)
	editor.stance_menu.select(editor.stance_menu.get_item_index(editor.Stances.ids().find(id)))
	editor.stance_menu.item_selected.emit(editor.stance_menu.selected)


## The weapons in hand as [grip frame, tip] per side.
func _weapons() -> Array:
	if rig.kind == "bow":
		var bow: Transform3D = rig.hands.L.transform
		return [[bow, bow * Vector3(0, rig.tip(), 0)], [bow, bow * Vector3(0, -rig.BOW_FOOT, 0)]]
	var frames := [rig.staff.transform] if rig.kind == "staff" else [rig.hands.R.transform]
	if rig.kind == "dual_daggers": frames.append(rig.hands.L.transform)
	return frames.map(func(frame: Transform3D) -> Array: return [frame, frame * Vector3(0, rig.tip(), 0)])


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	if "kingdom" in OS.get_cmdline_user_args(): editor._change("weapon_look", 1.)
	if "orc" in OS.get_cmdline_user_args(): editor._change("weapon_look", 2.)
	editor.set_process(false)
	rig = editor.combat
	for id: String in editor.Stances.STANCES:
		var planted: bool = editor.Stances.STANCES[id].get("planted", false)
		for limits: Vector3 in [Vector3.ONE, Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8)]:
			editor._change("arms", limits.x)
			editor._change("legs", limits.y)
			editor._change("build", limits.z)
			_pick(id)
			var feet := []
			for frame in 240:
				rig.animate(STEP, 0., 0)
				if frame < 30: continue
				var at := "%s %s" % [id, limits]
				for weapon: Array in _weapons():
					if planted and not rig.kind in rig.STANDING:
						_check((weapon[1] as Vector3).y < -.05, at + ": tip not in the ground")
						_check((weapon[0] as Transform3D).basis.get_scale().is_equal_approx(Vector3.ONE), at + ": sword resized")
					else:
						_check((weapon[1] as Vector3).y > -.001, at + ": tip in the ground")
				if rig.kind == "sword_shield":
					_check((rig.hands.L.transform * Vector3(0, -rig.shield_foot(), 0)).y > -.001, at + ": shield in the ground")
				if rig.kind == "katana":
					_check(rig.blade_out, at + ": blade not drawn")
					var low: Vector3 = rig.hands.R.transform * Vector3(0, -rig.Gear.GS_HAND_SPACING, 0)
					if editor.Stances.STANCES[id].hands.L.has("handle"): _check(rig.hands.L.position.distance_to(low) < .006, at + ": left hand off the handle %.3f" % rig.hands.L.position.distance_to(low))
				var left: Dictionary = editor.Stances.STANCES[id].hands.L
				if rig.kind in rig.TWO_HANDED and (left.has("handle") or left.has("shaft")):
					var along: float = left.get("shaft", -left.get("apart", rig.Gear.GS_HAND_SPACING)) - rig.output.get("slide_R", 0.)
					var on: Vector3 = rig.hands.R.transform * Vector3(0, along, 0)
					_check(rig.hands.L.position.distance_to(on) < .006, at + ": left hand off the handle %.3f" % rig.hands.L.position.distance_to(on))
					_check(editor.materials[0].get_shader_parameter("grip_left"), at + ": left hand open")
					# The axe's bit and the broad blade reach below the tip.
					_check((_weapons()[0][1] as Vector3).y > editor.Stances.STANCES[id].hands.R.get("clear", rig.GROUND_GAP) - .02, at + ": edge in the ground")
				if rig.kind == "staff":
					var local: Vector3 = rig.staff.transform.affine_inverse() * rig.hands.R.position
					_check(Vector2(local.x, local.z).length() < .001 and local.y > -.45 and local.y < .28, at + ": staff out of the hand")
				if planted:
					var foot: Vector3 = _weapons()[0][1]
					if rig.kind == "staff": foot = rig.staff.transform * Vector3(0, -rig.staff_foot(), 0)
					if rig.kind == "spear": foot = rig.hands.R.transform * Vector3(0, -rig.Spear.Prop.FOOT, 0)
					if rig.kind == "rifle": foot = rig.hands.R.transform * Vector3(0, -rig.Rifle.FOOT, 0)
					if rig.kind == "greataxe": foot = rig.hands.R.transform * Vector3(0, -rig.Axe.FOOT, 0)
					if rig.kind in rig.STANDING: _check(absf(foot.y) < .001, at + ": planted weapon off the ground")
					feet.append(foot)
			if planted: _check(feet.all(func(foot: Vector3) -> bool: return foot.distance_to(feet[0]) < .001), id + ": planted weapon slides")
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
	_pick("greatsword_planted")
	for i in 60: rig.animate(STEP, 0., 0)
	var wrist: Vector4 = editor.materials[0].get_shader_parameter("sword_wrist")
	_check(2. * acos(clampf(absf(wrist.w), 0., 1.)) < deg_to_rad(45.), "greatsword_planted: the wrist is wrung")
	_check(rig.buried != null and rig.blade_mesh.material_override == rig.buried, "greatsword_planted: the point shows below the ground")
	_check_knees()
	_check_standard()
	# Into every attack and the walk, and back: no jump of the weapon hand when the stance comes or goes.
	for id: String in editor.Stances.STANCES:
		_pick(id)
		for i in 60: rig.animate(STEP, 0., 0)
		var size: float = rig.hands.L.scale.x
		for entry: Array in Motion.attacks(rig.kind, true):
			rig.play(entry[1])
			_check(not rig.action.is_empty(), "%s: %s does not start" % [id, entry[0]])
			_settle(id, entry[0], 400, 0)
		_settle(id, "walk", 60, 1)
		_settle(id, "stand", 60, 0)
		if id == "greatsword_shoulder": _check(rig.blade_mesh.material_override == null, id + ": blade still cut off")
		_check(rig.state == "idle" and is_equal_approx(rig.hands.L.scale.x, size) and (rig.kind == "bow" or is_equal_approx(size, 1.)), id + ": does not come back")
	# The recipe keeps the stance by id, and an old recipe opens without one.
	_pick("staff_shoulder")
	var path := Store.path_for("mini", "構え確認_%d" % Time.get_ticks_usec())
	_check(Store.save(path, "構え確認", "mini", editor.recipe()) == OK, "Not saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.recipe.settings.stance == "staff_shoulder", "Stance not saved by id")
	_pick("sword_shoulder")
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.kind == "staff" and rig.stance == "staff_shoulder" and editor.stance_menu.text == editor.Stances.STANCES.staff_shoulder.label, "Stance not read back")
	var actor := Actor.spawn(editor, path)
	_check(actor.model.combat.stance == "staff_shoulder", "Stance missing on the map")
	# The one-handed sword's crouch became its own stance: a recipe naming it still opens.
	raw.recipe.settings.stance = "sword_point"
	var renamed := FileAccess.open(path, FileAccess.WRITE)
	renamed.store_string(JSON.stringify(raw))
	renamed.close()
	_check(Store.read(path).get("recipe", {}).get("settings", {}).get("stance", -1) == 0, "Recipe with a retired stance not read")
	# So did the staff held out at the foe.
	raw.recipe.settings.stance = "staff_point"
	renamed = FileAccess.open(path, FileAccess.WRITE)
	renamed.store_string(JSON.stringify(raw))
	renamed.close()
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.kind == "staff" and rig.stance == "" and rig._stance() == editor.Stances.STANDARD.staff, "staff_point is not the staff's own stance")
	raw.recipe.settings.erase("stance")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.kind == "staff" and rig.stance == "", "Old recipe not read")
	DirAccess.remove_absolute(path)
	if not failed: print("Mini stances: %d stances at the slider limits, attacks, walk and recipe passed." % editor.Stances.STANCES.size())
	quit(1 if failed else 0)


## The greatsword's own stance (標準): greatsword_shoulder's right hand on a crouched body. Its attacks keep the blade out
## of the ground and leave from the stance and come back to it without a jump.
func _check_standard() -> void:
	for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		var hands := []
		for index: int in [editor.Stances.ids().find("greatsword_shoulder"), 0]:
			_pick("greatsword_shoulder")
			editor._change("stance", index)
			for i in 60: rig.animate(STEP, 0., 0)
			# At the same point of their breaths, which differ in length.
			rig.idle_time = 0.
			rig.animate(0., 0., 0)
			hands.append([rig.hands.R.position - rig._shoulder(rig.output, "R"), rig.hands.R.basis, rig.output.hips.origin.y])
			_check(_weapons()[0][1].y > 0., "standard %s: tip in the ground" % limits)
		_check(hands[0][0].distance_to(hands[1][0]) < .001 and hands[0][1].is_equal_approx(hands[1][1]), "standard %s: not the shoulder stance's right hand" % limits)
		_check(hands[1][2] < hands[0][2] - .04 * limits.y, "standard %s: not crouched" % limits)
	# The guard keeps the crouch and the feet where they stand.
	for i in 60: rig.animate(STEP, 0., 0)
	var stood: Dictionary = rig.output
	rig.play("guard_clip")
	for i in 30:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., 0)
		_check(rig.output.hips.origin.y < stood.hips.origin.y + .006, "standard guard: rises out of the crouch")
		for side: String in ["R", "L"]:
			_check(rig.output["foot_" + side].distance_to(stood["foot_" + side]) < .002, "standard guard: foot slides")
	rig.stop()
	_check_thrusts()
	_check_plant()
	for entry: Array in Motion.attacks("greatsword", true):
		rig.play(entry[1])
		var low := INF
		for i in 90:
			if rig.player.is_playing(): rig.player.advance(STEP)
			rig.animate(STEP, 0., 0)
			low = minf(low, _weapons()[0][1].y)
		if entry[1] != "cast_3_clip": _check(low > 0., "standard %s: tip in the ground %.3f" % [entry[0], low])
		_settle("standard", entry[0], 120, 0)
		rig.play(entry[1])
		_settle("standard", entry[0], 200, 0)
		_check(rig.state == "idle", "standard %s: does not come back" % entry[0])
		# Out of the stance スキル発動３ ends in.
		rig.stance = rig.stance
		for i in 60: rig.animate(STEP, 0., 0)


## 三段突き: the levelled tip darts out three times, both hands on the handle, and connects as the last stab lands.
func _check_thrusts() -> void:
	rig.play("thrust_clip")
	var tips := []
	while rig.player.is_playing():
		rig.player.advance(STEP / 4.)
		rig.animate(STEP / 4., 0., 0)
		var at: float = rig.player.current_animation_position
		if at < .13 or at > .54 or not rig.player.is_playing(): continue
		var sword: Transform3D = rig.hands.R.transform
		tips.append([at, _weapons()[0][1].z])
		_check(sword.basis.y.normalized().z > .95, "三段突き: the blade is not level at %.2f" % at)
		var gap: float = rig.hands.L.position.distance_to(sword * Vector3(0, -rig.Gear.GS_HAND_SPACING, 0))
		_check(gap < .012, "三段突き: left hand off the handle %.3f at %.2f" % [gap, at])
	var stabs := 0
	var back: float = tips[0][1]
	var out := false
	var last := 0.
	for tip: Array in tips:
		if out and tip[1] < back - .2:
			out = false
			back = tip[1]
		elif not out and tip[1] > back + .2:
			out = true
			stabs += 1
			last = tip[0]
			back = tip[1]
		back = maxf(back, tip[1]) if out else minf(back, tip[1])
	_check(stabs == 3, "三段突き: %d stabs" % stabs)
	_check(absf(rig.gear.impact_time(rig.gear.clip_for("thrust_clip")) - last) < .04, "三段突き: connects away from the last stab at %.2f" % last)


## スキル発動３: twirled three times clear of head and ground, driven into the ground once, then the planted stance until
## the body walks, attacks or takes another stance.
func _check_plant() -> void:
	var clip: String = rig.gear.clip_for("cast_3_clip")
	var lands: float = rig.Heavy.CASTS[clip]
	for limits: Vector3 in [Vector3.ONE, Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(.8, .8, .8), Vector3(1.5, 1.5, .8)]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		for id: String in ["", "greatsword_shoulder"]:
			rig.stance = id
			for i in 60: rig.animate(STEP, 0., 0)
			rig.play("cast_3_clip")
			var turned := 0.
			var before := 0.
			var palm := Vector3.INF
			while rig.player.is_playing():
				rig.player.advance(STEP / 2.)
				rig.animate(STEP / 2., 0., 0)
				var time: float = rig.player.current_animation_position
				var whirl: float = rig.output.get("whirl", 0.)
				turned += absf(angle_difference(before, whirl))
				before = whirl
				if time < lands - .15: _check(_weapons()[0][1].y > 0., "スキル発動３ %s: tip in the ground %.3f at %.2f" % [limits, _weapons()[0][1].y, time])
				elif time > lands + .08:
					if palm == Vector3.INF: palm = rig.hands.R.position
					_check(rig.hands.R.position.distance_to(palm) < .012, "スキル発動３ %s: the planted sword moves at %.2f" % [limits, time])
			_check(absf(turned - 3. * TAU) < .1, "スキル発動３: %.2f turns" % (turned / TAU))
			for i in 60: rig.animate(STEP, 0., 0)
			_check(rig.state == "idle" and rig.settled == "greatsword_planted", "スキル発動３: does not stay planted")
			var stood: Vector3 = rig.hands.R.position
			_check(stood.distance_to(palm) < .012, "スキル発動３ %s: the hand moves into the stance" % limits)
			rig.animate(STEP, 0., 1)
			_check(rig.settled == "", "スキル発動３: walks in the planted stance")
			rig.stance = "greatsword_planted"
			for i in 60: rig.animate(STEP, 0., 0)
			_check(rig.hands.R.position.distance_to(stood) < .002, "スキル発動３ %s: not the planted stance's hand" % limits)
			rig.play("cast_3_clip")
			_settle(id, "スキル発動３", 200, 0)
			rig.play("slash_clip")
			_check(rig.settled == "", "スキル発動３: attacks from the planted stance")
			rig.stop()
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
	rig.stance = ""
	for i in 60: rig.animate(STEP, 0., 0)


## Armour 0005: the knee plates bend with the legs, none of their vertices with the skirt.
func _check_knees() -> void:
	var arrays: Array = editor.dark_armor[0].mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var marks: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var found := 0
	for i in points.size():
		var p := points[i]
		if absf(p.x) < .09 or absf(p.x) > .11 or p.y < .15 or p.y > .27 or p.z < .06: continue
		found += 1
		_check(marks[i].is_equal_approx(Color.WHITE), "Armour 0005: knee plate marked as skirt at %s" % p)
	_check(found > 0, "Armour 0005: no knee plates found")


func _settle(id: String, what: String, frames: int, pace: int) -> void:
	var side := "L" if rig.kind == "bow" else "R"
	var before: Vector3 = rig.hands[side].position
	var state: String = rig.state
	var out: bool = rig.blade_out
	var gap_before := INF
	for i in frames:
		if rig.player.is_playing(): rig.player.advance(STEP)
		rig.animate(STEP, 0., pace)
		var now: Vector3 = rig.hands[side].position
		if state != rig.state: _check(now.distance_to(before) < .06, "%s %s: the hand jumps %.3f" % [id, what, now.distance_to(before)])
		before = now
		state = rig.state
		if rig.kind != "katana": continue
		# On the hilt in the frame of the change or the one before.
		var gap: float = rig.hands.R.position.distance_to(rig.sheath.position)
		if out != rig.blade_out:
			_check(minf(gap, gap_before) < .03, "%s %s: the blade changes places %.3f from the scabbard" % [id, what, gap])
		out = rig.blade_out
		gap_before = gap
