extends RefCounted
## The mini body's one-handed sword attacks (mini_combat.gd), with and without the shield: the keys, hit times and ink
## effects. Coordinates are local to the actor, with +Z forward and -X the sword's side.
## Keys as SwordCombat's SLASH_KEYS or, with "grip", its GS_*_KEYS held in one hand; "ease" as MiniCombat._eased, "turn"
## the feet's. A key without a blade is the stance.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const SLASH_ARC := preload("res://assets/fx/sword_slash/sword_slash.tres")
const DOUBLE := "sword/double_slash"
const THRUST := "sword/triple_thrust"
const BASH := "sword/shield_bash"
# The skill poses: no blow of their own, only what mini_cast_fx.gd shows at CASTS' time.
const CAST_ROAR := "sword/cast_roar"
const CAST_RAISE := "sword/cast_raise"
const CASTS := {CAST_ROAR: .33, CAST_RAISE: .36}
# A blow slows the clip only when it connects. The combos connect with their last one.
const FX := {
	Gear.SLASH: {"impact": .13, "hit_stop": false, "hit_slow": true},
	DOUBLE: {"impact": .305, "hit_stop": false, "hit_slow": true, "hit_hold": .14, "hit_tilt": 45., "hit_scale": 1.1},
	THRUST: {"impact": .385, "hit_stop": false, "hit_slow": true, "hit_hold": .16, "hit_scale": 1.15},
	# "stun": seconds what it strikes stands dazed (SwordCombat.stun_time).
	BASH: {"impact": .25, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_tilt": -20., "hit_scale": 1.45, "stun": 3.},
}
# From high on the right down to the left hip, the right foot stepping in.
const CUT := [
	{"t":0.},
	{"t":.04, "yaw":-38., "pitch":-5., "hip_yaw":-22., "hip":Vector3(.02,-.12,-.04), "back":Vector3(0,0,-.06),
		"arm":[Vector3(-.85,.45,-.25), Vector3(-.4,.8,-.45)], "blade":Vector3(-.6,.7,-.7),
		"off":[Vector3(.35,-.35,.9), Vector3(.1,.1,1)]},
	{"t":.07, "yaw":-50., "pitch":-3., "hip_yaw":-28., "hip":Vector3(.03,-.16,-.05), "back":Vector3(0,0,-.08),
		"arm":[Vector3(-.8,.55,-.35), Vector3(-.3,.85,-.6)], "blade":Vector3(-.45,.75,-.85),
		"off":[Vector3(.3,-.3,1), Vector3(.05,.15,1)]},
	{"t":.10, "yaw":-18., "pitch":5., "hip_yaw":-8., "hip":Vector3(-.02,-.2,.12), "step":Vector3(-.08,.06,.32), "back":Vector3(0,0,-.16),
		"arm":[Vector3(-.75,.25,.6), Vector3(-.4,.25,1)], "blade":Vector3(-.8,.4,.6),
		"off":[Vector3(.6,-.4,.4), Vector3(.3,-.2,.7)]},
	# The blade level through the front: from the key before to the next the short way round goes over the top.
	{"t":.115, "yaw":8., "pitch":9., "hip_yaw":2., "hip":Vector3(-.025,-.23,.18), "step":Vector3(-.09,.02,.42), "back":Vector3(0,0,-.19),
		"arm":[Vector3(-.45,.05,.9), Vector3(.1,.08,1)], "blade":Vector3(.08,.08,1),
		"off":[Vector3(.8,-.38,.05), Vector3(.45,-.35,.1)]},
	{"t":.13, "yaw":30., "pitch":12., "hip_yaw":12., "hip":Vector3(-.03,-.26,.24), "step":Vector3(-.1,0,.52), "back":Vector3(0,0,-.22),
		"arm":[Vector3(-.1,-.15,1), Vector3(.6,-.1,.8)], "blade":Vector3(.9,-.18,.5),
		"off":[Vector3(.9,-.35,-.3), Vector3(.5,-.4,-.6)]},
	{"t":.18, "yaw":55., "pitch":14., "hip_yaw":20., "hip":Vector3(-.03,-.28,.26), "step":Vector3(-.1,0,.55), "back":Vector3(0,0,-.22),
		"arm":[Vector3(.35,-.3,.85), Vector3(1,-.25,.05)], "blade":Vector3(.8,-.22,-.45),
		"off":[Vector3(.8,-.45,-.45), Vector3(.35,-.6,-.7)]},
]
const CUT_END := [
	{"t":.30, "ease":.5, "yaw":50., "pitch":12., "hip_yaw":18., "hip":Vector3(-.03,-.27,.25), "step":Vector3(-.1,0,.55), "back":Vector3(0,0,-.22),
		"arm":[Vector3(.25,-.45,.8), Vector3(.9,-.35,.12)], "blade":Vector3(.75,-.2,-.42),
		"off":[Vector3(.8,-.5,-.35), Vector3(.35,-.65,-.6)]},
	{"t":.42, "ease":-1.4, "yaw":18., "pitch":7., "hip_yaw":4., "hip":Vector3(-.02,-.2,.12), "step":Vector3(-.05,.06,.2), "back":Vector3(0,0,0), "stance":.12,
		"arm":[Vector3(-.25,-.6,.65), Vector3(.3,-.4,.8)], "blade":Vector3(.35,.08,1)},
	{"t":.60, "ease":.6},
]
# Out of the cut, straight back the way it came: the hips throw the blade round, the left foot stepping through.
const BACKHAND := [
	{"t":.235, "ease":.5, "yaw":66., "pitch":15., "hip_yaw":26., "roll":4., "hip":Vector3(-.04,-.33,.27), "step":Vector3(-.1,0,.55), "back":Vector3(0,0,-.22),
		"arm":[Vector3(.5,-.25,.8), Vector3(.95,-.08,-.12)], "blade":Vector3(.55,-.12,-.85),
		"off":[Vector3(.8,-.45,-.45), Vector3(.35,-.5,-.7)]},
	{"t":.27, "yaw":34., "pitch":12., "hip_yaw":2., "hip":Vector3(-.02,-.29,.32), "step":Vector3(-.1,0,.55), "back":Vector3(.04,.12,.16),
		"arm":[Vector3(.3,-.1,.95), Vector3(.8,0,.6)], "blade":Vector3(.98,-.02,.05),
		"off":[Vector3(.85,-.45,-.35), Vector3(.5,-.5,-.35)]},
	{"t":.29, "yaw":4., "pitch":10., "hip_yaw":-10., "hip":Vector3(0,-.28,.4), "step":Vector3(-.1,0,.55), "back":Vector3(.07,.05,.52),
		"arm":[Vector3(-.12,.0,1), Vector3(.3,.05,.95)], "blade":Vector3(.6,.08,.8),
		"off":[Vector3(.85,-.5,-.2), Vector3(.55,-.45,.05)]},
	{"t":.305, "yaw":-16., "pitch":9., "hip_yaw":-17., "hip":Vector3(.02,-.3,.46), "step":Vector3(-.1,0,.55), "back":Vector3(.09,0,.78),
		"arm":[Vector3(-.45,.05,.9), Vector3(-.25,.1,1)], "blade":Vector3(-.2,.16,1),
		"off":[Vector3(.8,-.5,.1), Vector3(.45,-.35,.55)]},
	{"t":.325, "yaw":-34., "pitch":8., "hip_yaw":-23., "hip":Vector3(.03,-.33,.49), "step":Vector3(-.1,0,.55), "back":Vector3(.1,0,.82),
		"arm":[Vector3(-.85,.1,.5), Vector3(-.8,.18,.55)], "blade":Vector3(-.9,.26,.3),
		"off":[Vector3(.7,-.5,.4), Vector3(.2,-.15,.9)]},
	{"t":.36, "yaw":-50., "pitch":7., "hip_yaw":-27., "roll":-4., "hip":Vector3(.04,-.36,.5), "step":Vector3(-.1,0,.55), "back":Vector3(.1,0,.82),
		"arm":[Vector3(-1,.12,-.05), Vector3(-.9,.25,-.3)], "blade":Vector3(-.75,.36,-.55),
		"off":[Vector3(.4,-.5,.75), Vector3(-.25,0,1)]},
	{"t":.47, "ease":.4, "yaw":-57., "pitch":7., "hip_yaw":-29., "roll":-5., "hip":Vector3(.04,-.38,.5), "step":Vector3(-.1,0,.55), "back":Vector3(.1,0,.82),
		"arm":[Vector3(-1,.08,-.16), Vector3(-.85,.25,-.45)], "blade":Vector3(-.6,.42,-.7),
		"off":[Vector3(.4,-.5,.75), Vector3(-.25,0,1)]},
	{"t":.61, "ease":-1.5, "yaw":-28., "pitch":7., "hip_yaw":-18., "hip":Vector3(.02,-.24,.2), "stance":.16, "step":Vector3(-.05,.05,.12), "back":Vector3(.03,0,.46),
		"arm":[Vector3(-.75,-.6,.05), Vector3(-.5,.05,.85)], "blade":Vector3(-.35,.5,.85),
		"off":[Vector3(.5,-.6,.5), Vector3(.05,-.1,1)]},
	{"t":.76, "ease":.6},
]
# Three stabs, the shoulders and hips behind each: at the chest, at the face, and a long low lunge.
const THRUST_KEYS := [
	{"t":0.},
	{"t":.09, "ease":.6, "yaw":-46., "pitch":5., "hip_yaw":-20., "look":.9, "hip":Vector3(.02,-.26,-.12), "stance":.2, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.2), "turn":{"R":40., "L":6.},
		"grip":Vector3(-.62,-.1,-.02), "blade":Vector3(.08,.02,1), "elbow":Vector3(-.7,.15,-1), "one_hand":true,
		"off":[Vector3(.35,-.3,.95), Vector3(0,.12,1)]},
	{"t":.13, "yaw":30., "pitch":10., "hip_yaw":12., "look":.9, "hip":Vector3(-.01,-.22,.14), "stance":.12, "step":Vector3(-.03,0,.26), "back":Vector3(0,0,-.06), "turn":{"R":10., "L":16.},
		"grip":Vector3(-.1,-.06,1.14), "blade":Vector3(.03,.0,1), "one_hand":true,
		"off":[Vector3(.8,-.5,-.35), Vector3(.45,-.35,-.6)]},
	{"t":.155, "ease":.5, "yaw":34., "pitch":11., "hip_yaw":13., "look":.9, "hip":Vector3(-.01,-.23,.16), "stance":.12, "step":Vector3(-.03,0,.28), "back":Vector3(0,0,-.06), "turn":{"R":10., "L":16.},
		"grip":Vector3(-.08,-.06,1.16), "blade":Vector3(.03,.0,1), "one_hand":true,
		"off":[Vector3(.8,-.5,-.4), Vector3(.45,-.35,-.65)]},
	{"t":.205, "ease":-1.4, "yaw":-32., "pitch":5., "hip_yaw":-8., "look":.9, "hip":Vector3(0,-.2,.08), "stance":.12, "step":Vector3(-.03,0,.3), "back":Vector3(0,0,-.08), "turn":{"R":12., "L":16.},
		"grip":Vector3(-.6,.12,.1), "blade":Vector3(.06,-.02,1), "elbow":Vector3(-.8,.3,-1), "one_hand":true,
		"off":[Vector3(.45,-.35,.8), Vector3(.1,.1,1)]},
	{"t":.245, "yaw":34., "pitch":7., "hip_yaw":14., "look":.9, "hip":Vector3(-.01,-.18,.22), "stance":.12, "step":Vector3(-.03,0,.34), "back":Vector3(0,0,-.1), "turn":{"R":10., "L":18.},
		"grip":Vector3(-.08,.26,1.1), "blade":Vector3(.02,.1,1), "one_hand":true,
		"off":[Vector3(.8,-.5,-.4), Vector3(.45,-.3,-.65)]},
	{"t":.27, "ease":.5, "yaw":38., "pitch":7., "hip_yaw":15., "look":.9, "hip":Vector3(-.01,-.19,.24), "stance":.12, "step":Vector3(-.03,0,.34), "back":Vector3(0,0,-.1), "turn":{"R":10., "L":18.},
		"grip":Vector3(-.06,.27,1.12), "blade":Vector3(.02,.1,1), "one_hand":true,
		"off":[Vector3(.8,-.5,-.45), Vector3(.45,-.3,-.7)]},
	{"t":.335, "ease":-1.4, "yaw":-52., "pitch":10., "hip_yaw":-20., "look":.9, "hip":Vector3(.03,-.36,.02), "stance":.12, "step":Vector3(-.03,.1,.32), "back":Vector3(0,0,-.2), "turn":{"R":10., "L":26.},
		"grip":Vector3(-.66,-.16,-.1), "blade":Vector3(.06,.03,1), "elbow":Vector3(-.8,.1,-1), "one_hand":true,
		"off":[Vector3(.3,-.25,1), Vector3(-.05,.1,1)]},
	{"t":.385, "yaw":44., "pitch":17., "hip_yaw":20., "look":.9, "hip":Vector3(-.03,-.42,.42), "stance":.1, "step":Vector3(-.06,0,.86), "back":Vector3(0,0,-.32), "turn":{"R":4., "L":36.},
		"grip":Vector3(0,-.1,1.16), "blade":Vector3(.01,.03,1), "one_hand":true,
		"off":[Vector3(.75,-.3,-.65), Vector3(.5,.0,-.85)]},
	{"t":.52, "ease":.35, "yaw":50., "pitch":19., "hip_yaw":22., "look":.9, "hip":Vector3(-.03,-.45,.46), "stance":.1, "step":Vector3(-.06,0,.86), "back":Vector3(0,0,-.32), "turn":{"R":4., "L":36.},
		"grip":Vector3(.02,-.1,1.18), "blade":Vector3(.01,.03,1), "one_hand":true,
		"off":[Vector3(.75,-.25,-.7), Vector3(.5,.05,-.9)]},
	{"t":.66, "ease":-1.5, "yaw":-6., "pitch":9., "hip_yaw":-4., "look":.9, "hip":Vector3(0,-.27,.14), "stance":.2, "step":Vector3(-.03,.07,.26), "back":Vector3(0,0,.02), "turn":{"R":26., "L":20.},
		"grip":Vector3(-.5,-.4,.5), "blade":Vector3(.06,.16,1), "elbow":Vector3(-1,-.2,-.6), "one_hand":true,
		"off":[Vector3(.65,-.6,.3), Vector3(.2,-.1,.95)]},
	{"t":.82, "ease":.6},
]
# The shield drawn in to the sword's side, the whole body wound up behind it, then swept open across the front: the left
# foot stamps in, the hips and shoulders unwind, both arms end flung wide. "shield": where its face looks; "shield_up":
# its top, tipped into the sweep.
const BASH_KEYS := [
	{"t":0.},
	{"t":.09, "ease":.6, "yaw":-40., "pitch":10., "hip_yaw":-18., "look":.95, "hip":Vector3(-.03,-.28,-.1), "stance":.26, "step":Vector3(0,0,-.26), "back":Vector3(0,.05,.16), "turn":{"R":46., "L":0.},
		"arm":[Vector3(-.85,-.6,-.35), Vector3(-.6,-.1,.3)], "blade":Vector3(-.5,.4,-.4),
		"off":[Vector3(-.05,-.5,.9), Vector3(-.9,.1,.5)], "shield":Vector3(-.15,.05,1), "shield_up":Vector3(-.3,1,0)},
	{"t":.17, "ease":.5, "yaw":-54., "pitch":14., "hip_yaw":-26., "roll":-4., "look":.95, "hip":Vector3(-.05,-.35,-.16), "stance":.26, "step":Vector3(0,0,-.26), "back":Vector3(0,.09,.12), "turn":{"R":46., "L":0.},
		"arm":[Vector3(-.8,-.55,-.55), Vector3(-.65,.0,-.2)], "blade":Vector3(-.45,.45,-.8),
		"off":[Vector3(-.5,-.48,.75), Vector3(-1,.06,.2)], "shield":Vector3(-.4,.05,1), "shield_up":Vector3(-.4,1,0)},
	{"t":.215, "yaw":-26., "pitch":9., "hip_yaw":-6., "look":.95, "hip":Vector3(-.01,-.28,.12), "stance":.2, "step":Vector3(0,0,-.26), "back":Vector3(0,.12,.42), "turn":{"R":44., "L":4.},
		"arm":[Vector3(-.85,-.5,-.4), Vector3(-.7,.0,-.1)], "blade":Vector3(-.6,.35,-.7),
		"off":[Vector3(.05,-.25,1), Vector3(-.45,.12,.9)], "shield":Vector3(.0,.04,1), "shield_up":Vector3(-.1,1,.1)},
	{"t":.25, "yaw":8., "pitch":8., "hip_yaw":10., "look":.95, "hip":Vector3(.02,-.29,.3), "stance":.2, "step":Vector3(0,0,-.28), "back":Vector3(0,0,.74), "turn":{"R":40., "L":10.},
		"arm":[Vector3(-.95,-.35,-.3), Vector3(-.85,.05,-.15)], "blade":Vector3(-.8,.3,-.5),
		"off":[Vector3(.3,-.05,1), Vector3(.35,.15,.95)], "shield":Vector3(.5,.04,.9), "shield_up":Vector3(.22,1,.1)},
	{"t":.285, "yaw":32., "pitch":5., "hip_yaw":18., "look":.95, "hip":Vector3(.03,-.31,.36), "stance":.2, "step":Vector3(0,0,-.28), "back":Vector3(0,0,.78), "turn":{"R":38., "L":14.},
		"arm":[Vector3(-1,-.22,-.15), Vector3(-.95,.1,-.1)], "blade":Vector3(-.9,.32,-.25),
		"off":[Vector3(.75,.05,.7), Vector3(.8,.2,.6)], "shield":Vector3(.95,.04,.4), "shield_up":Vector3(.38,1,0)},
	{"t":.34, "ease":.5, "yaw":44., "pitch":3., "hip_yaw":22., "roll":3., "look":.95, "hip":Vector3(.04,-.33,.38), "stance":.2, "step":Vector3(0,0,-.28), "back":Vector3(0,0,.78), "turn":{"R":38., "L":14.},
		"arm":[Vector3(-1,-.15,-.05), Vector3(-.95,.15,.05)], "blade":Vector3(-.9,.38,-.05),
		"off":[Vector3(.95,.08,.35), Vector3(.95,.24,.2)], "shield":Vector3(1,.02,-.1), "shield_up":Vector3(.42,1,0)},
	{"t":.48, "ease":.4, "yaw":48., "pitch":2., "hip_yaw":23., "roll":4., "look":.95, "hip":Vector3(.04,-.35,.38), "stance":.2, "step":Vector3(0,0,-.28), "back":Vector3(0,0,.78), "turn":{"R":38., "L":14.},
		"arm":[Vector3(-1,-.18,0), Vector3(-.95,.12,.1)], "blade":Vector3(-.88,.4,.05),
		"off":[Vector3(.97,.05,.25), Vector3(.97,.22,.1)], "shield":Vector3(1,.02,-.18), "shield_up":Vector3(.42,1,0)},
	{"t":.62, "ease":-1.5, "yaw":8., "pitch":6., "hip_yaw":0., "look":.9, "hip":Vector3(.01,-.22,.12), "stance":.27, "step":Vector3(0,0,-.25), "back":Vector3(0,.05,.42), "turn":{"R":44., "L":12.},
		"arm":[Vector3(-.75,-.7,.0), Vector3(-.5,-.1,.8)], "blade":Vector3(-.3,.4,.9),
		"off":[Vector3(.65,-.4,.65), Vector3(.35,.0,.9)], "shield":Vector3(.7,0,.8)},
	{"t":.76, "ease":.6},
]
# Curled up low behind sword and shield, then thrown wide open: the chest out, the chin up, both arms flung aside.
const ROAR_KEYS := [
	{"t":0.},
	{"t":.14, "ease":.6, "yaw":-10., "pitch":24., "hip_yaw":-6., "look":.9, "nod":10., "hip":Vector3(0,-.38,-.04), "stance":.30, "step":Vector3(0,0,-.12), "back":Vector3(0,0,.12), "turn":{"R":34., "L":22.},
		"arm":[Vector3(-.4,-.7,.6), Vector3(.45,.05,.9)], "blade":Vector3(.75,.42,.5),
		"off":[Vector3(.35,-.65,.7), Vector3(-.4,.1,.9)], "shield":Vector3(.15,0,1)},
	{"t":.27, "ease":.5, "yaw":-14., "pitch":31., "hip_yaw":-8., "look":.9, "nod":14., "hip":Vector3(0,-.47,-.06), "stance":.32, "step":Vector3(0,0,-.10), "back":Vector3(0,0,.10), "turn":{"R":34., "L":24.},
		"arm":[Vector3(-.3,-.72,.62), Vector3(.62,.05,.78)], "blade":Vector3(.85,.38,.35),
		"off":[Vector3(.25,-.65,.75), Vector3(-.6,.1,.8)], "shield":Vector3(.0,0,1)},
	{"t":.30, "yaw":4., "pitch":8., "hip_yaw":2., "look":.8, "nod":0., "hip":Vector3(0,-.28,0), "stance":.40, "step":Vector3(0,.04,.04), "back":Vector3(0,.04,-.02), "turn":{"R":32., "L":30.},
		"arm":[Vector3(-.75,-.5,.6), Vector3(-.35,-.1,.95)], "blade":Vector3(-.25,.55,.85),
		"off":[Vector3(.7,-.5,.6), Vector3(.35,.05,.95)], "shield":Vector3(.6,0,.8), "shield_up":Vector3(.12,1,0)},
	{"t":.335, "yaw":16., "pitch":-15., "hip_yaw":8., "look":.6, "nod":-14., "hip":Vector3(0,-.13,.06), "stance":.46, "step":Vector3(0,0,.12), "back":Vector3(0,0,-.12), "turn":{"R":30., "L":38.},
		"arm":[Vector3(-.92,-.34,.12), Vector3(-.96,-.12,.22)], "blade":Vector3(-.78,.62,-.05),
		"off":[Vector3(.92,-.28,.1), Vector3(.95,.04,.2)], "shield":Vector3(.92,.05,.12), "shield_up":Vector3(.34,1,0)},
	{"t":.40, "ease":.4, "yaw":19., "pitch":-19., "hip_yaw":9., "look":.6, "nod":-18., "hip":Vector3(0,-.11,.08), "stance":.46, "step":Vector3(0,0,.12), "back":Vector3(0,0,-.12), "turn":{"R":30., "L":38.},
		"arm":[Vector3(-.95,-.3,.02), Vector3(-.98,-.05,.12)], "blade":Vector3(-.80,.60,-.12),
		"off":[Vector3(.95,-.22,.02), Vector3(.97,.1,.1)], "shield":Vector3(.95,.05,.0), "shield_up":Vector3(.38,1,0)},
	{"t":.52, "ease":-1.5, "yaw":17., "pitch":-13., "hip_yaw":8., "look":.6, "nod":-15., "hip":Vector3(0,-.19,.05), "stance":.46, "step":Vector3(0,0,.12), "back":Vector3(0,0,-.12), "turn":{"R":30., "L":38.},
		"arm":[Vector3(-.88,-.48,.1), Vector3(-.95,-.2,.22)], "blade":Vector3(-.76,.64,-.02),
		"off":[Vector3(.88,-.42,.12), Vector3(.95,-.04,.22)], "shield":Vector3(.92,.05,.14), "shield_up":Vector3(.3,1,0)},
]
const ROAR_END := [
	{"t":1.18, "ease":-1.6, "yaw":-4., "pitch":3., "hip_yaw":-4., "look":.8, "nod":-2., "hip":Vector3(0,-.21,.01), "stance":.34, "step":Vector3(0,.04,-.12), "back":Vector3(0,0,.10), "turn":{"R":40., "L":20.},
		"arm":[Vector3(-.75,-.65,.1), Vector3(-.5,-.2,.8)], "blade":Vector3(-.35,.5,.8),
		"off":[Vector3(.7,-.55,.4), Vector3(.45,-.05,.85)], "shield":Vector3(.6,0,.85)},
	{"t":1.34, "ease":.6},
]
# Wound down to the left hip behind the shield, then the sword torn up through the front and held aloft.
const RAISE_KEYS := [
	{"t":0.},
	{"t":.14, "ease":.6, "yaw":24., "pitch":18., "hip_yaw":10., "look":.9, "nod":8., "hip":Vector3(.03,-.35,-.02), "stance":.30, "step":Vector3(0,0,-.12), "back":Vector3(0,0,.12), "turn":{"R":34., "L":22.},
		"arm":[Vector3(.05,-.72,.7), Vector3(.8,-.3,.5)], "blade":Vector3(.85,.12,-.35),
		"off":[Vector3(.75,-.6,.3), Vector3(.45,-.05,.85)], "shield":Vector3(.6,0,.8)},
	{"t":.28, "ease":.5, "yaw":34., "pitch":23., "hip_yaw":14., "look":.9, "nod":12., "hip":Vector3(.05,-.44,-.03), "stance":.32, "step":Vector3(0,0,-.10), "back":Vector3(0,0,.10), "turn":{"R":34., "L":24.},
		"arm":[Vector3(.2,-.72,.68), Vector3(.9,-.32,.25)], "blade":Vector3(.72,.1,-.65),
		"off":[Vector3(.8,-.58,.15), Vector3(.55,-.05,.8)], "shield":Vector3(.7,0,.7)},
	{"t":.315, "yaw":10., "pitch":10., "hip_yaw":4., "look":.9, "nod":2., "hip":Vector3(.01,-.28,.02), "stance":.38, "step":Vector3(0,.04,.0), "back":Vector3(0,0,.02), "turn":{"R":32., "L":28.},
		"arm":[Vector3(-.1,-.1,1), Vector3(.2,.25,.95)], "blade":Vector3(.45,.5,.75),
		"off":[Vector3(.7,-.6,.4), Vector3(.4,.0,.9)], "shield":Vector3(.45,0,.9)},
	{"t":.34, "yaw":-6., "pitch":-3., "hip_yaw":-3., "look":.7, "nod":-5., "hip":Vector3(-.01,-.15,.05), "stance":.44, "step":Vector3(0,0,.05), "back":Vector3(0,0,-.03), "turn":{"R":32., "L":32.},
		"arm":[Vector3(-.45,.5,.75), Vector3(-.2,.8,.6)], "blade":Vector3(.1,.95,.4),
		"off":[Vector3(.62,-.62,.48), Vector3(.32,.0,.95)], "shield":Vector3(.28,0,1)},
	{"t":.365, "yaw":-14., "pitch":-10., "hip_yaw":-6., "look":.45, "nod":-10., "hip":Vector3(-.02,-.08,.06), "stance":.46, "step":Vector3(0,0,.05), "back":Vector3(0,0,-.05), "turn":{"R":32., "L":34.},
		"arm":[Vector3(-.78,.6,.22), Vector3(-.62,.78,.12)], "blade":Vector3(.08,1,-.06),
		"off":[Vector3(.6,-.62,.45), Vector3(.3,.02,.95)], "shield":Vector3(.2,0,1)},
	{"t":.43, "ease":.4, "yaw":-16., "pitch":-12., "hip_yaw":-7., "look":.45, "nod":-12., "hip":Vector3(-.02,-.07,.06), "stance":.46, "step":Vector3(0,0,.05), "back":Vector3(0,0,-.05), "turn":{"R":32., "L":34.},
		"arm":[Vector3(-.78,.64,.12), Vector3(-.62,.8,.05)], "blade":Vector3(.14,1,-.1),
		"off":[Vector3(.6,-.6,.45), Vector3(.3,.05,.95)], "shield":Vector3(.2,0,1)},
	{"t":.55, "ease":-1.5, "yaw":-13., "pitch":-5., "hip_yaw":-6., "look":.45, "nod":-7., "hip":Vector3(-.01,-.18,.04), "stance":.46, "step":Vector3(0,0,.05), "back":Vector3(0,0,-.05), "turn":{"R":32., "L":34.},
		"arm":[Vector3(-.9,.36,.25), Vector3(-.76,.62,.22)], "blade":Vector3(.26,1,.02),
		"off":[Vector3(.6,-.66,.42), Vector3(.32,-.02,.95)], "shield":Vector3(.22,0,1)},
]
const RAISE_END := [
	{"t":1.16, "ease":-1.6, "yaw":-15., "pitch":3., "hip_yaw":-9., "look":.7, "nod":-1., "hip":Vector3(0,-.2,.01), "stance":.36, "step":Vector3(0,.04,-.14), "back":Vector3(0,0,.12), "turn":{"R":40., "L":20.},
		"arm":[Vector3(-.8,-.35,.35), Vector3(-.4,.1,.9)], "blade":Vector3(-.1,.75,.7),
		"off":[Vector3(.65,-.6,.45), Vector3(.4,-.03,.9)], "shield":Vector3(.35,0,1)},
	{"t":1.32, "ease":.6},
]
# SwordCombat's GUARD_KEYS on the crouch and the feet of the stance (Stances.STANDARD).
const GUARD_KEYS := [
	{"t":0.},
	{"t":.12, "ease":.5, "yaw":-22., "pitch":9., "hip_yaw":-12., "look":.9, "hip":Vector3(0,-.2,-.02), "stance":.3, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.24), "turn":{"R":46., "L":12.},
		"arm":[Vector3(-.55,-.75,-.25), Vector3(-.35,-.3,.9)], "blade":Vector3(-.35,.45,1),
		"off":[Vector3(.45,-.6,.65), Vector3(-.6,.2,.8)], "shield":Vector3(.15,.05,1)},
]
# The backhand's arc: the slash's own, run the other way. Start, seconds to the full swing.
const BACKHAND_ARC := [.265, .07]
# The stabs' streaks along the blade: start, center of the near end, rotation (degrees), length, half width.
const STREAKS := [
	[.10, Vector3(-.03,.63,.42), Vector3(0,1,0), 1.15, .09],
	[.215, Vector3(-.03,.75,.46), Vector3(-5,1,0), 1.15, .09],
	[.35, Vector3(-.01,.55,.50), Vector3(-1,0,0), 1.45, .14],
]
const STREAK_TIME := .05
# The bash's wake along the shield's upper and lower edge: start, seconds to the full swing, center, rotation (degrees),
# radius, width, sweep (degrees).
const BASH_ARCS := [
	[.195, .085, Vector3(0,.80,.1), Vector3(-4,212,-13), .86, .46, 165.],
	[.205, .085, Vector3(0,.54,.1), Vector3(3,212,9), .72, .34, 160.],
]


