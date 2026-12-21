## Hand-authored architectural kits for the World 3 valley.
## Coordinates are metres. House and citadel entrances face +Z; bridges run along X.
## One shared vertex-colour material, one batched mesh per building, three reusable house silhouettes.
extends RefCounted

const ASHLAR := Color("#B6AA88")
const PALE := Color("#D2C6A0")
const BASE := Color("#948975")
const CAP := Color("#C5B798")
const DARK := Color("#484A45")
const GLASS := Color("#455860")
const OCHRE := Color("#B46E42")
const RUSSET := Color("#9A5838")
const GOLD := Color("#C38D54")
const EAVES := Color("#674F3F")
const BEAM := Color("#735744")
const PLASTER := Color("#C4AF88")
const TILE_SHELF := Color("#805F45")
const COURT := Color("#A49779")
const LICHEN := Color("#80866D")
const RUIN := Color("#777D73")

const SURFACE_PAINT := preload("res://assets/environment/sample3_landmarks/valley_buildings.gdshader")
static var _material: ShaderMaterial
static var _meshes: Dictionary = {}

# Small vertex-coloured mesh writer. Mark the intended outward face normal,
# then wind triangles clockwise for Godot (including concave arch apertures).
class Geo:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, facing: Vector3, tint: Color) -> void:
		var n := (b-a).cross(c-a)
		if n.length_squared() < 0.000000001: return
		n = n.normalized()
		verts.append(a)
		if n.dot(facing) >= 0.0:
			verts.append(c)
			verts.append(b)
		else:
			verts.append(b)
			verts.append(c)
			n = -n
		for i in 3:
			normals.append(n)
			colors.append(tint)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, facing: Vector3, tint: Color) -> void:
		tri(a, b, c, facing, tint)
		tri(a, c, d, facing, tint)

	# Convex footprint in X/Z; individual faces have subtly different stone tones.
	func prism(foot: PackedVector2Array, low: float, high: float, tint: Color, variation: float=0.035) -> void:
		var mid := Vector2.ZERO
		for pt in foot: mid += pt
		mid /= float(foot.size())
		for i in foot.size():
			var p := foot[i]
			var q := foot[(i+1)%foot.size()]
			var out := (p+q)*0.5-mid
			var wall := Color(tint.r, tint.g, tint.b).darkened(variation * float((i*7+2)%5)*0.20)
			quad(Vector3(p.x,low,p.y), Vector3(q.x,low,q.y), Vector3(q.x,high,q.y), Vector3(p.x,high,p.y), Vector3(out.x,0,out.y), wall)
			tri(Vector3(mid.x,high,mid.y), Vector3(p.x,high,p.y), Vector3(q.x,high,q.y), Vector3.UP, tint)
			tri(Vector3(mid.x,low,mid.y), Vector3(p.x,low,p.y), Vector3(q.x,low,q.y), Vector3.DOWN, tint)

	func box(c: Vector3, s: Vector3, tint: Color, yaw: float=0.0) -> void:
		var pts := PackedVector2Array()
		for unit in [Vector2(-0.5,-0.5),Vector2(0.5,-0.5),Vector2(0.5,0.5),Vector2(-0.5,0.5)]:
			var d: Vector2 = Vector2(unit.x*s.x, unit.y*s.z).rotated(-yaw)
			pts.append(Vector2(c.x+d.x, c.z+d.y))
		prism(pts, c.y-s.y*0.5, c.y+s.y*0.5, tint)

	func wall(a: Vector2, b: Vector2, low: float, high: float, width: float, tint: Color) -> void:
		var v := b-a
		box(Vector3((a.x+b.x)*0.5,(low+high)*0.5,(a.y+b.y)*0.5), Vector3(v.length(),high-low,width), tint,-v.angle())

	func cone(c: Vector3, r0: float, r1: float, h: float, tint: Color, sides: int, angle: float=0.15) -> void:
		for i in sides:
			var t := TAU*i/float(sides)+angle
			var u := TAU*(i+1)/float(sides)+angle
			var d := Vector3(cos(t),0,sin(t))
			var e := Vector3(cos(u),0,sin(u))
			var up := Vector3.UP*h
			var face := tint.darkened(0.014*float((i*7)%4))
			quad(c+d*r0,c+e*r0,c+up+e*r1,c+up+d*r1,d+e,face)
			tri(c,c+d*r0,c+e*r0,Vector3.DOWN,tint)
			tri(c+up,c+up+d*r1,c+up+e*r1,Vector3.UP,tint)

	func build(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_COLOR] = colors
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		m.surface_set_material(0,mat)
		return m

static func _mat() -> ShaderMaterial:
	if not _material:
		_material = ShaderMaterial.new()
		_material.shader = SURFACE_PAINT
		_material.resource_name = "Valley limestone, timber and barrel tile"
	return _material

static func _place(key: String, g: Geo, caption: String) -> Node3D:
	var mesh: ArrayMesh
	if key.is_empty():
		# A fitted dry-stone wall reflects this particular terrain callback.
		mesh = g.build(_mat())
	elif _meshes.has(key):
		mesh = _meshes[key]
	else:
		mesh = g.build(_mat())
		_meshes[key] = mesh
	mesh.resource_name = caption
	var root := Node3D.new()
	root.name = caption
	var visual := MeshInstance3D.new()
	visual.name = "Architecture"
	visual.mesh = mesh
	root.add_child(visual)
	return root

