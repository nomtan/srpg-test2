"""Character v2 Step 1: the `standard` skeleton, the body / head split and swappable heads.

Sources (never overwritten):
  assets/characters/tripo/base/standard_male/001/model_whole.glb   base body (bald, T-pose, height 1.0)
  assets/characters/tripo/base/standard_female/001/model.glb        female base body (same skeleton)
  assets/characters/tripo/characters/<id>/model.glb                 heads of test2 / test4 / noa_001
Outputs (assets/characters/v2/):
  profiles/standard.json                 the profile (neck cut, head reference, bone names)
  rigs/standard_v1.glb                   the standard skeleton (rest pose fixed) + the whole base mesh, skinned
  body/base_standard_male_001/model.glb  the base body below the neck cut, skinned, idle / walk / run
  body/base_standard_female_001/...      the female base body, fitted onto the same skeleton (FEMALE)
  face/human_{male,female}_001/          the face bases (the female base body's head with eye cavities, v2_eyes.py, and
                                         the ears' paint and type key, v2_ears.py; the male face is the same head):
                                         model.glb, normalization.json, eyes.json
  eyes/eye_plate.glb, eyes/placeholder_{male,female}/   the eye plates and the placeholder eye textures
  eyes/types/<id>/<sex>/                 the eye types' textures per sex (v2_eyes.EYE_TYPES; --only eye_types)
  head/<id>/model.glb                    a head of a whole character (1D) above the neck cut, Neck / Head only

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/build_v2_parts.py -- [--only base female eyes test2 ...]

The bone names, the hand / fist handling, the skin and the clips come from build_rigged_character.py
(imported, not copied), so the standard skeleton drives the same shared clips and SwordCombat. Only the
bone placement is new: one symmetric rest pose measured on the base body, used by every part.

Blender axes as in build_rigged_character.py: the character faces -Y, its left is +X, up is +Z. glTF
(and Godot) turn that into x = x, y = z, z = -y.

The neck: every part is cut at the profile's height and the cut's boundary loop is moved onto one circle
(centre, radius, `loop_vertices` points at fixed angles) on both sides, so any head meets any body vertex
for vertex. The cut stays open. The body's loop and the head's loop are skinned to the Neck bone only; the
head blends from Neck to Head above it, so scaling the Head bone (Godot: head_scale_modifier.gd) never
moves the seam.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.dont_write_bytecode = True  # leave the tracked __pycache__ alone
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_enemy as be  # noqa: E402
import build_rigged_character as brc  # noqa: E402
import v2_body_paint  # noqa: E402
import v2_ears  # noqa: E402
import v2_eyes  # noqa: E402

ROOT = be.ROOT
OUT = ROOT / 'assets/characters/v2'
BASE_ID = 'base_standard_male_001'
# The face bases (race x sex), cut from the base bodies' heads.
MALE_FACE = 'human_male_001'
FEMALE_FACE = 'human_female_001'
EYE_SETS = {MALE_FACE: 'placeholder_male', FEMALE_FACE: 'placeholder_female'}
BASE_SOURCE = ROOT / 'assets/characters/tripo/base/standard_male/001/model_whole.glb'
PROFILE_ID = 'standard'
PROFILE_VERSION = 1
STANDARD = 'character_v2'

# --- The standard skeleton ----------------------------------------------------------------------
# Measured on the base body (height 1.0): crotch 0.475, the waist narrowest at z 0.63, the shoulder
# joint at |x| 0.125, the arms level just behind the midline (y 0.022, z 0.778 at the shoulder to 0.74 at
# the fingers): elbow 0.25, wrist 0.35, knuckles 0.442, fingertips 0.488. The thumb hangs low in front of
# the palm (y < -0.005, z 0.72-0.733, x 0.37-0.443), the little finger spreads behind (y 0.045-0.075,
# x 0.41-0.44). Knee 0.29, ankle 0.075, the feet splay out to |x| 0.135. The neck (centre y 0.023, radius
# 0.035) runs from the collarbones (z 0.835) to the chin (0.865); the head is 0.135 tall (7.4 heads).
# Head's head sits at the chin so scaling the head keeps the chin's height (the sheet's formula).
STANDARD_BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, 0, .49), (0, -.005, .57), 'Root', .07),
    'Spine': ((0, -.005, .57), (0, -.005, .65), 'Hips', .07),
    'Chest': ((0, -.005, .65), (0, 0, .73), 'Spine', .08),
    'UpperChest': ((0, 0, .73), (0, .015, .82), 'Chest', .08),
    'Neck': ((0, .015, .82), (0, .02, .865), 'UpperChest', .03),
    'Head': ((0, .02, .865), (0, .02, 1.0), 'Neck', .08),
}
_LEFT = {
    'Shoulder': ((.025, .015, .79), (.125, .022, .778), 'UpperChest', .03),
    'Arm': ((.125, .022, .778), (.25, .025, .757), 'Shoulder', .035),
    'ForeArm': ((.25, .025, .757), (.35, .022, .748), 'Arm', .03),
    'ForeArmTwist1': ((.2833, .024, .754), (.3167, .023, .751), 'ForeArm', .03),
    'ForeArmTwist2': ((.3167, .023, .751), (.35, .022, .748), 'ForeArm', .03),
    'Hand': ((.35, .022, .748), (.442, .02, .738), 'ForeArm', .025),
    'Fingers1': ((.442, .02, .738), (.465, .02, .739), 'Hand', .01),
    'Fingers2': ((.465, .02, .739), (.488, .02, .739), 'Fingers1', .01),
    'Thumb1': ((.375, -.005, .733), (.41, -.028, .727), 'Hand', .008),
    'Thumb2': ((.41, -.028, .727), (.443, -.045, .725), 'Thumb1', .008),
    'Pinky': ((.41, .05, .738), (.44, .068, .738), 'Hand', .008),
    'UpLeg': ((.085, 0, .47), (.09, .005, .29), 'Hips', .05),
    'Leg': ((.09, .005, .29), (.118, .02, .075), 'UpLeg', .04),
    'Foot': ((.118, .02, .075), (.13, -.04, .02), 'Leg', .03),
    'Toe': ((.13, -.04, .02), (.135, -.085, .01), 'Foot', .02),
}
# Symmetric by construction: the right side mirrors the left across x = 0.
for _side, _s in (('Left', 1), ('Right', -1)):
    for _part, (_head, _tail, _parent, _radius) in _LEFT.items():
        STANDARD_BONES[_side + _part] = ((_s * _head[0], _head[1], _head[2]), (_s * _tail[0], _tail[1], _tail[2]),
                                         _parent if _parent == 'UpperChest' or _parent == 'Hips' else _side + _parent, _radius)
STANDARD_BONES.update({
    # The cloth chains stay for the shared clips; the base body has no cloth, so they hold no vertices.
    'Cape1': ((0, .07, .58), (0, .08, .42), 'Hips', None),
    'Cape2': ((0, .08, .42), (0, .09, .27), 'Cape1', None),
    'Cape3': ((0, .09, .27), (0, .10, .14), 'Cape2', None),
    'Tabard1': ((0, -.08, .56), (0, -.085, .40), 'Hips', None),
    'Tabard2': ((0, -.085, .40), (0, -.09, .25), 'Tabard1', None),
    # Attachment bones for race parts (tail, wings, horns). No weights.
    'Tail1': ((0, .06, .50), (0, .10, .44), 'Hips', None),
    'Tail2': ((0, .10, .44), (0, .14, .38), 'Tail1', None),
    'Tail3': ((0, .14, .38), (0, .17, .32), 'Tail2', None),
    'WingL': ((.04, .07, .74), (.12, .12, .80), 'UpperChest', None),
    'WingR': ((-.04, .07, .74), (-.12, .12, .80), 'UpperChest', None),
    'HornSocket': ((0, -.01, .975), (0, -.02, 1.02), 'Head', None),
})
ATTACHMENT_BONES = ['Tail1', 'Tail2', 'Tail3', 'WingL', 'WingR', 'HornSocket']

STANDARD_SKIN_SEGMENTS = {'LeftForeArm': ((.25, .025, .757), (.2833, .024, .754)),
                          'RightForeArm': ((-.25, .025, .757), (-.2833, .024, .754))}
# The hand's centre line is y 0.02; the three middle fingers lie within y -0.004 to 0.042, the thumb in
# front of y -0.01 (across < -0.03), the little finger behind y 0.048 (across > 0.028).
STANDARD_HANDS = {'wrist': .35, 'wrist_blend': .01, 'knuckle': .442, 'middle': .465, 'blend': .004,
                  'thumb_y': -.03, 'thumb_slope': 0, 'thumb_u': (.372, .452), 'thumb_joint': .41, 'pinky_y': .028, 'pinky_u': .405,
                  'centre': {'Left': .02, 'Right': .02}, 'top': .78, 'bottom': .70}

STANDARD_SPEC = {
    'bones': STANDARD_BONES, 'hands': STANDARD_HANDS, 'skin_segments': STANDARD_SKIN_SEGMENTS,
    # The whole-body skin (rig file): the head above the chin. The parts replace this at the neck.
    'head_blend': .85, 'head_full': .875, 'head_reach': .06,
    # No cloth: back_y and side_x out of reach, no tabard.
    'cloth': {'top': .40, 'blend': .06, 'floor': .09, 'leg_radius': .085, 'back_y': 1, 'front_y': -1,
              'tabard_x': 0, 'side_x': 1, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': []},
}

# --- The fist ---------------------------------------------------------------------------------------
# The fingers curl as brc.FIST (the curled middle phalanges end up under the palm: x 0.424-0.45, z
# 0.703-0.721). On this body brc.FIST's thumb sticks straight out of the palm and its little finger,
# curled less than the others, hangs apart behind the fist; both are set here instead.
# The thumb is aimed (left side, T-pose armature coordinates; the right mirrors): Thumb1 down toward the
# curled index finger, Thumb2 in across it. The mesh's thumb is shorter than its bones, so the targets lie
# past where the skin ends up (the thumb's skin then lies against the front of the index finger).
THUMB_AIM = {'Thumb1': (.414, -.002, .702), 'Thumb2': (.452, .036, .684)}
# The little finger: swung in toward the ring finger (about Z, before the curl), then curled as far as
# the other fingers' two joints together.
PINKY = {'swing': .25, 'curl': 1.15}


def fist_turns():
    """The thumb and little finger bones' turns (armature axes, relative to the parent like apply_pose)."""
    turns = {}
    for side, sign in (('Left', 1), ('Right', -1)):
        def point(p):
            return Vector((sign * p[0], p[1], p[2]))
        head1, tail1 = point(STANDARD_BONES['LeftThumb1'][0]), point(STANDARD_BONES['LeftThumb1'][1])
        tail2 = point(STANDARD_BONES['LeftThumb2'][1])
        joint, tip = point(THUMB_AIM['Thumb1']), point(THUMB_AIM['Thumb2'])
        q1 = (tail1 - head1).rotation_difference(joint - head1)
        # Thumb2 turns after Thumb1 (its turn is relative to the parent's).
        q2 = (tail2 - tail1).rotation_difference(q1.inverted() @ (tip - joint))
        turns[side + 'Thumb1'], turns[side + 'Thumb2'] = q1, q2
        # -Z on the left turns the finger (pointing out +X and back +Y) forward toward the ring finger.
        turns[side + 'Pinky'] = brc.rot(brc.Y, sign * PINKY['curl']) @ brc.rot(brc.Z, -sign * PINKY['swing'])
    return turns


