extends Node3D
## Every staff spell, domain, magic arrow and support spell on a bare stage lit like the field's evening. Run scenes/dev/magic_fx_stage.tscn:
## ←/→ choose, Space / Enter cast, A plays them all, Q/E turn, W/S tilt, wheel zooms, N night, T slow motion.
## C shows the aura of the chosen spell's casting, round the goblin in the middle.
## I switches between the illustrated look and the painted one, for what is cast from then on.
## F and R bring back the ground and the element of the domains (陣, 宝珠), off in the game for now.
## Contact sheets: godot --path . scenes/dev/magic_fx_stage.tscn -- --capture-dir=<dir> [--spells=a,b]
##   [--support (all the support spells)] [--fps=30 (of the film; run godot with --fixed-fps of the same for the figures to keep time)] [--focus (close on the target, which is an ally for blessings)]
##   [--times=0.2,0.4 (seconds from the cast)] [--film (every frame as jpg instead)] [--size=640x360] [--distance=9] [--night] [--charge (the casting instead)] [--painted (not illustrated)] [--floor] [--element]
const SpellBook := preload("res://scripts/magic/spell_book.gd")
const MagicFx := preload("res://scripts/magic/magic_fx.gd")
const MagicZone := preload("res://scripts/magic/magic_zone.gd")
const Kit := preload("res://scripts/magic/magic_fx_kit.gd")
const GRASS := preload("res://assets/texture/grass/grass_top_01_1.png")
const REACH := 3.0
const MARKS := [Vector3(0, 0.05, 0), Vector3(1.9, 0.05, 0.9)]
## Who the support spells for allies are cast on.
const ALLY := "res://scenes/characters/tripo_roster/charcter003.tscn"
const CASTER := Vector3(-4.2, 0, 1.6)

var index := 0
var yaw := 0.45
var pitch := 0.46
var distance := 8.8
var play_all := false
var camera: Camera3D
var sun: DirectionalLight3D
var environment: Environment
var label: Label
var fx: Node3D
var spells: Array[Dictionary] = SpellBook.all() + SpellBook.SUPPORT
var foes: Array[Node3D] = []
var ally: Node3D
var focused := false
var floor_mesh: MeshInstance3D

func _ready() -> void:
	_build()
	var options := {}
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--"): options[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	if options.has("focus"): focused = true
	_night(options.has("night"))
	if options.has("painted"): Kit.illustrated = false
	if options.has("floor"): MagicZone.show_floor = true
	if options.has("element"): MagicZone.show_element = true
	if options.has("distance"): distance = float(options.distance)
	if focused:
		floor_mesh.mesh.size = Vector2(260, 260)
		floor_mesh.material_override.uv1_scale = Vector3(170, 170, 1)
	_look()
	if options.has("capture-dir"): _capture(options)

func _build() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -55, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_night(false)
	floor_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70, 70)
	floor_mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_texture = GRASS
	material.uv1_scale = Vector3(24, 24, 1)
	material.albedo_color = Color(0.62, 0.55, 0.5)
	material.roughness = 1.0
	floor_mesh.material_override = material
	add_child(floor_mesh)
	for spot: Array in [["goblin", Vector3.ZERO], ["goblin", Vector3(1.9, 0, 0.9)], ["skeleton", Vector3(1.6, 0, -3.2)]]:
		var body: Node3D = load("res://scenes/characters/enemies/%s.tscn" % spot[0]).instantiate()
		body.position = spot[1]
		body.rotation.y = -1.2
		add_child(body)
		body.process_mode = Node.PROCESS_MODE_DISABLED
		foes.append(body)
	ally = load(ALLY).instantiate()
	ally.rotation.y = 0.35
	ally.get_node("NameLabel").hide()
	add_child(ally)
	camera = Camera3D.new()
	camera.fov = 52
	add_child(camera)
	get_viewport().msaa_3d = Viewport.MSAA_2X
	var layer := CanvasLayer.new()
	add_child(layer)
	label = Label.new()
	label.position = Vector2(24, 18)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_constant_override("outline_size", 8)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	layer.add_child(label)
	_look()

func _night(on: bool) -> void:
	environment.background_color = Color("18233a") if on else Color("c9c3ad")
	environment.ambient_light_color = Color("6b80aa") if on else Color("aeb9c6")
	environment.ambient_light_energy = (0.6 if focused else 0.24) if on else 0.36
	sun.light_color = Color("b2c9f3") if on else Color("ffd19a")
	sun.light_energy = (0.9 if focused else 0.22) if on else 0.95

func _look() -> void:
	var focus := Vector3(0, 1.45, 0) if focused else Vector3(-0.5, 0.9, 0)
	# Blessings are for the ally, which takes the goblin's place in the middle.
	ally.visible = spells[index].get("support", "") == "buff"
	foes[0].visible = not ally.visible
	for foe in foes.slice(1): foe.visible = not focused
	foes[0].get_node("NameLabel").visible = not focused
	camera.position = focus + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * distance
	camera.look_at(focus)
	label.text = "%s %s   (←/→ 選ぶ   Space 唱える   A 連続   Q/E・W/S 視点   N 夜   T スロー   C 詠唱   I イラスト調   F 陣の床   R 陣の演出)" % [SpellBook.glyph(spells[index]), spells[index].name]

