extends RefCounted
## Cloak 0001 is one mesh, its sheet sewn to the hood along a crease under it: mark_hood() tells them apart, for the
## hood to open around the hair without pulling the sheet along. COLOR = one minus the weight of the hood in blue.
##
## Cloak 0002 for mini_model.gd: the sheet of cloak 0001 without the hood around the neck. It lies over the shoulders and
## is held by two brooches and a cord across the chest. Built in the rest space of the shader (cloak_fitted), so that the
## embroidery of 0001 falls in the same place. COLOR = zero in red for the metal, in green for the
## inside of the cloth, which has no embroidery.

## The left half, from the nape to the brooch: the neckline, the middle of the cloth and its outer edge as x, y, z at a
## place between 0 and 1. The outer edge runs along the hem up to CORNER, then climbs the side to the shoulder.
const CORNER := .55
const NECKLINE := {0.: Vector3(0,.644,-.100), .25: Vector3(.040,.649,-.090), .5: Vector3(.068,.663,-.050),
	.72: Vector3(.073,.671,.004), .87: Vector3(.068,.650,.066), 1.: Vector3(.056,.616,.112)}
const MIDDLE := {0.: Vector3(0,.590,-.150), .3: Vector3(.070,.595,-.146), .55: Vector3(.098,.640,-.140),
	.7: Vector3(.107,.690,-.082), .85: Vector3(.100,.688,.020), .93: Vector3(.096,.654,.082), 1.: Vector3(.070,.612,.114)}
const HEM := {0.: Vector3(0,.174,-.190), .3: Vector3(.132,.178,-.180), .55: Vector3(.236,.196,-.140)}
const SIDE := {.55: Vector3(.236,.196,-.140), .64: Vector3(.172,.420,-.140), .73: Vector3(.134,.575,-.133),
	.82: Vector3(.124,.676,-.056), .91: Vector3(.119,.664,.044), .96: Vector3(.108,.632,.086), 1.: Vector3(.080,.606,.108)}
const COLUMNS := 44 # of one half
const ROWS := 30
const THICKNESS := .005
const FOLD := .015
const BROOCH := Vector3(.070,.612,.117)
const BROOCH_SIZE := .017
const CORD_SAG := .026
const CORD_SIZE := .0036
static var built: ArrayMesh
static var marked: ArrayMesh


## In the source's own coordinates, 0.17 below those of the shader.
static func mark_hood(source: Mesh) -> ArrayMesh:
	if marked: return marked
	const LOWEST := .395 # the crease lies above this height
	const HEM := .05
	const SEAM := .014 # from the crease to where the hood is free
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var weld := preload("res://scripts/character_edit/mini_robe.gd")._weld(points)
	var faces := indices.size()/3
	var centres := PackedVector3Array()
	var normals := PackedVector3Array()
	var edges := {} # both welded ends -> faces
	for f in faces:
		var a := points[indices[f*3]]
		var b := points[indices[f*3+1]]
		var c := points[indices[f*3+2]]
		centres.append((a+b+c)/3.)
		normals.append((c-a).cross(b-a).normalized())
		for k in 3:
			var i := weld[indices[f*3+k]]
			var j := weld[indices[f*3+(k+1)%3]]
			var key := Vector2i(mini(i,j),maxi(i,j))
			if not edges.has(key): edges[key] = PackedInt32Array()
			edges[key].append(f)
	# Spread over the sheet from its hem, up to the inward fold.
	var beside: Array[PackedInt32Array] = []
	beside.resize(faces)
	for key: Vector2i in edges:
		var pair: PackedInt32Array = edges[key]
		if pair.size() != 2: continue
		var way := (centres[pair[1]]-centres[pair[0]]).normalized()
		var fold := minf(way.dot(normals[pair[0]]), -way.dot(normals[pair[1]]))
		if fold > .3 and minf(points[key.x].y, points[key.y].y) > LOWEST: continue
		beside[pair[0]].append(pair[1])
		beside[pair[1]].append(pair[0])
	var sheet := PackedByteArray()
	sheet.resize(faces)
	var open: Array[int] = []
	for f in faces:
		if centres[f].y < HEM:
			sheet[f] = 1
			open.append(f)
	while not open.is_empty():
		for f in beside[open.pop_back()]:
			if sheet[f]: continue
			# The crease fades out at the sides, where the height alone tells. The inner layer of the sheet runs on
			# behind the hood, facing the back.
			var p := centres[f]
			if p.y > .415+5.4*p.x*p.x and not (normals[f].z > .2 and p.y < .457 and p.z < 0.): continue
			sheet[f] = 1
			open.append(f)
	var held := {} # the vertices of the sheet
	for f in faces:
		if sheet[f]:
			for k in 3: held[weld[indices[f*3+k]]] = true
	var seam := PackedVector3Array()
	for f in faces:
		if sheet[f]: continue
		for k in 3:
			if held.has(weld[indices[f*3+k]]): seam.append(points[indices[f*3+k]])
	var marks := PackedColorArray()
	marks.resize(points.size())
	marks.fill(Color.WHITE)
	for i in points.size():
		if held.has(weld[i]): continue
		var away := INF
		for p in seam: away = minf(away, p.distance_squared_to(points[i]))
		marks[i].b = 1.-smoothstep(0., SEAM, sqrt(away))
	arrays[Mesh.ARRAY_COLOR] = marks
	marked = ArrayMesh.new()
	marked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return marked