def bake_fists(rig, mesh):
    """brc.bake_fists with the thumb and little finger of fist_turns."""
    fingers = {k: v for k, v in brc.FIST.items() if k in ('Fingers1', 'Fingers2')}
    brc.bake_fists(rig, mesh, fingers, fist_turns())


# --- The clips --------------------------------------------------------------------------------------
# Walk and run from gait-cycle curves (sagittal joint angles in degrees against % of the stride from the
# heel strike, after the usual clinical gait data; the run is a jog with ~38% stance and a short flight),
# instead of brc's sine gait, whose stiff thigh swing, late knee and wide track read as mechanical.
# hip: flexion +, knee: flexion +, ankle: dorsiflexion + (toes up), toe: the toes bending up at push-off.
WALK_CURVES = {
    'hip': [(0, 26), (10, 24), (25, 12), (40, 0), (52, -10), (60, -6), (70, 8), (82, 26), (92, 29)],
    'knee': [(0, 4), (12, 16), (25, 10), (40, 5), (50, 9), (60, 34), (70, 58), (78, 54), (88, 22), (96, 6)],
    'ankle': [(0, 0), (7, -6), (20, 3), (40, 9), (50, 5), (58, -10), (64, -16), (72, -4), (82, 2), (94, 1)],
    'toe': [(0, 0), (42, 2), (52, 18), (60, 28), (66, 12), (72, 0), (90, 0)],
}
RUN_CURVES = {
    'hip': [(0, 32), (12, 24), (26, 8), (38, -8), (46, -9), (56, 4), (68, 26), (80, 42), (90, 40)],
    'knee': [(0, 20), (12, 38), (24, 28), (36, 18), (46, 42), (58, 85), (68, 100), (78, 82), (88, 42), (96, 24)],
    'ankle': [(0, 4), (10, 14), (24, 10), (36, -14), (44, -22), (54, -10), (68, 4), (84, 6), (94, 4)],
    'toe': [(0, 0), (28, 4), (36, 20), (42, 14), (50, 0), (90, 0)],
}
# lean: torso pitch (rad). adduct: each thigh turned in so the feet land near the centre line (the rest
# pose stands wide). yaw / roll: pelvis turn and side tilt, the chest countering both. arm: shoulder swing
# about `arm_bias` (+ back). down: arms lowered from the T-pose. elbow: (bend, extra on the forward swing).
# forward: the forward-swung hand drifting in toward the centre. hop: flight height (run).
NATURAL_WALK = {'curves': WALK_CURVES, 'lean': .04, 'adduct': .1, 'yaw': .08, 'roll': .035, 'arm': .3,
                'arm_bias': .04, 'down': 1.32, 'elbow': (.22, .3), 'forward': .1, 'head': -.02, 'hop': 0.0}
NATURAL_RUN = {'curves': RUN_CURVES, 'lean': .16, 'adduct': .08, 'yaw': .12, 'roll': .03, 'arm': .62,
               'arm_bias': .12, 'down': 1.32, 'elbow': (1.4, .3), 'forward': .3, 'head': -.12, 'hop': .03}


