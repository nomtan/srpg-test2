extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var e = load("res://samples/JRPGCharacterEdit.tscn").instantiate()
	root.add_child(e)
	await process_frame
	for w in ["sword_shield","sword_only"]:
		e._equip("weapon",w)
		e.play("walk")
		for stow in [false,true,false]:
			e.sheathe_button.button_pressed = stow
			await process_frame
			if not stow:
				var peak = 0.
				for i in 48:
					var p = e.character.animation_player
					p.seek(i*p.current_animation_length/48.,true)
					var s = e.character.skeleton
					var j = s.find_bone(e.combat.rig["hand.R"])
					var h = s.get_bone_global_pose(j)
					peak = max(peak,rad_to_deg((h.origin-s.get_bone_global_pose(s.get_bone_parent(j)).origin).angle_to((h.basis*e.combat.grip.basis).x)))
				print("PEAK ",peak)
			print("TEST ",w," ",e.character.animation_player.current_animation," ",e.character.held," ",e.character.find_child("HipSwordGrip",true,false)," ",e.character.find_child("SheathedShield",true,false)," ",e._attack_clip(0))
	quit()
