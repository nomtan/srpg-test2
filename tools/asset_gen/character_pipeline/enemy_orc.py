"""The orcs: one skeleton, one set of rules for the skin and one set of clips for every body in BODIES, for build_enemy.py
(--id orc_mage, orc_warrior1 .. orc_warrior4).

Each body comes from a turnaround of four drawings in the same A-pose (assets/characters/tripo/enemy/<id>/model.glb), one unit
tall, arms hanging away from the trunk, the hands half closed so that a handle fits through them. Another orc is one more
entry in BODIES: where its joints are, how wide the gap between arm and trunk is, and what it wears. The clips are written for
arms of one length (ARM); resolve() carries them over to the body's own, so a broad one does the same as a stocky one.

They face -Y, their right side is -X. pose() says how far the wrists are from their places in front of the shoulders, which
way the weapon points and where the feet stand; resolve() turns that into turns of the bones and lets the cloth follow.
"""
import math

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

from enemy_boar import gait
from enemy_ik import euler, solve, track, turn_between
from enemy_orc_face import draw_on
from enemy_orc_weapons import WEAPONS, lighten

FACES = 32000
SIDES = (('Left', 1), ('Right', -1))

# Joints as (distance from the middle, depth, height), the right arm and leg being the mirror of the left. grip: the middle of what the
# hand closes round. gap: (height, distance from the middle) of the line between arm and trunk. head: half its width, and
# the height from which on all is head, ears and all. pads: from which height up what sits on the shoulders is stiff. cape: whether a
# cloak hangs down the back. belt: its height. face: see enemy_orc_face.py. hips: the height of the hip joints.
# carry: how much further up the fist goes to lay the weapon on the shoulder.
BODIES = {
    'orc_mage': {'shoulder': (.188, .012, .569), 'elbow': (.234, .032, .479), 'wrist': (.307, -.010, .390), 'grip': (.316, -.043, .321),
                 'hips': .30, 'knee': (.109, -.020, .180), 'ankle': (.109, .002, .071), 'toe': -.075, 'belt': .37, 'neck': .585, 'chin': .628, 'head': (.197, .725),
                 'gap': ((.30, .275), (.36, .237), (.40, .205), (.44, .182), (.48, .165), (.56, .150)), 'pads': .535, 'cape': True,
                 'face': {'eye': (.0747, .783), 'mouth': .707, 'tusk': (.0622, .700), 'middle': .0009}, 'weapon': 'staff', 'mage': True, 'carry': 0},
    'orc_warrior1': {'shoulder': (.188, .045, .553), 'elbow': (.242, .062, .453), 'wrist': (.287, .025, .364), 'grip': (.277, 0, .298),
                     'hips': .30, 'knee': (.107, -.012, .175), 'ankle': (.107, .025, .055), 'toe': -.07, 'belt': .35, 'neck': .575, 'chin': .610, 'head': (.172, .705),
                     'gap': ((.24, .240), (.32, .210), (.36, .216), (.40, .190), (.44, .172), (.48, .165), (.56, .150)), 'pads': .530, 'cape': False,
                     'face': {'eye': (.0854, .754), 'mouth': .680, 'tusk': (.0535, .674), 'middle': .0005}, 'weapon': 'hammer', 'mage': False, 'carry': .03},
    'orc_warrior2': {'shoulder': (.172, .055, .559), 'elbow': (.232, .078, .443), 'wrist': (.277, .027, .350), 'grip': (.268, .002, .291),
                     'hips': .30, 'knee': (.114, .005, .181), 'ankle': (.114, .040, .057), 'toe': -.045, 'belt': .345, 'neck': .590, 'chin': .628, 'head': (.160, .700),
                     'gap': ((.24, .225), (.32, .201), (.36, .200), (.40, .180), (.44, .177), (.48, .160), (.56, .145)), 'pads': None, 'cape': False,
                     'face': {'eye': (.0845, .793), 'mouth': .7085, 'tusk': (.0631, .704), 'middle': .0005}, 'weapon': 'club', 'mage': False, 'carry': 0},
    'orc_warrior3': {'shoulder': (.188, .005, .565), 'elbow': (.234, .027, .455), 'wrist': (.283, -.020, .356), 'grip': (.292, -.033, .310),
                     'hips': .30, 'knee': (.106, -.040, .167), 'ankle': (.106, -.005, .057), 'toe': -.09, 'belt': .36, 'neck': .580, 'chin': .614, 'head': (.165, .700),
                     'gap': ((.24, .250), (.32, .216), (.36, .210), (.40, .195), (.44, .178), (.48, .165), (.56, .150)), 'pads': .535, 'cape': True,
                     'face': {'eye': (.0747, .7605), 'mouth': .689, 'tusk': (.0603, .683), 'middle': 0}, 'weapon': 'axe', 'mage': False, 'carry': .02},
    # A build of its own: a small head low between broad shoulders, long heavy arms.
    'orc_warrior4': {'shoulder': (.222, .053, .662), 'elbow': (.297, .084, .523), 'wrist': (.337, .022, .384), 'grip': (.3155, -.030, .319),
                     'hips': .33, 'knee': (.120, -.008, .195), 'ankle': (.120, .040, .059), 'toe': -.06, 'belt': .41, 'neck': .700, 'chin': .742, 'head': (.108, .795),
                     'gap': ((.26, .255), (.34, .231), (.42, .219), (.46, .210), (.50, .201), (.54, .190), (.62, .180)), 'pads': None, 'cape': False,
                     'face': {'eye': (.0506, .854), 'mouth': .8006, 'tusk': (.0455, .796), 'middle': 0}, 'weapon': 'hammer', 'mage': False, 'carry': .015},
}


