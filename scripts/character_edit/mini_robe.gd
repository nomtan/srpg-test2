extends RefCounted
## Robes 0006, 0007 and 0009 and armours 0004, 0008 and 0010 to 0012 for mini_model.gd. Each source is a whole bald character in one connected mesh, made on the
## proportions of the base body: cut(…) takes the head off and marks how the rest moves, for the shader:
## UV2 = weight of the arm, weight of the cape; COLOR = zero in red, green or blue for the front, back or side of a skirt,
## and in alpha for the lining of a cape.

## Depth to bring the model back over the base body, then the half axes of the lining of the skirt around the legs.
## Armour 0004 has gaps between its parts, so they are told apart by what they are connected to below two heights:
## "limbs" for the arms and the cape beside the trunk, "thighs" for the legs inside the skirt.
## "cloths": the front and the back of the skirt stay clear of the legs up to this height.
## Robe 0009 has free arms, but its skirt is closed around the legs: "boots" is the axis of the left one, seen below it.
## "train": the cape is a piece of its own up to the armpits, and reaches further to the side than this.
## "loose": the knee plates are pieces of their own. Below the thighs, all that lies behind this depth is legs.
## "hands": how much further forward than those of the base body the source holds its hands.
## "sleeve": from which distance to the side and how far back the cape starts behind the sleeves, up to the armpits.
const FITS := {
	"armor/0004": {"back": .036, "limbs": .50, "thighs": .345, "sleeve": Vector2(.115,-.060)},
	"armor/0006": {"back": 0., "skirt": Vector2(.200,.130), "legs": Vector2(.78,.92)},
	"armor/0007": {"back": .087, "skirt": Vector2(.165,.115), "legs": Vector2(.86,.96)},
	"armor/0008": {"back": .004, "limbs": .525, "thighs": .30, "cloths": .365},
	"armor/0009": {"back": .007, "limbs": .495, "boots": Vector2(.093,.004), "hands": .037},
	"armor/0010": {"back": .028, "limbs": .505, "thighs": .295, "train": .22, "hands": .028},
	"armor/0011": {"back": .004, "limbs": .515, "thighs": .285, "loose": .09},
	"armor/0012": {"back": .055, "limbs": .525, "thighs": .285, "train": .18, "hands": .018},
}
## Outfits 0013 to 0016 come without a head, larger than the base body, with the arms straight out to the sides and the depth
## slanted from the one side to the other. _refit() brings them to the base body. Lengths here are those of the source, in metres.
## "scale": to the base body, and how far the trunk then moves forward.
## "slant": depth gained per metre to the side, at the heights SLANTS.
## "thighs", "cloths" as above and "boots" as above, on the base body. "cape": has one, free of the back up to CAPE_TOP.
## "tails": half axes around the legs, behind which all is coat. Its outside and lining must hang alike, or one comes through the other.
const REFITS := {
	"armor/0013": {"scale": .69, "back": -.006, "slant": [.10,.18,.20,.10], "thighs": .16, "cloths": .25, "tails": Vector2(.19,.115)},
	"armor/0014": {"scale": .67, "back": .010, "slant": [.06,.12,.12,.04], "thighs": .25},
	"armor/0015": {"scale": .69, "back": .0, "slant": [.10,.08,.18,.14], "boots": Vector2(.104,.005)},
	"armor/0016": {"scale": .67, "back": -.004, "slant": [.08,.12,.14,.04], "thighs": .28, "cloths": .34, "cape": true},
}
const CHIP := 300 # vertices: loose pieces up to this size are specks around the clothes
const SLANTS := [.06,.50,.80,.96]
const CAPE_TOP := .70
const SHOULDER := Vector2(.111,.590) # of the base body, where the axis of the sleeve starts
const PALM := .262 # along the arm of the base body
const SOURCE_SHOULDER := .150
const SOURCE_PALM := .435
const SOURCE_WRIST := .370
const SLEEVE_WIDTH := .64
const HAND_SIZE := .72
const ARMPIT := .53
const WAIST := .45
const CROWN := .70
const COLLAR := .585
const CHIN := .668
static var cache := {}

static func fits(folder: String) -> bool:
	return FITS.has(folder) or REFITS.has(folder)

