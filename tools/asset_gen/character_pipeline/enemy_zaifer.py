"""Zaifer in his first form: the skeleton, the skin's rules and the clips of --id zaifer for build_enemy.py.

Made from assets/characters/tripo/enemy/devil/0001_zaifer (model.glb, and sword_model.glb for the sword in his right hand).

A horned giant on two legs with a one-handed sword. He faces -Y, his right side is -X. A pose (pose() below) says where the
hands are, which way the blade points and where the feet stand; resolve() turns that into turns of the bones and lets
the cloth round his hips hang (dress()).
Two stances, 'stand' and 'shoulder' (the sword carried on the right shoulder): every clip that begins and ends in one is
made for both, the second one as <clip>_shoulder.
"""
import math

import numpy as np
from mathutils import Matrix, Quaternion, Vector

from enemy_ik import euler, solve, track, turn_between

BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .01, .50), (0, .01, .57), 'Root', .08),
    'Spine': ((0, .01, .57), (0, .01, .66), 'Hips', .07),
    'Chest': ((0, .01, .66), (0, .01, .83), 'Spine', .12),
    'Neck': ((0, -.01, .83), (0, -.05, .88), 'Chest', .04),
    'Head': ((0, -.05, .88), (0, -.09, .98), 'Neck', .05),
    # The red cloths before and behind, in two lengths each.
    'FrontCloth': ((0, -.115, .46), (0, -.12, .29), 'Hips', 0),
    'FrontCloth1': ((0, -.12, .29), (0, -.12, .09), 'FrontCloth', 0),
    'BackCloth': ((0, .11, .46), (0, .125, .29), 'Hips', 0),
    'BackCloth1': ((0, .125, .29), (0, .145, .09), 'BackCloth', 0),
}
for side, x in (('Left', 1), ('Right', -1)):
    BONES.update({
        side + 'Shoulder': ((x * .05, .03, .80), (x * .175, .03, .795), 'Chest', .05),
        side + 'Arm': ((x * .175, .03, .795), (x * .235, .04, .635), side + 'Shoulder', .045),
        side + 'ForeArm': ((x * .235, .04, .635), (x * .25, -.02, .485), side + 'Arm', .045),
        side + 'Hand': ((x * .25, -.02, .485), (x * .25, -.035, .415), side + 'ForeArm', .03),
        side + 'Fingers': ((x * .25, -.035, .415), (x * .238, -.035, .365), side + 'Hand', .012),
        side + 'Tips': ((x * .238, -.035, .365), (x * .20, -.035, .35), side + 'Fingers', .012),
        side + 'Thumb': ((x * .21, -.055, .45), (x * .19, -.065, .385), side + 'Hand', .010),
        side + 'UpLeg': ((x * .085, 0, .48), (x * .115, -.03, .275), 'Hips', .06),
        side + 'Leg': ((x * .115, -.03, .275), (x * .13, .015, .075), side + 'UpLeg', .045),
        side + 'Foot': ((x * .13, .015, .075), (x * .155, -.10, .02), side + 'Leg', .03),
        # The ragged skirt over the thigh.
        side + 'Skirt': ((x * .15, 0, .45), (x * .19, .005, .29), 'Hips', 0),
        side + 'Skirt1': ((x * .19, .005, .29), (x * .225, .01, .12), side + 'Skirt', 0),
    })
SIDES = (('Left', 1), ('Right', -1))
CLOTH = ('FrontCloth', 'BackCloth', 'LeftSkirt', 'RightSkirt')

# --- The sword --------------------------------------------------------------------------------

# How it lies in the hollow of the hand at rest: ahead and a little down, the edge below.
_dip = math.radians(18)
BLADE = Vector((0, -math.cos(_dip), -math.sin(_dip)))
EDGE = Vector((0, math.sin(_dip), -math.cos(_dip)))
# The source stands on its point, 1 tall; its bellied, blood-red side is the edge (+X in the grip frame),
# the chipped, straight one its back.
SWORD_SCALE = .86
SWORD = {'id': 'zaifer_sword', 'bone': 'RightHand', 'source': 'assets/characters/tripo/enemy/devil/0001_zaifer/sword_model.glb',
         'grip': .845, 'scale': SWORD_SCALE, 'blade_down': True,
         'origin': (-.217, -.035, .392), 'axes': (tuple(EDGE), tuple(BLADE), tuple(EDGE.cross(BLADE)))}
SWORD_REACH = .845 * SWORD_SCALE
# The fingers of the sword hand closed round the handle (they stand open in the source).
CLOSED = {'RightFingers': (0, -.22, 0), 'RightTips': (0, -.50, 0), 'RightThumb': (0, .32, 0)}


# --- Skin -------------------------------------------------------------------------------------