def bones_of(body):
    hips, belt, neck, chin = body['hips'], body['belt'], body['neck'], body['chin']
    depth = .01
    waist = belt + .02
    chest = (waist + neck) / 2 - .01
    bones = {
        'Root': ((0, 0, 0), (0, 0, .15), None, None),
        'Hips': ((0, depth, hips), (0, depth, waist), 'Root', .1),
        'Spine': ((0, depth, waist), (0, depth, chest), 'Hips', .1),
        'Chest': ((0, depth, chest), (0, depth, neck), 'Spine', .1),
        'Neck': ((0, depth, neck), (0, depth, chin), 'Chest', .05),
        'Head': ((0, depth, chin), (0, depth, .97), 'Neck', .2),
        'FrontCloth': ((0, -.11, belt - .03), (0, -.11, .12), 'Hips', 0),
        'BackCloth': ((0, .07, belt - .03), (0, .08, .17), 'Hips', 0),
        # A cloak: its upper half, then its hem in the middle and at both sides.
        'Cape': ((0, .11, neck - .01), (0, .14, .38), 'Chest', 0),
        'CapeHem': ((0, .14, .38), (0, .19, .14), 'Cape', 0),
    }
    for side, x in SIDES:
        at = {k: (x * body[k][0], *body[k][1:]) for k in ('shoulder', 'elbow', 'wrist', 'grip', 'knee', 'ankle')}
        hip = (x * (body['knee'][0] - .004), .012, hips)
        tip = tuple(Vector(at['grip']) * 1.35 - Vector(at['wrist']) * .35)
        bones.update({
            side + 'Shoulder': ((x * .07, at['shoulder'][1], at['shoulder'][2] + .01), at['shoulder'], 'Chest', .05),
            side + 'Arm': (at['shoulder'], at['elbow'], side + 'Shoulder', .05),
            side + 'ForeArm': (at['elbow'], at['wrist'], side + 'Arm', .05),
            side + 'Hand': (at['wrist'], tip, side + 'ForeArm', .05),
            side + 'UpLeg': (hip, at['knee'], 'Hips', .05),
            side + 'Leg': (at['knee'], at['ankle'], side + 'UpLeg', .05),
            side + 'Foot': (at['ankle'], (at['ankle'][0] + x * .01, body['toe'], .02), side + 'Leg', .04),
            side + 'Skirt': ((x * .13, 0, belt - .03), (x * .17, 0, .17), 'Hips', 0),
            side + 'Cape': ((x * .20, .09, .38), (x * .27, .12, .15), 'Cape', 0),
        })
    return bones


# The fist's frame at rest: the weapon's head points ahead, its front down along the hand. With the forearm raised it stands up and looks ahead.
REST_AXES = ((1, 0, 0), (0, -1, 0), (0, 0, -1))


def held_by(body):
    """What build_enemy.py puts in the right hand, and where."""
    x, y, z = body['grip']
    return WEAPONS[body['weapon']] | {'bone': 'RightHand', 'origin': (-x, y, z), 'axes': REST_AXES}


def clean(body):
    def run(mesh):
        lighten(mesh, FACES)
        # The source looks along +X.
        mesh.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'Z'))
        draw_on(mesh, body['face'])
    return run


# --- Skin -------------------------------------------------------------------------------------