static func _solid(root: Node3D, center: Vector3, size: Vector3, yaw: float=0.0) -> void:
	var body := root.get_node_or_null("Masonry") as StaticBody3D
	if not body:
		body = StaticBody3D.new()
		body.name = "Masonry"
		root.add_child(body)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = center
	col.rotation.y = yaw
	body.add_child(col)

# A hipped tile roof. Broken courses run across each roof plane; the hip corners
# meet at a shortened ridge rather than converging like a pyramid.
static func _roof(g: Geo, c: Vector3, w: float, d: float, rise: float, roof_color: Color, hip: float=0.55) -> void:
	var x := w*0.5
	var z := d*0.5
	var ridge := maxf(0.0,x-minf(x,z)*hip)
	g.box(c,Vector3(w,0.24,d),EAVES)
	for side: float in [-1.0,1.0]:
		var a := c+Vector3(-x,0.10,side*z)
		var b := c+Vector3(x,0.10,side*z)
		var p := c+Vector3(-ridge,rise,0)
		var q := c+Vector3(ridge,rise,0)
		var n := Vector3(0,z,side*rise)
		for j in 5:
			var lo := float(j)/5.0
			var hi := float(j+1)/5.0
			var l1 := a.lerp(p,lo)
			var r1 := b.lerp(q,lo)
			var l2 := a.lerp(p,hi)
			var r2 := b.lerp(q,hi)
			var shade := roof_color.darkened(0.015 * float((j*7)%4) + (0.025 if side < 0 else 0.0))
			g.quad(l1,r1,r2,l2,n,shade)
			if j>0:
				var lift := n.normalized()*0.018
				g.quad(l1+lift,r1+lift,r1.lerp(r2,0.077)+lift,l1.lerp(l2,0.077)+lift,n,shade.darkened(0.12))
		var end_a := c+Vector3(side*x,0.10,-z)
		var end_b := c+Vector3(side*x,0.10,z)
		g.tri(end_a,end_b,c+Vector3(side*ridge,rise,0),Vector3(side*rise,z,0),roof_color.darkened(0.06))
	if ridge>0.05:
		g.box(c+Vector3(0,rise-0.04,0),Vector3(ridge*2+0.14,0.20,0.22),roof_color.lightened(0.1))

# Dark arched front windows read at ground scale, while the warm stone surround
# and shadow-reveal give the facade depth without a texture or transparency.
static func _window(g: Geo, c: Vector3, w: float, h: float, front: float, trim: Color=PALE) -> void:
	var z := Vector3(0,0,front)
	var left := Vector3.LEFT*w*0.5
	var y := h*0.72
	g.box(c+Vector3.UP*y*0.5,Vector3(w+0.27,y+0.26,0.12),trim)
	var t := c+z*0.087
	g.quad(t+left,t-left,t-left+Vector3.UP*y,t+left+Vector3.UP*y,z,GLASS)
	g.tri(c+left*1.24+Vector3.UP*y,c-left*1.24+Vector3.UP*y,c+Vector3.UP*(h+0.15),z,trim)
	g.tri(t+left+Vector3.UP*y,t-left+Vector3.UP*y,t+Vector3.UP*h,z,GLASS)
	g.box(t+Vector3.UP*y*0.48+z*0.014,Vector3(maxf(0.07,w*0.105),y,0.055),trim.darkened(0.13))
	g.box(c+z*0.04,Vector3(w+0.48,0.14,0.38),trim)

static func _cottage(g: Geo, v: int) -> void:
	var w := 7.5 if v!=2 else 6.4
	var d := 5.5 if v!=1 else 6.3
	var y := 3.10 if v!=2 else 3.8
	var roof: Color = [RUSSET,OCHRE,GOLD][v]
	var plaster := PLASTER.lightened(0.07*float(v))
	g.box(Vector3(0,0.30,0),Vector3(w+0.12,0.70,d+0.12),BASE)
	g.box(Vector3(0,(y+0.54)*0.5,0),Vector3(w,y-0.54,d),plaster)
	for front: float in [-1.0,1.0]:
		for x: float in [-w*0.5,-w*0.15,w*0.18,w*0.5]:
			g.box(Vector3(x,(y+0.55)*0.5,front*d*0.5),Vector3(0.18,y-0.55,0.22),BEAM)
		g.box(Vector3(0,y-0.10,front*d*0.5),Vector3(w+0.09,0.20,0.19),BEAM)
		var wx := w*0.31*front
		_window(g,Vector3(wx,1.27,front*(d*0.5+0.09)),0.72,0.97,front,BEAM)
	var dx := -w*0.27
	g.box(Vector3(dx,1.17,d*0.5+0.08),Vector3(1.26,2.24,0.23),EAVES)
	g.box(Vector3(dx,1.05,d*0.5+0.22),Vector3(0.99,1.95,0.11),BEAM.darkened(0.20))
	g.box(Vector3(dx,0.14,d*0.5+0.45),Vector3(1.66,0.26,0.72),CAP)
	for sx: float in [-1.0,1.0]:
		g.box(Vector3(sx*w*0.5,1.68,-0.55),Vector3(0.20,1.07,0.74),GLASS)
		g.box(Vector3(sx*w*0.5,1.15,-0.55),Vector3(0.35,0.12,1.05),BEAM)
	_roof(g,Vector3(0,y+0.02,0),w+1.0,d+1.02,2.8 if v!=2 else 3.24,roof,0.24 if v!=1 else 0.72)
	var ch := Vector3(w*0.28,y+2.06,-0.62)
	g.box(ch,Vector3(0.85,3.0,0.85),BASE.lightened(0.09))
	g.box(ch+Vector3.UP*1.46,Vector3(1.00,0.30,1.00),RUSSET.darkened(0.21))
	g.box(ch+Vector3.UP*1.625,Vector3(0.51,0.04,0.51),DARK)
	if v==1:
		# Timber lean-to and an open firewood bay on the gable end.
		g.box(Vector3(-w*0.5-0.72,1.73,0.28),Vector3(2.28,0.28,3.79),TILE_SHELF)
		for tz: float in [-1.17,1.72]:
			g.box(Vector3(-w*0.5-1.64,0.86,tz),Vector3(0.20,1.72,0.20),BEAM)
	elif v==2:
		# A low hood over the workshop door.
		g.box(Vector3(dx,2.56,d*0.5+0.47),Vector3(2.2,0.25,1.24),roof.darkened(0.16))

