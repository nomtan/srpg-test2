extends SceneTree
## The male face's side profile (forehead, nose, mouth, chin, neck) in samples/JRPGCharacterEdit.tscn, facing left
## as the profile reference does (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_profile.gd -- [out_dir] [sex]
## Images (default artifacts/character_v2/profile): profile_<sex>.png  columns: no hair, hair_001; rows: the side, then
## three-quarter (no hair) and front (hair_001).

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const CELL := Vector2i(560, 640)
const HAIRS := ["", "hair_001"]

var screen: Node3D


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "res://artifacts/character_v2/profile"
	var sex: String = args[1] if args.size() > 1 else "male"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 1000))
	root.size = Vector2i(1280, 1000)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = false
	screen.set_sex(sex)
	screen.set_value("head_ratio", 6.0)
	var grid := Image.create(CELL.x * HAIRS.size(), CELL.y * 2, false, Image.FORMAT_RGBA8)
	for row in 2:
		for column in HAIRS.size():
			screen.set_hair(HAIRS[column])
			var shot := await _shot(-90.0 if row == 0 else (-35.0 if column == 0 else 0.0))
			grid.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
	grid.save_png(_global(out_dir + "/profile_%s.png" % sex))
	print("CAPTURE profile_%s.png" % sex)
	quit(0)


## The head turned by yaw_deg (-90: its left side, the face looking left in the image), framed on the Head bone.
func _shot(yaw_deg: float) -> Image:
	screen.set_framing("upper")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = 0.7
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.seek(0.0, true)
		player.pause()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("head"))
	var at: Vector2 = screen.camera.unproject_position(head.origin)
	var image := root.get_texture().get_image()
	var corner := (Vector2i(at) - Vector2i(CELL.x * 2 / 3, CELL.y * 3 / 5)).clamp(Vector2i.ZERO, image.get_size() - CELL)
	return image.get_region(Rect2i(corner, CELL))


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
