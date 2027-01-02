extends RefCounted
## The walk and the run of the bodies with long legs (orc_body.gd, "hip"), for mini_combat.gd. The stride of mini.gdshader
## swings the short legs of the minis by their angles alone; on long ones the feet leave the ground and the knees never
## straighten. Here the feet are placed, as in gait_cycle.gd, and the legs follow: the foot on the ground goes back under
## the hips at an even speed, rolling from the heel to the toes, and the other one swings past it.

## Lengths are in leg lengths, angles in degrees. duty: share of the stride each foot is on the ground. reach, back: how far
## ahead of the hips it lands, and behind them leaves. carry: how much of its speed on the ground the foot keeps as it leaves and as it lands.
## lift: how high the ankle swings through, earlier for a smaller lift_skew. width: share of the standing width between the feet.
## heel_strike: the toes raised as it lands. toe_off: the heel raised as it leaves; trail: the most it is raised in the swing.
## drop, bob: how far the hips sink, and rise and fall twice a stride: highest over the standing leg at a walk, in the air at a run.
## sway: the hips over the standing foot. hip_yaw, hip_roll: they turn with the swinging leg and dip on its side. chest_yaw: the
## shoulders turn against them. lean: of the trunk. nod: of the head. cadence: strides a second of a body CADENCE_SIZE times the size of the human mini.
const WALK := {"duty": .60, "reach": .41, "back": .47, "carry": .7, "lift": .035, "lift_skew": .75, "width": .55,
	"heel_strike": 16., "toe_off": 34., "trail": 42., "drop": .020, "bob": .015, "sway": .022,
	"hip_yaw": 6., "hip_roll": 2.5, "chest_yaw": 6., "lean": 2.5, "nod": 1., "air": false, "cadence": .92}
const RUN := {"duty": .36, "reach": .32, "back": .56, "carry": .45, "lift": .26, "lift_skew": .72, "width": .35,
	"heel_strike": 6., "toe_off": 40., "trail": 78., "drop": .068, "bob": .032, "sway": .010,
	"hip_yaw": 9., "hip_roll": 3., "chest_yaw": 11., "lean": 11., "nod": 3., "air": true, "cadence": 1.38}
const SPRINT := {"duty": .30, "reach": .34, "back": .64, "carry": .45, "lift": .34, "lift_skew": .72, "width": .28,
	"heel_strike": 2., "toe_off": 46., "trail": 88., "drop": .076, "bob": .036, "sway": .006,
	"hip_yaw": 11., "hip_roll": 3., "chest_yaw": 13., "lean": 19., "nod": 5., "air": true, "cadence": 1.62}
const CADENCE_SIZE := 1.6
## Where the sole rolls over, from the ankle forwards, in the body's metres.
const HEEL := -.030
const TOES := .085
## How far the toes point outwards (degrees).
const TOE_OUT := 5.


static func style(pace: int) -> Dictionary:
	return [WALK, WALK, RUN, SPRINT][pace]


## Strides a second. A larger body takes its time as a longer pendulum does, by the root of its size.
static func cadence(pace: int, size: float) -> float:
	return style(pace).cadence / sqrt(size / CADENCE_SIZE)


## Share of the stride since the left foot landed, from the phase of mini.gdshader, where the left leg is furthest ahead at a quarter.
static func since_landing(phase: float) -> float:
	return fposmod(phase / TAU - .25, 1.)


## How far the hips are from where they stand, in leg lengths.
static func hips_offset(s: Dictionary, at: float) -> Vector3:
	var middle: float = s.duty * .5
	var beat := cos(2. * TAU * (at - middle)) * (-1. if s.air else 1.)
	return Vector3(s.sway * cos(TAU * (at - middle)), -s.drop + s.bob * beat, 0)


## The turn of the hips and of the shoulders, as (forward, sideways, roll) in degrees.
static func hips_turn(s: Dictionary, at: float) -> Vector3:
	return Vector3(s.lean * .35, -s.hip_yaw * cos(TAU * at), s.hip_roll * cos(TAU * (at - s.duty * .5)))


static func chest_turn(s: Dictionary, at: float) -> Vector3:
	return Vector3(s.lean, s.chest_yaw * cos(TAU * at), 0)


## The ankle and the turn of the sole, at since its own foot landed. rest: the ankle of the standing body; ll: the length of the leg;
## side: 1 the left one, -1 the right one.
static func foot(s: Dictionary, at: float, rest: Vector3, ll: float, side: float) -> Array:
	var travel: float
	var lift := 0.
	var pitch: float # the heel raised, or the toes below zero
	if at < s.duty:
		var t: float = at / s.duty
		travel = lerpf(s.reach, -s.back, t)
		pitch = -s.heel_strike * (1. - smoothstep(0., .22, t)) + s.toe_off * pow(smoothstep(.45, 1.25, t) / smoothstep(.45, 1.25, 1.), 1.2)
	else:
		var t: float = (at - s.duty) / (1. - s.duty)
		var speed: float = -(s.reach + s.back) / s.duty * (1. - s.duty) * s.carry
		travel = cubic_interpolate_hermite(-s.back, s.reach, speed, speed, t)
		lift = s.lift * pow(sin(PI * pow(t, s.lift_skew)), 1.5)
		pitch = lerpf(s.toe_off, s.trail, smoothstep(0., .28, t)) * (1. - smoothstep(.22, .85, t)) - s.heel_strike * smoothstep(.55, .95, t)
	var ankle := Vector3(rest.x * s.width, rest.y + lift * ll, rest.z + travel * ll)
	var out := Basis(Vector3.UP, deg_to_rad(TOE_OUT * side))
	var sole := out * Basis(Vector3.RIGHT, deg_to_rad(pitch))
	# It rolls over the toes or the heel, which stay where they are.
	var rolls := out * Vector3(0, -rest.y, TOES if pitch > 0. else HEEL)
	return [ankle + rolls - sole * (out.transposed() * rolls), sole]


static func cubic_interpolate_hermite(from: float, to: float, leaving: float, arriving: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return (2. * t3 - 3. * t2 + 1.) * from + (t3 - 2. * t2 + t) * leaving + (3. * t2 - 2. * t3) * to + (t3 - t2) * arriving