static func house(variant: int=0) -> Node3D:
	var v := posmod(variant,3)
	var key := "house_%s" % v
	var g := Geo.new()
	if not _meshes.has(key): _cottage(g,v)
	var node := _place(key,g,"VillageHouse%d" % (v+1))
	_solid(node,Vector3(0,1.55,0),Vector3(6.4 if v==2 else 7.5,3.1,6.3 if v==1 else 5.5))
	return node

# An actual open barrel vault rather than a dark decal: rays and water pass
# beneath the intrados. Local X = span, local Z = through the opening.
# "crown" is the wall top, relative to the arch spring at origin.
static func _arch(g: Geo, origin: Vector3, radius: float, rise: float, width: float, ring: float, crown: float, tint: Color, blocks: int) -> void:
	var half := width*0.5
	for i in blocks:
		var t0 := PI*i/blocks
		var t1 := PI*(i+1)/blocks
		var k0 := Vector3(cos(t0)*radius,sin(t0)*rise,0)
		var k1 := Vector3(cos(t1)*radius,sin(t1)*rise,0)
		var o0 := Vector3(cos(t0)*(radius+ring),sin(t0)*(rise+ring),0)
		var o1 := Vector3(cos(t1)*(radius+ring),sin(t1)*(rise+ring),0)
		var filler := tint.darkened(0.10)
		var block := tint.darkened(float((i*3)%7)*0.011)
		for side: float in [-1.0,1.0]:
			var normal := Vector3(0,0,side)
			var off := origin+normal*half
			g.quad(off+o0,off+o1,off+Vector3(o1.x,crown,0),off+Vector3(o0.x,crown,0),normal,filler)
			var edge := off+normal*(0.14 if i==blocks/2 else 0.095)
			g.quad(edge+k0,edge+k1,edge+o1,edge+o0,normal,block)
			# Outer lip of the voussoir.
			g.quad(off+o0,off+o1,edge+o1,edge+o0,Vector3(o0.x+o1.x,o0.y+o1.y,0),block)
		var f := origin+Vector3.FORWARD*(half+0.095)
		var b := origin+Vector3.BACK*(half+0.095)
		g.quad(f+k0,f+k1,b+k1,b+k0,-(k0+k1),tint.darkened(0.26))
	g.box(origin+Vector3.UP*(crown-0.12),Vector3((radius+ring)*2,0.24,width),tint)

static func bridge(span: float=36.0, width: float=5.0) -> Node3D:
	span = clampf(span,8.0,300.0)
	width = clampf(width,1.6,30.0)
	var key := "bridge_%s_%s" % [span,width]
	var g := Geo.new()
	if not _meshes.has(key):
		var bays := maxi(1,roundi(span/11.4))
		var stride := span/bays
		var radius := stride*0.425
		var ring := stride*0.068
		var rise := minf(5.8,radius*0.91)
		var sy := -rise-ring-0.58
		for i in bays:
			var x := -span*0.5+(i+0.5)*stride
			_arch(g,Vector3(x,sy,0),radius,rise,width,ring,-sy-0.15,ASHLAR,11)
		for i in bays+1:
			var x := -span*0.5+i*stride
			var pier_w := stride*0.155
			# Truncated end piers stay flush with the bridge approaches.
			var shift := pier_w*0.25 if i==0 else (-pier_w*0.25 if i==bays else 0.0)
			var real_w := pier_w*0.5 if (i==0 or i==bays) else pier_w
			g.box(Vector3(x+shift,sy-3.9,0),Vector3(real_w,7.8,width+0.10),BASE)
			g.box(Vector3(x+shift,sy+(-0.16-sy)*0.5,0),Vector3(real_w,-0.16-sy,width+0.10),BASE)
			if i>0 and i<bays:
				# Cutwaters break the current at each pier.
				for side: float in [-1.0,1.0]:
					var outer := side*(width*0.5+1.35)
					var inner := side*(width*0.5-0.02)
					g.prism(PackedVector2Array([Vector2(x-real_w*0.52,inner),Vector2(x+real_w*0.52,inner),Vector2(x,outer)]),sy-7.8,sy+0.6,BASE)
					g.prism(PackedVector2Array([Vector2(x-real_w*0.56,inner),Vector2(x+real_w*0.56,inner),Vector2(x,outer)]),sy+0.6,sy+0.92,CAP)
		g.box(Vector3(0,-0.13,0),Vector3(span,0.26,width+0.28),COURT.lightened(0.075))
		for side: float in [-1.0,1.0]:
			var z := side*width*0.5
			g.box(Vector3(0,0.42,z),Vector3(span,0.84,0.42),ASHLAR)
			g.box(Vector3(0,0.88,z),Vector3(span,0.14,0.56),CAP)
			for i in bays+1:
				var x := clampf(-span*0.5+i*stride,-span*0.5+0.31,span*0.5-0.31)
				g.box(Vector3(x,0.6,z),Vector3(0.62,1.2,0.65),PALE)
				g.box(Vector3(x,1.23,z),Vector3(0.70,0.12,0.73),CAP)
	var node := _place(key,g,"OldStoneBridge")
	_solid(node,Vector3(0,-0.24,0),Vector3(span,0.48,width))
	for side: float in [-1.0,1.0]:
		_solid(node,Vector3(0,0.465,side*width*0.5),Vector3(span,0.93,0.48))
	return node

