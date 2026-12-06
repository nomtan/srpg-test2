"""Rigs a whole-character Tripo model (one static T-pose mesh, not the Body + Face standard).

Source (never overwritten): assets/characters/tripo/characters/<id>/model.glb
Output: assets/characters/standalone/<id>/model.glb, with a skeleton of its own fitted to the
model (not humanoid_v1) and the in-place clips idle, walk and run. No weapon sockets.

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/build_rigged_character.py -- --id test --preview artifacts/rigged_character_preview

Each model has its own bone placement, hand regions and cloth bounds (CHARACTERS); the bone names,
the cloth chains (Cape1-3, optional Tabard1-2) and the clips are shared.

Blender axes: the character faces -Y, its left is +X, up is +Z. Pose angles are radians about the
armature axes (see build_enemy.py): +X pitches an upward bone forward and swings a downward bone
back, +Z turns toward the character's left.
"""
import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_enemy as be  # noqa: E402

ROOT = be.ROOT
FPS = be.FPS
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)

# Bone: (head, tail, parent, distance radius). Root is the non-deforming ground pivot. The cape
# and the tabard hang from chains of their own so the legs do not drag the cloth.
TEST_BONES = {
    'Root': ((0, -.03, 0), (0, -.03, .15), None, None),
    'Hips': ((0, -.03, .47), (0, -.035, .54), 'Root', .07),
    'Spine': ((0, -.035, .54), (0, -.04, .62), 'Hips', .07),
    'Chest': ((0, -.04, .62), (0, -.04, .68), 'Spine', .08),
    'UpperChest': ((0, -.04, .68), (0, -.035, .74), 'Chest', .08),
    'Neck': ((0, -.035, .74), (0, -.035, .79), 'UpperChest', .03),
    'Head': ((0, -.035, .79), (0, -.035, .97), 'Neck', .08),
    # The source T-pose is not symmetric: the right arm runs about 3.5 cm further forward than the left
    # (wrist y 0.005 against 0.049, hand 0.01 against 0.055), so each arm follows its own centre line.
    'LeftShoulder': ((.03, -.01, .71), (.12, 0, .715), 'UpperChest', .03),
    'LeftArm': ((.12, 0, .715), (.26, .03, .695), 'LeftShoulder', .035),
    'LeftForeArm': ((.26, .03, .695), (.39, .048, .677), 'LeftArm', .03),
    'LeftForeArmTwist1': ((.303, .036, .689), (.347, .042, .683), 'LeftForeArm', .03),
    'LeftForeArmTwist2': ((.347, .042, .683), (.39, .048, .677), 'LeftForeArm', .03),
    'LeftHand': ((.39, .048, .677), (.443, .054, .673), 'LeftForeArm', .025),
    'LeftFingers1': ((.443, .054, .673), (.465, .057, .677), 'LeftHand', .01),
    'LeftFingers2': ((.465, .057, .677), (.487, .057, .677), 'LeftFingers1', .01),
    'LeftThumb1': ((.40, .03, .668), (.422, .022, .668), 'LeftHand', .008),
    'LeftThumb2': ((.422, .022, .668), (.442, .018, .668), 'LeftThumb1', .008),
    'LeftPinky': ((.41, .086, .672), (.44, .102, .672), 'LeftHand', .008),
    'RightShoulder': ((-.03, -.015, .71), (-.12, -.02, .715), 'UpperChest', .03),
    'RightArm': ((-.12, -.02, .715), (-.26, -.001, .692), 'RightShoulder', .035),
    'RightForeArm': ((-.26, -.001, .692), (-.39, .005, .681), 'RightArm', .03),
    'RightForeArmTwist1': ((-.303, .001, .688), (-.347, .003, .685), 'RightForeArm', .03),
    'RightForeArmTwist2': ((-.347, .003, .685), (-.39, .005, .681), 'RightForeArm', .03),
    'RightHand': ((-.39, .005, .681), (-.443, .011, .672), 'RightForeArm', .025),
    'RightFingers1': ((-.443, .011, .672), (-.465, .01, .677), 'RightHand', .01),
    'RightFingers2': ((-.465, .01, .677), (-.487, .01, .677), 'RightFingers1', .01),
    'RightThumb1': ((-.40, -.015, .668), (-.422, -.023, .668), 'RightHand', .008),
    'RightThumb2': ((-.422, -.023, .668), (-.442, -.027, .668), 'RightThumb1', .008),
    'RightPinky': ((-.41, .042, .672), (-.44, .058, .672), 'RightHand', .008),
    'LeftUpLeg': ((.09, -.03, .46), (.10, -.04, .27), 'Hips', .05),
    'LeftLeg': ((.10, -.04, .27), (.095, -.02, .06), 'LeftUpLeg', .04),
    'LeftFoot': ((.095, -.02, .06), (.095, -.075, .015), 'LeftLeg', .03),
    'LeftToe': ((.095, -.075, .015), (.095, -.14, .01), 'LeftFoot', .02),
    'RightUpLeg': ((-.09, -.03, .46), (-.10, -.04, .27), 'Hips', .05),
    'RightLeg': ((-.10, -.04, .27), (-.095, -.02, .06), 'RightUpLeg', .04),
    'RightFoot': ((-.095, -.02, .06), (-.095, -.075, .015), 'RightLeg', .03),
    'RightToe': ((-.095, -.075, .015), (-.095, -.14, .01), 'RightFoot', .02),
    'Cape1': ((0, .07, .62), (0, .09, .43), 'Chest', None),
    'Cape2': ((0, .09, .43), (0, .11, .24), 'Cape1', None),
    'Cape3': ((0, .11, .24), (0, .13, .05), 'Cape2', None),
    'Tabard1': ((0, -.12, .44), (0, -.125, .25), 'Hips', None),
    'Tabard2': ((0, -.125, .25), (0, -.13, .04), 'Tabard1', None),
}

# Exported bone names follow humanoid_v1 (Mixamo-style), so the shared procedural clips and equipment
# (SwordCombat, SwordGait, GaitCycle, GroundSit) recognise this skeleton. The cloth chains keep their names.
EXPORT_NAMES = {'Hips': 'mixamorig_Hips', 'Spine': 'mixamorig_Spine', 'Chest': 'mixamorig_Spine1',
                'UpperChest': 'mixamorig_Spine2', 'Neck': 'mixamorig_Neck', 'Head': 'head'}
for _side in ('Left', 'Right'):
    for _part, _name in (('Shoulder', 'Shoulder'), ('Arm', 'Arm'), ('ForeArm', 'ForeArm'), ('Hand', 'Hand'),
                         ('ForeArmTwist1', 'ForeArmTwist1'), ('ForeArmTwist2', 'ForeArmTwist2'),
                         ('Fingers1', 'HandMiddle1'), ('Fingers2', 'HandMiddle2'), ('Thumb1', 'HandThumb1'),
                         ('Thumb2', 'HandThumb2'), ('Pinky', 'HandPinky1'), ('UpLeg', 'UpLeg'), ('Leg', 'Leg'), ('Foot', 'Foot'), ('Toe', 'ToeBase')):
        EXPORT_NAMES[_side + _part] = f'mixamorig_{_side}{_name}'

# The forearm skins only its elbow third; the twist bones (children of the forearm, turned at runtime
# by scripts/character/forearm_twist.gd by 1/3 and 2/3 of the hand's turn about the arm) carry the rest,
# so a grip that turns the hand spreads along the gauntlet instead of wringing the wrist.
TEST_SKIN_SEGMENTS = {'LeftForeArm': ((.26, .03, .695), (.303, .036, .689)),
                 'RightForeArm': ((-.26, -.001, .692), (-.303, .001, .688))}

# The hands are weighted by region, not by distance (their bones lie closer together than the hand is
# wide). Along the arm (|x|): the hand from `wrist` (blending in over `wrist_blend`) to the knuckles,
# then the two finger bones. Across it, from each hand's centre line `centre` (y): the thumb is in
# front of `thumb_y` within `thumb_u`, the line moving `thumb_slope` further forward per metre along the
# arm so the index finger beside the thumb's tip stays a finger; the stubby little finger lies behind
# `pinky_y` beyond `pinky_u`.
TEST_HANDS = {'wrist': .388, 'wrist_blend': .01, 'knuckle': .443, 'middle': .465, 'blend': .004,
         'thumb_y': -.022, 'thumb_slope': .4, 'thumb_u': (.398, .452), 'thumb_joint': .422, 'pinky_y': .028, 'pinky_u': .409,
         'centre': {'Left': .054, 'Right': .01}, 'top': .72, 'bottom': .63}

