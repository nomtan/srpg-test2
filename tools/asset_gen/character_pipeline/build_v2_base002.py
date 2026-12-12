"""Character v2: the 002 base bodies and face bases (profile standard_v2), from Tripo's split 002 models.

Sources (never overwritten):
  assets/characters/tripo/base/standard_{male,female}/002/model.glb   split base bodies (21 / 16 parts)
  assets/characters/tripo/base/standard_male/002/face.glb             a Tripo head: its face shape is used
Outputs (assets/characters/v2/, next to the 001 set, which stays as it is):
  profiles/standard_v2.json
  rigs/standard_v2_{male,female}.glb               the skeleton per sex (same bone names; one rest per body)
  body/base_standard_{male,female}_002/            below the neck cut, skinned, idle / walk / run
  face/human_{male,female}_002/                    the face base (the body's own head, its face pulled onto
                                                   face.glb's, eye cavities, layout and contour keys), eyes.json

Geometry only: no texture yet (the paint comes later). Tripo's part index stays as the face attribute
`tripo_part` (skin masks, later).

The 002 bodies stand differently from 001 (arms level at z 0.80 and shorter, the fingertips at x 0.37
against 0.49; the feet together), so the skeleton is measured on them (SEXES) instead of stretching the
meshes onto standard_v1. Bone names, parents, the clips and the head / neck bones are the same for both
sexes, so any face base and hair sits on either body; only the limbs' rest differs between the sexes.

The eye size (face_patterns.json eye_size, the character edit screen) is the layout key eye_size: here it
reaches EYE_SIZE['neg'] smaller and EYE_SIZE['pos'] larger (the 002 eyes are carved large).

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/build_v2_base002.py -- [male] [female]
"""
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_enemy as be  # noqa: E402
import build_rigged_character as brc  # noqa: E402
import build_v2_parts as v2  # noqa: E402
import proto_base002 as pb  # noqa: E402
import v2_eyes  # noqa: E402

ROOT = v2.ROOT
OUT = v2.OUT
PROFILE_ID = 'standard_v2'
PROFILE_VERSION = 1
# The eye size key's reach (fraction of the opening): the 002 eyes are placed at the 001 face's size, which
# looks large on these faces, so the key reaches much smaller than larger.
EYE_SIZE = {'pos': .08, 'neg': .35}

# --- The skeleton per sex ---------------------------------------------------------------------------
# Measured on the joined source (height 1.0, Blender axes, faces -Y). Arm: level at z `z`, the shoulder
# joint `shoulder` (2 cm out of the armpit), elbow, wrist (the thinnest slice before the hand). Hand: the
# knuckles where the palm's depth narrows to the fingers', the middle joint, the tips; the hand's centre
# line y / z (`pit`: the armpit's apex, |x| and z); the thumb splits off in front (y < thumb_y) from x `thumb` (root, joint, tip). The little
# finger: the back quarter of the fingers (y > pinky_y) from `pinky_u`. Legs: hip, knee, ankle, toe.
SEXES = {
    'male': {
        'body_id': 'base_standard_male_002', 'face_id': 'human_male_002', 'eye_set': 'placeholder_male',
        'arm': {'z': .805, 'shoulder': .105, 'elbow': .20, 'wrist': .285, 'y': (.023, .015), 'pit': (.088, .777)},
        'hand': {'knuckle': .337, 'middle': .354, 'tip': .37, 'y': .02, 'z': .801, 'thumb_y': -.008,
                 'thumb': ((.297, -.003, .797), (.316, -.016, .794), (.333, -.026, .792)), 'pinky_y': .031,
                 'pinky_u': .317},
        'leg': {'hip': (.068, .47), 'knee': (.057, .285), 'ankle': (.07, .068), 'foot_y': .025, 'toe_y': -.072,
                'foot_x': .077},
    },
    'female': {
        'body_id': 'base_standard_female_002', 'face_id': 'human_female_002', 'eye_set': 'placeholder_female',
        'arm': {'z': .813, 'shoulder': .10, 'elbow': .20, 'wrist': .29, 'y': (.021, .015), 'pit': (.087, .792)},
        'hand': {'knuckle': .348, 'middle': .368, 'tip': .387, 'y': .02, 'z': .809, 'thumb_y': -.008,
                 'thumb': ((.305, -.003, .805), (.325, -.018, .802), (.344, -.031, .800)), 'pinky_y': .031,
                 'pinky_u': .328},
        'leg': {'hip': (.068, .474), 'knee': (.058, .295), 'ankle': (.07, .065), 'foot_y': .022, 'toe_y': -.085,
                'foot_x': .078},
    },
}
# The arms are lengthened: shoulder joint to fingertips by ARM_LENGTH, the hand alone by HAND_SCALE (scaled as a
# whole about its centre line), the upper arm and forearm stretched along the arm to make up the rest. The stretch
# eases in over ARM_RAMP about the shoulder joint (the shoulder and armpit stay) and changes to the hand's over
# WRIST_RAMP about the wrist; only within ARM_BAND (full, none) of the arm's height, so the torso keeps its shape.
ARM_LENGTH = 1.44
HAND_SCALE = 1.2
ARM_RAMP = .02
WRIST_RAMP = (-.015, .005)
ARM_BAND = (.06, .1)


def _smoothstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _ramp_integral(u, a, b):
    """The integral of smoothstep(t, a, b) dt from a to u (u - (a + b) / 2 past b)."""
    u = np.asarray(u, float)
    t = np.clip((u - a) / (b - a), 0, 1)
    return np.where(u > b, u - (a + b) / 2, (b - a) * (t ** 3 - t ** 4 / 2))


def arm_factors(spec):
    """(the upper arm and forearm's stretch, the hand's scale) for ARM_LENGTH and HAND_SCALE."""
    arm, hand = spec['arm'], spec['hand']
    sh, tip = arm['shoulder'], hand['tip']
    wc = arm['wrist'] + sum(WRIST_RAMP) / 2
    total, past_wrist = tip - sh, tip - wc
    return (ARM_LENGTH * total - HAND_SCALE * past_wrist) / (total - past_wrist), HAND_SCALE


def _arm_delta(u, spec):
    """|x| -> the length added out to |x|."""
    arm = spec['arm']
    k, h = arm_factors(spec)
    return ((k - 1) * _ramp_integral(u, arm['shoulder'] - ARM_RAMP, arm['shoulder'] + ARM_RAMP)
            + (h - k) * _ramp_integral(u, arm['wrist'] + WRIST_RAMP[0], arm['wrist'] + WRIST_RAMP[1]))


def stretch_arms(obj, spec):
    co = pb.vertex_co(obj)
    arm, hand = spec['arm'], spec['hand']
    k, h = arm_factors(spec)
    u = np.abs(co[:, 0])
    side = np.sign(co[:, 0])
    band = 1 - _smoothstep(np.abs(co[:, 2] - arm['z']), *ARM_BAND)
    grow = _smoothstep(u, arm['wrist'] + WRIST_RAMP[0], arm['wrist'] + WRIST_RAMP[1]) * (h - 1) * band
    co[:, 1] = hand['y'] + (co[:, 1] - hand['y']) * (1 + grow)
    co[:, 2] = hand['z'] + (co[:, 2] - hand['z']) * (1 + grow)
    co[:, 0] = side * (u + _arm_delta(u, spec) * band)
    pb.set_co(obj, co)
    print(f'Arms: upper arm and forearm x{k:.3f}, hand x{h}, shoulder to fingertips x{ARM_LENGTH}')


def stretched(spec):
    """The measured skeleton carried through stretch_arms."""
    original = spec
    spec = json.loads(json.dumps(spec))
    arm, hand = spec['arm'], spec['hand']
    hy, hz = hand['y'], hand['z']
    _, h = arm_factors(original)

    def x(v):
        return round(float(v + _arm_delta(v, original)), 4)

    def p(point):
        return (x(point[0]), round(hy + (point[1] - hy) * h, 4), round(hz + (point[2] - hz) * h, 4))
    arm['elbow'], arm['wrist'] = x(arm['elbow']), x(arm['wrist'])
    for key in ('knuckle', 'middle', 'tip', 'pinky_u'):
        hand[key] = x(hand[key])
    hand['thumb'] = [p(point) for point in hand['thumb']]
    hand['thumb_y'] = round(hy + (hand['thumb_y'] - hy) * h, 4)
    hand['pinky_y'] = round(hy + (hand['pinky_y'] - hy) * h, 4)
    hand['scale'] = h
    spec['arm_length'] = ARM_LENGTH
    return spec


# The neck is shortened by NECK_SCALE over NECK_BAND (z): the band is drawn together (most in its middle,
# a smoothstep's profile) and everything above it comes down by the length taken out, the head unchanged.
# Away from the neck (|x| past NECK_REACH, the shoulders) only what lies above NECK_SHOULDER_TOP moves, so
# the shoulders keep their height. The cut, the torso bones above the band and the profile follow (neck_z).
NECK_SCALE = .8
NECK_BAND = (.83, .872)
NECK_REACH = (.06, .09)
NECK_SHOULDER_TOP = (.845, .865)


def neck_drop(z):
    """How far a point at height z on the neck comes down."""
    return (1 - NECK_SCALE) * (NECK_BAND[1] - NECK_BAND[0]) * _smoothstep(np.asarray(z, float), *NECK_BAND)


def neck_z(z):
    return round(float(z - neck_drop(z)), 4)