def step(a, b, value):
    t = np.clip((value - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def pieces(mesh, co, height=9., sewn=True):
    """Which connected piece of what lies below height each vertex is in (-1 above it). sewn: across the seams of the
    texture, where the source has every vertex twice; else each patch of the texture is a piece."""
    weld = np.unique(co.round(5), axis=0, return_inverse=True)[1].ravel() if sewn else np.arange(len(co))
    low = np.zeros(weld.max() + 1, bool)
    low[weld] = co[:, 2] < height
    parent = np.arange(len(low))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for edge in mesh.data.edges:
        a, b = weld[edge.vertices[0]], weld[edge.vertices[1]]
        if low[a] and low[b]:
            parent[find(a)] = find(b)
    return np.array([find(a) if low[a] else -1 for a in weld])


def throat(mesh, co, head, near, w, index):
    """The neck between the head, which is rigid, and the body: how far a point (one that is near) lies from the one to the
    other along the skin, as warmth spreads, tells how it goes with Head, then Neck, then what else it has."""
    first, weld = np.unique(co.round(5), axis=0, return_index=True, return_inverse=True)[1:]
    weld = weld.ravel()
    ends = weld[np.array([edge.vertices[:] for edge in mesh.data.edges])]
    ends = np.unique(np.sort(ends[ends[:, 0] != ends[:, 1]], axis=1), axis=0)
    share = 1 / np.maximum(np.linalg.norm(co[first][ends[:, 0]] - co[first][ends[:, 1]], axis=1), 1e-4)
    a, b = np.concatenate((ends, ends[:, ::-1])).T
    share = np.concatenate((share, share))
    count = len(first)
    whole = np.maximum(np.bincount(a, share, count), 1e-9)
    hot = np.zeros(count, bool)
    hot[weld[head]] = True
    free = np.zeros(count, bool)
    free[weld[near]] = True
    free &= ~hot
    warm = hot.astype(float)
    for _ in range(3000):
        warm[free] = (np.bincount(a, share * warm[b], count) / whole)[free]
    t = warm[weld]
    rest = w.copy()
    rest[:, [index['Head'], index['Neck']]] = 0
    bare = rest.sum(1) < 1e-6
    rest[bare, index['Chest']] = 1
    rest /= rest.sum(1, keepdims=True)
    out = rest * np.maximum(1 - 2 * t, 0)[:, None]
    out[:, index['Neck']] += 1 - np.abs(2 * t - 1)
    out[:, index['Head']] += np.maximum(2 * t - 1, 0)
    return np.where((near | head)[:, None], out, w)


def weights(mesh, co, names, w):
    """The arms hang close to the skirt and the skirt lies on the thighs, so nearness alone mixes them up: each arm is told
    from the body by being a piece of its own below the armpit, the cloth from the legs by lying outside them."""
    index = {name: k for k, name in enumerate(names)}
    x, y, z = co.T
    out_x = np.abs(x)

    def only(rows, allowed):
        """rows keep nothing but the bones allowed."""
        drop = [k for name, k in index.items() if name not in allowed]
        part = w[rows]
        part[:, drop] = 0
        part[part.sum(1) < 1e-6] = np.eye(len(names))[index[allowed[0]]]
        w[rows] = part / part.sum(1, keepdims=True)

    cloth_bones = [name for name in names if 'Cloth' in name or 'Skirt' in name]
    w[:, [index[name] for name in cloth_bones]] = 0
    w[w.sum(1) < 1e-6] = np.eye(len(names))[index['Hips']]
    w /= w.sum(1, keepdims=True)
    # Arms.
    piece = pieces(mesh, co, .66)
    on_arm = np.zeros(len(co), bool)
    for side, sign in SIDES:
        arm = piece == piece[np.argmin(np.linalg.norm(co - np.array((sign * .25, -.03, .42)), axis=1))]
        on_arm |= arm
        # Up at the armpit the chest still has its share.
        w[arm, index['Chest']] *= step(.61, .662, z[arm])
        only(arm, [side + part for part in ('ForeArm', 'Arm', 'Hand', 'Fingers', 'Tips', 'Thumb', 'Shoulder')] + ['Chest'])
        # The gauntlet is bone: one piece from the elbow, its spikes beside the upper arm too, to the wrist.
        gauntlet = (sign * x > .243) & (z > .60) & (z < .76)
        w[gauntlet] = np.eye(len(names))[index[side + 'ForeArm']]
        on_arm |= gauntlet
        hard = arm & (z > .515) & (z < .60)
        w[hard] = np.eye(len(names))[index[side + 'ForeArm']]
    low_arm = [index[side + part] for side, _ in SIDES for part in ('ForeArm', 'Hand', 'Fingers', 'Tips', 'Thumb')]
    body = ~on_arm & (z < .70)
    part = w[body]
    part[:, low_arm] = 0
    w[body] = part / np.maximum(part.sum(1, keepdims=True), 1e-6)
    # Head: the skull and both horns, which curl down beside the shoulders.
    skull = (z > .855) & (y < -.055) & (out_x < .075) & ((z > .89) | (y < -.074))
    horn = (z > .862) & (y < .0) & (out_x > .06) & (np.hypot((out_x - .115) / 1.0, z - .925) < .085) & (z > .862 + .5 * np.maximum(y + .035, 0))
    head = skull | horn | (z > .93) & (y < .0)
    # A patch of the texture that is mostly horn or skull is so to its edge, where it meets the shoulders.
    patch = np.unique(pieces(mesh, co, sewn=False), return_inverse=True)[1].ravel()
    head |= (np.bincount(patch, head) / np.bincount(patch))[patch] > .6
    # The jaw is one bone with the skull, down to the chin: all above the line of its lower edge, which rises from the chin to the
    # corner under the ear.
    edge = .820 + .87 * np.clip(y + .135, 0, .06)
    head |= (y < -.072) & (out_x < .075) & (z < .90) & (z > edge - .004)
    w = throat(mesh, co, head, (z > .79) & (y < .09) & (out_x < .13), w, index)
    # Cloth. How far outside the legs: a tube of the leg's own width at every height.
    lower = ~on_arm & (z < .50) & ((z > .075) | (np.abs(y) > .09) & (out_x < .08))
    knots = (.08, .13, .18, .26, .34, .40, .50)
    centre = np.interp(z, knots, (.130, .130, .118, .118, .096, .088, .085))
    wide = np.interp(z, knots, (.058, .050, .058, .053, .066, .074, .080))
    deep_at = np.interp(z, knots, (.01, .01, .010, -.015, -.017, -.017, -.017))
    deep = np.interp(z, knots, (.065, .052, .056, .088, .074, .074, .080))
    tube = np.hypot((out_x - centre) / wide, (y - deep_at) / deep)
    loose = np.where(lower, step(1.10, 1.45, tube), 0)
    # On the inside of the thighs there is none but before and behind them.
    loose *= np.maximum(np.maximum(step(.082, .094, -y), step(.050, .068, y)), step(centre - .01, centre + .02, out_x))
    # The knee plates stand out in front; nothing hangs before them but the red cloth in the middle.
    loose = np.where((y < -.06) & (out_x > .08) & (z < .33) & (out_x < .165), 0, loose)
    # The plates of the belt stay with the hips; further down it is cloth.
    hang = 1 - step(.36, .47, z)
    far = 1 - step(.22, .33, z)
    front = (1 - step(.070, .085, out_x)) * (y < 0)
    behind = (1 - step(.06, .13, out_x)) * (y > .03)
    right = (x < 0).astype(float)
    shares = {'FrontCloth': front, 'BackCloth': behind, 'LeftSkirt': (1 - front - behind) * (1 - right), 'RightSkirt': (1 - front - behind) * right}
    cloth = np.zeros_like(w)
    for name, share in shares.items():
        cloth[:, index[name]] = share * hang * (1 - far)
        cloth[:, index[name + '1']] = share * hang * far
    cloth[:, index['Hips']] = 1 - hang
    w = w * (1 - loose[:, None]) + cloth * loose[:, None]
    # Both sides of a seam of the texture go the same way, or it opens.
    same = np.unique(co.round(5), axis=0, return_inverse=True)[1].ravel()
    total = np.zeros((same.max() + 1, w.shape[1]))
    np.add.at(total, same, w)
    w = (total / np.bincount(same)[:, None])[same]
    print('Skin: arms', int(on_arm.sum()), 'head', int((w[:, index['Head']] > .99).sum()), 'cloth', int((loose > .5).sum()))
    return w


# --- Poses ------------------------------------------------------------------------------------

ARM = {side: sum((Vector(BONES[side + b][1]) - Vector(BONES[side + b][0])).length for b in ('Arm', 'ForeArm')) for side, _ in SIDES}


def level(degrees, tilt=0., back=False):
    """The blade held out flat, 0 straight ahead, + to his right; tilt: its rise. The edge leads a cut to his left
    (back: to his right)."""
    a = math.radians(degrees)
    blade = Vector((-math.sin(a), -math.cos(a), tilt)).normalized()
    edge = Vector((0, 0, 1)).cross(blade)
    return blade, -edge if back else edge


def pose(right, blade, left=(.42, -.10, -.86), pole=(-.6, 1, -.2), left_pole=(.6, 1, -.2), feet=((0, 0, 0, 0), (0, 0, 0, 0)), lean=0., twist=0., hips=0.,
         tilt=0., gaze=0., look=0., side=0., back=0., up=0., open=0., wrist=(0, 0, 0)):
    """right, left: the wrists from their own shoulders, in arm lengths, as the chest is turned. pole: where the elbow points.
    blade: (direction, direction of its edge). feet: left and right (x, y, z, pitch) from where they stand in the source.
    lean, twist, tilt: degrees the trunk bends forward, its shoulders turn to his left, it leans to his left; hips: degrees
    they turn themselves. The head keeps looking ahead, but for gaze degrees up and look degrees to his left.
    side, back, up: how far the hips move. open: 1 spreads the left claw, -1 clenches it."""
    bend, turn, roll, own = (math.radians(v) for v in (lean, twist, tilt, hips))
    nod, away = math.radians(lean + gaze), math.radians(twist - look)
    direction, edge = blade
    return {'loc': (side, back, up), 'Hips': (.30 * bend, .35 * roll, own), 'Spine': (.35 * bend, .3 * roll, .5 * (turn - own)),
            'Chest': (.35 * bend, .35 * roll, .5 * (turn - own)),
            'Neck': (-.45 * nod, -.4 * roll, -.45 * away), 'Head': (-.45 * nod, -.4 * roll, -.45 * away),
            'at.Right': tuple(right), 'at.Left': tuple(left), 'bend.Right': tuple(pole), 'bend.Left': tuple(left_pole),
            'grip': turn_between(BLADE, EDGE, Vector(direction), Vector(edge)), 'wrist': tuple(wrist), 'open': (open,),
            'foot.LeftFoot': feet[0], 'foot.RightFoot': feet[1]}


def forward(out):
    """World turn and head of every bone of a pose of plain turns."""
    turns, heads = {}, {}
    for name, (head, _, parent, _) in BONES.items():
        own = out.get(name, (0, 0, 0))
        own = own if isinstance(own, Quaternion) else euler(own)
        if parent is None:
            turns[name], heads[name] = own, Vector(head)
            continue
        turns[name] = turns[parent] @ own
        heads[name] = heads[parent] + turns[parent] @ (Vector(head) - Vector(BONES[parent][0]))
        if name == 'Hips':
            heads[name] += Vector(out['loc'])
    return turns, heads


def twist_about(turn, axis):
    """The part of turn that is a roll about axis."""
    along = Vector((turn.x, turn.y, turn.z)).dot(axis)
    roll = Quaternion((turn.w, *(axis * along)))
    return roll.normalized() if roll.magnitude > 1e-6 else Quaternion()


def limbs(pose_):
    """The turns of all bones but the cloth's."""
    out = {k: v for k, v in pose_.items() if k[:3] not in ('at.', 'ben') and k not in ('grip', 'wrist', 'open')}
    turns, heads = forward({k: v for k, v in out.items() if '.' not in k})
    chest, middle = turns['Chest'], heads['Chest']
    for side, x in SIDES:
        rest = Vector(BONES[side + 'Arm'][0])
        hang = (Vector(BONES[side + 'Hand'][0]) - rest).normalized()
        way = Vector(pose_['at.' + side])
        # The collar bone takes part of the swing, so that the armpit is not torn open.
        blade = Quaternion().slerp(hang.rotation_difference(way.normalized()), .24)
        out[side + 'Shoulder'] = blade
        socket = middle + chest @ (Vector(BONES[side + 'Shoulder'][0]) - Vector(BONES['Chest'][0]) + blade @ (rest - Vector(BONES[side + 'Shoulder'][0])))
        out['foot.' + side + 'Hand'] = (*(socket + chest @ way * ARM[side] - Vector(BONES[side + 'Hand'][0])), 0)
        out['pole.' + side + 'Hand'] = tuple(chest @ Vector(pose_['bend.' + side]))
    out = solve(BONES, out)
    out = {k: v for k, v in out.items() if '.' not in k}
    turns, _ = forward(out)
    hand = turns['RightForeArm'].inverted() @ pose_['grip']
    if hand.w < 0:
        hand = -hand
    # Most of the hand's roll comes out of the forearm, but none of a half turn, where it would jump to the other way round.
    axis = (Vector(BONES['RightHand'][0]) - Vector(BONES['RightForeArm'][0])).normalized()
    own = twist_about(hand, axis)
    own = 2 * math.atan2(Vector((own.x, own.y, own.z)).dot(axis), own.w)
    roll = Quaternion(axis, math.sin(own))
    out['RightForeArm'] = out['RightForeArm'] @ roll
    out['RightHand'] = roll.inverted() @ hand
    out['LeftHand'] = pose_['wrist']
    spread = pose_['open'][0]
    out |= CLOSED
    out |= {'LeftFingers': (0, -.45 * spread if spread > 0 else -.55 * spread, 0), 'LeftTips': (0, -.5 * spread if spread > 0 else -.9 * spread, 0),
            'LeftThumb': (0, (.4 if spread > 0 else .5) * spread, 0)}
    return out, hand


def eased(pose_, limit=1.0):
    """The pose with the blade rolled about its own length, no further than keeps the wrist within limit (radians)."""
    def strain(degrees):
        turned = {**pose_, 'grip': Quaternion((pose_['grip'] @ BLADE).normalized(), math.radians(degrees)) @ pose_['grip']}
        return max(limbs(turned)[1].angle - limit, 0) + .12 * abs(math.radians(degrees)), turned

    return min((strain(d) for d in range(-90, 91, 5)), key=lambda s: s[0])[1]


# --- Cloth ------------------------------------------------------------------------------------

def swing_of(turns, bone, end):
    """Degrees (radians) a leg bone points ahead of straight down, as the hips are turned."""
    line = turns[bone] @ (Vector(BONES[bone][1]) - Vector(BONES[bone][0]))
    rest = Vector(BONES[bone][1]) - Vector(BONES[bone][0])
    ahead = turns['Hips'] @ Vector((0, -1, 0))
    ahead = Vector((ahead.x, ahead.y, 0)).normalized()
    return math.atan2(line.dot(ahead), -line.z) - math.atan2(-rest.y, -rest.z)


def heading(turn):
    ahead = turn @ Vector((0, -1, 0))
    return math.atan2(ahead.x, -ahead.y)


def dress(out, trail=(0, 0, 0)):
    """Hangs the cloth: straight down however the hips lean, pushed out by the thighs, trailing behind the hips' own movement
    (trail: ahead, to his left, turn; radians) and laid on the ground where they are too low for it."""
    turns, heads = forward(out)
    hips = turns['Hips']
    upright = Quaternion((0, 0, 1), heading(hips))
    thigh = {side: swing_of(turns, side + 'UpLeg', side + 'Leg') for side, _ in SIDES}
    shin = {side: swing_of(turns, side + 'Leg', side + 'Foot') for side, _ in SIDES}
    ahead, aside, spin = trail
    push = max(0, *thigh.values())
    drag = max(0, *(-a for a in thigh.values()))
    calf = max(0, *(-a for a in shin.values()))
    # Turn about X: - swings what hangs down ahead (-Y).
    lay = {'FrontCloth': (-.85 * push - .5 * max(ahead, 0), -.25 * push + .35 * min(push, .6) - .8 * max(ahead, 0)),
           'BackCloth': (.85 * drag + .10 * calf - .5 * min(ahead, 0), .35 * calf - .8 * min(ahead, 0))}
    for name, (first, second) in lay.items():
        out[name] = hips.inverted() @ upright @ euler((first, -.5 * aside - .5 * spin, 0))
        out[name + '1'] = euler((second, -.7 * aside - .8 * spin, 0))
    for side, x in SIDES:
        leg = out[side + 'UpLeg']
        out[side + 'Skirt'] = Quaternion().slerp(leg, .88) @ euler((0, -.06 * x - .3 * aside, 0))
        # The hem falls back toward straight down.
        level_ = min(max(-thigh[side] * .55, -.7), .7)
        out[side + 'Skirt1'] = euler((-level_ - .5 * ahead, -.6 * aside - x * .5 * abs(spin), 0))
    # On the ground.
    for name in CLOTH:
        lower = name + '1'
        outward = {'FrontCloth': (-1, 0), 'BackCloth': (1, 0), 'LeftSkirt': (0, -1), 'RightSkirt': (0, 1)}[name]
        for bone, most in ((lower, 1.9), (name, 1.2)):
            start = out[bone] if isinstance(out[bone], Quaternion) else euler(out[bone])
            for k in range(41):
                more = most * k / 40
                out[bone] = start @ euler((outward[0] * more, outward[1] * more, 0))
                turns, heads = forward(out)
                hem = heads[lower] + turns[lower] @ (Vector(BONES[lower][1]) - Vector(BONES[lower][0]))
                if min(hem.z, heads[lower].z) > .035:
                    break
            else:
                continue
            break
    return out


def resolve(at, seconds=1 / 30):
    """pose(frame, frames) of build_enemy.py from one of poses. seconds: a frame's length."""
    late = max(1, round(.07 / seconds))

    def moving(frame, frames, loops):
        def hips(f):
            f = f % frames if loops else min(max(f, 0), frames)
            now = at(f, frames)
            return Vector(now['loc']), now['Hips'][2]
        (here, turn), (was, turned) = hips(frame), hips(frame - late)
        moved = (here - was) / (late * seconds)
        spin = (turn - turned) / (late * seconds)
        return tuple(max(min(v, .45), -.45) for v in (.55 * moved.y, -.8 * moved.x, .09 * spin))

    return lambda frame, frames, loops=False: dress(limbs(at(frame, frames))[0], moving(frame, frames, loops))


# --- Stances ----------------------------------------------------------------------------------

STAND = pose((-.36, -.34, -.80), (Vector((-.30, -1, -.30)), Vector((0, .25, -1))), pole=(-.9, 1, -.1), left=(.42, -.14, -.84), open=-.15,
             feet=((.015, -.045, 0, 0), (-.015, .045, 0, 0)), twist=-8, hips=-5, lean=3, up=-.014)
def carry(twist, hips, **more):
    """The sword on the right shoulder: its back lies there, clear of the horn, the point up behind him. As the shoulders
    turn, the arm swings half of it back about the shoulder, so that the blade does not go across behind his neck."""
    swing = math.radians(twist - 4) / 2
    arm, blade = Quaternion((0, 0, 1), -swing), Quaternion((0, 0, 1), swing)
    return pose(arm @ Vector((-.14, -.66, -.20)), (blade @ Vector((.10, .90, .37)), blade @ Vector((-.12, -.36, .93))), pole=(-.7, -.1, -1), open=-.1,
                twist=twist, hips=hips, lean=0, tilt=-2, **more)


# Left side on: the left foot and shoulder before the right ones, the face ahead (a little to his left: the horn keeps clear
# of the sword).
CARRY = carry(-28, -22, look=8, left=(.40, -.16, -.86), feet=((.005, -.13, 0, 0), (-.03, .10, 0, 0)), up=-.022, side=-.006)
# He walks squarer than he stands.
CARRY_WALK = carry(-10, -5, look=8, left=(.40, -.10, -.86), feet=((.01, -.03, 0, 0), (-.01, .03, 0, 0)), up=-.008, side=-.006)
STANCES = {'': STAND, '_shoulder': CARRY}


def moved(base, **more):
    """base with some channels moved by so much."""
    out = dict(base)
    for key, by in more.items():
        key = key.replace('__', '.')
        out[key] = tuple(a + b for a, b in zip(out[key], by))
    return out


def idle(stance):
    def at(frame, frames):
        p = 2 * math.pi * frame / frames
        w, late = math.sin(p), math.sin(p - .7)
        return moved(stance, loc=(0, 0, -.004 * (1 - math.cos(p))), Spine=(.012 * w, 0, 0), Chest=(-.022 * w, 0, .008 * late), Head=(.015 * w, 0, .03 * math.sin(p + 1)),
                     Neck=(.008 * w, 0, 0), at__Left=(.012 * late, -.015 * late, .012 * w), at__Right=(-.006 * w, -.004 * late, .010 * w), open=(.12 * late,))
    return at


def walk(stance):
    """A slow, heavy stride, the shoulders rolling over the planted foot; the sword arm hardly swings."""
    STRIDE, DUTY, LIFT = .27, .60, .055

    def foot(phase):
        phase %= 1
        if phase < DUTY:
            way = phase / DUTY
            # Heel down first, off over the toes.
            return 0, STRIDE * (way - .5), 0, -.22 * max(1 - way * 6, 0) + .30 * max(way * 5 - 4, 0)
        t = (phase - DUTY) / (1 - DUTY)
        swing = t * t * (3 - 2 * t)
        return 0, STRIDE * (.5 - swing), LIFT * math.sin(math.pi * t) ** .9, .55 * math.sin(math.pi * min(t * 1.25, 1)) + .30 * max(1 - t * 5, 0) - .22 * max(t * 5 - 4, 0)

    def at(frame, frames):
        phase = frame / frames
        p = 2 * math.pi * phase
        # The left foot comes down at phase 0 and carries him until .6.
        over = math.sin(p - .15)
        ahead = math.cos(p)
        carried = stance is CARRY_WALK
        arm = .35 if carried else .6
        left, right = foot(phase), foot(phase + .5)
        base = moved(stance, loc=(.020 * over, 0, -.022 + .012 * math.cos(2 * p + 2.2)), Hips=(.035, .035 * over, -.10 * ahead), Spine=(.03, -.02 * over, .09 * ahead),
                     Chest=(.03, -.03 * over, .10 * ahead), Neck=(-.045, .01 * over, -.05 * ahead), Head=(-.045, 0, -.04 * ahead),
                     at__Left=(.02, .30 * ahead, .06 * abs(ahead)), at__Right=(0, -.10 * arm * ahead, .02 * arm * math.sin(2 * p)))
        # Balls and heels: the ankle rises as the foot tips.
        for name, (x, y, z, pitch) in (('LeftFoot', left), ('RightFoot', right)):
            rest = stance['foot.' + name]
            tip = .18 * math.sin(max(pitch, 0)) if z < 1e-6 else .0
            heel = .03 * math.sin(max(-pitch, 0))
            base['foot.' + name] = (rest[0] * .5, y, z + tip + heel, pitch)
        return base
    return at


# --- Attacks: (seconds, pose[, ease into it]) -------------------------------------------------

LEFT_IN = (.02, -.15, 0, 0)
RIGHT_BACK = (-.015, .06, 0, 0)

# The flat cut: wound up over the right hip, across the front at a man's height with a step of the left foot, to the left.
CUT_WIND = pose((-.68, .28, -.34), level(140, .10), left=(.10, -.62, -.42), pole=(-.6, .6, -1), feet=((.01, -.07, .03, -.1), RIGHT_BACK), twist=-46, hips=-24, lean=4, tilt=-3,
                back=.035, side=-.02, up=-.045, open=.3)
CUT_HANG = pose((-.66, .38, -.30), level(158, .12), left=(.06, -.68, -.36), pole=(-.6, .6, -1), feet=((.01, -.09, .045, -.1), RIGHT_BACK), twist=-54, hips=-28, lean=3, tilt=-4,
                back=.045, side=-.025, up=-.05, open=.4)
CUT_SIDE = pose((-.82, -.28, -.40), level(84, -.08), left=(.30, -.45, -.62), pole=(-.6, .7, -.8), feet=(LEFT_IN, RIGHT_BACK), twist=-24, hips=-8, lean=12, back=-.03, up=-.075, open=.4)
CUT_FRONT = pose((-.40, -.80, -.38), level(18, -.20), left=(.55, -.02, -.70), pole=(-1, .5, -.5), feet=(LEFT_IN, RIGHT_BACK), twist=8, hips=8, lean=17, back=-.065, up=-.085, open=.4)
CUT_THROUGH = pose((.12, -.80, -.42), level(-50, -.18), left=(.60, .22, -.64), pole=(-1, -.1, -.4), feet=(LEFT_IN, (-.015, .06, .017, .10)), twist=34, hips=20, lean=17, back=-.075, up=-.085,
                   side=.01, open=.4)
CUT_END = pose((.34, -.60, -.46), level(-104, -.06), left=(.56, .34, -.60), pole=(-1, -.4, -.3), feet=(LEFT_IN, (-.015, .06, .022, .14)), twist=46, hips=25, lean=15, back=-.075, up=-.08,
               side=.015, open=.3)
CUT_REST = pose((.34, -.56, -.50), level(-112, -.06), left=(.54, .32, -.62), pole=(-1, -.4, -.3), feet=(LEFT_IN, (-.015, .06, .022, .14)), twist=48, hips=25, lean=14, back=-.07, up=-.078,
                side=.015, open=.2)
CUT = [(.30, CUT_WIND), (.42, CUT_HANG, 'out'), (.485, CUT_SIDE, 'in'), (.525, CUT_FRONT, 'line'), (.565, CUT_THROUGH, 'line'), (.62, CUT_END, 'out')]
CUT_BACK = pose((-.10, -.66, -.56), (Vector((-.1, -1, .05)), Vector((0, 0, -1))), feet=((.02, -.09, .03, 0), RIGHT_BACK), twist=10, hips=6, lean=8, back=-.02, up=-.045)
ATTACK = [*CUT, (.80, CUT_REST), (1.02, CUT_BACK), (1.30, None)]

# The second cut: the blade turned over beside the left hip and thrown back across, the right foot stepping through.
RIGHT_IN = (-.01, -.21, 0, 0)
LEFT_STAYS = (.02, -.13, 0, 0)
BACK_WIND = pose((.36, -.58, -.34), level(-138, .12, True), left=(.50, .36, -.60), pole=(-1, -.4, -.3), feet=(LEFT_STAYS, (-.015, .03, .02, .15)), twist=56, hips=30, lean=14, back=-.06, up=-.095,
                 side=.025, open=.3)
BACK_SIDE = pose((.20, -.80, -.34), level(-70, -.12, True), left=(.55, .15, -.66), pole=(-1, 0, -.4), feet=(LEFT_STAYS, (-.01, -.10, .035, .05)), twist=30, hips=14, lean=16, back=-.10, up=-.09, open=.4)
BACK_FRONT = pose((-.34, -.86, -.30), level(-6, -.20, True), left=(.45, -.10, -.76), pole=(-1, .5, -.5), feet=(LEFT_STAYS, RIGHT_IN), twist=0, hips=-6, lean=17, back=-.13, up=-.09, open=.4)
BACK_THROUGH = pose((-.82, -.40, -.32), level(66, -.10, True), left=(.32, -.42, -.70), pole=(-.6, .7, -.8), feet=((.02, -.13, .017, .1), RIGHT_IN), twist=-28, hips=-20, lean=13, back=-.14, up=-.085,
                    open=.4)
BACK_END = pose((-.86, .02, -.26), level(116, .04, True), left=(.20, -.56, -.58), pole=(-.6, .6, -1), feet=((.02, -.13, .022, .14), RIGHT_IN), twist=-44, hips=-28, lean=10, back=-.14, up=-.08, tilt=-2,
                open=.3)
BACK_REST = pose((-.86, .06, -.30), level(122, .03, True), left=(.20, -.54, -.60), pole=(-.6, .6, -1), feet=((.02, -.13, .022, .14), RIGHT_IN), twist=-46, hips=-28, lean=9, back=-.135, up=-.08, tilt=-2,
                 open=.2)
BACK_HOME = pose((-.62, -.42, -.52), level(45, .0, True), feet=((.02, -.09, 0, 0), (-.01, -.05, .035, .1)), twist=-18, hips=-12, lean=6, back=-.05, up=-.04)
SWEEP = [*CUT, (.70, CUT_REST), (.84, BACK_WIND), (.90, BACK_SIDE, 'in'), (.94, BACK_FRONT, 'line'), (.98, BACK_THROUGH, 'line'), (1.04, BACK_END, 'out'), (1.24, BACK_REST),
         (1.46, BACK_HOME), (1.74, None)]


# The thrusts: two quick ones off the drawn-back shoulder, then drawn right back and a long lunge.
def draw(depth=0., left_foot=(.01, -.05, 0, 0), more=0.):
    return pose((-.42, .36 + .08 * more, -.46), (Vector((.06, -1, -.10)), Vector((0, .1, -1))), left=(.12, -.74, -.36), pole=(-.5, 1, .1), feet=(left_foot, RIGHT_BACK), twist=-38 - 12 * more, hips=-18 - 6 * more,
                lean=6 + 2 * more, back=.03 - depth, side=-.015, up=-.05 - .03 * more, open=.4)


def jab(height, depth, tip, left_foot, twist=30, lean=16, up=-.06, right_foot=(-.015, .06, .022, .14)):
    return pose((.06, -.94, height), (Vector((.10, -1, tip)), Vector((0, tip, -1))), left=(.52, .36, -.66), pole=(-1, .2, -.7), feet=(left_foot, right_foot), twist=twist, hips=twist * .5, lean=lean,
                back=-depth, up=up, open=.2)


STAB_1 = jab(-.34, .055, -.34, (.02, -.12, 0, 0))
STAB_2 = jab(-.18, .075, -.26, (.02, -.12, 0, 0), 34)
COIL = draw(-.02, (.01, -.08, .05, -.1), 1.)
LUNGE = jab(-.36, .19, -.22, (.03, -.31, 0, 0), 42, 24, -.125, (-.015, .06, .064, .55))
LUNGE_REST = jab(-.38, .195, -.23, (.03, -.31, 0, 0), 44, 25, -.13, (-.015, .06, .064, .55))
LUNGE_HOME = pose((-.36, -.50, -.60), (Vector((-.05, -1, -.1)), Vector((0, .1, -1))), feet=((.02, -.17, .04, -.05), RIGHT_BACK), twist=2, hips=0, lean=10, back=-.06, up=-.055)
THRUST = [(.24, draw()), (.27, draw(), 'line'), (.345, STAB_1), (.40, STAB_1), (.50, draw(.03, (.02, -.12, 0, 0))), (.575, STAB_2), (.63, STAB_2), (.82, COIL), (.90, COIL),
          (.985, LUNGE), (1.24, LUNGE_REST, 'out'), (1.46, LUNGE_HOME), (1.74, None)]

# The first skill: folded up over the sword, then thrown open, the chest out, both arms flung aside, roaring.
GATHER = pose((.10, -.62, -.46), (Vector((.85, -.35, .30)), Vector((.1, -.6, -.8))), left=(-.05, -.62, -.52), left_pole=(1, .3, -.4), pole=(-1, .3, -.4), feet=((.02, -.05, 0, 0), (-.02, .05, 0, 0)),
              twist=-6, hips=-3, lean=30, gaze=-18, back=.02, up=-.095, open=-.8)
GATHER_DEEP = pose((.14, -.58, -.48), (Vector((.88, -.30, .28)), Vector((.1, -.6, -.8))), left=(-.08, -.58, -.54), left_pole=(1, .3, -.4), pole=(-1, .3, -.4), feet=((.02, -.05, 0, 0), (-.02, .05, 0, 0)),
                   twist=-9, hips=-4, lean=36, gaze=-22, back=.025, up=-.115, open=-1)
OPENING = pose((-.60, -.66, -.20), (Vector((-.45, -.75, .45)), Vector((-.2, -.5, -.85))), left=(.66, -.56, -.24), left_pole=(.8, .6, -.7), pole=(-.8, .6, -.7), feet=((.03, -.06, .02, 0), (-.03, .05, 0, 0)),
               lean=6, gaze=4, up=-.05, open=.5)
ROAR = pose((-.90, -.10, .10), (Vector((-.62, -.10, .80)), Vector((-.75, -.25, -.55))), left=(.92, -.08, .06), left_pole=(.2, .6, -1), pole=(-.2, .6, -1), feet=((.045, -.07, 0, 0), (-.045, .05, 0, 0)),
            twist=5, hips=3, lean=-13, gaze=17, back=-.012, up=-.022, open=1, wrist=(-.35, 0, 0))
ROAR_PEAK = pose((-.92, -.02, .18), (Vector((-.66, -.02, .80)), Vector((-.75, -.15, -.6))), left=(.94, 0, .14), left_pole=(.2, .6, -1), pole=(-.2, .6, -1), feet=((.045, -.07, 0, 0), (-.045, .05, 0, 0)),
                 twist=6, hips=3, lean=-17, gaze=22, back=-.012, up=-.014, open=1.1, wrist=(-.45, 0, 0))
# The second one: the sword torn up out of a low coil and held aloft.
LOW = pose((.10, -.55, -.66), (Vector((.72, .40, -.12)), Vector((.3, -.4, -.9))), left=(.42, -.10, -.80), pole=(-1, .3, -.2), feet=((.02, -.05, 0, 0), (-.02, .05, 0, 0)), twist=24, hips=10, lean=22, gaze=-10,
           back=.01, up=-.085, open=-.7)
LOW_DEEP = pose((.14, -.50, -.68), (Vector((.70, .52, -.08)), Vector((.3, -.4, -.9))), left=(.44, -.06, -.80), pole=(-1, .3, -.2), feet=((.02, -.05, 0, 0), (-.02, .05, 0, 0)), twist=30, hips=13, lean=27, gaze=-14,
                back=.012, up=-.105, open=-1)
TEAR = pose((-.16, -.94, -.02), (Vector((.42, -.80, .42)), Vector((.0, -.5, .85))), left=(.55, -.06, -.74), pole=(-1, .3, -.5), feet=((.03, -.06, .01, 0), (-.03, .05, 0, 0)), twist=8, hips=3, lean=8, gaze=4, up=-.05,
            open=-.5)
ALOFT = pose((-.44, -.34, .80), (Vector((.02, -.06, 1)), Vector((.3, -1, 0))), left=(.62, -.10, -.66), pole=(-1, -.3, -.1), feet=((.04, -.06, 0, 0), (-.04, .05, 0, 0)), twist=-10, hips=-4, lean=-8, gaze=20,
             up=-.022, open=-1)
ALOFT_PEAK = pose((-.42, -.28, .85), (Vector((.04, .02, 1)), Vector((.3, -1, 0))), left=(.64, -.06, -.66), pole=(-1, -.3, -.1), feet=((.04, -.06, 0, 0), (-.04, .05, 0, 0)), twist=-12, hips=-5, lean=-11, gaze=25,
                  up=-.012, open=-1)
SKILL_DOWN = pose((-.50, -.60, -.34), (Vector((-.18, -.9, .40)), Vector((0, -.4, -1))), feet=((.03, -.055, 0, 0), (-.03, .05, 0, 0)), lean=4, up=-.03)


def quiver(held, start, end, shake, step_=.05):
    """held from start to end, the chest shaking by shake (radians), dying away, the breath let out."""
    count = math.ceil((end - start) / step_)
    keys = []
    for i in range(1, count + 1):
        way = i / count
        by = shake * (1 - way) * (1 if i % 2 else -1)
        keys.append((start + (end - start) * way, moved(held, loc=(0, 0, -.018 * way), Chest=(by, 0, -.5 * by), Head=(-.6 * by, 0, .4 * by)), 'line'))
    return keys


SKILL = [(.32, GATHER, 'out'), (.58, GATHER_DEEP), (.63, OPENING, 'in'), (.69, ROAR, 'line'), (.80, ROAR_PEAK, 'out'), (.92, ROAR), *quiver(ROAR, .92, 1.62, .035), (1.88, SKILL_DOWN), (2.16, None)]
SKILL2 = [(.32, LOW, 'out'), (.58, LOW_DEEP), (.64, TEAR, 'in'), (.71, ALOFT, 'line'), (.82, ALOFT_PEAK, 'out'), (.94, ALOFT), *quiver(ALOFT, .94, 1.62, .022), (1.88, SKILL_DOWN), (2.16, None)]

# Behind the flat of the blade, the left claw set against its back.
GUARD = pose((-.18, -.68, -.22), (Vector((.93, -.16, .34)), Vector((0, -.5, .85))), left=(-.05, -.76, .02), left_pole=(1, .1, -.7), pole=(-1, .1, -.8), feet=((.02, -.09, 0, 0), (-.02, .07, 0, 0)), twist=-6, hips=-4,
             lean=9, up=-.065, back=.02, open=.5, wrist=(-.7, 0, 0))
HIT = pose((-.62, -.16, -.62), (Vector((-.65, -.75, -.05)), Vector((0, .1, -1))), left=(.66, -.20, -.50), feet=((.01, -.05, 0, 0), (-.02, .09, 0, 0)), twist=16, hips=8, lean=-13, gaze=2, tilt=4, back=.045, up=-.03, open=.8)
# Falling: he reels, the knees give, he drops onto them and folds up over the sword.
REEL = pose((-.66, -.10, -.60), (Vector((-.55, -.80, .0)), Vector((0, .1, -1))), left=(.66, -.10, -.52), feet=((.01, -.05, 0, 0), (-.02, .08, 0, 0)), twist=8, hips=4, lean=-15, gaze=24, back=.035, up=-.02, open=.9)
BUCKLE = pose((-.50, -.30, -.72), (Vector((-.40, -.95, .06)), Vector((0, .1, -1))), left=(.48, -.24, -.74), feet=((.01, -.02, 0, 0), (-.02, .06, 0, 0)), twist=4, hips=2, lean=10, gaze=0, back=.02, up=-.115, open=.4)
_knees = ((.01, .165, .066, 1.15), (-.01, .175, .066, 1.15))
KNEEL = pose((-.48, -.34, -.66), (Vector((-.35, -.98, -.26)), Vector((0, .1, -1))), left=(.46, -.30, -.72), feet=_knees, twist=2, hips=0, lean=16, gaze=-8, back=-.01, up=-.215, open=.2)
SLUMP = pose((-.36, -.52, -.66), (Vector((-.30, -1, -.17)), Vector((-.5, .1, -1))), left=(.34, -.52, -.60), feet=_knees, twist=5, hips=0, tilt=3, lean=46, gaze=-50, back=.03, up=-.225, open=.1)
SLUMP_BOUNCE = pose((-.36, -.50, -.68), (Vector((-.30, -1, -.16)), Vector((-.5, .1, -1))), left=(.34, -.50, -.62), feet=_knees, twist=5, hips=0, tilt=3, lean=42, gaze=-42, back=.03, up=-.218, open=.1)
DEATH = [(.34, REEL, 'out'), (.62, REEL), (1.05, BUCKLE), (1.40, KNEEL, 'in'), (1.72, KNEEL), (2.15, SLUMP, 'in'), (2.26, SLUMP_BOUNCE, 'out'), (2.40, SLUMP, 'in'), (2.85, SLUMP)]

# --- Clips ------------------------------------------------------------------------------------

# The blows are keyed finer than the 30 a second of a file; build_enemy.py (FINE) brings them back to their own pace.
FINE_FPS = 120
FAST = []
CLIPS = []


# How far behind where the clip's keys say a blow is struck from CARRY, so that the right foot stays where it stands.
BEHIND = CARRY['foot.RightFoot'][1] - RIGHT_BACK[1]


def stepping(keys):
    """The keys of a blow, from CARRY."""
    out = [(time, moved(key, loc=(0, BEHIND, 0), foot__LeftFoot=(0, BEHIND, 0, 0), foot__RightFoot=(0, BEHIND, 0, 0)), *ease) for time, key, *ease in keys[:-1]]
    # Back again, one foot at a time: the right one first where it has stepped ahead.
    time, key, *ease = out[-1]
    last = out[-2][1]
    first, waits = ('Left', 'Right') if last['foot.RightFoot'][1] > CARRY['foot.RightFoot'][1] - .05 else ('Right', 'Left')
    home = {**key, f'foot.{first}Foot': CARRY[f'foot.{first}Foot'], f'foot.{waits}Foot': (*last[f'foot.{waits}Foot'][:2], 0, 0),
            'loc': tuple((a + b) / 2 for a, b in zip(key['loc'], CARRY['loc']))}
    out[-1] = (time, home, *ease)
    return out + [keys[-1]]


def braced(keys):
    """The keys of what is done on the spot, from CARRY: the feet stay as they stand."""
    return [(time, key and {**key, 'foot.LeftFoot': CARRY['foot.LeftFoot'], 'foot.RightFoot': CARRY['foot.RightFoot']}, *ease) for time, key, *ease in keys]


def falling(keys):
    """The keys of death, from CARRY: braced till he goes down, then the left knee lands before the right."""
    out = braced(keys)
    for k in range(3, len(keys)):
        time, key, *ease = keys[k]
        out[k] = (time, moved(key, foot__LeftFoot=(0, -.09, 0, 0), foot__RightFoot=(0, .03, 0, 0)), *ease)
    return out


def lifted(ready):
    """track() of the keys, a foot that goes far from one of them to the next stepping there, not sliding."""
    def at(frame):
        now = track(ready, frame)
        for (start, before, *_), (end, after, *_) in zip(ready, ready[1:]):
            if not start < frame < end:
                continue
            for foot in ('foot.LeftFoot', 'foot.RightFoot'):
                a, b, here = (Vector(p[foot][:2]) for p in (before, after, now))
                far = (b - a).length
                if far > .08 and after[foot][3] < 1:
                    way = min((here - a).length / far, 1)
                    now[foot] = (*now[foot][:2], now[foot][2] + min(.30 * far, .07) * 4 * way * (1 - way), now[foot][3])
        return now
    return at


def add(name, keys, fps, carried):
    """Keys in seconds; a pose left out is the stance the clip is for, which every clip starts from. carried: what makes them
    the keys for the shoulder stance."""
    for suffix, stance in STANCES.items():
        own = carried(keys) if suffix else keys
        ready = [(0, stance)] + [(round(k[0] * fps), stance if k[1] is None else eased(k[1]), *k[2:]) for k in own]
        at = lifted(ready) if suffix else lambda f, ready=ready: track(ready, f)
        made = resolve(lambda f, n, at=at: at(f), 1 / fps)
        CLIPS.append((name + suffix, ready[-1][0], False, made))
        if fps == FINE_FPS:
            FAST.append(name + suffix)


for _suffix, _stance in STANCES.items():
    CLIPS.append(('idle' + _suffix, 108, True, lambda f, n, made=resolve(idle(_stance)): made(f, n, True)))
    CLIPS.append(('walk' + _suffix, 40, True, lambda f, n, made=resolve(walk(CARRY_WALK if _suffix else _stance)): made(f, n, True)))
for _name, _keys in (('attack', ATTACK), ('attack_sweep', SWEEP), ('attack_thrust', THRUST), ('attack_skill', SKILL), ('attack_skill2', SKILL2)):
    add(_name, _keys, FINE_FPS, braced if 'skill' in _name else stepping)
add('guard', [(.27, GUARD, 'out'), (1., moved(GUARD, loc=(0, 0, -.006), Chest=(.012, 0, 0)))], 30, braced)
add('hit', [(.13, HIT, 'out'), (.60, None)], 30, braced)
add('death', DEATH, 30, falling)
