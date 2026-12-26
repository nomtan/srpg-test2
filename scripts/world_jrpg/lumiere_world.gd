extends "res://scripts/world_jrpg/frontier_world.gd"

const SouthWard = preload("res://scripts/world_jrpg/south_ward.gd")

func _build_roadside(parent: Node3D) -> void:
	super._build_roadside(parent)
	SouthWard.new().build(self, parent)

func _build_castle(parent: Node3D) -> void:
	super._build_castle(parent)
	var keep := parent.get_node("LumiereCastle")
	var tile := Props.flat(Color("bd5231"), 0.78)
	var gold := Props.flat(Color("edb650"), 0.4)
	var trim := Props.rock_material(Color("f5e3c0"), 0.22)
	var glass := Props.flat(Color("284464"))
	var center := Vector3(CRAG.x, CRAG_TOP, CRAG.y)
	for piece in keep.get_children():
		if piece is MeshInstance3D and (piece.mesh is PrismMesh or (piece.mesh is CylinderMesh and piece.mesh.top_radius == 0.0)):
			piece.material_override = tile
	# Deep eaves, a clerestory at each setback and a gilded lantern finial.
	for tier in [Vector3(4.55, 12, 10.5), Vector3(3.48, 19, 17.2), Vector3(2.52, 24, 22.5)]:
		_part(keep, "cylinder", Vector3(tier.x, 0.42, tier.x + 0.18), center + Vector3.UP * tier.y, trim)
		_part(keep, "cone", Vector3(tier.x + 0.37, 5, 0), center + Vector3.UP * (tier.y + 2.7), tile)
		if tier.y == 12: continue
		for i in 10:
			var a := TAU * i / 10.0
			var pos := center + Vector3(sin(a) * (tier.x - 0.25), tier.z, cos(a) * (tier.x - 0.25))
			_part(keep, "box", Vector3(0.48, 1.45, 0.37), pos, glass, Vector3.UP * a)
	_part(keep, "cylinder", Vector3(0.22, 3, 0.07), center + Vector3.UP * 37, gold)
	_part(keep, "dome", Vector3(0.44, 0.64, 0), center + Vector3.UP * 36.5, gold)

# Carry the town cobbles through the arch, tapering into the farm road.
func _plaza_weight(p: Vector2) -> float:
	var original := super._plaza_weight(p)
	if p.y < 194 or p.y > 234 or absf(p.x - 205) > 9: return original
	var edge := maxf(absf(p.x - 205) - 6.2, absf(p.y - 214) - 17.0)
	return maxf(original, 1.0 - smoothstep(-0.8, 2.0, edge))

func _ready() -> void:
	super._ready()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view=") or arg.begins_with("--spawn="): return
	# Leave sky above the keep and lead the eye up the diagonal road.
	pitch = 0.20
	yaw = -0.39
	_update_camera()