def shorten_neck(obj):
    co = pb.vertex_co(obj)
    near = 1 - _smoothstep(np.abs(co[:, 0]), *NECK_REACH)
    weight = near + (1 - near) * _smoothstep(co[:, 2], *NECK_SHOULDER_TOP)
    co[:, 2] -= neck_drop(co[:, 2]) * weight
    pb.set_co(obj, co)
    print(f'Neck shortened by {NECK_SCALE} over z {NECK_BAND}: the head down {neck_drop(1.0) * 1000:.1f} mm')


# The clothes: the Tripo parts lying wholly within a CLOTHES box (z band, |x| at most) take their own material,
# black, until the paint pass: the shorts (the waistband, the legs' hems and the small pieces between) and the
# female's sports bra (its straps included; the male has no part there).
CLOTHES = {'shorts': ((.40, .62), 1.0), 'top': ((.70, .86), .085)}
# 001's black clothes read as a dark grey (sRGB ~.2) in their painted texture: the same here.
SHORTS_LINEAR = (.032, .032, .033, 1)


def shorts_material():
    m = bpy.data.materials.new('shorts')
    m.diffuse_color = SHORTS_LINEAR
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = SHORTS_LINEAR
    bsdf.inputs['Roughness'].default_value = .9
    return m


def clothes_parts(obj):
    """The Tripo part indices of the clothes (on the joined source, before decimation)."""
    me = obj.data
    n = len(me.polygons)
    parts = np.zeros(n, np.int32)
    me.attributes['tripo_part'].data.foreach_get('value', parts)
    centre = np.zeros(n * 3)
    me.polygons.foreach_get('center', centre)
    centre = centre.reshape(-1, 3)
    out = []
    for name, ((low, high), reach) in CLOTHES.items():
        found = [int(k) for k in np.unique(parts)
                 if centre[parts == k, 2].min() > low and centre[parts == k, 2].max() < high
                 and np.abs(centre[parts == k, 0]).max() < reach]
        print(f'Clothes {name}: tripo parts {found}')
        out += found
    return out


def paint_shorts(body, parts):
    me = body.data
    n = len(me.polygons)
    tp = np.zeros(n, np.int32)
    me.attributes['tripo_part'].data.foreach_get('value', tp)
    index = np.zeros(n, np.int32)
    me.polygons.foreach_get('material_index', index)
    me.materials.append(shorts_material())
    shorts = np.isin(tp, parts)
    index[shorts] = len(me.materials) - 1
    me.polygons.foreach_set('material_index', index)
    me.update()
    print(f'Clothes: {int(shorts.sum())} of {n} body faces')


# The cut between body and face base: the standard's, carried down with the shortened neck.
NECK_Z = neck_z(v2.NECK_CUT_Z)

# The torso and head: the same for both sexes (the neck and head bones bind every face base and hair).
TORSO = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, 0, .47), (0, -.005, .567), 'Root', .07),
    'Spine': ((0, -.005, .567), (0, -.005, .663), 'Hips', .07),
    'Chest': ((0, -.005, .663), (0, 0, .758), 'Spine', .08),
    'UpperChest': ((0, 0, .758), (0, .012, .839), 'Chest', .08),
    'Neck': ((0, .012, .839), (0, .016, .869), 'UpperChest', .03),
    'Head': ((0, .016, .869), (0, .016, 1.0), 'Neck', .08),
}


def bones_for(spec):
    arm, hand, leg = spec['arm'], spec['hand'], spec['leg']
    z, (y0, y1) = arm['z'], arm['y']
    sh, el, wr = arm['shoulder'], arm['elbow'], arm['wrist']

    def y_at(x):
        return y0 + (y1 - y0) * (x - sh) / (wr - sh)
    t1, t2 = el + (wr - el) / 3, el + 2 * (wr - el) / 3
    hz, hy = hand['z'], hand['y']
    hs = hand.get('scale', 1)
    th = hand['thumb']
    left = {
        'Shoulder': ((.02, .015, z + .02), (sh, y0, z), 'UpperChest', .03),
        'Arm': ((sh, y0, z), (el, y_at(el), z), 'Shoulder', .026),
        'ForeArm': ((el, y_at(el), z), (wr, y1, hz), 'Arm', .022),
        'ForeArmTwist1': ((t1, y_at(t1), z), (t2, y_at(t2), z), 'ForeArm', .022),
        'ForeArmTwist2': ((t2, y_at(t2), z), (wr, y1, hz), 'ForeArm', .022),
        'Hand': ((wr, y1, hz), (hand['knuckle'], hy, hz), 'ForeArm', .018),
        'Fingers1': ((hand['knuckle'], hy, hz), (hand['middle'], hy, hz), 'Hand', .007),
        'Fingers2': ((hand['middle'], hy, hz), (hand['tip'], hy, hz), 'Fingers1', .007),
        'Thumb1': (th[0], th[1], 'Hand', .006),
        'Thumb2': (th[1], th[2], 'Thumb1', .006),
        'Pinky': ((hand['pinky_u'], hy + .017 * hs, hz), (hand['knuckle'] + .012 * hs, hy + .019 * hs, hz), 'Hand', .006),
        'UpLeg': ((leg['hip'][0], 0, leg['hip'][1]), (leg['knee'][0], .005, leg['knee'][1]), 'Hips', .045),
        'Leg': ((leg['knee'][0], .005, leg['knee'][1]), (leg['ankle'][0], leg['foot_y'], leg['ankle'][1]), 'UpLeg', .035),
        'Foot': ((leg['ankle'][0], leg['foot_y'], leg['ankle'][1]), (leg['foot_x'], (leg['toe_y'] + leg['foot_y']) / 2 - .01, .02), 'Leg', .026),
        'Toe': (((leg['foot_x'], (leg['toe_y'] + leg['foot_y']) / 2 - .01, .02)), (leg['foot_x'] + .003, leg['toe_y'] + .002, .01), 'Foot', .018),
    }
    bones = {name: ((h[0], h[1], neck_z(h[2])), (t[0], t[1], neck_z(t[2])), parent, radius)
             for name, (h, t, parent, radius) in TORSO.items()}
    for side, s in (('Left', 1), ('Right', -1)):
        for part, (head, tail, parent, radius) in left.items():
            bones[side + part] = ((s * head[0], head[1], head[2]), (s * tail[0], tail[1], tail[2]),
                                  parent if parent in ('UpperChest', 'Hips') else side + parent, radius)
    bones.update({
        'Cape1': ((0, .07, .56), (0, .08, .41), 'Hips', None),
        'Cape2': ((0, .08, .41), (0, .09, .27), 'Cape1', None),
        'Cape3': ((0, .09, .27), (0, .10, .14), 'Cape2', None),
        'Tabard1': ((0, -.08, .55), (0, -.085, .40), 'Hips', None),
        'Tabard2': ((0, -.085, .40), (0, -.09, .25), 'Tabard1', None),
        'Tail1': ((0, .06, .49), (0, .10, .43), 'Hips', None),
        'Tail2': ((0, .10, .43), (0, .14, .37), 'Tail1', None),
        'Tail3': ((0, .14, .37), (0, .17, .31), 'Tail2', None),
        'WingL': ((.04, .07, .77), (.12, .12, .83), 'UpperChest', None),
        'WingR': ((-.04, .07, .77), (-.12, .12, .83), 'UpperChest', None),
        'HornSocket': ((0, -.01, .975), (0, -.02, 1.02), 'Head', None),
    })
    assert list(bones) == list(v2.STANDARD_BONES), 'bone order differs from standard_v1'
    return bones


def hands_for(spec):
    arm, hand = spec['arm'], spec['hand']
    return {'wrist': arm['wrist'], 'wrist_blend': .008, 'knuckle': hand['knuckle'], 'middle': hand['middle'],
            'blend': .003, 'thumb_y': hand['thumb_y'] - hand['y'], 'thumb_slope': 0,
            'thumb_u': (hand['thumb'][0][0], hand['thumb'][2][0] + .008), 'thumb_joint': hand['thumb'][1][0],
            # No little finger region (pinky_u at the knuckles): on the 002 hand the Pinky bone's turn tore the
            # finger off the others at its base, so it curls with them on Fingers1 / Fingers2.
            'pinky_y': hand['pinky_y'] - hand['y'], 'pinky_u': hand['knuckle'],
            'centre': {'Left': hand['y'], 'Right': hand['y']}, 'top': hand['z'] + .03 * hand.get('scale', 1),
            'bottom': hand['z'] - .045 * hand.get('scale', 1)}


# The fingers' curl (brc.FIST's 1.45 / 1.35 leave the 002 fist's tunnel open in front of the thumb).
FINGER_CURL = {'Fingers1': 1.6, 'Fingers2': 1.55}
# The fist's thumb (fist_turns aims Thumb1's tail at 'Thumb1' and Thumb2's at 'Thumb2'), in hand lengths (wrist to
# fingertips) from the wrist along the arm (x), from the hand's centre line (y, z). The thumb lies straight,
# its two bones in nearly one line, down the fist's front against the curled index finger (the fingers' front at
# y -0.27 hand lengths, their middle phalanges at z -0.13 to -0.25), not hooked in under the fingers.
THUMB_FIST = {'Thumb1': (.47, -.33, -.15), 'Thumb2': (.80, -.35, -.26)}
# The thumb (scaled with the hand by HAND_SCALE, so it read long) shortened toward its root by THUMB_SCALE along
# its own line, eased in over THUMB_RAMP from the root; the thumb region as brc.hand_weights takes it.
THUMB_SCALE = .82
THUMB_RAMP = .008


