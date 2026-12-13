extends Node3D
## Lightweight fantasy props in standard-001 space. Local Y points to the tip.
const GOLD := Color("#e9bb60")
const NIGHT := Color("#28344b")
const SILVER := Color("#b8d5ed")
const GEMS := {
	"sword": Color("#47edff"), "greatsword": Color("#ff9854"),
	"dual": Color("#68ffcf"), "staff": Color("#c596ff")
}
const LENGTHS := {"sword":0.405,"greatsword":0.535,"dual":0.30,"staff":0.42}
var reach: float
var accent: Color
var flash: MeshInstance3D


func build(kind: String) -> void:
	reach = LENGTHS[kind]
	accent = GEMS[kind]
	var long := kind == "greatsword"
	var bottom := -0.45 if kind == "staff" else (-0.14 if long else -0.068)
	_bar(bottom,0.062,0.013 if long else 0.010,NIGHT)
	_bar(bottom,bottom+0.018,0.016,GOLD)
	_bar(0.043,0.062,0.015,GOLD)
	if kind == "staff":
		_bar(0.062,0.299,0.011,NIGHT)
		_bar(0.279,0.312,0.018,GOLD)
		_bar(-0.33,-0.32,0.012,GOLD)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.048
		ring.outer_radius = 0.059
		ring.rings = 24
		ring.ring_segments = 8
		_part(ring,Vector3.UP*0.36,GOLD).rotation.x = PI/2
		_crystal(Vector3.UP*0.36,0.027,0.043,accent)
		for side: int in [-1,1]:
			_crystal(Vector3(0.054*side,0.36,0),0.013,0.024,accent)
	else:
		var width := 0.044 if long else (0.018 if kind == "dual" else 0.025)
		_blade(width)
		for side: int in [-1,1]:
			var wing := BoxMesh.new()
			wing.size = Vector3(width*1.55+0.025,0.014,0.021)
			_part(wing,Vector3(wing.size.x*side*0.48,0.067,0),GOLD).rotation.z = side*0.32
		_crystal(Vector3.UP*0.064,0.023,0.032,accent)
		_crystal(Vector3.UP*bottom,0.013,0.018,accent)
	var star := SphereMesh.new()
	star.radius = 0.035
	star.height = 0.07
	flash = _part(star,Vector3.UP*reach,accent)
	flash.visible = false


func _blade(width: float) -> void:
	var base := 0.065
	var tip := reach - width*2.3
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1,1]:
		for face: int in [-1,1]:
			var ridge := Vector3(0,0,face*0.009)
			var edge := Vector3.RIGHT*width*side
			var a := ridge + Vector3.UP*base
			var b := edge + Vector3.UP*base
			var c := edge*0.76 + Vector3.UP*tip
			var d := ridge + Vector3.UP*tip
			mesh.surface_set_color((SILVER if side == face else Color("#6385ad")).srgb_to_linear())
			mesh.surface_set_normal(Vector3(side*0.4,0,face).normalized())
			for p in [a,b,c,a,c,d,d,c,Vector3.UP*reach]:
				mesh.surface_add_vertex(p)
	mesh.surface_end()
	var blade := _part(mesh,Vector3.ZERO,Color.WHITE)
	var mat := blade.material_override as StandardMaterial3D
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var line := BoxMesh.new()
	line.size = Vector3(width*0.16,tip-base-0.04,0.019)
	_part(line,Vector3.UP*(tip+base)*0.5,accent)


func _crystal(at: Vector3, radius: float, height: float, color: Color) -> void:
	for side: int in [-1,1]:
		var piece := CylinderMesh.new()
		piece.top_radius = 0.0
		piece.bottom_radius = radius
		piece.height = height
		piece.radial_segments = 5
		var shard := _part(piece,at+Vector3.UP*side*height*0.5,color)
		if side < 0: shard.rotation.x = PI


func _bar(low: float, high: float, radius: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.radial_segments = 10
	mesh.height = high-low
	_part(mesh,Vector3.UP*(low+high)*0.5,color)


func _part(mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.42
	if color == accent:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.55
	item.material_override = mat
	add_child(item)
	item.position = at
	return item
