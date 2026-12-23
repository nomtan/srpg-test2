extends Node3D

const MODEL := "res://assets/characters/tripo/horse/0001/model.glb"
const HAIR_MASK := "res://assets/characters/tripo/horse/0001/hair_mask.png"
# The painted colour of the mane and tail.
const HAIR_COLOR := "3d3f41"
const SIZE := 1.32
## Shader parameter of each colour in a mini character's recipe.
const COLORS := {"horse_color": "tint", "horse_mane": "mane_tint", "horse_tail": "tail_tint"}
# Saddle centre in the source mesh, independent of the bounding box origin.
const CENTER_X := 0.044
# Height of the rider's hip joints in the source mesh. The seat of the saddle bottoms out at
# y = 0.647 just behind its centre, and the mini's seat sits a little below its hip joints.
const SEAT := 0.67
var material := ShaderMaterial.new()
var phase := 0.0
var bounce := 0.0
var straps: Array[MeshInstance3D] = []


func _ready() -> void:
	var horse: Node
	if ResourceLoader.exists(MODEL):
		horse = (load(MODEL) as PackedScene).instantiate()
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(MODEL, state) != OK:
			push_error("Cannot load horse 0001")
			return
		horse = doc.generate_scene(state)
	add_child(horse)
	horse.scale = Vector3.ONE * SIZE
	material.shader = preload("res://scripts/character_edit/horse.gdshader")
	material.set_shader_parameter("hair_mask", load(HAIR_MASK))
	for mesh: MeshInstance3D in horse.find_children("*", "MeshInstance3D", true, false):
		material.set_shader_parameter("coat", mesh.get_active_material(0).albedo_texture)
		# The source joins the hooves with thin triangles across the midline.
		# Disconnect those bridges on the preview copy before moving each foot.
		var arrays := mesh.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		# The gait shader and reins also use x = 0 as the centre line.
		for i in vertices.size():
			vertices[i].x -= CENTER_X
		arrays[Mesh.ARRAY_VERTEX] = vertices
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var a := vertices[indices[i]]
			var b := vertices[indices[i+1]]
			var c := vertices[indices[i+2]]
			# Drop the baked ground shadow, which otherwise lifts with the hoof.
			var top := maxf(a.y, maxf(b.y, c.y))
			var bridge := minf(a.x, minf(b.x, c.x)) < 0 and maxf(a.x, maxf(b.x, c.x)) >= 0
			if top < 0.017 or (top < 0.18 and bridge):
				continue
			kept.append_array(indices.slice(i,i+3))
		arrays[Mesh.ARRAY_INDEX] = kept
		var copy := ArrayMesh.new()
		copy.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.mesh = copy
		mesh.material_override = material
		mesh.extra_cull_margin = 0.6
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color("#492812")
	var strip := BoxMesh.new()
	strip.size = Vector3(0.008, 0.012, 1)
	strip.material = leather
	for i in 24:
		var segment := MeshInstance3D.new()
		segment.mesh = strip
		add_child(segment)
		straps.append(segment)


func advance(pace: int, delta: float) -> void:
	var run := pace >= 2
	var moving := pace > 0
	phase = fmod(phase + delta * (13.0 if pace == 3 else 10.0 if run else 6.0 if moving else 1.8), TAU)
	bounce = 0.022 * cos(phase) if run else 0.008 * sin(phase*2) if moving else 0.002 * sin(phase)
	material.set_shader_parameter("phase", phase)
	material.set_shader_parameter("bounce", bounce)
	material.set_shader_parameter("stride", 0.55 if run else 0.28 if moving else 0.0)
	material.set_shader_parameter("gallop", 1.0 if run else 0.0)


## Pitch in radians of the ground under a field-sized horse at `at` heading `ahead`; ground is height(x, z).
static func slope(ground: Callable, at: Vector3, ahead: Vector3) -> float:
	const HALF := 0.75 # hooves to middle
	var step := Vector3(ahead.x, 0, ahead.z).normalized() * HALF
	var rise: float = ground.call(at.x + step.x, at.z + step.z) - ground.call(at.x - step.x, at.z - step.z)
	return clampf(atan2(rise, HALF * 2.0), -0.7, 0.7)


## The colours a mini character's recipe gives its horse; other recipes leave the painted ones.
func dye(settings: Dictionary) -> void:
	var plain := {"horse_color": "ffffff", "horse_mane": HAIR_COLOR, "horse_tail": HAIR_COLOR}
	for key: String in COLORS:
		material.set_shader_parameter(COLORS[key], Color.html(settings.get(key, plain[key])))


## Lays the reins over the front of the saddle while nobody holds them.
func drape() -> void:
	for side: float in [-1.0, 1.0]:
		rein(side, Vector3(side * 0.035, 0.735 + bounce, 0.13) * SIZE)


func rein(side: float, grip: Vector3) -> void:
	var bit := Vector3(side*0.065, 0.731 + bounce, 0.441) * SIZE
	var previous := grip
	for i in 12:
		var t := (i+1)/12.0
		var point := grip.lerp(bit,t) + Vector3(side*0.067,-0.045,0)*sin(PI*t)
		var segment := straps[i if side > 0 else i+12]
		segment.position = (previous+point)*0.5
		segment.look_at(to_global(point))
		segment.scale.z = previous.distance_to(point)+0.002
		previous = point