def shorten_thumbs(obj, spec, k=THUMB_SCALE):
    hand = spec['hand']
    root, tip = np.array(hand['thumb'][0]), np.array(hand['thumb'][2])
    axis = (tip - root) / np.linalg.norm(tip - root)
    co = pb.vertex_co(obj)
    total = 0
    for sign in (1, -1):
        r = root * np.array([sign, 1, 1])
        ax = axis * np.array([sign, 1, 1])
        rel = co - r
        t = rel @ ax
        inside = ((co[:, 0] * sign > root[0] - .01) & (co[:, 1] < hand['thumb_y'] + .002)
                  & (np.abs(co[:, 2] - hand['z']) < .04) & (t > 0))
        ramp = _smoothstep(t, 0, THUMB_RAMP)
        side = _smoothstep(hand['thumb_y'] + .002 - co[:, 1], 0, .004)
        move = ((k - 1) * t * ramp * side)[:, None] * ax
        co[inside] += move[inside]
        total += int(inside.sum())
    pb.set_co(obj, co)
    for i in (1, 2):
        hand['thumb'][i] = tuple(round(float(v), 4) for v in root + (np.array(hand['thumb'][i]) - root) * k)
    print(f'Thumbs shortened by {k}: {total} vertices')


def thumb_aim_for(spec):
    arm, hand = spec['arm'], spec['hand']
    length = hand['tip'] - arm['wrist']
    return {name: (arm['wrist'] + x * length, hand['y'] + y * length, hand['z'] + z * length)
            for name, (x, y, z) in THUMB_FIST.items()}


def skin_spec(spec):
    bones = bones_for(spec)
    el, wr = spec['arm']['elbow'], spec['arm']['wrist']
    t1 = el + (wr - el) / 3
    segments = {}
    for side, s in (('Left', 1), ('Right', -1)):
        head = bones[side + 'ForeArm'][0]
        segments[side + 'ForeArm'] = (head, (s * t1, bones[side + 'ForeArmTwist1'][0][1], bones[side + 'ForeArmTwist1'][0][2]))
    return dict(v2.STANDARD_SPEC, bones=bones, hands=hands_for(spec), skin_segments=segments,
                head_blend=.85, head_full=.875, head_reach=.06)


def use_skeleton(spec):
    """Points build_v2_parts' skeleton globals (standard_rig, fist_turns, body_shape_keys) at this sex's."""
    v2.STANDARD_BONES = bones_for(spec)
    v2.THUMB_AIM = thumb_aim_for(spec)


# --- The eye size key, asymmetric ----------------------------------------------------------------------
_layout_transform = v2_eyes.layout_transform


def layout_transform(frame, param, value, scale=1.0):
    t = _layout_transform(frame, param, value, scale)
    if param == 'eye_size':
        t['size'] = value * scale * (EYE_SIZE['pos'] if value > 0 else EYE_SIZE['neg'])
    return t


v2_eyes.layout_transform = layout_transform


# --- The body shape keys ----------------------------------------------------------------------------------------
# build_v2_parts.body_shape_keys with two changes for these bodies:
#   - the hands thicken with the forearms (HAND_SHAPES; the wrist no longer stays thin under a thicker forearm),
#   - below the hip joint the shorts move out from their thigh's axis, not the pelvis's: there the Hips weight is
#     read as the side's UpLeg's (fully LEG_AXIS[0] under the joint, none LEG_AXIS[1] over it, eased in across
#     the middle over LEG_AXIS_MID of |x|), so the hems thicken with the legs below them. Only for the shape keys.
HAND_SHAPES = {
    'slim': {'Hand': -.002, 'Fingers1': -.001, 'Fingers2': -.001, 'Thumb1': -.001, 'Thumb2': -.001, 'Pinky': -.001},
    'bulky': {'Hand': .005, 'Fingers1': .003, 'Fingers2': .003, 'Thumb1': .003, 'Thumb2': .002, 'Pinky': .003},
    'muscle': {'Hand': .005, 'Fingers1': .003, 'Fingers2': .003, 'Thumb1': .003, 'Thumb2': .002, 'Pinky': .003},
}
LEG_AXIS = (-.05, .02)
LEG_AXIS_MID = .025


def body_shape_keys(obj, neck, loop, spec):
    from mathutils.kdtree import KDTree
    names = v2.deform_names()
    w = v2.read_weights(obj, names)
    co = pb.vertex_co(obj)
    hip_z = spec['leg']['hip'][1]
    to_leg = (1 - _smoothstep(co[:, 2] - hip_z, *LEG_AXIS)) * _smoothstep(np.abs(co[:, 0]), 0, LEG_AXIS_MID)
    hips = names.index('Hips')
    moved = w[:, hips] * to_leg
    for side, sign in (('Left', 1), ('Right', -1)):
        mine = co[:, 0] * sign > 0
        w[mine, names.index(side + 'UpLeg')] += moved[mine]
    w[:, hips] -= moved
    axis = np.zeros_like(co)
    for k, name in enumerate(names):
        if not w[:, k].any():
            continue
        head, tail = np.array(v2.STANDARD_BONES[name][0]), np.array(v2.STANDARD_BONES[name][1])
        ab = tail - head
        t = np.clip(((co - head) @ ab) / (ab @ ab), 0, 1)
        axis += w[:, k:k + 1] * (head + t[:, None] * ab)
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, .015)] for p in co]
    normals = co - axis
    for _ in range(3):
        normals = np.array([normals[n].mean(0) for n in near])
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-6)
    fade = brc.smoothstep(neck['z'] - co[:, 2], *v2.BODY_SHAPE_NECK_FADE)
    obj.shape_key_add(name='Basis', from_mix=False)
    for key, amounts in v2.BODY_SHAPES.items():
        amounts = dict(amounts, **HAND_SHAPES.get(key, {}))
        per_bone = np.zeros(len(names))
        for k, name in enumerate(names):
            part = name[4:] if name.startswith('Left') else name[5:] if name.startswith('Right') else name
            per_bone[k] = amounts.get(part, 0.0)
        amount = w @ per_bone
        if key == 'bulky':
            torso = w[:, [names.index(n) for n in ('Hips', 'Spine', 'Chest')]].sum(1)
            front = np.clip(-co[:, 1] / .06, 0, 1)
            amount += v2.BULKY_BELLY * torso * front * np.clip(normals[:, 1] * -1, 0, 1)
        for _ in range(3):
            amount = np.array([amount[n].mean() for n in near])
        amount *= fade
        amount[loop] = 0
        block = obj.shape_key_add(name=key, from_mix=False)
        block.value = 0.0
        block.data.foreach_set('co', (co + normals * amount[:, None]).ravel())
        print(f'Shape key {key}: {amount.min() * 1000:+.1f} to {amount.max() * 1000:+.1f} mm')


# --- The cel shading ---------------------------------------------------------------------------------------------
# The 001 parts are drawn unlit (character_toon.gdshader shade_strength 0), their shading painted into the texture
# in one hard shadow tone. These unpainted parts get the same look from a value baked per vertex into COLOR_0.g
# (r stays 1; b the form tone below), which the shader cuts at baked_shade_threshold (0.5) into lit / shadow: the lowest of
#   - the light from CEL_LIGHT (fixed in model space, front, above, a little from the left) on the normals
#     averaged over CEL_SMOOTH (the muscles' small lumps do not break into patches), shadow below CEL_TERMINATOR,
#   - the ambient occlusion over CEL_AO_REACH (CEL_AO_RAYS directions; shadow below CEL_AO_LIT unoccluded): the
#     creases, under the chin, the armpits, between the legs,
#   - the cast shadow toward the light within CEL_CAST (the chin on the neck, the nose on the cheek),
# eased by CEL_EASE around the cut and smoothed over CEL_CLEAN. Body and head see each other (the averages
# and the rays take both), so the neck seam matches.
CEL_LIGHT = np.array([.12, -.8, .55]) / np.linalg.norm([.12, -.8, .55])
CEL_SMOOTH = .03
CEL_TERMINATOR = -.2
CEL_AO_RAYS = 32
CEL_AO_REACH = .045
CEL_AO_LIT = .42
CEL_CAST = .25
CEL_EASE = 2.5
CEL_CLEAN = .01
# The form tone (COLOR_0.b, a lighter second shadow): the light on the normals averaged only over CEL_FORM_SMOOTH,
# shadow below CEL_FORM_TERMINATOR, so the muscles, the collarbones and the face's planes still read.
CEL_FORM_SMOOTH = .012
CEL_FORM_TERMINATOR = .3


def _object_tris(objs):
    from mathutils.bvhtree import BVHTree
    verts, polys, base = [], [], 0
    for o in objs:
        m = o.matrix_world
        verts += [m @ v.co for v in o.data.vertices]
        polys += [tuple(base + i for i in p.vertices) for p in o.data.polygons]
        base += len(o.data.vertices)
    return BVHTree.FromPolygons(verts, polys)


