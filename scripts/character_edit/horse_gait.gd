extends RefCounted
## How horse 0001 moves its legs, body and head: the footfalls of a real walk, trot and gallop, solved so
## that a hoof on the ground travels back at the speed the horse goes forward.
## Lengths are in the source mesh, which faces +Z and has x = 0 as its centre line. Angles are in the
## (z, y) plane, positive lifting whatever points forward.

const LEGS := 4
## The legs in shader order: left hind, left fore, right hind, right fore.
const FORE: Array[bool] = [false, true, false, true]
## Per leg as (z, y): the joint in the shoulder or haunch, the knee or hock, the fetlock and the toe.
const JOINTS: Array[Array] = [
	[Vector2(-0.130, 0.47), Vector2(-0.235, 0.26), Vector2(-0.215, 0.09), Vector2(-0.140, 0.017)],
	[Vector2(0.215, 0.50), Vector2(0.200, 0.235), Vector2(0.190, 0.09), Vector2(0.265, 0.017)],
	[Vector2(-0.180, 0.47), Vector2(-0.290, 0.26), Vector2(-0.265, 0.09), Vector2(-0.180, 0.017)],
	[Vector2(0.205, 0.50), Vector2(0.190, 0.235), Vector2(0.180, 0.09), Vector2(0.255, 0.017)],
]
## The saddle, about which the body rocks, so that the rider's seat only goes up and down.
const SADDLE := Vector2(0.0, 0.67)
## The base of the neck, about which the head nods.
const WITHERS := Vector2(0.20, 0.58)
## Farthest a leg may be drawn out to keep its hoof down.
const STRETCH := 0.03
const BLEND := 4.0

## rate: strides per second when the speed is not known, and the slowest and fastest with it.
## duty: share of the stride a hoof is down. sweep: how far it travels meanwhile. begin: when each leg lands.
## lift: how high the fore and hind hooves come. crouch, bob, bob_at, beats: height of the body.
## rock, rock_at: pitch of the body. nod, nod_at: pitch of the head.
const GAITS: Array[Dictionary] = [
	{},
	# Walk: four even beats, each hind hoof followed by the fore hoof of its own side.
	{"rate": Vector3(0.95, 0.55, 2.2), "duty": 0.62, "sweep": 0.32, "begin": [0.0, 0.25, 0.5, 0.75], "lift": Vector2(0.060, 0.045),
		"crouch": 0.008, "bob": 0.005, "bob_at": 0.06, "beats": 2.0, "rock": 0.010, "rock_at": 0.0, "nod": 0.055, "nod_at": 0.44},
	# Trot: the diagonal pairs together, with a moment in the air between them.
	# Its fastest stays well below the gallop's: ordinary riding is at that limit, and looked hurried nearer to it.
	{"rate": Vector3(1.45, 1.2, 2.3), "duty": 0.42, "sweep": 0.40, "begin": [0.0, 0.5, 0.5, 0.0], "lift": Vector2(0.105, 0.075),
		"crouch": 0.010, "bob": 0.017, "bob_at": 0.46, "beats": 2.0, "rock": 0.008, "rock_at": 0.0, "nod": 0.020, "nod_at": 0.21},
	# Gallop: both hinds, then both fores, then all four gathered in the air.
	{"rate": Vector3(2.2, 1.8, 2.8), "duty": 0.25, "sweep": 0.46, "begin": [0.0, 0.34, 0.12, 0.48], "lift": Vector2(0.150, 0.120),
		"crouch": 0.012, "bob": 0.026, "bob_at": 0.86, "beats": 1.0, "rock": 0.055, "rock_at": 0.05, "nod": 0.080, "nod_at": 0.55},
]

## Where in the stride it is, 0 to 1 from the left hind's landing.
var cycle := 0.0
## How much of each gait shows; what is missing from 1 is standing still.
var weights := PackedFloat32Array([1, 0, 0, 0])
var bounce := 0.0
var pitch := 0.0
var nod := 0.0
var angles := PackedVector4Array()
var stretches := PackedVector4Array()
var hinges := PackedVector4Array()
var fetlocks := PackedVector4Array()


func _init() -> void:
	angles.resize(LEGS)
	stretches.resize(LEGS)
	for joints in JOINTS:
		hinges.append(Vector4(joints[0].x, joints[0].y, joints[1].x, joints[1].y))
		fetlocks.append(Vector4(joints[2].x, joints[2].y, 0, 0))


## `speed` is the ground covered per second in mesh lengths, or negative when the horse goes on the spot.
func advance(pace: int, speed: float, delta: float) -> void:
	for i in weights.size():
		weights[i] = move_toward(weights[i], 1.0 if i == pace else 0.0, delta * BLEND)
	var total := 0.0
	for weight in weights: total += weight
	for i in weights.size(): weights[i] /= total
	if pace > 0:
		cycle = fposmod(cycle + delta * rate(pace, speed), 1.0)
	elif weights[0] < 1.0:
		# The last step is finished while the legs come together.
		cycle = fposmod(cycle + delta * 0.8, 1.0)
	pose()


