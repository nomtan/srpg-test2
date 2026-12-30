extends SceneTree
## godot --headless --path . --script res://test/mini_weapon_look_test.gd
## The looks of the mini body's weapons (mini_arsenal.gd) and the axe: every model in its hand at the length the poses
## count on, the gauntlets on the arms only to fight, the axe's attacks, and the recipe.

const Store := preload("res://scripts/character_edit/character_store.gd")
const Mini := preload("res://scripts/character_edit/mini_model.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Motion := preload("res://scripts/character_edit/character_motion.gd")
const Arsenal := Mini.Arsenal
const STEP := 1. / 60.

var failed := false
var editor: Node
var rig: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	printerr("FAIL ", what)
	failed = true

func pick(id: String, look: String) -> void:
	editor.fields.weapon_look.select(Arsenal.ids().find(look))
	editor._change("weapon_look", editor.fields.weapon_look.selected)
	editor.fields.weapon.select(Mini.Reference.MINI_WEAPONS.keys().find(id))
	editor._change("weapon", editor.fields.weapon.selected)

func meshes(node: Node) -> Array:
	return node.find_children("*", "MeshInstance3D", true, false)

## Whether the mesh comes from the kingdom's folder.
func is_kingdom(item: MeshInstance3D) -> bool:
	return Arsenal._meshes.values().any(func(found: Dictionary) -> bool: return found.mesh == item.mesh)

func write(path: String, record: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()

func check_models() -> void:
	for id: String in Mini.Reference.MINI_WEAPONS:
		for look: String in Arsenal.ids():
			for sheathed: bool in [false, true]:
				if sheathed and id in rig.NOT_WORN: continue
				editor.sheathe_button.set_pressed_no_signal(sheathed)
				pick(id, look)
				var at := "%s '%s'%s" % [id, look, " put away" if sheathed else ""]
				rig.animate(STEP, 0., 0)
				check(editor.fields.weapon_look.get_parent().visible == (id not in ["", "greataxe", "rifle"]), at + ": the menu")
				var kingdom: bool = Arsenal.of(id, look) != ""
				check(rig.gauntlets.visible == (id == "fists" and kingdom and not sheathed), at + ": gauntlets")
				check(editor.models[0].material_override.get_shader_parameter("gauntlets") == rig.gauntlets.visible, at + ": hands in the gauntlets")
				if id == "fists": check_worn_gauntlets(kingdom and sheathed, at)
				if id in ["", "fists"]: continue
				var held: Array = meshes(rig.staff if rig.staff != null else rig.hands.L if id == "bow" and not sheathed else rig.hands.R)
				check(not held.is_empty() and held.all(func(item: MeshInstance3D) -> bool: return is_kingdom(item) == kingdom), at + ": the wrong model")
				if id == "sword_shield": check(meshes(rig.hands.L).size() == 1 and is_kingdom(meshes(rig.hands.L)[0]) == kingdom, at + ": shield")
				if id == "dual_daggers": check(is_kingdom(meshes(rig.hands.L)[0]) == kingdom, at + ": left dagger")
				if id == "katana" and not sheathed:
					var worn: Array = meshes(rig.sheath)
					check(worn.size() == 2 and worn.all(func(item: MeshInstance3D) -> bool: return is_kingdom(item) == kingdom), at + ": scabbard")
				if not kingdom or sheathed: continue
				var box: AABB = held[0].mesh.get_aabb()
				if id == "bow":
					check(absf(box.size.y * rig.Gear.BOW_SCALE - 2. * rig.BOW_FOOT) < .06, at + ": length %.3f" % box.size.y)
					for end: Vector3 in [Arsenal.STRING_TOP, Arsenal.STRING_BOTTOM]: check(box.grow(.01).has_point(end), at + ": string off the limb")
					continue
				check(absf(box.end.y - rig.tip()) < .012, "%s: tip at %.3f, not %.3f" % [at, box.end.y, rig.tip()])
				if id == "staff": check(absf(box.position.y + rig.staff_foot()) < .002, at + ": foot at %.3f" % box.position.y)
				if id == "greataxe": check(absf(box.position.y + rig.Axe.FOOT) < .002, at + ": foot at %.3f" % box.position.y)
				if id == "sword_shield":
					var shield: AABB = meshes(rig.hands.L)[0].mesh.get_aabb()
					check(absf(shield.position.y + rig.shield_foot()) < .002, at + ": shield's foot at %.3f" % shield.position.y)
				check(box.position.y < -.1, at + ": no handle below the palm")
	# The long ones on the back stay off the ground.
	editor.sheathe_button.set_pressed_no_signal(true)
	for id: String in ["greataxe", "staff", "spear"]:
		pick(id, Arsenal.KINGDOM)
		for i in 30: rig.animate(STEP, 0., 0)
		var foot: float = {"greataxe": rig.Axe.FOOT, "staff": rig.staff_foot(), "spear": rig.Spear.Prop.FOOT}[id]
		var low: float = (rig.hands.R.transform * Vector3(0, -foot, 0)).y
		check(low > 0., "%s put away: its foot at %.3f" % [id, low])
		print("  %s put away: foot %.3f above the ground" % [id, low])
	editor.sheathe_button.set_pressed_no_signal(false)

## Put away, a gauntlet hangs on either hip, aslant, fingers down and back; else none does.
func check_worn_gauntlets(worn: bool, at: String) -> void:
	for side: String in rig.hands:
		var hung: Array = meshes(rig.hands[side])
		check(hung.size() == int(worn), at + ": gauntlets on the hips")
		if hung.is_empty(): continue
		var box: AABB = rig.hands[side].transform * hung[0].get_parent().transform * hung[0].mesh.get_aabb()
		var outward := 1. if side == "L" else -1.
		var hang: Vector3 = rig.hands[side].transform.basis.y
		check(box.get_center().x * outward > .08 and absf(box.size.x) < .2, "%s: %s gauntlet at %s" % [at, side, box])
		check(box.position.y > .1 and box.end.y < rig._pelvis().y + .3 and hang.y < -.8 and hang.z < -.3, "%s: %s gauntlet does not hang: %s" % [at, side, box])
	if not rig.kind.begins_with("stowed_"): return
	check(rig.gear.stowed and rig.gear.clip_for("slash_clip") == "", at + ": can still attack")

func check_gauntlets() -> void:
	pick("fists", Arsenal.KINGDOM)
	var points: PackedVector3Array = rig.gauntlets.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side: float in [-1., 1.]:
		var axis := Vector3(side, -1, 0).normalized()
		var span := Vector2(INF, -INF)
		for point in points:
			if signf(point.x) != side: continue
			var along: float = (point - Vector3(side * .111, .60, .012)).dot(axis)
			span = Vector2(minf(span.x, along), maxf(span.y, along))
		check(span.x > .09 and span.x < .13 and span.y > .30 and span.y < .34, "gauntlet from %.3f to %.3f along the arm" % [span.x, span.y])
	editor._set_gesture("pray")
	check(not rig.gauntlets.visible, "gauntlets off for a gesture")
	editor._set_gesture("")
	check(rig.gauntlets.visible, "and on again")

func check_axe() -> void:
	pick("greataxe", "")
	check(Motion.attacks("greataxe", true).map(func(entry: Array) -> String: return entry[1]) == Motion.attacks("greatsword", true).map(func(entry: Array) -> String: return entry[1]), "axe: other attacks than the greatsword")
	var shared: Array = editor.Stances.of("greatsword").map(func(id: String) -> String: return id.replace("greatsword", "greataxe"))
	var own: Array = editor.Stances.of("greataxe").filter(func(id: String) -> bool: return not id in shared)
	check(own == ["greataxe_spear"] and editor.Stances.of("greataxe").size() == shared.size() + 1, "axe: other stances than the greatsword's and the spear's")
	for entry: Array in Motion.attacks("greataxe", true):
		for i in 60: rig.animate(STEP, 0., 0)
		rig.play(entry[1])
		check(rig.player.is_playing(), "axe %s: does not start" % entry[0])
		while rig.player.is_playing():
			rig.player.advance(STEP)
			rig.animate(STEP, 0., 0)
			if entry[1] == "cast_3_clip" or not rig.player.is_playing(): continue
			var tip: Vector3 = rig.hands.R.transform * Vector3(0, rig.TIPS.greataxe, 0)
			check(tip.y > -.03, "axe %s: in the ground at %.2f: %.3f" % [entry[0], rig.player.current_animation_position, tip.y])
		if entry[1] == "cast_3_clip":
			check(rig.settled == "greataxe_planted", "axe: not left standing")
			for i in 60: rig.animate(STEP, 0., 0)
			var foot: float = (rig.hands.R.transform * Vector3(0, -rig.Axe.FOOT, 0)).y
			check(absf(foot) < .002 and rig.hands.R.transform.basis.y.y > .99, "axe: does not stand head up, its foot at %.3f" % foot)
		rig.settled = "" # as a step does
		rig.state = ""
		for i in 90: rig.animate(STEP, 0., 0)

func check_recipe() -> void:
	var path := Store.path_for("mini", "武器の見た目テスト_%d" % Time.get_ticks_usec())
	for id: String in ["fists", "greataxe", "sword_shield"]:
		pick(id, Arsenal.KINGDOM)
		check(Store.save(path, "武器の見た目テスト", "mini", editor.recipe()) == OK, id + ": not saved")
		var record := Store.read(path)
		check(not record.is_empty(), id + ": not read")
		pick("", "")
		editor.apply_recipe(record.recipe)
		check(rig.kind == id and rig.look == Arsenal.KINGDOM and editor.fields.weapon_look.selected == 1, id + ": not applied")
		var npc := Actor.spawn(editor, path)
		check(npc.model.combat.kind == id and npc.model.combat.look == Arsenal.KINGDOM, id + ": not on the map")
		check((npc.model.combat.gauntlets != null and npc.model.combat.gauntlets.visible) == (id == "fists"), id + ": gauntlets on the map")
		npc.free()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(raw.recipe.settings.weapon_look == Arsenal.KINGDOM, "saved by id")
	raw.recipe.settings.erase("weapon_look")
	write(path, raw)
	check(Store.read(path).get("recipe", {}).get("settings", {}).get("weapon_look", -1) == 0, "a character saved before keeps its weapon's look")
	raw.recipe.settings.weapon_look = "nowhere"
	write(path, raw)
	check(Store.read(path).is_empty(), "an unknown look is refused")
	DirAccess.remove_absolute(path)

func run() -> void:
	editor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	editor.set_process(false)
	rig = editor.combat
	rig.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	check_models()
	check_gauntlets()
	check_axe()
	check_recipe()
	editor.queue_free()
	await process_frame
	print("FAILED" if failed else "OK")
	quit(int(failed))
