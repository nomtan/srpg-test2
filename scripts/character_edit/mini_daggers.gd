extends RefCounted
## The mini body's dual dagger attacks and guard (mini_combat.gd): the keys, hit times and ink effects. Coordinates are
## local to the actor, with +Z forward and -X the right hand's side.
## Keys as mini_sword.gd's with a hand of its own on each side: "grip", "blade", "elbow" and "edge" the right one's, the
## same with "_l" the left one's; "revolution" as mini_greatsword.gd's. A key without a blade is the stance.
const Gear := preload("res://scripts/world_jrpg/sword_combat.gd")
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const INK := preload("res://assets/fx/sword_slash/sword_slash_ink.tres")
const THRUST := "dagger/quad_thrust"
const SPIN := "dagger/spin"
# Held right below the guard; the game's bodies hold them by the pommel (Gear.DG_GRIP).
const GRIP := Vector3(0, .76, 0)
# A blow slows the clip only when it connects. The stabs connect with their last one.
const FX := {
	THRUST: {"impact": .365, "hit_stop": false, "hit_slow": true, "hit_hold": .14, "hit_scale": 1.05},
	SPIN: {"impact": .32, "hit_stop": false, "hit_slow": true, "hit_hold": .12, "hit_scale": 1.1},
}
# Left, left, right, right: each arm draws back while the other one stabs, and the last stab is a long low lunge.
const THRUST_KEYS := [
	{"t":0.},
	{"t":.08, "ease":.6, "yaw":38., "pitch":8., "hip_yaw":10., "look":.9, "hip":Vector3(0,-.3,-.1), "stance":.24, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":40., "L":8.},
		"grip":Vector3(-.2,-.2,.66), "blade":Vector3(.25,.3,1), "elbow":Vector3(-1,-.6,0),
		"grip_l":Vector3(.66,-.02,-.02), "blade_l":Vector3(-.08,.02,1), "elbow_l":Vector3(.7,.2,-1)},
	{"t":.115, "yaw":-30., "pitch":11., "hip_yaw":-14., "look":.9, "hip":Vector3(.01,-.27,.12), "stance":.2, "step":Vector3(0,0,-.24), "back":Vector3(.03,0,.44), "turn":{"R":44., "L":4.},
		"grip":Vector3(-.62,-.04,.02), "blade":Vector3(.08,.04,1), "elbow":Vector3(-.7,.2,-1),
		"grip_l":Vector3(.1,-.02,1.14), "blade_l":Vector3(-.03,.02,1)},
	{"t":.135, "ease":.5, "yaw":-34., "pitch":12., "hip_yaw":-15., "look":.9, "hip":Vector3(.01,-.28,.14), "stance":.2, "step":Vector3(0,0,-.24), "back":Vector3(.03,0,.46), "turn":{"R":44., "L":4.},
		"grip":Vector3(-.64,-.04,-.02), "blade":Vector3(.08,.04,1), "elbow":Vector3(-.7,.2,-1),
		"grip_l":Vector3(.08,-.02,1.16), "blade_l":Vector3(-.03,.02,1)},
	{"t":.17, "ease":-1.4, "yaw":24., "pitch":8., "hip_yaw":4., "look":.9, "hip":Vector3(0,-.25,.1), "stance":.2, "step":Vector3(0,0,-.24), "back":Vector3(.03,0,.46), "turn":{"R":44., "L":4.},
		"grip":Vector3(-.5,-.04,.3), "blade":Vector3(.08,.1,1), "elbow":Vector3(-.8,.1,-1),
		"grip_l":Vector3(.6,.14,.14), "blade_l":Vector3(-.06,.02,1), "elbow_l":Vector3(.8,.3,-1)},
	{"t":.20, "yaw":-34., "pitch":9., "hip_yaw":-16., "look":.9, "hip":Vector3(.01,-.24,.2), "stance":.2, "step":Vector3(0,0,-.2), "back":Vector3(.03,0,.5), "turn":{"R":44., "L":4.},
		"grip":Vector3(-.64,-.02,-.04), "blade":Vector3(.08,.03,1), "elbow":Vector3(-.7,.2,-1),
		"grip_l":Vector3(.08,.24,1.1), "blade_l":Vector3(-.02,.1,1)},
	{"t":.22, "ease":.5, "yaw":-42., "pitch":10., "hip_yaw":-20., "look":.9, "hip":Vector3(.02,-.26,.22), "stance":.18, "step":Vector3(-.02,.08,0), "back":Vector3(.03,0,.5), "turn":{"R":30., "L":10.},
		"grip":Vector3(-.66,-.06,-.1), "blade":Vector3(.08,.03,1), "elbow":Vector3(-.7,.2,-1),
		"grip_l":Vector3(.06,.24,1.12), "blade_l":Vector3(-.02,.1,1)},
	{"t":.255, "yaw":32., "pitch":11., "hip_yaw":12., "look":.9, "hip":Vector3(-.01,-.27,.32), "stance":.14, "step":Vector3(-.03,.05,.34), "back":Vector3(.03,0,.3), "turn":{"R":10., "L":24.},
		"grip":Vector3(-.1,-.02,1.14), "blade":Vector3(.03,.02,1),
		"grip_l":Vector3(.62,-.04,.04), "blade_l":Vector3(-.1,.1,1), "elbow_l":Vector3(.7,.1,-1)},
	{"t":.275, "ease":.5, "yaw":36., "pitch":12., "hip_yaw":13., "look":.9, "hip":Vector3(-.01,-.28,.34), "stance":.14, "step":Vector3(-.03,0,.46), "back":Vector3(.03,0,.2), "turn":{"R":10., "L":26.},
		"grip":Vector3(-.08,-.02,1.16), "blade":Vector3(.03,.02,1),
		"grip_l":Vector3(.64,-.06,0), "blade_l":Vector3(-.1,.1,1), "elbow_l":Vector3(.7,.1,-1)},
	{"t":.32, "ease":-1.4, "yaw":-44., "pitch":11., "hip_yaw":-16., "look":.9, "hip":Vector3(.02,-.36,.3), "stance":.14, "step":Vector3(-.03,.1,.52), "back":Vector3(.03,0,.04), "turn":{"R":8., "L":32.},
		"grip":Vector3(-.66,-.06,-.08), "blade":Vector3(.06,.03,1), "elbow":Vector3(-.8,.1,-1),
		"grip_l":Vector3(.34,-.1,.8), "blade_l":Vector3(-.1,.2,1), "elbow_l":Vector3(1,-.6,0)},
	{"t":.365, "yaw":44., "pitch":18., "hip_yaw":20., "look":.9, "hip":Vector3(-.03,-.43,.6), "stance":.12, "step":Vector3(-.06,0,1.02), "back":Vector3(.03,0,-.14), "turn":{"R":4., "L":38.},
		"grip":Vector3(0,-.06,1.16), "blade":Vector3(.01,.03,1),
		"grip_l":Vector3(1.14,.04,-.5), "blade_l":Vector3(.6,.25,-1), "elbow_l":Vector3(.3,-1,-.2)},
	{"t":.50, "ease":.35, "yaw":50., "pitch":20., "hip_yaw":22., "look":.9, "hip":Vector3(-.03,-.47,.64), "stance":.12, "step":Vector3(-.06,0,1.02), "back":Vector3(.03,0,-.14), "turn":{"R":4., "L":38.},
		"grip":Vector3(.02,-.06,1.18), "blade":Vector3(.01,.03,1),
		"grip_l":Vector3(1.12,.12,-.6), "blade_l":Vector3(.5,.35,-1), "elbow_l":Vector3(.3,-1,-.2)},
	{"t":.65, "ease":-1.5, "yaw":4., "pitch":9., "hip_yaw":-4., "look":.9, "hip":Vector3(0,-.3,.2), "stance":.24, "step":Vector3(-.03,.1,.24), "back":Vector3(.02,0,.08), "turn":{"R":28., "L":22.},
		"grip":Vector3(-.5,-.2,.5), "blade":Vector3(.1,.2,1), "elbow":Vector3(-1,-.2,-.5),
		"grip_l":Vector3(.6,-.2,.44), "blade_l":Vector3(-.1,.3,1), "elbow_l":Vector3(1,-.4,-.4)},
	{"t":.80, "ease":.6},
]
# Wound up to the right, then twice round in one low leap with both arms flung wide, braked in a deep crouch.
const SPIN_KEYS := [
	{"t":0., "revolution":0.},
	# The hand half turned over: from the stance to the wind-up the short way round goes past the feet.
	{"t":.045, "ease":1.6, "revolution":-6., "yaw":-26., "pitch":10., "hip_yaw":-14., "look":.9, "hip":Vector3(.01,-.31,-.01), "stance":.32, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-.9,-.02,.24), "blade":Vector3(-.8,.2,.6), "edge":Vector3(0,-1,0), "elbow":Vector3(-1,.1,-.5),
		"grip_l":Vector3(.14,-.22,.76), "blade_l":Vector3(-.8,.4,.7), "elbow_l":Vector3(1,-.6,.2)},
	{"t":.09, "ease":.7, "revolution":-16., "yaw":-34., "pitch":12., "hip_yaw":-14., "look":.9, "hip":Vector3(.02,-.38,-.02), "stance":.3, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-.8,-.3,-.1), "blade":Vector3(-.5,.1,-.85), "elbow":Vector3(-1,.2,-.4),
		"grip_l":Vector3(-.1,-.14,.7), "blade_l":Vector3(-1,.25,.25), "elbow_l":Vector3(1,-.4,.4)},
	{"t":.17, "ease":.5, "revolution":-34., "yaw":-48., "pitch":16., "hip_yaw":-20., "roll":-4., "look":.9, "hip":Vector3(.03,-.46,-.04), "stance":.3, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-.84,-.3,-.24), "blade":Vector3(-.3,.1,-.95), "elbow":Vector3(-1,.2,-.4),
		"grip_l":Vector3(-.22,-.16,.68), "blade_l":Vector3(-1,.2,.05), "elbow_l":Vector3(1,-.4,.4)},
	{"t":.215, "revolution":36., "yaw":-10., "pitch":8., "roll":-5., "hip":Vector3(0,-.1,0), "stance":.14, "step":Vector3(0,.04,-.12), "back":Vector3(0,.02,.12),
		"grip":Vector3(-1.2,-.06,.2), "blade":Vector3(-1,.02,.1), "edge":Vector3(0,0,1), "elbow":Vector3(-.2,-.6,-1),
		"grip_l":Vector3(1.0,-.06,.6), "blade_l":Vector3(.9,.02,.5), "edge_l":Vector3(-.5,0,.9), "elbow_l":Vector3(.2,-.6,-1)},
	{"t":.26, "revolution":128., "pitch":4., "roll":-7., "hip":Vector3(0,.12,0), "stance":.06, "step":Vector3(.03,.34,-.12), "back":Vector3(-.03,.2,.06),
		"grip":Vector3(-1.38,.0,.06), "blade":Vector3(-1,.02,-.04), "edge":Vector3(0,0,1), "elbow":Vector3(-.2,-.6,-1),
		"grip_l":Vector3(1.38,.0,.06), "blade_l":Vector3(1,.02,-.04), "edge_l":Vector3(0,0,1), "elbow_l":Vector3(.2,-.6,-1)},
	{"t":.37, "revolution":358., "pitch":4., "roll":-7., "hip":Vector3(0,.2,0), "stance":.04, "step":Vector3(.04,.46,-.14), "back":Vector3(-.03,.3,.05),
		"grip":Vector3(-1.38,.0,.06), "blade":Vector3(-1,.02,-.04), "edge":Vector3(0,0,1), "elbow":Vector3(-.2,-.6,-1),
		"grip_l":Vector3(1.38,.0,.06), "blade_l":Vector3(1,.02,-.04), "edge_l":Vector3(0,0,1), "elbow_l":Vector3(.2,-.6,-1)},
	{"t":.49, "revolution":608., "pitch":6., "roll":-5., "hip":Vector3(0,.0,0), "stance":.1, "step":Vector3(.02,.14,-.14), "back":Vector3(-.02,.08,.12),
		"grip":Vector3(-1.38,.0,.06), "blade":Vector3(-1,.02,-.04), "edge":Vector3(0,0,1), "elbow":Vector3(-.2,-.6,-1),
		"grip_l":Vector3(1.38,.0,.06), "blade_l":Vector3(1,.02,-.04), "edge_l":Vector3(0,0,1), "elbow_l":Vector3(.2,-.6,-1)},
	{"t":.545, "revolution":706., "yaw":4., "pitch":14., "hip_yaw":2., "look":.9, "hip":Vector3(0,-.38,.04), "stance":.32, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":40., "L":14.},
		"grip":Vector3(-1.3,.02,.24), "blade":Vector3(-1,.06,.1), "edge":Vector3(0,0,1), "elbow":Vector3(-.2,-.6,-1),
		"grip_l":Vector3(1.3,.04,-.1), "blade_l":Vector3(1,.1,-.3), "edge_l":Vector3(0,0,1), "elbow_l":Vector3(.2,-.6,-1)},
	{"t":.66, "ease":.4, "revolution":722., "yaw":16., "pitch":20., "hip_yaw":6., "look":.9, "nod":-6., "hip":Vector3(0,-.54,.06), "stance":.36, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-1.16,.0,.5), "blade":Vector3(-.8,.12,.5), "edge":Vector3(.5,0,.8), "elbow":Vector3(-.4,-.8,-.6),
		"grip_l":Vector3(1.22,.16,-.34), "blade_l":Vector3(.75,.3,-.8), "edge_l":Vector3(.8,0,.75), "elbow_l":Vector3(.2,-.8,-.4)},
	{"t":.80, "ease":-1.6, "revolution":720., "yaw":10., "pitch":13., "look":.9, "hip":Vector3(0,-.4,.03), "stance":.36, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-.84,-.04,.5), "blade":Vector3(-.3,.2,1), "elbow":Vector3(-1,-.4,-.4),
		"grip_l":Vector3(.96,.04,.2), "blade_l":Vector3(.3,.3,.9), "elbow_l":Vector3(1,-.6,-.3)},
	{"t":.96, "ease":.6, "revolution":720.},
]
# The blades crossed before the chest, the feet and the half crouch those of the stance (Stances.STANDARD).
const GUARD_KEYS := [
	{"t":0.},
	{"t":.12, "ease":.5, "yaw":14., "hip_yaw":-14., "pitch":9., "look":.9, "hip":Vector3(0,-.28,-.03), "stance":.34, "step":Vector3(0,0,-.24), "back":Vector3(0,0,.26), "turn":{"R":46., "L":10.},
		"grip":Vector3(-.28,-.2,.82), "blade":Vector3(.72,.8,.16), "elbow":Vector3(-1,-.7,0),
		"grip_l":Vector3(.28,-.2,.76), "blade_l":Vector3(-.72,.8,.16), "elbow_l":Vector3(1,-.7,0)},
]
# The stabs' streaks along the blades: start, center of the near end, rotation (degrees), length, half width.
const STREAKS := [
	[.09, Vector3(.03,.60,.40), Vector3(0,-1,0), .95, .07],
	[.18, Vector3(.03,.69,.44), Vector3(-5,-1,0), .95, .07],
	[.235, Vector3(-.03,.60,.46), Vector3(0,1,0), .95, .07],
	[.335, Vector3(-.01,.53,.54), Vector3(-1,0,0), 1.3, .12],
]
const STREAK_TIME := .045
const LOWEST_CUT := -.2
const RAISE_LEFT := Vector3(-.25, .35, 1)
# On the way into the raise's wind-up: the right blade through the front, not past the feet (from daggers_guard).
const RAISE_IN := {"t":.06, "yaw":8., "pitch":12., "hip_yaw":0., "look":.9, "nod":4., "hip":Vector3(.01,-.27,-.01), "stance":.32, "step":Vector3(0,0,-.1), "back":Vector3(0,0,.1), "turn":{"R":38., "L":18.},
	"arm":[Vector3(-.3,-.7,.6), Vector3(.2,.05,1)], "blade":Vector3(-.15,.4,1),
	"off":[Vector3(.7,-.6,.35), Vector3(.35,-.02,.9)], "blade_l":RAISE_LEFT}