def _vertex_normals(obj):
    n = np.zeros(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get('normal', n)
    return n.reshape(-1, 3) @ np.array(obj.matrix_world)[:3, :3].T


def cel_shade(obj, others):
    from mathutils.kdtree import KDTree
    world = np.array(obj.matrix_world)
    co = pb.vertex_co(obj) @ world[:3, :3].T + world[:3, 3]
    normals = _vertex_normals(obj)
    all_co = [co] + [pb.vertex_co(o) @ np.array(o.matrix_world)[:3, :3].T + np.array(o.matrix_world)[:3, 3] for o in others]
    all_n = [normals] + [_vertex_normals(o) for o in others]
    all_co, all_n = np.concatenate(all_co), np.concatenate(all_n)
    kd = KDTree(len(all_co))
    for i, p in enumerate(all_co):
        kd.insert(p, i)
    kd.balance()
    def averaged(radius):
        out = np.array([all_n[[j for _, j, _ in kd.find_range(p, radius)]].mean(0) for p in co])
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-6)
    smooth = averaged(CEL_SMOOTH)
    form = np.clip(.5 + (averaged(CEL_FORM_SMOOTH) @ CEL_LIGHT - CEL_FORM_TERMINATOR) * CEL_EASE * 2, 0, 1)
    light = np.clip(.5 + (smooth @ CEL_LIGHT - CEL_TERMINATOR) * CEL_EASE, 0, 1)
    tree = _object_tris([obj] + list(others))
    k = np.arange(CEL_AO_RAYS * 2) + .5
    phi = np.arccos(1 - 2 * k / (CEL_AO_RAYS * 2))
    theta = np.pi * (1 + 5 ** .5) * k
    dirs = np.stack([np.cos(theta) * np.sin(phi), np.sin(theta) * np.sin(phi), np.cos(phi)], 1)
    ao = np.ones(len(co))
    cast = np.ones(len(co))
    for i, (p, n, s) in enumerate(zip(co, normals, smooth)):
        origin = Vector(p + n * 2e-4)
        cosines = dirs @ s
        use = cosines > .05
        hit = total = 0.0
        for d, c in zip(dirs[use], cosines[use]):
            total += c
            if tree.ray_cast(origin, Vector(d), CEL_AO_REACH)[0] is not None:
                hit += c
        ao[i] = 1 - hit / max(total, 1e-6)
        if s @ CEL_LIGHT > 0 and tree.ray_cast(Vector(p + n * 1e-3), Vector(CEL_LIGHT), CEL_CAST)[0] is not None:
            cast[i] = 0
    shade = np.minimum(np.minimum(light, np.clip(.5 + (ao - CEL_AO_LIT) * CEL_EASE, 0, 1)), cast)
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, CEL_CLEAN)] for p in co]
    shade = np.array([shade[n].mean() for n in near])
    form = np.array([form[n].mean() for n in near])
    attr = obj.data.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
    attr.data.foreach_set('color', np.stack([np.ones_like(shade), shade, form, np.ones_like(shade)], 1).ravel())
    obj.data.color_attributes.active_color = attr
    print(f'Cel shade on {obj.name}: {int((shade < .5).sum())} of {len(shade)} vertices in shadow '
          f'(light {int((light < .5).sum())}, occlusion {int((ao < CEL_AO_LIT).sum())}, cast {int((cast < .5).sum())})')


# --- The face paint ------------------------------------------------------------------------------------------------
# The face takes face.glb's line art (the nose, the mouth): face.glb's face part, put back where
# pull_face fitted it (as its target: subdivided, scaled, moved, the head brought down with the neck), is seen from
# the front (PAINT_FRONT_RES pixels across PAINT_HALF_WIDTH either side, the chin to the eyes); its strokes are the
# pixels darker than its skin (PAINT_STROKE: none at the first share darker, full at the second; none out at
# PAINT_SIDES); they are
# projected from the front onto the head's frontmost surface (within PAINT_DEPTH of it) of the head's own new UV
# layout (PAINT_SIZE, smart-projected) in PAINT_INK over SKIN. A front projection keeps them as the front view
# draws them (the nearest point on face.glb's surface broke the thin mouth line into dashes). They fade out down
# the neck (PAINT_NECK), around the eyes (the plates draw them: none within PAINT_EYE openings) and above
# PAINT_BELOW_EYES under the eyes (face.glb paints the bangs' shadows on its brow).
PAINT_SIZE = 2048
PAINT_FRONT_RES = 1024
PAINT_HALF_WIDTH = .05
PAINT_SIDES = (.025, .03)   # |x|: full within the first, none from the second (face.glb's hair shadows at its sides)
PAINT_STROKE = (.25, .55)
PAINT_DEPTH = .0015
PAINT_INK = (.22, .14, .13)
PAINT_PAD = 4
PAINT_NECK = (.004, .008)
PAINT_ABOVE_CHIN = (.003, .006)
PAINT_EYE = (1.25, 1.6)
PAINT_BELOW_EYES = (.008, .002)
PAINT_MATERIAL = 'skin_cel'
# The jaw line (2026-12-11, hair_001 / 髪型1's finished look: face.glb draws a dark line along its jaw). face.glb's
# own chin stroke is dropped (PAINT_ABOVE_CHIN: it lands on the jaw's underside here), so the jaw's rim as the front
# view sees it is inked instead: per column within |x| JAW_SIDES[1], from JAW_FROM above the chin downwards, the
# first pixel below which the frontmost surface steps back by over JAW_STEP (the face over the neck). The texels on
# the frontmost surface from JAW_BELOW under that rim to JAW_WIDTH (full, none) above it, as the front view sees
# them, take JAW_INK of PAINT_INK (seen from the front the rim itself is edge-on: the band lies on the face's front,
# as face.glb paints it), fading out towards the ears over JAW_SIDES.
JAW_FROM = .035
JAW_STEP = .004
JAW_WIDTH = (.0007, .0013)
JAW_BELOW = .0003
JAW_REACH = (.0016, .0026)   # and within this of the rim (y, z): where the jaw's side turns away the band stays thin
JAW_SIDES = (.034, .044)
JAW_INK = .85


def _smart_uv(obj):
    for layer in list(obj.data.uv_layers):
        obj.data.uv_layers.remove(layer)
    obj.data.uv_layers.new(name='UVMap')
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=.004, area_weight=1.0)
    bpy.ops.object.mode_set(mode='OBJECT')


def _texels(obj, size):
    """Every texel the mesh's UVs cover: (pixel index, 3D position)."""
    me = obj.data
    me.calc_loop_triangles()
    uv = np.zeros(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get('uv', uv)
    uv = uv.reshape(-1, 2) * size - .5
    co = pb.vertex_co(obj)
    loops = np.zeros(len(me.loop_triangles) * 3, np.int64)
    me.loop_triangles.foreach_get('loops', loops)
    verts = np.zeros(len(me.loop_triangles) * 3, np.int64)
    me.loop_triangles.foreach_get('vertices', verts)
    loops, verts = loops.reshape(-1, 3), verts.reshape(-1, 3)
    pixels, points = [], []
    for lt, vt in zip(loops, verts):
        a, b, c = uv[lt]
        lo = np.floor(np.minimum(np.minimum(a, b), c)).astype(int)
        hi = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int)
        xs, ys = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], size - 1) + 1),
                             np.arange(max(lo[1], 0), min(hi[1], size - 1) + 1))
        q = np.stack([xs.ravel(), ys.ravel()], 1).astype(float)
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l1 = ((b[1] - c[1]) * (q[:, 0] - c[0]) + (c[0] - b[0]) * (q[:, 1] - c[1])) / d
        l2 = ((c[1] - a[1]) * (q[:, 0] - c[0]) + (a[0] - c[0]) * (q[:, 1] - c[1])) / d
        l3 = 1 - l1 - l2
        inside = (l1 > -.02) & (l2 > -.02) & (l3 > -.02)
        if not inside.any():
            continue
        lam = np.stack([l1, l2, l3], 1)[inside]
        pixels.append((q[inside, 1] * size + q[inside, 0]).astype(np.int64))
        points.append(lam @ co[vt])
    pixels, points = np.concatenate(pixels), np.concatenate(points)
    first = np.unique(pixels, return_index=True)[1]
    return pixels[first], points[first]


