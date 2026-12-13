extends SceneTree
## Run from project root with Godot --headless -s scripts/character_edit/check_wardrobe.gd

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var editor = load("res://samples/JRPGCharacterEdit.tscn").instantiate()
	root.add_child(editor)
	for sex in ["male","female"]:
		editor.set_sex(sex)
		editor.reset_recipe()
		if not _check_motion(editor):
			push_error("Preview rig regression: " + sex)
			quit(1)
			return
		for outfit in ["","ranger"]:
			for gear in ["","sentinel"]:
				var selection := {"outfit":outfit,"gear":gear,"dye":"#8e3044","weapon":"","cape":"","cape_color":"#344979"}
				editor.apply_recipe({"wardrobe":selection})
				var saved: Dictionary = JSON.parse_string(JSON.stringify(editor.recipe()))
				editor.reset_recipe()
				editor.apply_recipe(saved)
				var mat = editor.character.body_mesh.get_surface_override_material(0)
				if editor.recipe().wardrobe != selection or mat.get_shader_parameter("tunic") != (outfit != "") or mat.get_shader_parameter("guards") != (gear != ""):
					push_error("Wardrobe round trip failed for %s %s" % [sex,selection])
					quit(1)
					return
				for clip in ["idle","walk","run"]:
					editor.play(clip)
					await process_frame
					var count := (2 if gear else 0) + (2 if outfit else 0)
					if editor.character.costume.pieces.size() != count:
						push_error("Unexpected attachment count")
						quit(1)
						return
		if not _check_order(editor):
			push_error("Mantle or plate regression: " + sex)
			quit(1)
			return
		if not await _check_attacks(editor):
			push_error("Weapon preview regression: " + sex)
			quit(1)
			return
		editor.set_value("bulky",1.0)
		editor.set_value("muscle",1.0)
		editor.set_skin_tone("#b07654")
		await process_frame
	editor._equip("gear","order")
	editor._equip("cape","mantle")
	editor._equip("cape_color","#4a357e")
	editor._equip("weapon","greatsword")
	editor.play_attack(1)
	editor.set_sex("male")
	if editor.combat == null or editor.combat.loadout != "greatsword" or not editor.action.is_empty():
		push_error("Weapon transfer failed")
		quit(1)
		return
	if editor.character.order.armor_nodes.is_empty() or editor.character.order.cape_nodes.is_empty() or editor.wardrobe.cape_color != "#4a357e":
		push_error("Mantle transfer failed")
		quit(1)
		return
	editor.play("t_pose")
	var actor = editor.character
	actor.animation_player.advance(0.3)
	await process_frame
	var rig: Skeleton3D = actor.skeleton
	for side in ["Left","Right"]:
		var wrist := rig.get_bone_global_pose(rig.find_bone("mixamorig_"+side+"Hand")).origin
		if absf(wrist.x)<0.34 or absf(wrist.y-0.778)>0.008 or editor.combat.grip.is_visible_in_tree():
			push_error("T pose regression")
			quit(1)
			return
	editor.play("idle")
	await process_frame
	await process_frame
	if not editor.combat.grip.is_visible_in_tree():
		quit(1)
		return
	print("Wardrobe, mantle, T pose and attack checks passed")
	quit()


func _check_motion(editor: Node3D) -> bool:
	var actor = editor.character
	var neck: float = actor.head_modifier.neck_offset
	editor.apply_recipe({"head_ratio":6.5,"height_scale":0.94,"shapes":{}})
	if neck >= 0 or not is_equal_approx(neck,actor.head_modifier.neck_offset): return false
	if actor.hands.parts.size() != 2: return false
	for part in actor.hands.parts:
		if part.get_parent().bone_idx < 0 or part.get_blend_shape_count() != 1: return false
	var player: AnimationPlayer = actor.animation_player
	var clip := player.get_animation("run")
	if clip.loop_mode != Animation.LOOP_LINEAR: return false
	for track in clip.get_track_count():
		var last := clip.track_get_key_count(track)-1
		if last < 0: return false
		if last == 0: continue
		var first_value = clip.track_get_key_value(track,0)
		if not first_value.is_equal_approx(clip.track_get_key_value(track,last)): return false
	player.play("run",0)
	player.advance(0.2)
	actor._process(0.2)
	if actor.hands.parts[0].get_blend_shape_value(0) < 0.99: return false
	var sk: Skeleton3D = actor.skeleton
	var hip := sk.find_bone("mixamorig_Hips")
	var previous := sk.get_bone_rest(hip).origin.y
	for i in 65:
		player.seek(i*clip.length/64.0,true)
		var height := sk.get_bone_pose_position(hip).y
		if not is_finite(height) or (i > 0 and absf(previous-height)>0.009): return false
		previous = height
	player.play("idle",0)
	player.advance(0.2)
	actor._process(0.2)
	return is_zero_approx(actor.hands.parts[0].get_blend_shape_value(0))


