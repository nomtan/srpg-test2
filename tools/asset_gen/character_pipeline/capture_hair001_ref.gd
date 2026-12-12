extends SceneTree
## hair_001 (髪型1) against its finished look (the Tripo source, assets/characters/tripo/hair/001-test): the male
## face base on each base set with hair_001, at the reference renders' angles (front, oblique, near-side).
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_hair001_ref.gd -- [out_dir]
## Image: hair001_ref.png, rows 001 / 002, columns yaw 0 / -35 / -65.

const CELL := Vector2i(400, 440)
const CROP := Vector2i(520, 572)
const VIEWS := [0.0, -35.0, -65.0]

var screen: Node3D


func _initialize() -> void:
	call_deferred("run")


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://artifacts/character_v2/hair"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load("res://samples/JRPGCharacterEdit.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	for i in 3: await process_frame
	var bases := ["001", "002"]
	var grid := Image.create(CELL.x * VIEWS.size(), CELL.y * bases.size(), false, Image.FORMAT_RGBA8)
	for row in bases.size():
		screen.set_base(bases[row])
		screen.set_sex("male")
		screen.set_hair("hair_001")
		for i in 3: await process_frame
		for column in VIEWS.size():
			grid.blit_rect(await _head_shot(VIEWS[column]), Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
	grid.save_png(_global(out_dir + "/hair001_ref.png"))
	print("CAPTURE hair001_ref.png")
	quit(0)


func _head_shot(yaw_deg: float, zoom := 1.5) -> Image:
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = false
	screen.set_framing("face")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = zoom
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.play("idle")
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head"))
	var centre: Vector3 = head.origin + Vector3.UP * 0.1 * character.head_height() * character.head_scale * character.model.scale.y
	var at: Vector2 = screen.camera.unproject_position(centre)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - CROP / 2).clamp(Vector2i.ZERO, image.get_size() - CROP)
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = true
	var region := image.get_region(Rect2i(corner, CROP))
	region.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
	return region
