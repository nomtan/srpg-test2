extends Node3D
## The saved mini characters side by side, beside the one being edited (mini_editor.gd).

signal changed
const Store := preload("res://scripts/character_edit/character_store.gd")
const Actor := preload("res://scripts/character_edit/saved_character.gd")
const SPACING := 0.9
var actors: Array[Node3D] = []
var _run := 0

## Reads the saves again, personal ones first; one saved to both places with the same content stands once.
## Builds one character a frame, since each loads its own parts.
func refresh() -> void:
	_run += 1
	var run := _run
	for child in get_children(): child.queue_free()
	actors.clear()
	changed.emit()
	var seen := {}
	for project: bool in [false, true]:
		for title in Store.list_names("mini", project):
			var path := Store.path_for("mini", title, project)
			var record := Store.read(path)
			if record.get("kind") != "mini": continue
			var content := JSON.stringify([record.name, record.recipe], "", true)
			if seen.has(content): continue
			seen[content] = true
			await get_tree().process_frame
			if run != _run: return # refreshed again meanwhile
			var actor := Actor.spawn(self, path, Vector3(actors.size() * SPACING, 0, 0))
			add_child(caption(actor.display_name, actor.position.x))
			actors.append(actor)
			changed.emit()

## Turns every character on its own spot.
func turn(angle: float) -> void:
	for actor in actors: actor.model.pivot.rotation.y = angle

func tallest() -> float:
	var height := 0.0
	for actor in actors: height = maxf(height, actor.model.standing_height_m())
	return height

static func caption(text: String, x := 0.0) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = 40
	label.outline_size = 0
	label.modulate = Color("444855")
	label.pixel_size = 0.0018
	label.width = SPACING * 0.94 / label.pixel_size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(x, -0.08, 0)
	return label
