extends MeshInstance3D
## Mini editor specials. Coordinates are local to the actor, with +Z forward.
const SLAM := "greatsword/slam"
const SPIN := "greatsword/spin"
const HIT := .83
# As the smash, a little heavier: it freezes only when it connects.
const SLAM_FX := {"impact": HIT, "hit_stop": false, "hit_slow": true, "hit_hold": .24, "hit_scale": 1.45}
# The turning blade passes the front; only a connecting blow freezes it.
const SPIN_FX := {"impact": .55, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_scale": 1.3}
const SLAM_KEYS := [
	{"t":0., "ready":true},
	{"t":.17, "hip":Vector3(0,-.22,-.08), "yaw":-32., "pitch":12.,
		"grip":Vector3(-.42,-.28,.48), "blade":Vector3(-.65,.7,.12)},
	{"t":.37, "hip":Vector3(0,-.07,-.1), "yaw":-24., "pitch":-11.,
		"grip":Vector3(-.35,.22,.33), "blade":Vector3(-.55,.76,-.36), "edge":Vector3(0,.4,1)},
	{"t":.53, "hip":Vector3(0,.01,-.13), "yaw":-25., "pitch":-24., "step":Vector3(0,.12,.06),
		"grip":Vector3(-.36,.26,.08), "blade":Vector3(-.33,-.36,-.88), "edge":Vector3(0,.88,-.36)},
	{"t":.68, "hip":Vector3(0,-.02,-.11), "yaw":-29., "pitch":-28., "step":Vector3(0,.15,.12),
		"grip":Vector3(-.35,.23,.06), "blade":Vector3(-.28,-.49,-.83), "edge":Vector3(0,.83,-.49)},
	{"t":.75, "hip":Vector3(0,-.09,.07), "pitch":-6., "step":Vector3(-.05,.06,.38), "back":Vector3(0,0,-.15),
		"grip":Vector3(-.29,.29,.52), "blade":Vector3(-.44,.86,-.25), "edge":Vector3(0,.25,1)},
	{"t":.79, "hip":Vector3(0,-.18,.19), "pitch":13., "step":Vector3(-.07,0,.55), "back":Vector3(0,0,-.21),
		"grip":Vector3(-.09,.02,.79), "blade":Vector3(-.12,.66,.74), "edge":Vector3(0,-.74,.66)},
	{"t":HIT, "hip":Vector3(0,-.32,.29), "pitch":31., "step":Vector3(-.07,0,.55), "back":Vector3(0,0,-.21),
		"grip":Vector3(0,-.47,.62), "blade":Vector3(0,-.27,1), "edge":Vector3(0,-1,-.27)},
	{"t":.92, "hip":Vector3(0,-.39,.32), "pitch":38., "step":Vector3(-.07,0,.55), "back":Vector3(0,0,-.21),
		"grip":Vector3(0,-.48,.56), "blade":Vector3(0,-.24,1), "edge":Vector3(0,-1,-.24)},
	{"t":1.16, "hip":Vector3(0,-.32,.29), "pitch":29., "step":Vector3(-.07,0,.55), "back":Vector3(0,0,-.21),
		"grip":Vector3(0,-.53,.55), "blade":Vector3(0,-.27,1), "edge":Vector3(0,-1,-.27)},
	{"t":1.43, "hip":Vector3(0,-.16,.1), "yaw":-15., "step":Vector3(0,0,.24),
		"grip":Vector3(-.28,-.39,.49), "blade":Vector3(-.55,.55,.62), "one_hand":true},
	{"t":1.72, "ready":true}
]
const SPIN_KEYS := [
	{"t":0., "ready":true, "revolution":0.},
	{"t":.24, "revolution":-25., "hip":Vector3(0,-.21,-.05), "yaw":-32., "pitch":9.,
		"grip":Vector3(-.5,-.44,.23), "blade":Vector3(-.94,.21,-.25)},
	{"t":.39, "revolution":-42., "hip":Vector3(0,-.32,-.06), "yaw":-42., "pitch":13.,
		"grip":Vector3(-.52,-.49,.18), "blade":Vector3(-.92,.08,-.38)},
	{"t":.51, "revolution":-15., "hip":Vector3(0,-.23,.02), "yaw":-16., "pitch":7.,
		"grip":Vector3(-.23,-.39,.61), "blade":Vector3(-.66,0,.75), "edge":Vector3(.75,0,.66)},
	{"t":.59, "revolution":35., "hip":Vector3(0,-.16,0), "back":Vector3(0,.12,-.11),
		"grip":Vector3(0,-.35,.76), "blade":Vector3(0,0,1), "edge":Vector3.RIGHT},
	{"t":.91, "revolution":315., "hip":Vector3(0,-.16,0), "back":Vector3(0,.12,-.11),
		"grip":Vector3(0,-.35,.76), "blade":Vector3(0,0,1), "edge":Vector3.RIGHT},
	{"t":1.03, "revolution":367., "hip":Vector3(.04,-.27,.06), "yaw":32., "pitch":12., "stance":.14,
		"grip":Vector3(.43,-.42,.39), "blade":Vector3(.92,-.05,.38), "edge":Vector3(.38,0,-.92)},
	{"t":1.16, "revolution":382., "hip":Vector3(.09,-.31,.08), "yaw":41., "pitch":16., "stance":.14,
		"grip":Vector3(.52,-.51,.2), "blade":Vector3(.97,-.19,-.18)},
	{"t":1.43, "revolution":363., "hip":Vector3(0,-.18,0),
		"grip":Vector3(-.12,-.33,.61), "blade":Vector3(-.17,.74,.65), "one_hand":true},
	{"t":1.68, "revolution":360., "ready":true}
]

var surface := ImmediateMesh.new()
var ink := StandardMaterial3D.new()
var history: Array[Transform3D] = []
var times: Array[float] = []
var previous := ""
var center := Vector3.ZERO

func _init() -> void:
	mesh = surface
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED

func _vertex(p: Vector3, color: Color) -> void:
	surface.surface_set_color(color)
	surface.surface_add_vertex(p)

func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Color, outside: Color, tail := 1.) -> void:
	var inner_tail := Color(inside,inside.a*tail)
	var outer_tail := Color(outside,outside.a*tail)
	_vertex(a,inner_tail)
	_vertex(b,outer_tail)
	_vertex(c,inside)
	_vertex(c,inside)
	_vertex(b,outer_tail)
	_vertex(d,outside)

