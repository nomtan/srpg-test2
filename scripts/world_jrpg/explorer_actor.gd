extends "res://scripts/world_jrpg/pixel_actor.gd"
## Keep one gameplay actor when switching visuals, including during battle.
const MODEL = preload("res://scenes/characters/tripo_roster/charcter001.tscn")
const SwordCombat = preload("res://scripts/world_jrpg/sword_combat.gd")
const RunCycle = preload("res://scripts/world_jrpg/run_cycle.gd")
const GroundSit = preload("res://scripts/world_jrpg/ground_sit.gd")
const GaitCycle = preload("res://scripts/world_jrpg/gait_cycle.gd")
## The edit screens' characters; their gaits and attacks are the edit's own (CharacterMotion).
const SavedCharacter := preload("res://scripts/character_edit/saved_character.gd")
const Motion := SavedCharacter.Motion
## The staff's spells and their effects.
const SpellBook := preload("res://scripts/magic/spell_book.gd")
const MagicFx := preload("res://scripts/magic/magic_fx.gd")
const StaffProp := preload("res://scripts/character_edit/fantasy_prop.gd")
const WALK_CYCLE_SPEED := 3.8 # Keep in sync with World.WALK_SPEED so walking plays at native cadence.
const RUN_CYCLE_SPEED := 12.8 # Full sprint uses 1.25x, avoiding frantic torso bob at 2x.
# Still faster than a walk while slowing from a sprint: keep the run until then.
const RUN_EXIT_SPEED := 5.5
const GAIT_BLEND := 0.25
const SIT_SWITCH_BLEND := 0.6
## The attack clip just reached its contact moment (the arrow's release for the bow).
signal attack_impact(clip: String)
## The staff's or bow's clip reached the moment its spell (a SpellBook id) leaves it. attack_impact stays silent for spells.
signal spell_released(id: String)
## The model changed to one that cannot sit a horse: the rider is off it, still standing in its place.
signal unseated
@export var model_scene: PackedScene = MODEL
## The starting model is a roster scene (faces +Z, carries a name label); set before entering the tree.
var start_in_roster_layout := false
# Exploration supplies actual horizontal speed; -1 keeps standalone/battle clips native.
var locomotion_speed := -1.0
var model: Node3D
## The poser of a mini edit character (MiniCombat), null for models whose clips carry their own poses.
var mini: Node3D
var animation_player: AnimationPlayer
# Unarmed models walk and run with the procedural gait, sword and shield with its own stance and
# gait (SwordGait); other armed ones keep the Body's walk and its own run, or one built from that walk.
var idle_clip := "idle"
var walk_clip := "walk"
var run_clip := "run"
var use_3d := true
var sword_combat: RefCounted
var attacking := false
var guarding := false
## The SpellBook id being cast, "" for a plain attack or none.
var casting := ""
# Unarmed models can sit on the ground: "" standing, "down" sitting down, "seated", "up" standing up.
# Equipment chosen for the current model (a SwordCombat loadout or "none"); "" keeps the character's own.
var weapon := ""
# Weapon worn sheathed (SwordCombat.SHEATHABLE loadouts only: on the back or at the hip); the actor then moves as if bare-handed.
var sheathed := false
# The way the armed stances of a mini edit character face, picked in place of its recipe's ("" keeps that).
var stance_facing := ""
# Body part worn instead of the character's own (a CharacterDefinition body_id); "" keeps it.
var body := ""
# Face part worn instead of the character's own (a CharacterDefinition face_id); "" keeps it.
var face := ""
# Idle stances picked here for the mini body, by loadout (MiniWeaponStances ids, "" the loadout's own); others keep the recipe's.
var stances := {}
# Expression of the mini body (a MiniExpressions id), "" its own face.
var expression := ""
# How the mini body is talking (a MiniTalk id), "" silent.
var talk := ""
var _roster_layout := false
var can_sit := false
var posture := ""
# Which GroundSit pose ("knees" or "stretch") the current sit uses.
var sit_pose := "knees"
# The mini body has sitting poses of its own (MiniSitPoses ids), these for the two keys.
const MINI_SITS := {"knees": "sit_cross", "stretch": "sit_long"}
var mini_sit := ""
const Horse := preload("res://scripts/character_edit/preview_horse.gd")
## Speeds from which the horse trots and gallops. Walkin	g any faster its hooves would slide, so the ordinary
## riding speed (6) is a trot and only a half-tilted stick walks.
const TROT_SPEED := 3.0
const GALLOP_SPEED := 14.0
## How quickly the horse comes round to a new heading, and leans into a slope.
const HORSE_TURN := 9.0
## The horse being ridden, null on foot.
var horse: Horse
## Ground height under (x, z), for the horse to follow the slope.
var ground_height := Callable()
# What the weapon panel shows while riding, when the weapon itself is put away.
var _carried := "none"
var _carried_sheathed := false
var _impact_clip := ""
var _impact_time := -1.0

