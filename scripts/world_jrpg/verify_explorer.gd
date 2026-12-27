extends SceneTree
const Explorer = preload("res://scripts/world_jrpg/explorer_actor.gd")
const RunCycle = preload("res://scripts/world_jrpg/run_cycle.gd")
var failed := false

func check(condition: bool, message: String) -> void:
	if condition: print("PASS: ", message)
	else:
		failed = true
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor := Explorer.new()
	root.add_child(actor)
	actor.set_process(false)
	check(actor.use_3d and actor.model.visible and not actor.sprite.visible, "3D is default; original sprite remains available")
	check(not actor.shadow.visible, "3D: no disc under the feet")
	# The staff keeps the Body's walk and a run built from it; the greatsword brings a stance and gait of its own.
	actor.set_weapon("staff")
	check(actor.walk_clip == "walk" and actor.run_clip == "gait/run" and is_equal_approx(actor.animation_player.get_animation("gait/run").length, RunCycle.LENGTH), "Staff: run built from walk")
	check_locomotion(actor, "Staff: ")
	actor.set_weapon("greatsword")
	check(actor.idle_clip.begins_with("greatsword_gait/") and actor.walk_clip.begins_with("greatsword_gait/") and actor.run_clip.begins_with("greatsword_gait/"), "Greatsword: moves with its own stance and gait")
	check_locomotion(actor, "Greatsword: ")
	actor.free()
	var sprite_actor := Explorer.new()
	sprite_actor.use_3d = false
	root.add_child(sprite_actor)
	check(sprite_actor.sprite.visible and not sprite_actor.model.visible and not sprite_actor.animation_player.is_playing(), "Can start in original 2D mode")
	check(sprite_actor.shadow.visible, "2D: keeps the disc under the feet")
	sprite_actor.free()
	if "--capture" in OS.get_cmdline_user_args():
		await capture()
	quit(1 if failed else 0)

## Idle, walk, run and back with the current equipment, then the 2D / 3D switch.
func check_locomotion(actor: Node3D, prefix: String) -> void:
	var player: AnimationPlayer = actor.animation_player
	var idle_clip: String = actor.idle_clip
	var walk_clip: String = actor.walk_clip
	var run_clip: String = actor.run_clip
	check(player.has_animation(walk_clip) and player.has_animation(run_clip) and not player.get_animation_library("").has_animation("run"), prefix + "walk and run available without touching the Body's clips")
	var run_length := player.get_animation(run_clip).length
	actor.walking = true
	actor._process(0)
	check(player.current_animation == walk_clip, prefix + "Walking selects walk")
	actor.locomotion_speed = 3.8
	actor._process(0)
	check(is_equal_approx(player.speed_scale, 1.0), prefix + "Normal walking keeps native cadence")
	player.advance(0.2)
	player.advance(0)
	var skeleton := actor.model.find_child("Skeleton3D", true, false) as Skeleton3D
	var chest := skeleton.find_bone("mixamorig_Spine2")
	var walk_chest := skeleton.get_bone_pose_rotation(chest)
	var walk_phase := player.current_animation_position / player.current_animation_length
	actor.running = true
	actor.locomotion_speed = 16.0
	actor._process(0)
	check(player.current_animation == run_clip and is_equal_approx(player.current_animation_position / player.current_animation_length, walk_phase), prefix + "Walk to run preserves stride phase")
	check(is_equal_approx(player.speed_scale, 1.25), prefix + "Sprint cadence stays at a moderate 1.25x")
	actor.locomotion_speed = 3.8
	actor._process(0)
	var walk_rate := 1.0 / player.get_animation(walk_clip).length
	check(is_equal_approx(player.speed_scale / run_length, walk_rate), prefix + "Run starting from walking speed keeps the walk cadence")
	actor.locomotion_speed = 8.0
	actor._process(0)
	check(player.speed_scale / run_length >= walk_rate - 0.001 and player.speed_scale < 1.25, prefix + "Accelerating run quickens the cadence gradually")
	player.advance(0.4)
	player.advance(0)
	check(player.current_animation == run_clip and skeleton.get_bone_pose_rotation(chest) != walk_chest, prefix + "Running leans into the run pose")
	actor.running = false
	actor._process(0)
	check(player.current_animation == run_clip, prefix + "Slowing from a sprint keeps running until near walking speed")
	var run_phase := player.current_animation_position / player.current_animation_length
	actor.locomotion_speed = 3.8
	actor._process(0)
	check(player.current_animation == walk_clip and is_equal_approx(player.current_animation_position / player.current_animation_length, run_phase), prefix + "Run to walk preserves stride phase")
	actor.walking = false
	actor._process(0)
	player.advance(0.2)
	player.advance(0)
	check(player.current_animation == idle_clip, prefix + "Stopping returns to idle")
	check(is_equal_approx(player.speed_scale, 1.0), prefix + "Stopping resets playback speed")
	actor.world_facing = Vector3.FORWARD
	actor._process(0)
	check((actor.model.basis * Vector3.RIGHT).is_equal_approx(Vector3.FORWARD), prefix + "3D model faces world movement direction")
	var location := actor.position
	actor.set_3d_enabled(false)
	check(actor.sprite.visible and not actor.model.visible and actor.position == location, prefix + "2D switch preserves gameplay position")
	actor.walking = true
	actor.running = true
	actor.set_3d_enabled(true)
	check(actor.model.visible and not actor.sprite.visible and player.current_animation == run_clip, prefix + "Returning to 3D restores current locomotion")
	actor.walking = false
	actor.running = false
	actor.locomotion_speed = -1.0
	actor.world_facing = Vector3.ZERO
	actor._process(0)

func capture() -> void:
	root.size = Vector2i(1200, 700)
	var scene := Node3D.new()
	root.add_child(scene)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("c6d7e0")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.7
	scene.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, -30, 0)
	light.light_energy = 1.3
	light.shadow_enabled = true
	scene.add_child(light)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10
	camera.position = Vector3(5, 4, 9)
	camera.look_at(Vector3(0, 1, 0))
	for i in 4:
		var sample := Explorer.new()
		scene.add_child(sample)
		sample.set_process(false)
		sample.position.x = (i - 1.5) * 2.3
		sample.walking = i in [1, 2]
		sample.running = i == 2
		sample.world_facing = Vector3(0, 0, 1)
		sample._process(0)
		sample.animation_player.play([sample.idle_clip, sample.walk_clip, sample.run_clip, sample.idle_clip][i], 0)
		sample.animation_player.seek(0.15, true)
		sample.animation_player.pause()
		if i == 3: sample.set_3d_enabled(false)
		var label := Label3D.new()
		label.text = ["IDLE", "WALK", "RUN", "2D"][i]
		label.position = sample.position + Vector3(0, 2.8, 0)
		label.font_size = 50
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		scene.add_child(label)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://assets/world_jrpg/explorer_preview.png")
	scene.queue_free()
	await process_frame
