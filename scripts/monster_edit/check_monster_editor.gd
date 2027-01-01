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
	await _check_orcs()
	editor.show_monster("golem")
	_check_waves()
	editor.show_monster("chimera")
	_check_chimera()
	await _check_slashes(false)
	editor.show_monster("zaifer")
	await _check_zaifer()
	await _check_slashes(false)
	editor.show_monster("zaifer2")
	_check_zaifer2()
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
			placed.append_array(sample.get_node_property_value(0, index).map(func(scene: PackedScene) -> String: return scene.resource_path))
		if sample.get_node_property_name(0, index) == &"field_boss": placed.append(sample.get_node_property_value(0, index).resource_path)
	for id: String in Editor.MONSTERS: _check(Editor.MONSTERS[id].scene in placed, "%s is not in JRPGWorldSample2's field_enemies or its field_boss" % id)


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
	if id == "zaifer2": feet = [] # it has none; its arms are held to the ground in _check_zaifer2
	var clips: Array[String] = []
	for stance: String in Editor.MONSTERS[id].get("stances", {"": ""}):
		for entry: Array in Editor.MONSTERS[id].attacks + Editor.REACTIONS + Editor.MOVES: clips.append(entry[1] + ("" if stance.is_empty() else "_" + stance))
	for clip in clips:
		if not player.has_animation(clip):
			_check((id in ["goblin", "golem", "chimera", "zaifer"] or id.begins_with("orc_")) and clip.begins_with("run") or id == "zaifer2" and clip in ["walk", "run"], "%s has no %s" % [id, clip])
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
		var human_time: bool = id == "goblin" and HUMAN.has(clip)
		var fine: bool = human_time or id == "zaifer" and clip.begins_with("attack") or id == "zaifer2"
		var rate: float = FPS * 4. if fine else FPS * fx.PACE.get(id, {}).get(clip, 1.)
		if human_time:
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
			if id in ["goblin", "zaifer"]: tip = minf(tip, (fx.sword.transform * Vector3(0, fx.reach, 0)).y)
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
		if (clip.begins_with("attack_") and id == "goblin") or id == "zaifer": _check(tip > -.01, "%s %s: the blade is in the ground %.3f" % [id, clip, tip])
		_check(fastest < deg_to_rad(75 if fine else 100), "%s %s: %s turns %d degrees in a frame" % [id, clip, where, rad_to_deg(fastest)])
		if not clip.begins_with("death") and not clip.begins_with("guard"): _check(back < .012, "%s %s: does not end where it began, %.3f" % [id, clip, back])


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


## The orcs: one race under one heading, one skeleton, every weapon in every hand.
func _check_orcs() -> void:
	var race := Editor.MONSTERS.keys().filter(func(id: String) -> bool: return Editor.MONSTERS[id].get("race", "") == "オーク族")
	_check(race.map(func(id: String) -> String: return Editor.MONSTERS[id].label) == ["魔術師", "戦士１", "戦士２", "戦士３", "戦士４"], "the orcs in the list, %s" % [race])
	var bones := []
	for id: String in race:
		editor.show_monster(id)
		if id == "orc_mage": _check_orc_mage()
		else: await _check_orc_warrior(id)
		_check_orc_face(id)
		var skeleton: Skeleton3D = editor.monster.skeleton
		var own := range(skeleton.get_bone_count()).map(func(bone: int) -> String: return skeleton.get_bone_name(bone))
		if bones.is_empty(): bones = own
		_check(own == bones, "%s: has the skeleton of its race" % id)
		var fx: Node3D = editor.monster.get_node("Model/Fx")
		var held: String = editor.monster.weapon_id
		for weapon: String in Editor.ORC_WEAPONS:
			editor.monster.set_weapon(weapon)
			await process_frame # the old one goes
			fx._follow_sword()
			_check(fx.reach > .3 if weapon != "none" else fx.reach < .2, "%s: holds %s, %.2f" % [id, weapon, fx.reach])
		editor.monster.set_weapon(held)
		await process_frame


