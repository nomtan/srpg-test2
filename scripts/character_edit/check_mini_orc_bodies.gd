extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_orc_bodies.gd
## The orc bodies of orc_body.gd, their subspecies and outfits: their recipes, blinking, every weapon in the hands at the
## slider limits, the orcs' own weapons, what a body can take from its subspecies, the greatsword and the axe on the shoulder, the size, saving, and the human mini as it was afterwards.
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
	var joints := [rig.joint_shoulder, rig.joint_arm, rig.joint_neck, rig.trunk_size, rig.joint_hip, rig.joint_knee, rig.joint_ankle, rig.own_legs]
	_check_weapons()
	var ids: Array = Orc.SHAPES.keys() + Orc.VARIANTS.keys()
	# One body alone, to run them side by side: -- <id>
	var asked := OS.get_cmdline_user_args()
	if not asked.is_empty(): ids = ids.filter(func(id: String) -> bool: return id in asked)
	_check(not ids.is_empty(), "No such body")
	for id: String in ids:
		var shape := Orc.shape(id)
		var wearer := Orc.wearer(id)
		var index: int = editor.BODIES.keys().find(id if wearer == "" else wearer)
		var record := Store.read(Store.path_for("mini", shape.label, true))
		_check(not record.is_empty() and record.recipe.settings.base_model == index, id + ": recipe")
		if failed: break
		editor.apply_recipe(record.recipe)
		var body: MeshInstance3D = editor.orcs[id]
		var material := body.material_override as ShaderMaterial
		_check(editor.orc_id() == id and body.is_visible_in_tree() and not editor.human_parts.visible, id + ": not shown")
		_check(editor.orcs.values().filter(func(other: MeshInstance3D) -> bool: return other.visible).size() == 1, id + ": another body in it")
		_check(editor.outfit_category.disabled == not Orc.OUTFITS.has(editor.BODIES.keys()[index]), id + ": outfit page")
		_check(editor.head_parts.visible == shape.has("human_hair"), id + ": the human hair")
		if shape.has("human_hair"): _check_human_hair(editor, id)
		if shape.has("human"): _check_tall(editor, id)
		if Orc.featured(id): _check_features(editor, id)
		if Orc.DONORS.has(editor.BODIES.keys()[index]): _check_custom(editor, id)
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
		editor.fields.body_scale.value = 120.
		_check(is_equal_approx(editor.standing_height_m(), tall * 1.2) and is_equal_approx(rig.global_basis.get_scale().y, 1.2 * Orc.proportion(id, "body_scale")), id + ": the weapons' rig does not grow with the body")
		var path := Store.path_for("mini", "オーク確認_%d" % Time.get_ticks_usec())
		_check(Store.save(path, "オーク確認", "mini", editor.recipe()) == OK, id + ": not saved")
		_check(JSON.parse_string(FileAccess.get_file_as_string(path)).recipe.settings.base_model == editor.BODIES.keys()[index], id + ": not saved by id")
		var actor := Actor.spawn(editor, path)
		_check(actor.model.orcs.keys() == [id] and actor.model.orcs[id].visible and is_equal_approx(actor.model.combat.joint_neck, Orc.rig(id).neck), id + ": missing on the map")
		_check(is_equal_approx(actor.model.size_ratio(), 1.2 * Orc.proportion(id, "body_scale")), id + ": size not read back")
		actor.free()
		for old: String in Orc.RENAMED:
			if Orc.RENAMED[old] != id: continue # a body picked before there were outfits
			var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
			raw.recipe.settings.base_model = old
			for key in ["body_scale", "orc_outfit", "tough_outfit", "tough_lower", "long_male_outfit", "long_male_lower", "long_female_outfit", "long_female_lower", "tough_eyes", "tough_patch", "tough_mouth", "tough_ears", "tall_eyes", "tall_brows", "tall_mouth", "tall_human_eyes", "tall_iris", "tall_brow_tint", "orc_tint", "orc_skin", "orc_horns", "orc_spikes", "orc_tail"]: raw.recipe.settings.erase(key)
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(JSON.stringify(raw))
			file.close()
			var read := Store.read(path)
			_check(not read.is_empty() and read.recipe.settings.base_model == index and read.recipe.settings.body_scale == 1., old + ": old recipe not read")
		DirAccess.remove_absolute(path)
	editor.apply_recipe(human)
	_check(editor.human_features.is_ancestor_of(editor.fields.scar) and editor.fields.scar.get_parent().get_index() == editor.scar_row, "The scars did not go back to the human's face")
	_check(editor.human_rows == editor.human_features.get_children(), "The rows of the eyes did not go back to the human's face in their order")
	_check(editor.human_parts.visible and is_equal_approx(editor.turner.scale.y, 1.) and joints == [rig.joint_shoulder, rig.joint_arm, rig.joint_neck, rig.trunk_size, rig.joint_hip, rig.joint_knee, rig.joint_ankle, rig.own_legs], "The human mini is not as before")
	if not failed: print("Mini orc bodies (%s): recipes, blinking, every weapon at the slider limits, the carry, the size, saving and the way back passed." % ", ".join(ids))
	quit(1 if failed else 0)


