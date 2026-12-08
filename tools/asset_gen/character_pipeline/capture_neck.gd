extends SceneTree
## The neck of samples/JRPGCharacterEdit.tscn seen from behind and the side, and its silhouette width measured
## row by row (needs a renderer, not --headless):
##   godot --path . --script res://tools/asset_gen/character_pipeline/capture_neck.gd -- [out_dir]
## Images (default artifacts/character_v2/neck): neck_{male,female}.png  rows: head ratios; columns: back, side.
## Prints NECK <sex> <ratio> back: the silhouette's width (px) down the neck to the shirt, and checks it never
## grows and shrinks again (no bulge) between the head and the shoulders.

const SCENE := "res://samples/JRPGCharacterEdit.tscn"
const CELL := Vector2i(360, 360)
const RATIOS := [5.0, 6.0, 7.5]
const BACKGROUND := Color(0.20, 0.22, 0.27)
const BULGE_PX := 3.0
## A row this many times wider than the narrowest above it is the shoulders.
const SHOULDER := 1.6

var failures := 0
var screen: Node3D
var out_dir := ""


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok: failures += 1


func run() -> void:
	var args := OS.get_cmdline_user_args()
	out_dir = args[0] if args.size() > 0 else "res://artifacts/character_v2/neck"
	DirAccess.make_dir_recursive_absolute(_global(out_dir))
	DisplayServer.window_set_size(Vector2i(1280, 800))
	root.size = Vector2i(1280, 800)
	screen = (load(SCENE) as PackedScene).instantiate()
	screen.auto_blink = false
	root.add_child(screen)
	await create_timer(1.0).timeout
	for layer in screen.find_children("*", "CanvasLayer", true, false): layer.visible = false

	for sex: String in ["male", "female"]:
		screen.set_sex(sex)
		var grid := Image.create(CELL.x * 2, CELL.y * RATIOS.size(), false, Image.FORMAT_RGBA8)
		for row in RATIOS.size():
			screen.set_value("head_ratio", RATIOS[row])
			for column in 2:
				var shot := await _neck_shot(180.0 if column == 0 else -90.0)
				grid.blit_rect(shot, Rect2i(Vector2i.ZERO, CELL), Vector2i(column * CELL.x, row * CELL.y))
				if column == 0: _measure(shot, "%s %.1f back" % [sex, RATIOS[row]])
		grid.save_png(_global(out_dir + "/neck_%s.png" % sex))
		print("CAPTURE neck_%s.png" % sex)
	print("RESULT %s (%d failures)" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures else 0)


## The silhouette's width per row (from the middle column out to the background on both sides). A bulge: a
## row wider than both the narrowest row above it and the narrowest row below it (between the head and the
## shoulders, which are wider), by more than BULGE_PX. The rows down to the shoulders (SHOULDER) or the shirt
## (the first row whose middle pixel is not skin-coloured), whichever comes first.
func _measure(image: Image, what: String) -> void:
	var middle := image.get_width() / 2
	var rows: Array[int] = []
	var widths: Array[float] = []
	for y in range(int(image.get_height() * 0.2), image.get_height()):
		var centre := image.get_pixel(middle, y)
		if centre.r < 0.5: break  # the shirt
		var right := 0
		while middle + right < image.get_width() and not _is_background(image.get_pixel(middle + right, y)): right += 1
		var left := 0
		while middle - left >= 0 and not _is_background(image.get_pixel(middle - left, y)): left += 1
		# the shoulders (much wider than the neck's narrowest so far): the neck ends
		if not widths.is_empty() and left + right > SHOULDER * widths.min(): break
		rows.append(y)
		widths.append(float(left + right))
	var n := widths.size()
	var below: Array[float] = []
	below.resize(n)
	var lowest := INF
	for i in range(n - 1, -1, -1):
		lowest = minf(lowest, widths[i])
		below[i] = lowest
	var above := INF
	var bulge := 0.0
	var at := -1
	for i in n:
		above = minf(above, widths[i])
		var excess := minf(widths[i] - above, widths[i] - below[i])
		if excess > bulge:
			bulge = excess
			at = rows[i]
	var text := ""
	for i in range(0, n, 8): text += " %d" % widths[i]
	print("NECK %s:%s" % [what, text])
	check(bulge <= BULGE_PX, "%s: no bulge down the neck (largest %.0f px at row %d)" % [what, bulge, at])


func _is_background(color: Color) -> bool:
	return absf(color.r - BACKGROUND.r) + absf(color.g - BACKGROUND.g) + absf(color.b - BACKGROUND.b) < 0.06


func _neck_shot(yaw_deg: float) -> Image:
	screen.set_framing("upper")
	screen.yaw = deg_to_rad(yaw_deg)
	screen.zoom = 0.75
	var player: AnimationPlayer = screen.character.animation_player
	if player != null:
		player.seek(0.0, true)
		player.pause()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var character: Node3D = screen.character
	var skeleton: Skeleton3D = character.skeleton
	var neck := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("mixamorig_Neck"))
	var at: Vector2 = screen.camera.unproject_position(neck.origin + Vector3.UP * 0.03 * character.model.scale.y)
	var image := root.get_texture().get_image()
	var crop := Vector2i(360, 360)
	var corner := (Vector2i(at) - crop / 2).clamp(Vector2i.ZERO, image.get_size() - crop)
	return image.get_region(Rect2i(corner, crop))


func _global(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") else path