# test2 (replaced 2026-12-03): a crusader in white plate with a blue cape and hood: round crossed
# pauldron badges, a belt (z 0.565-0.61) with pouches on the hips, a front panel with a blue cross hanging
# from the belt to z 0.27 (|x| < 0.05, y -0.155 to -0.12), tassets out to |x| 0.15, and a cape that lies
# on the back down to the belt and hangs free below it (inner face y 0.06 at the waist, 0.11 lower down),
# wrapping around the sides out to |x| 0.31 above its hem (z 0.14). The T-pose is symmetric and the arms
# run level just behind the centre line (y -0.013, z 0.738 to 0.733): elbow 0.245 (the ring between the
# upper and lower arm plates), wrist 0.385 (the end of the gauntlet's cuff). The fingers part at 0.425 and
# end at 0.465; the thumb lies in front of the palm (y < -0.04, x 0.39-0.43), slightly low (z 0.71-0.72),
# and the short little finger behind (y > 0.015). Knee 0.30, ankle 0.08.
TEST2_BONES = dict(TEST_BONES)
TEST2_BONES.update({
    'Hips': ((0, -.035, .48), (0, -.035, .56), 'Root', .07),
    'Spine': ((0, -.035, .56), (0, -.035, .63), 'Hips', .07),
    'Chest': ((0, -.035, .63), (0, -.03, .69), 'Spine', .08),
    'UpperChest': ((0, -.03, .69), (0, -.025, .75), 'Chest', .08),
    'Neck': ((0, -.025, .75), (0, -.025, .805), 'UpperChest', .03),
    'Head': ((0, -.025, .805), (0, -.03, .99), 'Neck', .08),
    'LeftShoulder': ((.03, -.025, .735), (.12, -.015, .74), 'UpperChest', .03),
    'LeftArm': ((.12, -.015, .74), (.245, -.013, .738), 'LeftShoulder', .035),
    'LeftForeArm': ((.245, -.013, .738), (.385, -.012, .733), 'LeftArm', .03),
    'LeftForeArmTwist1': ((.2917, -.0127, .7363), (.3383, -.0123, .7347), 'LeftForeArm', .03),
    'LeftForeArmTwist2': ((.3383, -.0123, .7347), (.385, -.012, .733), 'LeftForeArm', .03),
    'LeftHand': ((.385, -.012, .733), (.425, -.008, .729), 'LeftForeArm', .025),
    'LeftFingers1': ((.425, -.008, .729), (.445, -.008, .728), 'LeftHand', .01),
    'LeftFingers2': ((.445, -.008, .728), (.465, -.008, .727), 'LeftFingers1', .01),
    'LeftThumb1': ((.39, -.042, .722), (.41, -.05, .718), 'LeftHand', .008),
    'LeftThumb2': ((.41, -.05, .718), (.43, -.053, .716), 'LeftThumb1', .008),
    'LeftPinky': ((.41, .022, .728), (.44, .025, .728), 'LeftHand', .008),
    'RightShoulder': ((-.03, -.025, .735), (-.12, -.015, .74), 'UpperChest', .03),
    'RightArm': ((-.12, -.015, .74), (-.245, -.013, .738), 'RightShoulder', .035),
    'RightForeArm': ((-.245, -.013, .738), (-.385, -.012, .733), 'RightArm', .03),
    'RightForeArmTwist1': ((-.2917, -.0127, .7363), (-.3383, -.0123, .7347), 'RightForeArm', .03),
    'RightForeArmTwist2': ((-.3383, -.0123, .7347), (-.385, -.012, .733), 'RightForeArm', .03),
    'RightHand': ((-.385, -.012, .733), (-.425, -.008, .729), 'RightForeArm', .025),
    'RightFingers1': ((-.425, -.008, .729), (-.445, -.008, .728), 'RightHand', .01),
    'RightFingers2': ((-.445, -.008, .728), (-.465, -.008, .727), 'RightFingers1', .01),
    'RightThumb1': ((-.39, -.042, .722), (-.41, -.05, .718), 'RightHand', .008),
    'RightThumb2': ((-.41, -.05, .718), (-.43, -.053, .716), 'RightThumb1', .008),
    'RightPinky': ((-.41, .022, .728), (-.44, .025, .728), 'RightHand', .008),
    'LeftUpLeg': ((.095, -.03, .47), (.10, -.04, .30), 'Hips', .05),
    'LeftLeg': ((.10, -.04, .30), (.105, -.025, .08), 'LeftUpLeg', .04),
    'LeftFoot': ((.105, -.025, .08), (.105, -.08, .025), 'LeftLeg', .03),
    'LeftToe': ((.105, -.08, .025), (.105, -.14, .01), 'LeftFoot', .02),
    'RightUpLeg': ((-.095, -.03, .47), (-.10, -.04, .30), 'Hips', .05),
    'RightLeg': ((-.10, -.04, .30), (-.105, -.025, .08), 'RightUpLeg', .04),
    'RightFoot': ((-.105, -.025, .08), (-.105, -.08, .025), 'RightLeg', .03),
    'RightToe': ((-.105, -.08, .025), (-.105, -.14, .01), 'RightFoot', .02),
    # The cape lies on the back down to the belt and hangs free below it; the front panel hangs from
    # the belt.
    'Cape1': ((0, .07, .58), (0, .09, .40), 'Hips', None),
    'Cape2': ((0, .09, .40), (0, .12, .24), 'Cape1', None),
    'Cape3': ((0, .12, .24), (0, .15, .12), 'Cape2', None),
    'Tabard1': ((0, -.135, .54), (0, -.14, .42), 'Hips', None),
    'Tabard2': ((0, -.14, .42), (0, -.145, .27), 'Tabard1', None),
})
TEST2_SKIN_SEGMENTS = {'LeftForeArm': ((.245, -.013, .738), (.2917, -.0127, .7363)),
                       'RightForeArm': ((-.245, -.013, .738), (-.2917, -.0127, .7363))}
# Centre y -0.008: the fingers lie within y -0.04 to 0.03 (the little finger behind 0.015); the thumb is
# in front of y -0.04, beside the index finger (y -0.022 to -0.038).
TEST2_HANDS = {'wrist': .385, 'wrist_blend': .01, 'knuckle': .425, 'middle': .445, 'blend': .004,
               'thumb_y': -.032, 'thumb_slope': .1, 'thumb_u': (.39, .435), 'thumb_joint': .41, 'pinky_y': .023, 'pinky_u': .41,
               'centre': {'Left': -.008, 'Right': -.008}, 'top': .765, 'bottom': .695}

# test3 (replaced 2026-11-15): a bearded knight in dark plate with spiked pauldrons (up to z 0.862,
# |x| 0.07-0.205) and a high collar (to z 0.85, |x| < 0.07), two belts (z ~0.56-0.59) with pouches on
# the hips, and a long coat split into panels below the belt: a pointed front panel (|x| < 0.06, to z
# 0.26), long side panels (|x| 0.12-0.175, to z 0.12) and a back panel (y > 0.06, to z 0.17). The source
# is exported in centimetres (height 97.3), so it is scaled by 0.01 on import. The T-pose is symmetric,
# the arms level on the centre line (y 0, z 0.748 at the shoulder to 0.738 at the hand): elbow 0.235
# where the strapped bracer begins, wrist 0.385. The gauntlet's four fingers start at one knuckle line
# (0.432, tips 0.488), so there is no pinky region; the thumb hangs low in front of the palm (y < -0.04,
# z 0.715-0.725, x 0.39-0.445). Knee 0.30, ankle 0.08.
TEST3_BONES = dict(TEST_BONES)
TEST3_BONES.update({
    'Root': ((0, -.015, 0), (0, -.015, .15), None, None),
    'Hips': ((0, -.015, .46), (0, -.015, .54), 'Root', .07),
    'Spine': ((0, -.015, .54), (0, -.017, .62), 'Hips', .07),
    'Chest': ((0, -.017, .62), (0, -.015, .68), 'Spine', .08),
    'UpperChest': ((0, -.015, .68), (0, -.013, .76), 'Chest', .08),
    'Neck': ((0, -.013, .76), (0, -.013, .82), 'UpperChest', .03),
    'Head': ((0, -.013, .82), (0, -.015, .97), 'Neck', .08),
})
for _side, _s in (('Left', 1), ('Right', -1)):
    TEST3_BONES.update({
        _side + 'Shoulder': ((_s * .03, -.01, .73), (_s * .12, 0, .748), 'UpperChest', .03),
        _side + 'Arm': ((_s * .12, 0, .748), (_s * .235, 0, .742), _side + 'Shoulder', .035),
        _side + 'ForeArm': ((_s * .235, 0, .742), (_s * .385, 0, .738), _side + 'Arm', .03),
        _side + 'ForeArmTwist1': ((_s * .285, 0, .7407), (_s * .335, 0, .7393), _side + 'ForeArm', .03),
        _side + 'ForeArmTwist2': ((_s * .335, 0, .7393), (_s * .385, 0, .738), _side + 'ForeArm', .03),
        _side + 'Hand': ((_s * .385, 0, .738), (_s * .432, 0, .738), _side + 'ForeArm', .025),
        _side + 'Fingers1': ((_s * .432, 0, .738), (_s * .458, 0, .739), _side + 'Hand', .01),
        _side + 'Fingers2': ((_s * .458, 0, .739), (_s * .486, 0, .739), _side + 'Fingers1', .01),
        _side + 'Thumb1': ((_s * .395, -.03, .73), (_s * .418, -.045, .722), _side + 'Hand', .008),
        _side + 'Thumb2': ((_s * .418, -.045, .722), (_s * .445, -.05, .718), _side + 'Thumb1', .008),
        _side + 'Pinky': ((_s * .432, .025, .738), (_s * .46, .027, .738), _side + 'Hand', .008),
        _side + 'UpLeg': ((_s * .08, -.015, .46), (_s * .08, 0, .30), 'Hips', .05),
        _side + 'Leg': ((_s * .08, 0, .30), (_s * .088, .002, .08), _side + 'UpLeg', .04),
        _side + 'Foot': ((_s * .088, .002, .08), (_s * .09, -.06, .02), _side + 'Leg', .03),
        _side + 'Toe': ((_s * .09, -.06, .02), (_s * .09, -.12, .008), _side + 'Foot', .02),
    })
TEST3_BONES.update({
    # The back and side panels ride the cape chain; the front panel hangs from the belt.
    'Cape1': ((0, .07, .52), (0, .09, .38), 'Hips', None),
    'Cape2': ((0, .09, .38), (0, .11, .25), 'Cape1', None),
    'Cape3': ((0, .11, .25), (0, .125, .12), 'Cape2', None),
    'Tabard1': ((0, -.11, .54), (0, -.115, .40), 'Hips', None),
    'Tabard2': ((0, -.115, .40), (0, -.12, .25), 'Tabard1', None),
})
TEST3_SKIN_SEGMENTS = {'LeftForeArm': ((.235, 0, .742), (.285, 0, .7407)),
                       'RightForeArm': ((-.235, 0, .742), (-.285, 0, .7407))}
# The fingers lie within y -0.03 to 0.03; the thumb is everything in front of y -0.036. pinky_y beyond
# the hand: no pinky region.
TEST3_HANDS = {'wrist': .385, 'wrist_blend': .01, 'knuckle': .432, 'middle': .458, 'blend': .004,
               'thumb_y': -.036, 'thumb_slope': 0, 'thumb_u': (.392, .45), 'thumb_joint': .418, 'pinky_y': 1, 'pinky_u': .432,
               'centre': {'Left': 0, 'Right': 0}, 'top': .77, 'bottom': .70}