## A warrior: the blow comes down ahead, the sweep crosses from his right to his left, the slam falls from over his head onto the
## ground where the wave leaves, and with any of the weapons nothing else goes into the ground.
func _check_orc_warrior(id: String) -> void:
	var monster: Node3D = editor.monster
	var fx: Node3D = monster.get_node("Model/Fx")
	var player: AnimationPlayer = monster.animation_player
	var own: String = monster.weapon_id
	var head := func(clip: String, time: float, along := 1.) -> Vector3:
		player.play(clip, 0.)
		player.seek(time, true)
		fx._follow_sword()
		return fx.sword.transform * Vector3(0, fx.reach * along, 0)
	for stance: String in Editor.MONSTERS[id].stances:
		var suffix := "" if stance.is_empty() else "_" + stance
		editor.play_move("idle")
		editor.take_stance(stance)
		_check(player.current_animation == "idle" + suffix, "%s: stands in the stance picked, %s" % [id, player.current_animation])
		var rest: Vector3 = head.call("idle" + suffix, 0., 0.)
		if stance == "shoulder":
			var way: Vector3 = (head.call("idle" + suffix, 0.) - rest).normalized()
			var shoulder: Vector3 = fx._place("RightArm").origin
			var over := rest + way * ((shoulder.z - rest.z) / way.z)
			_check(way.z < -.6 and way.y > .2 and over.y > shoulder.y and over.y < shoulder.y + .2, "%s: the weapon lies on the shoulder %s, not at %s" % [id, shoulder, over])
		for entry: Array in Editor.MONSTERS[id].attacks + Editor.REACTIONS:
			_check(head.call(entry[1] + suffix, 0., 0.).distance_to(rest) < .03, "%s: %s%s starts from the stance" % [id, entry[1], suffix])
		var drawn: Vector3 = head.call("attack" + suffix, fx.when(14))
		var struck: Vector3 = head.call("attack" + suffix, fx.when(20))
		_check(drawn.y > .8 and drawn.z < .05 and struck.z > .5 and struck.y < .5, "%s attack%s: from over the shoulder %s down ahead %s" % [id, suffix, drawn, struck])
		var right: Vector3 = head.call("attack_sweep" + suffix, fx.when(16))
		var middle: Vector3 = head.call("attack_sweep" + suffix, fx.when(20))
		var left: Vector3 = head.call("attack_sweep" + suffix, fx.when(23))
		_check(right.x < -.35 and left.x > .35 and middle.z > .5 and absf(middle.y - left.y) < .25, "%s attack_sweep%s: across from %s by %s to %s" % [id, suffix, right, middle, left])
		_check(fx.roar.bursts.has("attack_skill" + suffix), "%s: the skill's light" % id)
		var wave: Array = fx.cues["attack_slam" + suffix].filter(func(cue: Array) -> bool: return cue[0] == "wave")[0]
		for weapon: String in ["orc_hammer", "orc_club", "orc_axe"]:
			monster.set_weapon(weapon)
			await process_frame
			fx._follow_sword()
			var high: Vector3 = head.call("attack_slam" + suffix, fx.when(20))
			var low: Vector3 = head.call("attack_slam" + suffix, wave[1])
			_check(high.y > 1. and low.y < .16 and low.y > -.10 and low.z > .4, "%s attack_slam%s: %s from over his head %s onto the ground %s" % [id, suffix, weapon, high, low])
			for clip: String in ["idle", "walk", "attack", "attack_sweep", "attack_slam", "attack_skill", "guard", "hit", "death"]:
				var least := INF
				var at := 0.
				for frame in int(player.get_animation(clip + suffix).length * FPS):
					for along: float in [-.2, .85]:
						var y: float = head.call(clip + suffix, frame / FPS, along).y
						if y < least: at = frame
						least = minf(least, y)
				_check(least > -.05, "%s %s%s: %s is in the ground at %d, %.3f" % [id, clip, suffix, weapon, at, least])
		monster.set_weapon(own)
		await process_frame


## Both eyes are drawn on him, blink at once, and he has his two tusks.
func _check_orc_face(id: String) -> void:
	var monster: Node3D = editor.monster
	editor.take_stance("")
	editor.play_move("idle")
	var blinks := 0
	var was := 0.
	for step in int(monster.BLINK_EVERY[0] * 3. * 120.):
		monster._awake = step / 120.
		var shut: float = monster.eyes_shut()[0]
		if shut > .99 and was <= .99: blinks += 1
		was = shut
	_check(blinks == 3, "%s: blinks %d times in three turns" % [id, blinks])
	var eyes := [0, 0]
	var tusks := [0, 0]
	for mesh: MeshInstance3D in monster._lidded:
		var arrays := mesh.mesh.surface_get_arrays(0)
		if arrays[Mesh.ARRAY_TEX_UV2] == null: continue
		for index in arrays[Mesh.ARRAY_TEX_UV2].size():
			# The skin round each eye, and the tusks, as orc_face.gdshaderinc finds them (enemy_orc_face.py).
			var at: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][index]
			var side := 0 if arrays[Mesh.ARRAY_VERTEX][index].x < 0. else 1
			if at.x > 180.: tusks[side] += 1
			elif at.x > 140. and Vector2(absf(at.x - 160.), 1. - at.y).distance_to(Vector2(.0755, .028) * 50.) < 2.5: eyes[side] += 1
	_check(eyes[0] > 10 and eyes[1] > 10, "%s: the model records both his eyes, %s" % [id, eyes])
	_check(tusks[0] > 100 and tusks[0] == tusks[1], "%s: has two tusks, %s" % [id, tusks])