def step(a, b, value):
    t = np.clip((value - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weights_of(body):
    bones = bones_of(body)
    return lambda mesh, co, names, _: weights(body, bones, co, names)


def weights(body, bones, co, names):
    """By place: nearness to the bones would hang the chin on the chest and the hands on the skirt."""
    index = {name: k for k, name in enumerate(names)}
    x, y, z = co.T
    out_x = np.abs(x)
    w = np.zeros((len(co), len(names)))

    def over(rows, shares):
        """rows take these shares instead of what they have."""
        w[rows] = 0
        for name, share in shares.items():
            w[rows, index[name]] += (share if np.ndim(share) else np.full(len(co), share))[rows]

    belt, waist, chest_at = body['belt'], bones['Spine'][0][2], bones['Chest'][0][2]
    spine, chest = step(waist - .03, waist + .03, z), step(chest_at - .03, chest_at + .03, z)
    left = step(-.03, .03, x)
    # Toward the arms the chest goes with the shoulders.
    gap = np.interp(z, *np.array(body['gap']).T)
    pit = body['gap'][-2][0]
    over(np.ones(len(co), bool), {'Hips': 1 - spine, 'Spine': spine * (1 - chest), 'Chest': chest})
    # What hangs below the belt, by quarters.
    hang = 1 - step(.19, belt - .04, z)
    middle = 1 - step(.05, .11, out_x)
    over(z < belt - .04, {'Hips': 1 - hang, 'FrontCloth': hang * middle * (y < 0), 'BackCloth': hang * middle * (y >= 0),
                          'LeftSkirt': hang * (1 - middle) * left, 'RightSkirt': hang * (1 - middle) * (1 - left)})
    cloak = np.zeros(len(co), bool)
    if body['cape']:
        back = np.interp(z, (.15, .40, body['neck']), (.095, .095, .115))
        behind = np.interp(z, (.20, .30, .36, .46, .50), (-.02, .02, .052, .082, .12))
        cloak = (z < body['neck'] + .01) & (z > .09) & ((y > back) | (out_x > .185) & (y > behind) & (z < .50) | (out_x > .205) & (z < .25))
        # Not the hand that hangs before it.
        cloak &= ~((out_x > np.interp(z, *np.array(body['gap']).T)) & (y < body['grip'][1] + .078) & (z > .20))
        top, hem = step(.47, body['neck'], z), 1 - step(.27, .42, z)
        aside = step(.07, .19, out_x)
        over(cloak, {'Chest': top, 'Cape': (1 - top) * (1 - hem), 'CapeHem': hem * (1 - aside), 'LeftCape': hem * aside * left, 'RightCape': hem * aside * (1 - left)})
    fixed = np.zeros(len(co), bool)
    knee, ankle = np.array(body['knee']), np.array(body['ankle'])
    axis_y = np.interp(z, (ankle[2], knee[2], body['hips']), (ankle[1] - .025, knee[1], .01))
    leg = (np.hypot(out_x - knee[0], y - axis_y) < np.interp(z, (.16, .24), (.076, .060))) & (z < .25) | (z < .105)
    leg &= ~cloak
    for side, sign in SIDES:
        own = sign * x > 0
        foot = 1 - step(ankle[2] - .012, ankle[2] + .028, z)
        bent = step(knee[2] - .03, knee[2] + .025, z)
        over(own & leg, {side + 'Foot': foot, side + 'Leg': (1 - foot) * (1 - bent), side + 'UpLeg': (1 - foot) * bent})
        shoulder, elbow, wrist, tip = (np.array(bones[side + b][e]) for b, e in (('Arm', 0), ('ForeArm', 0), ('Hand', 0), ('Hand', 1)))
        upper, lower = (elbow - shoulder) / np.linalg.norm(elbow - shoulder), (wrist - elbow) / np.linalg.norm(wrist - elbow)
        # Along the arm: out of the shoulder, past the elbow, past the wrist.
        half = np.where(z > pit, .022, .004)
        across = step(gap - half, gap + half, out_x)
        arm = own & (across > 0) & ~cloak & (z < shoulder[2] + .12) & (out_x > .12)
        root = across * step(-.045, .035, (co - shoulder) @ upper)
        fold = step(-.028, .028, (co - elbow) @ ((upper + lower) / np.linalg.norm(upper + lower)))
        on_hand = step(-.008, .016, (co - wrist) @ ((lower + (tip - wrist) / np.linalg.norm(tip - wrist)) / 2))
        girdle = step(.09, .17, out_x) * step(pit - .02, pit + .05, z)
        over(own & ~cloak & ~arm & (z > pit - .02) & (out_x > .09), {'Chest': 1 - girdle, side + 'Shoulder': girdle})
        over(arm, {'Chest': (1 - root) * (1 - girdle), side + 'Shoulder': (1 - root) * girdle, side + 'Arm': root * (1 - fold),
                   side + 'ForeArm': root * fold * (1 - on_hand), side + 'Hand': root * fold * on_hand})
        fixed |= arm & (on_hand > .99)
        if body['pads']:
            pad = own & (out_x > .115) & (z > body['pads']) & ~(cloak & (out_x < .15))
            share = step(.11, .16, out_x)
            # They lift a little with the arm.
            over(pad, {'Chest': 1 - share, side + 'Shoulder': share * .8, side + 'Arm': share * .2})
    # The head down to the chin, which hangs before the chest; what stands beside it on the shoulders is not head.
    wide, clear = body['head']
    chin = body['chin']
    head = step(chin - .025, chin + .022, np.where(y < -.085, z + .030, z))
    share = np.where((out_x < wide) | (z > clear), head, 0)
    w *= (1 - share)[:, None]
    w[:, index['Head']] += share
    fixed |= share > .999
    # Evened out, so that nothing tears; hard things keep theirs.
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, .013)] for p in co]
    hard = w.copy()
    # Not across from the arms to the trunk they hang beside, nor from the legs to the cloth round them.
    limb = np.zeros(len(co), int)
    for k, side in enumerate(('Left', 'Right')):
        limb[hard[:, [index[side + b] for b in ('ForeArm', 'Hand')]].sum(1) > .5] = 1 + k
        limb[hard[:, [index[side + b] for b in ('UpLeg', 'Leg', 'Foot')]].sum(1) > .5] = 3 + k
    low = z < pit - .03
    near = [[j for j in n if limb[j] == limb[i]] if low[i] else n for i, n in enumerate(near)]
    for _ in range(3):
        w = np.array([w[n].mean(0) for n in near])
        w[fixed] = hard[fixed]
    print('Skin: head', int((share > .99).sum()), 'legs', int(leg.sum()), 'cloak', int(cloak.sum()), 'fixed', int(fixed.sum()))
    return w


