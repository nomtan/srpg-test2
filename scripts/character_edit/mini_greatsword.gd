extends RefCounted
## The mini body's greatsword attacks and guard (mini_combat.gd): their keys, hit times and ink effects. Coordinates are
## local to the actor, with +Z forward.
## Keys as SwordCombat's GS_*_KEYS, with "ease" (MiniCombat._eased) and the spin's "revolution", the whole body's turn; "turn" as the
## weapon stances'.
## Every blow: a dip off the shoulder, a wind-up that keeps creeping, the hips ahead of the blade, a braking
## follow-through, and the blade swung up and back onto the shoulder.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const THRUST := "greatsword/triple_thrust"
const SPIN := "greatsword/spin"
# The skill poses: no blow of their own, only mini_cast_fx.gd at CASTS' time. The first two are the one-handed sword's.
const ROAR := "greatsword/cast_roar"
const RAISE := "greatsword/cast_raise"
const PLANT := "greatsword/cast_plant"
const CASTS := {ROAR: .33, RAISE: .36, PLANT: 1.13}
# The stance a clip ends in and leaves the body in until it moves on (MiniCombat.settled).
const SETTLES := {PLANT: "greatsword_planted"}
# A blow slows the clip only when it connects. The stabs connect with their last one.
const FX := {
	Gear.GS_SWEEP: {"impact": .375, "hit_stop": false, "hit_slow": true, "hit_hold": .2, "hit_scale": 1.3},
	Gear.GS_SMASH: {"impact": .39, "hit_stop": false, "hit_slow": true, "hit_hold": .22, "hit_scale": 1.35},
	THRUST: {"impact": .40, "hit_stop": false, "hit_slow": true, "hit_hold": .22, "hit_scale": 1.35},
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
# Three stabs with both hands, the blade levelled over the head first: at the chest, at the face, and a long low lunge.
const THRUST_KEYS := [
	{"t":0., "ready":true},
	{"t":.065, "ease":1.4, "hip":Vector3(.01,-.28,-.04), "yaw":-20., "hip_yaw":-14., "pitch":7., "stance":.3, "look":.9, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.24), "turn":{"R":44., "L":8.},
		"grip":Vector3(-.62,.02,.44), "blade":Vector3(-.12,.95,.2), "edge":Vector3(0,-.2,.95), "one_hand":true},
	{"t":.13, "ease":.6, "hip":Vector3(.03,-.34,-.14), "yaw":-52., "hip_yaw":-20., "pitch":9., "stance":.24, "look":.9, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.22), "turn":{"R":42., "L":6.},
		"grip":Vector3(-.76,-.22,.12), "blade":Vector3(.1,.03,1), "edge":Vector3(0,-1,0)},
	{"t":.17, "hip":Vector3(-.01,-.28,.24), "yaw":6., "hip_yaw":8., "pitch":12., "stance":.14, "look":.9, "step":Vector3(-.03,0,.3), "back":Vector3(0,0,-.08), "turn":{"R":10., "L":18.},
		"grip":Vector3(-.06,-.16,1.02), "blade":Vector3(.02,.01,1), "edge":Vector3(0,-1,0)},
	{"t":.195, "ease":.5, "hip":Vector3(-.01,-.29,.27), "yaw":7., "hip_yaw":9., "pitch":13., "stance":.14, "look":.9, "step":Vector3(-.03,0,.32), "back":Vector3(0,0,-.08), "turn":{"R":10., "L":18.},
		"grip":Vector3(-.05,-.16,1.03), "blade":Vector3(.02,.01,1), "edge":Vector3(0,-1,0)},
	{"t":.24, "ease":-1.4, "hip":Vector3(.02,-.25,.04), "yaw":-50., "hip_yaw":-14., "pitch":6., "stance":.14, "look":.9, "step":Vector3(-.03,0,.34), "back":Vector3(0,0,-.1), "turn":{"R":12., "L":18.},
		"grip":Vector3(-.74,-.04,.14), "blade":Vector3(.08,.05,1), "edge":Vector3(0,-1,0)},
	{"t":.28, "hip":Vector3(-.01,-.22,.34), "yaw":6., "hip_yaw":10., "pitch":8., "stance":.14, "look":.9, "step":Vector3(-.03,0,.38), "back":Vector3(0,0,-.12), "turn":{"R":10., "L":20.},
		"grip":Vector3(-.05,.14,1.02), "blade":Vector3(.02,.12,1), "edge":Vector3(0,-1,.12)},
	{"t":.305, "ease":.5, "hip":Vector3(-.01,-.23,.37), "yaw":7., "hip_yaw":11., "pitch":8., "stance":.14, "look":.9, "step":Vector3(-.03,0,.38), "back":Vector3(0,0,-.12), "turn":{"R":10., "L":20.},
		"grip":Vector3(-.04,.15,1.03), "blade":Vector3(.02,.12,1), "edge":Vector3(0,-1,.12)},
	{"t":.36, "ease":-1.4, "hip":Vector3(.03,-.42,.04), "yaw":-56., "hip_yaw":-20., "pitch":12., "stance":.12, "look":.9, "step":Vector3(-.03,.12,.36), "back":Vector3(0,0,-.22), "turn":{"R":10., "L":28.},
		"grip":Vector3(-.78,-.22,.08), "blade":Vector3(.08,.03,1), "edge":Vector3(0,-1,0)},
	{"t":.40, "hip":Vector3(-.03,-.44,.62), "yaw":2., "hip_yaw":14., "pitch":19., "stance":.12, "look":.9, "step":Vector3(-.06,0,1.06), "back":Vector3(0,0,-.3), "turn":{"R":4., "L":38.},
		"grip":Vector3(0,-.12,1.02), "blade":Vector3(.01,.03,1), "edge":Vector3(0,-1,0)},
	{"t":.53, "ease":.35, "hip":Vector3(-.03,-.48,.68), "yaw":3., "hip_yaw":16., "pitch":21., "stance":.12, "look":.9, "nod":-6., "step":Vector3(-.06,0,1.06), "back":Vector3(0,0,-.3), "turn":{"R":4., "L":38.},
		"grip":Vector3(.01,-.12,1.03), "blade":Vector3(.01,.03,1), "edge":Vector3(0,-1,0)},
	{"t":.70, "ease":-1.5, "hip":Vector3(0,-.28,.16), "yaw":-8., "hip_yaw":-4., "pitch":8., "stance":.22, "look":.9, "step":Vector3(-.03,.1,.28), "back":Vector3(0,0,0), "turn":{"R":26., "L":20.},
		"grip":Vector3(-.4,-.1,.6), "blade":Vector3(-.1,.88,.45), "edge":Vector3(0,-.45,.88), "one_hand":true},
	{"t":.86, "ease":.6, "ready":true},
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
# Twirled overhead in one hand, aslant so that it clears the head and the ground; WHIRL_TIME is that of WHIRL_TURNS turns.
const WHIRL_AXIS := Vector3(-.68, .733, 0)
const WHIRL_TURNS := 3.
const WHIRL_TIME := .50
const WHIRL_GRIP := Vector3(-.90, .80, .18)
# The fist in the actor's space, for the rings.
const WHIRL_CENTER := Vector3(-.245, .90, .035)
const WHIRL_EDGE := Vector3(-.733, -.68, 0)
const OFF_LOW := [Vector3(.75,-.6,.3), Vector3(.45,-.05,.9)]
const OFF_OUT := [Vector3(.95,-.2,.0), Vector3(.9,.2,.3)]
# Torn off the shoulder and twirled overhead, tossed point down at the top of a leap and driven into the ground with the
# landing; then the body straightens up beside it. "whirl": the twirl starts here. "plants": the hand where the planted
# stance has it, "rise" arm lengths above (MiniCombat._planted_pose). "palm": the forearm's roll in the reverse grip.
const PLANT_KEYS := [
	{"t":0., "ready":true},
	{"t":.12, "ease":-1.6, "hip":Vector3(.02,-.34,-.05), "yaw":-24., "hip_yaw":-12., "pitch":14., "stance":.32, "look":.9, "step":Vector3(0,0,-.2), "back":Vector3(0,0,.22), "turn":{"R":44., "L":12.},
		"grip":Vector3(-.74,-.05,.26), "blade":Vector3(-.05,.4,-.9), "one_hand":true, "off":OFF_LOW},
	{"t":.22, "ease":.5, "hip":Vector3(.05,-.45,-.08), "yaw":-40., "hip_yaw":-18., "pitch":18., "stance":.32, "look":.9, "step":Vector3(0,0,-.2), "back":Vector3(0,0,.22), "turn":{"R":44., "L":14.},
		"grip":Vector3(-.82,-.2,.0), "blade":Vector3(-.3,.2,-.93), "one_hand":true, "off":OFF_LOW},
	{"t":.30, "hip":Vector3(0,-.10,.02), "yaw":-6., "hip_yaw":-4., "pitch":-6., "stance":.34, "look":.6, "nod":-6., "step":Vector3(0,0,-.1), "back":Vector3(0,0,.1), "turn":{"R":36., "L":24.},
		"grip":WHIRL_GRIP, "blade":Vector3(0,0,-1), "edge":WHIRL_EDGE, "one_hand":true, "off":OFF_OUT, "whirl":true},
	{"t":.56, "ease":-1.4, "hip":Vector3(0,-.05,.03), "yaw":6., "hip_yaw":4., "pitch":-9., "stance":.34, "look":.6, "nod":-8., "step":Vector3(0,0,-.1), "back":Vector3(0,0,.1), "turn":{"R":36., "L":24.},
		"grip":WHIRL_GRIP, "blade":Vector3(0,0,-1), "edge":WHIRL_EDGE, "one_hand":true, "off":OFF_OUT},
	{"t":.80, "ease":-1.6, "hip":Vector3(0,-.42,-.02), "yaw":-8., "pitch":8., "stance":.34, "look":.8, "step":Vector3(0,0,-.1), "back":Vector3(0,0,.1), "turn":{"R":36., "L":24.},
		"grip":WHIRL_GRIP, "blade":Vector3(0,0,-1), "edge":WHIRL_EDGE, "one_hand":true, "off":OFF_LOW},
	{"t":.88, "ease":.8, "hip":Vector3(0,.75,.02), "yaw":-14., "pitch":-10., "stance":.16, "look":.8, "step":Vector3(0,.70,.08), "back":Vector3(0,.62,-.12), "turn":{"R":20., "L":20.},
		"grip":Vector3(-.6,.88,.2), "blade":Vector3(-.1,1,-.1), "edge":Vector3(0,.1,1), "one_hand":true, "off":OFF_OUT},
	{"t":.97, "ease":.6, "hip":Vector3(0,1.45,.02), "yaw":-16., "pitch":-12., "stance":.12, "look":.9, "step":Vector3(0,1.85,.16), "back":Vector3(0,1.55,-.24), "turn":{"R":14., "L":16.},
		"grip":Vector3(-.62,.82,.34), "blade":Vector3(-.05,.1,1), "edge":Vector3(0,-1,.1), "one_hand":true, "off":OFF_OUT},
	{"t":1.04, "ease":1.2, "hip":Vector3(0,1.40,.02), "yaw":-10., "pitch":4., "stance":.14, "look":.9, "step":Vector3(0,1.80,.16), "back":Vector3(0,1.50,-.22), "turn":{"R":14., "L":18.},
		"grip":Vector3(-.66,.86,.40), "blade":Vector3(0,-1,.05), "edge":Vector3(0,-.05,-1), "palm":-70., "one_hand":true, "off":OFF_OUT},
	{"t":1.13, "ease":1.7, "plants":true, "rise":.10, "hip":Vector3(.0,-.42,.03), "yaw":-6., "pitch":18., "stance":.34, "look":.9, "nod":8., "step":Vector3(0,0,.12), "back":Vector3(0,0,-.16), "turn":{"R":30., "L":34.}, "one_hand":true, "off":OFF_OUT},
	{"t":1.20, "ease":.4, "plants":true, "hip":Vector3(.0,-.50,.03), "yaw":-8., "pitch":21., "stance":.34, "look":.9, "nod":10., "step":Vector3(0,0,.12), "back":Vector3(0,0,-.16), "turn":{"R":30., "L":34.}, "one_hand":true, "off":OFF_OUT},
	{"t":1.44, "ease":-1.4, "plants":true, "hip":Vector3(.0,-.46,.03), "yaw":-8., "pitch":19., "stance":.34, "look":.9, "nod":8., "step":Vector3(0,0,.12), "back":Vector3(0,0,-.16), "turn":{"R":30., "L":34.}, "one_hand":true, "off":OFF_LOW},
	{"t":1.70, "ease":-1.5, "plants":true, "hip":Vector3(.02,-.14,.02), "yaw":-2., "pitch":5., "stance":.2, "look":.9, "step":Vector3(0,.10,.05), "back":Vector3(0,0,-.10), "turn":{"R":22., "L":24.}, "one_hand":true, "off":OFF_LOW},
	{"t":1.92, "ease":.6, "plants":true, "one_hand":true},
]
const CLIPS := {Gear.GS_SWEEP: SWEEP_KEYS, Gear.GS_SMASH: SMASH_KEYS, THRUST: THRUST_KEYS, SPIN: SPIN_KEYS, Gear.GS_GUARD: GUARD_KEYS}
# The ink arcs along the tip's way: start, seconds to the full swing, center, rotation (degrees), radius, sweep (degrees).
const ARCS := {
	Gear.GS_SWEEP: [.332, .10, Vector3(0,.52,.162), Vector3(-1.9,170,.5), 1.5, 210.],
	Gear.GS_SMASH: [.332, .08, Vector3(-.091,.506,.116), Vector3(37.9,179.7,84.9), 1.65, 138.],
	SPIN: [.27, .23, Vector3(0,.539,0), Vector3(.3,185,-.3), 1.56, 350.],
}
const ARC_WIDTH := .99
const AFTERGLOW := .22
# The stabs' streaks along the blade: start, center of the near end, rotation (degrees), length, half width.
const STREAKS := [
	[.14, Vector3(0,.62,.55), Vector3(0,1,0), 1.45, .13],
	[.25, Vector3(0,.75,.60), Vector3(-6.8,1,0), 1.45, .13],
	[.365, Vector3(0,.55,.70), Vector3(-1.7,0,0), 1.8, .2],
]
const STREAK_TIME := .05