static func mesh() -> ArrayMesh:
	if built: return built
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := _cloth(st)
	for side: float in [-1.,1.]: count = _brooch(st, side, count)
	_cord(st, count)
	st.generate_normals()
	built = st.commit()
	return built


static func _along(curve: Dictionary, at: float) -> Vector3:
	var places := curve.keys()
	var points := curve.values()
	var last := places.size()-1
	for i in last:
		if at > places[i+1] and i < last-1: continue
		var before: Vector3 = points[i-1] if i > 0 else points[i]*2.-points[i+1]
		if i == 0 and places[0] == 0.: before = points[1]*Vector3(-1,1,1) # smooth across the back
		var after: Vector3 = points[i+2] if i+2 <= last else points[i+1]*2.-points[i]
		return points[i].cubic_interpolate_in_time(points[i+1], before, after, clampf((at-places[i])/(places[i+1]-places[i]),0.,1.),
			1., -1., 2.)
	return points[last]


static func _cloth_point(u: float, v: float) -> Vector3:
	var s := absf(u)
	var top := _along(NECKLINE, s)
	var low := _along(HEM if s <= CORNER else SIDE, s)
	var p := top.bezier_interpolate(top.lerp(_along(MIDDLE, s),.667), low.lerp(_along(MIDDLE, s),.667), low, v)
	# Folds fall from the shoulders and open towards the hem; the cloth over the shoulders stays flat.
	var hang := smoothstep(.62,.26,p.y)
	p.z -= FOLD*hang*(cos(u*TAU*4.2/.55*.5)+.35*cos(u*TAU*7.1/.55*.5+.9))
	if u < 0.: p.x = -p.x
	return p


static func _cloth(st: SurfaceTool) -> int:
	var width := COLUMNS*2+1
	var points := PackedVector3Array()
	for row in ROWS+1:
		for column in width:
			points.append(_cloth_point(float(column-COLUMNS)/COLUMNS, float(row)/ROWS))
	var inner := PackedVector3Array()
	for row in ROWS+1:
		for column in width:
			var across := points[row*width+mini(column+1,width-1)]-points[row*width+maxi(column-1,0)]
			var down := points[mini(row+1,ROWS)*width+column]-points[maxi(row-1,0)*width+column]
			inner.append(points[row*width+column]+down.cross(across).normalized()*THICKNESS)
	st.set_color(Color.WHITE)
	for p in points: st.add_vertex(p)
	st.set_color(Color(1,0,1))
	for p in inner: st.add_vertex(p)
	var back := points.size()
	for row in ROWS:
		for column in width-1:
			var a := row*width+column
			_quad(st, a, a+1, a+width, a+width+1)
			_quad(st, back+a+1, back+a, back+a+width+1, back+a+width)
	# Close the edges.
	for column in width-1:
		_quad(st, back+column, back+column+1, column, column+1)
		var a := ROWS*width+column
		_quad(st, a, a+1, back+a, back+a+1)
	for row in ROWS:
		var a := row*width
		_quad(st, back+a, a, back+a+width, a+width)
		a += width-1
		_quad(st, a, back+a, a+width, back+a+width)
	return back*2


static func _quad(st: SurfaceTool, a: int, b: int, c: int, d: int) -> void:
	for index in [a,c,b,b,c,d]: st.add_index(index)


# A raised rim around a low dome.
static func _brooch(st: SurfaceTool, side: float, first: int) -> int:
	const SIDES := 20
	const PROFILE: Array[Vector2] = [Vector2(1.,-.5), Vector2(1.,.22), Vector2(.86,.38), Vector2(.70,.20), Vector2(.45,.42), Vector2(.01,.52)]
	var facing := Basis.looking_at(-Vector3(side*.35,.25,1.).normalized())
	st.set_color(Color(0,1,1))
	for ring in PROFILE:
		for i in SIDES:
			var angle := TAU*i/SIDES
			st.add_vertex(Vector3(side*BROOCH.x,BROOCH.y,BROOCH.z)
				+facing*(Vector3(cos(angle)*ring.x,sin(angle)*ring.x,ring.y)*BROOCH_SIZE))
	for r in PROFILE.size()-1:
		for i in SIDES:
			var j := (i+1)%SIDES
			_quad(st, first+(r+1)*SIDES+i, first+(r+1)*SIDES+j, first+r*SIDES+i, first+r*SIDES+j)
	return first+PROFILE.size()*SIDES


static func _cord(st: SurfaceTool, first: int) -> void:
	const SIDES := 8
	const STEPS := 28
	st.set_color(Color(0,1,1))
	for step in STEPS+1:
		var t := 2.*step/STEPS-1.
		var centre := Vector3(BROOCH.x*t, BROOCH.y-CORD_SAG*(1.-t*t), BROOCH.z+.012*(1.-t*t))
		# Twisted strands.
		var size := CORD_SIZE*(1.+.16*cos(step*PI))
		for i in SIDES:
			var angle := TAU*i/SIDES
			st.add_vertex(centre+Vector3(0,cos(angle),sin(angle))*size)
	for step in STEPS:
		for i in SIDES:
			var j := (i+1)%SIDES
			_quad(st, first+step*SIDES+i, first+step*SIDES+j, first+(step+1)*SIDES+i, first+(step+1)*SIDES+j)