def _face_paint_source(fit):
    """face.glb's face part as pull_face's target was (subdivided smooth twice, scaled and moved by its fit), the
    neck's drop applied, its UVs carried: its triangles, their UVs, its image and its open border's points."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(pb.FACE_SOURCE))
    new = [o for o in bpy.data.objects if o not in before]
    face = next(o for o in new if o.type == 'MESH' and o.name.split('.')[0] in pb.FACE_PARTS)
    image = next(n.image for n in face.active_material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image)
    w, h = image.size
    pixels = np.array(image.pixels[:], np.float32).reshape(h, w, image.channels)[:, :, :3]
    bm = bmesh.new()
    data = face.data.copy()
    data.transform(face.matrix_world)
    bm.from_mesh(data)
    bpy.data.meshes.remove(data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.transform(Matrix.Translation(Vector(fit['offset'])) @ Matrix.Scale(fit['scale'], 4))
    for _ in range(2):
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=1.0)
    for v in bm.verts:
        v.co.z -= float(neck_drop(v.co.z))
    uv_layer = bm.loops.layers.uv.active
    tri_co, tri_uv = [], []
    for loops in bm.calc_loop_triangles():
        tri_co.append([l.vert.co[:] for l in loops])
        tri_uv.append([l[uv_layer].uv[:] for l in loops])
    border = []
    for e in bm.edges:
        if e.is_boundary:
            a, b = (np.array(v.co[:]) for v in e.verts)
            for t in np.linspace(0, 1, 6):
                border.append(a + (b - a) * t)
    bm.free()
    for o in new:
        bpy.data.objects.remove(o)
    tri_co, tri_uv = np.array(tri_co), np.array(tri_uv)
    verts = tri_co.reshape(-1, 3)
    tree = BVHTree.FromPolygons([Vector(p) for p in verts], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(tri_co))])
    return tree, tri_co, tri_uv, pixels, np.array(border)


def _save_preview(rgb, path):
    img = bpy.data.images.new(path.stem, rgb.shape[1], rgb.shape[0], alpha=False)
    img.pixels.foreach_set(np.concatenate([rgb.reshape(-1, 3), np.ones((rgb.shape[0] * rgb.shape[1], 1))], 1)
                           .astype(np.float32).ravel())
    img.filepath_raw = str(path)
    img.file_format = 'PNG'
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save()
    bpy.data.images.remove(img)


def _front_raster(tri_co, lo, hi, res):
    """Front view (looking along +Y) of triangles over x lo..hi, z lo..hi on res x res pixels (row 0 at the
    bottom): per pixel the frontmost triangle (-1 none) and its barycentric weights."""
    tri = np.full((res, res), -1, np.int64)
    bary = np.zeros((res, res, 3))
    depth = np.full((res, res), np.inf)
    px = (tri_co[:, :, 0] - lo[0]) / (hi[0] - lo[0]) * res - .5
    pz = (tri_co[:, :, 2] - lo[1]) / (hi[1] - lo[1]) * res - .5
    for t in range(len(tri_co)):
        a, b, c = np.stack([px[t], pz[t]], 1)
        x0, x1 = max(int(np.floor(min(a[0], b[0], c[0]))), 0), min(int(np.ceil(max(a[0], b[0], c[0]))), res - 1)
        y0, y1 = max(int(np.floor(min(a[1], b[1], c[1]))), 0), min(int(np.ceil(max(a[1], b[1], c[1]))), res - 1)
        if x1 < x0 or y1 < y0:
            continue
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
        l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
        l3 = 1 - l1 - l2
        inside = (l1 >= 0) & (l2 >= 0) & (l3 >= 0)
        y = l1 * tri_co[t, 0, 1] + l2 * tri_co[t, 1, 1] + l3 * tri_co[t, 2, 1]
        closer = inside & (y < depth[ys, xs])
        depth[ys[closer], xs[closer]] = y[closer]
        tri[ys[closer], xs[closer]] = t
        bary[ys[closer], xs[closer]] = np.stack([l1, l2, l3], -1)[closer]
    return tri, bary, depth


def _sample(image, uv):
    ih, iw = image.shape[:2]
    x = (uv[..., 0] % 1.0) * (iw - 1)
    y = (uv[..., 1] % 1.0) * (ih - 1)
    x0, y0 = x.astype(int), y.astype(int)
    x1, y1 = np.minimum(x0 + 1, iw - 1), np.minimum(y0 + 1, ih - 1)
    fx, fy = (x - x0)[..., None], (y - y0)[..., None]
    return ((image[y0, x0] * (1 - fx) + image[y0, x1] * fx) * (1 - fy)
            + (image[y1, x0] * (1 - fx) + image[y1, x1] * fx) * fy)


def _jaw_line(points, seen, front, lo, hi, res, chin):
    """JAW_INK along the jaw's rim seen from the front (front: the head's frontmost y per pixel, row 0 at the
    bottom), per texel point (seen: on the frontmost surface)."""
    cell = (hi - lo) / res
    top = min(int((chin + JAW_FROM - lo[1]) / cell[1]), res - 1)
    rim = np.full(res, np.nan)
    rim_y = np.full(res, np.nan)
    for gx in range(res):
        if abs(lo[0] + (gx + .5) * cell[0]) > JAW_SIDES[1]:
            continue
        column = front[:, gx]
        for r in range(top, 0, -1):
            if np.isfinite(column[r]) and (not np.isfinite(column[r - 1]) or column[r - 1] - column[r] > JAW_STEP):
                rim[gx] = lo[1] + r * cell[1]  # the rim pixel's lower edge
                rim_y[gx] = column[r]
                break
    gx = np.clip(((points[:, 0] - lo[0]) / cell[0] - .5).round().astype(int), 0, res - 1)
    above = points[:, 2] - rim[gx]
    ok = seen & np.isfinite(above) & (above > -JAW_BELOW)
    reach = np.hypot(np.nan_to_num(above), points[:, 1] - np.nan_to_num(rim_y[gx]))
    ink = np.where(ok, JAW_INK * (1 - _smoothstep(np.nan_to_num(above), *JAW_WIDTH))
                   * (1 - _smoothstep(reach, *JAW_REACH))
                   * (1 - _smoothstep(np.abs(points[:, 0]), *JAW_SIDES)), 0.0)
    found = rim[np.isfinite(rim)]
    print(f'Jaw line: {len(found)} rim columns (z {found.min():.4f}..{found.max():.4f}), '
          f'{int((ink > .5).sum())} texels inked')
    return ink


def paint_face(head, fit, frames, opening, neck_z_cut, chin):
    """face.glb's line art (its dark strokes: the nose, the mouth, the chin) seen from the front, projected from
    the front onto the head's front surface, in PAINT_INK over SKIN; the rest of the head plain SKIN."""
    _, tri_co, tri_uv, image, _ = _face_paint_source(fit)
    _smart_uv(head)
    size = PAINT_SIZE
    pixels, points = _texels(head, size)
    eye_z = float(np.mean([frame.o[2] for frame in frames.values()]))
    lo = np.array([-PAINT_HALF_WIDTH, chin - .01])
    hi = np.array([PAINT_HALF_WIDTH, eye_z])
    res = PAINT_FRONT_RES
    # face.glb from the front: its colour, and how far darker than its skin each pixel is (the strokes).
    tri, bary, _ = _front_raster(tri_co, lo, hi, res)
    hit = tri >= 0
    uv = np.einsum('ijk,ijkl->ijl', bary, tri_uv[np.maximum(tri, 0)])
    colour = _sample(image, uv)
    luma = colour @ np.array([.2126, .7152, .0722])
    skin_luma = np.median(luma[hit])
    ink = np.where(hit, _smoothstep(1 - luma / skin_luma, *PAINT_STROKE), 0.0)
    across = lo[0] + (np.arange(res) + .5) / res * (hi[0] - lo[0])
    ink *= (1 - _smoothstep(np.abs(across), *PAINT_SIDES))[None, :]
    # The head from the front: which texels are its frontmost surface there.
    me = head.data
    me.calc_loop_triangles()
    hv = np.zeros(len(me.loop_triangles) * 3, np.int64)
    me.loop_triangles.foreach_get('vertices', hv)
    hco = pb.vertex_co(head)[hv.reshape(-1, 3)]
    _, _, front = _front_raster(hco, lo, hi, res)
    gx = np.clip(((points[:, 0] - lo[0]) / (hi[0] - lo[0]) * res - .5).round().astype(int), 0, res - 1)
    gz = np.clip(((points[:, 2] - lo[1]) / (hi[1] - lo[1]) * res - .5).round().astype(int), 0, res - 1)
    inside = ((points[:, 0] > lo[0]) & (points[:, 0] < hi[0]) & (points[:, 2] > lo[1]) & (points[:, 2] < hi[1]))
    seen = inside & (points[:, 1] <= front[gz, gx] + PAINT_DEPTH)
    fx = (points[:, 0] - lo[0]) / (hi[0] - lo[0]) * res - .5
    fz = (points[:, 2] - lo[1]) / (hi[1] - lo[1]) * res - .5
    x0, z0 = np.clip(np.floor(fx).astype(int), 0, res - 2), np.clip(np.floor(fz).astype(int), 0, res - 2)
    tx, tz = np.clip(fx - x0, 0, 1), np.clip(fz - z0, 0, 1)
    stroke = ((ink[z0, x0] * (1 - tx) + ink[z0, x0 + 1] * tx) * (1 - tz)
              + (ink[z0 + 1, x0] * (1 - tx) + ink[z0 + 1, x0 + 1] * tx) * tz)
    weight = np.where(seen, stroke, 0.0)
    weight *= _smoothstep(points[:, 2] - neck_z_cut, *PAINT_NECK)
    # face.glb's chin line falls on the jaw's underside here (the cel shadow draws that edge): from the chin up only.
    weight *= _smoothstep(points[:, 2] - chin, *PAINT_ABOVE_CHIN)
    weight *= _smoothstep(eye_z - points[:, 2], PAINT_BELOW_EYES[1], PAINT_BELOW_EYES[0])
    weight = np.maximum(weight, _jaw_line(points, seen, front, lo, hi, res, chin))
    for frame in frames.values():
        u, v, w = frame.local(points)
        r = np.hypot(u / opening['a'], v / opening['b'])
        weight *= np.where(np.abs(w) < .01, _smoothstep(r, *PAINT_EYE), 1.0)
    # Padded PAINT_PAD texels out from each UV island, so filtering at the islands' edges takes no skin in.
    grid = np.zeros(size * size)
    grid[pixels] = weight
    grid = grid.reshape(size, size)
    covered = np.zeros(size * size, bool)
    covered[pixels] = True
    covered = covered.reshape(size, size)
    for _ in range(PAINT_PAD):
        grown = grid.copy()
        for axis in (0, 1):
            for shift in (1, -1):
                grown = np.maximum(grown, np.roll(grid, shift, axis))
        grid = np.where(covered, grid, grown)
        covered = covered | (grown > 0)
    skin = np.array(pb.SKIN_LINEAR[:3]) ** (1 / 2.2)
    out = skin + (np.array(PAINT_INK) - skin) * grid.reshape(-1, 1)
    img = bpy.data.images.new(f'{head.name}_paint', size, size, alpha=False)
    img.colorspace_settings.name = 'sRGB'
    img.pixels.foreach_set(np.concatenate([out, np.ones((len(out), 1))], 1).astype(np.float32).ravel())
    img.file_format = 'JPEG'
    img.pack()
    m = bpy.data.materials.new(PAINT_MATERIAL)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    tex = m.node_tree.nodes.new('ShaderNodeTexImage')
    tex.image = img
    m.node_tree.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
    bsdf.inputs['Roughness'].default_value = .8
    head.data.materials.clear()
    head.data.materials.append(m)
    print(f'Face paint on {head.name}: {int((weight > .5).sum())} texels inked')
    return out.reshape(size, size, 3), ink


