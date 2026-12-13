extends SceneTree
## The game's staff is the character edit's (SwordCombat "staff" → preview_arsenal.gd fitted to the rig): Character 003
## carries the edit's staff, casts its two spells from the actor's attack and skill-less overhead, reaches each clip's
## contact with the spell flash and trails, and hands back to idle with nothing left drawn.
## godot --headless --fixed-fps 60 --path . --script scripts/world_jrpg/verify_staff.gd
const Actor = preload("res://scripts/world_jrpg/explorer_actor.gd")
const StaffClips = preload("res://scripts/character_edit/attack_clips.gd")
var failed := false

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor = Actor.new()
	root.add_child(actor)
	await process_frame
	actor.set_model_scene(load("res://scenes/characters/tripo_roster/charcter003.tscn"), true)
	await process_frame
	var combat = actor.sword_combat
	check(combat != null and combat.loadout == "staff" and combat.staff_caster != null, "Character 003 equips the edit's staff")
	var caster = combat.staff_caster
	check(actor.model.find_child("EquippedStaff", true, false) == caster.props[0], "The staff prop is the equipped staff")
	check(caster.unit > 0.9 and caster.unit < 1.3, "The staff motion is fitted to the rig (x%.3f)" % caster.unit)
	check(combat.guard_clip.is_empty() and combat.skill_clip.is_empty(), "The staff has no guard or skill")
	var player: AnimationPlayer = actor.animation_player
	for overhead in [false, true]:
		var index := 1 if overhead else 0
		var clip: String = combat.overhead_clip if overhead else combat.slash_clip
		check(player.has_animation(clip) and combat.is_attack_clip(clip), "%s is an attack clip" % clip)
		var contact: float = StaffClips.CONTACT["staff"][index]
		check(is_equal_approx(combat.impact_time(clip), contact) and combat.slows_on_hit(clip), "%s connects at the spell's contact" % clip)
		var impacts := [0]
		var on_impact := func(_clip: String) -> void: impacts[0] += 1
		actor.attack_impact.connect(on_impact)
		check(actor.attack(overhead), "The actor casts %s" % clip)
		var flashed := false
		var drawn := false
		var lowest := INF
		while actor.attacking:
			await process_frame
			if caster.attack == index:
				if absf(player.current_animation_position - contact) < 0.05:
					flashed = flashed or caster.light.visible
					drawn = drawn or caster.ribbons[0].mesh.get_surface_count() > 0
				lowest = minf(lowest, caster.props[0].global_position.y)
			if not caster.props[0].transform.is_finite(): check(false, "The staff stays finite")
		actor.attack_impact.disconnect(on_impact)
		check(impacts[0] == 1, "%s signals its impact once" % clip)
		check(flashed and drawn, "%s flashes and draws its spell at contact" % clip)
		check(lowest > actor.global_position.y - 0.05, "The staff stays above the ground")
		await process_frame
		await process_frame
		check(caster.attack == -1 and not caster.light.visible and caster.ribbons[0].mesh.get_surface_count() == 0, "%s leaves nothing drawn" % clip)
		check(player.current_animation == actor.idle_clip, "%s hands back to idle" % clip)
	print("STAFF: ", "FAILED" if failed else "PASSED")
	quit(1 if failed else 0)