def curve_at(keys, u):
    """A looping Catmull-Rom curve through (percent, value) keys, at u in [0, 1). Returns radians."""
    x = u * 100
    n = len(keys)
    i = max(k for k in range(n) if keys[k][0] <= x) if x >= keys[0][0] else n - 1

    def key(k):
        # Keys past either end wrap round by a whole stride.
        return keys[k % n][0] + 100 * (k // n), keys[k % n][1]
    (x0, p0), (x1, p1), (x2, p2), (x3, p3) = key(i - 1), key(i), key(i + 1), key(i + 2)
    if x < x1:
        x += 100
    t = (x - x1) / (x2 - x1)
    # Tangents scaled to the uneven key spacing.
    m1 = (p2 - p0) / (x2 - x0) * (x2 - x1)
    m2 = (p3 - p1) / (x3 - x1) * (x2 - x1)
    t2, t3 = t * t, t * t * t
    value = (2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2
    return math.radians(value)


def natural_gait(style):
    """A stride starting at the left heel strike (as brc.gait), the legs from the gait curves."""
    curves = style['curves']

    def pose_at(frame, frames):
        u = frame / frames
        phase = 2 * math.pi * u
        c, s = math.cos(phase), math.sin(phase)
        lean, yaw = style['lean'], style['yaw'] * c
        # The swing side's hip drops a little (-roll at the left mid-stance); the spine keeps the head level.
        pitch, roll = lean * .25, -style['roll'] * s
        pose = {'Hips': (pitch, roll, -yaw), 'Spine': (lean * .4, -roll * .6, yaw * .9),
                'Chest': (lean * .35, -roll * .5, yaw * 1.1), 'Neck': (style['head'] * .4, 0, -yaw * .4),
                'Head': (style['head'] * .6, 0, -yaw * .6)}
        for side, offset, sign in (('Left', 0.0, 1), ('Right', .5, -1)):
            at = (u + offset) % 1
            hip, knee = curve_at(curves['hip'], at), curve_at(curves['knee'], at)
            ankle, toe = curve_at(curves['ankle'], at), curve_at(curves['toe'], at)
            # The thigh is counted from the vertical (the pelvis' pitch and tilt taken back out); +Y turns
            # the left leg's foot in toward the centre.
            adduct = sign * style['adduct']
            pose[side + 'UpLeg'] = (-hip - pitch, adduct - roll, 0)
            pose[side + 'Leg'] = (knee, 0, 0)
            # toe_in: the foot turned about the shin toward the centre line (+ in), for bodies whose feet
            # splay out in their rest pose.
            pose[side + 'Foot'] = (-ankle, -adduct, -sign * style.get('toe_in', 0.0))
            pose[side + 'Toe'] = (-toe, 0, 0)
        # Each arm swings with the opposite leg, bending more on the forward swing.
        swing = style['arm'] * c
        elbow, extra = style['elbow']
        forward = style['forward']
        brc.arms(pose, style['arm_bias'] + swing, style['arm_bias'] - swing, style['down'],
                 elbow + extra * max(0.0, -c), elbow + extra * max(0.0, c))
        # The forward-swung arm comes in across the body (brc.arms takes one shared value).
        pose['LeftArm'] = brc.rot(brc.Z, -forward * max(0.0, -c) - .04) @ pose['LeftArm']
        pose['RightArm'] = brc.rot(brc.Z, forward * max(0.0, c) + .04) @ pose['RightArm']
        return pose
    return pose_at


# (name, frames, pose function, flight function), as brc.CLIPS. Idle stays brc's.
CLIPS = [
    brc.CLIPS[0],
    ('walk', 32, natural_gait(NATURAL_WALK), None),
    ('run', 21, natural_gait(NATURAL_RUN), brc.flight(NATURAL_RUN)),
]
# The 001 bodies' feet splay out in their rest pose (male ~16 degrees, female ~5; the 002 bodies' ~3), so they
# walked with the toes turned out: their walk / run turn the feet in by TOE_IN per body, which brings the
# planted foot to ~0-5 degrees as the 002 bodies' (2026-12-12). CLIPS (the 002 set's) stays.
TOE_IN = {'male': math.radians(16), 'female': math.radians(8)}


def clips_001(sex):
    return [
        brc.CLIPS[0],
        ('walk', 32, natural_gait(dict(NATURAL_WALK, toe_in=TOE_IN[sex])), None),
        ('run', 21, natural_gait(dict(NATURAL_RUN, toe_in=TOE_IN[sex])), brc.flight(NATURAL_RUN)),
    ]


# --- The neck connection --------------------------------------------------------------------------
# The cut: 1 cm under the chin (0.865) and 2 cm above the collarbones, where the neck is one round loop
# (|x| 0.035, y -0.013 to 0.056). Centre and radius are measured there on the base body (see measure_loop)
# and rounded; the centre's x is 0 (symmetric).
NECK_CUT_Z = .855
LOOP_VERTICES = 32
# How far from the loop the parts are bent onto the circle: the base matches it within a few mm, the
# other heads (other necks, rescaled) need a longer adapter.
BASE_ADAPT = .01
HEAD_ADAPT = .025
# The male base's neck under the cut (2026-12-12: seen from the side it looked bent at the seam). His
# trapezius rises to z .845, 1 cm under the cut (the neck's own column runs from there up to his chin at .90,
# but the head above the cut is the female's short neck), so the head's neck sat straight on the shoulders.
# The shoulders around the neck are lowered (`drop` at most, no move below z0, the most at z1, none at the cut;
# full within `reach[0]` of the neck's centre across, none beyond `reach[1]`), stretching the column under
# the cut to ~2.5 cm like the female's.
MALE_NECK = {'z': (.78, .842), 'drop': .014, 'reach': (.075, .14)}
# The body's weights ease onto the Neck bone over this depth under the cut.
BODY_NECK_EASE = .02
# The head's weights: Neck at the loop and over the neck column, Head from HEAD_BLEND_COLUMN above the loop
# and for anything further than `radial` (start, end) beyond the neck's radius (the chin, the jaw, hair).
HEAD_RADIAL = (.004, .015)
# The head's neck (the vertices within NECK_COLUMN_OUT of the loop's radius, start / end of the fade, so the
# chin is left out; from the loop up to NECK_COLUMN_SPAN above it) is kept straight seen from behind
# (2026-12-08: it bulged just above the seam and pinched in under the jaw):
#   - its width (|x|) at each height is set to a target: the neck's radius up to the neck's narrowest height,
#     above it the larger of the radius and the head's own width there (kept from growing back narrower), so
#     the neck runs straight up until the jaw and the skull's base widen out of it (straighten_neck; the depth,
#     y, is kept). The same with the thin neck's radius gives neck_thin's move across (x) all the way up;
#   - it stays on the Neck bone, so the head scale (the head ratio) does not widen it: the Head blend starts
#     at HEAD_BLEND_COLUMN above the loop (start, end) instead of at the loop.
NECK_COLUMN_SPAN = .045
NECK_WIDTH_WINDOW = .0035
NECK_COLUMN_OUT = (.002, .008)
HEAD_BLEND_COLUMN = (.015, .032)

# Heads cut from the whole characters (1D). `cut`: the source's cut height, under the chin and where the
# neck is one loop; `chin`: the source's chin height (the head's size runs from it to the top);
# `neck`: the cut loop that is the neck (nearest its centroid, x y). `drop`: loose pieces to leave out
# (each a box (min, max) the whole piece lies in).
HEADS = {
    # Inside the hood: the neck is a short stub (radius 0.028 at z 0.815, closing at 0.805); the hood
    # around it (radius ~0.075) is cut open at the same height and goes with the head.
    'test2': {'cut': .815, 'chin': .825, 'neck': (.005, .018)},
    # A bare neck (radius 0.035 at z 0.79); hair locks hang beside and behind it.
    'test4': {'cut': .79, 'chin': .808, 'neck': (.002, .007)},
    # The high collar is the neck here (radius 0.052 at z 0.81, the chin sits inside it at 0.822); the
    # top of the left shoulder plate reaches above the cut and is left out.
    'noa_001': {'cut': .81, 'chin': .822, 'neck': (-.007, -.022),
                'drop': [((.04, -.1, .80), (.2, .1, .86))]},
}

# --- The female base body -----------------------------------------------------------------------
# A second base body on the same standard skeleton (one rest pose for both sexes, so every head and the
# shared clips fit either body). Measured on the source (height 1.0): the arms lie level with the male's
# (z .772 at the shoulder joint, .747 at the wrist x .35), the crotch at .481, the legs within a few mm of
# his. Two things differ and are fitted before skinning (the source file stays untouched):
#   - the neck is lower and thinner: from the shoulders' top (.825) to the chin (.853), radius .022 around
#     y .02. The neck is stretched upward (`neck_lift`: no lift at z0, `lift` from z1 up) so her cut height
#     z1 lands on the profile's cut, and her chin about on the male's.
#   - the hand is built differently: a short palm and long fingers (the fingers part at |x| .418, the
#     tips at .471; his knuckles .442, tips .488), and the hand and forearm lie about 1 cm behind the arm
#     bones (fingers y .008-.052 against his -.004-.042). The arm eases forward onto the bones' line
#     (`arm_y`: |x|, y shift) and the hand is mapped piecewise along the arm (`hand_x`: wrist, knuckles,
#     tips onto the skeleton's Hand / Fingers1 / fingertip), so the fingers bend at their own joints.
#     Two digits do not follow the palm's stretch: the thumb lies along the palm and would grow with it
#     (reaching past the curled fingers), so it only moves out with the palm's root (`thumb`: shift, the
#     y band where it takes over from the palm, the x band it fades in over); the little finger is longer
#     than his (free from x .41 to .452 after the mapping) and swung out of the fist like a stick on the
#     one-joint Pinky bone, so it is shortened toward its root (`pinky`: root x, scale, y band).
#     Her palm's edge also lies further back (y up to .055), inside STANDARD_HANDS' little-finger band
#     (y > .048), and curled away with the finger as a flap: her band starts at `pinky_y` instead.
#     The fist itself (finger curls, thumb aim) is the male's.
# The body's neck loop then eases onto the profile's circle over `adapt` (her neck is thinner than the
# circle, so a longer adapter than the male's).
FEMALE_ID = 'base_standard_female_001'
FEMALE_SOURCE = ROOT / 'assets/characters/tripo/base/standard_female/001/model.glb'
FEMALE = {'neck_lift': (.80, .843), 'lift': NECK_CUT_Z - .843,
          'hand_x': ((.35, .35), (.418, STANDARD_HANDS['knuckle']), (.472, STANDARD_BONES['LeftFingers2'][1][0])),
          'arm_y': ((.12, 0.0), (.30, -.005), (.37, -.01)), 'arm_z': .6,
          'pinky': {'root': .41, 'scale': .72, 'y': (.046, .054)},
          'pinky_y': .031,
          'thumb': {'shift': .012, 'y': (-.008, -.016), 'from': (.35, .365)},
          'neck': (0, .02), 'adapt': .03,
          'armpit': {'lowered': 1.2, 'width': .04, 'torso': (.07, .105), 'reach': .2, 'depth': .08}}
# Her armpit (2026-12-13). brc.skin's distance weights left the arm's root half on Arm and half on Shoulder /
# UpperChest from |x| .09 to .13 all round the arm; in the clips only Arm lowers the arm (66 degrees in idle), so
# those vertices were blended halfway between the level T-pose and the lowered arm: the armpit folded into a
# crumpled web front and back, and the top of the shoulder showed a ring-shaped crease. `armpit_weights`
# rebuilds the Arm share of the arm's root from the signed distance to the plane through the shoulder joint
# (Arm's head) halfway between the level arm and the arm lowered by `lowered` (rad, about the clips' 1.16-1.3),
# easing from the torso to Arm within `width` of it, the way a hinge is weighted: the underarm turns to Arm
# close to the hollow and swings in with the arm, the top of the shoulder only past the joint, so it rounds
# over. The plane runs on down and in under the armpit, so the share also fades out toward the torso's edge
# (`torso`, |x|: the torso is at most .08 wide below the armpit at z .745). Only the arm's root changes
# (|x| < `reach`, inside the elbow, and down to `depth` under the joint); the forearm's and hand's weights stay.
# Her head, cut from the unfitted source like the 1D heads (`source`: not a tripo/characters file), is the
# female face base (`face`: written to face/<id> with its eye cavities).
HEADS[FEMALE_ID] = {'source': FEMALE_SOURCE, 'cut': .843, 'chin': .853, 'neck': (0, .02), 'face': FEMALE_FACE}
# The male face base is her head too (2026-12-08: his own head, cut from the male base body, came out flat with
# small eyes). It differs only in eyes.json: the eye set and the lashes' default length (v2_eyes.LASH_DEFAULT).
HEADS[MALE_FACE] = dict(HEADS[FEMALE_ID], face=MALE_FACE)


# --- Helpers ----------------------------------------------------------------------------------

def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def rel(path):
    return Path(path).resolve().relative_to(ROOT).as_posix()


def deform_names():
    return [n for n, b in STANDARD_BONES.items() if b[2] is not None]


def import_base(source=BASE_SOURCE, name=BASE_ID):
    """A base body's single Tripo mesh, in a fresh scene, transforms applied."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    assert len(meshes) == 1, f'expected one mesh, got {[o.name for o in meshes]}'
    mesh = meshes[0]
    mesh.data.transform(mesh.matrix_world)
    mesh.matrix_world = Matrix.Identity(4)
    mesh.name = mesh.data.name = name
    # Weld the UV-seam duplicates so the skin cannot open seams (no shards to drop on this body).
    brc.clean_mesh(mesh, {'min_extent': .004})
    return mesh


def standard_rig():
    """The standard skeleton in its rest pose: the bones above with the fists baked in, exactly as
    build_rigged_character bakes them, so every part's file carries the same rest."""
    rig = be.build_armature(STANDARD_BONES, Vector((0, 0, 0)))
    return rig


def bake_rest_without_mesh(rig):
    """bake_fists for a part that has no hands: a one-vertex stand-in carries the modifier."""
    data = bpy.data.meshes.new('_fist_standin')
    data.from_pydata([(0, 0, 0)], [], [])
    standin = bpy.data.objects.new('_fist_standin', data)
    bpy.context.scene.collection.objects.link(standin)
    standin.modifiers.new('Armature', 'ARMATURE').object = rig
    bake_fists(rig, standin)
    bpy.data.objects.remove(standin)
    bpy.data.meshes.remove(data)


def boundary_loops(bm, z):
    """The cut's boundary loops at height z: lists of BMVerts (unordered), with their edges."""
    edges = [e for e in bm.edges if e.is_boundary and all(abs(v.co.z - z) < 1e-5 for v in e.verts)]
    adjacent = {}
    for e in edges:
        a, b = e.verts
        adjacent.setdefault(a, []).append(b)
        adjacent.setdefault(b, []).append(a)
    seen, loops = set(), []
    for start in adjacent:
        if start in seen:
            continue
        seen.add(start)
        stack, part = [start], []
        while stack:
            v = stack.pop()
            part.append(v)
            for w in adjacent[v]:
                if w not in seen:
                    seen.add(w)
                    stack.append(w)
        loops.append(part)
    return loops


def loop_stats(verts):
    co = np.array([v.co[:] for v in verts])
    centre = co[:, :2].mean(0)
    radius = np.linalg.norm(co[:, :2] - centre, axis=1)
    return centre, radius.mean(), radius.min(), radius.max()


def cut_part(source, z, keep, name):
    """A copy of `source` (data and modifiers) cut at height z, keeping 'below' or 'above'."""
    obj = source.copy()
    obj.data = source.data.copy()
    obj.name = obj.data.name = name
    bpy.context.scene.collection.objects.link(obj)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z),
                           plane_no=(0, 0, 1), clear_outer=keep == 'below', clear_inner=keep == 'above')
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def drop_pieces(obj, boxes):
    """Removes the loose pieces lying wholly inside any of the boxes (mirrored across x)."""
    if not boxes:
        return
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    seen, doomed = set(), []
    for start in bm.verts:
        if start in seen:
            continue
        seen.add(start)
        stack, part = [start], []
        while stack:
            v = stack.pop()
            part.append(v)
            for e in v.link_edges:
                w = e.other_vert(v)
                if w not in seen:
                    seen.add(w)
                    stack.append(w)
        co = np.array([v.co[:] for v in part])
        for low, high in boxes:
            for sign in (1, -1):
                lo = np.array(low) * (sign, 1, 1)
                hi = np.array(high) * (sign, 1, 1)
                lo, hi = np.minimum(lo, hi), np.maximum(lo, hi)
                if (co >= lo).all() and (co <= hi).all():
                    doomed.extend(part)
                    break
    bmesh.ops.delete(bm, geom=list(set(doomed)), context='VERTS')
    bm.to_mesh(obj.data)
    bm.free()
    print(f'Dropped {len(set(doomed))} vertices of loose pieces from {obj.name}')