func _cast(at: int) -> Node3D:
	var spell: Dictionary = spells[at]
	var heals := SpellBook.heals(spell)
	# A domain is shown as in the field: as wide, and as long.
	if SpellBook.is_zone(spell):
		return MagicZone.deploy(self, spell, CASTER + Vector3.UP * 1.7, Vector3(0, 0.05, 0), (spell.radius + 0.5) * 2.0, func(_x: float, _z: float) -> float: return 0.0)
	return MagicFx.cast(self, spell, CASTER + Vector3.UP * 1.7, Vector3(0, 0.05, 0), REACH if spell.radius > 0 else 1.0, func(_x: float, _z: float) -> float: return 0.0, 1.0, PackedVector3Array(MARKS.slice(0, spell.get("arrows", 0)))) if not heals else MagicFx.cast(self, spell, CASTER, Vector3(0, 0.05, 0), REACH if spell.radius > 0 else 1.0)

func _charge(at: int) -> Node3D:
	return MagicFx.charge(self, spells[at], Vector3(0, 0.02, 0), 0.75)

func _process(delta: float) -> void:
	var turn := Input.get_axis("ui_page_up", "ui_page_down") + float(Input.is_key_pressed(KEY_E)) - float(Input.is_key_pressed(KEY_Q))
	var tilt := float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	if turn or tilt:
		yaw += turn * delta * 1.6
		pitch = clampf(pitch + tilt * delta, 0.08, 1.4)
		_look()
	if play_all and not is_instance_valid(fx):
		fx = _cast(index)
		_look()
		index = (index + 1) % spells.size()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		distance = clampf(distance * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 4.0, 40.0)
		_look()
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.keycode:
		KEY_C: _charge(index)
		KEY_I: Kit.illustrated = not Kit.illustrated
		KEY_LEFT, KEY_RIGHT:
			index = posmod(index + (1 if event.keycode == KEY_RIGHT else -1), spells.size())
			_look()
		KEY_SPACE, KEY_ENTER: fx = _cast(index)
		KEY_A: play_all = not play_all
		KEY_F: MagicZone.show_floor = not MagicZone.show_floor
		KEY_R: MagicZone.show_element = not MagicZone.show_element
		KEY_N: _night(sun.light_energy > 0.92)
		KEY_T: Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else 0.25

func _film(shown: Node3D, path: String, fps: float) -> void:
	for frame in int((5.0 if SpellBook.is_support(shown.spell) else 11.4 if shown.has_method("dismiss") else 3.4) * fps):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s_%03d.jpg" % [path, frame], 0.92)
		shown._process(1.0 / fps)
		if shown.is_queued_for_deletion(): break
	await get_tree().process_frame

func _capture(options: Dictionary) -> void:
	label.hide()
	var size := Vector2i(640, 360)
	if options.has("size"): size = Vector2i(int(options.size.get_slice("x", 0)), int(options.size.get_slice("x", 1)))
	get_window().size = size
	var wanted: PackedStringArray = options.get("spells", "").split(",", false)
	for at in spells.size():
		var spell: Dictionary = spells[at]
		if not wanted.is_empty() and spell.id not in wanted: continue
		if options.has("support") and not SpellBook.is_support(spell): continue
		index = at
		_look()
		seed(at)
		var shown := _cast(at) if not options.has("charge") else _charge(at)
		shown.set_process(false)
		var land: float = shown._land_time
		if options.has("film"):
			await _film(shown, String(options["capture-dir"]).path_join("%02d" % at if not SpellBook.is_support(spell) else spell.id), float(options.get("fps", "30")))
			continue
		var times: Array = [land * 0.6, land + 0.04, land + 0.14, land + 0.35, land + 0.75, land + 1.35]
		if options.has("times"): times = Array(options.times.split_floats(","))
		var shots: Array[Image] = []
		var before := 0.0
		for time: float in times:
			# In small steps: a domain breathes as it goes.
			while before < time - 0.0001:
				var step := minf(time - before, 1.0 / 30.0)
				shown._process(step)
				before += step
			for frame in 2: await RenderingServer.frame_post_draw
			var shot := get_viewport().get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			shots.append(shot)
			if not is_instance_valid(shown) or shown.is_queued_for_deletion(): break
		var columns := mini(shots.size(), 3)
		var sheet := Image.create(shots[0].get_width() * columns, shots[0].get_height() * int(ceil(shots.size() / float(columns))), false, Image.FORMAT_RGB8)
		for number in shots.size():
			sheet.blit_rect(shots[number], Rect2i(Vector2i.ZERO, shots[number].get_size()), Vector2i(number % columns, number / columns) * shots[number].get_size())
		sheet.save_png(String(options["capture-dir"]).path_join(spell.id + ".png"))
		if is_instance_valid(shown): shown.queue_free()
		await get_tree().process_frame
	get_tree().quit()