func draw_attack(clip: String, t: float, hand: Transform3D) -> void:
	if surface.get_surface_count(): surface.clear_surfaces()
	if clip != previous or (not times.is_empty() and t < times[-1]):
		history.clear()
		times.clear()
		center = Vector3.ZERO
	previous = clip
	if clip not in [SLAM, SPIN]: return
	var slam := clip == SLAM
	var span := .115 if slam else .23
	while not times.is_empty() and t-times[0] > span:
		times.pop_front()
		history.pop_front()
	if t >= (.69 if slam else .46) and t <= (HIT+.02 if slam else 1.09):
		history.append(hand)
		times.append(t)
	var age := t-HIT
	var fracture := slam and age >= 0. and age < .79
	if history.size() < 2 and not fracture: return
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES,ink)
	for i in range(1,history.size()):
		var a := history[i-1]
		var b := history[i]
		# Subdivide fast arcs even when the preview runs at 30 fps.
		var steps := maxi(1,ceili(a.basis.y.angle_to(b.basis.y)/.09))
		var start := a
		var opacity := pow(1.-(t-times[i-1])/span,2.)
		for j in range(1,steps+1):
			var f := float(j)/steps
			var end := a.interpolate_with(b,f)
			var alpha := pow(1.-(t-lerpf(times[i-1],times[i],f))/span,2.)
			var tail := opacity/maxf(alpha,.00001)
			var gold := Color(1,.51,.09,.68*alpha)
			var white := Color(1,.97,.78,alpha)
			_strip(start*Vector3(0,.32,0),start*Vector3(0,1.19,0),end*Vector3(0,.32,0),end*Vector3(0,1.19,0),Color(1,.28,.04,0),gold,tail)
			_strip(start*Vector3(0,1.19,0),start*Vector3(0,1.24,0),end*Vector3(0,1.19,0),end*Vector3(0,1.24,0),white,gold,tail)
			start = end
			opacity = alpha
	if fracture:
		if center == Vector3.ZERO:
			center = hand.origin + hand.basis.y * 1.2
			center.y = .005
		_cracks(age)
	surface.surface_end()

func _cracks(age: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7283
	var fade := 1.-smoothstep(.43,.79,age)
	var glow := Color(1,.55,.08,1.-smoothstep(.05,.36,age))
	var dark := Color(.13,.08,.09,fade)
	for i in 12:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i*TAU/12.+rng.randf_range(-.18,.18))
		var side := dir.cross(Vector3.UP)
		var p := center
		var length := rng.randf_range(.33,.74)
		for j in 5:
			var reach := smoothstep(.02*j,.02*j+.05,age+.008)
			var q := p + (dir*length*.2 + side*rng.randf_range(-.055,.055))*reach
			var w := side*.004*(5-j)
			_strip(p-w,p+w,q-w*.6,q+w*.6,dark,dark)
			_strip(p-w*.28,p+w*.28,q,q+w*.15,glow,glow)
			if j == 2:
				_vertex(p,dark)
				_vertex(p.lerp(q,.23),dark)
				_vertex(q+(side*(-.14 if i%2 else .14)+dir*.11)*reach,dark)
			p = q
		var flight := age/rng.randf_range(.27,.54)
		var peak := rng.randf_range(.12,.42)
		var radius := rng.randf_range(.018,.055)
		if flight < 1.:
			var rock := center+dir*length*flight+Vector3.UP*4.*peak*flight*(1.-flight)
			var axis := dir.rotated(side,flight*9.)*radius*(1.-flight)
			_vertex(rock-axis,dark)
			_vertex(rock+axis,Color(.54,.32,.2))
			_vertex(rock+side*radius+Vector3.UP*radius,glow)