def circle_point(neck, k):
    theta = 2 * math.pi * k / neck['loop_vertices']
    cx, cy = neck['centre']
    return Vector((cx + neck['radius'] * math.cos(theta), cy + neck['radius'] * math.sin(theta), neck['z']))


def snap_neck(obj, cut_z, neck, hint, adapt):
    """Moves the part's neck loop (the cut loop at cut_z nearest `hint`) onto the profile's circle.

    1. Every vertex within `adapt` of the loop is bent by the loop's own correction (nearest loop
       vertices, inverse-distance), fading out with distance, so the neck eases onto the circle.
    2. The loop is resampled to exactly `loop_vertices` points at fixed angles: an edge is split where
       a target angle has no vertex, and the leftover loop vertices are welded into their neighbours.
    Returns the mesh vertex indices of the loop, in target order."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    loops = boundary_loops(bm, cut_z)
    assert loops, f'{obj.name}: no cut loop at {cut_z}'
    loop = min(loops, key=lambda part: np.linalg.norm(loop_stats(part)[0] - np.array(hint)))
    centre, radius, rmin, rmax = loop_stats(loop)
    print(f'{obj.name}: {len(loops)} cut loops; neck loop {len(loop)} vertices, centre {np.round(centre, 4)}, '
          f'radius {radius:.4f} ({rmin:.4f}-{rmax:.4f})')
    others = [(len(p), np.round(loop_stats(p)[0], 3), round(loop_stats(p)[1], 3)) for p in loops if p is not loop]
    if others:
        print(f'  open loops left as they are (vertices, centre, radius): {others}')

    # 1. The correction of each loop vertex: onto the circle at its own angle (about the circle's centre).
    cx, cy = neck['centre']
    loop_co = np.array([v.co[:] for v in loop])
    angle = np.arctan2(loop_co[:, 1] - cy, loop_co[:, 0] - cx)
    target = np.stack([cx + neck['radius'] * np.cos(angle), cy + neck['radius'] * np.sin(angle),
                       np.full(len(loop), neck['z'])], 1)
    correction = target - loop_co
    kd = KDTree(len(loop))
    for i, p in enumerate(loop_co):
        kd.insert(p, i)
    kd.balance()
    moved = 0
    for v in bm.verts:
        found = kd.find_n(v.co, 4)
        d = found[0][2]
        if d > adapt:
            continue
        fade = 1 - brc.smoothstep(np.array(d), 0, adapt)
        weights = np.array([1 / max(dist, 1e-6) ** 2 for _, _, dist in found])
        if d < 1e-7:
            shift = correction[found[0][1]]
        else:
            shift = sum(w * correction[i] for w, (_, i, _) in zip(weights, found)) / weights.sum()
        v.co += Vector(shift * fade)
        moved += 1
    print(f'  adapter moved {moved} vertices (largest loop correction {np.linalg.norm(correction, axis=1).max() * 1000:.1f} mm)')

    # 2. Resample the loop to the fixed angles.
    n = neck['loop_vertices']
    step = 2 * math.pi / n
    loop_set = set(loop)
    loop_edges = {e for v in loop for e in v.link_edges if e.is_boundary and all(w in loop_set for w in e.verts)}

    def ang(v):
        return math.atan2(v.co.y - cy, v.co.x - cx) % (2 * math.pi)

    def diff(a, b):
        return (b - a + math.pi) % (2 * math.pi) - math.pi

    assigned = {}
    for k in range(n):
        theta = k * step
        free = [v for v in loop_set if v not in assigned.values()]
        best = min(free, key=lambda v: abs(diff(ang(v), theta)))
        if abs(diff(ang(best), theta)) < step * .25:
            assigned[k] = best
            continue
        for e in list(loop_edges):
            a, b = e.verts
            da, db = diff(ang(a), theta), diff(ang(b), theta)
            if da * db <= 0 and abs(da - db) < math.pi:
                fac = abs(da) / max(abs(da - db), 1e-9)
                new_edge, new_vert = bmesh.utils.edge_split(e, a, fac)
                loop_edges.add(new_edge)
                loop_set.add(new_vert)
                assigned[k] = new_vert
                break
        else:
            raise RuntimeError(f'{obj.name}: no loop edge spans angle {math.degrees(theta):.1f}')
    for k, v in assigned.items():
        v.co = circle_point(neck, k)
    targets = list(assigned.values())
    targetmap = {}
    for v in loop_set:
        if v in targets:
            continue
        targetmap[v] = min(targets, key=lambda t: abs(diff(ang(v), ang(t))))
    bmesh.ops.weld_verts(bm, targetmap=targetmap)
    bm.to_mesh(obj.data)
    bm.free()

    # The loop's vertices by position (welding renumbers the mesh).
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    indices = []
    for k in range(n):
        p = np.array(circle_point(neck, k))
        i = int(np.argmin(np.linalg.norm(co - p, axis=1)))
        assert np.linalg.norm(co[i] - p) < 1e-6, f'{obj.name}: loop point {k} missing'
        indices.append(i)
    boundary = sum(1 for v in obj.data.vertices if abs(v.co.z - neck['z']) < 1e-6)
    print(f'  loop resampled to {n} points, welded {len(targetmap)} leftover loop vertices; '
          f'{boundary} vertices on the cut plane')
    return indices


def read_weights(obj, names):
    w = np.zeros((len(obj.data.vertices), len(names)))
    column = {g.index: names.index(g.name) for g in obj.vertex_groups if g.name in names}
    for v in obj.data.vertices:
        for g in v.groups:
            if g.group in column:
                w[v.index, column[g.group]] = g.weight
    return w


def write_weights(obj, names, w):
    w = w.copy()
    w[w < .01] = 0
    w[w < np.sort(w, axis=1)[:, -4:-3]] = 0
    w /= np.maximum(w.sum(1, keepdims=True), 1e-9)
    obj.vertex_groups.clear()
    for k, name in enumerate(names):
        group = obj.vertex_groups.new(name=name)
        for i in np.nonzero(w[:, k])[0]:
            group.add([int(i)], float(w[i, k]), 'REPLACE')


def vertex_co(obj):
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get('co', co)
    return co.reshape(-1, 3)


def body_weights(obj, neck, loop):
    """The body keeps the whole-body skin, without Head, easing onto Neck alone at the cut."""
    names = deform_names()
    w = read_weights(obj, names)
    neck_col, head_col = names.index('Neck'), names.index('Head')
    w[:, neck_col] += w[:, head_col]
    w[:, head_col] = 0
    co = vertex_co(obj)
    depth = neck['z'] - co[:, 2]
    near = np.linalg.norm(co[:, :2] - np.array(neck['centre']), axis=1) < neck['radius'] + .03
    ease = brc.smoothstep(1 - depth / BODY_NECK_EASE, 0, 1) * near
    row = np.zeros(len(names))
    row[neck_col] = 1
    w = w * (1 - ease[:, None]) + row * ease[:, None]
    w[loop] = row
    write_weights(obj, names, w)
    print(f'{obj.name}: {int((ease > 0).sum())} vertices ease onto Neck under the cut')


def _neck_targets(widths, radius):
    """Per height bin: the target half width at this neck radius (see NECK_COLUMN_SPAN)."""
    narrow = int(np.argmin(widths))
    grown = np.maximum.accumulate(widths[narrow:])
    target = np.full(len(widths), radius)
    target[narrow:] = np.maximum(radius, grown)
    return target


def straighten_neck(obj, neck, loop):
    """Sets the head's neck's width (|x|) to the target at every height (the loop stays). Returns per vertex
    neck_thin's factor across (x) from the straightened neck to the thin one (1 off the neck)."""
    co = vertex_co(obj)
    above = co[:, 2] - neck['z']
    out = np.linalg.norm(co[:, :2] - np.array(neck['centre']), axis=1) - neck['radius']
    inner = (1 - brc.smoothstep(out, *NECK_COLUMN_OUT)) * (above > -1e-4) * (above < NECK_COLUMN_SPAN)
    inner[loop] = 0
    # The head's half width per height (every 2.5 mm, over the vertices within the neck's radius and within
    # NECK_WIDTH_WINDOW of that height: a ring of the mesh need not have a vertex at the side, so the neighbouring
    # rings are taken in too), smoothed.
    step = .0025
    mids = np.arange(step / 2, NECK_COLUMN_SPAN, step)
    widths = []
    for mid in mids:
        part = (inner > .5) & (np.abs(above - mid) < NECK_WIDTH_WINDOW)
        widths.append(float(np.abs(co[part, 0]).max()) if part.any() else np.nan)
    widths = np.array(widths)
    good = ~np.isnan(widths)
    widths = np.interp(mids, mids[good], widths[good])
    widths = np.convolve(np.pad(widths, 1, mode='edge'), np.ones(3) / 3, mode='valid')
    thin_radius = NECK_THIN_RADIUS
    target = _neck_targets(widths, neck['radius'])
    thin = _neck_targets(widths, thin_radius)
    # past the span: the head's own width (no change)
    mids_ext = np.append(mids, NECK_COLUMN_SPAN + step)
    width_at = np.interp(above, mids_ext, np.append(widths, widths[-1]))
    target_at = np.interp(above, mids_ext, np.append(target, widths[-1]))
    thin_at = np.interp(above, mids_ext, np.append(thin, widths[-1]))
    widen = 1 + (target_at / np.maximum(width_at, 1e-4) - 1) * inner
    co[:, 0] *= widen
    obj.data.vertices.foreach_set('co', co.ravel())
    obj.data.update()
    thin_x = 1 + (thin_at / np.maximum(target_at, 1e-4) - 1) * inner
    print(f'{obj.name}: neck straightened, {int((inner > .5).sum())} vertices; widths '
          f'{[round(float(w), 4) for w in widths]}, target {[round(float(w), 4) for w in target]}, '
          f'thin {[round(float(w), 4) for w in thin]}')
    return thin_x