## The models cut out of the orcs' sheet are as long as mini_arsenal.gd has them.
func _check_weapons() -> void:
	const Arsenal := preload("res://scripts/character_edit/mini_arsenal.gd")
	for file: Array in [["sword", "sword_only", 0.], ["greatsword", "greatsword", 0.], ["axe", "greataxe", .42], ["staff", "staff", Arsenal.STAFF_FOOT[Arsenal.ORC]]]:
		var found := Arsenal.part(Arsenal.ORC, file[0])
		_check(not found.is_empty() and found.texture != null, file[0] + ": no model")
		if found.is_empty(): continue
		var box: AABB = found.mesh.get_aabb()
		_check(absf(box.end.y - Arsenal.TIPS[Arsenal.ORC][file[1]]) < .002, file[0] + ": tip")
		if file[2] > 0.: _check(absf(box.position.y + file[2]) < .002, file[0] + ": foot")
		_check(Arsenal.of(file[1], Arsenal.ORC) == Arsenal.ORC and Arsenal.choice(file[1]), file[0] + ": not to be picked")
	_check(Arsenal.of("greataxe", "") == Arsenal.KINGDOM and Arsenal.of("bow", Arsenal.ORC) == "" and not Arsenal.choice("rifle"), "The other looks are not as before")


## The hair of the human mini on a body with its own face: the cuts to be picked, none of the clothes or headgear.
func _check_human_hair(editor: Node3D, id: String) -> void:
	_check(not editor.hair_category.disabled and editor.fields.skin.get_parent().visible, id + ": neither hair nor skin to be picked")
	for button: Button in editor.human_categories: _check(button == editor.hair_category or button.disabled != (editor.has_human_face() or button == editor.face_category and editor.has_patch()), id + ": " + button.text)
	editor._change("outfit", 3)
	editor._change("female", 1)
	editor._change("headgear", 2)
	_check(not editor.models[0].visible and not editor.models[1].visible and not editor.headgears.any(func(item: MeshInstance3D) -> bool: return item.visible), id + ": wears what the human does")
	for key: String in ["outfit", "female", "headgear"]: editor._change(key, 0)
	var fitted: Dictionary = editor.body_cuts()
	_check(fitted == (editor.TALL_CUTS if Orc.shape(id).has("human") else editor.BROAD_CUTS), id + ": the cuts of another body")
	_check(editor.fields.beard.get_parent().visible == Orc.shape(id).has("human_beard"), id + ": beards")
	var menu: OptionButton = editor.fields.cut
	# The hair and the body under it stand on the same legs.
	var under: Variant = (editor.orcs[id].material_override as ShaderMaterial).get_shader_parameter("own_legs")
	_check((1. if under == null else under) == editor.combat.own_legs and editor.hairstyles.all(func(item: MeshInstance3D) -> bool: return item.material_override.get_shader_parameter("head_legs") == editor.combat.own_legs), id + ": the hair is not as high as the head")
	for i in editor.MINI_CUTS.size():
		var cut: String = editor.MINI_CUTS.keys()[i]
		_check(menu.is_item_disabled(i) != fitted.has(cut), id + ": " + cut)
		if not fitted.has(cut): continue
		editor._change("cut", i)
		_check(editor.hairstyles.filter(func(item: MeshInstance3D) -> bool: return item.is_visible_in_tree()).map(func(item: MeshInstance3D) -> int: return item.get_meta("index")) == [i], "%s: %s not on show" % [id, cut])
	editor._change("cut", menu.selected)
	# The mohawk is another model here than on the human.
	var mohawk: int = editor.MINI_CUTS.keys().find("モヒカン")
	var hair: MeshInstance3D = editor.hairstyles.filter(func(item: MeshInstance3D) -> bool: return item.get_meta("index") == mohawk)[0]
	_check(hair.mesh == editor.cut_looks[["モヒカン", true]][0] and hair.mesh != editor.cut_looks[["モヒカン", false]][0], id + ": the mohawk of the human")
	# A cut that it cannot have waits for the human.
	var index: int = editor.base_model
	# And the other way round: what was made for the tall humans stays with them.
	if Orc.shape(id).has("human"):
		var long: int = editor.MINI_CUTS.keys().find(editor.TALL_ONLY.keys()[0])
		menu.select(long)
		editor._change("cut", long)
		editor._change("base_model", 0)
		_check(menu.selected == 0 and editor.cut == 0, id + ": the human kept the hair of the tall")
		for cut: String in editor.TALL_ONLY: _check(menu.is_item_disabled(editor.MINI_CUTS.keys().find(cut)), id + ": the human is offered " + cut)
		editor._change("base_model", index)
	var other: int = editor.MINI_CUTS.keys().find("三つ編み")
	editor._change("base_model", 0)
	menu.select(other)
	editor._change("cut", other)
	editor._change("base_model", index)
	_check(editor.MINI_CUTS.keys()[menu.selected] in fitted and editor.cut == menu.selected, id + ": a cut that does not fit")
	editor._change("base_model", 0)
	_check(hair.mesh == editor.cut_looks[["モヒカン", false]][0], "The human's mohawk did not come back")
	_check(menu.selected == other and editor.cut == other and not menu.is_item_disabled(other), "The human's cut did not come back")
	menu.select(0)
	editor._change("cut", 0)
	editor._change("base_model", index)