static func cut(folder: String, mesh: Mesh, texture: Texture2D) -> ArrayMesh:
	if cache.has(folder): return cache[folder]
	if REFITS.has(folder):
		cache[folder] = _refit(REFITS[folder], mesh)
		return cache[folder]
	var fit: Dictionary = FITS[folder]
	var paint := texture.get_image()
	if paint.is_compressed(): paint.decompress()
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size(): points[i].z -= fit.back
	if folder == "armor/0009": _smooth_bars(arrays, points)
	var weld := _weld(points)
	var indices := _strip_head(points, arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_INDEX], weld, paint,
		folder == "armor/0007")
	arrays[Mesh.ARRAY_VERTEX] = points
	var cape := _cape(points, indices, weld, fit)
	var arms := PackedByteArray()
	if fit.has("limbs"):
		arms = _connected(points, indices, weld, fit.limbs, func(p: Vector3) -> bool: return absf(p.x) > .33)
		for i in points.size():
			if points[i].y > fit.limbs: arms[i] = int(not cape[i] and _on_arm(points[i]))
		if fit.has("hands"):
			for i in points.size():
				if arms[i] or (points[i].y > ARMPIT and not cape[i]):
					points[i].z -= fit.hands*smoothstep(.13,.28,absf(points[i].x))
			arrays[Mesh.ARRAY_VERTEX] = points
		_mark_parts(arrays, cape, arms,
			_legs(points, indices, weld, fit.thighs, fit.get("cloths", 0.), fit.get("loose", -1.)) if fit.has("thighs") else _boots(points, fit.boots))
	else:
		arms.resize(points.size())
		for i in points.size(): arms[i] = int(_on_arm(points[i]))
		_mark(arrays, cape, fit)
	indices = _part_sleeves(indices, cape, arms)
	arrays[Mesh.ARRAY_INDEX] = indices
	if fit.has("sleeve"): _mark_lining(arrays, cape, weld, paint)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cache[folder] = result
	return result

static func _refit(fit: Dictionary, mesh: Mesh) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var unit := .01 if mesh.get_aabb().size.y > 10. else 1. # some are in centimetres
	for i in points.size():
		var p := points[i]*unit
		var slant: float = fit.slant[0]
		for k in 3: slant = lerpf(slant, fit.slant[k+1], clampf((p.y-SLANTS[k])/(SLANTS[k+1]-SLANTS[k]),0.,1.))
		points[i] = Vector3(p.x, p.y, p.z+slant*p.x)
		normals[i].x -= slant*normals[i].z
	var weld := _weld(points)
	indices = _drop_chips(indices, weld)
	var cape := PackedByteArray()
	cape.resize(points.size())
	if fit.has("cape"):
		cape = _connected(points, indices, weld, CAPE_TOP, func(p: Vector3) -> bool: return p.z < -.17 and p.y < .5)
	# The middle of either sleeve and fist: the arms are not level, nor equally far forward.
	var middles := []
	for side: float in [-1.,1.]:
		for reach: Vector2 in [Vector2(.22,.26), Vector2(.41,.46)]:
			var low := Vector2.INF
			var high := -Vector2.INF
			for i in points.size():
				var p := points[i]
				if p.x*side < reach.x or p.x*side > reach.y or p.y < .70 or cape[i]: continue
				low = low.min(Vector2(p.y,p.z))
				high = high.max(Vector2(p.y,p.z))
			middles.append((low+high)*.5)
	var scale: float = fit.scale
	var arms := PackedFloat32Array()
	arms.resize(points.size())
	var hung := PackedFloat32Array() # the top of the cape, above what _connected() finds
	hung.resize(points.size())
	for i in points.size():
		var p := points[i]
		var side := signf(p.x)
		var x := absf(p.x)
		var trunk := p*scale+Vector3(0.,0.,fit.back)
		var arm := 0. if cape[i] else smoothstep(.115,.195,x)*smoothstep(.665,.700,p.y)
		# The top of the cape hangs on the back of the shoulder: let it leave the trunk gradually.
		if fit.has("cape") and p.y > CAPE_TOP:
			hung[i] = smoothstep(.070,.100,-p.z)*(1.-smoothstep(CAPE_TOP,.82,p.y))
			arm *= 1.-hung[i]
		arms[i] = arm
		points[i] = trunk
		if arm > 0.:
			var first := 0 if side < 0. else 2
			var middle: Vector2 = middles[first].lerp(middles[first+1], (x-.24)/(.435-.24))
			var wrist := PALM-(SOURCE_PALM-SOURCE_WRIST)*HAND_SIZE
			var along := (x-SOURCE_SHOULDER)*wrist/(SOURCE_WRIST-SOURCE_SHOULDER) if x < SOURCE_WRIST else PALM+(x-SOURCE_PALM)*HAND_SIZE
			var off := (Vector2(p.y,p.z)-middle)*lerpf(SLEEVE_WIDTH, HAND_SIZE, smoothstep(.33,SOURCE_WRIST,x))
			var sleeve := Vector3(side*(SHOULDER.x+(along+off.x)*.70710678), SHOULDER.y+(off.x-along)*.70710678,
				lerpf(-.004,.024,clampf((along-.06)/.20,0.,1.))+off.y)
			points[i] = trunk.lerp(sleeve, arm)
			normals[i] = normals[i].rotated(Vector3.BACK, -side*arm*PI*.25)
		normals[i] = normals[i].normalized()
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	var legs := _legs(points, indices, weld, fit.thighs, fit.get("cloths", 0.)) if fit.has("thighs") else _boots(points, fit.boots)
	if fit.has("tails"):
		for i in points.size():
			var p := points[i]
			if p.z < 0. and p.y > fit.thighs: legs[i] *= 1.-smoothstep(.95,1.05,(Vector2(p.x,p.z)/(fit.tails as Vector2)).length())
	var sleeves := PackedByteArray()
	sleeves.resize(points.size())
	for i in points.size(): sleeves[i] = int(arms[i] > .5)
	_mark_parts(arrays, cape, sleeves, legs)
	# The weights of the arms are known better than from where they lie now.
	var weights: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for i in points.size():
		if not cape[i]: weights[i] = Vector2(arms[i], hung[i])
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_INDEX] = _part_sleeves(indices, cape, sleeves)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result

