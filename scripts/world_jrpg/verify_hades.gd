extends SceneTree
## Hades in the field of JRPGWorldSample2 with real key input: a character saved with him in the edit screen brings him along;
## he walks and runs after it, sits when it stands, rides on its head and shoulders, also on the horse, and is called out and
## returned with the panel's buttons for any other character.
##   godot --headless --path . --script scripts/world_jrpg/verify_hades.gd
## A windowed run with -- --capture-dir=<dir> also saves pictures; the real keyboard then moves the explorer too.
const Perch := preload("res://scripts/character/perch.gd")
const Guardians := preload("res://scripts/guardian_edit/guardians.gd")
var failed := false
var directory := ""
var world: Node3D
var player: Node3D


func check(ok: bool, message: String) -> void:
	if ok: print("PASS: ", message)
	else:
		failed = true
		push_error("FAIL: " + message)


func _initialize() -> void:
	run.call_deferred()


func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func tap(code: Key) -> void:
	key(code, true)
	await wait(.05)
	key(code, false)
	await wait(.1)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func shot(label: String) -> void:
	if directory.is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(directory.path_join("hades_%s.png" % label))


func recipe(guardian: String, place := "follow", size := 1.) -> Dictionary:
	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	var data: Dictionary = editor.recipe()
	editor.free()
	data.settings.merge({"guardian": Guardians.ids().find(guardian), "guardian_place": Guardians.PLACES.keys().find(place), "guardian_size": size}, true)
	return {"version": 1, "name": "アレン", "kind": "mini", "recipe": data}


func become(record: Dictionary) -> void:
	world.character_roster = [world._saved_scene("res://verify.json", record)] as Array[PackedScene]
	await tap(KEY_V)


func gap(cat: Node3D) -> float:
	return cat.global_position.distance_to(player.global_position)


func seat_gap(cat: Node3D, side := 0.) -> float:
	var body: Node3D = player.model.model
	return cat.global_position.distance_to((Perch.head(body) if side == 0. else Perch.shoulder(body, side)).origin)


func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): directory = arg.get_slice("=", 1)
	var plain := recipe("")
	var walking := recipe("hades", "follow")
	var riding := recipe("hades", "head", 1.2)
	riding.recipe.settings.guardian_eyes = Guardians.EYES.keys().find("line_large")
	world = load("res://samples/JRPGWorldSample2.tscn").instantiate()
	root.add_child(world)
	player = world.player
	await wait(1.)
	world.distance = 6.
	if not directory.is_empty():
		for layer in world.find_children("*", "CanvasLayer", true, false): layer.hide()
	await become(plain)
	check(world.guardian == null or not world.guardian.is_summoned(), "No guardian with a character saved without one")
	await become(walking)
	var cat: Node3D = world.guardian
	check(cat != null and cat.guardian_id == "hades" and cat.is_summoned() and world.guardian_buttons[true].button_pressed, "Hades comes with the character")
	check(world.guardian_place_menu.visible and world.guardian_place_menu.selected == 0, "The panel shows where he is")
	await wait(1.)
	check(cat.state == "present" and cat.visible and gap(cat) < 2.5, "He stands beside it, %.2f m" % gap(cat))
	await shot("stand")
	for step: Array in [["walk", KEY_W, false, ["walk"]], ["run", KEY_S, true, ["dash"]]]:
		key(step[1], true)
		if step[2]: key(KEY_SHIFT, true)
		await wait(1.6)
		check(player.walking, "The explorer goes: " + step[0])
		check(cat.clip in step[3], "He goes at a " + cat.clip)
		check(gap(cat) < 2.6, "He keeps up, %.2f m" % gap(cat))
		check(absf(cat.global_position.y - world._surface(cat.global_position.x, cat.global_position.z)) < .2, "with his paws on the ground")
		await shot(step[0])
		key(step[1], false)
		key(KEY_SHIFT, false)
		await wait(.5)
	await wait(3.6)
	check(cat.clip == "sit" and gap(cat) > .4 and gap(cat) < 2.6, "He sits down once it stands (%s, %.2f m)" % [cat.clip, gap(cat)])
	await shot("sit")
	for place: Array in [["head", 0.], ["shoulder_r", -1.], ["shoulder_l", 1.]]:
		var index := Guardians.PLACES.keys().find(place[0])
		world.guardian_place_menu.select(index)
		world.guardian_place_menu.item_selected.emit(index)
		await wait(.9)
		check(cat.place == place[0] and not cat.is_leaping() and seat_gap(cat, place[1]) < .1, "Up on " + place[0])
		key(KEY_D, true)
		await wait(.4)
		check(seat_gap(cat, place[1]) < .15, "and stays there on the way, %.3f m off" % seat_gap(cat, place[1]))
		await shot(place[0])
		key(KEY_D, false)
		await wait(.2)
	player.set_weapon("sword_shield")
	await wait(.2)
	check(cat.is_summoned() and seat_gap(cat, 1.) < .1, "Other equipment does not shake him off")
	await become(riding)
	await wait(1.)
	check(world.guardian == cat and cat.place == "head" and is_equal_approx(cat.height, .52 * 1.2) and cat.eyes == "line_large", "The next character has him on its head, larger, with the eyes chosen")
	world._call_horse()
	await tap(KEY_E)
	await wait(.7)
	check(player.is_riding() and seat_gap(cat) < .1, "also on the horse")
	await shot("horse_head")
	cat.seat = "follow"
	key(KEY_D, true)
	await wait(1.6)
	check(gap(cat) < 3.5 and cat.clip != "sit", "or running beside it, %.2f m" % gap(cat))
	await shot("horse_follow")
	key(KEY_D, false)
	await tap(KEY_E)
	await wait(.5)
	world._on_guardian_selected(false)
	await wait(.9)
	check(cat.state == "hidden" and not cat.visible and world.guardian_buttons[false].button_pressed, "返還 returns him")
	world._on_guardian_selected(true)
	await wait(.9)
	check(cat.state == "present", "出現 calls him again")
	await become(plain)
	await wait(.9)
	check(cat.state == "hidden", "He leaves with his character")
	world._on_guardian_selected(true)
	await wait(.9)
	check(cat.state == "present", "but comes to anybody when called")
	await become(player.SavedCharacter.Store.default_record())
	cat.seat = "head"
	await wait(1.)
	check(cat.place == "head" and seat_gap(cat) < .1, "On the head of a standard body too")
	world.queue_free()
	await process_frame
	await process_frame
	print("FIELD HADES: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