## The hand on the hip beside a planted weapon: the elbow neither over the shoulder nor folded up, however long the arms are.
func _check_hand_on_hip(editor: Node3D, id: String) -> void:
	var rig: Node3D = editor.combat
	for stance: String in editor.Stances.STANCES:
		var spec: Dictionary = editor.Stances.STANCES[stance]
		if not spec.hands.L.get("hip", false): continue
		editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(spec.weapon))
		editor._change("stance", editor.Stances.ids().find(stance))
		for arms: float in [.8, 1., 1.5]:
			editor._change("arms", arms)
			for i in 30: rig.animate(STEP, 0., 0)
			var joints: Array = rig._arm_joints(rig.output, "L")
			_check(joints[1].y < joints[0].y + .005, "%s %s %s: the elbow over the shoulder" % [id, stance, arms])
			_check((joints[0] - joints[1]).angle_to(joints[2] - joints[1]) > deg_to_rad(60.), "%s %s %s: the elbow folded up" % [id, stance, arms])
	editor._change("arms", 1.)
	editor._change("stance", 0)
	editor._change("weapon", 0)


## A tall body: nothing of the human's to be worn, a skin to be dyed, and legs of its own length under it.
func _check_tall(editor: Node3D, id: String) -> void:
	var rig: Node3D = editor.combat
	for button: Button in editor.human_categories: _check(button.disabled == (button not in [editor.face_category, editor.hair_category]), id + ": " + button.text)
	_check_tall_wear(editor, id)
	_check_hand_on_hip(editor, id)
	_check(editor.fields.skin.get_parent().visible and not editor.fields.orc_tint.get_parent().visible, id + ": skin")
	_check_proportions(editor, id)
	# The model as it was made.
	for key: String in Orc.PROPORTIONS: editor._change(key, 1. / Orc.proportion(id, key))
	_check(is_equal_approx(editor.standing_height_m(), 1.), id + ": height")
	var box: AABB = (editor.orc_head() as MeshInstance3D).mesh.get_aabb()
	_check(absf(box.end.y + rig.HIP.y * (rig.own_legs - 1.) - 1.) < .002 and absf((editor.orcs[id] as MeshInstance3D).mesh.get_aabb().position.y) < .002, id + ": the mesh does not stand as high as the rig")
	# The jaw turns with the face as one piece, and the shoulders not at all.
	var arrays := ((editor.orc_head() as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var turning: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
	var drop: float = rig.HIP.y * (rig.own_legs - 1.)
	var chin := 1.
	var shoulders := 0.
	for i in points.size():
		var p := points[i] + Vector3(0, drop, -Orc.shape(Orc.shape(id).get("head_of", id)).back)
		if p.y > .848 and p.z > .045 or p.y > .89: chin = minf(chin, turning[i * 4 + 3])
		if p.y < .80: shoulders = maxf(shoulders, turning[i * 4 + 3])
	_check(chin > .95 and shoulders < .01, "%s: the jaw (%.2f) or the shoulders (%.2f) do not turn as they should" % [id, chin, shoulders])
	_check(rig.own_legs > 1.3 and is_equal_approx(rig._hip_rest("L").y, Orc.shape(id).hip.y), id + ": hips")
	editor._change("legs", 1.2 / Orc.proportion(id, "legs"))
	_check(is_equal_approx(editor.standing_height_m(), 1. + .2 * Orc.shape(id).hip.y), id + ": the slider of the legs")
	for key: String in Orc.PROPORTIONS: editor._change(key, 1.)


## The sliders at 100% are the body's own proportions, no other body has them, and a recipe from before looks as it did.
func _check_proportions(editor: Node3D, id: String) -> void:
	var material := (editor.orcs[id] as MeshInstance3D).material_override as ShaderMaterial
	var index: int = editor.base_model
	for key: String in Orc.PROPORTIONS:
		_check(Orc.proportion(id, key) == Orc.TALL[key] and editor.fields[key].value == 100., id + ": not at 100% of its own: " + key)
	for key: String in ["head_scale", "arms", "legs"]:
		_check(is_equal_approx(material.get_shader_parameter(key), Orc.TALL[key]), id + ": not in its proportions: " + key)
	editor._change("base_model", 0)
	_check(is_equal_approx(editor.standing_height_m(), 1.) and is_equal_approx(editor.combat.reach, 1.), id + ": the human took its proportions")
	editor._change("base_model", index)
	_check(is_equal_approx(editor.combat.reach, Orc.TALL.arms) and is_equal_approx(editor.size_ratio(), Orc.TALL.body_scale), id + ": its proportions did not come back")
	var path := Store.path_for("mini", "比率確認_%d" % Time.get_ticks_usec())
	_check(Store.save(path, "比率確認", "mini", editor.recipe()) == OK, id + ": not saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(Store.read(path).recipe.settings.body_scale == 1., id + ": a new recipe changed by reading it")
	raw.recipe.erase("proportions")
	for key: String in Orc.PROPORTIONS: raw.recipe.settings[key] = Orc.TALL[key]
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	var read: Dictionary = Store.read(path).recipe.settings
	for key: String in Orc.PROPORTIONS: _check(is_equal_approx(read[key], 1.), id + ": an old recipe changes its " + key)
	DirAccess.remove_absolute(path)


## What a tall human can have on: the patch and the other ears, an armour with its own head in it and the lower half of another, and all of it saved.
func _check_tall_wear(editor: Node3D, id: String) -> void:
	var face := (editor.orc_head() as MeshInstance3D).material_override as ShaderMaterial
	var shown := func() -> Array: return editor.orc_parts.keys().filter(func(key: Array) -> bool: return editor.orc_parts[key].visible).map(func(key: Array) -> String: return key[1])
	var head := ["head"] if Orc.wearer(id) != "" else []
	_check(shown.call() == head and editor.own_features.visible and not editor.human_features.visible, id + ": the head or its page")
	if not head.is_empty(): _check((editor.orcs[id] as MeshInstance3D).mesh.get_aabb().end.y + editor.combat.HIP.y * (editor.combat.own_legs - 1.) < .88, id + ": the armour still has the head it was made with")
	for key: String in ["tough_eyes", "tough_mouth"]: _check(not editor.fields[key].get_parent().visible, id + ": offers " + key)
	for key: String in ["tough_patch", "tough_ears"]: _check(editor.fields[key].get_parent().visible, id + ": does not offer " + key)
	var body: String = editor.BODIES.keys()[editor.base_model]
	for other: String in Orc.OUTFITS: _check(editor.fields[other + "_outfit"].get_parent().visible == (other == body), id + ": the outfits of " + other)
	for other: String in Orc.PARTED: _check(editor.fields[other + "_lower"].get_parent().visible == (other == body and not head.is_empty()), id + ": the lower halves of " + other)
	if not head.is_empty(): _check(Orc.shape(id).head_of == body, id + ": the head of another body")
	for side in [1, 2]:
		editor._change("tough_patch", side)
		_check(face.get_shader_parameter("eyepatch") == side and face.get_shader_parameter("eyepatch_paint") != null, id + ": no patch")
	_check_tall_face(editor, id, face)
	editor._change("tough_ears", 1)
	_check(shown.call() == head + ["ears"] and face.get_shader_parameter("ears_off"), id + ": no other ears")
	var outfits: Array = Orc.OUTFITS[body].values()
	for i in outfits.size():
		editor._change(body + "_lower", i + 1)
		var other: bool = id in outfits and id != outfits[i]
		_check((outfits[i] in shown.call()) == other and editor.orcs[id].material_override.get_shader_parameter("half") == (1 if other else 0), "%s: the lower half of %s" % [id, outfits[i]])
	editor.fields[body + "_lower"].select(outfits.size())
	editor.fields.tough_patch.select(2)
	editor.fields.tough_ears.select(1)
	for key: String in ["tall_eyes", "tall_brows", "tall_mouth"]: editor.fields[key].select(2)
	for key: String in ["tall_human_eyes", "tall_iris", "tall_brow_tint"]: editor.fields[key].select(1)
	var path := Store.path_for("mini", "長身確認_%d" % Time.get_ticks_usec())
	_check(Store.save(path, "長身確認", "mini", editor.recipe()) == OK, id + ": not saved with what it wears")
	var actor := Actor.spawn(editor, path)
	_check(actor.model.orc_id() == id and actor.model.tough_patch == 2 and actor.model.tough_ears == 1 and [actor.model.tall_eyes, actor.model.tall_brows, actor.model.tall_mouth] == [2, 2, 2] and [actor.model.tall_human_eyes, actor.model.tall_iris, actor.model.tall_brow_tint] == [1, 1, 1] and actor.model.lowers[body] == Orc.OUTFITS[body].keys()[-1], id + ": what it wears not read back")
	actor.free()
	DirAccess.remove_absolute(path)
	for key: String in ["tough_patch", "tough_ears", "tall_eyes", "tall_brows", "tall_mouth", "tall_human_eyes", "tall_iris", "tall_brow_tint", body + "_lower"]:
		editor.fields[key].select(0)
		editor._change(key, 0)
	_check(shown.call() == head and not face.get_shader_parameter("ears_off"), id + ": still on")


## The eyes, the brows and the mouths made for the tall humans, each by itself.
func _check_tall_face(editor: Node3D, id: String, face: ShaderMaterial) -> void:
	for row: Array in [["tall_eyes", Orc.TALL_EYES, "eye_design", "eye_design_paint"], ["tall_brows", Orc.TALL_BROWS, "brow_design", "brow_design_paint"], ["tall_mouth", Orc.TALL_MOUTHS, "mouth_design", "mouth_paint"]]:
		_check(editor.fields[row[0]].get_parent().visible and editor.fields[row[0]].item_count == row[1].size() + 1 and editor.OPTION_COUNTS[row[0]] == row[1].size() + 1, id + ": not all to be picked: " + row[0])
		for i in row[1].size():
			editor._change(row[0], i + 1)
			_check(int(face.get_shader_parameter(row[2])) == (i + 1 if row[0] == "tall_eyes" else 1) and face.get_shader_parameter(row[3]) == Orc._design(row[1][i].paint), "%s: %s %d not painted" % [id, row[0], i + 1])
		editor._change(row[0], 0)
		_check(int(face.get_shader_parameter(row[2])) == 0, id + ": still painted: " + row[0])
	_check_tall_sliders(editor, id, face)


## The rows of the human's eyes and brows on the face page of a tall human: only those that change something, and all of them reach its face.
func _check_tall_sliders(editor: Node3D, id: String, face: ShaderMaterial) -> void:
	var shown := func() -> Array: return editor.TALL_ROWS.filter(func(key: String) -> bool: return editor._row_of(key).visible)
	_check(editor.TALL_ROWS.all(func(key: String) -> bool: return editor._row_of(key).get_parent() == editor.own_features), id + ": rows of the eyes left with the human's")
	_check(shown.call() == ["tall_human_eyes", "tall_eyes", "closed_eye", "scar", "tall_brows", "tall_brow_tint", "tall_mouth"], id + ": rows for eyes that cannot be changed: %s" % [shown.call()])
	for i in Orc.TALL_EYES.size():
		editor._change("tall_eyes", i + 1)
		_check(face.get_shader_parameter("eye_parts") == Orc._design(Orc.TALL_EYES[i].parts) and face.get_shader_parameter("design_iris") == Orc.TALL_EYES[i].iris, "%s: eyes %d not taken apart" % [id, i + 1])
		_check(Orc._design(Orc.TALL_EYES[i].parts).get_size() == Orc._design(Orc.TALL_EYES[i].paint).get_size() * Vector2(1, 4), "%s: parts of eyes %d" % [id, i + 1])
	_check("eye_opening" in shown.call() and "eye_scale" in shown.call() and "lash" in shown.call() and "eye" not in shown.call(), id + ": no sliders for the eyes")
	editor._change("tall_iris", 1)
	editor._change("tall_brow_tint", 1)
	_check(face.get_shader_parameter("iris_tint") and face.get_shader_parameter("brow_tint") and "eye" in shown.call() and "brow_color" in shown.call(), id + ": no colours")
	var before := {}
	for key: String in ["eye_opening", "eye_scale", "eye_gap", "eye_height", "iris_size", "lash"]:
		before[key] = editor.fields[key].value
		editor.fields[key].value = 90.
		_check(is_equal_approx(face.get_shader_parameter(key), .9), id + ": does not reach the face: " + key)
		editor.fields[key].value = before[key]
	for key: String in ["eye", "brow_color"]:
		editor._change(key, Color.RED)
		_check(face.get_shader_parameter(key) == Vector3(1, 0, 0), id + ": does not reach the face: " + key)
		editor._change(key, editor.fields[key].color)
	editor._change("tall_human_eyes", 1)
	_check(face.get_shader_parameter("human_eyes") and "shape" in shown.call() and "tall_eyes" not in shown.call() and face.get_shader_parameter("drawn_eyes") != null and face.get_shader_parameter("eyes") != null, id + ": not the human's eyes")
	editor.fields.shape.select(editor.WRINKLED)
	editor._change("shape", editor.WRINKLED)
	_check("wrinkle" in shown.call() and editor.fields.shape.get_item_text(editor.WRINKLED) == "しわ目", id + ": no wrinkles for the eyes that have them")
	editor.fields.shape.select(0)
	editor._change("scar", 3)
	_check(face.get_shader_parameter("scar") == 3, id + ": no scars")
	editor._change("scar", 0)
	editor._change("closed_eye", 2)
	editor.combat.animate(STEP, 0., 0)
	_check(face.get_shader_parameter("closed_eye") == 2, id + ": the eye is not kept shut")
	editor._change("closed_eye", 0)
	editor._change("shape", 9)
	_check(face.get_shader_parameter("shape") == 9, id + ": the shape of the human's eyes")
	for key: String in ["shape", "tall_human_eyes", "tall_iris", "tall_brow_tint", "tall_eyes"]: editor._change(key, 0)


## The eyes and the eyepatch on the face, the head in the collar of an armour, the lower half of another, and all of it saved.
func _check_features(editor: Node3D, id: String) -> void:
	var face := (editor.orc_head() as MeshInstance3D).material_override as ShaderMaterial
	var shown := func() -> Array: return editor.orc_parts.keys().filter(func(key: Array) -> bool: return editor.orc_parts[key].visible).map(func(key: Array) -> String: return key[1])
	var head := ["head"] if Orc.wearer(id) != "" else []
	_check(shown.call() == head and editor.own_features.visible and not editor.human_features.visible and not editor.fields.tall_eyes.get_parent().visible, id + ": the head or its page")
	for design in range(1, Orc.EYES.size() + 1):
		editor._change("tough_eyes", design)
		_check(face.get_shader_parameter("eye_design") == design and face.get_shader_parameter("eye_design_paint") == Orc._design(Orc.EYES[design - 1].paint), "%s: eyes %d not painted" % [id, design])
	_check(editor.fields.tough_eyes.item_count == Orc.EYES.size() + 1 and editor.OPTION_COUNTS.tough_eyes == Orc.EYES.size() + 1, id + ": eyes that cannot be picked")
	editor._change("tough_eyes", Orc.EYES.size())
	editor._change("tough_patch", 2)
	for mouth in Orc.MOUTHS.size():
		editor._change("tough_mouth", Orc.TUSKS + mouth)
		_check(face.get_shader_parameter("mouth_design") and face.get_shader_parameter("tusks_off") == 0 and face.get_shader_parameter("mouth_paint") == Orc._design(Orc.MOUTHS[mouth].paint), "%s: mouth %d not painted" % [id, mouth])
	_check(editor.fields.tough_mouth.item_count == Orc.TUSKS + Orc.MOUTHS.size() and editor.OPTION_COUNTS.tough_mouth == Orc.TUSKS + Orc.MOUTHS.size(), id + ": mouths that cannot be picked")
	editor._change("tough_ears", 1)
	_check(shown.call() == head + ["ears"] and face.get_shader_parameter("ears_off") and (editor.orc_parts[[id, "ears"]] as MeshInstance3D).mesh.surface_get_array_index_len(0) > 100, id + ": no other ears")
	editor._change("tough_ears", 0)
	_check(shown.call() == head and not face.get_shader_parameter("ears_off"), id + ": its own ears not back")
	editor._change("tough_mouth", 3)
	editor._change("scar", 3)
	_check(face.get_shader_parameter("scar") == 3 and editor.own_features.is_ancestor_of(editor.fields.scar), id + ": no scars to be picked")
	editor._change("scar", 0)
	_check(face.get_shader_parameter("eye_design") == Orc.EYES.size() and face.get_shader_parameter("eyepatch") == 2 and face.get_shader_parameter("tusks_off") == 3 and not face.get_shader_parameter("mouth_design"), id + ": features not painted")
	var outfits: Array = Orc.OUTFITS.tough.values()
	for i in outfits.size():
		editor._change("tough_lower", i + 1)
		var other: bool = id in outfits and id != outfits[i]
		_check((outfits[i] in shown.call()) == other and editor.orcs[id].material_override.get_shader_parameter("half") == (1 if other else 0), "%s: the lower half of %s" % [id, outfits[i]])
	editor.fields.tough_lower.select(outfits.size())
	editor.fields.tough_eyes.select(Orc.EYES.size())
	editor.fields.tough_patch.select(2)
	editor.fields.tough_mouth.select(6)
	editor.fields.tough_ears.select(1)
	var path := Store.path_for("mini", "強靭確認_%d" % Time.get_ticks_usec())
	_check(Store.save(path, "強靭確認", "mini", editor.recipe()) == OK, id + ": features not saved")
	var actor := Actor.spawn(editor, path)
	_check(actor.model.tough_eyes == Orc.EYES.size() and actor.model.tough_patch == 2 and actor.model.tough_mouth == 6 and actor.model.tough_ears == 1 and actor.model.lowers.tough == Orc.OUTFITS.tough.keys()[-1], id + ": features not read back")
	actor.free()
	DirAccess.remove_absolute(path)
	for key: String in ["tough_eyes", "tough_patch", "tough_mouth", "tough_ears", "tough_lower"]:
		editor.fields[key].select(0)
		editor._change(key, 0)
	_check(shown.call() == head, id + ": still on")


## The skin, the horns, the spikes and the tail go on and off.
func _check_custom(editor: Node3D, id: String) -> void:
	var material := (editor.orcs[id] as MeshInstance3D).material_override as ShaderMaterial
	var shown := func() -> Array: return editor.orc_parts.keys().filter(func(key: Array) -> bool: return editor.orc_parts[key].visible).map(func(key: Array) -> String: return key[1])
	_check(shown.call().is_empty() and not material.get_shader_parameter("skin_tinted"), id + ": not plain at first")
	for key: String in ["orc_tint", "orc_horns", "orc_spikes", "orc_tail"]: editor._change(key, 1)
	editor._change("orc_skin", Color.BLUE)
	var wanted := ["horns", "spikes", "tail"] if Orc.SHAPES.has(id) else ["horns", "tail"]
	_check(shown.call() == wanted, "%s: wears %s" % [id, shown.call()])
	_check(material.get_shader_parameter("skin_tinted") and material.get_shader_parameter("skin_tint") == Vector3(0, 0, 1), id + ": skin not dyed")
	for key: Array in editor.orc_parts: _check((editor.orc_parts[key] as MeshInstance3D).mesh.surface_get_array_index_len(0) > 100, "%s: nothing cut out" % [key])
	for key: String in ["orc_tint", "orc_horns", "orc_spikes", "orc_tail"]: editor._change(key, 0)
	_check(shown.call().is_empty() and not material.get_shader_parameter("skin_tinted"), id + ": still on")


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
				var top: Vector3 = (rig.carry_at + Vector3(0, rig.torso_offset + rig.HIP.y * (rig.legs - 1.), 0) + rig.carry_edge()) * Vector3(-1, 1, 1) - Vector3(rig.joint_shoulder.x * (build - 1.), 0, 0)
				var held: Transform3D = rig.hands.R.transform.affine_inverse() * (rig.output.chest as Transform3D)
				var at := held * top
				_check(Vector2(at.x, at.z).length() < .004 and at.y > .1, "%s %s: %.3f m off the shoulder at pace %d" % [id, weapon, Vector2(at.x, at.z).length(), pace])
	# So does the rifle's wood in its stance, or its lever where the arm is short, whichever way the body is turned.
	editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find("rifle"))
	rig.stance = "rifle_shoulder"
	for limits: Vector2 in [Vector2(1, 1), Vector2(.8, 1), Vector2(1.5, 1), Vector2(1, .8), Vector2(1, 2.5), Vector2(.8, 2.5)]:
		editor._change("arms", limits.x)
		editor._change("build", limits.y)
		for facing: String in rig.Stances.FACINGS:
			rig.facing = facing
			for i in 90: rig.animate(STEP, 0., 0)
			var top: Vector3 = (rig.carry_at + Vector3(0, rig.torso_offset + rig.HIP.y * (rig.legs - 1.), 0)) * Vector3(-1, 1, 1) - Vector3(rig.joint_shoulder.x * (limits.y - 1.), 0, 0)
			var at: Vector3 = rig.hands.R.transform.affine_inverse() * (rig.output.chest as Transform3D) * top
			_check(absf(at.z) < .004 and at.x > rig.Rifle.REST.x - .004 and at.x < rig.Rifle.LEVER.x + .004 and at.y > .1, "%s rifle %s %s: %s off the shoulder" % [id, limits, facing, at])
			var palm: Vector3 = rig.hands.R.transform * (rig.output.at_R as Vector3)
			_check(palm.distance_to(rig._arm_joints(rig.output, "R")[2]) < .004, "%s rifle %s %s: out of the hand" % [id, limits, facing])
	rig.facing = "front"
	rig.stance = ""
	editor._change("arms", 1.)
	editor._change("build", 1.)
	# The swords stand on their edge.
	for carried: Array in [["greatsword", "greatsword_shoulder"], ["sword_only", "sword_shoulder"], ["sword_shield", "sword_shield_shoulder"], ["katana", "katana_shoulder"]]:
		editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(carried[0]))
		rig.stance = carried[1]
		for i in 90: rig.animate(STEP, 0., 0)
		_check((rig.hands.R.transform.basis as Basis).x.normalized().y > .6, "%s %s: lies flat on the shoulder" % [id, carried[0]])
		var bent: Vector4 = (editor.orcs[id].material_override as ShaderMaterial).get_shader_parameter("sword_wrist")
		_check(rad_to_deg(2. * acos(clampf(absf(bent.w), 0., 1.))) < 10., "%s %s: the wrist is bent on the shoulder" % [id, carried[0]])
	# Every weapon of the tall ones is smaller by the same but for the length of the one-handed sword, in hand and put away; the greatsword is narrower besides.
	var tall: bool = Orc.shape(id).has("human")
	for weapon: String in editor.Reference.MINI_WEAPONS:
		if weapon in rig.NOT_WORN: continue
		for kind: String in [weapon, "stowed_" + weapon]:
			rig.equip(kind)
			_check(kind in ["fists", "stowed_fists"] or not rig.weapon_parts.is_empty(), "%s %s: nothing in hand" % [id, kind])
			var wide: float = rig.SLENDER_SWORD if tall and weapon == "greatsword" else 1.
			var size: Vector3 = Vector3(wide, 1, wide) * (rig.TALL_WEAPON if tall else 1.)
			for i in rig.weapon_parts.size():
				# The one-handed sword is longer, not its shield.
				if tall and weapon in ["sword_only", "sword_shield"] and rig.weapon_parts[i].get_parent() == rig.hands.R: size.y = rig.TALL_SWORD
				else: size.y = rig.TALL_WEAPON if tall else 1.
				var scale: Vector3 = (rig.weapon_parts[i].transform * rig.parts_made[i].affine_inverse()).basis.get_scale()
				_check(scale.is_equal_approx(size), "%s %s: %s as large" % [id, kind, scale])
	editor._change("weapon", 0)
	# Turned aside, the face still looks ahead; eyes with pupils do it themselves.
	if not rig.blank_eyes: return
	for aside: String in ["left", "right"]:
		rig.facing = aside
		for weapon: String in rig.Stances.WEAPONS:
			editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find(weapon))
			for i in 60: rig.animate(STEP, 0., 0)
			var face: Vector3 = Basis(Vector3.UP, editor.turner.rotation.y) * (rig.output.head as Basis).z
			var off := rad_to_deg(atan2(face.x, face.z))
			_check(absf(off) < 12., "%s %s %s: looks %.0f degrees aside" % [id, weapon, aside, off])
		# So does the skull on the orcs' staff, stood on the ground and on every pace.
		editor._change("weapon_look", 2)
		editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find("staff"))
		rig.stance = "staff_planted"
		for pace in 4:
			for i in 60: rig.animate(STEP, i * .07, pace)
			var skull: Vector3 = Basis(Vector3.UP, editor.turner.rotation.y) * (rig.staff.basis * rig.staff_head.basis).x.normalized()
			_check(skull.z > .8, "%s %s: the skull looks away at pace %d" % [id, aside, pace])
		rig.stance = ""
		editor._change("weapon_look", 0)
	rig.facing = "front"