# Leaves out the loose pieces of no more than CHIP vertices.
static func _drop_chips(indices: PackedInt32Array, weld: PackedInt32Array) -> PackedInt32Array:
	var parent := PackedInt32Array(range(weld.size()))
	var roots := PackedInt32Array()
	roots.resize(weld.size())
	for i in range(0, indices.size(), 3):
		var u := weld[indices[i]]
		while parent[u] != u:
			parent[u] = parent[parent[u]]
			u = parent[u]
		for k in [1,2]:
			var v := weld[indices[i+k]]
			while parent[v] != v:
				parent[v] = parent[parent[v]]
				v = parent[v]
			parent[v] = u
	var sizes := PackedInt32Array()
	sizes.resize(weld.size())
	for v in weld.size():
		var u := weld[v]
		while parent[u] != u: u = parent[u]
		roots[v] = u
		sizes[u] += 1
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		if sizes[roots[indices[i]]] > CHIP: kept.append_array([indices[i],indices[i+1],indices[i+2]])
	return kept

# Three stitched bars stand out of the left sleeve of robe 0009. The right one is plain: take its shape there.
# sleeve_bars() in mini.gdshader covers their paint.
static func _smooth_bars(arrays: Array, points: PackedVector3Array) -> void:
	const REACH := .009 # how far around a vertex the plain sleeve is averaged
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Both sleeves as heights out of the arm, over the distance along it and the depth.
	var plain: Array[Vector3] = []
	var plain_normals: Array[Vector3] = []
	var bars := PackedInt32Array()
	for i in points.size():
		var p := points[i]
		var q := Vector3((absf(p.x)-p.y)*.7071, (absf(p.x)+p.y)*.7071, p.z)
		if q.y < .495 or q.x < -.36 or q.x > -.21 or q.z < -.07 or q.z > .09: continue
		if p.x < 0.:
			if normals[i].y-normals[i].x < 0.: continue # the inside of the sleeve
			plain.append(q)
			plain_normals.append(normals[i]*Vector3(-1,1,1))
		elif q.x > -.330 and q.x < -.248 and q.z > -.045 and q.z < .070:
			bars.append(i)
	for i in bars:
		var p := points[i]
		var along := (p.x-p.y)*.7071
		var total := 0.
		var mean := Vector3.ZERO
		var normal := Vector3.ZERO
		var near: Array[Vector4] = []
		for k in plain.size():
			var away := Vector2(plain[k].x-along, plain[k].z-p.z)
			if away.length_squared() > 9.*REACH*REACH: continue
			var weight := exp(-away.length_squared()/(2.*REACH*REACH))
			total += weight
			mean += plain[k]*weight
			normal += plain_normals[k]*weight
			near.append(Vector4(plain[k].x, plain[k].y, plain[k].z, weight))
		if total < .5: continue
		mean /= total
		# The slope of the sleeve around here, by least squares.
		var xx := 1e-7
		var zz := 1e-7
		var xz := 0.
		var xy := 0.
		var zy := 0.
		for n in near:
			var d := Vector3(n.x, n.y, n.z)-mean
			xx += n.w*d.x*d.x
			zz += n.w*d.z*d.z
			xz += n.w*d.x*d.z
			xy += n.w*d.x*d.y
			zy += n.w*d.z*d.y
		var det := xx*zz-xz*xz
		if det < 1e-14: continue
		var height := mean.y+(xy*zz-zy*xz)/det*(along-mean.x)+(zy*xx-xy*xz)/det*(p.z-mean.z)
		# Into the cloth around the bars.
		var amount := smoothstep(-.330,-.318,along)*(1.-smoothstep(-.260,-.248,along)) \
			*smoothstep(-.045,-.033,p.z)*(1.-smoothstep(.060,.070,p.z))
		var out := (height-(p.x+p.y)*.7071)*amount*.7071
		points[i] += Vector3(out,out,0.)
		normals[i] = normals[i].lerp(normal.normalized(),amount).normalized()
	arrays[Mesh.ARRAY_NORMAL] = normals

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
			# Neither is as red as the scarf of armour 0010.
			if colour.r > .60 and warm > .18 and colour.r-colour.g > .47*warm and colour.r-colour.g < .94*warm:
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