## The orc mage: in every stance the staff comes down ahead from over the shoulder, its foot strikes the ground for the curse,
## it stays out of the ground elsewhere, and the fire burns over the palm until it is thrown ahead.
func _check_orc_mage() -> void:
	var monster: Node3D = editor.monster
	var fx: Node3D = monster.get_node("Model/Fx")
	var player: AnimationPlayer = monster.animation_player
	_check(monster.weapon_id == "orc_staff" and fx.reach > .5, "orc_mage: holds his staff")
	var staff := func(clip: String, time: float, along: float) -> Vector3:
		player.play(clip, 0.)
		player.seek(time, true)
		fx._follow_sword()
		return fx.sword.transform * Vector3(0, along, 0)
	for stance: String in Editor.MONSTERS.orc_mage.stances:
		var suffix := "" if stance.is_empty() else "_" + stance
		editor.play_move("idle")
		editor.take_stance(stance)
		_check(player.current_animation == "idle" + suffix, "orc_mage: stands in the stance picked, %s" % player.current_animation)
		for clip: String in ["idle", "walk"]: _check(player.get_animation(clip + suffix).loop_mode == Animation.LOOP_LINEAR, "orc_mage: %s%s goes on" % [clip, suffix])
		var grip: Vector3 = staff.call("idle" + suffix, 0., 0.)
		var way: Vector3 = (staff.call("idle" + suffix, 0., 1.) - grip).normalized()
		match stance:
			"": _check(way.y > .95 and absf(way.z) < .1, "orc_mage: the staff stands upright, %s" % way)
			"tilt": _check(way.y > .85 and way.z > .2 and way.z < .5, "orc_mage: the staff leans a little ahead, %s" % way)
			"shoulder":
				var shoulder: Vector3 = fx._place("RightArm").origin
				var over := grip + way * ((shoulder.z - grip.z) / way.z)
				_check(way.z < -.7 and way.y > .2, "orc_mage: the staff lies back over the shoulder, %s" % way)
				_check(over.y > shoulder.y and over.y < shoulder.y + .2 and absf(over.x - shoulder.x) < .17, "orc_mage: it lies on the shoulder %s, not at %s" % [shoulder, over])
		for entry: Array in Editor.MONSTERS.orc_mage.attacks + Editor.REACTIONS:
			editor.play_once(entry[1])
			_check(player.current_animation == entry[1] + suffix, "orc_mage: %s in the stance, %s" % [entry[1], player.current_animation])
			_check(staff.call(entry[1] + suffix, 0., 0.).distance_to(grip) < .03, "orc_mage: %s%s starts from the stance" % [entry[1], suffix])
		var drawn: Vector3 = staff.call("attack" + suffix, fx.when(14), fx.reach)
		var struck: Vector3 = staff.call("attack" + suffix, fx.when(20), fx.reach)
		_check(drawn.y > .8 and drawn.z < 0. and struck.z > .6 and struck.y < .5, "orc_mage attack%s: from over the shoulder %s down ahead %s" % [suffix, drawn, struck])
		var blow: Array = fx.cues["attack" + suffix].filter(func(cue: Array) -> bool: return cue[0] == "hit")[0]
		_check((fx._place(blow[2]).origin + blow[3]).distance_to(fx.sword.transform * Vector3(0, fx.reach * .75, 0)) < .2, "orc_mage attack%s: the hit shows at the skull" % suffix)
		var high: Vector3 = staff.call("attack_curse" + suffix, fx.when(20), -.48)
		var low: Vector3 = staff.call("attack_curse" + suffix, fx.when(23), -.48)
		_check(high.y > .1 and low.y < .03, "orc_mage attack_curse%s: the staff's foot comes down on the ground, %.3f to %.3f" % [suffix, high.y, low.y])
		for clip: String in ["idle", "walk", "attack", "attack_fire", "attack_curse", "attack_skill", "guard", "hit", "death"]:
			var least := INF
			var at := 0.
			for frame in int(player.get_animation(clip + suffix).length * FPS):
				for along: float in [-.48, fx.reach * .8]:
					var y: float = staff.call(clip + suffix, frame / FPS, along).y
					if y < least: at = frame
					least = minf(least, y)
			_check(least > -.05, "orc_mage %s%s: the staff is in the ground at %d, %.3f" % [clip, suffix, at, least])
		_check(fx.palm_size("idle" + suffix, 0.) == 1. and fx.palm_size("attack_fire" + suffix, fx.when(25)) > 2. and fx.palm_size("attack_fire" + suffix, fx.when(30)) == 0., "orc_mage: the fire swells in the palm and leaves it")
		player.play("attack_fire" + suffix, 0.)
		player.seek(fx.when(27), true)
		_check(fx.palm().z > .25, "orc_mage attack_fire%s: the palm is pushed out ahead, %s" % [suffix, fx.palm()])
		_check(fx.roar.bursts.has("attack_skill" + suffix), "orc_mage: the skill's light")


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


