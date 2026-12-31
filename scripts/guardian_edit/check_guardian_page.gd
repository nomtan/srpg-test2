extends SceneTree
## godot --headless --path . --script scripts/guardian_edit/check_guardian_page.gd
## The guardian category of the character edit: every clip and expression of Hades, Hades on the head, on the shoulders and
## beside the character, saving, and following a character that really goes.
## Pictures: drop --headless, add --fixed-fps 60 and  -- --capture <folder> <shot> ...
##   shot: place:pace:clip:frames:yaw:view[:expression[:key=index,...]], view: full, close or a zoom; place none for no guardian,
##   as follow:2::90:40:full or head:0:meow:20:0:close:joy:cut=3,mount=1. A view of page shows the category as opened.
const Page := preload("res://scripts/guardian_edit/guardian_page.gd")
const Guardians := preload("res://scripts/guardian_edit/guardians.gd")
const Store := preload("res://scripts/character_edit/character_store.gd")
const Saved := preload("res://scripts/character_edit/saved_character.gd")
const Perch := preload("res://scripts/character/perch.gd")
const STEP := 1. / 60.
var failed := false
var screen: Node3D
var page: Page


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if ok: return
	failed = true
	printerr("FAIL: ", message)


func _run() -> void:
	screen = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	page = screen.guardians
	var args := OS.get_cmdline_user_args()
	if args.has("--capture"):
		await _capture(args.slice(args.find("--capture") + 1))
		quit()
		return
	# From here on driven by hand.
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	_check(page.guardian == null and not page.rows.visible, "none to begin with")
	_pick("guardian", "hades")
	_check(page.guardian != null and page.rows.visible, "Hades comes")
	_check_clips()
	_check_expressions()
	_check_eyes()
	_check_places()
	_check_beside()
	_check_saving()
	_check_following()
	_check_standard()
	_pick("guardian", "")
	_check(page.guardian == null and not page.rows.visible, "and goes again")
	screen._layout()
	if not failed: print("Guardian page: the clips, the expressions, every place and saving passed.")
	quit(1 if failed else 0)


## As a click in the menu does.
func _pick(key: String, value: String) -> void:
	var index: int = Store.Mini.asset_choices()[key].find(value)
	screen.fields[key].select(index)
	screen.fields[key].item_selected.emit(index)


## The lowest reach of the paws, and no jump from one frame to the next.
func _check_clips() -> void:
	var cat: Node3D = page.guardian
	var player: AnimationPlayer = cat.animation_player
	var skeleton: Skeleton3D = cat.skeleton
	for entry: Array in Guardians.LIST.hades.clips:
		var clip: String = entry[1]
		_check(player.has_animation(clip), "no clip " + clip)
		page.play_clip(clip)
		_check(page.clip_buttons[clip].button_pressed and page.note.text == entry[2], "the button of " + clip)
		cat._play(clip, 0.)
		var length := player.get_animation(clip).length
		var before := []
		var first := []
		for k in roundi(length * 60.) + 1:
			player.seek(minf(k / 60., length), true)
			var now := []
			for bone in skeleton.get_bone_count():
				if skeleton.get_bone_name(bone) in ["Mouth", "Tongue"]: continue
				now.append(skeleton.get_bone_global_pose(bone).origin)
			for i in now.size():
				if not before.is_empty(): _check(now[i].distance_to(before[i]) < .075, "%s jumps at %.2f s, %.3f" % [clip, k / 60., now[i].distance_to(before[i])])
			for foot: String in ["LeftHand", "RightHand", "LeftFoot", "RightFoot"]:
				var y := skeleton.get_bone_global_pose(skeleton.find_bone(foot)).origin.y
				_check(y > (.02 if clip == "lie" else .06), "%s: %s under the ground, %.3f" % [clip, foot, y])
			before = now
			if first.is_empty(): first = now
		for i in first.size(): _check(first[i].distance_to(before[i]) < .02, "%s does not end as it began" % clip)