func _ready() -> void:
	super._ready()
	set_model_scene(model_scene, start_in_roster_layout)

func set_model_scene(scene: PackedScene, roster_layout := false) -> void:
	if scene == null: return
	# A different character starts with its own equipment and Body.
	var switching := scene != model_scene
	if switching:
		weapon = ""
		stances = {}
		stance_facing = ""
		sheathed = false
		body = ""
		face = ""
	_roster_layout = roster_layout
	attacking = false
	guarding = false
	casting = ""
	sword_combat = null
	posture = ""
	var phase := -1.0
	if animation_player and animation_player.current_animation in [walk_clip, run_clip]:
		phase = fposmod(animation_player.current_animation_position / animation_player.current_animation_length, 1.0)
	var previous := model
	if previous:
		remove_child(previous)
		previous.queue_free()
	model_scene = scene
	model = scene.instantiate()
	model.name = "CharacterModel"
	if model is SavedCharacter:
		if switching:
			sheathed = model.get_meta("field_recipe", {}).get("recipe", {}).get("sheathed", false)
			expression = model.expression
			talk = model.talk
		model.expression = expression
		model.talk = talk
		model.set_meta("sheathed", sheathed)
	elif roster_layout:
		# NPC visuals face +Z; the exploration controller expects +X.
		var visual := model.get_node("Model") as Node3D
		visual.rotation.y = PI / 2.0
		var label := model.get_node_or_null("NameLabel") as Label3D
		if label: label.hide()
	if not weapon.is_empty(): model.set_meta("loadout", weapon)
	if sheathed: model.set_meta("sheathed", true)
	# The roster scene assembles its Body/Face on _ready, so swap the Body / Face in a private copy
	# of its definition before it enters the tree (the shared .tres stays untouched).
	if (not body.is_empty() or not face.is_empty()) and model.get("definition") is CharacterDefinition:
		var definition := (model.get("definition") as CharacterDefinition).duplicate() as CharacterDefinition
		if not body.is_empty(): definition.body_id = body
		# face_offset / face_scale fit the character's own Face only; another Face sits at its normalized place.
		if not face.is_empty() and face != definition.face_id:
			definition.face_id = face
			definition.face_offset = Vector3.ZERO
			definition.face_scale = 1.0
		model.set("definition", definition)
	add_child(model)
	var edited := model is SavedCharacter
	mini = model.mini() if edited else null
	animation_player = model.animation_player if edited else model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in ["idle", "walk", "run"]:
		if animation_player and animation_player.has_animation(clip):
			animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	var equipment := SwordCombat.new()
	if edited:
		sword_combat = model.equipment
	elif equipment.install(model, animation_player):
		sword_combat = equipment
	# Weapon holds are tuned against the Body's walk and would fight the seated pose,
	# so only unarmed (or sheathed) models take the procedural gait and sit.
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var in_hand: bool = sword_combat != null and not sword_combat.stowed
	idle_clip = "idle"
	walk_clip = "walk"
	if edited:
		idle_clip = Motion.clip(sword_combat, "idle")
		walk_clip = Motion.clip(sword_combat, "walk")
		run_clip = Motion.clip(sword_combat, "run")
	elif in_hand and not sword_combat.idle_clip.is_empty():
		idle_clip = sword_combat.idle_clip
		walk_clip = sword_combat.walk_clip
		run_clip = sword_combat.run_clip
	elif not in_hand and GaitCycle.install(animation_player, skeleton):
		walk_clip = GaitCycle.WALK
		run_clip = GaitCycle.RUN
	else:
		_add_run_cycle()
	# The mini body puts its weapon away to sit.
	can_sit = mini != null or (not in_hand and GroundSit.install(animation_player, skeleton))
	if animation_player:
		animation_player.animation_finished.connect(_on_animation_finished)
	set_3d_enabled(use_3d)
	if phase >= 0.0 and animation_player and animation_player.current_animation in [walk_clip, run_clip]:
		animation_player.seek(phase * animation_player.current_animation_length, true)
	if mini and stances.has(current_weapon()): mini.stance = stances[current_weapon()]
	if mini and not stance_facing.is_empty(): mini.facing = stance_facing
	if horse:
		if can_ride(): _take_saddle()
		else:
			horse = null
			unseated.emit()

