extends SceneTree
## Character v2 Step 1 captures from scenes/dev/character_v2_head_ratio_test.tscn.
## Needs a renderer (not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_character_v2.gd -- [out_dir]
## Images (default artifacts/character_v2/step1):
##   ratio{5,6,7}_{front,side}_idle.png     the base body + head at 5 / 6 / 7 heads, idle
##   ratio6_{front,side}_walk.png            6 heads, a walk pose (mid stride)
##   ratio6_battle_idle.png                  6 heads from the battle camera
##   neck_scale{0.80,1.25,1.45,1.62}_{front,side}_{idle,run}.png   the seam close up at those head scales
##   head_<id>_ratio6_{front,side}.png       each head on the base body at 6 heads

const SCENE := "res://scenes/dev/character_v2_head_ratio_test.tscn"

var failures := 0
var test: Node3D


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://artifacts/character_v2/step1"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	DisplayServer.window_set_size(Vector2i(720, 960))
	root.size = Vector2i(720, 960)
	test = (load(SCENE) as PackedScene).instantiate()
	root.add_child(test)
	await create_timer(1.0).timeout
	var character: Node3D = test.character
	var skeleton: Skeleton3D = character.skeleton
	check(skeleton != null and skeleton.find_bone("head") >= 0 and skeleton.find_bone("mixamorig_Neck") >= 0, "the body's skeleton has head and neck bones")
	for bone: String in ["Tail1", "Tail2", "Tail3", "WingL", "WingR", "HornSocket", "Cape1", "Tabard2"]:
		check(skeleton.find_bone(bone) >= 0, "bone " + bone)
	check(character.head_mesh.get_parent() == skeleton and character.head_mesh.get_node(character.head_mesh.skeleton) == skeleton, "the head's mesh is on the body's skeleton")
	check(skeleton.get_children().any(func(node: Node) -> bool: return node.name == "ForearmTwist"), "the forearm twist runs")
	print("bind report ", character.bind_report)
	var expected := HeadScale.scale_for_ratio(6.0, character.body_chin_z(), character.head_height())
	test.set_ratio(6.0)
	check(absf(character.head_scale - expected) < 1e-4, "6 heads -> head scale %.3f" % character.head_scale)
	for layer in test.find_children("*", "CanvasLayer", true, false): layer.visible = false

	for ratio: float in [5.0, 6.0, 7.0]:
		test.set_ratio(ratio)
		await _pose("idle", 0.0)
		for view: String in ["front", "side"]:
			await _shot(out_dir, "ratio%d_%s_idle.png" % [int(ratio), view], view)
		print("ratio %.1f: head scale %.3f, height %.3f" % [ratio, character.head_scale, character.standing_height()])
	test.set_ratio(6.0)
	await _shot(out_dir, "ratio6_battle_idle.png", "battle")
	await _pose("walk", 0.3)
	for view: String in ["front", "side"]:
		await _shot(out_dir, "ratio6_%s_walk.png" % view, view)
	# 0.8-1.25 is the range to hold; 1.45 and 1.62 (about 5.5 and 5 heads on this body) show where it goes.
	for head_scale: float in [0.8, 1.25, 1.45, 1.62]:
		test.set_head_scale(head_scale)
		for clip: Array in [["idle", 0.0], ["run", 0.35]]:
			await _pose(clip[0], clip[1])
			await _shot(out_dir, "neck_scale%.2f_front_%s.png" % [head_scale, clip[0]], "neck")
			await _shot(out_dir, "neck_scale%.2f_side_%s.png" % [head_scale, clip[0]], "neck_side")
	for id: String in character.available_heads():
		if id == character.body_id: continue
		test.set_head(id)
		test.set_ratio(6.0)
		await _pose("idle", 0.0)
		check(character.head_id == id and character.head_mesh.get_parent() == skeleton, "head " + id + " is on the body")
		for view: String in ["front", "side"]:
			await _shot(out_dir, "head_%s_ratio6_%s.png" % [id, view], view)
		await _pose("walk", 0.3)
		await _shot(out_dir, "head_%s_neck_side_walk.png" % id, "neck_side")
	print("bind report ", character.bind_report)
	print("CHARACTER_V2_CAPTURE failures=", failures)
	quit(1 if failures > 0 else 0)


const HeadScale := preload("res://scripts/character/v2/head_scale_modifier.gd")


## Holds a clip at a fraction of its length.
func _pose(clip: String, at: float) -> void:
	var player: AnimationPlayer = test.character.animation_player
	# Speed 0 instead of pause(): a paused player switched to another clip leaves the rest pose.
	player.play(clip, 0.0, 0.0)
	player.seek(player.get_animation(clip).length * at, true)
	await process_frame
	await process_frame
	var bone: int = test.character.skeleton.find_bone("mixamorig_LeftUpLeg")
	print("pose %s@%.2f: left thigh %s" % [clip, at, test.character.skeleton.get_bone_pose_rotation(bone)])


func _shot(out_dir: String, file: String, view: String) -> void:
	test.set_camera(view)
	await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir + "/" + file
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path) if path.begins_with("res://") else path)
	print("CAPTURE ", path)