static func rate(pace: int, speed: float) -> float:
	var gait := GAITS[pace]
	if speed < 0.0: return gait.rate.x
	return clampf(speed * gait.duty / gait.sweep, gait.rate.y, gait.rate.z)


func pose() -> void:
	bounce = 0.0
	pitch = 0.0
	nod = 0.0
	for i in range(1, GAITS.size()):
		var gait := GAITS[i]
		var weight := weights[i]
		bounce += weight * (gait.bob * cos(TAU * gait.beats * (cycle - gait.bob_at)) - gait.crouch)
		pitch += weight * gait.rock * cos(TAU * (2.0 if i < 3 else 1.0) * (cycle - gait.rock_at))
		nod += weight * gait.nod * cos(TAU * (2.0 if i < 3 else 1.0) * (cycle - gait.nod_at))
	for leg in LEGS: _pose_leg(leg)


## Where the toe is (from its resting place) and how the hoof is turned at `t` of the leg's own stride.
static func step(gait: Dictionary, t: float, fore: bool) -> Vector3:
	var duty: float = gait.duty
	var half: float = gait.sweep * 0.5
	if t < duty:
		var down := t / duty
		# The heel comes up first, over the toe.
		return Vector3(lerpf(half, -half, down), 0.0, -0.35 * smoothstep(0.75, 1.0, down))
	var u := (t - duty) / (1.0 - duty)
	# Leaves and meets the ground at nearly the speed of the ground.
	var slope: float = -gait.sweep / duty * (1.0 - duty) * 0.6
	var forward := u * u * (3.0 - 2.0 * u)
	var along := lerpf(-half, half, forward) + slope * (u * (1.0 - u) * (1.0 - u) - u * u * (1.0 - u))
	var height: float = (gait.lift.x if fore else gait.lift.y) * sin(PI * pow(u, 0.8))
	var fold: float = -0.35 * (1.0 - u) * (1.0 - u) - (gait.lift.x * 9.0) * sin(PI * u) * (1.0 - u)
	return Vector3(along, height, fold)


func _pose_leg(leg: int) -> void:
	var joints: Array[Vector2] = []
	joints.assign(JOINTS[leg])
	var moving := 1.0 - weights[0]
	if moving < 0.001:
		angles[leg] = Vector4.ZERO
		stretches[leg] = Vector4.ZERO
		return
	var at := Vector3.ZERO
	for i in range(1, GAITS.size()):
		if weights[i] > 0.0:
			at += step(GAITS[i], fposmod(cycle - GAITS[i].begin[leg], 1.0), FORE[leg]) * weights[i]
	# The left and right hoof of the source stand unevenly; in motion they share one track.
	var pair: float = (joints[3].x + JOINTS[(leg + 2) % LEGS][3].x) * 0.5
	var toe := Vector2(lerpf(joints[3].x, pair, moving) + at.x, joints[3].y + at.y)
	var fetlock := toe + (joints[2] - joints[3]).rotated(at.z)
	# The body carries the hip along; the leg is solved before that is applied.
	var goal := (fetlock - SADDLE - Vector2(0, bounce)).rotated(-pitch) + SADDLE
	var upper := joints[1] - joints[0]
	var lower := joints[2] - joints[1]
	var a := upper.length()
	var b := lower.length()
	var way := goal - joints[0]
	# Eases into the straight leg, which would otherwise snap.
	var ease_from := (a + b) * 0.95
	var reach := way.length()
	if reach > ease_from:
		var room := (a + b) * 0.998 - ease_from
		reach = ease_from + room * (1.0 - exp((ease_from - reach) / room))
	# A knee bends forward, a hock back.
	var bend := acos(clampf((a * a + reach * reach - b * b) / (2.0 * a * reach), -1.0, 1.0)) * (1.0 if FORE[leg] else -1.0)
	var knee := joints[0] + way.normalized().rotated(bend) * a
	var end := joints[0] + way.normalized() * reach
	var hip_turn := upper.angle_to(knee - joints[0])
	var leg_turn := lower.angle_to(end - knee)
	angles[leg] = Vector4(hip_turn, leg_turn - hip_turn, at.z - pitch - leg_turn, 0) * smoothstep(0.0, 0.35, moving)
	var rest := (goal - end).limit_length(STRETCH) * smoothstep(0.0, 0.35, moving)
	stretches[leg] = Vector4(rest.x, rest.y, 0, 0)


## A point of the head at rest, moved with the neck and body.
func head(point: Vector3) -> Vector3:
	var at := (Vector2(point.z, point.y) - WITHERS).rotated(nod) + WITHERS
	at = (at - SADDLE).rotated(pitch) + SADDLE
	return Vector3(point.x, at.y + bounce, at.x)


## A point of the trunk, such as the saddle's front.
func trunk(point: Vector3) -> Vector3:
	var at := (Vector2(point.z, point.y) - SADDLE).rotated(pitch) + SADDLE
	return Vector3(point.x, at.y + bounce, at.x)
