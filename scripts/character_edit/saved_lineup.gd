extends Node3D
## Every character saved in the edit screens, standing side by side in a field scene. The row runs along the node's
## local X, centred on it, the characters facing local +Z; it is read from the saves each time the map starts. A child
## of open_field_world.gd: clear_radius keeps trees out of the row.
const Saved := preload("res://scripts/character_edit/saved_character.gd")

## Metres between neighbours along the row.
@export var spacing := 2.0
## World XZ the row turns to face (e.g. the explorer's spawn); zero keeps the scene rotation.
@export var face_toward := Vector2.ZERO
## Radius (m) of the clearing the field world keeps free of trees and bushes around the row.
@export var clear_radius := 7.0

func _ready() -> void:
	var entries := Saved.Store.all_saved()
	for index in entries.size():
		var actor := Saved.new()
		actor.recipe_path = entries[index].path
		actor.field_look = true
		actor.position.x = (index - (entries.size() - 1) * 0.5) * spacing
		add_child(actor)
	# The world builds its terrain in its own _ready, after its children's.
	_settle.call_deferred()

func _settle() -> void:
	if face_toward != Vector2.ZERO:
		rotation.y = atan2(face_toward.x - position.x, face_toward.y - position.z)
	var world := get_parent()
	if not world.has_method("get_gameplay_height"): return
	for actor: Node3D in get_children():
		var at := actor.global_position
		actor.global_position.y = world.get_gameplay_height(at.x, at.z)