# test4: a bare-chested youth with a sash, loose tiered trousers gathered above the shins, and a
# torn front panel hanging from the sash (slightly to the right of centre, y -0.07 to -0.12, down to
# z 0.12). No cape: the cape chain stays for the shared clips but holds no vertices. The T-pose is
# symmetric, the arms just behind the centre line (y +0.02); the short bare upper arm meets a wide
# bracer at the elbow (0.23), wrist 0.37. The fingers are spread (knuckles 0.44, tips 0.487), the
# thumb lies in front along the palm and the little finger behind. Knees hide in the trousers (~0.25).
TEST4_BONES = dict(TEST_BONES)
TEST4_BONES.update({
    'Root': ((0, -.02, 0), (0, -.02, .15), None, None),
    'Hips': ((0, -.02, .46), (0, -.025, .54), 'Root', .07),
    'Spine': ((0, -.025, .54), (0, -.03, .62), 'Hips', .07),
    'Chest': ((0, -.03, .62), (0, -.03, .68), 'Spine', .08),
    'UpperChest': ((0, -.03, .68), (0, -.025, .755), 'Chest', .08),
    'Neck': ((0, -.025, .755), (0, -.02, .79), 'UpperChest', .03),
    'Head': ((0, -.02, .79), (0, -.01, .97), 'Neck', .08),
    'LeftShoulder': ((.03, -.015, .745), (.10, .015, .745), 'UpperChest', .03),
    'LeftArm': ((.10, .015, .745), (.23, .022, .737), 'LeftShoulder', .035),
    'LeftForeArm': ((.23, .022, .737), (.37, .03, .727), 'LeftArm', .03),
    'LeftForeArmTwist1': ((.2767, .0247, .7337), (.3233, .0273, .7303), 'LeftForeArm', .03),
    'LeftForeArmTwist2': ((.3233, .0273, .7303), (.37, .03, .727), 'LeftForeArm', .03),
    'LeftHand': ((.37, .03, .727), (.44, .03, .733), 'LeftForeArm', .025),
    'LeftFingers1': ((.44, .03, .733), (.462, .03, .733), 'LeftHand', .01),
    'LeftFingers2': ((.462, .03, .733), (.485, .03, .733), 'LeftFingers1', .01),
    'LeftThumb1': ((.385, -.015, .715), (.41, -.022, .712), 'LeftHand', .008),
    'LeftThumb2': ((.41, -.022, .712), (.435, -.026, .712), 'LeftThumb1', .008),
    'LeftPinky': ((.43, .062, .73), (.46, .066, .73), 'LeftHand', .008),
    'RightShoulder': ((-.03, -.015, .745), (-.10, .015, .745), 'UpperChest', .03),
    'RightArm': ((-.10, .015, .745), (-.23, .022, .737), 'RightShoulder', .035),
    'RightForeArm': ((-.23, .022, .737), (-.37, .03, .727), 'RightArm', .03),
    'RightForeArmTwist1': ((-.2767, .0247, .7337), (-.3233, .0273, .7303), 'RightForeArm', .03),
    'RightForeArmTwist2': ((-.3233, .0273, .7303), (-.37, .03, .727), 'RightForeArm', .03),
    'RightHand': ((-.37, .03, .727), (-.44, .03, .733), 'RightForeArm', .025),
    'RightFingers1': ((-.44, .03, .733), (-.462, .03, .733), 'RightHand', .01),
    'RightFingers2': ((-.462, .03, .733), (-.485, .03, .733), 'RightFingers1', .01),
    'RightThumb1': ((-.385, -.015, .715), (-.41, -.022, .712), 'RightHand', .008),
    'RightThumb2': ((-.41, -.022, .712), (-.435, -.026, .712), 'RightThumb1', .008),
    'RightPinky': ((-.43, .062, .73), (-.46, .066, .73), 'RightHand', .008),
    'LeftUpLeg': ((.085, -.015, .46), (.09, -.005, .25), 'Hips', .05),
    'LeftLeg': ((.09, -.005, .25), (.093, 0, .07), 'LeftUpLeg', .04),
    'LeftFoot': ((.093, 0, .07), (.10, -.06, .02), 'LeftLeg', .03),
    'LeftToe': ((.10, -.06, .02), (.10, -.11, .01), 'LeftFoot', .02),
    'RightUpLeg': ((-.085, -.015, .46), (-.09, -.005, .25), 'Hips', .05),
    'RightLeg': ((-.09, -.005, .25), (-.093, 0, .07), 'RightUpLeg', .04),
    'RightFoot': ((-.093, 0, .07), (-.10, -.06, .02), 'RightLeg', .03),
    'RightToe': ((-.10, -.06, .02), (-.10, -.11, .01), 'RightFoot', .02),
    'Cape1': ((0, .06, .54), (0, .07, .40), 'Hips', None),
    'Cape2': ((0, .07, .40), (0, .08, .27), 'Cape1', None),
    'Cape3': ((0, .08, .27), (0, .09, .14), 'Cape2', None),
    # The front panel hangs from the sash.
    'Tabard1': ((-.01, -.10, .54), (-.015, -.105, .36), 'Hips', None),
    'Tabard2': ((-.015, -.105, .36), (-.02, -.11, .14), 'Tabard1', None),
})
TEST4_SKIN_SEGMENTS = {'LeftForeArm': ((.23, .022, .737), (.2767, .0247, .7337)),
                       'RightForeArm': ((-.23, .022, .737), (-.2767, .0247, .7337))}
TEST4_HANDS = {'wrist': .37, 'wrist_blend': .01, 'knuckle': .44, 'middle': .462, 'blend': .004,
               'thumb_y': -.042, 'thumb_slope': 0, 'thumb_u': (.38, .44), 'thumb_joint': .41, 'pinky_y': .028, 'pinky_u': .43,
               'centre': {'Left': .03, 'Right': .03}, 'top': .765, 'bottom': .70}

# test5: a crusader in a bucket helm: a white surcoat with a black cross over dark plate, a hood draped
# on the shoulders (up to z 0.83, |x| < 0.12), a belt at z 0.58-0.60 with a pouch on the right hip, a
# front panel hanging from the belt to z 0.105 (|x| < 0.06), and a cape lying on the back down to the
# belt and hanging free below it (to z 0.09, y up to 0.126), with a narrow strip down each side (|x|
# 0.10-0.19). The arms are long and level (y -0.005, z 0.757): elbow 0.235 where the flared bracer
# begins, wrist band 0.326-0.35. The gauntlet's four fingers start at one knuckle line (0.392, tips
# 0.457), so there is no pinky region; the thumb lies low in front of the palm (y < -0.043, z
# 0.733-0.76, x 0.348-0.41). Knee plates at z 0.27-0.36, ankle 0.08.
TEST5_BONES = dict(TEST_BONES)
TEST5_BONES.update({
    'Root': ((0, -.02, 0), (0, -.02, .15), None, None),
    'Hips': ((0, -.02, .48), (0, -.023, .56), 'Root', .07),
    'Spine': ((0, -.023, .56), (0, -.025, .63), 'Hips', .07),
    'Chest': ((0, -.025, .63), (0, -.02, .69), 'Spine', .08),
    'UpperChest': ((0, -.02, .69), (0, -.017, .75), 'Chest', .08),
    'Neck': ((0, -.017, .75), (0, -.02, .80), 'UpperChest', .03),
    'Head': ((0, -.02, .80), (0, -.028, .975), 'Neck', .08),
    'LeftShoulder': ((.03, -.017, .74), (.115, -.005, .757), 'UpperChest', .03),
    'LeftArm': ((.115, -.005, .757), (.235, -.005, .757), 'LeftShoulder', .035),
    'LeftForeArm': ((.235, -.005, .757), (.338, -.01, .757), 'LeftArm', .03),
    'LeftForeArmTwist1': ((.2693, -.0067, .757), (.3037, -.0083, .757), 'LeftForeArm', .03),
    'LeftForeArmTwist2': ((.3037, -.0083, .757), (.338, -.01, .757), 'LeftForeArm', .03),
    'LeftHand': ((.338, -.01, .757), (.392, -.012, .752), 'LeftForeArm', .025),
    'LeftFingers1': ((.392, -.012, .752), (.42, -.012, .751), 'LeftHand', .01),
    'LeftFingers2': ((.42, -.012, .751), (.452, -.012, .75), 'LeftFingers1', .01),
    'LeftThumb1': ((.352, -.042, .75), (.38, -.055, .745), 'LeftHand', .008),
    'LeftThumb2': ((.38, -.055, .745), (.408, -.062, .742), 'LeftThumb1', .008),
    'LeftPinky': ((.40, .009, .751), (.43, .009, .751), 'LeftHand', .008),
    'RightShoulder': ((-.03, -.017, .74), (-.115, -.005, .757), 'UpperChest', .03),
    'RightArm': ((-.115, -.005, .757), (-.235, -.005, .757), 'RightShoulder', .035),
    'RightForeArm': ((-.235, -.005, .757), (-.338, -.01, .757), 'RightArm', .03),
    'RightForeArmTwist1': ((-.2693, -.0067, .757), (-.3037, -.0083, .757), 'RightForeArm', .03),
    'RightForeArmTwist2': ((-.3037, -.0083, .757), (-.338, -.01, .757), 'RightForeArm', .03),
    'RightHand': ((-.338, -.01, .757), (-.392, -.012, .752), 'RightForeArm', .025),
    'RightFingers1': ((-.392, -.012, .752), (-.42, -.012, .751), 'RightHand', .01),
    'RightFingers2': ((-.42, -.012, .751), (-.452, -.012, .75), 'RightFingers1', .01),
    'RightThumb1': ((-.352, -.042, .75), (-.38, -.055, .745), 'RightHand', .008),
    'RightThumb2': ((-.38, -.055, .745), (-.408, -.062, .742), 'RightThumb1', .008),
    'RightPinky': ((-.40, .009, .751), (-.43, .009, .751), 'RightHand', .008),
    'LeftUpLeg': ((.095, -.02, .47), (.10, -.03, .30), 'Hips', .05),
    'LeftLeg': ((.10, -.03, .30), (.105, -.015, .08), 'LeftUpLeg', .04),
    'LeftFoot': ((.105, -.015, .08), (.108, -.07, .025), 'LeftLeg', .03),
    'LeftToe': ((.108, -.07, .025), (.11, -.12, .01), 'LeftFoot', .02),
    'RightUpLeg': ((-.095, -.02, .47), (-.10, -.03, .30), 'Hips', .05),
    'RightLeg': ((-.10, -.03, .30), (-.105, -.015, .08), 'RightUpLeg', .04),
    'RightFoot': ((-.105, -.015, .08), (-.108, -.07, .025), 'RightLeg', .03),
    'RightToe': ((-.108, -.07, .025), (-.11, -.12, .01), 'RightFoot', .02),
    # The cape lies on the back down to the belt and hangs free below it; the front panel hangs from
    # the belt.
    'Cape1': ((0, .06, .58), (0, .08, .40), 'Hips', None),
    'Cape2': ((0, .08, .40), (0, .10, .24), 'Cape1', None),
    'Cape3': ((0, .10, .24), (0, .125, .09), 'Cape2', None),
    'Tabard1': ((0, -.105, .56), (0, -.105, .34), 'Hips', None),
    'Tabard2': ((0, -.105, .34), (0, -.10, .10), 'Tabard1', None),
})
TEST5_SKIN_SEGMENTS = {'LeftForeArm': ((.235, -.005, .757), (.2693, -.0067, .757)),
                       'RightForeArm': ((-.235, -.005, .757), (-.2693, -.0067, .757))}
# Centre y -0.012: the fingers lie within y -0.042 to 0.017; the thumb line moves forward along the
# arm so the index finger (y > -0.042) beside the thumb's tip stays a finger.
TEST5_HANDS = {'wrist': .338, 'wrist_blend': .01, 'knuckle': .392, 'middle': .42, 'blend': .004,
               'thumb_y': -.03, 'thumb_slope': .2, 'thumb_u': (.35, .415), 'thumb_joint': .38, 'pinky_y': 1, 'pinky_u': .40,
               'centre': {'Left': -.012, 'Right': -.012}, 'top': .79, 'bottom': .72}

# test6: a barefoot youth with spiky black hair: bare chest, a band on each upper arm, a wide belt with a
# skull charm and two canisters on the left front and a pouch behind, baggy trousers gathered at a cuff
# (z 0.22) above wrapped shins. No cape and no tabard. The arms sweep back from the shoulders (y 0.01 at
# x 0.10, 0.07 at the wrist 0.30, 0.10 at the fingertips) and fall slightly (z 0.715 to 0.695); the
# dark bracer runs 0.24-0.30. The hand turns a further 20 degrees back: knuckles 0.345, tips 0.393; the
# thumb hangs low in front of the palm (z 0.67-0.69, y < 0.058) and the short little finger lies
# behind it (y > 0.112, from 0.33). Crotch 0.36 under the baggy trousers, knee about 0.24, ankle 0.07.
TEST6_BONES = dict(TEST_BONES)
for _name in ('Tabard1', 'Tabard2'):
    del TEST6_BONES[_name]