# Trapezoidal retaining walls and a broken parapet make this ruin visually
# different from the cream stone still inhabited in the valley.
static func ruins() -> Node3D:
	var key := "mountain_gate"
	var g := Geo.new()
	if not _meshes.has(key):
		_arch(g,Vector3(0,3.65,0),3.35,4.62,4.3,1.0,6.25,RUIN,11)
		for side: float in [-1.0,1.0]:
			g.box(Vector3(side*3.85,2.00,0),Vector3(1.0,4.0,4.35),RUIN)
			var x := side*6.05
			g.box(Vector3(x,0.65,0),Vector3(4.3,1.3,6.6),RUIN.darkened(0.10))
			g.box(Vector3(x,4.34,0),Vector3(3.65,7.08,5.35),RUIN.darkened(0.035))
			g.box(Vector3(x,8.15,0),Vector3(3.95,0.60,5.65),LICHEN)
			var y := 11.90 if side<0.0 else 9.25
			g.box(Vector3(x,(y+8.45)*0.5,0),Vector3(3.25,y-8.45,4.94),RUIN.darkened(0.075))
			for j in 4:
				var dx := x-1.18+0.78*j
				var shard_height := [0.7,2.15,1.35,0.47] if side<0 else [1.15,0.3,0.65,0.2]
				var h: float = shard_height[j]
				g.box(Vector3(dx,y+h*0.5,-1.81),Vector3(0.81,h,1.10),RUIN)
			# Crumbling wings step down toward the cliff edge.
			for j in 3:
				var xw := side*(8.08+j*1.28)
				var yh := 5.55-j*1.14 + (0.4 if side<0 else 0.0)
				g.box(Vector3(xw,yh*0.5,-0.78-j*0.38),Vector3(1.56,yh,3.0),RUIN.darkened(j*0.032))
				g.box(Vector3(xw,yh+0.14,-0.78-j*0.38),Vector3(1.72,0.28,3.18),LICHEN)
			for j in 3:
				g.box(Vector3(x-0.86+j*0.83,2.14+j*1.22,2.72),Vector3(1.08,0.37,0.15),RUIN.lightened(0.10))
		g.box(Vector3(0,10.18,0),Vector3(8.66,0.55,4.80),LICHEN)
		for j in 4:
			var x := -3.15+j*1.85
			var h := 1.63-j*0.29
			g.box(Vector3(x,10.45+h*0.5,-1.82),Vector3(1.69,h,0.94),RUIN.darkened(j*0.025))
	var node := _place(key,g,"BrokenMountainGate")
	for s: float in [-1.0,1.0]:
		_solid(node,Vector3(s*5.65,3.85,0),Vector3(4.45,7.70,4.88))
	_solid(node,Vector3(0,9.38,0),Vector3(8.67,2.02,4.25))
	return node

# Each wall has a tapered foundation, guard walk, close-set merlons, and bits
# of individual repaired ashlar. A cheap single oriented box covers its body.
static func _curtain(g: Geo, a: Vector2, b: Vector2, floor_y: float, h: float, width: float) -> void:
	var axis := (b-a).normalized()
	var n := Vector2(-axis.y,axis.x)
	var length := a.distance_to(b)
	g.wall(a,b,floor_y-0.22,floor_y+0.82,width+0.65,BASE)
	g.wall(a,b,floor_y+0.82,floor_y+h-0.32,width,ASHLAR)
	g.wall(a,b,floor_y+h-0.33,floor_y+h,width+0.46,CAP)
	var main_count := maxi(1,roundi(length/3.65))
	for i in main_count:
		var p := a.lerp(b,(i+0.5)/main_count)
		g.wall(p-axis*0.79,p+axis*0.79,floor_y+h,floor_y+h+1.12,width*0.87,PALE)
		for s: float in [-1.0,1.0]:
			var stone := p+n*s*(width*0.5+0.024)
			var course := 1.50+fmod(i*2.27,h-2.0)
			g.wall(stone-axis*0.59,stone+axis*0.59,floor_y+course,floor_y+course+0.34,0.09,ASHLAR.darkened(0.075+0.015*(i%3)))

