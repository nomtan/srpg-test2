extends RefCounted
## The mini body's bow skill poses (mini_combat.gd): the one-handed sword's (mini_sword.gd) mirrored, for the bow is held
## in the left hand. No blow and no arrow, only what mini_cast_fx.gd shows at Sword.CASTS' time.
const Sword := preload("res://scripts/character_edit/mini_sword.gd")
const FLIP := Vector3(-1, 1, 1)
# The bow is held by its middle: where the sword's pommel ends, half the bow is still to come. Its upper limb leans less
# than the blade does, so that the lower one stays off the legs.
const UPRIGHT := .9
const OUTWARD := .25
const FORWARD := .5


static func clips() -> Dictionary:
	var out := {}
	var sword: Dictionary = Sword.clips(false)
	for clip: String in Sword.CASTS: out[clip] = sword[clip].map(_mirrored)
	return out


static func _mirrored(key: Dictionary) -> Dictionary:
	# A key without a body is the stance.
	if not key.has("blade"): return key
	var out := key.duplicate()
	for angle: String in ["yaw", "hip_yaw", "roll"]:
		if key.has(angle): out[angle] = -key[angle]
	out.hip = key.hip * FLIP
	out.step = key.back * FLIP
	out.back = key.step * FLIP
	out.turn = {"R": key.turn.L, "L": key.turn.R}
	out.arm = key.off.map(func(way: Vector3) -> Vector3: return way * FLIP)
	out.off = key.arm.map(func(way: Vector3) -> Vector3: return way * FLIP)
	out.erase("blade")
	out.erase("shield")
	out.erase("shield_up")
	var limb: Vector3 = (key.blade * FLIP).normalized() + Vector3.UP * UPRIGHT
	# Flung out to the side, the lower limb would go through the thigh: nearly upright, and in front of it.
	if limb.x > 0.: limb = Vector3(limb.x * OUTWARD, limb.y, limb.z - FORWARD)
	out.blade_l = limb
	return out
