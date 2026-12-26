extends RefCounted

const WOOD := Color("663d30")
const TRIM := Color("985734")
const INK := Color("392536")
const GLASS := Color("416581")
var cube := BoxMesh.new()
var attic := PrismMesh.new()
var material := ShaderMaterial.new()
var frame := Basis.IDENTITY
var parts := [[], [], [], []]
var blossom := SphereMesh.new()

func _init() -> void:
	blossom.radial_segments = 6
	blossom.rings = 2
	material.shader = preload("res://scripts/world_jrpg/lumiere_cottage.gdshader")

func _box(p: Vector3, size: Vector3, color: Color, roll := 0.0, kind := 0, batch := 0, pitch := 0.0) -> void:
	var basis := frame * Basis.from_euler(Vector3(pitch, 0, roll))
	parts[batch].append([Transform3D(basis.scaled_local(size), frame * p), color, Color(kind,0,0)])

func _flush(root: Node3D) -> void:
	for i in parts.size():
		var items: Array = parts[i]
		if items.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = [cube, attic, cube, blossom][i]
		mm.instance_count = items.size()
		for j in items.size():
			mm.set_instance_transform(j, items[j][0])
			mm.set_instance_color(j, items[j][1])
			mm.set_instance_custom_data(j, items[j][2])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = material
		if i >= 2:
			node.visibility_range_end = 92
			node.visibility_range_end_margin = 8
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
		items.clear()

func build(root: Node3D, half: Vector2, style: int, lot: int, shop: bool) -> void:
	var wall: Color = [Color("ffdfa9"),Color("fce6cc"),Color("e8b383"),Color("ffefce")][lot % 4]
	var tile: Color = [Color("c65329"),Color("dc722f"),Color("a74028"),Color("ce5926")][(lot / 7) % 4]
	var floors := 2 if shop or style == 1 or style == 3 else 1
	var h := floors * 3.85
	frame = Basis.IDENTITY
	_box(Vector3(0,h/2,0),Vector3(half.x*2,h,half.y*2),wall)
	_box(Vector3(0,0.39,0),Vector3(half.x*2+0.16,0.78,half.y*2+0.16),Color("ad9480"),0,3)
	for face in 4:
		frame = Basis(Vector3.UP, face * PI/2)
		var x := half[face%2]
		var z := half[(face+1)%2]
		for level in floors:
			var y := level*3.85
			_box(Vector3(0,y+3.69,z),Vector3(2*x+0.32,0.34,0.34),WOOD,0,1)
			for post in [-1.0,-0.34,0.34,1.0]:
				_box(Vector3(post*x,y+1.9,z+0.03),Vector3(0.22,3.8,0.23),WOOD,0,1)
			for bay in range(-1,2):
				var a := bay*x*0.67
				if face == 0 and level == 0 and bay == 0:
					_door(z)
				elif level > 0 and bay != 0 and (style == 1 or face%2 == 1):
					_box(Vector3(a,y+1.85,z+0.04),Vector3(0.19,Vector2(x*0.59,3.4).length(),0.16),TRIM,bay*atan(x*0.59/3.4),1)
				else:
					_window(a,y+2.05,z)
	if shop:
		frame = Basis.IDENTITY
		_signboard(half.x,half.y,lot)
		if lot % 2 == 1 or style in [2,4]:
			_balcony(half.x, half.y, lot)
		else:
			_awning(half.x,half.y,Color("128795") if lot%3 else Color("bc3940"))
	var cross := style == 2 or style == 3 and not shop
	frame = Basis(Vector3.UP, PI/2 if cross else 0.0)
	var w := half.y if cross else half.x
	var d := half.x if cross else half.y
	var slope := 0.87 + style*0.1
	var rise := w*slope
	_box(Vector3(0,h+rise/2,0),Vector3(2*w,rise,2*d),wall,0,0,1)
	for side in [-1,1]:
		var b := w+0.61
		var length := b*sqrt(1+slope*slope)
		_box(Vector3(side*b/2,h+rise-b*slope/2,0),Vector3(length,0.25,2*d+1.36),tile,-side*atan(slope),2)
		_box(Vector3(side*b,h-0.61*slope,0),Vector3(0.24,0.31,2*d+1.5),WOOD,0,1)
		for end in [-1,1]:
			_box(Vector3(side*b/2,h+rise-b*slope/2,end*(d+0.69)),Vector3(length+0.45,0.38,0.18),WOOD,-side*atan(slope),1)
			_box(Vector3(side*w*0.43,h+rise*0.28,end*d),Vector3(0.18,rise*0.56,0.22),WOOD)
		_window(0,h+1.21,side*d,side)
	_box(Vector3(0,h+rise,0),Vector3(0.38,0.36,2*d+1.85),TRIM)
	if cross and w > 3.1:
		frame = Basis.IDENTITY
		var base := Vector3(0,h+0.64,w-0.83)
		_box(base,Vector3(2.24,1.92,1.9),wall)
		_box(base+Vector3.UP*1.56,Vector3(2.24,1.2,1.9),wall,0,0,1)
		_window(0,h+0.74,w+0.12)
		for s in [-1,1]:
			_box(base+Vector3(s*0.72,1.46,0),Vector3(2.06,0.18,2.52),tile,-s*0.78,2)
			_box(base+Vector3(s*0.72,1.46,1.27),Vector3(2.16,0.21,0.14),WOOD,-s*0.78,1)
		frame = Basis(Vector3.UP,PI/2)
	var chimney := Vector3(w*0.56,h+rise*0.45,-d*0.46)
	_box(chimney,Vector3(0.94,rise*0.9,1.08),Color("cfb299"),0,3)
	_box(chimney+Vector3.UP*rise*0.45,Vector3(1.18,0.33,1.3),WOOD)
	_flush(root)