# --- The eyebrows ---------------------------------------------------------------------------------------------------
# Drawn by the shader (character_toon.gdshader brow_*), so their thickness and colour are the character edit's:
# the head carries each point's place on the brow curve in its second UV map (glTF TEXCOORD_1, Godot UV2) and
# where they may be drawn in COLOR_0.r (the face's front, around the brows; 0 elsewhere, e.g. the back of the
# head, which the front projection would hit too). The curve, seen from the front, over each eye: from
# BROW_INNER to BROW_OUTER (|x| from the eye's centre, in eye half-widths as seen from the front), its height
# over the eye's centre BROW_HEIGHT (inner end, outer end, m) plus BROW_ARCH * sin(pi s).
# UV2: x = (s + 1) / 3, s = 0 at the inner end .. 1 at the outer; y = 0.5 + t / 100, t = mm above the
# centre line (Blender's v; Godot's UV2.y is 1 - v). Both stay in 0..1.
BROW_INNER, BROW_OUTER = -1.05, 1.4
BROW_HEIGHT = (.0088, .0052)
BROW_ARCH = .0052
BROW_MASK = {'normal_front': .15, 'above': -.004, 'below_top': .03}


def brow_coords(head, frames, a):
    co = pb.vertex_co(head)
    normals = _vertex_normals(head)
    left = frames['left'] if frames['left'].o[0] > 0 else frames['right']
    cx, cz = abs(float(left.o[0])), float(left.o[2])
    half = float(np.hypot(left.ex[0], left.ex[2])) * a  # the eye's half-width seen from the front
    x_in, x_out = cx + BROW_INNER * half, cx + BROW_OUTER * half
    s = (np.abs(co[:, 0]) - x_in) / (x_out - x_in)
    sc = np.clip(s, 0, 1)
    centre = cz + BROW_HEIGHT[0] + (BROW_HEIGHT[1] - BROW_HEIGHT[0]) * sc + BROW_ARCH * np.sin(np.pi * sc)
    t = (co[:, 2] - centre) * 1000
    me = head.data
    paint = me.uv_layers.get('UVMap')
    layer = me.uv_layers.new(name='brow')
    me.uv_layers.active = paint
    paint.active_render = True
    loops = np.zeros(len(me.loops), np.int64)
    me.loops.foreach_get('vertex_index', loops)
    uv = np.stack([np.clip((s + 1) / 3, 0, 1), np.clip(.5 + t / 100, 0, 1)], 1)
    layer.data.foreach_set('uv', uv[loops].ravel())
    m = BROW_MASK
    mask = ((-normals[:, 1] > m['normal_front']) & (co[:, 1] < -.01)
            & (co[:, 2] > cz + m['above']) & (co[:, 2] < cz + m['below_top']) & (np.abs(co[:, 0]) < x_out + .01))
    attr = me.color_attributes['Color']
    colour = np.zeros(len(me.vertices) * 4)
    attr.data.foreach_get('color', colour)
    colour = colour.reshape(-1, 4)
    colour[:, 0] = mask.astype(float)
    attr.data.foreach_set('color', colour.ravel())
    print(f'Brows on {head.name}: s 0..1 over |x| {x_in:.4f}..{x_out:.4f}, {int(mask.sum())} vertices may draw')
    return {'uv2': 'x = (s + 1) / 3 (s 0 inner end .. 1 outer end), y = 0.5 - t / 100 in Godot (t mm above the '
                   'brow line); drawn where COLOR_0.r is set (character_toon.gdshader brow_*)',
            'inner_x': round(x_in, 4), 'outer_x': round(x_out, 4), 'height': list(BROW_HEIGHT), 'arch': BROW_ARCH}


# --- The hair on these face bases --------------------------------------------------------------------------------
# The hair parts are fitted to HAIR_FACE (001): on a 002 face base they sank into the forehead (12 mm further
# forward from the head bone). Per face base its normalization.json "hair_fit" maps the hair onto this skull, in
# the head bone's frame: scaled per axis (width, front to back, head bone to crown) and moved so the foreheads
# meet; the assembler puts it into the hair's bind. The skulls are measured over the band SKULL_BAND below the
# crown (the forehead and back on the midline within SKULL_MID).
HAIR_FACE = 'human_female_001'
SKULL_BAND = (.06, .025)
SKULL_MID = .02


def skull(co, origin):
    top = co[:, 2].max()
    band = (co[:, 2] > top - SKULL_BAND[0]) & (co[:, 2] < top - SKULL_BAND[1])
    mid = band & (np.abs(co[:, 0]) < SKULL_MID)
    return {'top': float(top - origin[2]), 'front': float(co[mid, 1].min() - origin[1]),
            'back': float(co[mid, 1].max() - origin[1]), 'width': float(np.abs(co[band, 0]).max())}


def hair_face_skull():
    """The hair's face base's skull and head bone (in a fresh scene: call before a build)."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(OUT / f'face/{HAIR_FACE}/model.glb'))
    mesh = [o for o in bpy.data.objects if o.type == 'MESH'][0]
    rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    bone = [b for b in rig.data.bones if b.name == 'head'][0]
    origin = np.array(rig.matrix_world @ bone.head_local)
    co = np.array([mesh.matrix_world @ v.co for v in mesh.data.vertices])
    return skull(co, origin), origin


def hair_fit(head_co, head_origin, source):
    s1, o1 = source
    s2 = skull(head_co, head_origin)
    scale = np.array([s2['width'] / s1['width'], (s2['back'] - s2['front']) / (s1['back'] - s1['front']),
                      s2['top'] / s1['top']])
    offset = np.array([0.0, s2['front'] - scale[1] * s1['front'], 0.0])
    # hair model space (the source's head bone at o1): v' = o1 + scale * (v - o1) + offset
    origin = o1 - scale * o1 + offset
    columns = np.diag(scale)
    g_columns = [[scale[0], 0, 0], [0, scale[2], 0], [0, 0, scale[1]]]
    g_origin = [origin[0], origin[2], -origin[1]]
    return {'from': HAIR_FACE, 'skull': {k: round(v, 4) for k, v in s2.items()},
            'from_skull': {k: round(v, 4) for k, v in s1.items()},
            'scale': [round(float(v), 4) for v in scale], 'offset': [round(float(v), 4) for v in offset],
            'note': 'hair model space (the hair\'s head bone at its face base\'s): v\' = head + scale * (v - head) + offset; '
                    'godot: the same as a transform, put into the hair\'s skin binds (bind * T)',
            'transform_blender': {'origin': [round(float(v), 6) for v in origin],
                                  'columns': [[round(float(v), 6) for v in c] for c in columns]},
            'transform_godot': {'origin': [round(float(v), 6) for v in g_origin],
                                'columns': [[round(float(v), 6) for v in c] for c in g_columns]}}


# --- The eyes on the skin -------------------------------------------------------------------------------------
# The face is not carved: the eye plate lies on the skin like a decal (its texture's alpha draws the eye). The
# shared plate (eyes/eye_plate.glb) is bent for a cavity and would stand off this face's eye socket by ~4 mm, so
# each face base gets its own plates (face/<id>/eye_plate.glb, the same rings and UVs as v2_eyes.plate_objects):
# every plate vertex sits EYE_LIFT out of the skin along the eye's normal (the skin found by a ray, the fitted
# quadratic where none hits). Per layout key the plate's frame is put on the skin and turned to it (as
# v2_eyes.carve_eye's aim) and lifted until its visible part (within EYE_VISIBLE of the opening) clears the skin
# there by EYE_LIFT. The face base has no layout shape keys (eyes.json "surface": the plates alone move).
EYE_VISIBLE = 1.1
EYE_LIFT = .0004
PLATE_RADII = (0, .2, .4, .6, .8, .92, 1.0)


def _aim(frame, coeff, refit, du, dv):
    if du == 0 and dv == 0:
        return frame, coeff
    moved = v2_eyes.EyeFrame(frame.o, frame.sign, 0.0)
    moved.ex, moved.ez, moved.en = frame.ex.copy(), frame.ez.copy(), frame.en.copy()
    moved.o = frame.point(du, dv, v2_eyes.skin_w(coeff, du, dv)[0])
    k = coeff
    moved.turn_to(frame.en - (k[1] + 2 * k[3] * du + k[4] * dv) * frame.ex - (k[2] + k[4] * du + 2 * k[5] * dv) * frame.ez)
    for _ in range(3):
        k = refit(moved)
        moved.o = moved.point(0, 0, k[0])
        moved.turn_to(moved.en - k[1] * moved.ex - k[2] * moved.ez)
    return moved, refit(moved)


def _plate_rings():
    """The plate's vertices in units of a (x along the eye, z up) as v2_eyes.plate_objects lays them, their UVs,
    and whether each is in the visible part."""
    ratio = v2_eyes.OPENING['b'] / v2_eyes.OPENING['a']
    ext = v2_eyes.PLATE_EXTENT
    pts, uvs, seen = [], [], []
    for r in PLATE_RADII:
        for j in range(1 if r == 0 else v2_eyes.SEGMENTS):
            t = 2 * math.pi * j / v2_eyes.SEGMENTS
            x, z = r * ext * math.cos(t), r * ext * math.sin(t) * ratio
            pts.append((x, z))
            uvs.append(((x / ext + 1) / 2, (z / (ext * ratio) + 1) / 2))
            seen.append(r * ext <= EYE_VISIBLE + 1e-6)
    return np.array(pts), uvs, np.array(seen)


def _skin_at(tree, frame, coeff, u, v):
    """The skin's height (w along the frame's normal) under the points (u, v) of the frame."""
    out = np.empty(len(u))
    for i, (uu, vv) in enumerate(zip(u, v)):
        hit = tree.ray_cast(Vector(frame.point(uu, vv, .015)), Vector(-frame.en), .04)
        out[i] = (np.array(hit[0]) - frame.o) @ frame.en if hit[0] is not None else v2_eyes.skin_w(coeff, uu, vv)[0]
    return out


def _plate_depths(tree, frame, coeff):
    """Per plate vertex its depth behind the plate's origin (units of a: the plate's local Y) for a plate lying
    EYE_LIFT out of the skin, and the origin's height w0."""
    a = v2_eyes.OPENING['a']
    pts, _, _ = _plate_rings()
    skin = _skin_at(tree, frame, coeff, pts[:, 0] * a, pts[:, 1] * a) + EYE_LIFT
    w0 = float(skin[0])
    return (w0 - skin) / a, w0


