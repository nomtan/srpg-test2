extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var e = load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(e)
	await process_frame
	for id in ["sword_only","sword_shield","stowed_sword_only","stowed_sword_shield"]:
		var c = e.combat
		c.equip(id)
		var peak = 0.
		var prev = null
		var jump = 0.
		for i in 48:
			c.animate(.025, TAU*i/48.,1)
			var q = c.hands.R.basis.get_rotation_quaternion()
			if prev != null: jump = max(jump,rad_to_deg(q.angle_to(prev)))
			prev = q
			var a = c.output.fore_R.angle_to(c.hands.R.basis.x)
			peak = max(peak,rad_to_deg(a))
		print("TEST ",id," jump ",jump," peak ",peak," ",c.hands.R.position," ",c.hands.L.get_child_count())
	quit()
