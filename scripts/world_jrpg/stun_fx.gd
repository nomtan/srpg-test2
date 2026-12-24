extends Node3D
## Stars circling over a stunned character's head (EnemyCharacter.stun, the field's sparring partner). They pop out, go
## round and shrink away over `seconds`, then the node frees itself; stop() ends them early.
const STARS := 4
const TURN := 4.6 # radians per second round the head
const POP := .18
const FADE := .3
const FILL := Color(1., .84, .2)
const INK := Color(.1, .07, .05)

## Seconds left.
var seconds := 0.
## The orbit's, in metres.
var radius := .35
## Where the head is, in world space.
var head := Callable()
var _age := 0.
var _stars: Array[MeshInstance3D] = []

func _ready() -> void:
	top_level = true
	var mesh := _star()
	for index in STARS:
		var star := MeshInstance3D.new()
		star.mesh = mesh
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(star)
		_stars.append(star)
	_place()

func stop() -> void:
	seconds = minf(seconds, FADE)

func _process(delta: float) -> void:
	_age += delta
	seconds -= delta
	if seconds <= 0.:
		queue_free()
		return
	_place()

func _place() -> void:
	if head.is_valid(): global_position = head.call()
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var facing := camera.global_basis if camera else Basis.IDENTITY
	var pop := clampf(_age / POP, 0., 1.)
	# Past its size, then back to it.
	var size := (1. + .5 * sin(pop * PI)) * pop * smoothstep(0., FADE, seconds) * radius * .72
	for index in _stars.size():
		var at := _age * TURN + index * TAU / _stars.size()
		var out := Vector3(cos(at), .22 * sin(at * 2. + 1.), sin(at)) * radius * lerpf(.4, 1., pop)
		var turn := facing * Basis(Vector3.BACK, .5 * sin(_age * 5. + index * 2.))
		_stars[index].transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size, .001)), out)

## A five-pointed star on a larger ink one, about one across, facing +Z.
static func _star() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	for layer: Array in [[.5, 0., INK], [.36, .01, FILL]]:
		for index in 10:
			var ends := []
			for corner in [index, index + 1]:
				var reach: float = layer[0] * (1. if corner % 2 == 0 else .5)
				ends.append(Vector3(sin(corner * TAU / 10.) * reach, cos(corner * TAU / 10.) * reach, layer[1]))
			vertices.append_array([Vector3(0, 0, layer[1]), ends[0], ends[1]])
			for i in 3: colors.append(layer[2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	return mesh