def _key_lift(tree, frame, coeff, depth, t):
    """The plate's origin height in the eye frame moved by t (on the skin, turned, scaled) so its visible part
    clears the skin by EYE_LIFT."""
    a = v2_eyes.OPENING['a']
    s = 1 + t['size']
    c, sn = math.cos(math.radians(t['tilt'])), math.sin(math.radians(t['tilt']))
    pts, _, seen = _plate_rings()
    x, z = pts[seen, 0] * a * s, pts[seen, 1] * a * s
    u, v = c * x - sn * z, sn * x + c * z
    skin = _skin_at(tree, frame, coeff, u, v)
    return float(np.max(skin + a * s * depth[seen])) + EYE_LIFT


def _plate_object(name, depth, mirror):
    pts, uvs, _ = _plate_rings()
    verts = [(mirror * x, y, z) for (x, z), y in zip(pts, depth)]
    seg = v2_eyes.SEGMENTS
    faces = [(0, 1 + j, 1 + (j + 1) % seg) for j in range(seg)]
    for ring in range(1, len(PLATE_RADII) - 1):
        base, nxt = 1 + (ring - 1) * seg, 1 + ring * seg
        for j in range(seg):
            j1 = (j + 1) % seg
            faces.append((base + j, nxt + j, nxt + j1, base + j1))
    faces = [tuple(reversed(f)) for f in faces] if mirror < 0 else faces
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    uv = mesh.uv_layers.new(name='UVMap')
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            uv.data[li].uv = uvs[mesh.loops[li].vertex_index]
    mesh.shade_smooth()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def export_plates(path, depths):
    objects = [_plate_object('EyeL', depths['left'], 1), _plate_object('EyeR', depths['right'], -1)]
    material = bpy.data.materials.new('eye_plate')
    for obj in objects:
        obj.data.materials.append(material)
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False, export_yup=True)
    for obj in objects:
        bpy.data.objects.remove(obj)
    print('V2_EXPORT', v2.rel(path))


def surface_eyes(head, face_id, centre):
    """The eye frames on the uncarved face, its own plates (exported) and the eyes.json data."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    spec = dict(pb.EYE_SPEC, centre=centre)
    v2_eyes.FACES[face_id] = spec
    k = spec.get('opening_scale', 1.0)
    v2_eyes.OPENING.update(a=v2_eyes.BASE_OPENING['a'] * k, b=v2_eyes.BASE_OPENING['b'] * k)
    try:
        bm = bmesh.new()
        bm.from_mesh(head.data)
        co = np.array([v.co[:] for v in bm.verts])
        tree = BVHTree.FromBMesh(bm)
        hidden = v2_eyes.face_visibility(bm, tree)
        visible = np.zeros(len(bm.verts), bool)
        for f, h in zip(bm.faces, hidden):
            if not h:
                for vert in f.verts:
                    visible[vert.index] = True
        bm.free()
        sides, depths, frames = {}, {}, {}
        scale = spec.get('layout_scale', 1.0)

        def refit(f):
            return v2_eyes.fit_skin(f, co, visible)[0]
        for side, sign in (('left', 1), ('right', -1)):
            frame, coeff, used = v2_eyes.place_frame(co, visible, tree, spec, sign)
            depth, w0 = _plate_depths(tree, frame, coeff)
            layout = {}
            for key, t in v2_eyes.layout_keys(frame, scale):
                f_t, k_t = _aim(frame, coeff, refit, *t['offset'])
                turned = v2_eyes.transformed_frame(f_t, dict(t, offset=(0.0, 0.0)))
                kw = _key_lift(tree, f_t, k_t, depth, t)
                blender, godot = v2_eyes.godot_transform(turned, kw, 1 + t['size'])
                layout[key] = {'transform_blender': blender, 'transform_godot': godot, 'room': 0.0}
            print(f'{head.name} eye {side}: plate depth {depth.min() * 1000 * v2_eyes.OPENING["a"]:.2f} to '
                  f'{depth.max() * 1000 * v2_eyes.OPENING["a"]:.2f} mm behind its centre')
            depths[side] = depth
            frames[side] = frame
            sides[side] = (frame, coeff, used, {'plate_w': w0, 'border_r': [0.0, 0.0], 'room': 0.0, 'layout': layout})
        path = OUT / f'face/{face_id}/eye_plate.glb'
        export_plates(path, depths)
        eyes = v2_eyes.eyes_data(face_id, sides, 0)
        eyes['surface'] = True
        eyes.pop('cavity', None)
        eyes['plate'].update(path=v2.rel(path), lift=EYE_LIFT, visible=EYE_VISIBLE)
        eyes['layout']['extent']['eye_size'] = {k: round(v * scale, 4) for k, v in EYE_SIZE.items()}
        return eyes, frames
    finally:
        v2_eyes.OPENING.update(v2_eyes.BASE_OPENING)


def eye_regions_key(head, frames, opening):
    """A marker shape key (eye_region) moving the skin under each plate a hair: face_shape_keys finds the eye
    regions by the eye_* keys' moved vertices. Removed after it."""
    co = pb.vertex_co(head)
    marked = co.copy()
    for frame in frames.values():
        u, v, w = frame.local(co)
        r = np.hypot(u / opening['a'], v / opening['b'])
        under = (r <= v2_eyes.PLATE_EXTENT) & (np.abs(w) < .006)
        marked[under] += 1e-5 * frame.en
    if head.data.shape_keys is None:
        head.shape_key_add(name='Basis', from_mix=False)
    block = head.shape_key_add(name='eye_region', from_mix=False)
    block.data.foreach_set('co', marked.ravel())
    return block


# --- Build ---------------------------------------------------------------------------------------------

# The armpit (brc.skin's distance weights let the arm bone reach the torso's side and leave the underarm half on
# the shoulder, so lowering the arm pulls the side in and folds the underarm into it): below the arm's axis
# (fully ARMPIT_BELOW under it, none ARMPIT_ABOVE over it) the arm bone's weight becomes a ramp across the
# armpit, none on the torso side (|x| up to pit - ARMPIT_RAMP[0]) and all of it on the underarm (from
# pit + ARMPIT_RAMP[1]); the weight taken off goes to UpperChest, the weight added comes off the others.
ARMPIT_RAMP = (.004, .026)
ARMPIT_BELOW, ARMPIT_ABOVE = -.012, .012
ARMPIT_DEPTH = .05  # down from the armpit (the hips and thighs further down stay as brc.skin made them)


def armpit_weights(mesh, spec):
    names = [g.name for g in mesh.vertex_groups]
    n = len(mesh.data.vertices)
    w = np.zeros((n, len(names)))
    for v in mesh.data.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    co = pb.vertex_co(mesh)
    arm = spec['arm']
    pit_x, _ = arm['pit']
    below = 1 - _smoothstep(co[:, 2] - arm['z'], ARMPIT_BELOW, ARMPIT_ABOVE)
    target = _smoothstep(np.abs(co[:, 0]), pit_x - ARMPIT_RAMP[0], pit_x + ARMPIT_RAMP[1])
    chest = names.index('UpperChest')
    changed = 0
    for side, sign in (('Left', 1), ('Right', -1)):
        k = names.index(side + 'Arm')
        mine = ((co[:, 0] * sign > 0) & (below > 0) & (np.abs(co[:, 0]) < pit_x + .06)
                & (co[:, 2] > arm['pit'][1] - ARMPIT_DEPTH))
        a = w[mine, k]
        new = a * (1 - below[mine]) + target[mine] * below[mine]
        rest = w[mine].sum(1) - a
        others = w[mine].copy()
        others[:, k] = 0
        # less arm: the difference to UpperChest; more arm: the others scaled down to make room
        scale = np.where(rest > 1e-6, np.clip((1 - new) / np.maximum(rest, 1e-6), 0, None), 0)
        grow = new > a
        others[grow] *= scale[grow, None]
        others[~grow, chest] += (a - new)[~grow]
        others[:, k] = new
        others /= others.sum(1, keepdims=True)
        changed += int((np.abs(new - a) > .01).sum())
        w[mine] = others
    for g, name in enumerate(names):
        group = mesh.vertex_groups[name]
        nz = np.nonzero(w[:, g] > 1e-4)[0]
        zero = np.nonzero(w[:, g] <= 1e-4)[0]
        group.remove([int(i) for i in zero])
        for i in nz:
            group.add([int(i)], float(w[i, g]), 'REPLACE')
    print(f'Armpit weights: {changed} vertices changed')


def rig_for(spec, name):
    use_skeleton(spec)
    rig = be.build_armature(v2.STANDARD_BONES, Vector((0, 0, 0)))
    rig.name = name
    return rig