static func clips(shield: bool) -> Dictionary:
	var out := {Gear.SLASH: CUT + CUT_END, DOUBLE: CUT + BACKHAND, THRUST: THRUST_KEYS,
		CAST_ROAR: ROAR_KEYS + _held(ROAR_KEYS[-1], 1.0, 1.6) + ROAR_END,
		CAST_RAISE: RAISE_KEYS + _held(RAISE_KEYS[-1], .98, .7) + RAISE_END}
	if shield: out.merge({BASH: BASH_KEYS, Gear.GUARD: GUARD_KEYS})
	return out


## The pose of key held until end, quivering with the force let loose: degrees of the chest, dying away.
static func _held(key: Dictionary, end: float, degrees: float) -> Array:
	var out := []
	var steps := ceili((end - key.t) / .045)
	for index in range(1, steps + 1):
		var shaken := key.duplicate()
		shaken.erase("ease")
		var way := float(index) / steps
		var shake := degrees * (1. - way) * (1. if index % 2 else -1.)
		shaken.t = lerpf(key.t, end, way)
		shaken.pitch = key.pitch + shake
		shaken.yaw = key.yaw - shake * .5
		# The breath let out.
		shaken.hip = key.hip + Vector3(0, -.03 * way, 0)
		out.append(shaken)
	return out


