extends SceneTree
## godot --headless --path . --script res://test/mini_expression_test.gd

const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const Expressions := preload("res://scripts/character_edit/mini_expressions.gd")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if ok: return
	printerr("FAIL ", what)
	quit(1)

func run() -> void:
	var shader := {}
	for item: Dictionary in RenderingServer.get_shader_parameter_list(
			preload("res://scripts/character_edit/mini.gdshader").get_rid()): shader[item.name] = true
	var plain := Expressions.uniforms("")
	for id: String in Expressions.LIST:
		var spec: Dictionary = Expressions.LIST[id]
		check(spec.has("label") and spec.get("mouth", "smile") in Expressions.MOUTHS, id)
		for key: String in spec:
			check(key in ["label", "mouth", "brows", "brow_r", "brow_l"] or Expressions.NEUTRAL.has(key), id + "." + key)
	for key: String in plain: check(shader.is_empty() or shader.has(key), "shader parameter " + key)

	var editor: Node = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	await process_frame
	check(editor.expression_buttons.size() == Expressions.LIST.size() + 1, "buttons")
	var face: ShaderMaterial = editor.models[1].material_override
	editor._change("mouth_shape", 3)
	var before: String = JSON.stringify(editor.recipe())
	for id: String in editor.expression_buttons:
		editor.expression_buttons[id].pressed.emit()
		check(editor.expression == id and editor.expression_buttons[id].button_pressed, "button " + id)
		var look := Expressions.uniforms(id)
		for key: String in look: check(face.get_shader_parameter(key) == look[key], id + "." + key)
	check(JSON.stringify(editor.recipe()) == before, "the recipe does not store an expression")
	editor.set_expression("smile")
	var pressed: Array = editor.expression_buttons.values().filter(func(b: Button) -> bool: return b.button_pressed)
	check(pressed == [editor.expression_buttons.smile], "one button pressed")
	editor.set_expression("")
	# An expression replaces the face of a gesture, which comes back without it.
	editor._set_gesture("shy")
	await process_frame
	await process_frame
	check(face.get_shader_parameter("blush") == 1., "gesture face")
	editor.set_expression("anger")
	await process_frame
	await process_frame
	check(face.get_shader_parameter("blush") == 0., "expression over a gesture")
	editor.set_expression("")
	await process_frame
	await process_frame
	check(face.get_shader_parameter("blush") == 1., "gesture face back")
	editor._set_gesture("")
	check(face.get_shader_parameter("mouth_shape") == 3, "own mouth back")
	check(not editor.set_expression("nonsense"), "unknown id")

	var path := Store.path_for("mini", "表情テスト_" + str(Time.get_ticks_usec()))
	check(Store.save(path, "表情テスト", "mini", editor.recipe()) == OK, "save")
	editor.queue_free()
	var actor := Actor.new()
	actor.recipe_path = path
	actor.expression = "smile"
	root.add_child(actor)
	face = actor.model.models[1].material_override
	check(face.get_shader_parameter("ex_mouth") == 1, "placed with an expression")
	check(actor.set_expression("crying") and face.get_shader_parameter("ex_tears") == 2, "changed at run time")
	check(actor.set_expression("") and not face.get_shader_parameter("ex_marks"), "own face back")
	var Talk := preload("res://scripts/character_edit/mini_talk.gd")
	for id: String in Talk.LIST:
		for entry: Array in Talk.LIST[id].mouths: check(entry[0] in Expressions.MOUTHS and entry[1] > 0., "talk " + id)
	actor.set_expression("smile")
	check(actor.set_talk("normal") and face.get_shader_parameter("ex_mouth") == Expressions.MOUTHS.find("talk_a") + 1, "talks")
	actor.set_expression("joy")
	check(face.get_shader_parameter("ex_mouth") == actor.model.talk_mouth, "talks on over another expression")
	check(not actor.set_talk("nonsense") and actor.talk == "normal", "unknown talk")
	check(actor.set_talk("") and face.get_shader_parameter("ex_mouth") == 2, "the mouth of the expression back")
	DirAccess.remove_absolute(path)
	print("PASS mini expressions")
	quit()