# --- Poses ------------------------------------------------------------------------------------

# The arm the clips are written for: where its wrist is at the pose's zero, from the shoulder, outward, ahead and up; its length.
ARM, ARM_LENGTH = (.085, -.135, -.070), .2233
# A warrior's empty hand hangs at his side instead.
HANGING = (.062, -.045, -.178)
STAFF_AXIS = Vector((-.105, 0, 1)).normalized()
UPRIGHT = (-.105, 0, 1)
STILL = ((0, 0, 0, 0), (0, 0, 0, 0))


def aim(direction, roll=0.):
    """The turn of the fist that points the staff that way; roll: degrees about its own length."""
    d = Vector(direction).normalized()
    return Quaternion(d, math.radians(roll)) @ STAFF_AXIS.rotation_difference(d)


def pose(right=(0, 0, 0), staff=UPRIGHT, roll=0., left=(0, 0, 0), palm=(0, 0, 0), feet=STILL, lean=0., twist=0., tilt=0., gaze=0., look=0., side=0.,
         back=0., up=0., shrug=(0., 0.), flare=0., carried=0.):
    """right, left: how far the wrists are from their places (ARM) (x, y, z). staff: which way the weapon's head points.
    palm: turn of the mage's open left hand (x, y, z). feet: left and right (x, y, z, pitch) from where they stand. lean, twist, tilt:
    degrees the trunk bends forward, its shoulders turn to his left, it leans to his left; the head keeps looking ahead
    but for gaze degrees up and look degrees to his left. side, back, up: how far the hips move. shrug: how far the left and
    right shoulder lift. flare: how far the cloth flies out.
    carried: 1 with the weapon on the shoulder."""
    bend, turn, roll_ = math.radians(lean), math.radians(twist), math.radians(tilt)
    nod, away = math.radians(lean * .8 + gaze), math.radians(twist * .85 - look)
    return {'loc': (side, back, up), 'Hips': (.25 * bend, .35 * roll_, .2 * turn), 'Spine': (.4 * bend, .35 * roll_, .4 * turn),
            'Chest': (.35 * bend, .3 * roll_, .4 * turn), 'Neck': (-.4 * nod, -.35 * roll_, -.4 * away), 'Head': (-.6 * nod, -.45 * roll_, -.6 * away),
            'at.Right': tuple(right), 'at.Left': tuple(left), 'grip.RightHand': aim(staff, roll), 'palm': tuple(palm),
            'foot.LeftFoot': feet[0], 'foot.RightFoot': feet[1], 'shrug': tuple(shrug), 'flare': (flare,), 'carried': (carried,)}


def resolver(body):
    """resolve() for this body: pose() to turns of its bones."""
    bones = bones_of(body)
    arm = sum((Vector(body[b]) - Vector(body[a])).length for a, b in (('shoulder', 'elbow'), ('elbow', 'wrist')))
    size = arm / ARM_LENGTH
    down = {side: (Vector(bones[side + 'Hand'][1]) - Vector(bones[side + 'Hand'][0])).normalized() for side, _ in SIDES}
    # From the hand at rest to the fist round an upright weapon, and to the open palm.
    fist = turn_between(Vector(REST_AXES[1]), Vector(REST_AXES[2]), STAFF_AXIS, Vector((0, -1, 0)))
    palm = turn_between(Vector((0, 0, -1)), Vector((-1, 0, 0)), Vector((.25, -.97, .08)), Vector((-.1, 0, 1)))

    def resolve(p):
        out = {k: v for k, v in p.items() if k not in ('at.Right', 'at.Left', 'palm', 'shrug', 'flare', 'carried')}
        lift = dict(zip(('Left', 'Right'), p['shrug']))
        trunk = euler(p['Hips']) @ euler(p['Spine']) @ euler(p['Chest'])
        carry = p['carried'][0] * body['carry']
        for side, x in SIDES:
            own = Vector(p['at.' + side])
            free = side == 'Left' and not body['mage']
            # The shoulder goes some of the way with the arm.
            out[side + 'Shoulder'] = (0, -x * (lift[side] + max(own.z, 0) * 1.6), -x * own.y * 1.2)
            base = HANGING if free else ARM
            way = Vector((x * base[0], base[1], base[2])) + own * (1.25 if free else 1)
            if side == 'Right':
                way.z += carry
            # In the space of the shoulder's rest: the collar bone's own turn is on top.
            out['hand.' + side + 'Hand'] = tuple(Vector(bones[side + 'Arm'][0]) + way * size)
            out['pole.' + side + 'Hand'] = tuple(trunk @ Vector((x * .55, .80, -.45)))
            if free:
                rest = Vector(bones[side + 'Hand'][0]) - Vector(bones[side + 'Arm'][0])
                out['grip.LeftHand'] = trunk @ rest.rotation_difference(way) @ euler((-.25, 0, 0))
        if body['mage']:
            out['grip.LeftHand'] = trunk @ euler(p['palm']) @ palm
        out['grip.RightHand'] = p['grip.RightHand'] @ fist
        for side, x in SIDES:
            out['pole.' + side + 'Foot'] = (x * .18, -1, 0)
        out = solve(bones, out)
        out = {k: v for k, v in out.items() if '.' not in k}
        # The cloth: back to hanging as the hips lean, pushed by the legs, flying out.
        hips, flare = p['Hips'], p['flare'][0]
        hx = p['loc'][1]
        ahead = {side: -(p[f'foot.{side}Foot'][1] - hx) for side, _ in SIDES}
        out['FrontCloth'] = (-hips[0] - max(ahead['Left'], ahead['Right'], 0) * 2.2 - .5 * flare, 0, 0)
        out['BackCloth'] = (-hips[0] - min(ahead['Left'], ahead['Right'], 0) * 2.2 + .6 * flare, 0, 0)
        # The cloak hangs straight when he bends, but not into his back.
        bent = sum(p[b][0] for b in ('Hips', 'Spine', 'Chest'))
        out['Cape'] = (max(-.55 * bent, -.05) + .25 * flare, 0, -.3 * p['Chest'][2])
        out['CapeHem'] = (max(-.35 * bent, -.03) + .5 * flare, 0, 0)
        for side, x in SIDES:
            out[side + 'Skirt'] = (-.6 * hips[0] - ahead[side] * 1.8, -x * .4 * flare, 0)
            out[side + 'Cape'] = (.5 * flare, -x * .35 * flare, 0)
        return out
    return resolve