## The effects by clip, as SwordSlashPlayer takes them: all in the slash's ink.
static func slashes() -> Dictionary:
	var back: SwordSlashProfile = SLASH_ARC.duplicate()
	back.start_time = BACKHAND_ARC[0]
	back.swing_time = BACKHAND_ARC[1]
	# From the far end of the arc, turned over so that it sweeps back.
	var turn := Basis.from_euler(SLASH_ARC.rotation_degrees * PI / 180.) * Basis(Vector3.UP, deg_to_rad(SLASH_ARC.sweep_degrees)) * Basis(Vector3.RIGHT, PI)
	back.rotation_degrees = turn.get_euler() * 180. / PI
	var stabs := []
	for streak: Array in STREAKS:
		var stab: SwordSlashProfile = SLASH_ARC.duplicate()
		stab.start_time = streak[0]
		stab.swing_time = STREAK_TIME
		stab.offset = streak[1]
		stab.rotation_degrees = streak[2]
		stab.mesh = _streak(streak[3], streak[4])
		stabs.append(stab)
	var sweeps := []
	for arc: Array in BASH_ARCS:
		var sweep: SwordSlashProfile = SLASH_ARC.duplicate()
		sweep.start_time = arc[0]
		sweep.swing_time = arc[1]
		sweep.offset = arc[2]
		sweep.rotation_degrees = arc[3]
		sweep.radius = arc[4]
		sweep.width = arc[5]
		sweep.sweep_degrees = arc[6]
		sweeps.append(sweep)
	return {Gear.SLASH: [SLASH_ARC], DOUBLE: [SLASH_ARC, back], THRUST: stabs, BASH: sweeps}


## A straight streak along +Z, seen from every side: the slash's band laid out flat, its white rim down the middle.
static func _streak(length: float, half_width: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN]:
		var corners := [Vector3.ZERO, side * half_width, Vector3.BACK * length, side * half_width + Vector3.BACK * length]
		var spots := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]
		for index: int in [0, 1, 2, 1, 3, 2]:
			vertices.append(corners[index])
			uvs.append(spots[index])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