func _window(x: float,y: float,z: float,s := 1) -> void:
	var p := Vector3(x,y,z)
	_box(p,Vector3(1.52,1.98,0.3),WOOD)
	_box(p+Vector3(0,0,s*0.16),Vector3(1.22,1.68,0.05),GLASS,0,4)
	_box(p+Vector3(0,-0.97,s*0.15),Vector3(1.72,0.15,0.5),TRIM)
	_box(p+Vector3(0,0,s*0.2),Vector3(0.08,1.74,0.07),INK,0,0,2)
	for dy in [-0.3,0.3]:
		_box(p+Vector3(0,dy,s*0.2),Vector3(1.27,0.07,0.07),INK,0,0,2)

func _door(z: float) -> void:
	_box(Vector3(0,1.78,z),Vector3(2.28,3.56,0.38),INK)
	_box(Vector3(0,1.62,z+0.2),Vector3(1.91,3.24,0.09),TRIM,0,1)
	for y in [0.55,2.62]:
		_box(Vector3(0,y,z+0.27),Vector3(1.95,0.13,0.08),WOOD,0,0,2)
	_box(Vector3(0.67,1.46,z+0.36),Vector3.ONE*0.19,Color("ffb539"),0,0,2)

func _awning(x: float,z: float,tint: Color) -> void:
	var stripe := 2*x/13
	for i in 13:
		var a := (i-6)*stripe
		var color := tint if i%2 == 0 else Color("fff0ca")
		_box(Vector3(a,3.81,z+1.02),Vector3(stripe,0.09,2.23),color,0,0,0,0.32)
		_box(Vector3(a,3.28,z+2.06),Vector3(stripe,0.38,0.09),color)
		_box(Vector3(a,3.09,z+2.06),Vector3(stripe*0.68,0.22,0.08),color,0,0,2)
	for s in [-1,1]:
		_box(Vector3(s*(x-0.14),2.86,z+1),Vector3(0.13,0.14,2.55),WOOD,0,1,0,-0.61)


func _balcony(x: float,z: float,lot: int) -> void:
	var span := x*0.81
	_box(Vector3(0,3.77,z+0.71),Vector3(span*2+0.44,0.26,1.56),WOOD,0,1)
	for y in [4.09,5.03]:
		_box(Vector3(0,y,z+1.39),Vector3(span*2+0.27,0.15,0.16),TRIM,0,1)
		for side in [-1,1]:
			_box(Vector3(side*span,y,z+0.7),Vector3(0.14,0.16,1.4),WOOD)
	for i in 17:
		_box(Vector3((i-8)*span/8,4.46,z+1.39),Vector3(0.1,1.2,0.11),WOOD)
	for side in [-1,1]:
		var a: float = side*span*0.69
		_box(Vector3(a,3.25,z+0.69),Vector3(0.19,0.22,1.62),WOOD,0,1,0,-0.61)
		_box(Vector3(a,4.68,z+1.66),Vector3(1.87,0.4,0.44),TRIM,0,1)
		for j in 13:
			var p := Vector3(a+(j-6)*0.136,4.94+0.13*sin(j*4.7),z+1.72+0.1*cos(j*2.4))
			_box(p,Vector3(0.39,0.43,0.48),Color("589439") if j%2 else Color("386132"),j*2.4,0,3)
			_box(p+Vector3(0,0.14,0.22),Vector3.ONE*0.16,Color("ff5243") if (lot+j)%3 else Color("ffdd89"),j*1.7,0,3)

# A projecting gilded sign is readable from both approaches to the shop.
func _signboard(x: float,z: float,lot: int) -> void:
	var edge := x-0.36
	var brass := Color("efbb59")
	var enamel := Color("1b6265") if lot%2 else Color("963d34")
	_box(Vector3(edge,4.36,z+1.72),Vector3(0.16,0.17,3.52),WOOD,0,1)
	_box(Vector3(edge,4.36,z+3.51),Vector3.ONE*0.26,brass,0,0,3)
	for offset in [-0.43,0.43]:
		_box(Vector3(edge,4.02,z+2.79+offset),Vector3(0.06,0.62,0.06),INK)
	var center := Vector3(edge,3.2,z+2.79)
	_box(center,Vector3(0.18,1.18,1.42),WOOD)
	_box(center,Vector3(0.21,1.04,1.28),brass)
	_box(center,Vector3(0.24,0.94,1.18),enamel)
	for side in [-1,1]:
		var p := center+Vector3(side*0.13,0,0)
		if lot%2:
			for i in 4:
				_box(p,Vector3(0.04,0.72,0.1),brass,0,0,2,i*PI/4)
		else:
			_box(p,Vector3(0.06,0.52,0.52),brass,0,0,2,PI/4)
			_box(p+Vector3(side*0.04,0,0),Vector3(0.04,0.31,0.31),enamel,0,0,2,PI/4)