def head_weights(obj, neck, loop):
    """Neck at the loop and over the neck column (HEAD_BLEND_COLUMN), Head above it and beyond the neck's
    radius (chin, jaw, hair)."""
    names = deform_names()
    co = vertex_co(obj)
    above = co[:, 2] - neck['z']
    out = np.linalg.norm(co[:, :2] - np.array(neck['centre']), axis=1) - neck['radius']
    t = np.maximum(brc.smoothstep(above, *HEAD_BLEND_COLUMN), brc.smoothstep(out, *HEAD_RADIAL))
    t[loop] = 0
    w = np.zeros((len(co), len(names)))
    w[:, names.index('Neck')] = 1 - t
    w[:, names.index('Head')] = t
    write_weights(obj, names, w)
    print(f'{obj.name}: Head {int((t > .99).sum())}, blend {int(((t > .01) & (t <= .99)).sum())}, '
          f'Neck {int((t <= .01).sum())} of {len(co)}')


def seam_normals(obj, neck, loop):
    """Smooth normals, the loop's set to the circle's outward direction on every part, so the two sides
    shade the same across the seam."""
    data = obj.data
    data.shade_smooth()
    normals = np.array([n.vector[:] for n in data.vertex_normals])
    cx, cy = neck['centre']
    for i in loop:
        p = data.vertices[i].co
        d = np.array((p.x - cx, p.y - cy, 0))
        normals[i] = d / np.linalg.norm(d)
    data.normals_split_custom_set_from_vertices([tuple(n) for n in normals])


# Body shape keys (character-creator-design-v1.md 6): each vertex moves along its normal by the
# skin-weighted sum of its bones' amounts (height-1.0 units; Left/Right parts share one entry), so the
# torso, arms and legs each thicken by their own amount and the joints blend. The hands, feet and the neck
# do not move; the neck fades out over BODY_SHAPE_NECK_FADE under the cut and its loop stays exactly in
# place, so a head never floats off a reshaped body.
BODY_SHAPES = {
    'slim': {'Hips': -.012, 'Spine': -.016, 'Chest': -.014, 'UpperChest': -.010, 'Shoulder': -.004,
             'Arm': -.007, 'ForeArm': -.005, 'ForeArmTwist1': -.005, 'ForeArmTwist2': -.004,
             'UpLeg': -.012, 'Leg': -.007},
    'bulky': {'Hips': .028, 'Spine': .032, 'Chest': .026, 'UpperChest': .016, 'Shoulder': .008,
              'Arm': .012, 'ForeArm': .007, 'ForeArmTwist1': .007, 'ForeArmTwist2': .005,
              'UpLeg': .020, 'Leg': .009},
    'muscle': {'Hips': .006, 'Spine': .004, 'Chest': .012, 'UpperChest': .016, 'Shoulder': .016,
               'Arm': .013, 'ForeArm': .009, 'ForeArmTwist1': .009, 'ForeArmTwist2': .006,
               'UpLeg': .012, 'Leg': .010},
}
# bulky also pushes the belly forward: this much more in front of the torso's axis (Hips / Spine / Chest).
BULKY_BELLY = .02
BODY_SHAPE_NECK_FADE = (.005, .04)
# The 001 bodies take the 002 bodies' two fixes (build_v2_base002.py HAND_SHAPES / LEG_AXIS, the same values;
# 2026-12-12): at bulky / muscle the wrist stayed thin under the thicker forearm, and the thighs grew in toward
# each other round a crotch that stayed put, so they met below it and left a see-through gap under the crotch.
#   - the hands thicken with the forearms (HAND_SHAPES_001),
#   - below the hip joint (LEG_HIP_Z) the Hips weight is read as the side's UpLeg's for the shape keys (fully
#     LEG_AXIS[0] under the joint, none LEG_AXIS[1] over it, eased in across the middle over LEG_AXIS_MID of |x|),
#     so the crotch and the shorts' legs move out from their thigh's axis with the thighs.
HAND_SHAPES_001 = {
    'slim': {'Hand': -.002, 'Fingers1': -.001, 'Fingers2': -.001, 'Thumb1': -.001, 'Thumb2': -.001, 'Pinky': -.001},
    'bulky': {'Hand': .005, 'Fingers1': .003, 'Fingers2': .003, 'Thumb1': .003, 'Thumb2': .002, 'Pinky': .003},
    'muscle': {'Hand': .005, 'Fingers1': .003, 'Fingers2': .003, 'Thumb1': .003, 'Thumb2': .002, 'Pinky': .003},
}
# The hip height the leg axis is counted from, per body: the female's crotch sits ~1.5 cm higher (z .49 against
# .475), so hers is higher too (.50; at .47 her inner thighs just under the crotch stayed half on the pelvis's axis).
LEG_HIP_Z = {'male': .47, 'female': .50}
LEG_AXIS = (-.05, .02)
# The 001 crotch is narrower than 002's (the inner thighs within |x| .01-.015 just under it): eased over the 002
# bodies' .025 those vertices stayed half on the pelvis's axis and moved out, away from the midline, opening a
# small gap under the crotch; over .008 they go with their thigh.
LEG_AXIS_MID = .008


def body_shape_keys(obj, neck, loop, sex='male'):
    """The shape keys move each vertex outward from its bones' axis (the skin-weighted closest points on
    the bone segments), not along its own normal: a hem folded over the skin and the skin under it then
    move the same way and keep their order (along the normals the sleeve, shirt and shorts hems frayed
    into spikes and the skin showed through the collar)."""
    names = deform_names()
    w = read_weights(obj, names)
    co = vertex_co(obj)
    to_leg = (1 - brc.smoothstep(co[:, 2] - LEG_HIP_Z[sex], *LEG_AXIS)) * brc.smoothstep(np.abs(co[:, 0]), 0, LEG_AXIS_MID)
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
        head, tail = np.array(STANDARD_BONES[name][0]), np.array(STANDARD_BONES[name][1])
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
    fade = brc.smoothstep(neck['z'] - co[:, 2], *BODY_SHAPE_NECK_FADE)
    obj.shape_key_add(name='Basis', from_mix=False)
    for key, amounts in BODY_SHAPES.items():
        amounts = dict(amounts, **HAND_SHAPES_001.get(key, {}))
        per_bone = np.zeros(len(names))
        for k, name in enumerate(names):
            part = name[4:] if name.startswith('Left') else name[5:] if name.startswith('Right') else name
            per_bone[k] = amounts.get(part, 0.0)
        amount = w @ per_bone
        if key == 'bulky':
            torso = w[:, [names.index(n) for n in ('Hips', 'Spine', 'Chest')]].sum(1)
            front = np.clip(-co[:, 1] / .06, 0, 1)
            amount += BULKY_BELLY * torso * front * np.clip(normals[:, 1] * -1, 0, 1)
        for _ in range(3):
            amount = np.array([amount[n].mean() for n in near])
        if key == 'muscle':
            # Let the muscle bellies grow on either side of the joint. A constant
            # offset from shoulder to wrist or hip to ankle gives a tubular limb.
            elbow = STANDARD_BONES['LeftForeArm'][0][0]
            knee = STANDARD_BONES['LeftLeg'][0][2]
            ankle = STANDARD_BONES['LeftFoot'][0][2]
            arm = brc.smoothstep(co[:, 2], .62, .70)
            amount *= 1 - .65 * arm * np.exp(-((np.abs(co[:, 0]) - elbow) / .036) ** 2)
            for height, reach in ((knee, .055), (ankle, .05)):
                amount *= 1 - .65 * np.exp(-((co[:, 2] - height) / reach) ** 2)
        amount *= fade
        amount[loop] = 0
        block = obj.shape_key_add(name=key, from_mix=False)
        # The default weight (glTF mesh.weights) is 0: the base body, until the editor sets a value.
        block.value = 0.0
        block.data.foreach_set('co', (co + normals * amount[:, None]).ravel())
        print(f'Shape key {key}: {amount.min() * 1000:+.1f} to {amount.max() * 1000:+.1f} mm, '
              f'neck loop moved {np.abs(amount[loop]).max() * 1000:.3f} mm')


# The neck's thickness: every body and every head carries the shape key `neck_thin`, which draws the neck
# in toward the circle's axis so the cut loop lands on a circle of NECK_THIN_RADIUS, the same on every
# part. The loop stays shared at any value as long as the head takes the body's value (the assembler sets
# both), so a thin-necked body (the female, whose own neck is ~0.024) keeps its neck and still takes any
# head. The pull fades out with the distance from the loop over `reach`.
NECK_THIN_RADIUS = .024
NECK_THIN_REACH = {'body': .03, 'head': .025}


def neck_thin_key(obj, neck, loop, reach, thin_x=None):
    """`thin_x` (a head's, from straighten_neck): per vertex the factor across (x) on its neck, used where it
    draws in more than the pull from the loop."""
    co = vertex_co(obj)
    loop_co = co[loop]
    kd = KDTree(len(loop_co))
    for i, p in enumerate(loop_co):
        kd.insert(p, i)
    kd.balance()
    distance = np.array([kd.find(p)[2] for p in co])
    pull = (1 - NECK_THIN_RADIUS / neck['radius']) * (1 - brc.smoothstep(distance, 0, reach))
    centre = np.array(neck['centre'])
    moved = co.copy()
    factor_x = 1 - pull if thin_x is None else np.minimum(1 - pull, thin_x)
    moved[:, 0] = centre[0] + (co[:, 0] - centre[0]) * factor_x
    moved[:, 1] = centre[1] + (co[:, 1] - centre[1]) * (1 - pull)
    if obj.data.shape_keys is None:
        obj.shape_key_add(name='Basis', from_mix=False)
    block = obj.shape_key_add(name='neck_thin', from_mix=False)
    block.value = 0.0
    block.data.foreach_set('co', moved.ravel())
    radius = np.linalg.norm(moved[loop, :2] - centre, axis=1)
    print(f'Shape key neck_thin on {obj.name}: {int((pull > 0).sum())} vertices, loop radius '
          f'{radius.min():.4f}-{radius.max():.4f}')