TEST6_BONES.update({
    'Root': ((0, -.025, 0), (0, -.025, .15), None, None),
    'Hips': ((0, -.025, .44), (0, -.025, .52), 'Root', .07),
    'Spine': ((0, -.025, .52), (0, -.03, .60), 'Hips', .07),
    'Chest': ((0, -.03, .60), (0, -.025, .66), 'Spine', .08),
    'UpperChest': ((0, -.025, .66), (0, -.012, .745), 'Chest', .08),
    'Neck': ((0, -.012, .745), (0, -.008, .785), 'UpperChest', .03),
    'Head': ((0, -.008, .785), (0, -.015, .975), 'Neck', .08),
    'LeftShoulder': ((.03, -.015, .715), (.10, .01, .715), 'UpperChest', .03),
    'LeftArm': ((.10, .01, .715), (.205, .04, .708), 'LeftShoulder', .035),
    'LeftForeArm': ((.205, .04, .708), (.30, .07, .70), 'LeftArm', .03),
    'LeftForeArmTwist1': ((.2367, .05, .7053), (.2683, .06, .7027), 'LeftForeArm', .03),
    'LeftForeArmTwist2': ((.2683, .06, .7027), (.30, .07, .70), 'LeftForeArm', .03),
    'LeftHand': ((.30, .07, .70), (.345, .09, .697), 'LeftForeArm', .025),
    'LeftFingers1': ((.345, .09, .697), (.368, .10, .696), 'LeftHand', .01),
    'LeftFingers2': ((.368, .10, .696), (.393, .108, .695), 'LeftFingers1', .01),
    'LeftThumb1': ((.318, .052, .685), (.333, .05, .678), 'LeftHand', .008),
    'LeftThumb2': ((.333, .05, .678), (.348, .05, .675), 'LeftThumb1', .008),
    'LeftPinky': ((.335, .115, .698), (.36, .122, .698), 'LeftHand', .008),
    'RightShoulder': ((-.03, -.015, .715), (-.10, .01, .715), 'UpperChest', .03),
    'RightArm': ((-.10, .01, .715), (-.205, .036, .708), 'RightShoulder', .035),
    'RightForeArm': ((-.205, .036, .708), (-.30, .065, .70), 'RightArm', .03),
    'RightForeArmTwist1': ((-.2367, .0457, .7053), (-.2683, .0553, .7027), 'RightForeArm', .03),
    'RightForeArmTwist2': ((-.2683, .0553, .7027), (-.30, .065, .70), 'RightForeArm', .03),
    'RightHand': ((-.30, .065, .70), (-.345, .084, .697), 'RightForeArm', .025),
    'RightFingers1': ((-.345, .084, .697), (-.368, .093, .696), 'RightHand', .01),
    'RightFingers2': ((-.368, .093, .696), (-.393, .10, .695), 'RightFingers1', .01),
    'RightThumb1': ((-.318, .048, .685), (-.333, .046, .678), 'RightHand', .008),
    'RightThumb2': ((-.333, .046, .678), (-.348, .046, .675), 'RightThumb1', .008),
    'RightPinky': ((-.335, .108, .698), (-.36, .115, .698), 'RightHand', .008),
    'LeftUpLeg': ((.08, -.02, .42), (.09, -.015, .24), 'Hips', .05),
    'LeftLeg': ((.09, -.015, .24), (.093, -.012, .07), 'LeftUpLeg', .04),
    'LeftFoot': ((.093, -.012, .07), (.096, -.07, .02), 'LeftLeg', .03),
    'LeftToe': ((.096, -.07, .02), (.098, -.12, .01), 'LeftFoot', .02),
    'RightUpLeg': ((-.08, -.02, .42), (-.09, -.015, .24), 'Hips', .05),
    'RightLeg': ((-.09, -.015, .24), (-.093, -.012, .07), 'RightUpLeg', .04),
    'RightFoot': ((-.093, -.012, .07), (-.096, -.07, .02), 'RightLeg', .03),
    'RightToe': ((-.096, -.07, .02), (-.098, -.12, .01), 'RightFoot', .02),
    # The cape chain stays for the shared clips but holds no vertices.
    'Cape1': ((0, .06, .54), (0, .07, .40), 'Hips', None),
    'Cape2': ((0, .07, .40), (0, .08, .27), 'Cape1', None),
    'Cape3': ((0, .08, .27), (0, .09, .14), 'Cape2', None),
})
TEST6_SKIN_SEGMENTS = {'LeftForeArm': ((.205, .04, .708), (.2367, .05, .7053)),
                       'RightForeArm': ((-.205, .036, .708), (-.2367, .0457, .7053))}
# The swept hand's centre line lies at y 0.085 (left) and 0.08 (right) across the palm.
TEST6_HANDS = {'wrist': .30, 'wrist_blend': .01, 'knuckle': .345, 'middle': .368, 'blend': .004,
               'thumb_y': -.027, 'thumb_slope': 0, 'thumb_u': (.315, .352), 'thumb_joint': .335, 'pinky_y': .027, 'pinky_u': .33,
               'centre': {'Left': .085, 'Right': .08}, 'top': .725, 'bottom': .655}

# test7: a stout dwarf warrior in a horned helmet: a long orange beard from under the nose (z 0.75) over
# the chest, two braids ending at z 0.46 (|x| 0.06-0.10) and a centre tip over the belt buckle down to z
# 0.36 (|x| < 0.045, y to -0.18); large shoulder plates (to z 0.745, |x| to 0.30), a fur trim at the
# elbow (|x| 0.20-0.29), a belt at z 0.43-0.47 with pouches on the hips, a green tunic down to z 0.20
# over puffy trousers and tall boots (cuff 0.14-0.18). Exported in centimetres (height 94.7). The T-pose
# is symmetric, the arms just behind the centre line (y 0.03) and falling slightly (shoulder z 0.68,
# elbow 0.65, hand 0.633): elbow 0.225 inside the fur, gauntlet 0.29-0.36, wrist 0.36. The four fingers
# start at one knuckle line (0.43, tips 0.488), so there is no pinky region; the thumb sits low in front
# of the palm (y < -0.02, z 0.60-0.645, x 0.395-0.44). Short legs: crotch 0.19, knee 0.15, ankle 0.055.
TEST7_BONES = dict(TEST_BONES)
TEST7_BONES.update({
    'Root': ((0, .015, 0), (0, .015, .15), None, None),
    'Hips': ((0, .015, .30), (0, .015, .40), 'Root', .07),
    'Spine': ((0, .015, .40), (0, .012, .50), 'Hips', .07),
    'Chest': ((0, .012, .50), (0, .012, .60), 'Spine', .08),
    'UpperChest': ((0, .012, .60), (0, .015, .71), 'Chest', .08),
    'Neck': ((0, .015, .71), (0, .015, .76), 'UpperChest', .03),
    'Head': ((0, .015, .76), (0, .02, .95), 'Neck', .08),
})
for _side, _s in (('Left', 1), ('Right', -1)):
    TEST7_BONES.update({
        # The shoulder joint sits under the middle of the plate (|x| 0.10-0.215), not at its inner edge.
        _side + 'Shoulder': ((_s * .03, .015, .69), (_s * .16, .03, .67), 'UpperChest', .03),
        _side + 'Arm': ((_s * .16, .03, .67), (_s * .225, .033, .65), _side + 'Shoulder', .035),
        _side + 'ForeArm': ((_s * .225, .033, .65), (_s * .36, .03, .638), _side + 'Arm', .03),
        _side + 'ForeArmTwist1': ((_s * .27, .032, .646), (_s * .315, .031, .642), _side + 'ForeArm', .03),
        _side + 'ForeArmTwist2': ((_s * .315, .031, .642), (_s * .36, .03, .638), _side + 'ForeArm', .03),
        _side + 'Hand': ((_s * .36, .03, .638), (_s * .43, .028, .632), _side + 'ForeArm', .025),
        _side + 'Fingers1': ((_s * .43, .028, .632), (_s * .457, .028, .632), _side + 'Hand', .01),
        _side + 'Fingers2': ((_s * .457, .028, .632), (_s * .488, .028, .632), _side + 'Fingers1', .01),
        _side + 'Thumb1': ((_s * .395, -.02, .622), (_s * .415, -.032, .613), _side + 'Hand', .008),
        _side + 'Thumb2': ((_s * .415, -.032, .613), (_s * .435, -.035, .608), _side + 'Thumb1', .008),
        _side + 'Pinky': ((_s * .43, .07, .632), (_s * .46, .07, .632), _side + 'Hand', .008),
        _side + 'UpLeg': ((_s * .09, .02, .29), (_s * .10, .02, .15), 'Hips', .05),
        _side + 'Leg': ((_s * .10, .02, .15), (_s * .11, .02, .055), _side + 'UpLeg', .04),
        _side + 'Foot': ((_s * .11, .02, .055), (_s * .115, -.04, .015), _side + 'Leg', .03),
        _side + 'Toe': ((_s * .115, -.04, .015), (_s * .115, -.09, .008), _side + 'Foot', .02),
    })
TEST7_BONES.update({
    # The back and the front of the tunic below the belt hang from the hips.
    'Cape1': ((0, .11, .42), (0, .14, .31), 'Hips', None),
    'Cape2': ((0, .14, .31), (0, .165, .20), 'Cape1', None),
    'Cape3': ((0, .165, .20), (0, .18, .12), 'Cape2', None),
    'Tabard1': ((0, -.13, .42), (0, -.14, .31), 'Hips', None),
    'Tabard2': ((0, -.14, .31), (0, -.15, .20), 'Tabard1', None),
})
TEST7_SKIN_SEGMENTS = {'LeftForeArm': ((.225, .033, .65), (.27, .032, .646)),
                       'RightForeArm': ((-.225, .033, .65), (-.27, .032, .646))}
TEST7_HANDS = {'wrist': .36, 'wrist_blend': .01, 'knuckle': .43, 'middle': .457, 'blend': .004,
               'thumb_y': -.05, 'thumb_slope': 0, 'thumb_u': (.392, .44), 'thumb_joint': .415, 'pinky_y': 1, 'pinky_u': .43,
               'centre': {'Left': .03, 'Right': .03}, 'top': .70, 'bottom': .575}