## Only the mini body has a riding pose.
func can_ride() -> bool:
	return mini != null and use_3d

func is_riding() -> bool:
	return horse != null

## Gets on a horse standing nearby: the actor moves to its place. False while busy or unable to ride.
func mount(target: Horse) -> bool:
	if horse or not can_ride() or attacking or guarding or posture != "": return false
	var from := global_position
	var ahead := target.global_basis.z
	horse = target
	walking = false
	running = false
	global_position = target.global_position
	world_facing = Vector3(ahead.x, 0, ahead.z).normalized()
	_take_saddle()
	model.model.hop(from)
	return true

## Gets off onto the ground at `to` (global), leaving the horse where it stands.
func dismount(to: Vector3) -> void:
	if not horse: return
	var rider: Node3D = model.model
	var from: Vector3 = rider.pivot.global_position
	horse = null
	rider.dismount()
	sword_combat = model.equipment
	walking = false
	running = false
	model.rotation = Vector3.ZERO
	global_position = to
	_update_model()
	rider.hop(from)

## Remembers the weapon while it is put away. Without one in hand attacks, guard and spells all stay off.
func _put_weapon_away() -> void:
	_carried = "none"
	_carried_sheathed = false
	if sword_combat:
		_carried = sword_combat.loadout
		_carried_sheathed = sword_combat.stowed
	sword_combat = null

func _weapon_put_away() -> bool:
	return horse != null or (mini != null and posture != "")

func _take_saddle() -> void:
	_put_weapon_away()
	model.model.mount(horse)
	model.rotation = Vector3(0, -atan2(world_facing.z, world_facing.x), _slope())

## Pitch of the ground along the heading, for the model that faces +X.
func _slope() -> float:
	if not ground_height.is_valid(): return 0.0
	return Horse.slope(ground_height, global_position, world_facing)

func _update_riding() -> void:
	var weight := 1.0 - exp(-HORSE_TURN * get_process_delta_time())
	model.rotation.y = lerp_angle(model.rotation.y, -atan2(world_facing.z, world_facing.x), weight)
	model.rotation.z = lerpf(model.rotation.z, _slope(), weight)
	var clip := "idle"
	if walking: clip = "gallop" if locomotion_speed > GALLOP_SPEED else "run" if locomotion_speed > TROT_SPEED else "walk"
	model.play_animation(clip)

## Re-equips the current model with a SwordCombat loadout, or "none" for bare hands.
func set_weapon(loadout: String) -> void:
	weapon = loadout
	set_model_scene(model_scene, _roster_layout)
	# A weapon that cannot be sheathed is in hand; the next one starts drawn too.
	if sheathed and not is_sheathed(): sheathed = false

## The idle stances of the weapon in hand as [label, id], the loadout's own ("") first; empty when there is no choice.
func stance_list() -> Array:
	if mini == null or sword_combat == null or sword_combat.stowed: return []
	var ids: Array = mini.Stances.of(sword_combat.loadout)
	if ids.is_empty(): return []
	return [["標準", ""]] + ids.map(func(id: String) -> Array: return [mini.Stances.STANCES[id].label, id])

