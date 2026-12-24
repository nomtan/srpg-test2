extends MeshInstance3D
## The mini body's greatsword attacks and guard (mini_combat.gd): their keys, hit times and slash arcs, and the slam's
## broken ground, which this node draws. Coordinates are local to the actor, with +Z forward.
## Keys as SwordCombat's GS_*_KEYS, with "ease" (MiniCombat._eased) and the spin's "revolution", the whole body's turn; "turn" as the
## weapon stances'.
## Every blow: a dip off the shoulder, a wind-up that keeps creeping, the hips ahead of the blade, a braking
## follow-through, and the blade swung up and back onto the shoulder.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const SLAM := "greatsword/slam"
const SPIN := "greatsword/spin"
const HIT := .44 # the slam's
# A blow slows the clip only when it connects.
const FX := {
	Gear.GS_SWEEP: {"impact": .375, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_scale": 1.3},
	Gear.GS_SMASH: {"impact": .39, "hit_stop": false, "hit_slow": true, "hit_hold": .22, "hit_scale": 1.35},
	SLAM: {"impact": HIT, "hit_stop": false, "hit_slow": true, "hit_hold": .24, "hit_scale": 1.45},
	SPIN: {"impact": .30, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_scale": 1.3},
}
# Flat cut from the right: coiled low behind the hip, thrown round by the hips into a long lunge.
const SWEEP_KEYS := [
	{"t":0., "ready":true},
	{"t":.09, "ease":-1.6, "hip":Vector3(.02,-.32,-.05), "yaw":-34., "hip_yaw":-14., "pitch":9., "stance":.26, "look":.9,
		"grip":Vector3(-.62,-.12,.26), "blade":Vector3(-.35,.5,-.8), "one_hand":true},
	{"t":.20, "ease":.5, "hip":Vector3(.07,-.36,-.16), "yaw":-60., "hip_yaw":-26., "pitch":12., "roll":-4., "stance":.26, "look":.9,
		"step":Vector3(0,0,-.2), "back":Vector3(0,0,.16), "grip":Vector3(-.76,-.4,.12), "blade":Vector3(-.5,.12,-.86)},
	{"t":.29, "hip":Vector3(.09,-.41,-.2), "yaw":-68., "hip_yaw":-30., "pitch":14., "roll":-5., "stance":.26, "look":.9,
		"step":Vector3(0,0,-.2), "back":Vector3(0,0,.16), "grip":Vector3(-.78,-.42,.04), "blade":Vector3(-.36,.06,-.93)},
	{"t":.325, "hip":Vector3(.03,-.34,.04), "yaw":-42., "hip_yaw":2., "pitch":12., "stance":.2, "look":.9,
		"step":Vector3(-.05,.12,.2), "back":Vector3(0,0,-.05), "grip":Vector3(-.6,-.42,.44), "blade":Vector3(-.97,.03,-.22)},
	{"t":.35, "hip":Vector3(-.02,-.34,.2), "yaw":-12., "hip_yaw":14., "pitch":13., "stance":.18, "look":.9,
		"step":Vector3(-.1,.02,.52), "back":Vector3(0,0,-.22), "grip":Vector3(-.16,-.42,.68), "blade":Vector3(-.68,0,.73)},
	{"t":.375, "hip":Vector3(-.04,-.37,.28), "yaw":18., "hip_yaw":20., "pitch":14., "stance":.18, "look":.9,
		"step":Vector3(-.1,0,.6), "back":Vector3(0,0,-.32), "grip":Vector3(.14,-.42,.7), "blade":Vector3(.18,-.02,.98)},
	{"t":.40, "hip":Vector3(-.05,-.39,.3), "yaw":42., "hip_yaw":24., "pitch":14., "roll":3., "stance":.18, "look":.9,
		"step":Vector3(-.1,0,.6), "back":Vector3(0,0,-.34), "grip":Vector3(.42,-.42,.44), "blade":Vector3(.88,0,.47)},
	{"t":.44, "hip":Vector3(-.05,-.41,.31), "yaw":56., "hip_yaw":26., "pitch":14., "roll":5., "stance":.18, "look":.9,
		"step":Vector3(-.1,0,.6), "back":Vector3(0,0,-.34), "grip":Vector3(.72,-.38,.24), "blade":Vector3(.92,.05,-.38)},
	{"t":.55, "ease":.4, "hip":Vector3(-.05,-.44,.33), "yaw":64., "hip_yaw":28., "pitch":15., "roll":7., "stance":.18, "look":.9,
		"step":Vector3(-.1,0,.6), "back":Vector3(0,0,-.34), "grip":Vector3(.78,-.32,.1), "blade":Vector3(.72,.14,-.68)},
	{"t":.66, "ease":-1.6, "hip":Vector3(-.04,-.39,.28), "yaw":54., "hip_yaw":24., "pitch":12., "roll":4., "stance":.18, "look":.9,
		"step":Vector3(-.1,0,.6), "back":Vector3(0,0,-.34), "grip":Vector3(.74,-.34,.22), "blade":Vector3(.85,.22,-.45)},
	{"t":.79, "ease":1.6, "hip":Vector3(-.01,-.24,.12), "yaw":4., "hip_yaw":4., "pitch":4., "stance":.24, "look":.9,
		"step":Vector3(-.03,.1,.2), "back":Vector3(0,0,-.08), "grip":Vector3(-.2,-.1,.62), "blade":Vector3(.12,.96,.24), "one_hand":true},
	{"t":.94, "ease":.6, "ready":true},
]
# Downward cut: up on the back foot with the blade hung behind, then over the head and down to the ground.
const SMASH_KEYS := [
	{"t":0., "ready":true},
	{"t":.09, "ease":-1.6, "hip":Vector3(0,-.38,-.06), "yaw":-22., "hip_yaw":-12., "pitch":16., "stance":.24, "look":.9,
		"grip":Vector3(-.62,-.02,.34), "blade":Vector3(.2,.42,-.88), "one_hand":true},
	{"t":.20, "ease":.5, "hip":Vector3(0,.0,-.12), "yaw":-22., "hip_yaw":-12., "pitch":-15., "look":.9, "nod":8.,
		"step":Vector3(0,.12,.06), "back":Vector3(0,0,-.1), "grip":Vector3(-.5,.34,.44), "blade":Vector3(-.2,.1,-.97), "edge":Vector3(0,.97,.1)},
	{"t":.29, "hip":Vector3(0,.03,-.16), "yaw":-26., "hip_yaw":-14., "pitch":-22., "look":.9, "nod":12.,
		"step":Vector3(0,.24,.16), "back":Vector3(0,0,-.1), "grip":Vector3(-.5,.36,.36), "blade":Vector3(-.16,-.36,-.92), "edge":Vector3(0,.92,-.36)},
	{"t":.33, "hip":Vector3(-.01,-.06,.06), "yaw":-14., "hip_yaw":-4., "pitch":-6., "look":.9,
		"step":Vector3(-.04,.12,.42), "back":Vector3(0,0,-.2), "grip":Vector3(-.28,.62,.34), "blade":Vector3(-.12,.8,-.6), "edge":Vector3(0,.6,.8)},
	{"t":.35, "hip":Vector3(-.02,-.16,.16), "yaw":-4., "hip_yaw":2., "pitch":8., "look":.9,
		"step":Vector3(-.06,.02,.58), "back":Vector3(0,0,-.28), "grip":Vector3(-.16,.4,.72), "blade":Vector3(-.08,.88,.47), "edge":Vector3(0,-.47,.88)},
	{"t":.37, "hip":Vector3(-.02,-.28,.24), "yaw":2., "hip_yaw":4., "pitch":22., "look":.9,
		"step":Vector3(-.06,0,.62), "back":Vector3(0,0,-.32), "grip":Vector3(-.04,-.06,.88), "blade":Vector3(-.04,.36,.93), "edge":Vector3(0,-.93,.36)},
	{"t":.39, "hip":Vector3(-.02,-.38,.3), "yaw":4., "hip_yaw":5., "pitch":32., "look":.9,
		"step":Vector3(-.06,0,.62), "back":Vector3(0,0,-.34), "grip":Vector3(.01,-.42,.68), "blade":Vector3(0,-.18,.98), "edge":Vector3(0,-.98,-.18)},
	{"t":.48, "ease":.4, "hip":Vector3(-.02,-.47,.33), "yaw":5., "hip_yaw":6., "pitch":38., "look":.9, "nod":-10.,
		"step":Vector3(-.06,0,.62), "back":Vector3(0,0,-.34), "grip":Vector3(.01,-.44,.6), "blade":Vector3(0,-.15,.99), "edge":Vector3(0,-.99,-.15)},
	{"t":.62, "ease":-1.6, "hip":Vector3(-.02,-.41,.29), "yaw":4., "hip_yaw":5., "pitch":31., "look":.9, "nod":-8.,
		"step":Vector3(-.06,0,.62), "back":Vector3(0,0,-.34), "grip":Vector3(.01,-.46,.6), "blade":Vector3(0,-.13,.99), "edge":Vector3(0,-.99,-.13)},
	{"t":.77, "ease":1.6, "hip":Vector3(-.01,-.24,.12), "yaw":-6., "pitch":6., "stance":.2, "look":.9,
		"step":Vector3(-.03,.1,.22), "back":Vector3(0,0,-.1), "grip":Vector3(-.36,-.1,.6), "blade":Vector3(-.12,.93,.34), "one_hand":true},
	{"t":.92, "ease":.6, "ready":true},
]
# The smash from the air: a deep crouch, a leap with the blade hung behind, and all the weight on it coming down.
const SLAM_KEYS := [
	{"t":0., "ready":true},
	{"t":.10, "ease":-1.6, "hip":Vector3(0,-.52,-.06), "yaw":-22., "hip_yaw":-10., "pitch":24., "stance":.26, "look":.9, "nod":-10.,
		"grip":Vector3(-.6,-.1,.34), "blade":Vector3(.1,.5,-.86), "one_hand":true},
	{"t":.20, "ease":.7, "hip":Vector3(0,.95,.02), "yaw":-22., "hip_yaw":-10., "pitch":-12., "look":.9, "nod":10.,
		"step":Vector3(0,1.05,.2), "back":Vector3(0,.8,-.3), "grip":Vector3(-.5,.34,.44), "blade":Vector3(-.2,.2,-.96), "edge":Vector3(0,.96,.2)},
	{"t":.31, "ease":.5, "hip":Vector3(0,1.5,.12), "yaw":-26., "hip_yaw":-12., "pitch":-26., "look":.9, "nod":16.,
		"step":Vector3(0,1.85,.36), "back":Vector3(0,1.6,-.42), "grip":Vector3(-.5,.36,.36), "blade":Vector3(-.16,-.45,-.88), "edge":Vector3(0,.88,-.45)},
	{"t":.36, "ease":1.5, "hip":Vector3(0,1.2,.24), "yaw":-12., "hip_yaw":-4., "pitch":-4., "look":.9,
		"step":Vector3(-.03,1.35,.6), "back":Vector3(0,1.25,-.3), "grip":Vector3(-.26,.62,.36), "blade":Vector3(-.1,.88,-.46), "edge":Vector3(0,.46,.88)},
	{"t":.39, "hip":Vector3(0,.7,.32), "yaw":-2., "pitch":14., "look":.9,
		"step":Vector3(-.06,.75,.74), "back":Vector3(0,.7,-.24), "grip":Vector3(-.12,.3,.78), "blade":Vector3(-.05,.8,.6), "edge":Vector3(0,-.6,.8)},
	{"t":.415, "hip":Vector3(0,.12,.38), "pitch":28., "look":.9,
		"step":Vector3(-.07,.22,.8), "back":Vector3(0,.2,-.22), "grip":Vector3(-.02,-.1,.86), "blade":Vector3(0,.3,.95), "edge":Vector3(0,-.95,.3)},
	{"t":HIT, "hip":Vector3(0,-.42,.42), "pitch":38., "stance":.12, "look":.9, "nod":-8.,
		"step":Vector3(-.07,0,.82), "back":Vector3(0,0,-.22), "grip":Vector3(0,-.42,.62), "blade":Vector3(0,-.24,.97), "edge":Vector3(0,-.97,-.24)},
	{"t":.53, "ease":.4, "hip":Vector3(0,-.56,.44), "pitch":46., "stance":.12, "look":.9, "nod":-16.,
		"step":Vector3(-.07,0,.82), "back":Vector3(0,0,-.22), "grip":Vector3(0,-.42,.56), "blade":Vector3(0,-.18,.98), "edge":Vector3(0,-.99,-.14)},
	{"t":.72, "ease":-1.6, "hip":Vector3(0,-.48,.4), "pitch":37., "stance":.12, "look":.9, "nod":-12.,
		"step":Vector3(-.07,0,.82), "back":Vector3(0,0,-.22), "grip":Vector3(0,-.44,.56), "blade":Vector3(0,-.18,.98), "edge":Vector3(0,-.99,-.13)},
	{"t":.89, "ease":1.6, "hip":Vector3(0,-.26,.16), "yaw":-6., "pitch":8., "stance":.22, "look":.9,
		"step":Vector3(-.03,.12,.28), "back":Vector3(0,0,-.06), "grip":Vector3(-.36,-.1,.6), "blade":Vector3(-.12,.93,.34), "one_hand":true},
	{"t":1.05, "ease":.6, "ready":true},
]
# Once round on the left foot with the blade trailing at arm's length, braked in a low, wide stance.
const SPIN_KEYS := [
	{"t":0., "ready":true, "revolution":0.},
	{"t":.08, "ease":-1.6, "revolution":-12., "hip":Vector3(.02,-.34,-.04), "yaw":-34., "hip_yaw":-14., "pitch":10., "stance":.26, "look":.9,
		"grip":Vector3(-.62,-.12,.26), "blade":Vector3(-.4,.45,-.8), "one_hand":true},
	{"t":.17, "ease":.5, "revolution":-34., "hip":Vector3(.06,-.42,-.1), "yaw":-54., "hip_yaw":-20., "pitch":14., "roll":-4., "stance":.28, "look":.9,
		"grip":Vector3(-.76,-.4,.14), "blade":Vector3(-.6,.08,-.8)},
	{"t":.235, "revolution":-44., "hip":Vector3(.07,-.47,-.12), "yaw":-60., "hip_yaw":-22., "pitch":16., "roll":-5., "stance":.28, "look":.9,
		"grip":Vector3(-.78,-.42,.08), "blade":Vector3(-.5,.04,-.86)},
	{"t":.27, "revolution":-10., "hip":Vector3(.02,-.34,.02), "yaw":-26., "hip_yaw":-4., "pitch":9., "stance":.16, "look":.9,
		"grip":Vector3(-.3,-.42,.5), "blade":Vector3(-.9,.02,.42), "edge":Vector3(.42,0,.9)},
	{"t":.31, "revolution":50., "hip":Vector3(0,-.24,0), "yaw":-6., "pitch":5., "roll":-5., "step":Vector3(.08,.2,.06),
		"grip":Vector3(-.12,-.38,.74), "blade":Vector3(-.42,.02,.9), "edge":Vector3(.9,0,.42)},
	{"t":.45, "revolution":300., "hip":Vector3(0,-.24,0), "yaw":-6., "pitch":5., "roll":-5., "step":Vector3(.08,.2,.06),
		"grip":Vector3(-.12,-.38,.74), "blade":Vector3(-.42,.02,.9), "edge":Vector3(.9,0,.42)},
	{"t":.50, "revolution":362., "hip":Vector3(.0,-.38,.1), "yaw":14., "hip_yaw":6., "pitch":12., "stance":.24, "look":.9,
		"step":Vector3(-.06,0,.3), "back":Vector3(0,0,-.2), "grip":Vector3(.2,-.42,.62), "blade":Vector3(.5,0,.86), "edge":Vector3(.86,0,-.5)},
	{"t":.54, "revolution":376., "hip":Vector3(-.03,-.47,.14), "yaw":38., "hip_yaw":14., "pitch":15., "roll":5., "stance":.28, "look":.9,
		"step":Vector3(-.08,0,.34), "back":Vector3(0,0,-.24), "grip":Vector3(.68,-.4,.34), "blade":Vector3(.97,.03,-.1)},
	{"t":.64, "ease":.4, "revolution":382., "hip":Vector3(-.03,-.52,.15), "yaw":48., "hip_yaw":16., "pitch":17., "roll":7., "stance":.28, "look":.9,
		"step":Vector3(-.08,0,.34), "back":Vector3(0,0,-.24), "grip":Vector3(.76,-.34,.2), "blade":Vector3(.86,.12,-.5)},
	{"t":.75, "ease":-1.6, "revolution":378., "hip":Vector3(-.03,-.45,.12), "yaw":40., "hip_yaw":14., "pitch":13., "roll":4., "stance":.28, "look":.9,
		"step":Vector3(-.08,0,.34), "back":Vector3(0,0,-.24), "grip":Vector3(.72,-.34,.26), "blade":Vector3(.92,.2,-.3)},
	{"t":.87, "ease":1.6, "revolution":364., "hip":Vector3(0,-.27,.04), "yaw":4., "pitch":5., "stance":.28, "look":.9,
		"step":Vector3(0,.08,.0), "back":Vector3(0,0,.06), "grip":Vector3(-.2,-.1,.62), "blade":Vector3(.12,.96,.24), "one_hand":true},
	{"t":1.02, "ease":.6, "revolution":360., "ready":true},
]
# The blade across the front, tip up to the right, the feet and the crouch those of the stance (Stances.STANDARD).
const GUARD_KEYS := [
	{"t":0., "ready":true},
	{"t":.14, "ease":.5, "hip":Vector3(0,-.28,-.03), "stance":.34, "yaw":22., "hip_yaw":-14., "pitch":9., "look":.9,
		"step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(.21,-.24,.6), "blade":Vector3(-.6,.75,.2)},
]
const CLIPS := {Gear.GS_SWEEP: SWEEP_KEYS, Gear.GS_SMASH: SMASH_KEYS, SLAM: SLAM_KEYS, SPIN: SPIN_KEYS, Gear.GS_GUARD: GUARD_KEYS}
# The ink arcs along the tip's way: start, seconds to the full swing, center, rotation (degrees), radius, sweep (degrees).
const ARCS := {
	Gear.GS_SWEEP: [.332, .10, Vector3(0,.52,.162), Vector3(-1.9,170,.5), 1.5, 210.],
	Gear.GS_SMASH: [.332, .08, Vector3(-.091,.506,.116), Vector3(37.9,179.7,84.9), 1.65, 138.],
	SLAM: [.365, .09, Vector3(-.118,.639,-.011), Vector3(17.2,-176.7,88), 1.84, 124.],
	SPIN: [.27, .23, Vector3(0,.539,0), Vector3(.3,185,-.3), 1.56, 350.],
}
const ARC_WIDTH := .99
const AFTERGLOW := .22
const CRACK_TIME := .55

var surface := ImmediateMesh.new()
var ink := StandardMaterial3D.new()
var center := Vector3.ZERO

## The slash profiles by clip, as SwordSlashPlayer takes them.
static func slashes() -> Dictionary:
	var out := {}
	for clip: String in ARCS:
		var arc: Array = ARCS[clip]
		var profile := SwordSlashProfile.new()
		profile.start_time = arc[0]
		profile.swing_time = arc[1]
		profile.afterglow_time = AFTERGLOW
		profile.offset = arc[2]
		profile.rotation_degrees = arc[3]
		profile.radius = arc[4]
		profile.width = ARC_WIDTH
		profile.sweep_degrees = arc[5]
		profile.material = INK
		out[clip] = [profile]
	return out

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

func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Color, outside: Color) -> void:
	_vertex(a,inside)
	_vertex(b,outside)
	_vertex(c,inside)
	_vertex(c,inside)
	_vertex(b,outside)
	_vertex(d,outside)

## The ground broken by the slam, hand the sword's frame.
func draw_attack(clip: String, t: float, hand: Transform3D) -> void:
	if surface.get_surface_count(): surface.clear_surfaces()
	var age := t-HIT
	if clip != SLAM or age < 0.:
		center = Vector3.ZERO
		return
	if age >= CRACK_TIME: return
	if center == Vector3.ZERO:
		center = hand.origin + hand.basis.y * 1.2
		center.y = .005
	surface.surface_begin(Mesh.PRIMITIVE_TRIANGLES,ink)
	_cracks(age)
	surface.surface_end()

func _cracks(age: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7283
	var fade := 1.-smoothstep(.28,CRACK_TIME,age)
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
