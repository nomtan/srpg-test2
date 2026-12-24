extends RefCounted
## The elf ears of the mini characters ("耳" in the edit screen). They are the ears of the base body itself, drawn out
## to a point, so the skin, the painted inner ear and the join to the head stay those of the base. The drawn-out part is
## subdivided first: the ears of the bases are too coarse to stretch as they are.
##
## The vertices keep their rest position, which the shader paints by. How far they move is in the custom channels:
## CUSTOM0 the shaping at length 0, CUSTOM1 what is added per unit of ear_length, CUSTOM2 and CUSTOM3 the change of
## the normals at the shortest and the longest ear (LENGTHS). All are zero away from the ears.

const LABELS := ["標準", "エルフの耳"]
## The range of the length slider; 1 is the default.
const LENGTHS := Vector2(.4, 2.)
## Where the tip goes at length 1, on the left (+X) side, and how much of that it bends up on the way.
const REACH := Vector3(.050, .021, -.027)
const LIFT := .011
## How much the ear narrows towards the line of the tip.
const TAPER := .55
## The side of the head without its ear: |x| as 1, y, z, y², yz, z² about ORIGIN. Fitted to each base around the ear.
const ORIGIN := Vector3(0., .76, -.022)
const HEADS := {
	false: [.1211, .4246, .2243, -1.5404, -2.7858, -3.0146],
	true: [.1241, .4272, .1903, -1.4294, -1.9346, -3.0198],
}
## The tip grows from the part of the rim that stands out most, with this preference for its upper end.
const UPWARD := .55
## Rounds of smoothing, which take the corners of the coarse rim out of the stretched outline.
const SMOOTHING := 16
## Longest edge of the finished ear, at twice the default length.
const FINEST := .0055

static var _made := {}

var _head: Array
var _tips := {} # side -> [rest position of the tip, its score]
var _points: PackedVector3Array
var _normals: PackedVector3Array
var _uvs: PackedVector2Array
var _amounts: PackedFloat32Array # _along() of each vertex
var _stretched: PackedVector3Array # and its place at length 2, which decides how finely it is divided


static func elf(mesh: Mesh, female: bool) -> ArrayMesh:
	if not _made.has(female): _made[female] = new()._make(mesh, HEADS[female])
	return _made[female]


## How far a point stands out from the side of the head; negative away from the ears.
func _out(p: Vector3) -> float:
	if absf(p.x) < .10 or absf(p.y - ORIGIN.y) > .07: return -1.
	var y := p.y - ORIGIN.y
	var z := p.z - ORIGIN.z
	if Vector2(y / .050, z / .034).length() > 1.4: return -1.
	return absf(p.x) - (_head[0] + _head[1]*y + _head[2]*z + _head[3]*y*y + _head[4]*y*z + _head[5]*z*z)


func _score(p: Vector3) -> float:
	return _out(p) + UPWARD * (p.y - ORIGIN.y)


## 0 on the head and the lobe, 1 at the tip.
func _along(p: Vector3) -> float:
	var out := _out(p)
	if out < .003: return 0.
	return clampf((_score(p) - .004) / (_tips[signf(p.x)][1] - .004), 0., 1.) * smoothstep(.003, .012, out)


## The two offsets of a rest position: at length 0, and per unit of length.
func _offsets(p: Vector3) -> Array[Vector3]:
	var t := _along(p)
	if t <= 0.: return [Vector3.ZERO, Vector3.ZERO]
	var side := signf(p.x)
	# The rim is round: rising like an arc of a circle, the stretch turns it into a wedge instead of a longer round.
	var f := lerpf(t*t, 1. - sqrt(1. - t*t), .5)
	var reach := REACH * Vector3(side, 1., 1.)
	var axis := reach.normalized()
	var from_tip: Vector3 = p - _tips[side][0]
	var across := from_tip - axis * from_tip.dot(axis)
	return [-across * TAPER * t*t, reach * f + Vector3.UP * LIFT * (f*f - .35*f)]


func _measure(p: Vector3) -> void:
	var t := _along(p)
	_amounts.append(t)
	if t > 0.:
		var offsets := _offsets(p)
		p += offsets[0] + offsets[1] * 2.
	_stretched.append(p)


func _make(mesh: Mesh, head: Array) -> ArrayMesh:
	_head = head
	var arrays := mesh.surface_get_arrays(0)
	_points = arrays[Mesh.ARRAY_VERTEX]
	_normals = arrays[Mesh.ARRAY_NORMAL]
	_uvs = arrays[Mesh.ARRAY_TEX_UV]
	for p in _points:
		if _out(p) > .01 and _score(p) > _tips.get(signf(p.x), [p, 0.])[1]:
			_tips[signf(p.x)] = [p, _score(p)]
	for p in _points: _measure(p)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var ear := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var part := ear if _amounts[a] > 0. or _amounts[b] > 0. or _amounts[c] > 0. else kept
		part.append(a)
		part.append(b)
		part.append(c)
	for i in 6:
		var finer := _refine(ear)
		if finer.size() == ear.size(): break
		ear = finer
	var custom: Array[PackedFloat32Array] = []
	for i in 4:
		var channel := PackedFloat32Array()
		channel.resize(_points.size() * 3)
		custom.append(channel)
	var shaped := _smoothed(ear)
	var short := _shaded(ear, shaped, LENGTHS.x)
	var long := _shaded(ear, shaped, LENGTHS.y)
	for v: int in short:
		var offsets: Array = shaped[_key(v)]
		var values: Array[Vector3] = [offsets[0], offsets[1], short[v] - _normals[v], long[v] - _normals[v]]
		for i in 4:
			for k in 3: custom[i][v*3+k] = values[i][k]
	kept.append_array(ear)
	var made := []
	made.resize(Mesh.ARRAY_MAX)
	made[Mesh.ARRAY_VERTEX] = _points
	made[Mesh.ARRAY_NORMAL] = _normals
	made[Mesh.ARRAY_TEX_UV] = _uvs
	made[Mesh.ARRAY_INDEX] = kept
	var format := 0
	for i in 4:
		made[Mesh.ARRAY_CUSTOM0 + i] = custom[i]
		format |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + i * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made, [], {}, format)
	return result