## Zaifer: the stances, that every clip begins and ends in the one he is in, which way each cut and thrust goes, and the skills' light.
func _check_zaifer() -> void:
	var fx: Node3D = editor.monster.get_node("Model/Fx")
	var player: AnimationPlayer = editor.monster.animation_player
	var skeleton: Skeleton3D = editor.monster.skeleton
	var hand := skeleton.find_bone("RightHand")
	_check(editor.monster.footprint == 2 and editor.monster.footprint_tail == 0, "zaifer: takes up two by two cells")
	_check(editor.monster.weapon_id == "zaifer_sword" and fx.reach > .5, "zaifer: holds his sword")
	for stance: String in ["", "shoulder"]:
		editor.play_move("idle")
		editor.take_stance(stance)
		var suffix := "" if stance.is_empty() else "_" + stance
		_check(player.current_animation == "idle" + suffix, "zaifer: stands in the stance picked, %s" % player.current_animation)
		player.play("idle" + suffix, 0.) # without what is left of the pose before
		player.seek(0., true)
		fx._follow_sword()
		var held := skeleton.get_bone_global_pose(hand).origin
		var point: Vector3 = fx.sword.basis.y.normalized()
		var edge: Vector3 = fx.sword.basis.x.normalized() # the bellied side
		if stance.is_empty():
			_check(point.z > .8, "zaifer: the sword points ahead, %s" % point)
			_check(edge.y < -.8, "zaifer: its edge is below, %s" % edge)
		else:
			_check(edge.y > .8, "zaifer: its back is on the shoulder, %s" % edge)
			_check(fx._place("LeftFoot").origin.z > fx._place("RightFoot").origin.z + .15 and fx._place("LeftArm").origin.z > fx._place("RightArm").origin.z + .1, "zaifer: stands left side on")
			_check(point.z < -.8 and point.y > .1, "zaifer: the sword lies back over the shoulder, %s" % point)
			var shoulder: Vector3 = fx._place("RightArm").origin
			var over: Vector3 = fx.sword.transform * Vector3(0, (fx.sword.position.z - shoulder.z) / -point.z, 0)
			_check(over.y > shoulder.y and over.y < shoulder.y + .2 and absf(over.x - shoulder.x) < .09, "zaifer: it lies on the shoulder %s, not at %s" % [shoulder, over])
		for entry: Array in Editor.MONSTERS.zaifer.attacks + Editor.REACTIONS:
			editor.play_once(entry[1])
			_check(player.current_animation == entry[1] + suffix, "zaifer: %s in the stance, %s" % [entry[1], player.current_animation])
			player.play(entry[1] + suffix, 0.)
			player.seek(0., true)
			_check(skeleton.get_bone_global_pose(hand).origin.distance_to(held) < .02, "zaifer: %s%s starts from the stance" % [entry[1], suffix])
		editor.play_move("walk")
		_check(player.current_animation == "walk" + suffix and player.get_animation("walk" + suffix).loop_mode == Animation.LOOP_LINEAR, "zaifer: walks in the stance")
		for clip: String in fx.CUTS:
			for index: int in fx.CUTS[clip].size():
				var sides := []
				for time: float in fx.CUTS[clip][index]:
					fx._show(clip + suffix, fx.at(time))
					sides.append((fx.sword.transform * Vector3(0, fx.reach, 0)).x)
				var way := 1. if index == 0 else -1.
				_check(sides[0] * way < -.3 and sides[1] * way > .3, "zaifer %s: cut %d goes across, %s" % [clip, index, sides])
		var out := []
		for thrust: Array in fx.THRUSTS.attack_thrust:
			fx._show("attack_thrust" + suffix, fx.at(thrust[0]))
			out.append((fx.sword.transform * Vector3(0, fx.reach, 0)).z)
			_check(fx.sword.basis.y.normalized().z > .85, "zaifer: a thrust goes ahead")
			fx._show("attack_thrust" + suffix, fx.at(thrust[0] - .10))
			_check((fx.sword.transform * Vector3(0, fx.reach, 0)).z < out[-1] - .25, "zaifer: a thrust comes from drawn back")
		_check(out.size() == 3 and out[2] > out[0] and out[2] > out[1], "zaifer: the third thrust reaches furthest, %s" % [out])
		_check(fx.roar.bursts.has("attack_skill" + suffix) and fx.roar.bursts.has("attack_skill2" + suffix), "zaifer: the skills' light")
	editor.take_stance("")
	editor.play_move("idle")


