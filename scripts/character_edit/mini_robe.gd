extends RefCounted
## Robes 0006 and 0007 for mini_model.gd. Each source is a whole bald character in one connected mesh, made on the
## proportions of the base body: cut(…) takes the head off and marks how the rest moves, for the shader:
## UV2 = weight of the arm, weight of the cape; COLOR = zero in red, green or blue for the front, back or side of a skirt.

## Depth to bring the model back over the base body, then the half axes of the lining of the skirt around the legs.
const FITS := {
	"armor/0006": {"back": 0., "skirt": Vector2(.200,.130), "legs": Vector2(.78,.92)},
	"armor/0007": {"back": .087, "skirt": Vector2(.165,.115), "legs": Vector2(.86,.96)},
}
const ARMPIT := .53
const WAIST := .45
const CROWN := .70
const COLLAR := .585
const CHIN := .668
static var cache := {}

static func cut(folder: String, mesh: Mesh, texture: Texture2D) -> ArrayMesh:
	if cache.has(folder): return cache[folder]
	var fit: Dictionary = FITS[folder]
	var paint := texture.get_image()
	if paint.is_compressed(): paint.decompress()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size(): points[i].z -= fit.back
	var weld := _weld(points)
	var indices := _strip_head(points, arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_INDEX], weld, paint,
		folder == "armor/0007")
	arrays[Mesh.ARRAY_VERTEX] = points
	var cape := _cape(points, indices, weld)
	_mark(arrays, cape, fit)
	arrays[Mesh.ARRAY_INDEX] = _part_sleeves(points, indices, cape)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cache[folder] = result
	return result

# One id for all the vertices split at a seam of the atlas.
static func _weld(points: PackedVector3Array) -> PackedInt32Array:
	var ids := {}
	var weld := PackedInt32Array()
	weld.resize(points.size())
	for i in points.size():
		var key := Vector3i((points[i]*20000.).round())
		if not ids.has(key): ids[key] = i
		weld[i] = ids[key]
	return weld

# Follow the painted skin down from the head to the edge of the collar. The hands are not connected to it by skin.
static func _strip_head(points: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array,
		weld: PackedInt32Array, paint: Image, notched: bool) -> PackedInt32Array:
	var size := paint.get_size()
	var notch := PackedInt32Array()
	var kept := PackedInt32Array()
	var skin := PackedInt32Array()
	var head := {}
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var y := (points[a].y+points[b].y+points[c].y)/3.
		if y > CROWN:
			for v: int in [a,b,c]: head[weld[v]] = true
			continue
		# The collar of robe 0007 is painted on the same faces as the throat in its notch: keep them whole.
		# The shader leaves the skin out by its colour.
		if notched and y > COLLAR and y < CHIN and (points[a].z+points[b].z+points[c].z)/3. > .025:
			notch.append_array([a,b,c])
			continue
		if y > COLLAR:
			var uv := (uvs[a]+uvs[b]+uvs[c])/3.
			var colour := paint.get_pixel(posmod(int(uv.x*size.x),size.x),posmod(int(uv.y*size.y),size.y))
			var warm := colour.r-colour.b
			# Gold trim is yellower, the leather hood darker.
			if colour.r > .60 and warm > .18 and colour.r-colour.g > .47*warm:
				skin.append_array([a,b,c])
				continue
		kept.append_array([a,b,c])
	var grown := true
	while grown:
		grown = false
		var rest := PackedInt32Array()
		for i in range(0, skin.size(), 3):
			if head.has(weld[skin[i]]) or head.has(weld[skin[i+1]]) or head.has(weld[skin[i+2]]):
				for k in 3: head[weld[skin[i+k]]] = true
				grown = true
			else:
				rest.append_array([skin[i],skin[i+1],skin[i+2]])
		skin = rest
	kept.append_array(skin)
	# Slivers of the jaw painted half as collar are left with every corner on the removed skin.
	var clean := PackedInt32Array()
	for i in range(0, kept.size(), 3):
		if not (head.has(weld[kept[i]]) and head.has(weld[kept[i+1]]) and head.has(weld[kept[i+2]])):
			clean.append_array([kept[i],kept[i+1],kept[i+2]])
	clean.append_array(notch)
	return clean