func current_stance() -> String:
	if mini == null: return ""
	return mini.stance if mini.Stances.STANCES.get(mini.stance, {}).get("weapon", "") == current_weapon() else ""

## Takes a stance of stance_list; it stays with the weapon until the character changes.
func set_stance(id: String) -> void:
	if not stance_list().any(func(entry: Array) -> bool: return entry[1] == id): return
	stances[current_weapon()] = id
	mini.stance = id

## Whether a stance is there to be turned aside: with a mini edit character's weapon in hand.
func can_face() -> bool:
	return mini != null and sword_combat != null and not sword_combat.stowed

func current_facing() -> String:
	return mini.facing if mini else "front"

## Turns the stances of every weapon an id of mini_weapon_stances.gd's FACINGS; it stays until the character changes.
func set_facing(id: String) -> void:
	if not can_face() or not mini.Stances.FACINGS.has(id): return
	stance_facing = id
	mini.facing = id

## The expressions the model can make as id -> label, its own face ("") first; empty for any but a mini edit character.
func expression_list() -> Dictionary:
	return {"": "通常"}.merged(SavedCharacter.Mini.Expressions.labels()) if mini else {}

## Makes a face of expression_list; it stays until the character changes.
func set_expression(id: String) -> void:
	if mini and model.set_expression(id): expression = id

## The ways of talking as id -> label, silence ("") first; empty for any but a mini edit character.
func talk_list() -> Dictionary:
	return {"": "なし"}.merged(SavedCharacter.Mini.Talk.labels()) if mini else {}

## Talks in a way of talk_list, only the mouth moving over the expression; it goes on until "" or the character changes.
func set_talk(id: String) -> void:
	if mini and model.set_talk(id): talk = id

## Sheathes the weapon onto the back, or draws it back into the hands; only for loadouts that can (can_sheathe).
func set_sheathed(enabled: bool) -> void:
	if enabled == sheathed or (enabled and not can_sheathe()): return
	sheathed = enabled
	set_model_scene(model_scene, _roster_layout)

## True when the current weapon can be sheathed.
func can_sheathe() -> bool:
	# The mini body wears every weapon; bare fists are only lowered.
	return current_weapon() not in mini.NOT_WORN if mini else current_weapon() in SwordCombat.SHEATHABLE

## Whether the current model can carry the loadout: an edited character only what the edit screens
## offer, the others not the edit's sword without a shield.
func can_equip(loadout: String) -> bool:
	return SavedCharacter.has_loadout(loadout, mini != null) if model is SavedCharacter else loadout not in ["sword_only", "spear", "fists", "rifle"]

## An edited character's attacks as its edit screen lists them, [label, field] for play_attack (the guard is held
## with set_guard instead); empty for other models and while the weapon is not in hand.
func attack_list() -> Array:
	if not model is SavedCharacter or sword_combat == null or sword_combat.stowed: return []
	return Motion.attacks(current_weapon(), mini != null).filter(func(entry: Array) -> bool: return entry[1] != "guard_clip")

## True while the weapon is worn sheathed on the back.
func is_sheathed() -> bool:
	if _weapon_put_away(): return _carried_sheathed
	return sword_combat != null and sword_combat.stowed

## Rebuilds the current character on another Body (a CharacterDefinition body_id).
func set_body(body_id: String) -> void:
	body = body_id
	set_model_scene(model_scene, _roster_layout)

## The Body the current model wears ("" for a model without a CharacterDefinition).
func current_body() -> String:
	var definition = model.get("definition") if model else null
	return definition.body_id if definition is CharacterDefinition else ""

## Rebuilds the current character with another Face (a CharacterDefinition face_id).
func set_face(face_id: String) -> void:
	face = face_id
	set_model_scene(model_scene, _roster_layout)

## The Face the current model wears ("" for a model without a CharacterDefinition).
func current_face() -> String:
	var definition = model.get("definition") if model else null
	return definition.face_id if definition is CharacterDefinition else ""

