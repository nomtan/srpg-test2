extends Node3D
## Place in any 3D scene, or call spawn() with a user:// or res:// path.
const Store := preload("res://scripts/character_edit/character_store.gd")
const Standard := preload("res://scripts/character_edit/preview_character.gd")
const Mini := preload("res://scripts/character_edit/mini_model.gd")
const SwordCombat := preload("res://scripts/world_jrpg/sword_combat.gd")

@export_file("*.json") var recipe_path := ""
@export var local_name := ""
@export_enum("standard", "mini") var local_kind := "standard"
var model: Node3D
var display_name := ""
var character_id := ""
var equipment: RefCounted

static func spawn(parent: Node3D, path: String, at := Vector3.ZERO) -> Node3D:
	var actor := preload("res://scripts/character_edit/saved_character.gd").new()
	actor.recipe_path = path
	actor.position = at
	parent.add_child(actor)
	return actor

func _ready() -> void:
	var path := recipe_path if local_name.is_empty() else Store.path_for(local_kind, local_name)
	var record: Dictionary = get_meta("field_recipe") if has_meta("field_recipe") else Store.read(path)
	if record.is_empty():
		push_error("Character recipe unavailable: " + path)
		return
	display_name = record.name
	character_id = record.kind + "/" + path.get_file().get_basename()
	var data: Dictionary = record.recipe
	if record.kind == "mini":
		model = Mini.new()
		model.combat.field_toon = has_meta("field_recipe")
		add_child(model)
		if has_meta("field_recipe"):
			data = data.duplicate(true)
			data.sheathed = get_meta("sheathed", data.sheathed)
			if has_meta("loadout"):
				var choice: int = Store.Appearance.WARDROBE.weapon.keys().find(get_meta("loadout"))
				data.settings.weapon = maxi(0, choice)
		model.build(data)
	else:
		model = Standard.new()
		model.field_toon = has_meta("field_recipe")
		model.set_meta("night_shade", model.field_toon)
		model.body_id = "base_standard_%s_%s" % [data.sex, data.base]
		model.head_id = "human_%s_%s" % [data.sex, data.base]
		model.character_id = character_id
		model.display_name = display_name
		model.auto_blink = true
		add_child(model)
		Store.Appearance.apply_appearance(model, data)
		var w: Dictionary = data.wardrobe
		model.dress(w.outfit, w.gear, Color.html(w.dye), w.cape, Color.html(w.cape_color))
		var weapon: String = get_meta("loadout", w.weapon)
		if weapon not in ["", "none"]:
			model.set_meta("loadout", weapon)
			model.set_meta("sheathed", get_meta("sheathed", data.sheathed))
			var combat := SwordCombat.new()
			if combat.install(model, model.animation_player):
				equipment = combat
				model.held = "" if combat.stowed else weapon
	if has_meta("field_recipe"):
		model.rotation.y = PI / 2.0
		model.scale *= 1.5
		if model is Mini:
			for material: ShaderMaterial in model.materials:
				material.set_shader_parameter("field_toon", true)
	play_animation("idle")

func play_animation(clip: String) -> bool:
	if not model: return false
	if model is Mini:
		var index := ["idle", "walk", "run"].find(clip)
		if index < 0: return false
		if model.pace == index: return true
		model.pace = index
		return true
	if equipment and equipment.idle_clip != "":
		clip = {"idle": equipment.idle_clip, "walk": equipment.walk_clip, "run": equipment.run_clip}.get(clip, clip)
	return model.play_animation(clip)