# The cape hangs clear of the skirt below the waist: take what is connected to its train there.
static func _cape(points: PackedVector3Array, indices: PackedInt32Array, weld: PackedInt32Array) -> PackedByteArray:
	var parent := range(points.size())
	var root := func(v: int) -> int:
		while parent[v] != v:
			parent[v] = parent[parent[v]]
			v = parent[v]
		return v
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		if maxf(points[a].y, maxf(points[b].y, points[c].y)) > WAIST: continue
		var first: int = root.call(weld[a])
		parent[root.call(weld[b])] = first
		parent[root.call(weld[c])] = first
	var trains := {}
	for v in indices:
		if points[v].z < -.20 and points[v].y < .20: trains[root.call(weld[v])] = true
	var cape := PackedByteArray()
	cape.resize(points.size())
	if trains.is_empty(): return cape
	for v in points.size():
		var p := points[v]
		if p.y <= WAIST: cape[v] = int(trains.has(root.call(weld[v])))
		elif p.y < ARMPIT: cape[v] = int(p.z < -.092 or (p.z < -.046 and absf(p.x) > .15))
	return cape

# Whether a point below the armpit is a sleeve or a hand, beside the trunk and the pouches.
static func _on_arm(p: Vector3) -> bool:
	var x := absf(p.x)
	if p.y < .36 or p.y > ARMPIT: return false
	return x > (lerpf(.200,.150,(p.y-.36)/.08) if p.y < .44 else lerpf(.150,.115,(p.y-.44)/.09))

# The right sleeve of robe 0007 is fused with the folds of the cape behind it. A swinging arm would draw the faces
# between them out into a web: leave them out. The gap stays hidden between the two.
static func _part_sleeves(points: PackedVector3Array, indices: PackedInt32Array, cape: PackedByteArray) -> PackedInt32Array:
	if not 1 in cape: return indices
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var hanging := 0
		var sleeve := 0
		for k in 3:
			var v := indices[i+k]
			if cape[v]: hanging += 1
			elif _on_arm(points[v]): sleeve += 1
		if hanging == 0 or sleeve == 0: kept.append_array([indices[i],indices[i+1],indices[i+2]])
	return kept

static func _mark(arrays: Array, cape: PackedByteArray, fit: Dictionary) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights := PackedVector2Array()
	var marks := PackedColorArray()
	weights.resize(points.size())
	marks.resize(points.size())
	marks.fill(Color.WHITE)
	var has_cape := 1 in cape
	for i in points.size():
		var p := points[i]
		# The base body bends its shoulders along the same slope.
		var arm := smoothstep(.098, .145, absf(p.x)+(p.y-.55)*.52)
		var hung := 0.
		if cape[i]:
			# Its outer folds touch the sleeves, so near the shoulders they go along with the arms.
			hung = 1.-smoothstep(.15,.21,absf(p.x))*smoothstep(.36,.50,p.y)
			arm = 1.-hung
			marks[i] = Color(1,0,1)
		elif p.z > .052 and p.y > .43 and p.y < .56 and absf(p.x) < .215:
			# The front of the mantle, and the cord hanging from it to the sleeve: share the swing out along them.
			arm = lerpf(smoothstep(.10,.22,absf(p.x)), arm, smoothstep(.47,.56,p.y))
		elif _on_arm(p):
			arm = maxf(arm, 1.-smoothstep(.46,ARMPIT,p.y))
		elif p.y < WAIST:
			arm = 0.
			var ring := Vector2(p.x, p.z)/(fit.skirt as Vector2)
			var skirt := smoothstep(fit.legs.x, fit.legs.y, ring.length())*smoothstep(.055,.075,p.y)
			# Above the legs the shader fades the skirt into the belt by height.
			var facing := ring.normalized()
			var fore := facing.y*facing.y*skirt
			# Slim the hidden thighs, which would come through the cloth in a wide stance.
			var slim := .45*(1.-skirt)*smoothstep(.10,.17,p.y)*(1.-smoothstep(.29,.33,p.y))
			points[i] = p.lerp(Vector3(signf(p.x)*.085,p.y,0.), slim)
			marks[i] = Color(1.-(fore if p.z > 0. else 0.), 1.-(fore if p.z < 0. else 0.), 1.-facing.x*facing.x*skirt)
		elif has_cape and p.y > ARMPIT and p.z < -.03:
			# The back of the mantle runs on into the cape: let it leave the shoulders gradually.
			hung = (1.-smoothstep(ARMPIT,.61,p.y))*smoothstep(.03,.055,-p.z)*(1.-smoothstep(.15,.21,absf(p.x)))
			arm *= 1.-hung
		weights[i] = Vector2(arm, hung)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_COLOR] = marks