def mixed(a, b, t):
    return track([(0, a), (1, b, 'line')], t)


# How they hold the weapon between blows, by the ending of the clips made for it. Each is what pose() is given besides what
# the clip itself does. The mage: upright; carried on the right shoulder; its head leaning ahead. The warriors: ready beside them;
# carried on the shoulder.
MAGE_STANCES = {
    '': {},
    '_shoulder': {'right': (.03, .045, .035), 'staff': (-.02, .88, .42), 'lean': -2, 'twist': -8, 'look': 2, 'shrug': (0, .12), 'carried': 1},
    '_tilt': {'right': (-.005, -.03, .02), 'staff': (-.20, -.36, 1), 'lean': 5, 'twist': 5, 'gaze': -2, 'left': (0, .015, .01)},
}
WARRIOR_STANCES = {
    '': {'right': (-.01, .01, -.015), 'staff': (-.42, -.34, 1), 'twist': -4},
    '_shoulder': {'right': (.045, .045, -.005), 'staff': (-.04, .86, .46), 'lean': -2, 'twist': -8, 'look': 2, 'shrug': (0, .12), 'carried': 1},
}


def held(stance, **own):
    """pose() in the stance, with what the clip adds to it."""
    made = dict(stance)
    for key, value in own.items():
        have = made.get(key)
        made[key] = value if have is None or key == 'staff' else tuple(a + b for a, b in zip(have, value)) if isinstance(value, tuple) else have + value
    return pose(**made)


def idle(stance, frame, frames):
    """He breathes heavily; the palm under the fire rises and sinks."""
    p = 2 * math.pi * frame / frames
    w, late = math.sin(p), math.sin(p - .9)
    return held(stance, lean=1.2 * w, up=-.004 * (1 - math.cos(p)), gaze=-1.2 * w, look=3 * math.sin(p + .5), tilt=.8 * late, left=(0, 0, .014 * late),
                palm=(.05 * late, 0, 0), right=(0, 0, .004 * w), shrug=(.03 * w, .03 * w), flare=.05 * late + .05)


def walk(stance, frame, frames):
    """A waddle, the staff set down with the left foot."""
    phase = frame / frames
    p = 2 * math.pi * phase
    steps = gait(phase, {'LeftFoot': 0, 'RightFoot': .5}, .17, .045, .60)
    sway, ahead = math.sin(p), math.cos(p)
    feet = tuple((x, y, z, pitch * .5) for x, y, z, pitch in (steps['foot.LeftFoot'], steps['foot.RightFoot']))
    carried = 'carried' in stance
    lean = Vector(stance.get('staff', UPRIGHT))
    # Carried, the staff only nods on the shoulder.
    arm = {'right': (0, 0, .006 * math.cos(2 * p)), 'staff': tuple(lean + Vector((0, 0, .03 * math.cos(2 * p))))} if carried else \
        {'right': (0, -.012 * ahead, .030 + .022 * ahead), 'staff': tuple(lean + Vector((0, -.08 - .08 * ahead, 0)))}
    return held(stance, feet=feet, lean=5, side=.022 * sway, tilt=5 * sway, twist=6 * ahead * (.5 if carried else 1), up=-.010 + .007 * math.cos(2 * p + math.pi), **arm,
                left=(0, .010 * ahead, .010 * math.sin(2 * p)), flare=.10 + .05 * math.sin(2 * p))