func _check_expressions() -> void:
	var cat: Node3D = page.guardian
	var Expressions := Page.Expressions
	var known := {}
	for item: Dictionary in RenderingServer.get_shader_parameter_list(cat.SHADER.get_rid()): known[item.name] = true
	for key: String in Expressions.uniforms(""): _check(known.is_empty() or known.has(key), "shader parameter " + key)
	var theirs: Dictionary = preload("res://scripts/character_edit/mini_expressions.gd").labels()
	_check(Expressions.labels() == theirs, "the expressions of the characters, by the same names")
	_check(page.expression_buttons.size() == theirs.size() + 1, "a button for each")
	for id: String in Expressions.LIST:
		var spec: Dictionary = Expressions.LIST[id]
		_check(spec.mouth in Expressions.MOUTHS, id + ": mouth")
		for key: String in spec: _check(key in ["label", "mouth", "ears", "ear_r", "ear_l"] or Expressions.NEUTRAL.has(key), id + "." + key)
	for id: String in page.expression_buttons:
		page.expression_buttons[id].pressed.emit()
		var held: Array = page.expression_buttons.values().filter(func(b: Button) -> bool: return b.button_pressed)
		_check(cat.expression == id and held == [page.expression_buttons[id]], "button " + id)
		var look := Expressions.uniforms(id)
		for material: ShaderMaterial in cat._materials:
			for key: String in look: _check(material.get_shader_parameter(key) == look[key], id + "." + key)
	_check(not cat.set_expression("nonsense"), "unknown id")
	_check(screen.expression == "", "the character keeps its own face")
	# The mouth of a cry goes before that of the expression, which comes back after it.
	page.set_expression("anger")
	page.play_clip("meow")
	_advance(.65)
	_check(cat._materials[0].get_shader_parameter("ex_mouth") == 0, "it cries with its own mouth")
	_advance(2.5)
	_check(cat.expression == "anger" and cat._materials[0].get_shader_parameter("ex_mouth") == Expressions.uniforms("anger").ex_mouth, "and is angry again")
	page.expression_tour.button_pressed = true
	_advance(Page.EXPRESSION_SECONDS + .1)
	_check(cat.expression == "fury", "the next one in turn, not " + cat.expression)
	page.expression_tour.button_pressed = false
	page.set_expression("")


func _check_eyes() -> void:
	var cat: Node3D = page.guardian
	for which: String in Guardians.EYES:
		var shape: int = Guardians.EYES[which][1]
		_check(shape <= 0 or screen.fields.shape.get_item_text(shape) == Guardians.EYES[which][0], "the characters' shape of " + which)
		_pick("guardian_eyes", which)
		for id: String in ["", "fury"]:
			page.set_expression(id)
			for material: ShaderMaterial in cat._materials:
				_check(cat.eyes == which and material.get_shader_parameter("eye_shape") == Guardians.EYES[which][1], "eyes: " + which)
	page.set_expression("")


func _advance(seconds: float) -> void:
	for k in roundi(seconds / STEP):
		screen._process(STEP)
		page._process(STEP)
		page.guardian.animation_player.advance(STEP)
		page.guardian._process(STEP)


func _check_places() -> void:
	var cat: Node3D = page.guardian
	for place: String in ["head", "shoulder_l", "shoulder_r"]:
		_pick("guardian_place", place)
		_check(cat.is_leaping(), "it leaps to " + place)
		_advance(1.)
		_check(not cat.is_leaping() and cat.clip == cat._perch().clip, "it has settled: " + place)
		for pace in 4:
			screen.pace = pace
			screen.pivot.rotation.y = pace * 1.3
			for k in 40:
				_advance(.05)
				var seat := Perch.head(screen) if place == "head" else Perch.shoulder(screen, 1. if place == "shoulder_l" else -1.)
				_check(cat.global_position.distance_to(seat.origin) < .04, "%s: off its seat, %.3f m" % [place, cat.global_position.distance_to(seat.origin)])
		var local: Vector3 = screen.pivot.to_local(cat.global_position)
		_check(local.y > (.87 if place == "head" else .53), "%s is high enough: %.2f" % [place, local.y])
		_check(place == "head" or signf(local.x) == (1. if place == "shoulder_l" else -1.), place + " is on its side")
		screen.pace = 0
		page.play_clip("meow")
		_advance(.5)
		_check(cat.clip == "meow", "it meows there")
		_advance(2.5)
		_check(cat.clip == cat._perch().clip and not cat.is_acting(), "and settles again")


## The character goes on the spot, and so does the guardian beside it, however the view is turned.
func _check_beside() -> void:
	var cat: Node3D = page.guardian
	_pick("guardian_place", "follow")
	_advance(1.)
	for pace in 3:
		screen.pace = pace + 1
		screen.pivot.rotation.y = pace * 2.
		_advance(1.)
		_check(cat.clip == ["walk", "run", "dash"][pace], "at pace %d it goes at a %s" % [pace + 1, cat.clip])
		var local: Vector3 = screen.pivot.to_local(cat.global_position)
		_check(absf(local.y) < .001 and local.x < -.3, "on the ground beside the character: %s" % local)
	screen.pace = 0
	_advance(4.)
	_check(cat.clip == "sit", "it sits down once both stand, not " + cat.clip)
	page.look_closely(true)
	_check(page.close and screen.camera.size < 1., "a close look")
	page.look_closely(false)
	_check(screen.camera.size > 1., "and back")
	_pick("guardian_place", "head")
	_advance(1.)


