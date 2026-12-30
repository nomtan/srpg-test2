"""Key-frame tracks and two-bone limbs for the enemy clips of build_enemy.py.

A pose is build_enemy's {bone: (x, y, z) turn in armature axes, 'loc': offset of the hips}, plus:
    'travel': (0, y, 0)            carries the hips and every foot target along
    'foot.<bone>': (x, y, z, p)    where the ankle stands, from its rest place, and the foot's pitch.
                                   Armature space: a planted foot stays put however the body moves.
    'hand.<bone>': (x, y, z)       where the wrist is, in the rest space of the bone the arm hangs from
    'grip.<bone>': Quaternion      turn of the hand away from rest, in armature space (of a foot: instead of its pitch)
    'pole.<bone>': (x, y, z)       which way the joint of that limb points, in armature space (else as it bends at rest)
solve() turns those into Quaternion turns of the three bones of the limb.
"""
import math

from mathutils import Matrix, Quaternion, Vector

EASE = {
    'smooth': lambda t: t * t * (3 - 2 * t),
    'in': lambda t: t * t,
    'out': lambda t: 1 - (1 - t) ** 2,
    'line': lambda t: t,
}


def euler(xyz):
    return Quaternion((0, 0, 1), xyz[2]) @ Quaternion((0, 1, 0), xyz[1]) @ Quaternion((1, 0, 0), xyz[0])


def track(keys, frame, rest=None):
    """Pose at frame from [(frame, pose[, ease into it]), ...]. A channel a key leaves out is at rest there:
    rest[channel], or no turn / no offset."""
    rest = rest or {}
    before = after = keys[-1]
    for a, b in zip(keys, keys[1:]):
        if a[0] <= frame <= b[0]:
            before, after = a, b
            break
    ease = EASE[after[2] if len(after) > 2 else 'smooth']
    t = ease((frame - before[0]) / max(after[0] - before[0], 1))
    pose = {}
    for key in set(before[1]) | set(after[1]):
        a, b = before[1].get(key, rest.get(key)), after[1].get(key, rest.get(key))
        sample = a if a is not None else b
        if isinstance(sample, Quaternion):
            a, b = a or Quaternion(), b or Quaternion()
            pose[key] = a.slerp(b if a.dot(b) >= 0 else -b, t)
        else:
            a, b = a or (0,) * len(sample), b or (0,) * len(sample)
            pose[key] = tuple(p + (q - p) * t for p, q in zip(a, b))
    return pose


def frame_of(along, across):
    x = along.normalized()
    z = x.cross(across).normalized()
    return Matrix((x, z.cross(x), z)).transposed()


def turn_between(along0, across0, along1, across1):
    """The rotation taking the first pair of directions to the second."""
    return (frame_of(along1, across1) @ frame_of(along0, across0).transposed()).to_quaternion()


def limb(bones, foot):
    upper_and_lower = [bones[foot][2]]
    upper_and_lower.insert(0, bones[upper_and_lower[0]][2])
    return (*upper_and_lower, foot)


def ease_wrist(bones, pose, hand, blade, limit=.9):
    """The pose with the held blade rolled about its own length, no further than it takes to keep the wrist within
    limit (radians) of its rest bend."""
    grip = 'grip.' + hand

    def strain(roll):
        turned = Quaternion((pose[grip] @ blade).normalized(), roll) @ pose[grip]
        own = solve(bones, {**pose, grip: turned})[hand]
        angle = own.angle if own.angle <= math.pi else 2 * math.pi - own.angle
        return max(angle - limit, 0) + .15 * abs(roll), turned

    return {**pose, grip: min((strain(math.radians(d)) for d in range(-180, 181, 5)), key=lambda s: s[0])[1]}


def solve(bones, pose):
    travel = Vector(pose.get('travel', (0, 0, 0)))
    out = {k: v for k, v in pose.items() if '.' not in k and k != 'travel'}
    out['loc'] = tuple(Vector(pose.get('loc', (0, 0, 0))) + travel)
    assert 'Root' not in out, 'the limbs are solved with the root at rest'
    turns, heads = {}, {}

    def place(name):
        """World turn and head position of a bone, its parents first."""
        if name in turns:
            return
        head, _, parent, _ = bones[name]
        own = out.get(name, (0, 0, 0))
        own = own if isinstance(own, Quaternion) else euler(own)
        if parent is None:
            turns[name], heads[name] = own, Vector(head)
            return
        place(parent)
        turns[name] = turns[parent] @ own
        heads[name] = heads[parent] + turns[parent] @ (Vector(head) - Vector(bones[parent][0]))
        if name == 'Hips':
            heads[name] += Vector(out['loc'])

    for key, value in pose.items():
        kind, _, end = key.partition('.')
        if kind not in ('foot', 'hand'):
            continue
        upper, lower, end = limb(bones, end)
        parent = bones[upper][2]
        place(parent)
        s0, k0, a0 = (Vector(bones[n][0]) for n in (upper, lower, end))
        base = turns[parent]
        start = heads[parent] + base @ (s0 - Vector(bones[parent][0]))
        if kind == 'foot':
            target = a0 + Vector(value[:3]) + travel
            end_turn = pose.get('grip.' + end) or euler((value[3], 0, 0))
        else:
            target = heads[parent] + base @ (Vector(value) - Vector(bones[parent][0]))
            end_turn = pose.get('grip.' + end, base)
        l1, l2 = (k0 - s0).length, (a0 - k0).length
        way = target - start
        reach = min(max(way.length, abs(l1 - l2) + .01), (l1 + l2) * .995)
        way.normalize()
        # The joint keeps bending the way it does at rest, carried along as the limb swings from its rest line.
        line = (a0 - s0).normalized()
        bend = (k0 - s0) - line * (k0 - s0).dot(line)
        bend = ((base @ line).rotation_difference(way) @ (base @ bend)).normalized()
        if 'pole.' + end in pose:
            pole = Vector(pose['pole.' + end])
            pole -= way * pole.dot(way)
            bend = pole.normalized() if pole.length > 1e-4 else bend
        along = (l1 * l1 + reach * reach - l2 * l2) / (2 * reach)
        joint = start + way * along + bend * max(l1 * l1 - along * along, 0) ** .5
        ankle = start + way * reach
        across0 = (k0 - s0).cross(a0 - k0)
        across = (joint - start).cross(ankle - joint)
        upper_turn = turn_between(k0 - s0, across0, joint - start, across)
        lower_turn = turn_between(a0 - k0, across0, ankle - joint, across)
        out[upper] = base.inverted() @ upper_turn
        out[lower] = upper_turn.inverted() @ lower_turn
        out[end] = lower_turn.inverted() @ end_turn
    return out