# attack: the staff swung back over the right shoulder, then brought down ahead, skull first.
SWING_BACK = pose(right=(.03, .05, .10), staff=(-.35, .55, .85), lean=-9, twist=-26, back=.03, left=(-.02, -.05, .02), shrug=(0, .1), feet=((0, -.03, .02, .1), (0, 0, 0, 0)))
SWING_HANG = pose(right=(.03, .07, .12), staff=(-.35, .80, .65), lean=-13, twist=-34, back=.04, left=(-.02, -.07, .03), shrug=(0, .15),
                  feet=((0, -.06, .035, .1), (0, 0, 0, 0)), flare=.1)
SWING_OVER = pose(right=(.07, -.05, .08), staff=(-.10, -.75, .70), lean=8, twist=8, back=-.03, left=(.02, .02, 0), feet=((0, -.10, .01, 0), (0, 0, 0, 0)), flare=.2)
SWING_DOWN = pose(right=(.10, -.07, -.03), staff=(.14, -.92, -.26), lean=22, twist=30, back=-.065, up=-.03, gaze=-4, left=(.03, .06, .01),
                  feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.35)
SWING_HELD = pose(right=(.10, -.07, -.025), staff=(.14, -.92, -.22), lean=20, twist=28, back=-.06, up=-.03, gaze=-4, left=(.03, .05, .01),
                  feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.05)

# attack_fire: the fire swells in the palm drawn back beside him, then is pushed out ahead.
FIRE_GATHER = pose(left=(.01, .06, .03), palm=(0, 0, .3), right=(0, -.02, .02), staff=(-.22, -.10, 1), lean=4, twist=20, back=.025, up=-.015, feet=((0, .0, 0, 0), (0, 0, 0, 0)))
FIRE_FULL = pose(left=(.01, .085, .06), palm=(-.1, 0, .35), right=(0, -.03, .03), staff=(-.22, -.14, 1), lean=-6, twist=30, back=.04, up=-.005, gaze=3, feet=((0, -.03, .02, .1), (0, 0, 0, 0)))
FIRE_THROW = pose(left=(-.07, -.09, .05), palm=(1.05, 0, -.3), right=(-.01, .04, .03), staff=(-.35, .15, 1), lean=16, twist=-32, back=-.055, up=-.02, feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.3)
FIRE_HELD = pose(left=(-.07, -.08, .05), palm=(1.0, 0, -.3), right=(-.01, .035, .03), staff=(-.33, .13, 1), lean=14, twist=-29, back=-.05, up=-.02, feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.05)

# attack_curse: the staff heaved up and its foot rammed into the ground; the dead answer all round.
CURSE_UP = pose(right=(.02, -.02, .12), staff=(-.14, -.05, 1), left=(.0, .02, .12), palm=(-.2, 0, 0), lean=-10, gaze=6, up=.004, back=.015, shrug=(.25, .3), flare=.1)
CURSE_HANG = pose(right=(.02, -.02, .13), staff=(-.14, .0, 1), left=(.0, .02, .135), palm=(-.25, 0, 0), lean=-13, gaze=9, up=.005, back=.02, shrug=(.3, .35), flare=.15)
CURSE_DOWN = pose(right=(.02, -.02, .035), staff=(-.13, -.06, 1), left=(.01, .03, -.03), palm=(.2, 0, 0), lean=14, gaze=-6, up=-.04, feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.55)
CURSE_HELD = pose(right=(.02, -.02, .032), staff=(-.13, -.06, 1), left=(.01, .02, .05), palm=(-.1, 0, 0), lean=11, gaze=-2, up=-.035, feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.3)

# attack_sweep: a wide level cut from his right round to his left, the edge leading.
SWEEP_BACK = pose(right=(.0, .07, .03), staff=(-.80, .55, .25), lean=2, twist=-34, back=.02, up=-.015, left=(-.05, -.05, .05), feet=((0, -.03, .02, .1), (0, 0, 0, 0)))
SWEEP_HANG = pose(right=(.0, .09, .03), staff=(-.66, .75, .22), lean=3, twist=-42, back=.03, up=-.02, left=(-.06, -.07, .06), feet=((0, -.06, .03, .1), (0, 0, 0, 0)), flare=.1)
SWEEP_MID = pose(right=(.07, -.07, .02), staff=(-.10, -1, .02), roll=90, lean=9, twist=4, back=-.04, up=-.03, left=(.03, .03, .03), feet=((.01, -.11, 0, 0), (0, 0, 0, 0)), flare=.35)
SWEEP_END = pose(right=(.16, -.05, .03), staff=(.90, -.35, .06), roll=165, lean=9, twist=42, back=-.05, up=-.03, gaze=-2, left=(.05, .08, .04), feet=((.01, -.11, 0, 0), (0, .01, 0, 0)), flare=.4)
SWEEP_HELD = pose(right=(.155, -.045, .025), staff=(.93, -.25, .06), roll=165, lean=8, twist=40, back=-.045, up=-.03, gaze=-2, left=(.05, .07, .03), feet=((.01, -.11, 0, 0), (0, .01, 0, 0)), flare=.08)