# The head's neck column (from the loop up under the jaw), smoothed after straighten_neck: the decimated Tripo
# neck is lumpy there and the flat toon shading draws every lump as a patch.
NECK_SMOOTH_OUT = .008     # out from the loop's radius
NECK_SMOOTH_SPAN = .04     # up from the loop (the head)
NECK_SMOOTH_BODY_SPAN = .012  # down from the loop (the body, above the collarbones)
NECK_SMOOTH_ITERATIONS = 30


def smooth_neck_column(obj, neck, below=False):
    co = pb.vertex_co(obj)
    above = co[:, 2] - neck['z']
    out = np.linalg.norm(co[:, :2] - np.array(neck['centre']), axis=1) - neck['radius']
    if below:
        movable = (above < -1e-6) & (above > -NECK_SMOOTH_BODY_SPAN) & (out < NECK_SMOOTH_OUT)
    else:
        movable = (above > 1e-6) & (above < NECK_SMOOTH_SPAN) & (out < NECK_SMOOTH_OUT)
    pb.taubin(obj, movable, NECK_SMOOTH_ITERATIONS)
    print(f'Neck column smoothed on {obj.name}: {int(movable.sum())} vertices')


def build(sex, profile, hair_source):
    src = pb.SEXES[sex]
    obj = pb.import_joined(src['source'], f'base002_{sex}')
    fit = pb.pull_face(obj, src['ears'])
    shorts = clothes_parts(obj)
    shorten_neck(obj)
    stretch_arms(obj, SEXES[sex])
    spec = stretched(SEXES[sex])
    shorten_thumbs(obj, spec)
    co = pb.vertex_co(obj)
    chin = float(co[(np.abs(co[:, 0]) < .004) & (co[:, 2] > NECK_Z) & (co[:, 1] < -.02), 2].min())
    top = float(co[:, 2].max())
    if profile is None:
        centre, radius, rmin, rmax = v2.measure_loop(obj, NECK_Z)
        neck = {'z': NECK_Z, 'centre': [0.0, round(float(centre[1]), 3)], 'radius': round(float(radius), 3),
                'loop_vertices': v2.LOOP_VERTICES}
        profile = make_profile(neck, chin, top)
    neck = profile['neck_cut']
    body = v2.cut_part(obj, NECK_Z, 'below', 'Body')
    head = v2.cut_part(obj, NECK_Z, 'above', 'Head_' + spec['face_id'])
    bpy.data.objects.remove(obj)
    for part, key in ((body, 'body'), (head, 'head')):
        pb.decimate(part, pb.TARGET_FACES[key])
        pb.flatten_cut(part, NECK_Z)
        pb.fill_small_holes(part, NECK_Z)
        pb.despike(part, NECK_Z, *((.35, 4, 0.0) if key == 'head' else (.9, 4, -2.0)))

    paint_shorts(body, shorts)

    # The body: skinned on its own skeleton, the fists baked, the clips; then the neck as the profile's.
    rig = rig_for(spec, 'standard_v2_' + sex)
    feet = brc.skin(body, rig, skin_spec(spec))
    armpit_weights(body, spec)
    brc.bake_fists(rig, body, FINGER_CURL, v2.fist_turns())
    brc.create_animations(rig, body, feet, v2.CLIPS)
    rig['looping_clips'] = [name for name, *_ in v2.CLIPS]
    loop = v2.snap_neck(body, NECK_Z, neck, neck['centre'], src['adapt'])
    pb.relax_neck(body, NECK_Z)
    smooth_neck_column(body, neck, below=True)
    v2.body_weights(body, neck, loop)
    v2.seam_normals(body, neck, loop)
    body_shape_keys(body, neck, loop, spec)
    v2.neck_thin_key(body, neck, loop, v2.NECK_THIN_REACH['body'])
    cel_shade(body, [head])
    v2.skin_to(body, rig)
    v2.rename_bones(rig)
    rig.data.name = 'standard_v2'
    v2.export_glb(OUT / f'rigs/standard_v2_{sex}.glb', rig, body, True, vertex_color='ACTIVE')
    v2.export_glb(OUT / f'body/{spec["body_id"]}/model.glb', rig, body, True, vertex_color='ACTIVE')
    source = src['source']
    v2.write_json(OUT / f'body/{spec["body_id"]}/normalization.json', dict(
        v2.normalization('body', spec['body_id'], source, neck, 1.0, [0.0, 0.0, 0.0],
                         {'sex': sex, 'rig': v2.rel(OUT / f'rigs/standard_v2_{sex}.glb'),
                          'skeleton': {'arm': spec['arm'], 'hand': spec['hand'], 'leg': spec['leg']},
                          'tripo_parts': 'face attribute tripo_part (the source part index)'}),
        profile=PROFILE_ID, version=PROFILE_VERSION, tool=v2.rel(Path(__file__))))

    # The face base: eyes, the neck, Neck / Head weights, shape keys, on the shared torso bones.
    eye_z = chin + .43 * (top - chin)
    eyes, eye_frames = surface_eyes(head, spec['face_id'], (pb.EYE_SPEC['centre'][0], round(eye_z, 4)))
    hloop = v2.snap_neck(head, NECK_Z, neck, neck['centre'], src['adapt'])
    pb.relax_neck(head, NECK_Z)
    thin_x = v2.straighten_neck(head, neck, hloop)
    smooth_neck_column(head, neck)
    v2.head_weights(head, neck, hloop)
    v2.seam_normals(head, neck, hloop)
    v2.neck_thin_key(head, neck, hloop, v2.NECK_THIN_REACH['head'], thin_x)
    k = pb.EYE_SPEC.get('opening_scale', 1.0)
    marker = eye_regions_key(head, eye_frames, {'a': v2_eyes.BASE_OPENING['a'] * k, 'b': v2_eyes.BASE_OPENING['b'] * k})
    eyes['face_shape'] = v2.face_shape_keys(head, neck, hloop, eyes, profile['body_chin_z'])
    head.shape_key_remove(marker)
    paint, strokes = paint_face(head, fit, eye_frames, {'a': v2_eyes.BASE_OPENING['a'] * k, 'b': v2_eyes.BASE_OPENING['b'] * k},
                       NECK_Z, chin)
    _save_preview(paint, pb.OUT / f'paint/{spec["face_id"]}.png')
    _save_preview(np.repeat(1 - strokes[:, :, None], 3, 2), pb.OUT / f'paint/{spec["face_id"]}_strokes.png')
    cel_shade(head, [body])
    eyes['brows'] = brow_coords(head, eye_frames, eyes['opening']['a'])
    hrig = rig_for(stretched(SEXES['male']), 'standard_v2_head')
    v2.bake_rest_without_mesh(hrig)
    v2.skin_to(head, hrig)
    v2.rename_bones(hrig)
    hrig.data.name = 'standard_v2'
    face_id = spec['face_id']
    v2.export_glb(OUT / f'face/{face_id}/model.glb', hrig, head, False, vertex_color='ACTIVE')
    data = v2.normalization('head', face_id, source, neck, 1.0, [0.0, 0.0, 0.0],
                            {'sex': sex, 'chin_z': round(chin, 4), 'top_z': round(top, 4),
                             'height': round(top - chin, 4), 'face_fit': fit,
                             'hair_fit': hair_fit(pb.vertex_co(head), np.array(bones_for(spec)['Head'][0]), hair_source),
                             'face_source': v2.rel(pb.FACE_SOURCE)})
    v2.write_json(OUT / f'face/{face_id}/normalization.json', dict(data, part='face', id=face_id, profile=PROFILE_ID,
                                                                  version=PROFILE_VERSION, tool=v2.rel(Path(__file__))))
    v2.write_json(OUT / f'face/{face_id}/eyes.json', dict(
        {'standard': v2.STANDARD, 'version': PROFILE_VERSION, 'profile': PROFILE_ID, 'face': face_id,
         'eye_set': spec['eye_set'], 'sex': sex, 'lash_length': v2_eyes.LASH_DEFAULT[sex],
         'plate': v2.rel(OUT / 'eyes/eye_plate.glb'),
         'coordinates': 'as face/human_*_001/eyes.json', 'tool': v2.rel(Path(__file__))}, **eyes))
    return profile


def make_profile(neck, chin, top):
    base = json.loads((OUT / 'profiles/standard.json').read_text(encoding='utf-8'))
    profile = dict(base)
    profile.update({
        'id': PROFILE_ID, 'version': PROFILE_VERSION,
        'source': v2.rel(pb.SEXES['male']['source']), 'source_sha256': v2.sha256(pb.SEXES['male']['source']),
        'rig': {sex: v2.rel(OUT / f'rigs/standard_v2_{sex}.glb') for sex in SEXES},
        'rig_note': 'one rest per sex (the limbs); the torso, neck and head bones are the same',
        'neck_cut': neck,
        'head_reference': {'chin_z': round(chin, 3), 'top_z': round(top, 3), 'height': round(top - chin, 3)},
        'body_chin_z': round(chin, 3),
        'faces': {'male': SEXES['male']['face_id'], 'female': SEXES['female']['face_id']},
        'bodies': {'male': SEXES['male']['body_id'], 'female': SEXES['female']['body_id']},
    })
    profile['eyes'] = dict(base['eyes'], layout=dict(base['eyes']['layout'], eye_size_extent=EYE_SIZE))
    v2.write_json(OUT / 'profiles/standard_v2.json', profile)
    return profile


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    sexes = argv or ['male', 'female']
    profile = None
    path = OUT / 'profiles/standard_v2.json'
    if 'male' not in sexes and path.exists():
        profile = json.loads(path.read_text(encoding='utf-8'))
    hair_source = hair_face_skull()
    for sex in ('male', 'female'):
        if sex in sexes:
            profile = build(sex, profile, hair_source)


if __name__ == '__main__':
    main()
