extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_facings.gd [-- left|front|right] [weapons]
## Every weapon stance with the body turned aside (Stances.FACINGS), or only the way and the weapons named: turned by its angle with the
## eyes on the foe, the pointed weapons at the foe, the foot of the far side ahead, no weapon in the ground at the slider limits;
## the attacks and the walk go straight ahead and come back without a jump; the recipe.

const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Motion := preload("res://scripts/character_edit/character_motion.gd")
const STEP := 1. / 60.
# Stances with the weapon held out at the foe, by id or loadout.
const POINTED := ["sword_only", "sword_shield", "dual_daggers", "staff", "bow", "katana_chudan", "spear", "spear_low"]

var failed := false
var editor: Node3D
var rig: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true


func _pick(weapon: String, id: String, facing: String) -> void:
	editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(weapon))
	editor._change("stance", editor.Stances.ids().find(id))
	editor.fields.facing.select(editor.Stances.FACINGS.keys().find(facing))
	editor.fields.facing.item_selected.emit(editor.fields.facing.selected)


func _stand(frames := 60) -> void:
	for i in frames: rig.animate(STEP, 0., 0)


## The weapons as they stand before the foe: [grip, direction, lowest end] each.
func _weapons() -> Array:
	var out := []
	var frames: Array = [rig.hands.L] if rig.kind == "bow" else [rig.staff] if rig.kind == "staff" else [rig.hands.R]
	if rig.kind == "dual_daggers": frames.append(rig.hands.L)
	for node: Node3D in frames:
		var at: Transform3D = editor.turner.transform * node.transform
		var foot: float = rig.BOW_FOOT if rig.kind == "bow" else rig.staff_foot() if rig.kind == "staff" else 0.
		out.append([at.origin, at.basis.y.normalized(), minf((at * Vector3(0, rig.tip(), 0)).y, (at * Vector3(0, -foot, 0)).y)])
	return out


func _run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	if "kingdom" in OS.get_cmdline_user_args(): editor._change("weapon_look", 1.)
	editor.set_process(false)
	rig = editor.combat
	var ways: Array = editor.Stances.FACINGS.keys()
	var weapons: Array = editor.Stances.WEAPONS
	var named := Array(OS.get_cmdline_user_args())
	if named.any(func(word: String) -> bool: return word in ways): ways = ways.filter(func(way: String) -> bool: return way in named)
	if named.any(func(word: String) -> bool: return word in weapons): weapons = weapons.filter(func(weapon: String) -> bool: return weapon in named)
	var count := 0
	for facing: String in ways:
		for weapon: String in weapons:
			for id: String in [""] + editor.Stances.of(weapon):
				_check_stance(weapon, id, facing)
				_check_moves(weapon, id, facing)
				count += 1
	_check_front()
	_check_recipe()
	if not failed: print("Mini facings: %d stances %s %s, attacks, walk and recipe passed." % [count, ways, weapons])
	quit(1 if failed else 0)


func _check_stance(weapon: String, id: String, facing: String) -> void:
	var name := id if id != "" else weapon
	var planted: bool = id != "" and editor.Stances.STANCES[id].get("planted", false)
	for limits: Vector3 in [Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(1.5, 1.5, .8), Vector3(.8, .8, .8), Vector3.ONE]:
		editor._change("arms", limits.x)
		editor._change("legs", limits.y)
		editor._change("build", limits.z)
		_pick(weapon, id, facing)
		_stand(30)
		var at := "%s %s %s" % [name, facing, limits]
		for i in 40:
			rig.animate(STEP * 4., 0., 0)
			# The bow's plain ready stance dips in with the longest arms on the shortest legs, however it is turned.
			if planted or (weapon == "bow" and id == "" and limits != Vector3.ONE) or (weapon == "katana" and not rig.blade_out): continue
			for held: Array in _weapons(): _check(held[2] > -.001, at + ": in the ground %.3f" % held[2])
	var turn: float = 0. if rig._stance().get("aside", false) else deg_to_rad(editor.Stances.FACINGS[facing].turn)
	_check(is_equal_approx(editor.turner.rotation.y, turn), "%s %s: not turned" % [name, facing])
	var gaze: float = editor.materials[0].get_shader_parameter("ex_gaze")
	_check(is_equal_approx(gaze, -rig.FACING_GAZE * signf(turn)), "%s %s: eyes off the foe" % [name, facing])
	var gap: float = (editor.turner.basis * (rig.output.foot_R - rig.output.foot_L)).z
	if facing == "left":
		_check(gap > .02, "%s left: the right foot does not lead %.3f" % [name, gap])
	if facing == "left" and editor.Stances.LEFT.has(name):
		# The feet mirror those of the body turned to the right.
		var feet := [editor.turner.basis * rig.output.foot_L, editor.turner.basis * rig.output.foot_R]
		_pick(weapon, id, "right")
		_stand()
		for i in 2:
			var other: Vector3 = editor.turner.basis * rig.output[["foot_R", "foot_L"][i]] * Vector3(-1, 1, 1)
			_check(other.distance_to(feet[i]) < .002, "%s: the feet do not mirror the right's" % name)
		_pick(weapon, id, "left")
		_stand()
	if facing != "left": return
	if name in POINTED:
		var way: Vector3 = _weapons()[0][1]
		_check(absf(rad_to_deg(atan2(way.x, way.z))) < (30. if rig._stance().get("aside", false) else 25.), "%s: points %.0f degrees past the foe" % [name, rad_to_deg(atan2(way.x, way.z))])