# Marks the vertices of the pieces that hold a seed, once the mesh is cut off above a height.
static func _connected(points: PackedVector3Array, indices: PackedInt32Array, weld: PackedInt32Array, height: float,
		seed: Callable) -> PackedByteArray:
	var parent := PackedInt32Array(range(points.size()))
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		if maxf(points[a].y, maxf(points[b].y, points[c].y)) > height: continue
		var u := weld[a]
		while parent[u] != u: # to the root, halving the way for the next
			parent[u] = parent[parent[u]]
			u = parent[u]
		for v: int in [weld[b], weld[c]]:
			while parent[v] != v:
				parent[v] = parent[parent[v]]
				v = parent[v]
			parent[v] = u
	var used := PackedByteArray()
	used.resize(points.size())
	for v in indices: used[v] = 1
	var roots := PackedInt32Array()
	roots.resize(points.size())
	var found := {}
	for v in points.size():
		if points[v].y > height: continue
		var u := weld[v]
		while parent[u] != u: u = parent[u]
		roots[v] = u
		if used[v] and seed.call(points[v]): found[u] = true
	var marks := PackedByteArray()
	marks.resize(points.size())
	for v in points.size():
		if points[v].y <= height: marks[v] = int(found.has(roots[v]))
	return marks

# The cape hangs clear of the skirt below the waist: take what is connected to its train there.
static func _cape(points: PackedVector3Array, indices: PackedInt32Array, weld: PackedInt32Array, fit: Dictionary) -> PackedByteArray:
	if fit.has("train"):
		return _connected(points, indices, weld, ARMPIT, func(p: Vector3) -> bool: return p.y < .20 and absf(p.x) > fit.train)
	var height: float = fit.get("limbs", WAIST)
	var sleeve: Vector2 = fit.get("sleeve", Vector2(.15,-.046))
	var cape := _connected(points, indices, weld, height, func(p: Vector3) -> bool: return p.z < -.20 and p.y < .20)
	if not 1 in cape: return cape
	for v in points.size():
		var p := points[v]
		if p.y > height and p.y < ARMPIT: cape[v] = int(p.z < -.092 or (p.z < sleeve.y and absf(p.x) > sleeve.x))
	return cape

