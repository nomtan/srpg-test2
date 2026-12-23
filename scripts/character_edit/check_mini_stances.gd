extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_stances.gd
## Every weapon stance (mini_weapon_stances.gd) at the slider limits: the weapon in the hand, its tip on or above the
## ground (the planted greatsword's in it, at full size), planted ones still while the body breathes; the planted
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
	editor.fields.weapon.select(editor.Reference.WARDROBE.weapon.keys().find(weapon))
	editor._change("weapon", editor.fields.weapon.selected)
	editor.stance_menu.select(editor.stance_menu.get_item_index(editor.Stances.ids().find(id)))
	editor.stance_menu.item_selected.emit(editor.stance_menu.selected)


## The weapons in hand as [grip frame, tip] per side.
func _weapons() -> Array:
	if rig.kind == "bow":
		var bow: Transform3D = rig.hands.L.transform
		return [[bow, bow * Vector3(0, rig.TIPS.bow, 0)], [bow, bow * Vector3(0, -rig.BOW_FOOT, 0)]]
	var frames := [rig.staff.transform] if rig.kind == "staff" else [rig.hands.R.transform]
	if rig.kind == "dual_daggers": frames.append(rig.hands.L.transform)
	return frames.map(func(frame: Transform3D) -> Array: return [frame, frame * Vector3(0, rig.TIPS[rig.kind], 0)])


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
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
					if id == "greatsword_planted":
						_check((weapon[1] as Vector3).y < -.05, at + ": tip not in the ground")
						_check((weapon[0] as Transform3D).basis.get_scale().is_equal_approx(Vector3.ONE), at + ": sword resized")
					else:
						_check((weapon[1] as Vector3).y > -.001, at + ": tip in the ground")
				if rig.kind == "sword_shield":
					_check((rig.hands.L.transform * Vector3(0, -rig.SHIELD_FOOT, 0)).y > -.001, at + ": shield in the ground")
				if rig.kind == "bow":
					_check(rig.quiver.visible and (rig.quiver.transform * Vector3(0, -.31, 0)).y > .02, at + ": quiver missing or in the ground")
				if rig.kind == "katana":
					_check(rig.blade_out, at + ": blade not drawn")
					var low: Vector3 = rig.hands.R.transform * Vector3(0, -rig.Gear.GS_HAND_SPACING, 0)
					_check(rig.hands.L.position.distance_to(low) < .006, at + ": left hand off the handle %.3f" % rig.hands.L.position.distance_to(low))
				if editor.Stances.STANCES[id].hands.R.has("quiver"):
					_check(rig.hands.R.position.distance_to(rig.quiver.position) < .09, at + ": hand off the quiver")
				if rig.kind == "staff":
					var local: Vector3 = rig.staff.transform.affine_inverse() * rig.hands.R.position
					_check(Vector2(local.x, local.z).length() < .001 and local.y > -.45 and local.y < .28, at + ": staff out of the hand")
				if planted:
					var foot: Vector3 = _weapons()[0][1] if rig.kind != "staff" else rig.staff.transform * Vector3(0, -rig.STAFF_FOOT, 0)
					if rig.kind == "staff": _check(absf(foot.y) < .001, at + ": planted weapon off the ground")
					feet.append(foot)
			if planted: _check(feet.all(func(foot: Vector3) -> bool: return foot.distance_to(feet[0]) < .001), id + ": planted weapon slides")
	for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
	_pick("greatsword_planted")
	for i in 60: rig.animate(STEP, 0., 0)
	var wrist: Vector4 = editor.materials[0].get_shader_parameter("sword_wrist")
	_check(2. * acos(clampf(absf(wrist.w), 0., 1.)) < deg_to_rad(45.), "greatsword_planted: the wrist is wrung")
	_check(rig.buried != null and rig.blade_mesh.material_override == rig.buried, "greatsword_planted: the point shows below the ground")
	_check_knees()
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
		if rig.kind == "bow":
			editor._select_stance(0)
			_check(not rig.quiver.visible, id + ": quiver stays without the stance")
	# The recipe keeps the stance by id, and an old recipe opens without one.
	_pick("staff_point")
	var path := Store.path_for("mini", "構え確認_%d" % Time.get_ticks_usec())
	_check(Store.save(path, "構え確認", "mini", editor.recipe()) == OK, "Not saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.recipe.settings.stance == "staff_point", "Stance not saved by id")
	_pick("sword_point")
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.kind == "staff" and rig.stance == "staff_point" and editor.stance_menu.text == editor.Stances.STANCES.staff_point.label, "Stance not read back")
	var actor := Actor.spawn(editor, path)
	_check(actor.model.combat.stance == "staff_point", "Stance missing on the map")
	raw.recipe.settings.erase("stance")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.kind == "staff" and rig.stance == "", "Old recipe not read")
	DirAccess.remove_absolute(path)
	if not failed: print("Mini stances: %d stances at the slider limits, attacks, walk and recipe passed." % editor.Stances.STANCES.size())
	quit(1 if failed else 0)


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