# The face contour (character-creator-design-v1.md): every face base carries the shape keys <p>_pos / <p>_neg
# (0..1) of three contour parameters (-1..1 in the editor), at these extents (pos, neg; scale factors):
#   face_length  the head scaled up / down about the eye line (+ longer: the chin down and the crown up)
#   face_width   the head scaled across about the midline (+ wider)
#   jaw_angle    the lower face drawn in across, more toward the chin (+ sharper, a V line; - squarer, the
#                jaw's corners out). The move is proportional to x, so the chin's middle stays.
# The neck's loop never moves (the move fades out over FACE_SHAPE_SEAM_REACH from it, so any body still
# fits), and the eyes are carried whole: the vertices the eye layout keys move (the rebuilt cavities and
# lids) take the eye centre's own move, easing back into the field over FACE_SHAPE_EYE_FADE, so the cavity
# keeps its shape and the plate follows with a translation (eyes.json "face_shape": per key and side the
# plate's offset at 1, Blender and Godot axes).
FACE_SHAPES = {'face_length': (.08, .08), 'face_width': (.08, .08), 'jaw_angle': (.22, .22)}
FACE_SHAPE_SEAM_REACH = .02
FACE_SHAPE_EYE_FADE = .012
# jaw_angle: the taper starts JAW_TAPER[0] under the eye line and is full JAW_TAPER[1] above the chin; it
# holds in front of the neck's back (JAW_FRONT: from neck centre y + [0], full [1] further forward).
JAW_TAPER = (.025, .01)
JAW_FRONT = (.005, .02)


def face_shape_field(param, value, co, eye_z, chin_z, neck):
    """The contour move of one parameter at `value` (a signed scale factor) at the points co."""
    d = np.zeros_like(co)
    if param == 'face_length':
        d[:, 2] = value * (co[:, 2] - eye_z)
    elif param == 'face_width':
        d[:, 0] = value * co[:, 0]
    else:
        top = eye_z - JAW_TAPER[0]
        t = brc.smoothstep(top - co[:, 2], 0, top - (chin_z + JAW_TAPER[1]))
        front = brc.smoothstep(neck['centre'][1] + JAW_FRONT[0] - co[:, 1], 0, JAW_FRONT[1])
        d[:, 0] = -value * co[:, 0] * t * front
    return d


def face_shape_keys(obj, neck, loop, eyes, chin_z):
    """Adds the contour shape keys (after the eye layout keys, whose moved vertices mark the eye regions).
    Returns eyes.json "face_shape"."""
    keys = obj.data.shape_keys.key_blocks
    co = vertex_co(obj)
    basis = np.array([v.co[:] for v in keys['Basis'].data])
    rebuilt = np.zeros(len(co), bool)
    for block in keys:
        if block.name.startswith('eye_'):
            rebuilt |= np.linalg.norm(np.array([v.co[:] for v in block.data]) - basis, axis=1) > 1e-7
    assert rebuilt.any(), f'{obj.name}: no eye layout keys to find the eye regions by'
    # The seam: distance to the loop's circle (not to its 32 points, ~7 mm apart: between them a vertex just
    # above the loop would still move and could cross it).
    radial = np.linalg.norm(co[:, :2] - np.array(neck['centre']), axis=1) - neck['radius']
    seam = brc.smoothstep(np.hypot(radial, co[:, 2] - neck['z']), 0, FACE_SHAPE_SEAM_REACH)
    # Per eye: its centre, and how wholly each vertex is carried with it (1 on its rebuilt region).
    sides = {}
    for side, sign in (('left', 1), ('right', -1)):
        part = np.nonzero(rebuilt & (np.sign(co[:, 0]) == sign))[0]
        tree = KDTree(len(part))
        for i, index in enumerate(part):
            tree.insert(co[index], i)
        tree.balance()
        carry = 1 - brc.smoothstep(np.array([tree.find(p)[2] for p in co]), 0, FACE_SHAPE_EYE_FADE)
        sides[side] = (np.array(eyes['sides'][side]['centre']), carry)
    eye_z = float(np.mean([centre[2] for centre, _ in sides.values()]))
    # Where the two eyes' fades meet (his inner corners lie close to the nose), an eye's own region wins:
    # carried in all by 1 - (1 - cL)(1 - cR), shared in the ratio cL (1 - cR) : cR (1 - cL).
    (_, c_left), (_, c_right) = sides['left'], sides['right']
    total = 1 - (1 - c_left) * (1 - c_right)
    split = {'left': c_left * (1 - c_right), 'right': c_right * (1 - c_left)}
    norm = np.maximum(split['left'] + split['right'], 1e-9)
    sides = {side: (centre, total * split[side] / norm) for side, (centre, _) in sides.items()}
    out = {'note': 'shape keys <p>_pos / <p>_neg (0..1) of the face; per key and side the eye plate\'s offset at 1 '
                   '(blender: head model space, godot: x, z, -y). Godot: plate origin += sum(w_k * offset_k)',
           'params': list(FACE_SHAPES), 'extent': {p: {'pos': e[0], 'neg': e[1]} for p, e in FACE_SHAPES.items()},
           'eye_z': round(eye_z, 5), 'chin_z': chin_z, 'seam_reach': FACE_SHAPE_SEAM_REACH, 'eye_fade': FACE_SHAPE_EYE_FADE,
           'left': {}, 'right': {}}
    for param, (pos, neg) in FACE_SHAPES.items():
        for suffix, value in (('pos', pos), ('neg', -neg)):
            key = f'{param}_{suffix}'
            field = face_shape_field(param, value, co, eye_z, chin_z, neck) * seam[:, None]
            moved = field * (1 - total)[:, None]
            for side, (centre, carry) in sides.items():
                offset = face_shape_field(param, value, centre[None], eye_z, chin_z, neck)[0]
                moved += carry[:, None] * offset
                out[side][key] = {'blender': [round(float(v), 6) for v in offset],
                                  'godot': [round(float(v), 6) for v in (offset[0], offset[2], -offset[1])]}
            moved[loop] = 0
            block = obj.shape_key_add(name=key, from_mix=False)
            block.value = 0.0
            block.data.foreach_set('co', (co + moved).ravel())
            size = np.linalg.norm(moved, axis=1)
            eye_err = max(float(np.abs(moved[rebuilt & (np.sign(co[:, 0]) == s)] -
                                       np.array(out[side][key]['blender'])).max())
                          for side, s in (('left', 1), ('right', -1)))
            print(f'Shape key {key} on {obj.name}: largest move {size.max() * 1000:.2f} mm, loop moved '
                  f'{size[loop].max() * 1000:.3f} mm, eye regions off their plate offset by {eye_err * 1000:.4f} mm')
    return out


def skin_to(obj, rig):
    obj.parent = rig
    obj.matrix_parent_inverse = Matrix.Identity(4)
    obj.modifiers.clear()
    obj.modifiers.new('Armature', 'ARMATURE').object = rig


def action_fcurves(action):
    """Every F-curve of an action (Blender 4.4+ keeps them in the slots' channel bags)."""
    if hasattr(action, 'layers'):
        for layer in action.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    yield from bag.fcurves
    else:
        yield from action.fcurves


def rename_bones(rig):
    """Renames the bones to the export names, and the channels of every clip with them.

    Blender (5.1) renames the channels only in the action assigned at the time, so the other clips
    would keep the old names, miss their bones on export and come out as the rest pose (as idle / walk /
    run do in the standalone files: only idle moves). Every action's channels are renamed here."""
    for old, new in brc.EXPORT_NAMES.items():
        if old in rig.data.bones:
            rig.data.bones[old].name = new
    fixed = 0
    for action in bpy.data.actions:
        for fc in action_fcurves(action):
            for old, new in brc.EXPORT_NAMES.items():
                path = f'pose.bones["{old}"]'
                if fc.data_path.startswith(path):
                    fc.data_path = f'pose.bones["{new}"]' + fc.data_path[len(path):]
                    fixed += 1
                    break
    print(f'Renamed {len(brc.EXPORT_NAMES)} bones; fixed {fixed} channels in clips other than the assigned one')


