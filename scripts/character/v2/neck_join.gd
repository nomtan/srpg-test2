extends RefCounted
## Canonicalise the two exported cut loops and carry a bind-space blend mask in CUSTOM2.
## The mask stays on the neck through animation, head scaling and blend shapes.

static func prepare(source: ArrayMesh, cut: Dictionary, head := false, sculpt := Callable(), filter_indices := Callable()) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = source.blend_shape_mode
	for shape in source.get_blend_shape_count(): mesh.add_blend_shape(source.get_blend_shape_name(shape))
	var centre: Array = cut["centre"]
	var origin := Vector3(float(centre[0]), float(cut["z"]), -float(centre[1]))
	var count := int(cut.get("loop_vertices", 32))
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var shapes := source.surface_get_blend_shape_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if filter_indices.is_valid():
			arrays[Mesh.ARRAY_INDEX] = filter_indices.call(vertices, arrays[Mesh.ARRAY_INDEX])
		var mask := PackedFloat32Array()
		mask.resize(vertices.size() * 4)
		for index in vertices.size():
			if sculpt.is_valid():
				var rest := vertices[index]
				mask[index * 4 + 1] = rest.x
				mask[index * 4 + 2] = rest.y
				mask[index * 4 + 3] = rest.z
				var shift: Vector3 = sculpt.call(rest)
				vertices[index] += shift
				if source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					for shape: Array in shapes:
						shape[Mesh.ARRAY_VERTEX][index] += shift
			var p := vertices[index] - origin
			var radial := Vector2(p.x, p.z).length()
			var distance := Vector2(p.y, maxf(radial - float(cut["radius"]), 0.0)).length()
			mask[index * 4] = 1.0 - smoothstep(0.0, 0.014, distance)
			if head and radial < float(cut["radius"]) + 0.01 and absf(p.y) < 0.004:
				# Include the tiny triangles left next to the resampled loop, not just its 32 vertices.
				var overlap := Vector3.DOWN * 0.001 * (1.0 - smoothstep(0.0, 0.004, absf(p.y)))
				vertices[index] += overlap
				if source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					for shape: Array in shapes:
						var positions: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
						positions[index] += overlap
						shape[Mesh.ARRAY_VERTEX] = positions
			if absf(p.y) > 0.00001 or absf(radial - float(cut["radius"])) > 0.00001: continue
			vertices[index] = _snap(vertices[index], origin, count) + (Vector3.DOWN * 0.001 if head else Vector3.ZERO)
			# Normalised blend shapes contain absolute positions, relative shapes contain deltas.
			for shape: Array in shapes:
				var positions: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
				if source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					positions[index] = _snap(positions[index], origin, count) + (Vector3.DOWN * 0.001 if head else Vector3.ZERO)
				else:
					positions[index] = _snap(p + origin + positions[index], origin, count) + (Vector3.DOWN * 0.001 if head else Vector3.ZERO) - vertices[index]
				shape[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals(arrays[Mesh.ARRAY_NORMAL], vertices, origin, mask)
		arrays[Mesh.ARRAY_TANGENT] = null
		if source.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
			for shape: Array in shapes:
				shape[Mesh.ARRAY_NORMAL] = _normals(shape[Mesh.ARRAY_NORMAL], vertices, origin, mask)
				shape[Mesh.ARRAY_TANGENT] = null
		arrays[Mesh.ARRAY_CUSTOM2] = mask
		var flags := source.surface_get_format(surface) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		for shift in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
			flags |= source.surface_get_format(surface) & (7 << shift)
		flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
		mesh.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays, shapes, {}, flags)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
		mesh.surface_set_name(surface, source.surface_get_name(surface))
	return mesh

static func _normals(value: Variant, vertices: PackedVector3Array, origin: Vector3, mask: PackedFloat32Array) -> Variant:
	if not value is PackedVector3Array: return value
	var normals: PackedVector3Array = value
	if normals.size() != vertices.size(): return value
	for index in vertices.size():
		if mask[index * 4] <= 0.0: continue
		var radial := vertices[index] - origin
		radial.y = 0.0
		normals[index] = normals[index].lerp(radial.normalized(), mask[index * 4]).normalized()
	return normals

static func _snap(point: Vector3, origin: Vector3, count: int) -> Vector3:
	var p := point - origin
	var angle := snappedf(atan2(p.z, p.x), TAU / count)
	var radius := snappedf(Vector2(p.x, p.z).length(), 0.001)
	return origin + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
