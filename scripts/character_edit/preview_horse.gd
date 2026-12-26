extends Node3D

const MODEL := "res://assets/characters/tripo/horse/0001/model.glb"
const Gait := preload("res://scripts/character_edit/horse_gait.gd")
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
var gait := Gait.new()
var phase := 0.0
var bounce := 0.0
var last_place := Vector3.INF
var speed := 0.0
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
	material.set_shader_parameter("hinges", gait.hinges)
	material.set_shader_parameter("fetlocks", gait.fetlocks)
	material.set_shader_parameter("saddle", Gait.SADDLE)
	material.set_shader_parameter("withers", Gait.WITHERS)
	_show_gait()
	var hair: Image = (load(HAIR_MASK) as Texture2D).get_image()
	if hair.is_compressed(): hair.decompress()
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
		# White on the tail, which touches the right hock but must not follow the leg.
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var marks := PackedColorArray()
		marks.resize(vertices.size())
		marks.fill(Color.BLACK)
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
			if maxf(a.z, maxf(b.z, c.z)) < -0.2:
				var uv := (uvs[indices[i]] + uvs[indices[i+1]] + uvs[indices[i+2]]) / 3.0
				var texel := Vector2i(uv * Vector2(hair.get_size())).clamp(Vector2i.ZERO, hair.get_size() - Vector2i.ONE)
				if hair.get_pixelv(texel).r > 0.5:
					for corner in 3: marks[indices[i+corner]] = Color.WHITE
		arrays[Mesh.ARRAY_INDEX] = kept
		arrays[Mesh.ARRAY_COLOR] = marks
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


## pace: 0 stands, 1 walks, 2 trots, 3 gallops. The stride keeps up with the ground the horse covers.
func advance(pace: int, delta: float) -> void:
	phase = fmod(phase + delta * (13.0 if pace == 3 else 10.0 if pace == 2 else 6.0 if pace == 1 else 1.8), TAU)
	gait.advance(pace, _ground_speed(delta) if pace > 0 else 0.0, delta)
	bounce = gait.bounce + 0.002 * sin(phase) * gait.weights[0]
	_show_gait()


## Mesh lengths covered per second, evened out over a few frames; -1 for a horse shown on the spot.
func _ground_speed(delta: float) -> float:
	var place := global_position
	var moved := Vector2(place.x - last_place.x, place.z - last_place.z).length() if last_place.is_finite() else 0.0
	last_place = place
	if delta > 0.0:
		var now := minf(moved / (delta * SIZE * global_basis.get_scale().x), 20.0)
		speed = lerpf(speed, now, 1.0 - exp(-12.0 * delta))
	return speed if speed > 0.05 else -1.0


func _show_gait() -> void:
	material.set_shader_parameter("angles", gait.angles)
	material.set_shader_parameter("stretches", gait.stretches)
	material.set_shader_parameter("bounce", bounce)
	material.set_shader_parameter("pitch", gait.pitch)
	material.set_shader_parameter("nod", gait.nod)
	var w := gait.weights
	material.set_shader_parameter("sway", 0.022 * w[0] * sin(phase) + (0.035 * w[1] + 0.030 * w[2] + 0.02 * w[3]) * sin(TAU * gait.cycle))
	material.set_shader_parameter("stream", 0.10 * w[1] + 0.45 * w[2] + 1.0 * w[3] - (0.06 * w[2] + 0.12 * w[3]) * cos(TAU * gait.cycle))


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
		rein(side, (gait.trunk(Vector3(side * 0.035, 0.735, 0.13)) + Vector3.UP * (bounce - gait.bounce)) * SIZE)


func rein(side: float, grip: Vector3) -> void:
	var bit := (gait.head(Vector3(side*0.065, 0.731, 0.441)) + Vector3.UP * (bounce - gait.bounce)) * SIZE
	var previous := grip
	for i in 12:
		var t := (i+1)/12.0
		var point := grip.lerp(bit,t) + Vector3(side*0.067,-0.045,0)*sin(PI*t)
		var segment := straps[i if side > 0 else i+12]
		segment.position = (previous+point)*0.5
		segment.look_at(to_global(point))
		segment.scale.z = previous.distance_to(point)+0.002
		previous = point