## The equipment the current model carries ("none" when unarmed).
func current_weapon() -> String:
	if _weapon_put_away(): return _carried
	return sword_combat.loadout if sword_combat else "none"

func _add_run_cycle() -> void:
	run_clip = "run"
	if animation_player == null or animation_player.has_animation("run") or not animation_player.has_animation("walk"): return
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null: return
	var path := animation_player.get_node(animation_player.root_node).get_path_to(skeleton)
	var run := RunCycle.build(animation_player.get_animation("walk"), skeleton, path)
	if run == null: return
	# A library of its own leaves the Body's imported clips untouched.
	var library := AnimationLibrary.new()
	library.add_animation("run", run)
	animation_player.add_animation_library("gait", library)
	run_clip = "gait/run"

func set_3d_enabled(enabled: bool) -> void:
	if not enabled:
		cancel_attack()
		guarding = false
		stand_now()
	use_3d = enabled
	if not model: return
	model.visible = enabled
	sprite.visible = not enabled
	# The 3D model casts a real shadow.
	shadow.visible = not enabled
	if enabled:
		_update_model()
	elif animation_player:
		animation_player.pause()

func _process(delta: float) -> void:
	super._process(delta)
	if mini and posture in ["down", "up"] and model.model.sit_settled():
		if posture == "down": posture = "seated"
		else: stand_now()
	if use_3d: _update_model()
	_check_impact()

func _check_impact() -> void:
	if not attacking or sword_combat == null or animation_player == null: return
	var clip := String(animation_player.current_animation)
	var time := animation_player.current_animation_position
	if clip != _impact_clip or time < _impact_time:
		_impact_clip = clip
		_impact_time = -1.0
	var impact: float = sword_combat.impact_time(clip)
	if impact >= 0.0 and _impact_time < impact and time >= impact:
		if casting.is_empty(): attack_impact.emit(clip)
		else: spell_released.emit(casting)
	_impact_time = time

func _update_model() -> void:
	if not model: return
	if attacking or guarding or posture != "": return
	if horse:
		_update_riding()
		return
	# The source character faces +X; turn its visual without rotating gameplay axes.
	if not world_facing.is_zero_approx():
		model.rotation.y = -atan2(world_facing.z, world_facing.x)
	var gaits := [walk_clip, run_clip]
	# Easing out of a sprint keeps the run until the speed is back near a walk.
	var run := walking and (running or locomotion_speed > RUN_EXIT_SPEED)
	var clip := run_clip if run else (walk_clip if walking else idle_clip)
	if mini:
		model.play_animation(clip)
		return
	if not animation_player: return
	# Models with only a walk cycle also support sprinting at the existing cadence.
	if clip == run_clip and not animation_player.has_animation(run_clip):
		clip = walk_clip
	var resting_walk := clip == idle_clip and not animation_player.has_animation(idle_clip) and animation_player.has_animation(walk_clip)
	if resting_walk:
		clip = walk_clip
	animation_player.speed_scale = 1.0
	if walking and locomotion_speed >= 0.0:
		var walk_scale := locomotion_speed / WALK_CYCLE_SPEED
		if clip == run_clip:
			# Never step slower than the walk did, so speeding up only quickens the cadence.
			var walk_length := animation_player.get_animation(walk_clip).length
			animation_player.speed_scale = maxf(locomotion_speed / RUN_CYCLE_SPEED, minf(walk_scale, 1.0) * animation_player.get_animation(clip).length / walk_length)
		elif run:
			animation_player.speed_scale = locomotion_speed / RUN_CYCLE_SPEED
		else:
			animation_player.speed_scale = minf(walk_scale, 1.0)
	if resting_walk:
		animation_player.speed_scale = 0.0
	if animation_player.current_animation != clip or not animation_player.is_playing():
		var previous := animation_player.current_animation
		var phase := -1.0
		if previous in gaits and clip in gaits:
			phase = fposmod(animation_player.current_animation_position / animation_player.current_animation_length, 1.0)
		animation_player.play(clip, GAIT_BLEND if phase >= 0.0 else 0.12)
		# Keep the same supporting leg when Shift changes the gait, and resume
		# the paused cycle when switching back from 2D instead of restarting it.
		if phase >= 0.0:
			animation_player.seek(phase * animation_player.get_animation(clip).length, true)