static func _turret(g: Geo, x: float, z: float, base_y: float, r: float, h: float, spire: float, hue: Color) -> void:
	var p := Vector3(x,base_y,z)
	g.cone(p,r*1.12,r,1.35,BASE,8,PI/8)
	g.cone(p+Vector3.UP*1.35,r,r*0.93,h-1.35,ASHLAR,8,PI/8)
	g.cone(p+Vector3.UP*(h-1.15),r*0.98,r*1.10,0.55,CAP,8,PI/8)
	g.cone(p+Vector3.UP*(h-0.60),r*1.10,r*1.12,0.60,PALE,8,PI/8)
	for side: float in [-1.0,1.0]:
		_window(g,p+Vector3(0,h-3.83,side*(r*0.90+0.025)),r*0.27,2.1,side,BASE)
	if spire>0.0:
		g.cone(p+Vector3.UP*h,r*1.27,r*1.14,0.34,EAVES,8,PI/8)
		g.cone(p+Vector3.UP*(h+0.34),r*1.26,r*0.73,spire*0.32,hue,8,PI/8)
		g.cone(p+Vector3.UP*(h+0.34+spire*0.32),r*0.73,0.12,spire*0.68,hue.lightened(0.025),8,PI/8)
		g.cone(p+Vector3.UP*(h+spire+0.28),0.15,0.02,0.74,TILE_SHELF,6)
	else:
		for j in 8:
			var angle := (j+0.5)*TAU/8
			g.box(p+Vector3(cos(angle)*r*0.93,h+0.49,sin(angle)*r*0.93),Vector3(r*0.60,0.98,0.92),PALE,PI*0.5-angle)

static func _palace(g: Geo, c: Vector3, w: float, d: float, h: float, roof_h: float, roof_col: Color) -> void:
	g.box(c+Vector3.UP*0.52,Vector3(w+0.44,1.04,d+0.44),BASE)
	g.box(c+Vector3.UP*h*0.5,Vector3(w,h,d),ASHLAR)
	g.box(c+Vector3.UP*(h-0.27),Vector3(w+0.48,0.53,d+0.48),PALE)
	var count := maxi(2,roundi(w/4.5))
	for ss: float in [-1.0,1.0]:
		for j in count:
			var x := w*((j+0.5)/count-0.5)
			_window(g,c+Vector3(x,h-3.8,ss*(d*0.5+0.022)),1.03,2.19,ss)
	_roof(g,c+Vector3.UP*h, w+1.2,d+1.18,roof_h,roof_col,0.84)

const INNER := [Vector2(-27,9),Vector2(-32,-4),Vector2(-25,-23),Vector2(-8,-29),Vector2(16,-27),Vector2(27,-15),Vector2(25,4),Vector2(12,9)]
# X/Z centre, footprint width/depth, base elevation.
const RANGES := [[-1.6,-9.2,25.8,14.0,5.72],[-17.1,-12.4,8.7,11.7,5.72],[16.2,-9.2,6.8,15.4,5.72],[-22.7,19.0,13.2,7.4,0.15],[20.8,17.9,13.8,7.1,0.15],[-37.6,-6.8,7.75,15.1,0.15],[35.7,-4.3,7.14,12.65,0.15]]
const WALL_LOOP := [Vector2(-7,34),Vector2(-34,34),Vector2(-49,21),Vector2(-50,-15),Vector2(-37,-32),Vector2(-5,-36),Vector2(28,-32),Vector2(46,-17),Vector2(49,13),Vector2(36,30),Vector2(7,34)]