# How far each vertex belongs to the legs rather than to the cloths around them. Known below the height;
# above it, where the two are joined, it spreads from there over the edges of the mesh.
static func _legs(points: PackedVector3Array, indices: PackedInt32Array, weld: PackedInt32Array, height: float,
		cloths := 0., loose := -1.) -> PackedFloat32Array:
	var marks := _connected(points, indices, weld, height,
		func(p: Vector3) -> bool: return p.y < .02 or (p.y < .25 and p.z < loose))
	var legs := PackedFloat32Array()
	legs.resize(points.size())
	for v in points.size(): legs[v] = float(marks[v]) if points[v].y <= height else .5
	var free := PackedByteArray()
	free.resize(points.size())
	if cloths > height:
		var joined := _connected(points, indices, weld, cloths, func(p: Vector3) -> bool: return p.y < .02)
		for v in points.size():
			if points[v].y > height and points[v].y <= cloths and not joined[v]:
				free[v] = 1
				legs[v] = 0.
	var edges := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		for k in 3:
			var a := weld[indices[i+k]]
			var b := weld[indices[i+(k+1)%3]]
			if maxf(points[a].y, points[b].y) > height and minf(points[a].y, points[b].y) < WAIST: edges.append_array([a,b])
	var spread := {}
	for v in edges:
		if points[v].y > height and not free[v]: spread[v] = true
	var sums := PackedVector2Array()
	sums.resize(points.size())
	for step in 24:
		sums.fill(Vector2.ZERO)
		for i in range(0, edges.size(), 2):
			var a := edges[i]
			var b := edges[i+1]
			sums[a] += Vector2(legs[b],1.)
			sums[b] += Vector2(legs[a],1.)
		for v: int in spread: legs[v] = sums[v].x/sums[v].y
	for v in points.size(): legs[v] = legs[weld[v]]
	return legs

# The same for a closed skirt: only the boots under it are legs. Its lining around them hangs with the cloth.
static func _boots(points: PackedVector3Array, axis: Vector2) -> PackedFloat32Array:
	var legs := PackedFloat32Array()
	legs.resize(points.size())
	for i in points.size():
		var p := points[i]
		var reach := Vector2(absf(p.x), p.z).distance_to(axis)
		legs[i] = maxf(1.-smoothstep(.060,.070,reach)*smoothstep(.085,.095,p.y), 1.-smoothstep(.055,.075,p.y))*(1.-smoothstep(.15,.18,p.y))
	return legs

# Whether a point below the armpit is a sleeve or a hand, beside the trunk and the pouches.
static func _on_arm(p: Vector3) -> bool:
	var x := absf(p.x)
	if p.y < .36 or p.y > ARMPIT: return false
	return x > (lerpf(.200,.150,(p.y-.36)/.08) if p.y < .44 else lerpf(.150,.115,(p.y-.44)/.09))

# The right sleeve of robe 0007 and the left one of armour 0004 are fused with the folds of the cape behind them. A swinging arm would draw the faces
# between them out into a web: leave them out. The gap stays hidden between the two.
static func _part_sleeves(indices: PackedInt32Array, cape: PackedByteArray, arms: PackedByteArray) -> PackedInt32Array:
	if not 1 in cape: return indices
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var hanging := 0
		var sleeve := 0
		for k in 3:
			var v := indices[i+k]
			if cape[v]: hanging += 1
			elif arms[v]: sleeve += 1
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

# The same marks for a source whose parts are known by their connections.
static func _mark_parts(arrays: Array, cape: PackedByteArray, arms: PackedByteArray, legs: PackedFloat32Array) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var weights := PackedVector2Array()
	var marks := PackedColorArray()
	weights.resize(points.size())
	marks.resize(points.size())
	marks.fill(Color.WHITE)
	for i in points.size():
		var p := points[i]
		var x := absf(p.x)
		var arm := smoothstep(.098, .145, x+(p.y-.55)*.52)
		var hung := 0.
		if cape[i]:
			# Clear of the sleeves: it leaves with them only where it runs under the mantle.
			hung = 1.-smoothstep(.15,.21,x)*smoothstep(.48,.56,p.y)
			arm = 1.-hung
			marks[i] = Color(1,0,1)
		elif arms[i]:
			arm = maxf(arm, 1.-smoothstep(.46,ARMPIT,p.y))
		else:
			# The trunk, down to the hip plates, which stand out as far as the sleeves.
			arm *= smoothstep(.46,ARMPIT,p.y)
			if p.y < WAIST:
				var skirt := 1.-legs[i]
				var facing := Vector2(p.x/.200, p.z/.120).normalized()
				var fore := facing.y*facing.y*skirt
				marks[i] = Color(1.-(fore if p.z > 0. else 0.), 1.-(fore if p.z < 0. else 0.), 1.-facing.x*facing.x*skirt)
			elif p.y > ARMPIT and p.z < -.03:
				# The mantle runs on into the cape: let it leave the shoulders gradually.
				hung = (1.-smoothstep(ARMPIT,.61,p.y))*smoothstep(.03,.055,-p.z)*(1.-smoothstep(.15,.21,x))
				arm *= 1.-hung
		weights[i] = Vector2(arm, hung)
	arrays[Mesh.ARRAY_TEX_UV2] = weights
	arrays[Mesh.ARRAY_COLOR] = marks

