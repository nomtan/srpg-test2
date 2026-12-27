extends SceneTree
## godot --headless --path . --script scripts/character_edit/check_mini_arm_grip.gd
## Omit --headless to also compare rendered palm/glove silhouettes relative to the held model.
## Check that the mini editor's drawn equipment and posed mesh agree about the grip at both slider limits.

const MiniEditor := preload("res://scripts/character_edit/mini_editor.gd")
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")

var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func _run() -> void:
	var editor: MiniEditor = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(editor)
	editor.set_process(false)
	var rig := editor.combat
	for kind: String in ["sword_only", "dual_daggers", "greatsword"]:
		var weapon: int = editor.Reference.MINI_WEAPONS.keys().find(kind)
		_check(weapon >= 0, "Missing editor weapon: "+kind)
		if weapon < 0: continue
		editor._change("weapon", weapon)
		for length_ratio: float in [.8, 1., 1.5]:
			editor._change("arms", length_ratio)
			# Keep the same animation sample while sweeping width independently.
			rig.animate(.3, .4, 0)
			var pose := rig.output.duplicate()
			var control_grips := {}
			for width: float in [1., .8, 1.5]:
				editor._change("arm_width", width)
				rig._apply(pose.duplicate())
				var mat := editor.materials[0]
				var landmarks: Vector3 = mat.get_shader_parameter("arm_landmarks")
				_check(is_equal_approx(mat.get_shader_parameter("arms"), length_ratio), "Reach control changed")
				_check(is_equal_approx(mat.get_shader_parameter("arm_width"), width), "Width control changed")
				for side: String in ["R", "L"]:
					var suffix := "_"+side.to_lower()
					var axis := Vector3(-1. if side == "R" else 1., -1., 0.).normalized()
					var elbow: Vector3 = mat.get_shader_parameter("rig_elbow"+suffix)
					var fore: Basis = mat.get_shader_parameter("rig_fore"+suffix)
					var wrist := elbow + fore * axis * (landmarks.y-landmarks.x) * length_ratio
					# This offset must NOT contain the reach or thickness.
					var grip := wrist + fore * axis * (landmarks.z-landmarks.y)
					var hand: Node3D = rig.hands[side]
					_check(hand.position.distance_to(grip) < .00001, "%s %s: wrist-to-grip offset scaled" % [kind,side])
					if control_grips.has(side):
						_check(hand.position.distance_to(control_grips[side]) < .00001, "Thickness moved the socket")
					control_grips[side] = hand.position
					if hand.get_child_count() > 0:
						var model := hand.get_child(0) as Node3D
						var local_grip: Vector3 = {"sword_only":Gear.GRIP, "dual_daggers":rig.Daggers.GRIP, "greatsword":Gear.GS_GRIP}[kind]
						_check((hand.transform * model.transform * local_grip).distance_to(grip) < .00001, "Model grip off socket")
	# Check actual IK against a reachable, off-axis target rather than only checking forward transforms.
	var ik_pose := rig.output.duplicate()
	for ratio: float in [.8, 1., 1.5]:
		editor._change("arms", ratio)
		var target: Vector3 = rig._shoulder(ik_pose, "R") + Vector3(-.1, -.08, .09)
		rig._reach(ik_pose, "R", target, Vector3(-1., 0., 0.))
		var palm: Vector3 = rig._arm_joints(ik_pose, "R")[2]
		_check(target.distance_to(palm) < .00001, "IK length and solved palm disagree")
	if DisplayServer.get_name() != "headless": await _check_mesh(editor)
	if not failed: print("Mini arm grip: both hands, three loadouts, 80/100/150% controls and IK passed.")
	quit(1 if failed else 0)

# Render only distal vertices with the production vertex shader. Pin the camera to the right-hand
# socket: stretching the palm OR drifting off the grip now changes the mask, even if IK itself passes.
func _check_mesh(editor: MiniEditor) -> void:
	var view := SubViewport.new()
	view.world_3d = World3D.new()
	view.size = Vector2i(192,192)
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.size = .25
	view.add_child(eye)
	var probe := MeshInstance3D.new()
	probe.extra_cull_margin = 1.
	view.add_child(probe)
	var mask := Shader.new()
	mask.code = editor.SHADER.code.get_slice("void fragment()",0) + """
void fragment() {
	float d = (-rest.x-.111-rest.y+.60)*.70710678;
	// The scaling ends at .200. Stay clear of the faces that cross that line.
	// The cape of a robe (UV2.y, see mini_robe.gd) hangs beside the hand.
	if (rest.x > -.24 || rest.y < .34 || d < .210 || UV2.y > 0.) discard;
	ALBEDO = vec3(1.);
}
"""
	editor._change("weapon", editor.Reference.MINI_WEAPONS.keys().find("sword_only"))
	for outfit: int in [0, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18]:
		editor._change("outfit", outfit)
		var source: MeshInstance3D = {0: editor.models, 4: editor.suit, 5: editor.fur_armor, 6: editor.dark_armor, 7: editor.cecily_robe, 8: editor.priest_robe, 9: editor.order_armor,
			10: editor.church_armor, 11: editor.scholar_robe, 12: editor.warrior_armor, 13: editor.kingdom_armor, 14: editor.kingdom_cape_armor,
			15: editor.guild_coat, 16: editor.villager_clothes, 17: editor.maid_dress, 18: editor.spy_garb}[outfit][0]
		var mat := source.material_override as ShaderMaterial
		var measured := ShaderMaterial.new()
		measured.shader = mask
		probe.mesh = source.mesh
		probe.material_override = measured
		editor._change("arms", 1.)
		editor.combat.animate(.3,.4,0)
		var pose := editor.combat.output.duplicate()
		var reference := PackedByteArray()
		for sliders: Vector2 in [Vector2.ONE, Vector2(.8,.8), Vector2(1.,1.5), Vector2(1.5,1.), Vector2(1.5,1.5)]:
			editor._change("arms", sliders.x)
			editor._change("arm_width", sliders.y)
			editor.combat._apply(pose.duplicate())
			for param in mask.get_shader_uniform_list():
				var value: Variant = mat.get_shader_parameter(param.name)
				if value != null: measured.set_shader_parameter(param.name, value)
			eye.position = editor.combat.hands.R.position+Vector3.BACK
			await RenderingServer.frame_post_draw
			var image := view.get_texture().get_image()
			var area := image.get_used_rect().get_area()
			_check(area > 200 and area < view.size.x*view.size.y*.75, "Invalid hand mask for outfit %d" % outfit)
			image.convert(Image.FORMAT_RGBA8)
			var pixels := image.get_data()
			if reference.is_empty():
				reference = pixels
				continue
			var changed := 0
			for i in range(3,pixels.size(),4):
				if absi(int(pixels[i])-int(reference[i])) > 16: changed += 1
			_check(changed <= 12, "Hand moved relative to grip: outfit %d, ratios %s, %d differing pixels" % [outfit,sliders,changed])