def export_glb(path, rig, mesh, animations, image_format='AUTO', vertex_color='MATERIAL'):
    """image_format JPEG for a mesh whose texture was repainted here (AUTO would write a 4k PNG). vertex_color
    ACTIVE writes the active colour attribute as COLOR_0 even when no material reads it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(path), use_selection=True, export_animations=animations, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_frame_range=False, export_extras=True, export_yup=True,
        export_image_format=image_format, export_image_quality=92, export_jpeg_quality=92,
        export_vertex_color=vertex_color)
    print('V2_EXPORT', rel(path))


def write_face(face_id, head, rig, normalization_data, eyes):
    """A face base: the head part (with its eye cavities and repainted texture) and its eyes.json."""
    export_glb(OUT / f'face/{face_id}/model.glb', rig, head, False, image_format='JPEG')
    write_json(OUT / f'face/{face_id}/normalization.json', dict(normalization_data, part='face', id=face_id))
    write_json(OUT / f'face/{face_id}/eyes.json', dict(
        {'standard': STANDARD, 'version': PROFILE_VERSION, 'profile': PROFILE_ID, 'face': face_id,
         'eye_set': EYE_SETS[face_id], 'sex': face_sex(face_id), 'lash_length': v2_eyes.LASH_DEFAULT[face_sex(face_id)],
         'plate': rel(OUT / 'eyes/eye_plate.glb'),
         'coordinates': 'centre / normal / transform_blender: Blender Z-up head model space (faces -Y); '
                        'transform_godot: the same in glTF / Godot axes (x, z, -y). transform_*: plate mesh -> head, '
                        'columns = the plate\'s local X, Y, Z (scaled by opening.a), origin = the plate\'s centre',
         'tool': 'tools/asset_gen/character_pipeline/build_v2_parts.py (v2_eyes.py)'}, **eyes))


def face_sex(face_id):
    return 'female' if face_id == FEMALE_FACE else 'male'


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print('V2_JSON', rel(path))


def exported_bone_names():
    return [brc.EXPORT_NAMES.get(n, n) for n in STANDARD_BONES]


def normalization(part, part_id, source, neck, scale, offset, extra=None):
    data = {
        'standard': STANDARD, 'version': PROFILE_VERSION, 'profile': PROFILE_ID, 'part': part, 'id': part_id,
        'source': rel(source), 'source_sha256': sha256(source),
        'neck_cut': neck, 'scale': scale, 'offset': offset,
        'coordinates': 'Blender Z-up, faces -Y, height 1.0; offset applies after scale (source -> part)',
        'tool': 'tools/asset_gen/character_pipeline/build_v2_parts.py',
    }
    data.update(extra or {})
    return data


# --- Base: rig, body, head --------------------------------------------------------------------

def measure_loop(mesh, z):
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z),
                           plane_no=(0, 0, 1), clear_inner=True)
    loops = boundary_loops(bm, z)
    assert len(loops) == 1, f'the base neck should be one loop at {z}, got {len(loops)}'
    centre, radius, rmin, rmax = loop_stats(loops[0])
    bm.free()
    return centre, radius, rmin, rmax


def lower_male_shoulders(mesh, neck):
    """MALE_NECK: the shoulders around the neck lowered, the column under the cut stretched to meet them."""
    co = vertex_co(mesh)
    (z0, z1), cut = MALE_NECK['z'], neck['z']
    across = np.hypot(co[:, 0] - neck['centre'][0], co[:, 1] - neck['centre'][1])
    near = 1 - brc.smoothstep(across, *MALE_NECK['reach'])
    z = co[:, 2]
    rise = brc.smoothstep(z, z0, z1) * (1 - brc.smoothstep(z, z1, cut)) * (z < cut)
    co[:, 2] -= MALE_NECK['drop'] * rise * near
    mesh.data.vertices.foreach_set('co', co.ravel())
    mesh.data.update()
    print(f'{mesh.name}: shoulders around the neck lowered {MALE_NECK["drop"] * 1000:.0f} mm at z {z1}')


def build_base():
    mesh = import_base()
    # The T-shirt painted over: bare above the shorts, as the 002 male (v2_body_paint.py).
    v2_body_paint.paint_top(mesh, 'male')
    co = vertex_co(mesh)
    centre, radius, rmin, rmax = measure_loop(mesh, NECK_CUT_Z)
    neck = {'z': NECK_CUT_Z, 'centre': [0.0, round(float(centre[1]), 3)], 'radius': round(float(radius), 3),
            'loop_vertices': LOOP_VERTICES}
    print(f'Neck at z {NECK_CUT_Z}: centre {np.round(centre, 4)}, radius {radius:.4f} ({rmin:.4f}-{rmax:.4f}) -> {neck}')
    lower_male_shoulders(mesh, neck)
    co = vertex_co(mesh)
    # The chin: the lowest point in front of the neck above the cut. The top: the skull's crown.
    front = (co[:, 1] < neck['centre'][1] - neck['radius'] - .01) & (np.abs(co[:, 0]) < .02) & (co[:, 2] > NECK_CUT_Z)
    chin = round(float(co[front, 2].min()), 3)
    top = round(float(co[:, 2].max()), 3)
    head_reference = {'chin_z': chin, 'top_z': top, 'height': round(top - chin, 3)}
    print('Head reference', head_reference, f'= {top / (top - chin):.2f} heads')

    rig = standard_rig()
    feet = brc.skin(mesh, rig, STANDARD_SPEC)
    bake_fists(rig, mesh)
    clips = clips_001('male')
    brc.create_animations(rig, mesh, feet, clips)
    rig['looping_clips'] = [name for name, *_ in clips]

    # The head above the cut is not a part: the male face base is cut from the female body (HEADS[MALE_FACE]).
    body = cut_part(mesh, NECK_CUT_Z, 'below', 'Body')
    body_loop = snap_neck(body, NECK_CUT_Z, neck, neck['centre'], BASE_ADAPT)
    body_weights(body, neck, body_loop)
    seam_normals(body, neck, body_loop)
    body_shape_keys(body, neck, body_loop)
    neck_thin_key(body, neck, body_loop, NECK_THIN_REACH['body'])
    skin_to(body, rig)

    rename_bones(rig)
    rig.data.name = 'standard_v1'
    export_glb(OUT / 'rigs/standard_v1.glb', rig, mesh, True, image_format='JPEG')
    export_glb(OUT / f'body/{BASE_ID}/model.glb', rig, body, True, image_format='JPEG')

    profile = {
        'id': PROFILE_ID, 'version': PROFILE_VERSION, 'standard': STANDARD,
        'source': rel(BASE_SOURCE), 'source_sha256': sha256(BASE_SOURCE),
        'rig': rel(OUT / 'rigs/standard_v1.glb'),
        'bone_names': exported_bone_names(),
        'bone_names_note': 'build_rigged_character.EXPORT_NAMES (Mixamo style) + Cape1-3 / Tabard1-2 + attachment bones',
        'attachment_bones': ATTACHMENT_BONES,
        'neck_cut': neck,
        'head_reference': head_reference,
        'body_chin_z': chin,
        'head_scale_pivot_bone': brc.EXPORT_NAMES['Head'],
        'neck_bone': brc.EXPORT_NAMES['Neck'],
        'head_weights': {'blend': list(HEAD_BLEND_COLUMN), 'radial': list(HEAD_RADIAL),
                         'neck_column': {'span': NECK_COLUMN_SPAN, 'out': list(NECK_COLUMN_OUT)}},
        'head_ratio_formula': 'head_scale = body_chin_z / ((head_ratio - 1) * head_reference.height)',
        'clips': [name for name, *_ in clips],
        'body_shapes': list(BODY_SHAPES),
        'neck_thin': {'shape_key': 'neck_thin', 'radius': NECK_THIN_RADIUS, 'reach': NECK_THIN_REACH,
                      'note': 'on every body and head; the head takes the body value so the seam stays shared'},
        'faces': {'male': MALE_FACE, 'female': FEMALE_FACE},
        'face_shapes': {'params': list(FACE_SHAPES), 'extent': {p: {'pos': e[0], 'neg': e[1]} for p, e in FACE_SHAPES.items()},
                        'note': 'face shape keys <p>_pos / <p>_neg (0..1), extents as scale factors: face_length about '
                                'the eye line, face_width about the midline, jaw_angle the lower face across (+ sharper); '
                                'the neck loop fixed, the eyes carried whole (eyes.json face_shape: the plate offsets)'},
        'eyes': {'opening': v2_eyes.OPENING, 'plate_extent': v2_eyes.PLATE_EXTENT, 'plate_bend': v2_eyes.PLATE_BEND,
                 'plate': rel(OUT / 'eyes/eye_plate.glb'), 'texture_size': list(v2_eyes.TEXTURE_SIZE),
                 'expressions': ['open', 'closed'],
                 'lash_length': {'default': v2_eyes.LASH_DEFAULT, 'levels': v2_eyes.LASH_LEVELS,
                                 'note': 'mask G: the lash length (0..1) from which a texel is lash (1: never); '
                                         'the shader draws lash_color where lash_length >= G'},
                 'layout': dict(v2_eyes.LAYOUT, params=list(v2_eyes.LAYOUT_PARAMS),
                                note='extent at 1.0 (height-1.0 units; eye_size: the fraction, eye_tilt_deg: degrees); '
                                     'face shape keys eye_<p>_pos / eye_<p>_neg (0..1) are built at these extents'),
                 'textures': 'eyes/<eye_set>/<expression>.png (RGBA, alpha = the eye) + <expression>_mask.png '
                             '(R = iris, G = lash length threshold)'},
        'coordinates': 'Blender Z-up, character faces -Y, height 1.0 (glTF / Godot: x, z, -y)',
    }
    write_json(OUT / 'profiles/standard.json', profile)
    write_json(OUT / f'body/{BASE_ID}/normalization.json',
               normalization('body', BASE_ID, BASE_SOURCE, neck, 1.0, [0.0, 0.0, 0.0],
                             # Its skin is painted more orange than the faces' (median 254/219/182 against
                             # 253/222/192): character_toon.gdshader's skin_tint brings it to theirs.
                             {'skin_tint': [1.0, 1.015, 1.055]}))
    return profile


# --- Heads of the whole characters (1D) ---------------------------------------------------------

def build_head(head_id, profile):
    spec = HEADS[head_id]
    neck = profile['neck_cut']
    reference = profile['head_reference']
    if 'source' in spec:
        source = spec['source']
        mesh = import_base(source, head_id)
    else:
        mesh = brc.import_source(head_id)
        source = ROOT / f'assets/characters/tripo/characters/{head_id}/model.glb'
    head = cut_part(mesh, spec['cut'], 'above', 'Head_' + head_id)
    bpy.data.objects.remove(mesh)
    drop_pieces(head, spec.get('drop'))

    # Normalise: scale about the chin so chin-to-top is the reference height, the neck loop's centre onto
    # the circle's, the chin onto the body's chin.
    bm = bmesh.new()
    bm.from_mesh(head.data)
    loops = boundary_loops(bm, spec['cut'])
    loop = min(loops, key=lambda part: np.linalg.norm(loop_stats(part)[0] - np.array(spec['neck'])))
    centre, radius, _, _ = loop_stats(loop)
    bm.free()
    top = float(vertex_co(head)[:, 2].max())
    scale = reference['height'] / (top - spec['chin'])
    offset = np.array((neck['centre'][0] - scale * centre[0], neck['centre'][1] - scale * centre[1],
                       profile['body_chin_z'] - scale * spec['chin']))
    head.data.transform(Matrix.Translation(Vector(offset)) @ Matrix.Scale(scale, 4))
    cut_z = scale * spec['cut'] + offset[2]
    print(f'{head_id}: top {top:.3f}, chin {spec["chin"]}, scale {scale:.4f}, neck radius {radius:.4f} -> '
          f'{radius * scale:.4f} (circle {neck["radius"]}), cut lands at z {cut_z:.4f} (circle {neck["z"]})')

    face_id = spec.get('face')
    eyes = v2_eyes.make_eyes(head, face_id) if face_id else None
    if face_id:
        # Tripo's ear paint replaced by the skin and a drawn line (v2_ears.py), on the eyes' repainted texture.
        v2_ears.paint_ears(head)
    rig = standard_rig()
    bake_rest_without_mesh(rig)
    loop_indices = snap_neck(head, cut_z, neck, neck['centre'], HEAD_ADAPT)
    thin_x = straighten_neck(head, neck, loop_indices)
    head_weights(head, neck, loop_indices)
    seam_normals(head, neck, loop_indices)
    neck_thin_key(head, neck, loop_indices, NECK_THIN_REACH['head'], thin_x)
    if face_id:
        v2_eyes.add_layout_keys(head)
        eyes['face_shape'] = face_shape_keys(head, neck, loop_indices, eyes, profile['body_chin_z'])
        eyes['ears'] = v2_ears.add_ear_key(head)
    skin_to(head, rig)
    rename_bones(rig)
    rig.data.name = 'standard_v1'
    data = normalization('head', head_id, source, neck, round(scale, 5), [round(float(v), 5) for v in offset],
                         {'source_cut_z': spec['cut'], 'source_chin_z': spec['chin'], 'source_top_z': round(top, 4),
                          'source_neck_centre': [round(float(v), 4) for v in centre],
                          'source_neck_radius': round(float(radius), 4),
                          'chin_z': profile['body_chin_z'], 'top_z': round(scale * top + offset[2], 4),
                          'height': reference['height']})
    if face_id:
        write_face(face_id, head, rig, dict(data, sex=face_sex(face_id)), eyes)
        return
    export_glb(OUT / f'head/{head_id}/model.glb', rig, head, False)
    write_json(OUT / f'head/{head_id}/normalization.json', data)


# --- The female base body -----------------------------------------------------------------------

def fit_female(mesh):
    """Fits the female source onto the standard skeleton (see FEMALE): the neck stretched up so her cut
    lands on the profile's, the arm eased onto the bones' line and the hand mapped onto the finger joints."""
    co = vertex_co(mesh)
    z0, z1 = FEMALE['neck_lift']
    co[:, 2] += FEMALE['lift'] * brc.smoothstep(co[:, 2], z0, z1)
    across = np.abs(co[:, 0])
    arm = co[:, 2] > FEMALE['arm_z']
    at, shift = zip(*FEMALE['arm_y'])
    co[arm, 1] += np.interp(across[arm], at, shift)
    source, target = zip(*FEMALE['hand_x'])
    hand = arm & (across > source[0])
    # The thumb lies along the palm: it moves out with the palm's root instead of stretching with it.
    thumb = FEMALE['thumb']
    keep = brc.smoothstep(-co[hand, 1], -thumb['y'][0], -thumb['y'][1])
    moved = across[hand] + thumb['shift'] * brc.smoothstep(across[hand], *thumb['from'])
    co[hand, 0] = np.sign(co[hand, 0]) * ((1 - keep) * np.interp(across[hand], source, target) + keep * moved)
    pinky = FEMALE['pinky']
    reach = np.abs(co[:, 0]) - pinky['root']
    finger = arm & (reach > 0)
    scale = 1 - (1 - pinky['scale']) * brc.smoothstep(co[finger, 1], *pinky['y'])
    co[finger, 0] = np.sign(co[finger, 0]) * (pinky['root'] + reach[finger] * scale)
    mesh.data.vertices.foreach_set('co', co.ravel())
    mesh.data.update()
    print(f'{mesh.name}: neck lifted {FEMALE["lift"] * 1000:.1f} mm from z {z1}; hand {source} -> {target}; '
          f'arm shifted {FEMALE["arm_y"]}')


def armpit_weights(mesh, armpit):
    """Her arm's root re-weighted between the torso and Arm (see FEMALE['armpit'])."""
    names = deform_names()
    w = read_weights(mesh, names)
    co = vertex_co(mesh)
    across = np.abs(co[:, 0])
    for side, sign in (('Left', 1), ('Right', -1)):
        arm = names.index(side + 'Arm')
        lower = [names.index(n) for n in names if n.startswith(side) and n.replace(side, '').startswith(('ForeArm', 'Hand', 'Fingers', 'Thumb', 'Pinky'))]
        pivot = np.array(STANDARD_BONES['LeftArm'][0])
        # The signed distance from the plane through the shoulder joint halfway between the level and the
        # lowered arm (its normal: the arm's direction turned down by half the lowering).
        half = armpit['lowered'] / 2
        plane = (across - pivot[0]) * math.cos(half) - (co[:, 2] - pivot[2]) * math.sin(half)
        share = brc.smoothstep(plane, -armpit['width'], armpit['width']) * brc.smoothstep(across, *armpit['torso'])
        mine = (co[:, 0] * sign > 0) & (across < armpit['reach']) & (co[:, 2] > pivot[2] - armpit['depth'])
        rest = 1 - w[:, lower].sum(1)
        torso = w.copy()
        torso[:, lower] = 0
        torso[:, arm] = 0
        mass = torso.sum(1, keepdims=True)
        # A vertex all on Arm so far takes its torso part from Shoulder.
        torso[mass[:, 0] < 1e-6, names.index(side + 'Shoulder')] = 1
        torso /= np.maximum(torso.sum(1, keepdims=True), 1e-9)
        new = w.copy()
        new[:, [k for k in range(len(names)) if k not in lower]] = 0
        new += torso * ((1 - share) * rest)[:, None]
        new[:, arm] += share * rest
        w[mine] = new[mine]
        print(f'{mesh.name}: {side} armpit re-weighted, {int(mine.sum())} vertices')
    write_weights(mesh, names, w)