## Sheathed weapons cannot attack (nor guard or use the skill, which have no clips then).
func attack(overhead := false) -> bool:
	if not _can_attack(): return false
	# Dual wielders alternate right and left hands on the horizontal slash.
	return _start_attack(sword_combat.overhead_clip if overhead else sword_combat.next_slash_clip())

## The equipped weapon's skill (sword and shield, the mini's greatsword); false when there is none or the actor is busy.
func skill() -> bool:
	return _can_attack() and _start_attack(sword_combat.skill_clip)

## What the weapon in hand can cast: the staff's spells, the bow's magic arrows, else nothing.
func magic_list() -> Array[Dictionary]:
	if sword_combat == null or sword_combat.stowed: return []
	return SpellBook.of_loadout(sword_combat.loadout)

func has_magic() -> bool:
	return not magic_list().is_empty()

## Casts a spell of magic_list: the staff thrusts single spells and is raised and planted for area ones, the bow
## shoots straight and looses its seven arrows high. spell_released follows at the clip's contact.
## False without the weapon in hand or while busy.
func cast(id: String) -> bool:
	var spell := SpellBook.find(id)
	if spell not in magic_list() or not _can_attack(): return false
	var high: bool = spell.arrows > 3 if SpellBook.is_arrow(spell) else spell.radius > 0
	var clip: String = sword_combat.overhead_clip if high else sword_combat.slash_clip
	if not _start_attack(clip): return false
	casting = id
	_tint_staff(SpellBook.glow(spell))
	var shot := _bow_shot()
	if shot: shot.enchant(MagicFx.COLORS[spell.element], spell.arrows)
	MagicFx.charge(get_parent(), spell, global_position, sword_combat.impact_time(clip))
	return true

## Where a spell leaves the weapon: the staff's head, or the bow's arrow rest.
func magic_tip() -> Vector3:
	var shot := _bow_shot()
	if shot: return shot.rest_point()
	var prop := _staff_prop()
	if prop == null: return global_position + Vector3.UP * 1.3
	return prop.global_transform * (Vector3.UP * prop.reach)

func _staff_prop() -> StaffProp:
	if sword_combat == null or sword_combat.stowed or sword_combat.loadout != "staff": return null
	if mini: return mini.staff
	return sword_combat.staff_caster.props[0] if sword_combat.staff_caster else null

## The bow's string and arrows (BowShotFx), null for other weapons.
func _bow_shot() -> Node3D:
	if sword_combat == null or sword_combat.stowed or not sword_combat.is_ranged(): return null
	return model.find_child("BowShotFx", true, false)

## The staff's own light, wake and rings take the color of the spell in it.
func _tint_staff(color: Color) -> void:
	var prop := _staff_prop()
	if prop == null: return
	prop.accent = color
	for fx in ([mini.staff_fx] if mini else sword_combat.staff_caster.effects):
		fx.tint = color.srgb_to_linear()
		fx.core = fx.tint.lerp(Color.WHITE, 0.72)

func _end_cast() -> void:
	if casting.is_empty(): return
	casting = ""
	var shot := _bow_shot()
	if shot: shot.enchant({}, 0)
	_tint_staff(StaffProp.GEMS.staff)

## An attack by its field in attack_list.
func play_attack(field: String) -> bool:
	return _can_attack() and _start_attack(sword_combat.clip_for(field))

func _can_attack() -> bool:
	return not attacking and not guarding and use_3d and sword_combat != null and not sword_combat.stowed

func _start_attack(clip: String) -> bool:
	if clip.is_empty(): return false
	_update_model()
	attacking = true
	_impact_clip = ""
	walking = false
	running = false
	_play_action(clip, 0.07)
	return true

func _play_action(clip: String, blend: float) -> void:
	animation_player.speed_scale = 1.0
	if mini:
		# The field's explorer attacks standing; the mini's stride would carry on under the clip.
		model.play_animation("idle")
		mini.guard_held = guarding
		mini.play_clip(clip)
	else:
		animation_player.play(clip, blend)