## Halves every edge that would end up too long. An edge is judged by its two ends alone, so that the triangles on
## both sides of it, or of a seam of the atlas, agree.
func _refine(indices: PackedInt32Array) -> PackedInt32Array:
	var middles := {}
	var result := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var c := [indices[i], indices[i+1], indices[i+2]]
		var m := [-1, -1, -1]
		var count := 0
		for k in 3:
			m[k] = _middle(c[k], c[(k+1) % 3], middles)
			if m[k] >= 0: count += 1
		if count == 0:
			result.append_array(c)
		elif count == 3:
			result.append_array([c[0], m[0], m[2], m[0], c[1], m[1], m[2], m[1], c[2], m[0], m[1], m[2]])
		else:
			# Turn the triangle so that its first edge is split, and its last one is not.
			var k := 0
			while m[k] < 0 or m[(k+2) % 3] >= 0: k += 1
			var a: int = c[k]
			var b: int = c[(k+1) % 3]
			var d: int = c[(k+2) % 3]
			var ab: int = m[k]
			var bd: int = m[(k+1) % 3]
			if bd < 0: result.append_array([a, ab, d, ab, b, d])
			else: result.append_array([ab, b, bd, a, ab, bd, a, bd, d])
	return result


## The new vertex halfway along an edge, or -1 for one that is short enough.
func _middle(a: int, b: int, middles: Dictionary) -> int:
	var key := Vector2i(mini(a, b), maxi(a, b))
	if middles.has(key): return middles[key]
	var pa := _points[a]
	var pb := _points[b]
	var bend := minf(_amounts[a], _amounts[b])
	var index := -1
	if maxf(_amounts[a], _amounts[b]) > 0. and _stretched[a].distance_to(_stretched[b]) > FINEST:
		var p := (pa + pb) * .5
		# Bulge towards the planes of both ends, to round off the coarse rim. None next to the head, which stays as it is.
		var na := _normals[a]
		var nb := _normals[b]
		var round_p := (p - na * na.dot(p - pa) + p - nb * nb.dot(p - pb)) * .5
		p = p.lerp(round_p, .75 * smoothstep(0., .1, bend))
		index = _points.size()
		_points.append(p)
		_measure(p)
		_normals.append((na + nb).normalized())
		_uvs.append((_uvs[a] + _uvs[b]) * .5)
	middles[key] = index
	return index


## Vertices split by a seam of the atlas share their place.
func _key(v: int) -> Vector3:
	return _points[v].snappedf(.00001)


## The offsets of the ear by _key, evened out between neighbours. The head stays put. Both parts are
## treated alike, so the shape stays linear in the length.
func _smoothed(indices: PackedInt32Array) -> Dictionary:
	var ids := {}
	var rest := PackedVector3Array()
	var fixed := PackedVector3Array() # the shape at length 0
	var grown := PackedVector3Array() # and its growth
	var ease := PackedFloat32Array()
	var near: Array[Dictionary] = []
	var corners := PackedInt32Array()
	for v in indices:
		var key := _key(v)
		if not ids.has(key):
			ids[key] = rest.size()
			var offsets := _offsets(_points[v])
			var t := _amounts[v]
			rest.append(_points[v])
			fixed.append(_points[v] + offsets[0])
			grown.append(offsets[1])
			ease.append(.6 * smoothstep(.02, .25, t))
			near.append({})
		corners.append(ids[key])
	for i in range(0, corners.size(), 3):
		for k in 3:
			near[corners[i+k]][corners[i+(k+1) % 3]] = true
			near[corners[i+(k+1) % 3]][corners[i+k]] = true
	for turn in SMOOTHING:
		var next_fixed := fixed.duplicate()
		var next_grown := grown.duplicate()
		for i in rest.size():
			if ease[i] <= 0.: continue
			var a := Vector3.ZERO
			var b := Vector3.ZERO
			for other: int in near[i]:
				a += fixed[other]
				b += grown[other]
			next_fixed[i] = fixed[i].lerp(a / near[i].size(), ease[i])
			next_grown[i] = grown[i].lerp(b / near[i].size(), ease[i])
		fixed = next_fixed
		grown = next_grown
	var result := {}
	for key: Vector3 in ids: result[key] = [fixed[ids[key]] - rest[ids[key]], grown[ids[key]]]
	return result


## The normals of the ear at one length, by vertex, blending into those of the head at its root.
func _shaded(indices: PackedInt32Array, shaped: Dictionary, length: float) -> Dictionary:
	var moved := {}
	var sums := {}
	for v in indices:
		if not moved.has(v): moved[v] = _points[v] + shaped[_key(v)][0] + shaped[_key(v)][1] * length
	for i in range(0, indices.size(), 3):
		var a: Vector3 = moved[indices[i]]
		# Clockwise triangles face the viewer.
		var normal: Vector3 = (moved[indices[i+2]] - a).cross(moved[indices[i+1]] - a)
		for k in 3:
			var key := _key(indices[i+k])
			sums[key] = sums.get(key, Vector3.ZERO) + normal
	var result := {}
	for v: int in moved:
		var own: Vector3 = sums[_key(v)].normalized()
		result[v] = _normals[v].lerp(own, smoothstep(0., .25, _amounts[v])).normalized()
	return result