def build_female(profile):
    """The female base body: fitted, skinned and animated exactly as the male base, cut at the profile's
    neck. Her head is a head part like the 1D heads (HEADS[FEMALE_ID])."""
    neck = profile['neck_cut']
    mesh = import_base(FEMALE_SOURCE, FEMALE_ID)
    fit_female(mesh)
    # The T-shirt painted over: a sports bra over bare skin, as the 002 female (v2_body_paint.py).
    v2_body_paint.paint_top(mesh, 'female')
    rig = standard_rig()
    spec = dict(STANDARD_SPEC, hands=dict(STANDARD_HANDS, pinky_y=FEMALE['pinky_y']))
    feet = brc.skin(mesh, rig, spec)
    armpit_weights(mesh, FEMALE['armpit'])
    bake_fists(rig, mesh)
    clips = clips_001('female')
    brc.create_animations(rig, mesh, feet, clips)
    rig['looping_clips'] = [name for name, *_ in clips]

    body = cut_part(mesh, neck['z'], 'below', 'Body')
    loop = snap_neck(body, neck['z'], neck, FEMALE['neck'], FEMALE['adapt'])
    body_weights(body, neck, loop)
    seam_normals(body, neck, loop)
    body_shape_keys(body, neck, loop, 'female')
    neck_thin_key(body, neck, loop, NECK_THIN_REACH['body'])
    skin_to(body, rig)
    rename_bones(rig)
    rig.data.name = 'standard_v1'
    export_glb(OUT / f'body/{FEMALE_ID}/model.glb', rig, body, True, image_format='JPEG')
    write_json(OUT / f'body/{FEMALE_ID}/normalization.json',
               normalization('body', FEMALE_ID, FEMALE_SOURCE, neck, 1.0, [0.0, 0.0, 0.0],
                             {'sex': 'female', 'neck_thin_default': 1.0,
                              'fit': {'neck_lift_z': list(FEMALE['neck_lift']), 'neck_lift': round(FEMALE['lift'], 4),
                                      'hand_x': [list(pair) for pair in FEMALE['hand_x']],
                                      'arm_y': [list(pair) for pair in FEMALE['arm_y']],
                                      'thumb': FEMALE['thumb'], 'pinky': FEMALE['pinky'], 'pinky_y': FEMALE['pinky_y']}}))


def build_eyes():
    """The eye plates (EyeL / EyeR, placed per face by face/<id>/eyes.json) and the placeholder textures."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    plates = v2_eyes.plate_objects()
    path = OUT / 'eyes/eye_plate.glb'
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for obj in plates:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False, export_yup=True,
                              export_extras=True)
    print('V2_EXPORT', rel(path))
    for sex in ('male', 'female'):
        for name, (rgba, mask) in v2_eyes.eye_textures(sex).items():
            folder = OUT / f'eyes/placeholder_{sex}'
            v2_eyes.save_png(folder / f'{name}.png', rgba)
            v2_eyes.save_png(folder / f'{name}_mask.png', v2_eyes.mask_rgba(mask))
            print('V2_TEXTURE', rel(folder / f'{name}.png'), rel(folder / f'{name}_mask.png'))


def build_eye_types():
    """The eye types' textures (eyes/types/<id>/<sex>/, face_patterns.json "eye_type"): one set per sex (alike:
    the lashes are drawn by the shader at the character's lash_length), the same for every face of that sex. The placeholder sets (the "standard" type of
    each face) are built by build_eyes."""
    for kind in v2_eyes.EYE_TYPES:
        for sex in v2_eyes.SEXES:
            folder = OUT / f'eyes/types/{kind}/{sex}'
            for name, (rgba, mask) in v2_eyes.type_textures(kind, sex).items():
                v2_eyes.save_png(folder / f'{name}.png', rgba)
                v2_eyes.save_png(folder / f'{name}_mask.png', v2_eyes.mask_rgba(mask))
                print('V2_TEXTURE', rel(folder / f'{name}.png'), rel(folder / f'{name}_mask.png'))


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument('--only', nargs='*', choices=['base', 'female', 'eyes', 'eye_types', *HEADS])
    args = parser.parse_args(argv)
    wanted = args.only or ['base', 'female', 'eyes', 'eye_types', *HEADS]
    if 'eyes' in wanted:
        build_eyes()
    if 'eye_types' in wanted:
        build_eye_types()
    if 'base' in wanted:
        profile = build_base()
    else:
        profile = json.loads((OUT / 'profiles/standard.json').read_text(encoding='utf-8'))
    if 'female' in wanted:
        build_female(profile)
    for head_id in HEADS:
        if head_id in wanted:
            build_head(head_id, profile)


if __name__ == '__main__':
    main()