static func _citadel_mesh(g: Geo) -> void:
	# Ground-level curtain follows the outcrop; the entry is the only break on
	# its front face. The bailey is irregular and the tallest roofs lie behind.
	var foot := PackedVector2Array(WALL_LOOP)
	g.prism(foot,-0.24,0.14,COURT)
	for i in WALL_LOOP.size()-1:
		_curtain(g,WALL_LOOP[i],WALL_LOOP[i+1],0.12,6.35+(0.53 if i>=3 and i<=6 else 0.0),2.14)
	for i in range(1,WALL_LOOP.size()-1):
		var p: Vector2 = WALL_LOOP[i]
		var steeple := 5.72+(i%3)*1.22 if i in [1,3,4,6,7,9] else 0.0
		_turret(g,p.x,p.y,0.1,3.02,7.88,steeple,GOLD if i%3==1 else OCHRE)
	# Front gate: enough space for characters to enter without touching the arch.
	_arch(g,Vector3(0,3.16,34),4.5,4.66,4.42,0.88,6.15,PALE,13)
	for s: float in [-1.0,1.0]:
		g.box(Vector3(s*5.03,1.65,34.0),Vector3(1.2,3.28,4.48),ASHLAR)
		_turret(g,s*7.46,34,0.13,3.26,10.05,6.75,RUSSET if s<0 else OCHRE)
	g.box(Vector3(0,9.56,34),Vector3(11.13,0.65,4.78),PALE)
	for j in 4:
		g.box(Vector3(-4.25+j*2.82,10.30,35.61),Vector3(1.35,1.05,1.1),CAP)
	# The raised inner ward is a second legible silhouette, not another copy
	# of the outer wall. Its stepped path faces the village.
	var inner := PackedVector2Array(INNER)
	g.prism(inner,0.10,5.35,BASE)
	g.prism(inner,5.35,5.72,CAP)
	for j in [0,1,2,3,4,5,6]:
		var a := inner[j]
		var b := inner[(j+1)%inner.size()]
		_curtain(g,a,b,5.72,3.04,1.27)
	_curtain(g,inner[0],Vector2(-2.25,9),5.72,3.04,1.27)
	_curtain(g,Vector2(4.25,9),inner[7],5.72,3.04,1.27)
	for j in 12:
		g.box(Vector3(1,0.14+(j+1)*0.226,18.2-j*0.88),Vector3(6.50,(j+1)*0.452,1.12),CAP if j%3 else ASHLAR)
	# Warm copper-roofed great hall and a taller clock/bell pavilion, flanked
	# by asymmetrical wings and pencil towers.
	_palace(g,Vector3(-1.6,5.72,-9.2),25.8,14.0,10.8,6.72,OCHRE)
	# Projecting gate porch, buttresses and roof dormers distinguish the chapel
	# from the long kitchen/stable ranges at the foot of the keep.
	g.box(Vector3(-1.6,7.76,-2.12),Vector3(2.56,4.0,0.28),EAVES)
	_arch(g,Vector3(-1.6,8.0,-0.68),1.65,1.96,2.46,0.44,2.77,CAP,9)
	for sx: float in [-1.0,1.0]:
		g.box(Vector3(-1.6+1.88*sx,6.86,-0.68),Vector3(0.48,2.28,2.53),ASHLAR)
	_roof(g,Vector3(-1.6,10.74,-0.68),4.85,3.32,1.97,RUSSET,0.85)
	for j in 4:
		var bx := -12.6+j*7.35
		g.box(Vector3(bx,8.16,-1.90),Vector3(0.89,4.88,1.46),BASE.lightened(0.10))
		g.box(Vector3(bx,11.08,-2.02),Vector3(0.68,1.28,1.08),PALE)
		g.box(Vector3(bx,11.82,-2.02),Vector3(0.79,0.28,1.19),CAP)
	for dx: float in [-8.3,5.2]:
		g.box(Vector3(dx,18.71,-5.28),Vector3(2.56,2.23,2.41),PALE)
		_window(g,Vector3(dx,18.12,-4.02),0.63,1.06,1.0,BASE)
		_roof(g,Vector3(dx,19.84,-5.28),3.12,3.11,1.72,RUSSET,0.2)
	_palace(g,Vector3(-17.1,5.72,-12.4),8.7,11.7,8.0,5.0,RUSSET)
	_palace(g,Vector3(16.2,5.72,-9.2),6.8,15.4,7.3,4.75,GOLD)
	g.box(Vector3(-2.8,19.7,-13.5),Vector3(8.35,8.72,8.05),PALE)
	g.box(Vector3(-2.8,23.56,-13.5),Vector3(8.95,0.57,8.53),BASE)
	for s: float in [-1.0,1.0]:
		for sx: float in [-1.0,1.0]:
			_window(g,Vector3(-2.8+sx*1.62,20.0,-13.5+s*4.05),1.42,2.4,s,ASHLAR)
	_roof(g,Vector3(-2.8,24.1,-13.5),9.8,9.6,6.36,GOLD,1.0)
	_turret(g,-2.8,-13.5,29.2,1.63,3.23,5.15,GOLD)
	for s: float in [-1.0,1.0]:
		_turret(g,-1.6+s*13.2,-3.7,5.72,2.8,12.0,7.7,OCHRE)
		_turret(g,-1.6+s*12.8,-15.8,5.72,2.92,14.18,8.8,GOLD)
	_turret(g,-21.4,-14.8,5.72,3.1,11.7,8.9,RUSSET)
	# Service ranges: roof spans and colours vary between foreground, side lane
	# and distant stable. Building stock is visually related to the rural hamlet.
	_palace(g,Vector3(-22.7,0.15,19.0),13.2,7.4,5.55,3.86,GOLD)
	_palace(g,Vector3(20.8,0.15,17.9),13.8,7.1,5.78,4.0,OCHRE)
	_palace(g,Vector3(-37.6,0.15,-6.8),7.75,15.1,5.89,4.15,RUSSET)
	_palace(g,Vector3(35.7,0.15,-4.3),7.14,12.65,5.0,3.37,GOLD)
	_turret(g,-26.4,8.5,3.32,2.50,7.72,5.10,OCHRE)
	_turret(g,14.5,8.8,3.32,2.25,6.70,4.96,GOLD)

static func citadel() -> Node3D:
	var key := "ivory_citadel"
	var g := Geo.new()
	if not _meshes.has(key): _citadel_mesh(g)
	var node := _place(key,g,"HighValleyCitadel")
	for i in WALL_LOOP.size()-1:
		var a: Vector2 = WALL_LOOP[i]
		var b: Vector2 = WALL_LOOP[i+1]
		var v := b-a
		var p := (a+b)*0.5
		_solid(node,Vector3(p.x,3.25,p.y),Vector3(v.length(),6.5,2.19),-v.angle())
	for s: float in [-1.0,1.0]:
		_solid(node,Vector3(s*7.2,4.36,34),Vector3(5.45,8.72,4.54))
	_solid(node,Vector3(0,8.6,34.0),Vector3(9.1,1.53,4.5))
	# Static retaining terrace, one convex floor prism; twelve low steps bridge
	# the height difference without blocking the central entrance.
	var bank := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for y: float in [0.1,5.72]:
		for p: Vector2 in INNER:
			pts.append(Vector3(p.x,y,p.y))
	bank.points = pts
	var hull := CollisionShape3D.new()
	hull.shape = bank
	node.get_node("Masonry").add_child(hull)
	var ramp := ConvexPolygonShape3D.new()
	var ramp_pts := PackedVector3Array()
	for x: float in [-2.25,4.25]:
		ramp_pts.append(Vector3(x,0.08,19.78))
		ramp_pts.append(Vector3(x,0.08,8.1))
		ramp_pts.append(Vector3(x,5.78,8.1))
	ramp.points = ramp_pts
	var ramp_col := CollisionShape3D.new()
	ramp_col.shape = ramp
	node.get_node("Masonry").add_child(ramp_col)
	for layout: Array in RANGES:
		_solid(node,Vector3(layout[0],layout[4]+3.1,layout[1]),Vector3(layout[2],6.2,layout[3]))
	return node

