extends MeshInstance3D
## The field's battle cells under the figure of an edit screen, so its size reads as it will on the map.
const SHADER := preload("res://scripts/character_edit/field_floor.gdshader")
## Metres per cell on the field: open_field_world.gd CELL_SIZE * TACTICAL_SPAN (kept equal by check_monster_editor.gd).
const CELL := 1.5

var paint := ShaderMaterial.new()


## field_scale: how much larger the figure stands on the field than in this screen.
func _init(field_scale := 1., shadow := 0.) -> void:
	paint.shader = SHADER
	# Under every other see-through thing: effects, hair, cloth.
	paint.render_priority = -1
	paint.set_shader_parameter("cell", CELL / field_scale)
	paint.set_shader_parameter("shadow", shadow)
	var plane := PlaneMesh.new()
	plane.size = Vector2(140, 140)
	plane.material = paint
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A unit stands in the middle of its cells: inside a cell for 1, on a crossing for 2. tail: how many more it is long than wide.
func stand(footprint: int, tail := 0) -> void:
	paint.set_shader_parameter("offset", Vector2(footprint % 2, (footprint + tail) % 2) * .5)


## solid: hides what is under the ground, for a monster that stands in it.
func bury(solid: bool) -> void:
	paint.set_shader_parameter("solid", 1. if solid else 0.)


func look(center: Vector3, view_height: float) -> void:
	paint.set_shader_parameter("center", Vector2(center.x, center.z))
	paint.set_shader_parameter("fade_radius", view_height * 1.5)


func shade(body: Vector3, half: Vector2) -> void:
	paint.set_shader_parameter("body", Vector2(body.x, body.z))
	paint.set_shader_parameter("body_size", half)