# The spin's ring, one half for each blade and turn: start, seconds to the full swing, angle it starts from (degrees).
const RINGS := [[.20, .10, 20.], [.20, .10, 200.], [.32, .13, 240.], [.32, .13, 60.]]
const RING_HEIGHT := .71
const RING_RADIUS := .84
const RING_SWEEP := 200.
const RING_TILT := -6.


static func clips(gear: RefCounted) -> Dictionary:
	# The game's slash, its follow-through flat enough for long arms over short legs.
	var slash := Gear.SLASH_KEYS.map(func(key: Dictionary) -> Dictionary:
		return key.merged({"blade": Vector3(key.blade.x, maxf(key.blade.y, LOWEST_CUT), key.blade.z)}, true) if key.has("blade") else key)
	var out := {Gear.DG_SLASH: slash, Gear.DG_SLASH_L: gear._mirror_keys(slash), THRUST: THRUST_KEYS,
		SPIN: SPIN_KEYS, Gear.DG_GUARD: GUARD_KEYS}
	# The one-handed sword's skill poses, a blade in the left hand too: the roar's as the right one, the raise's at the foe.
	var sword: Dictionary = Sword.clips(false)
	for clip: String in Sword.CASTS:
		out[clip] = sword[clip].map(func(key: Dictionary) -> Dictionary:
			if not key.has("blade"): return key
			var both := key.merged({"blade_l": key.blade * Vector3(-1, 1, 1) if clip == Sword.CAST_ROAR else RAISE_LEFT})
			for shield: String in ["shield", "shield_up"]: both.erase(shield)
			return both)
	out[Sword.CAST_RAISE].insert(1, RAISE_IN)
	return out


