extends Node3D
## Place in any 3D scene, or call spawn() with a user:// or res:// path.
const Store := preload("res://scripts/character_edit/character_store.gd")
const Standard := preload("res://scripts/character_edit/preview_character.gd")
const Mini := preload("res://scripts/character_edit/mini_model.gd")
const Motion := preload("res://scripts/character_edit/character_motion.gd")
## The field's characters stand this much larger than the edit's.
const FIELD_SCALE := 1.5

@export_file("*.json") var recipe_path := ""
@export var local_name := ""
@export_enum("standard", "mini") var local_kind := "standard"
## Size and shading of the JRPG field maps; off keeps the edit screen's.
@export var field_look := false
## Mini characters only: an id of mini_expressions.gd ("smile", "anger", ...). Empty keeps the face as it was made.
@export var expression := ""
## Mini characters only: an id of mini_talk.gd ("normal", "shout") to keep the mouth talking over any expression.
@export var talk := ""
var model: Node3D
var display_name := ""
var character_id := ""
## The weapon in SwordCombat's terms, on both bodies (null when unarmed), and the player of its attack clips.
var equipment: RefCounted
var animation_player: AnimationPlayer

static func spawn(parent: Node3D, path: String, at := Vector3.ZERO) -> Node3D:
	var actor := preload("res://scripts/character_edit/saved_character.gd").new()
	actor.recipe_path = path
	actor.position = at
	parent.add_child(actor)
	return actor

func _ready() -> void:
	# The explorer's recipe snapshot (open_field_world.gd); it turns the model to its own axes.
	var explorer := has_meta("field_recipe")
	var in_field := explorer or field_look
	var path := recipe_path if local_name.is_empty() else Store.path_for(local_kind, local_name)
	var record: Dictionary = get_meta("field_recipe") if explorer else Store.read(path)
	if record.is_empty():
		push_error("Character recipe unavailable: " + path)
		return
	display_name = record.name
	character_id = record.kind + "/" + path.get_file().get_basename()
	var data: Dictionary = record.recipe
	if record.kind == "mini":
		model = Mini.new()
		model.combat.field_toon = in_field
		add_child(model)
		if explorer:
			data = data.duplicate(true)
			data.sheathed = get_meta("sheathed", data.sheathed)
			if has_meta("loadout"):
				var choice: int = Store.Appearance.MINI_WEAPONS.keys().find(get_meta("loadout"))
				data.settings.weapon = maxi(0, choice)
		model.build(data)
		animation_player = model.combat.player
		if model.combat.kind != "": equipment = model.combat.gear
	else:
		model = Standard.new()
		model.field_toon = in_field
		model.set_meta("night_shade", model.field_toon)
		model.body_id = "base_standard_%s_%s" % [data.sex, data.base]
		model.head_id = "human_%s_%s" % [data.sex, data.base]
		model.character_id = character_id
		model.display_name = display_name
		model.auto_blink = true
		add_child(model)
		animation_player = model.animation_player
		Store.Appearance.apply_appearance(model, data)
		var w: Dictionary = data.wardrobe
		model.dress(w.outfit, w.gear, Color.html(w.dye), w.cape, Color.html(w.cape_color))
		equipment = Motion.equip(model, get_meta("loadout", w.weapon), get_meta("sheathed", data.sheathed))
	if explorer:
		model.rotation.y = PI / 2.0
		# Marks where the field puts the damage numbers and the SRPG HP gauge, as the roster scenes' labels do.
		var label := Label3D.new()
		label.name = "NameLabel"
		label.text = display_name
		label.position.y = 1.9 * model.size_ratio() if model is Mini else model.standing_height_m() * FIELD_SCALE + 0.25
		label.hide()
		add_child(label)
	if in_field:
		model.scale *= FIELD_SCALE
		if model is Mini:
			for material: ShaderMaterial in model.materials:
				material.set_shader_parameter("field_toon", true)
	play_animation("idle")
	if expression != "" and not set_expression(expression):
		push_warning("Expression unavailable: " + expression)
	if talk != "" and not set_talk(talk):
		push_warning("Talk unavailable: " + talk)

## Changes the face of a mini character; "" puts its own back. False on a standard body or for an unknown id.
func set_expression(id: String) -> bool:
	if not model is Mini or not model.set_expression(id): return false
	expression = id
	return true

## Starts a mini character talking, only the mouth moving; "" stops. False on a standard body or for an unknown id.
func set_talk(id: String) -> bool:
	if not model is Mini or not model.set_talk(id): return false
	talk = id
	return true

func play_animation(clip: String) -> bool:
	if not model: return false
	if model is Mini:
		var index := ["idle", "walk", "run", "gallop"].find(clip)
		if index < 0: return false
		if model.pace == index: return true
		model.pace = index
		return true
	return model.play_animation(Motion.clip(equipment, clip))

## The mini body's poser, null on a standard one (whose clips the animation_player plays itself).
func mini() -> Node3D:
	return model.combat if model is Mini else null

## Whether the edit screen of the body offers the loadout.
static func has_loadout(loadout: String, on_mini: bool) -> bool:
	return loadout == "none" or loadout in (Store.Appearance.MINI_WEAPONS if on_mini else Store.Appearance.WARDROBE.weapon)