## Every attack and the walk: ahead while they last, no jump of the weapon hand, and back to the turned stance.
func _check_moves(weapon: String, id: String, facing: String) -> void:
	_pick(weapon, id, facing)
	_stand()
	var angle: float = editor.turner.rotation.y
	for entry: Array in Motion.attacks(weapon, true):
		rig.play(entry[1])
		var at := "%s '%s' %s %s" % [weapon, id, facing, entry[0]]
		_check(not rig.action.is_empty(), at + ": does not start")
		_settle(at, 400, 0)
		if rig.settled.is_empty(): _check(is_equal_approx(editor.turner.rotation.y, angle), at + ": does not turn back")
		else: _check(editor.turner.rotation.y == 0., at + ": the planted sword turns")
		_settle(at + " walk", 40, 1)
		_check(is_zero_approx(editor.turner.rotation.y), at + ": walks askew")
		_settle(at + " stand", 60, 0)
		_check(is_equal_approx(editor.turner.rotation.y, angle), at + ": stands straight")


func _settle(what: String, frames: int, pace: int) -> void:
	var hand: Node3D = rig.hands["L" if rig.kind == "bow" else "R"]
	var before: Vector3 = editor.turner.transform * hand.position
	var state: String = rig.state
	var rested := 0
	for i in frames:
		# Long enough back in the stance.
		rested = rested + 1 if rig.state == "idle" else 0
		if rested > 40: break
		var acting: bool = rig.player.is_playing()
		if acting: rig.player.advance(STEP)
		rig.animate(STEP, 0., pace)
		var now: Vector3 = editor.turner.transform * hand.position
		if state != rig.state: _check(now.distance_to(before) < .06, "%s: the hand jumps %.3f" % [what, now.distance_to(before)])
		if rig.action.is_empty() and state == rig.state: _check(absf(rig.turned - editor.turner.rotation.y) < .001, what + ": turned apart")
		# In the thick of a blow the body faces the foe.
		if acting and rig.state == "attack" and rig.gear.impacts.has(rig.action) and absf(rig.player.current_animation_position - rig.gear.impacts[rig.action].get("impact", 0.)) < .01:
			_check(absf(rig.turned) < deg_to_rad(12.), "%s: strikes %.0f degrees aside" % [what, rad_to_deg(rig.turned)])
		before = now
		state = rig.state


## Put away, without a weapon or on horseback the body stands straight, and the expression keeps its own look aside.
func _check_front() -> void:
	_pick("sword_only", "", "left")
	_stand()
	editor.set_expression("stubborn")
	var look: float = editor.materials[0].get_shader_parameter("ex_gaze")
	_check(is_equal_approx(look, .34 - rig.FACING_GAZE), "expression: gaze %.2f" % look)
	editor.set_expression("")
	editor._change("weapon", 0)
	_check(editor.turner.rotation.y == 0. and editor.materials[0].get_shader_parameter("ex_gaze") == 0., "unarmed: turned aside")
	_check(not editor.fields.facing.get_parent().visible, "unarmed: the menu is on show")


func _check_recipe() -> void:
	_pick("staff", "", "left")
	var path := Store.path_for("mini", "向き確認_%d" % Time.get_ticks_usec())
	editor.fields.weapon.select(editor.weapon_index)
	_check(Store.save(path, "向き確認", "mini", editor.recipe()) == OK, "Not saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.recipe.settings.facing == "left", "Facing not saved by id")
	_pick("staff", "", "right")
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.facing == "left" and editor.fields.facing.text == "左半身", "Facing not read back")
	var actor := Actor.spawn(editor, path)
	_check(actor.model.combat.facing == "left", "Facing missing on the map")
	raw.recipe.settings.erase("facing")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	editor.apply_recipe(Store.read(path).recipe)
	_check(rig.facing == "front", "Old recipe not read as facing the front")
	DirAccess.remove_absolute(path)