static func impacts() -> Dictionary:
	var out := FX.duplicate()
	for clip: String in [Gear.DG_SLASH, Gear.DG_SLASH_L]: out[clip] = Gear.DG_HIT.merged(Gear.DG_FX[clip], true)
	return out


## The effects by clip, as SwordSlashPlayer takes them.
static func slashes() -> Dictionary:
	var stabs := []
	for streak: Array in STREAKS:
		var stab := _ink(streak[0], STREAK_TIME)
		stab.offset = streak[1]
		stab.rotation_degrees = streak[2]
		stab.mesh = Sword._streak(streak[3], streak[4])
		stabs.append(stab)
	var rings := []
	for ring: Array in RINGS:
		var arc := _ink(ring[0], ring[1])
		arc.offset = Vector3(0, RING_HEIGHT, 0)
		arc.rotation_degrees = Vector3(RING_TILT, ring[2], 0)
		arc.radius = RING_RADIUS
		arc.width = .42
		arc.sweep_degrees = RING_SWEEP
		rings.append(arc)
	return {Gear.DG_SLASH: Gear.DG_SLASH_FX[Gear.DG_SLASH], Gear.DG_SLASH_L: Gear.DG_SLASH_FX[Gear.DG_SLASH_L],
		THRUST: stabs, SPIN: rings}


static func _ink(start: float, swing: float) -> SwordSlashProfile:
	var profile := SwordSlashProfile.new()
	profile.start_time = start
	profile.swing_time = swing
	profile.afterglow_time = .2
	profile.material = INK
	return profile