## Every clip's keys.
static func clips() -> Dictionary:
	var out := CLIPS.duplicate()
	var sword: Dictionary = Sword.clips(false)
	for pair: Array in [[ROAR, Sword.CAST_ROAR], [RAISE, Sword.CAST_RAISE]]:
		# The first and the last key are the stance.
		out[pair[0]] = sword[pair[1]].map(func(key: Dictionary) -> Dictionary:
			return key.merged({"one_hand": true} if key.has("arm") else {"ready": true}))
	out[PLANT] = PLANT_KEYS
	return out


static func _whirl_start() -> float:
	for key: Dictionary in PLANT_KEYS:
		if key.get("whirl", false): return key.t
	return 0.


## How far the twirl has turned the blade at time, radians.
static func whirl(clip: String, time: float) -> float:
	var way := (time - _whirl_start()) / WHIRL_TIME
	return fposmod(-TAU * WHIRL_TURNS * ease(way, .85), TAU) if clip == PLANT and way > 0. and way < 1. else 0.


## The slash profiles by clip, as SwordSlashPlayer takes them.
static func slashes() -> Dictionary:
	var out := {}
	for clip: String in ARCS:
		var arc: Array = ARCS[clip]
		var profile := _ink(arc[0], arc[1])
		profile.offset = arc[2]
		profile.rotation_degrees = arc[3]
		profile.radius = arc[4]
		profile.width = ARC_WIDTH
		profile.sweep_degrees = arc[5]
		out[clip] = [profile]
	out[THRUST] = STREAKS.map(func(streak: Array) -> SwordSlashProfile:
		var stab := _ink(streak[0], STREAK_TIME)
		stab.offset = streak[1]
		stab.rotation_degrees = streak[2]
		stab.mesh = Sword._streak(streak[3], streak[4])
		return stab)
	var plant: Array = range(int(WHIRL_TURNS)).map(func(turn: int) -> SwordSlashProfile:
		var ring := _ink(_whirl_start() + WHIRL_TIME / WHIRL_TURNS * turn, .13)
		var x := Vector3.FORWARD
		var y := WHIRL_AXIS.normalized()
		ring.offset = WHIRL_CENTER
		ring.rotation_degrees = Basis(x, y, x.cross(y)).get_euler() * 180. / PI
		ring.radius = 1.24
		ring.width = .26
		ring.sweep_degrees = 340.
		ring.afterglow_time = .10
		return ring)
	var stab := _ink(1.07, STREAK_TIME)
	stab.offset = Vector3(-.26, 1.55, .13)
	stab.rotation_degrees = Vector3(90, 0, 0)
	stab.mesh = Sword._streak(1.45, .16)
	out[PLANT] = plant + [stab]
	return out


static func _ink(start: float, swing: float) -> SwordSlashProfile:
	var profile := SwordSlashProfile.new()
	profile.start_time = start
	profile.swing_time = swing
	profile.afterglow_time = AFTERGLOW
	profile.material = INK
	return profile