# attack_slam: heaved up over his head with a hop, and brought down on the ground before him.
SLAM_GATHER = pose(right=(.03, .03, .05), staff=(-.30, .30, 1), lean=12, up=-.05, back=.02, gaze=-6, left=(0, .02, .02), twist=-8)
SLAM_UP = pose(right=(.06, .00, .19), staff=(-.06, .55, .85), lean=-12, up=.055, back=.01, gaze=4, left=(-.01, -.03, .12), shrug=(.3, .35), feet=((0, 0, .050, .3), (0, 0, .050, .3)), flare=.1)
SLAM_HANG = pose(right=(.06, .02, .19), staff=(-.04, .85, .55), lean=-16, up=.060, back=.005, gaze=6, left=(-.01, -.02, .125), shrug=(.3, .4), feet=((0, -.03, .055, .25), (0, -.03, .055, .25)), flare=.25)
SLAM_DOWN = pose(right=(.10, -.07, -.06), staff=(.10, -.96, -.20), lean=33, twist=14, up=-.085, back=-.05, gaze=-10, left=(-.02, .06, .05), feet=((.015, -.07, 0, 0), (-.015, -.03, 0, 0)), flare=.6)
SLAM_HELD = pose(right=(.10, -.07, -.055), staff=(.10, -.96, -.17), lean=31, twist=13, up=-.080, back=-.05, gaze=-8, left=(-.02, .05, .04), feet=((.015, -.07, 0, 0), (-.015, -.03, 0, 0)), flare=.15)
SLAM_LANDS = 24

# The warriors' attack_skill: bends over the weapon, then throws arms and chest open and bellows.
ROAR_GATHER = pose(right=(.06, -.02, .03), staff=(.25, -.45, 1), left=(-.06, -.07, .05), lean=24, gaze=-14, up=-.055, back=.015)
ROAR_BURST = pose(right=(-.035, .01, .10), staff=(-.62, .05, 1), left=(.085, .02, .17), lean=-16, gaze=16, up=-.005, back=.015, shrug=(.25, .3), feet=((.025, 0, 0, 0), (-.025, 0, 0, 0)), flare=.5)

# attack_skill: folds up over the fire, then throws the staff and the palm up.
GATHER = pose(right=(.06, -.04, .055), staff=(.10, -.18, 1), left=(-.06, -.03, .01), palm=(.1, 0, .3), lean=20, gaze=-12, up=-.045, back=.015)
BURST = pose(right=(.01, -.02, .135), staff=(-.20, .04, 1), left=(.02, .0, .125), palm=(-.3, 0, -.2), lean=-15, gaze=14, up=.004, back=.01, shrug=(.35, .4), feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.5)
SKILL_BURST = 24


def shaken(p, frame, power):
    shake = math.sin(frame * 2.2) * power
    p = dict(p)
    p['Head'] = tuple(a + b for a, b in zip(p['Head'], (.03 * shake, 0, .012 * shake)))
    p['Chest'] = tuple(a + b for a, b in zip(p['Chest'], (.012 * shake, 0, .01 * shake)))
    return p


def attack_skill(stance, frame, frames):
    p = track([(0, held(stance)), (12, GATHER, 'out'), (20, GATHER), (SKILL_BURST + 1, BURST, 'out'), (48, BURST), (frames, held(stance))], frame)
    return shaken(p, frame, max(min((frame - 10) / 5, (21 - frame) / 2, 1) * .5, min((frame - 23) / 3, (50 - frame) / 8, 1), 0))


def attack_curse(stance, frame, frames):
    p = track([(0, held(stance)), (13, CURSE_UP, 'out'), (20, CURSE_HANG), (23, CURSE_DOWN, 'in'), (29, CURSE_HELD, 'out'), (54, CURSE_HELD), (frames, held(stance))], frame)
    return shaken(p, frame, max(min((frame - 24) / 3, (56 - frame) / 8, 1), 0) * .7)


# Behind the staff held across him.
GUARD = pose(right=(.12, -.085, .02), staff=(.50, -.55, .80), left=(-.07, -.03, .04), palm=(.5, 0, .3), lean=10, gaze=-4, up=-.035, back=.03,
             feet=((0, -.03, 0, 0), (0, .03, 0, 0)))


def guard(stance, frame, frames):
    p = dict(track([(0, held(stance)), (8, GUARD, 'out'), (frames, GUARD)], frame))
    p['Spine'] = (p['Spine'][0] + .010 * math.sin(frame * .4) * min(frame / 8, 1), *p['Spine'][1:])
    return p


HIT = pose(right=(-.01, .02, .05), staff=(-.35, .22, 1), left=(.02, .03, .07), lean=-14, twist=14, back=.045, up=-.01, gaze=10, feet=((0, 0, 0, 0), (0, .03, 0, 0)), flare=.3)