## Freezes the running attack clip (and its slash arcs) for `seconds` as a hit-stop, then resumes normal speed.
func hold_attack(seconds: float) -> void:
	if not attacking or animation_player == null: return
	var clip := animation_player.current_animation
	animation_player.speed_scale = 0.0
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if attacking and animation_player.current_animation == clip: animation_player.speed_scale = 1.0)

## Guard (shield or greatsword) while held; the guard clip ends on the held pose until released.
func set_guard(enabled: bool) -> void:
	if enabled == guarding: return
	if enabled and (attacking or not use_3d or sword_combat == null or sword_combat.guard_clip.is_empty()): return
	guarding = enabled
	if not enabled:
		if mini: mini.stop()
		_update_model()
		return
	walking = false
	running = false
	_play_action(sword_combat.guard_clip, 0.06)

## Sits down in pose (a GroundSit.POSES key), or stands back up when seated in any pose. A toggle
## mid-way reverses from the same pose.
func toggle_sit(pose := "knees") -> bool:
	if horse or not can_sit or not use_3d or attacking or guarding: return false
	var sitting := posture in ["", "up"]
	if mini: return sit_in((MINI_SITS[pose] if posture == "" else mini_sit) if sitting else "")
	# Reversing a stand-up keeps the pose it is rising from.
	if posture == "": sit_pose = pose
	var resume := 0.0
	if posture in ["down", "up"]:
		resume = animation_player.current_animation_length - animation_player.current_animation_position
	posture = "down" if sitting else "up"
	walking = false
	running = false
	animation_player.speed_scale = 1.0
	var clips: Array = GroundSit.POSES[sit_pose]
	animation_player.play(clips[0] if sitting else clips[2], 0.15 if resume == 0.0 else 0.0)
	if resume > 0.0: animation_player.seek(resume, true)
	return true

## The sitting poses to pick from as id -> label; empty for any but a mini edit character.
func sit_list() -> Dictionary:
	return mini.SitPoses.labels() if mini and not horse else {}

## The pose of sit_list taken now, "" on the feet (or on the way there).
func current_sit() -> String:
	return mini_sit if mini and posture in ["down", "seated"] else ""

## Sits down in a pose of sit_list, or changes to it when already down; "" stands up. False when nothing changes.
func sit_in(id: String) -> bool:
	if not use_3d or attacking or guarding or id == current_sit(): return false
	if id != "" and not sit_list().has(id): return false
	if posture == "": _put_weapon_away()
	walking = false
	running = false
	if id == "": posture = "up"
	else:
		mini_sit = id
		if posture != "seated": posture = "down"
	model.model.sit(id)
	return true

## While seated, eases straight into the next GroundSit pose (or the next of sit_list) without standing up.
func switch_sit_pose() -> bool:
	if posture != "seated": return false
	if mini:
		var ids := sit_list().keys()
		return sit_in(ids[(ids.find(mini_sit) + 1) % ids.size()])
	var poses: Array = GroundSit.POSES.keys()
	sit_pose = poses[(poses.find(sit_pose) + 1) % poses.size()]
	animation_player.play(GroundSit.POSES[sit_pose][1], SIT_SWITCH_BLEND)
	return true

## Drops straight back to standing (battle start, model switch).
func stand_now() -> void:
	if posture == "": return
	posture = ""
	if mini:
		model.model.stand()
		sword_combat = model.equipment
	_update_model()

func cancel_attack() -> void:
	if not attacking: return
	attacking = false
	_end_cast()
	if mini: mini.stop()
	_update_model()

func _on_animation_finished(clip: StringName) -> void:
	var clips: Array = GroundSit.POSES[sit_pose]
	if clip == StringName(clips[0]) and posture == "down":
		posture = "seated"
		animation_player.play(clips[1], 0.2)
		return
	if clip == StringName(clips[2]) and posture == "up":
		posture = ""
		_update_model()
		return
	if sword_combat and sword_combat.is_attack_clip(clip):
		attacking = false
		_end_cast()
		_update_model()