func _check_saving() -> void:
	screen.fields.guardian_size.value = 130
	screen.fields.guardian_lift.value = -4
	_check(is_equal_approx(page.guardian.height, .52 * Page.METRE * 1.3), "larger")
	_pick("guardian_eyes", "line_large")
	var path := "user://check_guardian_page.json"
	var before: Dictionary = screen.recipe()
	_check(Store.save(path, "check", "mini", before) == OK, "saved")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(raw.recipe.settings.guardian == "hades" and raw.recipe.settings.guardian_place == "head" and raw.recipe.settings.guardian_eyes == "line_large", "saved by id")
	screen.apply_recipe(_plain(before))
	_check(page.guardian == null, "a character without a guardian")
	screen.apply_recipe(Store.read(path).recipe)
	_check(page.guardian != null and page.place == "head" and page.guardian.eyes == "line_large" and is_equal_approx(page.size, 1.3) and is_equal_approx(page.lift, -.04), "read again")
	_check(JSON.stringify(screen.recipe()) == JSON.stringify(before), "the same recipe")
	# A field character takes the recipe as it is.
	var actor := Saved.spawn(screen, path)
	_check(actor.model != null, "the field reads it")
	actor.queue_free()
	for key: String in ["guardian", "guardian_place", "guardian_eyes", "guardian_size", "guardian_lift"]: raw.recipe.settings.erase(key)
	_write(path, raw)
	var old := Store.read(path)
	_check(not old.is_empty() and old.recipe.settings.guardian == 0 and old.recipe.settings.guardian_eyes == 0 and old.recipe.settings.guardian_size == 1., "a character saved before the guardians")
	raw.recipe.settings.guardian = "nonsense"
	_write(path, raw)
	_check(Store.read(path).is_empty(), "an unknown guardian is refused")
	DirAccess.remove_absolute(path)


func _plain(recipe: Dictionary) -> Dictionary:
	var out := recipe.duplicate(true)
	for key: String in ["guardian", "guardian_place", "guardian_eyes", "guardian_size", "guardian_lift"]: out.settings.erase(key)
	return out


func _write(path: String, record: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(record))
	file.close()


## Not on the spot: after a character that goes round a circle, as in the field.
func _check_following() -> void:
	var cat: Node3D = load(Guardians.LIST.hades.scene).instantiate()
	root.add_child(cat)
	cat.process_mode = Node.PROCESS_MODE_DISABLED
	var walker := Node3D.new()
	root.add_child(walker)
	cat.attach(walker, "follow", true)
	var travelled := 0.
	for pace in 4:
		var speed: float = cat.gait_speeds[pace] if pace < 3 else 0.
		for k in 360:
			travelled += speed * STEP
			walker.position = Vector3(2.6 * (1. - cos(travelled / 2.6)), 0, 2.6 * sin(travelled / 2.6))
			walker.rotation.y = travelled / 2.6
			cat.animation_player.advance(STEP)
			cat._process(STEP)
		_check(cat.clip == ["walk", "run", "dash", "sit"][pace], "following at pace %d: %s" % [pace, cat.clip])
		var gap := cat.global_position.distance_to(walker.global_position)
		_check(gap > .5 and gap < 2.2, "it keeps close: %.2f m" % gap)
	cat.queue_free()
	walker.queue_free()


## A body with a skeleton of its own.
func _check_standard() -> void:
	var body: Node3D = Saved.new()
	body.set_meta("field_recipe", Store.default_record())
	root.add_child(body)
	var top := Perch.head(body.model).origin
	var side := Perch.shoulder(body.model, 1.).origin
	_check(top.y > side.y and side.y > .7 * top.y, "a standard body has a crown and shoulders: %s %s" % [top, side])
	body.queue_free()


func _capture(args: Array) -> void:
	for shot: String in args.slice(1):
		var part := shot.split(":")
		if part.size() > 7:
			for setting in part[7].split(","):
				var key := setting.get_slice("=", 0)
				screen.fields[key].select(int(setting.get_slice("=", 1)))
				screen.fields[key].item_selected.emit(int(setting.get_slice("=", 1)))
		_pick("guardian", "" if part[0] == "none" else "hades")
		if part[0] != "none": _pick("guardian_place", part[0])
		screen.pace = int(part[1])
		screen.category_group.get_buttons()[page.tab if part[5] == "page" else 0].button_pressed = true
		screen.pages.current_tab = page.tab if part[5] == "page" else 0
		page.look_closely(part[5] == "close")
		for k in 45: await process_frame
		if part[2] != "": page.play_clip(part[2])
		if part.size() > 6: page.set_expression(part[6])
		screen.pivot.rotation.y = deg_to_rad(float(part[4]))
		if part[5].is_valid_float(): screen.zoom = float(part[5])
		screen._layout()
		for k in int(part[3]): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args[0], shot.replace(":", "_")])