## Local coordinates for the explorer's analytical rather than physics movement.
## Returns height above the plateau, or 0 outside the architecture.
static func citadel_height_at(x: float, z: float) -> float:
	var p := Vector2(x,z)
	if x>=-2.25 and x<=4.25 and z>=8.10 and z<=19.78:
		return lerpf(0.14,5.72,clampf((19.78-z)/(19.78-8.10),0.0,1.0))
	if Geometry2D.is_point_in_polygon(p,PackedVector2Array(INNER)): return 5.72
	if Geometry2D.is_point_in_polygon(p,PackedVector2Array(WALL_LOOP)): return 0.14
	return 0.0

static func _near_segment(p: Vector2, a: Vector2, b: Vector2, half_w: float) -> bool:
	var q := Geometry2D.get_closest_point_to_segment(p,a,b)
	return p.distance_squared_to(q)<=half_w*half_w

## No blocking disc across either gate; collision footprints match the meshes.
static func citadel_solid_at(x: float,z: float) -> bool:
	if absf(x)>55.0 or absf(z)>40.0: return false
	var p := Vector2(x,z)
	for i in WALL_LOOP.size()-1:
		if _near_segment(p,WALL_LOOP[i],WALL_LOOP[i+1],1.22): return true
	for i in range(1,WALL_LOOP.size()-1):
		if p.distance_squared_to(WALL_LOOP[i])<10.2: return true
	for s: float in [-1.0,1.0]:
		if p.distance_squared_to(Vector2(s*7.46,34))<12.8: return true
		if absf(x-s*5.03)<0.60 and absf(z-34.0)<2.25: return true
	for i in INNER.size()-1:
		if _near_segment(p,INNER[i],INNER[i+1],0.79): return true
	if _near_segment(p,INNER[0],Vector2(-2.25,9),0.79) or _near_segment(p,Vector2(4.25,9),INNER[7],0.79): return true
	for data: Array in RANGES:
		if absf(x-float(data[0]))<=0.5*float(data[2])+0.15 and absf(z-float(data[1]))<=0.5*float(data[3])+0.15: return true
	for a: Vector2 in [Vector2(-14.8,-3.7),Vector2(11.6,-3.7),Vector2(-14.4,-15.8),Vector2(11.2,-15.8),Vector2(-21.4,-14.8),Vector2(-26.4,8.5),Vector2(14.5,8.8)]:
		if p.distance_squared_to(a)<8.5: return true
	return false

# A separate, lower line of defences grows from the edge of the cliff. Using an
# elbowed wall here rather than a scaled citadel keeps the summit silhouette
# readable and leaves the hillside approach completely open at its centre.
const APRON := [[Vector2(-27,-7),Vector2(-24,0)], [Vector2(-24,0),Vector2(-12,5.5)], [Vector2(-12,5.5),Vector2(-4.25,5.5)], [Vector2(4.25,5.5),Vector2(12,5.5)], [Vector2(12,5.5),Vector2(22,2)], [Vector2(22,2),Vector2(27,-7)]]
static func lower_ward() -> Node3D:
	var g := Geo.new()
	var key := "castle_barbican"
	if not _meshes.has(key):
		for pair: Array in APRON:
			var a: Vector2 = pair[0]
			var b: Vector2 = pair[1]
			g.wall(a,b,-2.5,0.44,2.5,BASE)
			_curtain(g,a,b,0.13,4.85,1.91)
		_turret(g,-27,-7,-0.05,2.43,6.55,0.0,OCHRE)
		_turret(g,27,-7,-0.05,2.60,7.44,5.27,GOLD)
		_turret(g,-15.6,3.88,0.0,2.83,8.0,5.82,RUSSET)
		_turret(g,18.8,3.12,0.0,2.47,5.40,0.0,OCHRE)
		for s: float in [-1.0,1.0]:
			g.box(Vector3(4.64*s,1.65,5.52),Vector3(1.3,3.4,3.8),CAP)
			g.box(Vector3(5.77*s,3.45,5.52),Vector3(2.44,6.8,4.22),ASHLAR)
			g.box(Vector3(5.77*s,6.94,5.52),Vector3(2.78,0.35,4.52),PALE)
		_arch(g,Vector3(0,2.52,5.52),4.02,3.24,3.65,0.77,4.73,ASHLAR,9)
		g.box(Vector3(0,7.42,5.52),Vector3(10.97,0.38,3.95),PALE)
		for j in 4:
			g.box(Vector3(-4.41+2.75*j,7.98,6.85),Vector3(1.42,0.81,0.85),ASHLAR)
	var node := _place(key,g,"LowerCliffWard")
	for pair: Array in APRON:
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		var mid := (a+b)*0.5
		_solid(node,Vector3(mid.x,2.43,mid.y),Vector3(a.distance_to(b),5.1,2.02),-(b-a).angle())
	_solid(node,Vector3(0,6.68,5.52),Vector3(9.7,1.76,3.7))
	return node