## Zaifer's second form: ten cells across, no walk; each arm sweeps its own half of the ground before it, from the side to the
## middle line, and the beam goes straight ahead from the mouth while the jaws gape.
func _check_zaifer2() -> void:
	var monster: Node3D = editor.monster
	var fx: Node3D = monster.get_node("Model/Fx")
	var size: float = monster.get_node("Model").scale.x
	var cell: float = Editor.Floor.CELL
	_check(monster.footprint == 10 and monster.rooted, "zaifer2: rooted in ten by ten cells")
	_check(not editor.move_buttons.walk.visible and not editor.move_buttons.run.visible, "zaifer2: offers no walk and no run")
	fx._show("idle", 0.)
	var tips := [fx.point("Right") * size, fx.point("Left") * size]
	for tip: Vector3 in tips:
		_check(absf(tip.x) > 3.5 * cell and absf(tip.x) < 5. * cell and tip.z < 5.5 * cell and absf(tip.y) < .3, "zaifer2: leans on the ground within its cells, %s" % tip)
	for clip: String in fx.SWEEPS:
		var side: String = fx.SWEEPS[clip][0]
		var way := -1. if side == "Right" else 1.
		var far := 0.
		var last := INF
		var turned := 0.
		for k in 21:
			fx._show(clip, fx.at(lerpf(fx.SWEEPS[clip][1], fx.SWEEPS[clip][2], k / 20.)))
			var tip: Vector3 = fx.point(side) * size
			far = maxf(far, tip.x * way)
			turned = maxf(turned, tip.x * way - last)
			last = tip.x * way
			_check(tip.y > -.2, "zaifer2 %s: the point is in the ground, %s" % [clip, tip])
			if k > 5: _check(tip.y < 1.2, "zaifer2 %s: passes over what it should strike, %s" % [clip, tip])
			_check(tip.x * way > -1., "zaifer2 %s: goes over the middle line, %s" % [clip, tip])
		_check(far > 7. * cell and last < 1. and turned < 1., "zaifer2 %s: from its side to the middle, %.1f to %.1f m" % [clip, far, last])
		_check(fx.cues[clip].size() >= 6, "zaifer2 %s: tears the ground up" % clip)
	fx._show("attack_beam", fx.at(fx.FIRE + .1))
	var mouth: Vector3 = fx._mouth() * size
	_check(absf(mouth.x) < .5 and mouth.y > 1.5 and mouth.y < 6. and mouth.z > 4., "zaifer2: the beam leaves the mouth, %s" % mouth)
	_check(fx.BEAM * size > 10. * cell, "zaifer2: the beam is ten cells long")
	editor.play_move("idle")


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
	editor.show_monster(args[1].get_slice(":", 0))
	# monster:stance for one of its stances.
	if args[1].contains(":"): editor.take_stance(args[1].get_slice(":", 1))
	for i in 20: await process_frame
	editor._play(args[2])
	var player: AnimationPlayer = editor.monster.animation_player
	for wanted: String in args.slice(3):
		while player.is_playing() and player.current_animation == editor.monster.in_stance(args[2]) and player.current_animation_position < (float(wanted) + 1.) / FPS - .002: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s_%05.1f.png" % [folder, args[1].replace(":", "_"), args[2], float(wanted)])