# cecily_001: a cleric in a long dress under a red cape, long blonde hair with two braids over the chest.
# Height 1.0 in metres, symmetric, facing -Y. Tall and slender: the neck narrows to |x| 0.08 at z 0.85
# inside a high collar, the cape covers the shoulders (|x| to 0.195 below z 0.80). The arms stand out
# level (z 0.775 at the shoulder, 0.765 at the hand) just in front of the centre line (y -0.01): a puffed
# sleeve to the elbow (0.235), a bracer 0.24-0.33, the wrist at 0.345, the palm to the knuckles at 0.40
# and the fingers in one block to 0.435; the thumb lies in front of the palm (y < -0.035, x 0.355-0.395).
# The dress hangs from the belt (z 0.62) to z 0.175, flaring to |x| 0.30, with a front panel; the cape
# hangs behind and beside it to z 0.20. Only the boots show below the hem: ankle 0.07, feet at |x| 0.06.
CECILY_BONES = dict(TEST_BONES)
CECILY_BONES.update({
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, 0, .50), (0, 0, .58), 'Root', .07),
    'Spine': ((0, 0, .58), (0, 0, .66), 'Hips', .07),
    'Chest': ((0, 0, .66), (0, 0, .73), 'Spine', .08),
    'UpperChest': ((0, 0, .73), (0, 0, .80), 'Chest', .08),
    'Neck': ((0, 0, .80), (0, 0, .845), 'UpperChest', .03),
    'Head': ((0, 0, .845), (0, 0, 1.0), 'Neck', .08),
})
for _side, _s in (('Left', 1), ('Right', -1)):
    CECILY_BONES.update({
        _side + 'Shoulder': ((_s * .03, -.005, .785), (_s * .11, -.008, .777), 'UpperChest', .03),
        _side + 'Arm': ((_s * .11, -.008, .777), (_s * .235, -.008, .773), _side + 'Shoulder', .035),
        _side + 'ForeArm': ((_s * .235, -.008, .773), (_s * .345, -.012, .768), _side + 'Arm', .03),
        _side + 'ForeArmTwist1': ((_s * .2717, -.0093, .7713), (_s * .3083, -.0107, .7697), _side + 'ForeArm', .03),
        _side + 'ForeArmTwist2': ((_s * .3083, -.0107, .7697), (_s * .345, -.012, .768), _side + 'ForeArm', .03),
        _side + 'Hand': ((_s * .345, -.012, .768), (_s * .40, -.015, .766), _side + 'ForeArm', .025),
        _side + 'Fingers1': ((_s * .40, -.015, .766), (_s * .418, -.015, .766), _side + 'Hand', .01),
        _side + 'Fingers2': ((_s * .418, -.015, .766), (_s * .436, -.015, .766), _side + 'Fingers1', .01),
        _side + 'Thumb1': ((_s * .355, -.032, .764), (_s * .375, -.042, .762), _side + 'Hand', .008),
        _side + 'Thumb2': ((_s * .375, -.042, .762), (_s * .395, -.045, .762), _side + 'Thumb1', .008),
        _side + 'Pinky': ((_s * .40, .02, .766), (_s * .43, .02, .766), _side + 'Hand', .008),
        _side + 'UpLeg': ((_s * .075, 0, .48), (_s * .07, 0, .27), 'Hips', .05),
        _side + 'Leg': ((_s * .07, 0, .27), (_s * .062, -.005, .075), _side + 'UpLeg', .04),
        _side + 'Foot': ((_s * .062, -.005, .075), (_s * .062, -.055, .02), _side + 'Leg', .03),
        _side + 'Toe': ((_s * .062, -.055, .02), (_s * .062, -.11, .01), _side + 'Foot', .02),
    })
CECILY_BONES.update({
    # The cape and the back of the dress hang from the hips; so does the front panel.
    'Cape1': ((0, .08, .58), (0, .10, .42), 'Hips', None),
    'Cape2': ((0, .10, .42), (0, .12, .29), 'Cape1', None),
    'Cape3': ((0, .12, .29), (0, .13, .17), 'Cape2', None),
    'Tabard1': ((0, -.10, .58), (0, -.115, .40), 'Hips', None),
    'Tabard2': ((0, -.115, .40), (0, -.125, .18), 'Tabard1', None),
})
CECILY_SKIN_SEGMENTS = {'LeftForeArm': ((.235, -.008, .773), (.2717, -.0093, .7713)),
                        'RightForeArm': ((-.235, -.008, .773), (-.2717, -.0093, .7713))}
# The four fingers are one block, so there is no little-finger region.
CECILY_HANDS = {'wrist': .345, 'wrist_blend': .01, 'knuckle': .40, 'middle': .418, 'blend': .004,
                'thumb_y': -.022, 'thumb_slope': 0, 'thumb_u': (.352, .398), 'thumb_joint': .375, 'pinky_y': 1, 'pinky_u': .40,
                'centre': {'Left': -.015, 'Right': -.015}, 'top': .80, 'bottom': .73}

# noa_001: a black-haired swordsman in a long dark coat with a high collar, a scarf across the chest and
# a plate on the left shoulder and upper arm, a clawed bracer on the left forearm, brown gloves, two belts
# (z 0.53-0.61) with a pouch on the right hip, trousers and boots below the coat's hem (z 0.27). Height
# 1.0 in metres, symmetric apart from the armour. The source (replaced 2026-12-04) stands in an A-pose
# (arms about 51 degrees down and a little forward), so `repose` first turns the arms about the shoulders
# to nearly level and out to the side; the bones below are measured on that T-pose: arms at z 0.755 and
# a little behind the midline (y 0.03), elbow 0.245 (below the shoulder plate), the glove's cuff and
# wrist 0.375, knuckles 0.442, fingertips 0.49 (four spread fingers from one line), the thumb in front of
# the palm and lower (x 0.39-0.45, z 0.72-0.745). The left hand reaches 0.006 farther than these and the
# right 0.006 less (`_HAND_SHIFT`, NOA_HANDS['shift']). The coat is a hollow tube (front wall y -0.11 to
# -0.05, back wall 0.05 to 0.12) split at the front and the sides; the legs show only below it: knee 0.27,
# ankle 0.075, feet at |x| 0.085.
NOA_BONES = dict(TEST_BONES)
NOA_BONES.update({
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, -.01, .47), (0, -.01, .56), 'Root', .07),
    'Spine': ((0, -.01, .56), (0, -.01, .64), 'Hips', .07),
    'Chest': ((0, -.01, .64), (0, -.005, .71), 'Spine', .08),
    'UpperChest': ((0, -.005, .71), (0, 0, .79), 'Chest', .08),
    'Neck': ((0, 0, .79), (0, 0, .83), 'UpperChest', .03),
    'Head': ((0, 0, .83), (0, 0, 1.0), 'Neck', .08),
})
# The left hand sits 0.006 farther out and a little farther back than the right: (out, back) per side.
_HAND_SHIFT = {'Left': (.006, .0075), 'Right': (-.006, -.0075)}
for _side, _s in (('Left', 1), ('Right', -1)):
    _dx, _dy = _HAND_SHIFT[_side]

    def _h(x, y, z, _s=_s, _dx=_dx, _dy=_dy):
        return (_s * (x + _dx), y + _dy, z)

    NOA_BONES.update({
        _side + 'Shoulder': ((_s * .03, .01, .765), (_s * .11, .03, .755), 'UpperChest', .03),
        _side + 'Arm': ((_s * .11, .03, .755), (_s * .245, .03, .753), _side + 'Shoulder', .035),
        _side + 'ForeArm': ((_s * .245, .03, .753), _h(.375, .0225, .757), _side + 'Arm', .03),
        _side + 'ForeArmTwist1': ((_s * .29, .028, .754), (_s * .332, .026, .755), _side + 'ForeArm', .03),
        _side + 'ForeArmTwist2': ((_s * .332, .026, .755), _h(.375, .0225, .757), _side + 'ForeArm', .03),
        _side + 'Hand': (_h(.375, .0225, .757), _h(.442, .022, .765), _side + 'ForeArm', .025),
        _side + 'Fingers1': (_h(.442, .022, .765), _h(.466, .022, .765), _side + 'Hand', .01),
        _side + 'Fingers2': (_h(.466, .022, .765), _h(.49, .022, .765), _side + 'Fingers1', .01),
        _side + 'Thumb1': (_h(.395, -.005, .74), _h(.42, -.025, .732), _side + 'Hand', .008),
        _side + 'Thumb2': (_h(.42, -.025, .732), _h(.45, -.04, .728), _side + 'Thumb1', .008),
        _side + 'Pinky': (_h(.44, .045, .765), _h(.466, .048, .765), _side + 'Hand', .008),
        _side + 'UpLeg': ((_s * .08, 0, .46), (_s * .08, .02, .27), 'Hips', .05),
        _side + 'Leg': ((_s * .08, .02, .27), (_s * .085, .02, .075), _side + 'UpLeg', .04),
        _side + 'Foot': ((_s * .085, .02, .075), (_s * .09, -.035, .02), _side + 'Leg', .03),
        _side + 'Toe': ((_s * .09, -.035, .02), (_s * .09, -.095, .01), _side + 'Foot', .02),
    })
NOA_BONES.update({
    # The back and sides of the coat hang from the hips, and so do its two front flaps.
    'Cape1': ((0, .09, .50), (0, .10, .42), 'Hips', None),
    'Cape2': ((0, .10, .42), (0, .11, .32), 'Cape1', None),
    'Cape3': ((0, .11, .32), (0, .12, .22), 'Cape2', None),
    'Tabard1': ((0, -.11, .50), (0, -.115, .37), 'Hips', None),
    'Tabard2': ((0, -.115, .37), (0, -.12, .23), 'Tabard1', None),
})
NOA_SKIN_SEGMENTS = {'LeftForeArm': ((.245, .03, .753), (.29, .028, .754)),
                     'RightForeArm': ((-.245, .03, .753), (-.29, .028, .754))}
# The four fingers spread from one knuckle line, so there is no little-finger region. `shift` moves
# each side's hand along the arm (the left hand reaches farther than the right).
NOA_HANDS = {'wrist': .375, 'wrist_blend': .01, 'knuckle': .442, 'middle': .466, 'blend': .004,
             'thumb_y': -.03, 'thumb_slope': .3, 'thumb_u': (.39, .455), 'thumb_joint': .42, 'pinky_y': 1, 'pinky_u': .442,
             'shift': {'Left': .006, 'Right': -.006},
             'centre': {'Left': .03, 'Right': .015}, 'top': .80, 'bottom': .70}

# The fists baked into the bind pose, so a held weapon sits in a closed hand (SwordCombat runs its grip
# through the centre of the fist mesh) and empty hands hang as fists. Radians in armature axes: fingers
# and the little finger curl down toward the palm (the T-pose palms face down), the thumb curls down and
# swings in across the fingers.
FIST = {'Fingers1': 1.45, 'Fingers2': 1.35, 'Pinky': .9, 'Thumb1': (1.0, 1.0), 'Thumb2': .8}