# death: reels, the legs give, he sits down hard and topples onto his back.
REEL = pose(right=(0, .0, .06), staff=(-.30, .15, 1), left=(.02, .02, .09), lean=-12, twist=6, back=.03, gaze=14, flare=.15)
SAG = pose(right=(0, -.01, .07), staff=(-.25, -.12, 1), left=(.0, .0, -.04), palm=(.3, 0, 0), lean=14, twist=-4, back=.03, up=-.05, gaze=-14)
DROP = pose(right=(0, -.02, .05), staff=(-.35, -.20, 1), left=(.02, .0, -.06), palm=(.4, 0, 0), lean=4, back=.06, up=-.10, gaze=-16, feet=((.02, -.05, 0, 0), (-.02, -.05, 0, 0)), flare=.4)
LAID = pose(right=(-.02, .03, .05), staff=(-.95, .02, .22), left=(.03, .05, .03), palm=(-.3, 0, -.3), lean=-4, twist=4, back=.0, up=0, gaze=4,
            feet=((.03, 0, .03, -.25), (-.03, 0, .02, -.15)), flare=-.3)
FALL_FROM, FALL_TO = 34, 50


def attack_roar(stance, frame, frames):
    p = track([(0, held(stance)), (12, ROAR_GATHER, 'out'), (20, ROAR_GATHER), (SKILL_BURST + 1, ROAR_BURST, 'out'), (52, ROAR_BURST), (frames, held(stance))], frame)
    return shaken(p, frame, max(min((frame - 10) / 5, (21 - frame) / 2, 1) * .5, min((frame - 23) / 3, (54 - frame) / 8, 1), 0))


def death(stance, frame, frames, resolve):
    """The last part turns the whole body about its heels; build_enemy keeps it on the ground."""
    p = track([(0, held(stance)), (9, REEL, 'out'), (17, REEL), (29, SAG), (FALL_FROM, DROP, 'in'), (FALL_TO, LAID, 'in'), (frames, LAID)], frame)
    out = resolve(p)
    t = min(max((frame - FALL_FROM) / (FALL_TO - FALL_FROM), 0), 1)
    bounce = .07 * math.sin(math.pi * min(max((frame - FALL_TO) / 8, 0), 1))
    # Root: a pivot on the ground. What the hips have moved goes with them (build_enemy apply_pose 'hips').
    out['hips'], out['loc'] = out['loc'], (0, -.12 * t, 0)
    out['Root'] = (-(1.50 * t * t - bounce), 0, 0)
    return out


def keys(*entries):
    """Poses at frames; None is the stance."""
    return lambda stance, frame, frames: track([(f, held(stance) if at is None else at, *ease) for f, at, *ease in entries], frame)


# (name, frames at 30 a second, loops, pose), each for every stance as <name><its ending>. The blows' frames are what
# monster_edit/orc_mage_fx.gd and orc_warrior_fx.gd go by.
SHARED = [
    ('idle', 78, True, idle),
    ('walk', 32, True, walk),
    ('attack', 42, False, keys((0, None), (9, SWING_BACK, 'out'), (14, SWING_HANG), (17, SWING_OVER, 'in'), (20, SWING_DOWN, 'line'), (23, SWING_HELD, 'out'),
                               (28, SWING_HELD), (42, None))),
    ('guard', 30, False, guard),
    ('hit', 18, False, keys((0, None), (4, HIT, 'out'), (18, None))),
]
MAGIC = [
    ('attack_fire', 54, False, keys((0, None), (10, FIRE_GATHER, 'out'), (22, FIRE_FULL), (27, FIRE_THROW, 'in'), (31, FIRE_HELD, 'out'), (38, FIRE_HELD), (54, None))),
    ('attack_curse', 76, False, attack_curse),
    ('attack_skill', 68, False, attack_skill),
]
BLOWS = [
    ('attack_sweep', 48, False, keys((0, None), (10, SWEEP_BACK, 'out'), (16, SWEEP_HANG), (20, SWEEP_MID, 'in'), (23, SWEEP_END, 'line'), (27, SWEEP_HELD, 'out'), (32, SWEEP_HELD), (48, None))),
    ('attack_slam', 62, False, keys((0, None), (9, SLAM_GATHER, 'out'), (16, SLAM_UP, 'out'), (20, SLAM_HANG), (SLAM_LANDS, SLAM_DOWN, 'in'), (28, SLAM_HELD, 'out'), (42, SLAM_HELD), (62, None))),
    ('attack_skill', 72, False, attack_roar),
]


def stances_of(body):
    return MAGE_STANCES if body['mage'] else WARRIOR_STANCES


def clips_of(body):
    resolve = resolver(body)
    made = []
    for ending, stance in stances_of(body).items():
        for name, frames, loops, pose_at in SHARED + (MAGIC if body['mage'] else BLOWS):
            made.append((name + ending, frames, loops, lambda f, n, at=pose_at, stance=stance: resolve(at(stance, f, n))))
        made.append(('death' + ending, 76, False, lambda f, n, stance=stance: death(stance, f, n, resolve)))
    return made


def enemies():
    """The entries for build_enemy.py ENEMIES."""
    return {name: {'bones': bones_of(body), 'clean': clean(body), 'keep_x': True, 'weights': weights_of(body), 'held': held_by(body),
                   'preview': {'scale': 2.1, 'target': (0, -.1, .55), 'direction': (-.6, -1, .2)}} for name, body in BODIES.items()}


CLIPS = {name: clips_of(body) for name, body in BODIES.items()}
GROUNDED = {name: {'death' + ending: FALL_TO for ending in stances_of(body)} for name, body in BODIES.items()}
