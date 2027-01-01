extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_orc_bodies.gd
## The orc bodies of orc_body.gd: their recipes, blinking, every weapon in the hands at the slider limits, the
## greatsword and the axe on the shoulder, the size, saving, and the human mini as it was afterwards.
const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Orc := preload("res://scripts/character_edit/orc_body.gd")
const STEP := 1. / 60.
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failed = true


func _run() -> void:
	var editor: Node3D = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	var rig: Node3D = editor.combat
	var human: Dictionary = editor.recipe()
	var joints := [rig.joint_shoulder, rig.joint_arm, rig.joint_neck, rig.trunk_size]
	for id: String in Orc.SHAPES:
		var index: int = editor.BODIES.keys().find(id)
		var record := Store.read(Store.path_for("mini", Orc.SHAPES[id].label, true))
		_check(not record.is_empty() and record.recipe.settings.base_model == index, id + ": recipe")
		if failed: break
		editor.apply_recipe(record.recipe)
		var body: MeshInstance3D = editor.orcs[index]
		var material := body.material_override as ShaderMaterial
		_check(body.is_visible_in_tree() and not editor.human_parts.visible, id + ": not shown alone")
		editor.blink_time = .085
		editor._process(0.)
		_check(material.get_shader_parameter("blink") > .99, id + ": eyes stay open")
		editor._process(.15)
		_check(material.get_shader_parameter("blink") == 0., id + ": eyes stay shut")
		for limits: Vector3 in [Vector3.ONE, Vector3(.8, 1.5, 1), Vector3(1.5, .8, 2.5), Vector3(.8, .8, .8)]:
			editor._change("arms", limits.x)
			editor._change("legs", limits.y)
			editor._change("build", limits.z)
			for weapon in editor.Reference.MINI_WEAPONS.size():
				editor._change("weapon", weapon)
				for i in 30: rig.animate(STEP, 0., 0)
				if rig.kind == "": continue
				_check(material.get_shader_parameter("rigged") == true, "%s %s: no pose" % [id, rig.kind])
				for side: String in rig.hands:
					_check(rig.hands[side].transform.is_finite() and rig.hands[side].position.length() < 2.5, "%s %s: hand %s lost" % [id, rig.kind, side])
		for key: String in ["arms", "legs", "build"]: editor._change(key, 1.)
		_check_carry(editor, id)
		editor._change("weapon", 0)
		var tall: float = editor.standing_height_m()
		editor.fields.body_scale.value = 150.
		_check(is_equal_approx(editor.standing_height_m(), tall * 1.5) and is_equal_approx(rig.global_basis.get_scale().y, 1.5), id + ": the weapons' rig does not grow with the body")
		var path := Store.path_for("mini", "オーク確認_%d" % Time.get_ticks_usec())
		_check(Store.save(path, "オーク確認", "mini", editor.recipe()) == OK, id + ": not saved")
		_check(JSON.parse_string(FileAccess.get_file_as_string(path)).recipe.settings.base_model == id, id + ": not saved by id")
		var actor := Actor.spawn(editor, path)
		_check(actor.model.orcs.has(index) and actor.model.orcs[index].visible and actor.model.combat.joint_neck == Orc.SHAPES[id].neck, id + ": missing on the map")
		_check(is_equal_approx(actor.model.size_ratio(), 1.5), id + ": size not read back")
		actor.free()
		for old: String in Orc.RENAMED:
			if Orc.RENAMED[old] != id: continue
			var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			raw.recipe.settings.base_model = old
			raw.recipe.settings.erase("body_scale")
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(JSON.stringify(raw))
			file.close()
			var read := Store.read(path)
			_check(not read.is_empty() and read.recipe.settings.base_model == index and read.recipe.settings.body_scale == 1., old + ": old recipe not read")
		DirAccess.remove_absolute(path)
	editor.apply_recipe(human)
	_check(editor.human_parts.visible and is_equal_approx(editor.turner.scale.y, 1.) and joints == [rig.joint_shoulder, rig.joint_arm, rig.joint_neck, rig.trunk_size], "The human mini is not as before")
	if not failed: print("Mini orc bodies: recipes, blinking, every weapon at the slider limits, the carry, the size, saving and the way back passed.")
	quit(1 if failed else 0)


## The handle passes just over the top of the shoulder, standing and on every pace, at any build.
func _check_carry(editor: Node3D, id: String) -> void:
	var rig: Node3D = editor.combat
	for build: float in [.8, 1., 2.5]:
		editor._change("build", build)
		for weapon: String in rig.TWO_HANDED:
			editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(weapon))
			rig.stance = weapon + "_shoulder"
			for pace in 4:
				for i in 90: rig.animate(STEP, i * .07, pace)
				var top: Vector3 = (Orc.SHAPES[id].carry_at + (rig.CARRY_EDGE if weapon == "greatsword" else Vector3.ZERO)) * Vector3(-1, 1, 1) - Vector3(rig.joint_shoulder.x * (build - 1.), 0, 0)
				var held: Transform3D = rig.hands.R.transform.affine_inverse() * (rig.output.chest as Transform3D)
				var at := held * top
				_check(Vector2(at.x, at.z).length() < .004 and at.y > .1, "%s %s: %.3f m off the shoulder at pace %d" % [id, weapon, Vector2(at.x, at.z).length(), pace])
	editor._change("build", 1.)
	# Turned aside, the face still looks ahead.
	for aside: String in ["left", "right"]:
		rig.facing = aside
		for weapon: String in rig.Stances.WEAPONS:
			editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(weapon))
			for i in 60: rig.animate(STEP, 0., 0)
			var face: Vector3 = Basis(Vector3.UP, editor.turner.rotation.y) * (rig.output.head as Basis).z
			var off := rad_to_deg(atan2(face.x, face.z))
			_check(absf(off) < 12., "%s %s %s: looks %.0f degrees aside" % [id, weapon, aside, off])
	rig.facing = "front"