CHARACTERS = {
    'test': {
        'bones': TEST_BONES, 'hands': TEST_HANDS, 'skin_segments': TEST_SKIN_SEGMENTS,
        # Above head_full everything is Head; from head_blend it blends in within head_reach of the
        # centre line (the hood).
        'head_blend': .76, 'head_full': .81, 'head_reach': .14,
        # Between `floor` and `top`: the cape is everything behind `back_y`, plus what lies beyond
        # `side_x` and further than `leg_radius` from its side's leg; the tabard is what hangs in
        # front of `front_y` within `tabard_x` of the centre line, away from the legs.
        'cloth': {'top': .64, 'blend': .08, 'floor': .065, 'leg_radius': .085, 'back_y': .04, 'front_y': -.085,
                  'tabard_x': .075, 'side_x': .18, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test2': {
        'bones': TEST2_BONES, 'hands': TEST2_HANDS, 'skin_segments': TEST2_SKIN_SEGMENTS,
        # The chin is at z 0.825 inside the hood (|x| up to 0.126 at z 0.76-0.85); the pauldron badges
        # reach z 0.79, so the head takes everything only above them and the hood's sides stay below.
        'head_blend': .80, 'head_full': .855, 'head_reach': .07,
        # The cape (behind back_y, clear of the body's back at y 0.015, and its sides beyond side_x away
        # from the legs, outside the tassets) eases onto its chain below the belt; the front panel is in
        # front of front_y within tabard_x.
        'cloth': {'top': .58, 'blend': .08, 'floor': .065, 'leg_radius': .085, 'back_y': .04, 'front_y': -.10,
                  'tabard_x': .055, 'side_x': .16, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test3': {
        'bones': TEST3_BONES, 'hands': TEST3_HANDS, 'skin_segments': TEST3_SKIN_SEGMENTS,
        # Exported in centimetres.
        'source_scale': .01,
        # The chin is at z 0.83 inside the high collar (|x| < 0.07); the pauldron spikes reach z 0.862 at
        # |x| > 0.07, so the head takes everything only above them.
        'head_blend': .82, 'head_full': .87, 'head_reach': .065,
        # The back panel (behind back_y) and the side panels (beyond side_x, away from the legs) ease onto
        # the cape chain below the belt pouches; the front panel is in front of front_y within tabard_x.
        'cloth': {'top': .52, 'blend': .08, 'floor': .065, 'leg_radius': .07, 'back_y': .06, 'front_y': -.09,
                  'tabard_x': .06, 'side_x': .13, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test4': {
        'bones': TEST4_BONES, 'hands': TEST4_HANDS, 'skin_segments': TEST4_SKIN_SEGMENTS,
        # Hair locks reach down to z 0.775 beside the neck, inside |x| 0.095; the shoulders stay below.
        'head_blend': .775, 'head_full': .80, 'head_reach': .095,
        # No cape (back_y and side_x out of reach, so the flared trousers stay on the legs); the front
        # panel is the loose cloth in front of front_y within tabard_x.
        'cloth': {'top': .56, 'blend': .06, 'floor': .10, 'leg_radius': .085, 'back_y': 1, 'front_y': -.07,
                  'tabard_x': .06, 'side_x': 1, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test5': {
        'bones': TEST5_BONES, 'hands': TEST5_HANDS, 'skin_segments': TEST5_SKIN_SEGMENTS,
        # The helm rises out of the hood at z 0.83; the hood around it blends within head_reach and the
        # rest of it (|x| up to 0.12) stays on the shoulders.
        'head_blend': .80, 'head_full': .85, 'head_reach': .065,
        # The cape (behind back_y, and the side strips beyond side_x away from the legs) eases onto its
        # chain below the belt; the front panel is in front of front_y within tabard_x.
        'cloth': {'top': .58, 'blend': .08, 'floor': .065, 'leg_radius': .085, 'back_y': .045, 'front_y': -.085,
                  'tabard_x': .065, 'side_x': .15, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test6': {
        'bones': TEST6_BONES, 'hands': TEST6_HANDS, 'skin_segments': TEST6_SKIN_SEGMENTS,
        # The spiky hair starts above the narrow neck (|x| 0.03 at z 0.78); the shoulders stay below 0.75.
        'head_blend': .76, 'head_full': .79, 'head_reach': .08,
        # No cloth chains: back_y and side_x out of reach, no tabard. The trousers stay on the legs.
        'cloth': {'top': .40, 'blend': .06, 'floor': .09, 'leg_radius': .085, 'back_y': 1, 'front_y': -1,
                  'tabard_x': 0, 'side_x': 1, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': []},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'test7': {
        'bones': TEST7_BONES, 'hands': TEST7_HANDS, 'skin_segments': TEST7_SKIN_SEGMENTS,
        # Exported in centimetres.
        'source_scale': .01,
        # The helmet's rim is at z 0.77 and its horns (|x| to 0.18) start above 0.80; the shoulder plates
        # stay below 0.745.
        'head_blend': .745, 'head_full': .775, 'head_reach': .11,
        # The tunic's back (behind back_y, clear of the boot heels at y 0.11) and its front (in front of
        # front_y within tabard_x) ease onto their chains below the belt; its sides stay on the legs.
        'cloth': {'top': .42, 'blend': .06, 'floor': .17, 'leg_radius': .07, 'back_y': .12, 'front_y': -.10,
                  'tabard_x': .08, 'side_x': 1, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        # The beard hangs in front of the chest (|x| < 0.10, y < -0.07, above the belt) with its tip over
        # the buckle (|x| < 0.045, y < -0.125): the moustache follows the head, the rest the chest.
        # The shoulder plates (|x| 0.10-0.215, z 0.66-0.746) sit on the shoulder above the arm instead of
        # turning down with it, which pulled them in and made the shoulders look narrow.
        'pauldron': {'x': (.08, .20, .225), 'z': (.655, .685, .76)},
        'beard': {'boxes': [(.10, -.07, (.48, .80)), (.045, -.125, (.34, .48))],
                  'upper': 'Head', 'lower': 'Chest', 'blend': (.64, .72)},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'cecily_001': {
        'bones': CECILY_BONES, 'hands': CECILY_HANDS, 'skin_segments': CECILY_SKIN_SEGMENTS,
        # The hair and braids fall beside the neck inside |x| 0.10; the cape's shoulders stay below 0.81.
        'head_blend': .815, 'head_full': .85, 'head_reach': .10,
        # Below the belt the cape and the back of the dress (behind back_y, and the flare beyond side_x
        # away from the legs) ease onto the cape chain; the front panel is in front of front_y within
        # tabard_x. The boots below the hem (floor) stay on the legs.
        'cloth': {'top': .58, 'blend': .08, 'floor': .165, 'leg_radius': .08, 'back_y': .03, 'front_y': -.06,
                  'tabard_x': .07, 'side_x': .16, 'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
    'noa_001': {
        'bones': NOA_BONES, 'hands': NOA_HANDS, 'skin_segments': NOA_SKIN_SEGMENTS,
        # A-pose source (replaced 2026-12-04): the arm's axis (about 51 degrees down, leaning a little
        # forward) turns about the shoulder onto `target`, nearly level and out to the side, like the
        # other T-poses.
        'repose': {'pivot': (.11, .05, .76), 'direction': (.6, -.1, -.74), 'target': (1, 0, -.035),
                   'length': .40, 'arm_radius': .045, 'body': ((0, 0, .45), (0, 0, .80), .11), 'far': (.09, .12)},
        # The chin is at z 0.82 in the high collar; the shoulder plate and the hair beside the ears reach
        # z 0.83 out to |x| 0.09, so the head takes everything only above them.
        'head_blend': .83, 'head_full': .865, 'head_reach': .07,
        # Below the belts the coat's back (behind back_y) and sides (beyond side_x, away from the legs)
        # ease onto the cape chain and its front flaps onto the tabard; the trousers and boots below the
        # hem (floor) stay on the legs, behind back_y too (back_floor).
        'cloth': {'top': .50, 'blend': .08, 'floor': .26, 'leg_radius': .06, 'back_y': .03, 'front_y': -.04,
                  'tabard_x': .12, 'side_x': .12, 'back_floor': True,
                  'cape': ['Cape1', 'Cape2', 'Cape3'], 'tabard': ['Tabard1', 'Tabard2']},
        'clean': {'min_extent': .004},
        'preview': {'scale': 1.25, 'target': (0, 0, .5)},
    },
}


# --- Mesh and skin ----------------------------------------------------------------------------

def import_source(character_id):
    source = ROOT / f'assets/characters/tripo/characters/{character_id}/model.glb'
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    assert len(meshes) == 1, f'expected one mesh, got {[o.name for o in meshes]}'
    mesh = meshes[0]
    mesh.data.transform(mesh.matrix_world)
    mesh.matrix_world = Matrix.Identity(4)
    if 'source_scale' in CHARACTERS[character_id]:
        mesh.data.transform(Matrix.Scale(CHARACTERS[character_id]['source_scale'], 4))
    mesh.name = mesh.data.name = character_id
    if 'clean' in CHARACTERS[character_id]:
        clean_mesh(mesh, CHARACTERS[character_id]['clean'])
    if 'repose' in CHARACTERS[character_id]:
        repose_arms(mesh, CHARACTERS[character_id]['repose'])
    return mesh


def smoothstep(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def repose_arms(mesh, repose):
    """Raises the arms of an A-pose source into the T-pose the bones, hand regions and clips expect.

    Each arm turns about the front-back axis through its shoulder `pivot` by up to `angle`. How much a
    vertex follows comes from its distance to the arm (the segment from the pivot along `direction`, of
    `length` and `arm_radius`) against its distance to the torso (`body`: a vertical segment and its
    radius), as a two-bone skin would; whatever lies beyond `far` (start, end) of the arm's line stays
    on the torso. The weights are smoothed like the skin's, and each vertex turns by its share of the
    angle (a bend, not a blend of two positions), so the shoulder stretches without collapsing."""
    co = np.array([v.co[:] for v in mesh.data.vertices])
    body_a, body_b, body_radius = repose['body']
    weight = np.zeros(len(co))
    for sign in (1, -1):
        mirror = np.array((sign, 1, 1))
        pivot = np.array(repose['pivot']) * mirror
        direction = np.array(repose['direction']) * mirror
        direction = direction / np.linalg.norm(direction)
        rel = co - pivot
        u = rel @ direction
        line = np.linalg.norm(rel - np.outer(u, direction), axis=1)
        d_arm = np.maximum(be.segment_distance(co, pivot, pivot + direction * repose['length']) - repose['arm_radius'], .005)
        d_body = np.maximum(be.segment_distance(co, np.array(body_a), np.array(body_b)) - body_radius, .005)
        w = d_body ** 4 / (d_body ** 4 + d_arm ** 4)
        w *= 1 - smoothstep(line, *repose['far'])
        weight = np.where(co[:, 0] * sign > 0, w, weight)
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, .02)] for p in co]
    for _ in range(3):
        weight = np.array([weight[n].mean() for n in near])
    # The left arm (+X) turns by `angle` about `axis`; the default, -Y, lifts it straight up toward
    # level. With `target`, the arm's `direction` turns onto that direction instead (axis and angle
    # follow), which also swings an arm that leans forward back to the side. The right arm mirrors it
    # (an axis mirrors across X as (x, -y, -z)).
    direction = np.array(repose['direction'], float)
    direction /= np.linalg.norm(direction)
    if 'target' in repose:
        target = np.array(repose['target'], float)
        target /= np.linalg.norm(target)
        axis = np.cross(direction, target)
        full = math.atan2(np.linalg.norm(axis), direction @ target)
    else:
        axis = np.array(repose.get('axis', (0, -1, 0)), float)
        full = repose['angle']
    axis /= np.linalg.norm(axis)
    side = np.where(co[:, 0] >= 0, 1.0, -1.0)
    k = np.where(side[:, None] > 0, axis[None, :], (axis * (1, -1, -1))[None, :])
    angle = full * weight
    c, s = np.cos(angle), np.sin(angle)

    def turn(vectors):
        # Rodrigues, a vertex's own axis and angle per row.
        dot = (k * vectors).sum(1, keepdims=True)
        return vectors * c[:, None] + np.cross(k, vectors) * s[:, None] + k * dot * (1 - c[:, None])

    pivot = np.array(repose['pivot'])[None, :] * np.stack([side, np.ones(len(co)), np.ones(len(co))], 1)
    out = pivot + turn(co - pivot)
    data = mesh.data
    # The imported custom normals are absolute, so they turn with their vertices.
    custom = data.has_custom_normals
    if custom:
        loops = np.empty(len(data.loops), int)
        data.loops.foreach_get('vertex_index', loops)
        normals = np.array([n.vector[:] for n in data.corner_normals])
        dot = (k[loops] * normals).sum(1, keepdims=True)
        normals = (normals * c[loops, None] + np.cross(k[loops], normals) * s[loops, None]
                   + k[loops] * dot * (1 - c[loops, None]))
    data.vertices.foreach_set('co', out.ravel())
    data.update()
    if custom:
        data.normals_split_custom_set([tuple(n) for n in normals])
    print(f'Reposed: arms turned by {math.degrees(full):.1f} degrees about {np.round(axis, 3)}, '
          f'{int((weight > .5).sum())} of {len(co)} vertices on the arms')


def clean_mesh(mesh, clean):
    """Tidies the Tripo mesh before skinning (the source file is untouched).

    Tripo splits every UV seam into coincident vertices, so the mesh arrives as over a thousand loose
    islands; welding them (UVs and normals live on the face corners and survive) leaves a few dozen real
    parts, and the seams can no longer open when the skin bends. Then it drops the crumpled shards
    smaller than `min_extent` across (a few millimetres of folded triangles at the elbows and the face)."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    before = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
    welded = len(bm.verts)
    seen, shards = set(), []
    for start in bm.verts:
        if start in seen:
            continue
        seen.add(start)
        stack, part = [start], []
        while stack:
            v = stack.pop()
            part.append(v)
            for e in v.link_edges:
                other = e.other_vert(v)
                if other not in seen:
                    seen.add(other)
                    stack.append(other)
        co = np.array([v.co[:] for v in part])
        if (co.max(0) - co.min(0)).max() < clean['min_extent']:
            shards.append(part)
    bmesh.ops.delete(bm, geom=[v for part in shards for v in part], context='VERTS')
    bm.to_mesh(mesh.data)
    bm.free()
    print(f'Cleaned: welded {before} -> {welded} vertices, removed {len(shards)} shards '
          f'({sum(len(p) for p in shards)} vertices), {len(mesh.data.vertices)} left')


def chain_weights(z, bones, names, chain):
    """Weights along a hanging chain by height: each bone holds its own span, eased across joints."""
    rows = np.zeros((len(z), len(names)))
    joints = [bones[b][0][2] for b in chain[1:]]
    index = np.zeros(len(z))
    for joint in joints:
        index += np.clip((joint + .04 - z) / .08, 0, 1)
    for k, bone in enumerate(chain):
        rows[:, names.index(bone)] = np.clip(1 - np.abs(index - k), 0, 1)
    return rows


def ramp(value, edge, width):
    return np.clip((value - edge) / width + .5, 0, 1)


def hand_weights(co, names, w, h):
    """Overwrites the hand regions of w in place (see TEST_HANDS); returns which vertices it set."""
    touched = np.zeros(len(co), bool)
    for side, sign in (('Left', 1), ('Right', -1)):
        u = co[:, 0] * sign - h.get('shift', {}).get(side, 0)
        across = co[:, 1] - h['centre'][side]
        region = (u > h['wrist'] - h['wrist_blend']) & (co[:, 2] > h['bottom']) & (co[:, 2] < h['top']) & (np.abs(across) < .08)
        if not region.any():
            continue
        rows = np.zeros((len(co), len(names)))
        col = {part: names.index(side + part) for part in ('Hand', 'Fingers1', 'Fingers2', 'Thumb1', 'Thumb2', 'Pinky')}
        finger = ramp(u, h['knuckle'], 2 * h['blend'])
        tip = ramp(u, h['middle'], 2 * h['blend'])
        rows[:, col['Hand']] = 1 - finger
        rows[:, col['Fingers1']] = finger * (1 - tip)
        rows[:, col['Fingers2']] = finger * tip
        thumb = (across < h['thumb_y'] - h['thumb_slope'] * (u - h['thumb_u'][0])) & (u > h['thumb_u'][0]) & (u < h['thumb_u'][1])
        joint = ramp(u, h['thumb_joint'], 2 * h['blend'])
        root = ramp(u, h['thumb_u'][0] + .006, .012)
        rows[thumb] = 0
        rows[thumb, col['Hand']] = 1 - root[thumb]
        rows[thumb, col['Thumb1']] = root[thumb] * (1 - joint[thumb])
        rows[thumb, col['Thumb2']] = root[thumb] * joint[thumb]
        pinky = (across > h['pinky_y']) & (u > h['pinky_u']) & (u < h['knuckle'])
        rows[pinky] = 0
        rows[pinky, col['Pinky']] = 1
        # The wrist eases from the forearm's weights onto the hand.
        ease = ramp(u, h['wrist'], h['wrist_blend'])[:, None]
        w[region] = w[region] * (1 - ease[region]) + rows[region] * ease[region]
        touched |= region
        print(side, 'hand: thumb', int((thumb & region).sum()), 'little finger', int((pinky & region).sum()),
              'fingers', int(((finger > .5) & region & ~thumb & ~pinky).sum()), 'of', int(region.sum()))
    return touched


def bake_fists(rig, mesh, fist=None, turns=None):
    """Curls the fingers (FIST) and makes that the bind pose: the mesh keeps the fists, the bones' rest follows.
    `fist` replaces FIST; `turns` (bone name -> Quaternion in armature axes) overrides single bones."""
    pose = {}
    for side, sign in (('Left', 1), ('Right', -1)):
        for part, value in (FIST if fist is None else fist).items():
            curl, swing = value if isinstance(value, tuple) else (value, 0.0)
            # +X is the left arm's outward direction: its fingertips curl down by turning about +Y.
            pose[side + part] = rot(Z, sign * swing) @ rot(Y, sign * curl)
    pose.update(turns or {})
    apply_pose(rig, pose)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active = mesh
    mesh.select_set(True)
    bpy.ops.object.modifier_apply(modifier='Armature')
    bpy.context.view_layer.objects.active = rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='POSE')
    bpy.ops.pose.select_all(action='SELECT')
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    modifier = mesh.modifiers.new('Armature', 'ARMATURE')
    modifier.object = rig
    print('Fists baked into the bind pose')


def skin(mesh, rig, spec):
    bones = spec['bones']
    names = [n for n, b in bones.items() if b[2] is not None]
    body = [n for n in names if bones[n][3] is not None]
    co = np.array([v.co[:] for v in mesh.data.vertices])
    d = np.full((len(co), len(names)), np.inf)
    for name in body:
        head, tail, _, radius = bones[name]
        head, tail = spec['skin_segments'].get(name, (head, tail))
        dist = be.segment_distance(co, np.array(head), np.array(tail))
        # Limb bones only reach across the centre line reluctantly.
        side = 1 if name.startswith('Left') else -1 if name.startswith('Right') else 0
        if side:
            dist += np.maximum(0, -side * co[:, 0] + .02) * 4
        d[:, names.index(name)] = np.maximum(dist - radius, .005)
    w = d ** -4
    w[w < np.sort(w, axis=1)[:, -4:-3]] = 0
    w /= w.sum(1, keepdims=True)

    head = np.zeros(len(names))
    head[names.index('Head')] = 1
    z, reach = co[:, 2], np.abs(co[:, 0]) < spec['head_reach']
    t = np.clip((z - spec['head_blend']) / (spec['head_full'] - spec['head_blend']), 0, 1)
    t = np.where(z >= spec['head_full'], 1, np.where(reach, t * t * (3 - 2 * t), 0))
    w = w * (1 - t[:, None]) + head * t[:, None]

    cloth = spec['cloth']
    leg_distance = np.full(len(co), np.inf)
    for side, sign in (('Left', 1), ('Right', -1)):
        mine = co[:, 0] * sign >= 0
        for part in ('UpLeg', 'Leg', 'Foot'):
            a, b = bones[side + part][0], bones[side + part][1]
            # Horizontal distance: the armour plates sit on the leg at any height.
            flat = np.linalg.norm(co[:, :2] - np.array(a[:2]), axis=1) if part != 'Foot' else be.segment_distance(co, np.array(a), np.array(b))
            leg_distance = np.where(mine, np.minimum(leg_distance, flat), leg_distance)
    loose = (leg_distance > cloth['leg_radius']) & (z > cloth['floor']) & (z < cloth['top'])
    # Only the hanging tabard is loose in front; the cuirass and tassets around it stay on the body.
    front = np.zeros(len(co), bool)
    if cloth['tabard']:
        front = loose & (co[:, 1] < cloth['front_y']) & (np.abs(co[:, 0]) < cloth['tabard_x']) & (z < bones[cloth['tabard'][0]][0][2] + .02)
    # The cape hangs behind the body and wraps around its sides.
    back = (z < cloth['top']) & ((co[:, 1] > cloth['back_y']) | (loose & (np.abs(co[:, 0]) > cloth['side_x']) & (co[:, 1] > cloth['front_y'])))
    if cloth.get('back_floor'):
        # A coat with legs showing below its hem: the trousers and heels behind back_y stay on the legs.
        back &= z > cloth['floor']
    # The cloth eases onto its chain below `top`, so it stays attached to the torso above.
    ease = np.clip((cloth['top'] - z) / cloth['blend'], 0, 1)
    ease = (ease * ease * (3 - 2 * ease))[:, None]
    cape = chain_weights(z, bones, names, cloth['cape'])
    w[back] = w[back] * (1 - ease[back]) + cape[back] * ease[back]
    if cloth['tabard']:
        w[front] = chain_weights(z, bones, names, cloth['tabard'])[front]
    print('Cloth: cape', int(back.sum()), 'tabard', int(front.sum()), 'of', len(co))

    if 'pauldron' in spec:
        # Shoulder plates ride the shoulder bone: above the arm (z from low to full) and out to the
        # plate's rim (|x| full weight to `edge`, fading to `out`), below the helmet (`top`).
        inner, edge, out = spec['pauldron']['x']
        low, full, top = spec['pauldron']['z']
        ax = np.abs(co[:, 0])
        tz = np.clip((z - low) / (full - low), 0, 1)
        tx = 1 - np.clip((ax - edge) / (out - edge), 0, 1)
        s = tz * tz * (3 - 2 * tz) * tx * tx * (3 - 2 * tx) * ((ax > inner) & (z < top))
        for side, sign in (('Left', 1), ('Right', -1)):
            mine = (co[:, 0] * sign > 0)[:, None]
            row = np.zeros(len(names))
            row[names.index(side + 'Shoulder')] = 1
            w = np.where(mine, w * (1 - s[:, None]) + row * s[:, None], w)
        print('Pauldron', int((s > .5).sum()), 'of', len(co))

    if 'beard' in spec:
        # A long beard rides the chest, blending onto the head toward the moustache, instead of taking
        # weights from the hips and thighs it hangs near.
        beard = spec['beard']
        inside = np.zeros(len(co), bool)
        for reach, front_y, (low, high) in beard['boxes']:
            inside |= (np.abs(co[:, 0]) < reach) & (co[:, 1] < front_y) & (z >= low) & (z < high)
        t = np.clip((z - beard['blend'][0]) / (beard['blend'][1] - beard['blend'][0]), 0, 1)
        t = t * t * (3 - 2 * t)
        rows = np.zeros((len(co), len(names)))
        rows[:, names.index(beard['upper'])] = t
        rows[:, names.index(beard['lower'])] = 1 - t
        w[inside] = rows[inside]
        print('Beard', int(inside.sum()), 'of', len(co))

    hand = hand_weights(co, names, w, spec['hands'])

    # Tripo meshes are many loose islands; smoothing across a small radius keeps neighbours together.
    # The hands smooth only across a few millimetres so the fingers stay apart.
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, .004 if hand[i] else .02)] for i, p in enumerate(co)]
    for _ in range(3):
        w = np.array([w[n].mean(0) for n in near])
    w[w < .01] = 0
    w[w < np.sort(w, axis=1)[:, -4:-3]] = 0
    w /= w.sum(1, keepdims=True)
    for k, name in enumerate(names):
        group = mesh.vertex_groups.new(name=name)
        for i in np.nonzero(w[:, k])[0]:
            group.add([int(i)], float(w[i, k]), 'REPLACE')
    mesh.parent = rig
    modifier = mesh.modifiers.new('Armature', 'ARMATURE')
    modifier.object = rig
    feet = w[:, [names.index(n) for n in names if n.endswith(('Foot', 'Leg', 'Toe'))]].sum(1) > .6
    print('Skinned', len(co), 'vertices to', len(names), 'bones')
    return np.nonzero(feet)[0]


# --- Clips ------------------------------------------------------------------------------------

def rot(axis, angle):
    return Quaternion(axis, angle)


def arms(pose, swing_left, swing_right, down, elbow_left, elbow_right, forward=0.0):
    """Arms lowered from the T-pose by `down`, swung about the shoulders (+ is back), elbows bent."""
    pose['LeftArm'] = rot(X, swing_left) @ rot(Z, -forward) @ rot(Y, down)
    pose['RightArm'] = rot(X, swing_right) @ rot(Z, forward) @ rot(Y, -down)
    # The elbow hinges about the rest pose's vertical, which the lowered arm carries to face forward.
    pose['LeftForeArm'] = rot(Z, -elbow_left)
    pose['RightForeArm'] = rot(Z, elbow_right)
    pose['LeftHand'] = rot(Z, -.12)
    pose['RightHand'] = rot(Z, .12)


def idle(frame, frames):
    phase = 2 * math.pi * frame / frames
    w, c = math.sin(phase), math.cos(phase)
    pose = {'loc': (0, 0, -.004 * (1 - c)), 'Spine': (.012 * w, 0, 0), 'Chest': (.02 * w, 0, 0),
            'Neck': (-.01 * w, 0, 0), 'Head': (-.02 * w, 0, .03 * math.sin(phase + 1)),
            'LeftUpLeg': (-.012 * (1 - c), 0, 0), 'LeftLeg': (.03 * (1 - c), 0, 0), 'LeftFoot': (-.018 * (1 - c), 0, 0),
            'RightUpLeg': (-.012 * (1 - c), 0, 0), 'RightLeg': (.03 * (1 - c), 0, 0), 'RightFoot': (-.018 * (1 - c), 0, 0),
            'Cape1': (.02 + .015 * w, 0, .01 * math.sin(phase + .6)), 'Cape2': (.02 * math.sin(phase - .8), 0, 0),
            'Cape3': (.03 * math.sin(phase - 1.6), 0, 0), 'Tabard1': (.01 * w, 0, 0), 'Tabard2': (.02 * math.sin(phase - .8), 0, 0)}
    arms(pose, .02 * w, .02 * w, 1.16 + .01 * w, .22, .22, .06)
    return pose


# amplitude/bias: thigh swing and its forward offset. knee: stance bend, extra bend in the swing.
# lean: torso pitch. yaw: pelvis turn with the leading leg. arm: swing. down/elbow: arm carriage.
# cape: how far the cape streams back, and its flutter. hop: flight height (run only).
WALK = {'amplitude': .42, 'bias': .03, 'knee': (.08, .85), 'knee_lag': .35, 'toe': (.22, .32), 'lean': .03, 'yaw': .07,
        'roll': .03, 'arm': .38, 'arm_bias': .05, 'down': 1.2, 'elbow': (.3, .25), 'cape': (.1, .05), 'tabard': (.1, .06),
        'hop': 0.0, 'head': -.02}
RUN = {'amplitude': .6, 'bias': .16, 'knee': (.18, 1.4), 'knee_lag': .45, 'toe': (.1, .5), 'lean': .17, 'yaw': .1,
       'roll': .03, 'arm': .55, 'arm_bias': 0.0, 'down': 1.3, 'elbow': (1.2, .2), 'cape': (.2, .06), 'tabard': (.25, .08),
       'hop': .035, 'head': -.12}


def gait(style):
    """A stride starting at the left heel strike, like the humanoid_v1 gait clips."""
    def pose_at(frame, frames):
        phase = 2 * math.pi * frame / frames
        c, s = math.cos(phase), math.sin(phase)
        lean, yaw = style['lean'], style['yaw'] * c
        # Each side's leg leads at its own heel strike: left at 0, right half a stride later.
        pose = {'Hips': (lean * .25, style['roll'] * s, -yaw), 'Spine': (lean * .4, 0, yaw * .9),
                'Chest': (lean * .35, 0, yaw * 1.1), 'Neck': (style['head'] * .4, 0, -yaw * .4),
                'Head': (style['head'] * .6, 0, -yaw * .6)}
        for side, lead in (('Left', c), ('Right', -c)):
            swing = math.sin(phase - style['knee_lag']) * (-1 if side == 'Left' else 1)
            thigh = -style['bias'] - style['amplitude'] * lead - lean * .25
            knee = style['knee'][0] + style['knee'][1] * max(0.0, swing) ** 1.5
            # The foot stays near level: toes up into the heel strike, heel up at the push-off.
            foot = -style['toe'][0] * max(0.0, lead) + style['toe'][1] * max(0.0, -lead) ** 2
            pose[side + 'UpLeg'] = (thigh, 0, 0)
            pose[side + 'Leg'] = (knee, 0, 0)
            pose[side + 'Foot'] = (foot - thigh - knee - lean * .25, 0, 0)
        # Each arm swings with the opposite leg, bending more on the forward swing.
        swing = style['arm'] * c
        elbow, extra = style['elbow']
        arms(pose, style['arm_bias'] + swing, style['arm_bias'] - swing, style['down'],
             elbow + extra * max(0.0, -c), elbow + extra * max(0.0, c), .08)
        back, flutter = style['cape']
        pose['Cape1'] = (back + flutter * math.sin(2 * phase), 0, yaw * .5)
        pose['Cape2'] = (back * .35 + flutter * 1.4 * math.sin(2 * phase - .9), 0, 0)
        pose['Cape3'] = (back * .25 + flutter * 1.8 * math.sin(2 * phase - 1.8), 0, 0)
        front, flap = style['tabard']
        pose['Tabard1'] = (-front - flap * math.cos(2 * phase) - lean * .25, 0, 0)
        pose['Tabard2'] = (front * .8 + flap * math.sin(2 * phase - .6), 0, 0)
        return pose
    return pose_at


def flight(style):
    """Extra hip height: the run leaves the ground between one push-off and the next strike."""
    return lambda frame, frames: style['hop'] * max(0.0, math.cos(4 * math.pi * frame / frames - 5.4))


# (name, frames, pose function, flight function). All loop.
CLIPS = [
    ('idle', 60, idle, None),
    ('walk', 27, gait(WALK), None),
    ('run', 19, gait(RUN), flight(RUN)),
]


def apply_pose(rig, pose, lift=0.0):
    for p in rig.pose.bones:
        basis = p.bone.matrix_local.to_quaternion()
        value = pose.get(p.name, (0, 0, 0))
        turn = value if isinstance(value, Quaternion) else be.euler_quaternion(value)
        p.rotation_quaternion = basis.inverted() @ turn @ basis
        p.location = (0, 0, 0)
    hips = rig.pose.bones['Hips']
    hips.location = hips.bone.matrix_local.to_quaternion().inverted() @ (Vector(pose.get('loc', (0, 0, 0))) + Vector((0, 0, lift)))


def lowest_foot(mesh, feet):
    evaluated = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
    data = evaluated.to_mesh()
    co = np.empty(len(data.vertices) * 3)
    data.vertices.foreach_get('co', co)
    evaluated.to_mesh_clear()
    return co[2::3][feet].min()


def create_animations(rig, mesh, feet, clips=None):
    """Keys every clip of `clips` (default CLIPS) as an action."""
    clips = CLIPS if clips is None else clips
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig.animation_data_create()
    for p in rig.pose.bones:
        be.enum(p, 'rotation_mode', 'QUATERNION')
    for name, frames, pose_at, hop in clips:
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        # The lower foot rests on the ground on every frame, so the hips rise and sink with the stride.
        lifts = []
        for frame in range(frames):
            apply_pose(rig, pose_at(frame, frames))
            bpy.context.view_layer.update()
            lifts.append(-lowest_foot(mesh, feet))
        lifts = np.array(lifts)
        lifts = (np.roll(lifts, 1) + 2 * lifts + np.roll(lifts, -1)) / 4
        for frame in range(frames + 1):
            lift = lifts[frame % frames] + (hop(frame, frames) if hop else 0)
            apply_pose(rig, pose_at(frame, frames), lift)
            for p in rig.pose.bones:
                p.keyframe_insert('rotation_quaternion', frame=frame + 1, group=p.name)
                p.keyframe_insert('location', frame=frame + 1, group=p.name)
    rig.animation_data.action = bpy.data.actions['idle']
    apply_pose(rig, {})
    scene.frame_set(1)
    print('Clips:', [(name, frames) for name, frames, _, _ in clips])


# --- Output -----------------------------------------------------------------------------------

def export(character_id, rig, mesh):
    out = ROOT / f'assets/characters/standalone/{character_id}/model.glb'
    out.parent.mkdir(parents=True, exist_ok=True)
    rig['looping_clips'] = [name for name, *_ in CLIPS]
    # Renaming a bone also renames its vertex group and the clips' channels.
    for old, new in EXPORT_NAMES.items():
        rig.data.bones[old].name = new
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(out), use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_frame_range=False, export_extras=True, export_yup=True)
    print('RIGGED_CHARACTER_EXPORT', out)


def preview(rig, mesh, character_id, directory):
    """One sheet per view (front-left, side, back-left): a row per clip, six frames each."""
    be.ENEMIES[character_id] = CHARACTERS[character_id]
    be.CLIPS[character_id] = [(name, frames, True, pose_at) for name, frames, pose_at, _ in CLIPS]
    # Absolute: Blender resolves a relative render path against the drive root.
    directory = Path(directory).resolve()
    for view, direction in (('front', (-.7, -1, .25)), ('side', (-1, 0, .05)), ('back', (-.6, 1, .25))):
        be.ENEMIES[character_id]['preview']['direction'] = direction
        be.preview(rig, mesh, character_id, directory)
        target = directory / f'{character_id}_{view}.png'
        target.unlink(missing_ok=True)
        (directory / 'clips.png').rename(target)
        scene = bpy.context.scene
        bpy.data.objects.remove(scene.camera)
    (directory / '_frame.png').unlink(missing_ok=True)


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument('--id', required=True, choices=sorted(CHARACTERS))
    parser.add_argument('--preview')
    parser.add_argument('--no-export', action='store_true')
    args = parser.parse_args(argv)
    spec = CHARACTERS[args.id]
    mesh = import_source(args.id)
    rig = be.build_armature(spec['bones'], Vector((0, 0, 0)))
    feet = skin(mesh, rig, spec)
    bake_fists(rig, mesh)
    create_animations(rig, mesh, feet)
    if not args.no_export:
        export(args.id, rig, mesh)
    if args.preview:
        preview(rig, mesh, args.id, args.preview)


if __name__ == '__main__':
    main()