## Every loadout of the weapon panel is the game's (SwordCombat) and survives a recipe round trip; each attack
## button plays its clip and hands back to the clip that was playing (the guard after its hold).
func _check_attacks(editor: Node3D) -> bool:
	var expected: String = "run"
	for kind: String in editor.WARDROBE.weapon:
		if kind.is_empty(): continue
		editor._equip("weapon",kind)
		var data: Dictionary = JSON.parse_string(JSON.stringify(editor.recipe()))
		editor._equip("weapon","")
		if editor.combat != null: return false
		editor.apply_recipe(data)
		if editor.combat == null or editor.combat.loadout != kind: return false
		var actor = editor.character
		var player: AnimationPlayer = actor.animation_player
		var entries: Array = editor.ATTACKS[kind]
		for i in entries.size():
			var clip: String = editor._attack_clip(i)
			if clip.is_empty() or not player.has_animation(clip): return false
			editor.play(expected)
			player.advance(0.2)
			editor.attack_buttons[i].pressed.emit()
			if player.current_animation != clip or editor.action != clip: return false
			player.advance(0.1)
			player.seek(player.current_animation_length*0.55,true)
			await process_frame
			if kind == "staff":
				var layer = actor.arsenal
				if layer.attack != i or layer.ribbons[0].mesh.get_surface_count() == 0: return false
				for prop in layer.props:
					if not prop.transform.is_finite() or prop.position.y < 0.3: return false
			# A hit-stop (the sword skill's) may still hold the clip slowed.
			player.speed_scale = 1.0
			player.advance(player.current_animation_length)
			if clip == editor.combat.guard_clip: editor._process(editor.GUARD_HOLD+0.1)
			if player.current_animation != editor._clip(expected) or not editor.action.is_empty(): return false
			expected = "walk" if expected != "walk" else "idle"
	# Recipes saved with the edit's former weapon ids take the game's.
	var old_recipe: Dictionary = editor.recipe()
	old_recipe.wardrobe.weapon = "dual"
	editor.apply_recipe(old_recipe)
	if editor.wardrobe.weapon != "dual_daggers" or editor.combat.loadout != "dual_daggers": return false
	editor.play_attack(1)
	editor.play("walk")
	if not editor.action.is_empty() or editor.character.animation_player.current_animation != editor._clip("walk"): return false
	old_recipe.wardrobe.erase("weapon")
	editor.apply_recipe(old_recipe)
	editor.play_attack(0)
	return editor.wardrobe.weapon == "" and editor.combat == null and editor.action.is_empty()


func _check_order(editor: Node3D) -> bool:
	var actor = editor.character
	var layers = actor.order
	editor.wardrobe_buttons.gear.order.pressed.emit()
	if layers.armor_nodes.is_empty() or not layers.cape_nodes.is_empty(): return false
	var plate_id = layers.armor_nodes.front().get_instance_id()
	editor.wardrobe_buttons.cape.mantle.pressed.emit()
	if layers.cape_nodes.is_empty(): return false
	var mantle_id = layers.cape_nodes.front().get_instance_id()
	editor.cape_picker.color_changed.emit(Color("#8d6aae"))
	if layers.cape_nodes.front().get_instance_id() != mantle_id: return false
	if layers.armor_nodes.front().get_instance_id() != plate_id: return false
	var saved: Dictionary = JSON.parse_string(JSON.stringify(editor.recipe()))
	editor._equip("cape","")
	if not layers.cape_nodes.is_empty() or layers.armor_nodes.is_empty(): return false
	editor._equip("cape","mantle")
	for gear in ["","sentinel"]:
		editor._equip("gear",gear)
		if not layers.armor_nodes.is_empty() or layers.cape_nodes.is_empty(): return false
		if editor.wardrobe.cape_color != "#8d6aae": return false
	editor.reset_recipe()
	editor.apply_recipe(saved)
	if editor.wardrobe != saved.wardrobe or editor.wardrobe.cape_color != "#8d6aae": return false
	for mat in [layers.cowl,layers.cloth]:
		if mat.get_shader_parameter("dye").to_html(false) != "8d6aae": return false
	for key in ["slim","bulky","muscle"]:
		editor.set_value(key,0.8)
		if layers.armor_nodes.is_empty() or layers.cape_nodes.is_empty(): return false
		editor.set_value(key,0.0)
	saved.wardrobe.erase("cape")
	saved.wardrobe.erase("cape_color")
	saved.wardrobe.gear = "sentinel"
	editor.apply_recipe(saved)
	if not layers.cape_nodes.is_empty() or not layers.armor_nodes.is_empty(): return false
	editor._equip("gear","order")
	editor._equip("cape","mantle")
	return true
