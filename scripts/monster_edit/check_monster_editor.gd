extends SceneTree
## godot --headless --path . --script scripts/monster_edit/check_monster_editor.gd
## The monster edit screen: switching to and from the character side, and every clip of every monster (feet on the
## ground, blade out of it, no jumps, back at rest at the end).
## Pictures: drop --headless, add --fixed-fps 60 and  -- --capture <folder> <monster> <clip> [frames...]  (clip frames).
const Editor := preload("res://scripts/monster_edit/monster_editor.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const FPS := 30.
## The goblin's sword clips that keep the mini sword's time (enemy_goblin_attacks.py, FINE_FPS).
const HUMAN := {"attack": Sword.Gear.SLASH, "attack_sweep": Sword.DOUBLE, "attack_thrust": Sword.THRUST, "attack_skill": Sword.CAST_ROAR}
var failed := false
var screen: Node3D
var editor: Editor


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
	var args := OS.get_cmdline_user_args()
	if args.has("--capture"):
		await _capture(args.slice(args.find("--capture") + 1))
		quit()
		return
	_check_field()
	await _check_switch()
	for id: String in Editor.MONSTERS: _check_clips(id)
	editor.show_monster("bear_claude")
	_check_paws()
	editor.show_monster("golem")
	_check_waves()
	editor.show_monster("chimera")
	_check_chimera()
	await _check_slashes(false)
	editor.show_monster("bear_claude")
	await _check_slashes(false)
	await _check_controls()
	if not failed: print("Monster editor: the switch, the controls and every clip passed.")
	quit(1 if failed else 0)


## Every monster of this screen stands in the field sample.
func _check_field() -> void:
	var sample: SceneState = (load("res://samples/JRPGWorldSample2.tscn") as PackedScene).get_state()
	var placed := []
	for index in sample.get_node_property_count(0):
		if sample.get_node_property_name(0, index) == &"field_enemies":
			placed = sample.get_node_property_value(0, index).map(func(scene: PackedScene) -> String: return scene.resource_path)
	for id: String in Editor.MONSTERS: _check(Editor.MONSTERS[id].scene in placed, "%s is not in JRPGWorldSample2's field_enemies" % id)


func _check_switch() -> void:
	var people := (screen.panel as Control).get_parent() as CanvasLayer
	_check(people.visible and screen.monster_editor == null, "the character side comes up first")
	var field: GDScript = load("res://scripts/world_jrpg/open_field_world.gd")
	var cell: float = field.CELL_SIZE * field.TACTICAL_SPAN
	_check(is_equal_approx(screen.ground.paint.get_shader_parameter("cell") * 1.5, cell), "a character stands on the field's cells, 1.5 times its size here")
	screen.show_monsters(true)
	editor = screen.monster_editor
	_check(is_equal_approx(editor.ground.paint.get_shader_parameter("cell"), cell), "a monster stands on the field's cells")
	await process_frame
	_check(not people.visible and not screen.pivot.visible and not screen.is_processing(), "the character side is put away")
	_check(editor.layer.visible and editor.camera.current and editor.id == "boar", "the monster side shows the boar")
	editor.leave.emit()
	await process_frame
	_check(people.visible and screen.pivot.visible and screen.is_processing() and screen.camera.current, "the character side comes back")
	_check(not editor.layer.visible and not editor.visible and not editor.can_process(), "the monster side is put away")
	screen.show_monsters(true)
	_check(screen.monster_editor == editor, "the monster side is kept")


func _check_clips(id: String) -> void:
	editor.show_monster(id)
	var player: AnimationPlayer = editor.monster.animation_player
	var skeleton: Skeleton3D = editor.monster.skeleton
	var fx: Node3D = editor.monster.get_node("Model/Fx")
	var ends := skeleton.get_bone_count()
	if id in ["boar", "bear_claude"]:
		_check(editor.monster.footprint == 1, "%s takes up one cell" % id)
		for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
			var box := mesh.get_aabb()
			var size: float = editor.monster.get_node("Model").scale.x
			# Within its cell from side to side; muzzle and tail a little over its edge.
			for edge: Array in [[-box.position.x, 0.], [box.end.x, 0.], [-box.position.z, .3], [box.end.z, .3]]:
				_check(edge[0] * size <= Editor.Floor.CELL * .5 + edge[1], "%s reaches too far out of its cell, %.2f m" % [id, edge[0] * size])
	for clip: String in fx.cues: _check(player.has_animation(clip), "%s: effects for a clip it does not have, %s" % [id, clip])
	var feet := ["LeftFoot", "RightFoot"] + (["LeftHand", "RightHand"] if id in ["boar", "bear_claude", "chimera"] else [])
	for entry: Array in Editor.MONSTERS[id].attacks + Editor.REACTIONS + Editor.MOVES:
		var clip: String = entry[1]
		if not player.has_animation(clip):
			_check(id in ["goblin", "golem", "chimera"] and clip == "run", "%s has no %s" % [id, clip])
			continue
		player.play(clip, 0.)
		var length := player.get_animation(clip).length
		var before: Array[Transform3D] = []
		var first: Array[Transform3D] = []
		var low := INF
		var tip := INF
		var fastest := 0.
		var where := ""
		var sunk := ""
		var ahead := 0.
		var fine: bool = id == "goblin" and HUMAN.has(clip)
		var rate: float = FPS * 4. if fine else FPS * fx.PACE.get(id, {}).get(clip, 1.)
		if fine:
			var human: float = Sword.clips(false)[HUMAN[clip]][-1].t
			_check(absf(length - human) < .02, "%s %s: %.2fs, the human's is %.2fs" % [id, clip, length, human])
		for frame in roundi(length * rate):
			player.seek((frame + 1) / rate, true)
			var now: Array[Transform3D] = [] # the import drops keys it can nearly do without, hence the slack below
			for bone in ends: now.append(skeleton.get_bone_global_pose(bone))
			for foot: String in feet:
				var bone := skeleton.find_bone(foot)
				var height := now[bone].origin.y - skeleton.get_bone_global_rest(bone).origin.y
				if height < low: sunk = "%s at %d" % [foot, frame]
				low = minf(low, height)
			fx._follow_sword()
			if id == "goblin": tip = minf(tip, (fx.sword.transform * Vector3(0, fx.reach, 0)).y)
			for bone in before.size():
				var turn := now[bone].basis.get_rotation_quaternion().angle_to(before[bone].basis.get_rotation_quaternion())
				if turn > fastest: where = "%s at %d" % [skeleton.get_bone_name(bone), frame]
				fastest = maxf(fastest, turn)
			ahead = maxf(ahead, now[skeleton.find_bone("Hips")].origin.z)
			if first.is_empty(): first = now
			before = now
		var back := 0.
		for bone in ends: back = maxf(back, first[bone].origin.distance_to(before[bone].origin))
		print("%-7s %-16s %.2fs  foot %+.3f  tip %.3f  turn/frame %3d deg  ahead %.2f  end off %.3f" % [id, clip, length, low, tip, rad_to_deg(fastest), ahead, back])
		# The goblin's six older clips turn the legs bone by bone and are not held to the ground here.
		if clip.begins_with("attack_") or id == "boar" and clip != "death": _check(low > -.02, "%s %s: %s sinks %.3f" % [id, clip, sunk, low])
		if clip.begins_with("attack_") and id == "goblin": _check(tip > .0, "%s %s: the blade is in the ground %.3f" % [id, clip, tip])
		_check(fastest < deg_to_rad(75 if fine else 100), "%s %s: %s turns %d degrees in a frame" % [id, clip, where, rad_to_deg(fastest)])
		if clip not in ["death", "guard"]: _check(back < .012, "%s %s: does not end where it began, %.3f" % [id, clip, back])


## The bear: which paws strike, from over the head down, and when.
func _check_paws() -> void:
	var fx: Node3D = editor.monster.get_node("Model/Fx")
	var player: AnimationPlayer = editor.monster.animation_player
	var arcs: Dictionary = fx._slashes._slashes
	_check(arcs.attack.size() == 1 and arcs.attack_slam.size() == 2 and arcs.attack_double.size() == 2, "bear_claude: one slash per paw")
	_check(arcs.attack_slam[0].profile.start_time == arcs.attack_slam[1].profile.start_time, "bear_claude: the slam's paws fall together")
	_check(arcs.attack_double[0].profile.start_time + arcs.attack_double[0].profile.swing_time < arcs.attack_double[1].profile.start_time, "bear_claude: one paw after the other")
	_check(fx.roar.bursts.has("attack_skill"), "bear_claude: the roar's light")
	for clip: String in fx.BLOWS:
		for blow: Array in fx.BLOWS[clip]:
			player.play(clip, 0.)
			player.seek(fx.when(blow[1]), true)
			var paw: Vector3 = fx._place(blow[0] + "Hand").origin
			_check(paw.y > fx._place("Head").origin.y, "bear_claude %s: the %s paw starts over the head" % [clip, blow[0]])
			player.seek(fx.when(blow[2]), true)
			_check(fx._place(blow[0] + "Hand").origin.y < paw.y * .5, "bear_claude %s: the %s paw comes down" % [clip, blow[0]])


## The golem: every shockwave leaves when what sends it, raised high before, strikes the ground.
func _check_waves() -> void:
	var fx: Node3D = editor.monster.get_node("Model/Fx")
	var player: AnimationPlayer = editor.monster.animation_player
	for expected: Array in [["attack_shockwave", ["RightHand"], .5], ["attack_stomp", ["RightFoot", "RightFoot", "RightFoot"], .1]]:
		var clip: String = expected[0]
		var waves: Array = fx.cues[clip].filter(func(cue: Array) -> bool: return cue[0] == "wave")
		_check(waves.map(func(cue: Array) -> String: return cue[2]) == expected[1], "golem %s: a wave per blow" % clip)
		player.play(clip, 0.)
		for wave: Array in waves:
			var heights := []
			for early: float in [5. / FPS, 1. / FPS, 0., -1. / FPS]:
				player.seek(wave[1] - early / fx.PACE.golem[clip], true)
				heights.append(fx._place(wave[2]).origin.y)
			_check(heights[0] - heights[2] > expected[2], "golem %s: the %s comes down from high %s" % [clip, wave[2], heights])
			_check(heights[1] > heights[2] + .01 and heights[3] > heights[2] - .01, "golem %s: the wave leaves as the %s lands %s" % [clip, wave[2], heights])
	_check(fx.roar.bursts.has("attack_skill"), "golem: the skill's light")


## The chimera: each paw rakes from high on its own side down across to the other, the bite goes forward, the goat's shout and the snake's breath leave open mouths.
func _check_chimera() -> void:
	var fx: Node3D = editor.monster.get_node("Model/Fx")
	var player: AnimationPlayer = editor.monster.animation_player
	for expected: Array in [["attack", "Right"], ["attack_left", "Left"]]:
		var blow: Array = fx.blows[expected[0]][0]
		_check(fx.blows[expected[0]].size() == 1 and blow[0] == expected[1], "chimera %s: the %s paw" % expected)
		player.play(expected[0], 0.)
		player.seek(fx.at(blow[1]), true)
		var own := 1. if blow[0] == "Left" else -1.
		var from_paw: Vector3 = fx._place(blow[0] + "Hand").origin
		_check(from_paw.y > fx._place(blow[0] + "Arm").origin.y and from_paw.x * own > .2, "chimera %s: the paw is drawn out to its side, %s" % [expected[0], from_paw])
		player.seek(fx.at(blow[2]), true)
		var to_paw: Vector3 = fx._place(blow[0] + "Hand").origin
		_check(to_paw.y < from_paw.y * .5 and to_paw.x * own < 0., "chimera %s: the paw rakes down across, %s" % [expected[0], to_paw])
	_check(fx._slashes._slashes.attack_bite.size() == 2, "chimera: a slash for each jaw")
	player.play("attack_bite", 0.)
	player.seek(0., true)
	var from: float = fx._place("Head").origin.z
	player.seek(fx.at(fx.SNAP), true)
	_check(fx._place("Head").origin.z > from + .35, "chimera: the bite steps forward")
	for expected: Array in [["attack_roar", "shout", "GoatJaw"], ["attack_poison", "poison", "SnakeJaw"]]:
		var cue: Array = fx.cues[expected[0]].filter(func(c: Array) -> bool: return c[0] == expected[1])[0]
		var bone: int = editor.monster.skeleton.find_bone(expected[2])
		player.play(expected[0], 0.)
		player.seek(0., true)
		var shut: Quaternion = editor.monster.skeleton.get_bone_pose_rotation(bone)
		player.seek((cue[1] + cue[2]) * .5, true)
		_check(rad_to_deg(shut.angle_to(editor.monster.skeleton.get_bone_pose_rotation(bone))) > 10., "chimera %s: the mouth opens" % expected[0])
	_check(editor.monster.footprint == 2 and editor.monster.footprint_tail == 1, "chimera: takes up two cells across and three along")
	# Each head blinks once in its own time, the lids going all the way down and up again.
	for head in 3:
		var every: float = editor.monster.BLINK_EVERY[head]
		var blinks := 0
		var was := 0.
		for step in int(every * 3. * 120.):
			editor.monster._awake = step / 120.
			var shut: float = editor.monster.eyes_shut()[head]
			if shut > .99 and was <= .99: blinks += 1
			was = shut
		_check(blinks == 3, "chimera: head %d blinks %d times in three turns" % [head, blinks])
	_check(editor.monster._lidded.size() == 1 and editor.monster._lidded[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2] != null, "chimera: the model records its eyes")
	_check(is_equal_approx(player.get_animation("walk").length, 35. / FPS / 1.5), "chimera: its clips run at 150%%, %.3f" % player.get_animation("walk").length)
	_check(fx.roar.bursts.has("attack_skill"), "chimera: the skill's light")


func _check_controls() -> void:
	editor.show_monster("goblin")
	await _check_slashes()
	_check(not editor.move_buttons.run.visible, "the goblin offers no run")
	editor.play_once("attack_sweep")
	var player: AnimationPlayer = editor.monster.animation_player
	_check(player.current_animation == "attack_sweep", "an attack plays")
	player.seek(player.current_animation_length - .01, true)
	for i in 400:
		await process_frame
		if editor.clip == "idle": break
	_check(editor.clip == "idle" and player.current_animation == "idle", "it goes back to the move")
	editor.repeat = true
	editor.play_once("attack")
	player.seek(player.current_animation_length - .01, true)
	for i in 5: await process_frame
	_check(editor.clip == "attack", "with repeat on, the attack stays")
	editor.repeat = false
	editor.monster.set_weapon("longsword")
	editor.show_monster("boar")
	editor.show_monster("goblin")
	_check(editor.monster.weapon_id == "longsword", "what a monster holds is kept")


## The goblin's slashes: the human sword's ink and seconds, each one set off by its clip.
func _check_slashes(match_time := true) -> void:
	var player: AnimationPlayer = editor.monster.animation_player
	var slashes: Node3D = editor.monster.get_node("Model/Fx/Slashes")
	var human := Sword.slashes()
	for clip: String in slashes._slashes:
		var arcs: Array = slashes._slashes[clip]
		if match_time and HUMAN.has(clip): _check(arcs.size() == human[HUMAN[clip]].size(), "%s: as many slashes as the human's" % clip)
		for index in arcs.size():
			var profile: SwordSlashProfile = arcs[index].profile
			_check(profile.material == Sword.SLASH_ARC.material, "%s: the human sword's ink" % clip)
			if match_time and HUMAN.has(clip):
				var same: SwordSlashProfile = human[HUMAN[clip]][index]
				_check(profile.start_time == same.start_time and profile.duration() == same.duration(), "%s: slash %d in the human's time" % [clip, index])
			editor.play_once(clip)
			player.seek(profile.start_time - .01, true)
			await process_frame
			player.seek(profile.start_time + .005, true)
			await process_frame
			_check(arcs[index].playing, "%s: slash %d goes off" % [clip, index])
	editor._play("idle")


func _capture(args: Array) -> void:
	var folder: String = args[0]
	screen.show_monsters(true)
	editor = screen.monster_editor
	editor.show_monster(args[1])
	for i in 20: await process_frame
	editor._play(args[2])
	var player: AnimationPlayer = editor.monster.animation_player
	for wanted: String in args.slice(3):
		while player.is_playing() and player.current_animation == args[2] and player.current_animation_position < (float(wanted) + 1.) / FPS - .002: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s_%05.1f.png" % [folder, args[1], args[2], float(wanted)])