# The cape of armour 0004 is a thin shell, and the source left the parts of its lining that no view showed unpainted.
# Its rim is the only sharp crease: cut there, the pieces without any bright cloth are the lining, for the shader to dye.
static func _mark_lining(arrays: Array, cape: PackedByteArray, weld: PackedInt32Array, paint: Image) -> void:
	const CREASE := .766 # cosine of 40 degrees
	const BRIGHT := .75
	const MANTLE := .59
	const INSET := .008 # keeps the lining from coming through the outside where the back bends
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var size := paint.get_size()
	var faces := PackedInt32Array()
	var normals := PackedVector3Array()
	var parent := []
	var edges := {}
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i+1]]
		var c := points[indices[i+2]]
		var normal := (c-a).cross(b-a) # out of the clockwise front
		if cape[indices[i]]+cape[indices[i+1]]+cape[indices[i+2]] < 2:
			# The lining runs on under the mantle, in front of the outside and facing the back of the trunk.
			var middle := (a+b+c)/3.
			if normal.z <= 0. or middle.y < WAIST or middle.y > MANTLE or middle.z > -.055 or absf(middle.x) > .20: continue
		var id := faces.size()
		faces.append(i)
		parent.append(id)
		normals.append(normal)
		for k in 3:
			var u := weld[indices[i+k]]
			var v := weld[indices[i+(k+1)%3]]
			var edge := Vector2i(mini(u,v), maxi(u,v))
			if not edges.has(edge): edges[edge] = PackedInt32Array()
			edges[edge].append(id)
	var root := func(f: int) -> int:
		while parent[f] != f:
			parent[f] = parent[parent[f]]
			f = parent[f]
		return f
	for pair: PackedInt32Array in edges.values():
		if pair.size() == 2 and normals[pair[0]].normalized().dot(normals[pair[1]].normalized()) > CREASE:
			parent[root.call(pair[0])] = root.call(pair[1])
	var areas := {} # of each piece: all, bright
	for f in faces.size():
		var i := faces[f]
		var uv := (uvs[indices[i]]+uvs[indices[i+1]]+uvs[indices[i+2]])/3.
		var colour := paint.get_pixel(posmod(int(uv.x*size.x),size.x),posmod(int(uv.y*size.y),size.y))
		var piece: int = root.call(f)
		areas[piece] = areas.get(piece, Vector2.ZERO)+Vector2(1., float(minf(colour.r, colour.b) > BRIGHT))*normals[f].length()
	# Both sides share vertices along the rim: give the lining its own there.
	var lining := {}
	var outside := {}
	for f in faces.size():
		var area: Vector2 = areas[root.call(f)]
		if area.x > .002 and area.y < .1*area.x: lining[faces[f]] = true
	for i in range(0, indices.size(), 3):
		if not lining.has(i):
			for k in 3: outside[indices[i+k]] = true
	var count := points.size() # the arrays below are shared, not copied
	var facing: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var rim := {}
	for v: int in outside: rim[weld[v]] = true
	var copies := {}
	var sources := PackedInt32Array()
	var marks: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i: int in lining:
		for k in 3:
			var v := indices[i+k]
			if outside.has(v):
				if not copies.has(v):
					copies[v] = count+sources.size()
					sources.append(v)
				indices[i+k] = copies[v]
			elif marks[v].a > 0.:
				marks[v].a = 0.
				if not rim.has(weld[v]): points[v] += facing[v]*INSET
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = marks
	for slot in Mesh.ARRAY_INDEX:
		if arrays[slot] == null: continue
		var values: Variant = arrays[slot]
		var stride: int = values.size()/count
		for v in sources:
			for k in stride: values.append(values[v*stride+k])
		arrays[slot] = values
	marks = arrays[Mesh.ARRAY_COLOR]
	for i in range(count, marks.size()): marks[i].a = 0.
	arrays[Mesh.ARRAY_COLOR] = marks
	arrays[Mesh.ARRAY_INDEX] = indices
