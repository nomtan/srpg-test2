extends MeshInstance3D
## The empty quiver the bow's stances wear at the right hip (mini_weapon_stances.gd, quiver): a wooden cup with a rim
## and a leather body, narrowing to its foot. Its origin is the middle of the mouth, its body along -Y.

# Along the body: how far from the mouth, how wide, which colour. Doubled points keep an edge sharp.
const PROFILE := [[0., .043, 0], [.016, .045, 0], [.016, .041, 1], [.062, .038, 1], [.062, .0415, 0], [.076, .041, 0],
	[.076, .035, 2], [.285, .028, 2], [.303, .021, 2], [.31, 0., 2]]
const INSIDE := [[0., .043, 0], [0., .035, 0], [.055, .031, 3], [.055, 0., 3]]
# Rim, wood, leather, the dark inside.
const COLORS := [Color("8a6238"), Color("6f4a2a"), Color("5a3a28"), Color("23160f")]
const SIDES := 18

static var _made: ArrayMesh


func _init() -> void:
	name = "Quiver"
	if _made == null: _made = _build()
	mesh = _made


static func _build() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shell: Array in [PROFILE, INSIDE]:
		for ring in shell.size() - 1:
			var a: Array = shell[ring]
			var b: Array = shell[ring + 1]
			if a[0] == b[0] and a[1] == b[1]: continue
			# Outward for the body, inward (toward the axis) for the inside.
			var slope := Vector2(b[0] - a[0], b[1] - a[1]).normalized()
			var out := slope.x
			var up := slope.y
			for side in SIDES:
				var corners := []
				for corner: Array in [[a, side], [a, side + 1], [b, side + 1], [b, side]]:
					var angle: float = TAU * corner[1] / SIDES
					var way := Vector3(cos(angle), 0, sin(angle))
					var normal := (way * out + Vector3.UP * up).normalized()
					if shell == INSIDE: normal = Vector3.UP if a[0] == b[0] else -way
					corners.append([way * corner[0][1] + Vector3.DOWN * corner[0][0], normal, Vector2((b[2] + .5) / COLORS.size(), float(corner[1]) / SIDES)])
				var order := [0, 1, 2, 0, 2, 3]
				# Front faces wind clockwise seen from their normal's side.
				var face: Vector3 = (corners[1][0] - corners[0][0]).cross(corners[2][0] - corners[0][0])
				if face.is_zero_approx(): face = (corners[2][0] - corners[0][0]).cross(corners[3][0] - corners[0][0])
				if face.dot(corners[0][1] + corners[2][1]) > 0.: order = [0, 2, 1, 0, 3, 2]
				for index: int in order:
					tool.set_normal(corners[index][1])
					tool.set_uv(corners[index][2])
					tool.add_vertex(corners[index][0])
	var made := tool.commit()
	made.surface_set_material(0, _material())
	return made


## The colours as a texture, grained along the body: the field's toon shading takes a weapon's albedo from one.
static func _material() -> StandardMaterial3D:
	var wide := 8
	var image := Image.create(COLORS.size() * wide, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		var grain := 1. + .10 * sin(y * 1.9) * sin(y * .77 + 1.)
		for x in image.get_width():
			image.set_pixel(x, y, (COLORS[x / wide] as Color) * grain)
	var material := StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.roughness = .9
	return material