static func lower_ward_solid_at(x: float,z: float) -> bool:
	if absf(x)>31.0 or z < -10.5 or z>9.5: return false
	var p := Vector2(x,z)
	for pair: Array in APRON:
		if _near_segment(p,pair[0],pair[1],1.12): return true
	for t: Vector3 in [Vector3(-27,-7,2.54),Vector3(27,-7,2.73),Vector3(-15.6,3.88,2.92),Vector3(18.8,3.12,2.58)]:
		if p.distance_squared_to(Vector2(t.x,t.y))<t.z*t.z: return true
	for s:float in [-1.,1.]:
		if absf(x-5.50*s)<1.50 and absf(z-5.5)<2.25: return true
	return false

# Three lengths of communal stone wall, rather than an unbroken defensive ring.
# End angles are hand chosen so the old village gates face its three trade roads.
const RIM_ARCS := [[47.0,145.0,9],[175.0,238.0,6],[271.0,379.0,10]]

static func _rim_point(a: float) -> Vector2:
	var angle := deg_to_rad(a)
	var radial := 1.0 + 0.046*sin(3.0*angle+0.9) + 0.028*cos(5.0*angle-0.31)
	return Vector2(cos(angle)*30.0, sin(angle)*23.5)*radial

static func _rim_height(height_at: Callable,p: Vector2) -> float:
	return float(height_at.call(p.x,p.y)) if height_at.is_valid() else 0.0

## Optional sampler takes two local floats X/Z and returns the local surface Y.
## Fitted wall segments are generated only at world construction, never per frame.
static func village_rim(height_at: Callable=Callable()) -> Node3D:
	var key := "" if height_at.is_valid() else "dry_stone_rim"
	var g := Geo.new()
	var collisions := []
	var build_it := key.is_empty() or not _meshes.has(key)
	var pal := [Color("#8E8269"),Color("#A3977B"),Color("#99866C"),Color("#AAA086"),Color("#B1A488")]
	for j in RIM_ARCS.size():
		var arc: Array = RIM_ARCS[j]
		var count := int(arc[2])
		for i in count:
			var a := _rim_point(lerpf(arc[0],arc[1],float(i)/count))
			var b := _rim_point(lerpf(arc[0],arc[1],float(i+1)/count))
			var m := (a+b)*0.5
			var ax := (b-a).normalized()
			var norm := Vector2(-ax.y,ax.x)
			var y := _rim_height(height_at,m)
			var height := 0.83+0.20*float((i*3+j)%4)
			collisions.append([m,y,height,b-a])
			if not build_it: continue
			# Split the core into short sections so uneven ground never produces
			# long floating walls. Two irregular rows reveal individual stones.
			for k in 3:
				var p := a.lerp(b,k/3.0)
				var q := a.lerp(b,(k+1)/3.0)
				var s := (p+q)*0.5
				var land_y := _rim_height(height_at,s)
				var sgn := 1.0 if (k+i)%2 else -1.0
				var offs := norm*0.045*sgn
				g.wall(p-ax*0.09,q+ax*0.1,land_y-0.58,land_y+height*0.72,0.91,pal[(i+j+k)%5])
				var inset := ax*minf(0.055,p.distance_to(q)*0.06)
				var cap_y := land_y+height*(0.91+0.09*((k+i)%3))
				g.wall(p+inset+offs,q-inset+offs,land_y+height*0.72-0.03,cap_y,0.81,pal[(i*3+j+k+1)%5])
				if (i+k+j)%3==0:
					g.box(Vector3(s.x+norm.x*0.46,land_y+height*0.39,s.y+norm.y*0.46),Vector3(0.68,0.26,0.13),pal[(k+2)%5],-ax.angle())
			if i==0 or i==count-1:
				var end := a if i==0 else b
				var ey := _rim_height(height_at,end)
				g.box(Vector3(end.x,ey+0.81,end.y),Vector3(1.20,2.14,1.16),pal[4],-ax.angle())
				g.box(Vector3(end.x,ey+1.92,end.y),Vector3(1.36,0.26,1.31),pal[2],-ax.angle())
	var n := _place(key,g,"OldMarketEnclosure")
	for col: Array in collisions:
		var p: Vector2 = col[0]
		var dir: Vector2 = col[3]
		var h: float = col[2]
		_solid(n,Vector3(p.x,col[1]+h*0.45,p.y),Vector3(dir.length(),h+0.1,0.88),-dir.angle())
	return n

static func village_rim_solid_at(x:float,z:float) -> bool:
	if absf(x)>34.0 or absf(z)>27.0: return false
	var p := Vector2(x,z)
	var dist := (p/Vector2(30,23.5)).length_squared()
	if dist<0.78 or dist>1.24: return false
	for arc: Array in RIM_ARCS:
		var count := int(arc[2])
		for i in count:
			var a := _rim_point(lerpf(arc[0],arc[1],float(i)/count))
			var b := _rim_point(lerpf(arc[0],arc[1],float(i+1)/count))
			if _near_segment(p,a,b,0.72): return true
	return false
