"""Rig and animate a static Tripo enemy mesh into a Godot-ready GLB.

The source (assets/characters/tripo/enemy/<id>/model.glb) is read only. Stray pieces Tripo left
floating around the model are dropped, the held weapon and shield (if any) are cut out into their own
GLBs, a small skeleton fitted to the model's own pose is added, the body is skinned by distance to the
bones, and in-place clips are keyed: idle / walk / attack / guard / hit / death. Each enemy has its own
skeleton and clip set (CLIPS): the goblin is a biped, the wolf a quadruped without equipment. Clips whose hands
and feet are placed rather than turned come from enemy_boar.py and enemy_goblin_attacks.py (enemy_ik.py).

Equipment is swappable at runtime. Every weapon GLB is posed in one grip frame (origin in the fist,
+Y along the blade, +X across it) and every shield GLB in one shield frame (origin on the back face,
+Z out of the face, +Y up). The body GLB records where those frames sit in rest space as armature
extras ("weapon_socket" / "shield_socket": bone, origin, basis columns, all in glTF/Godot axes).
The cut-out weapon and shield, plus project weapons re-posed into the same frames (EQUIPMENT), go to
assets/characters/enemy/equipment/{weapon,shield}/<id>/model.glb.

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/build_enemy.py -- --id goblin
    (--id wolf for the wolf, --id boar for the boar, --id chimera for the chimera, --id zaifer for Zaifer, --id zaifer2 for his second form, --id orc_mage for the orc mage; add --preview <dir> to render a contact sheet of every clip)

Blender is metres and Z-up, the model faces -Y (glTF/Godot +Z). Bone rotations below are given in
armature axes: +X pitches an upward bone forward and swings a downward bone back, +Z turns toward
the character's left (+X).
"""
import argparse
import json
import math
import struct
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import enemy_bear_claude  # noqa: E402
import enemy_chimera  # noqa: E402
import enemy_golem  # noqa: E402
import enemy_orc_mage  # noqa: E402
import enemy_zaifer  # noqa: E402
import enemy_zaifer2  # noqa: E402
import enemy_zaifer2_2  # noqa: E402
from enemy_boar import BOAR_BONES, BOAR_CLIPS, BOAR_FAST, BOAR_PACE, BOAR_PITCH  # noqa: E402
from enemy_goblin_attacks import FINE_CLIPS, FINE_FPS, goblin_attacks  # noqa: E402

ROOT = Path(__file__).resolve().parents[3]
FPS = 30

# Bone: (head, tail, parent, distance radius). Root is the non-deforming ground pivot.
GOBLIN_BONES = {
    'Root': ((0, .05, 0), (0, .05, .15), None, None),
    'Hips': ((0, .06, .38), (0, .05, .46), 'Root', .06),
    'Spine': ((0, .05, .46), (0, .01, .54), 'Hips', .06),
    'Chest': ((0, .01, .54), (-.02, -.04, .61), 'Spine', .07),
    'Neck': ((-.02, -.04, .61), (-.03, -.08, .66), 'Chest', .03),
    'Head': ((-.03, -.08, .66), (-.04, -.12, .86), 'Neck', .08),
    'LeftShoulder': ((.03, 0, .58), (.13, 0, .60), 'Chest', .02),
    'LeftArm': ((.13, 0, .60), (.22, -.08, .52), 'LeftShoulder', .025),
    'LeftForeArm': ((.22, -.08, .52), (.28, -.16, .45), 'LeftArm', .02),
    'LeftHand': ((.28, -.16, .45), (.31, -.21, .42), 'LeftForeArm', .02),
    'RightShoulder': ((-.03, 0, .58), (-.13, .02, .56), 'Chest', .02),
    'RightArm': ((-.13, .02, .56), (-.22, .04, .46), 'RightShoulder', .025),
    'RightForeArm': ((-.22, .04, .46), (-.28, -.04, .39), 'RightArm', .02),
    'RightHand': ((-.28, -.04, .39), (-.31, -.10, .36), 'RightForeArm', .02),
    'LeftUpLeg': ((.08, .06, .37), (.15, -.06, .22), 'Hips', .035),
    'LeftLeg': ((.15, -.06, .22), (.28, .02, .08), 'LeftUpLeg', .03),
    'LeftFoot': ((.28, .02, .08), (.32, -.08, .02), 'LeftLeg', .02),
    'RightUpLeg': ((-.08, .08, .37), (-.22, .03, .26), 'Hips', .035),
    'RightLeg': ((-.22, .03, .26), (-.21, .17, .09), 'RightUpLeg', .03),
    'RightFoot': ((-.21, .17, .09), (-.33, .08, .01), 'RightLeg', .02),
}

# Quadruped: the spine runs forward from the pelvis to the head, front legs hang from the chest
# (Shoulder = shoulder blade, Arm / ForeArm / Hand = upper arm, forearm, paw) and hind legs from the
# hips (UpLeg / Leg / Foot = thigh, shin, hock to toe).
WOLF_BONES = {
    'Root': ((-.01, 0, 0), (-.01, 0, .15), None, None),
    'Hips': ((.05, .2, .30), (0, .04, .33), 'Root', .09),
    'Spine': ((0, .04, .33), (-.07, -.12, .35), 'Hips', .1),
    'Chest': ((-.07, -.12, .35), (-.09, -.24, .36), 'Spine', .1),
    'Neck': ((-.09, -.24, .36), (-.1, -.33, .35), 'Chest', .07),
    'Head': ((-.1, -.33, .35), (-.1, -.49, .26), 'Neck', .05),
    'Jaw': ((-.1, -.35, .25), (-.1, -.46, .21), 'Head', .01),
    'Tail': ((.07, .24, .33), (.13, .32, .33), 'Hips', .04),
    'Tail1': ((.13, .32, .33), (.22, .42, .33), 'Tail', .05),
    'Tail2': ((.22, .42, .33), (.26, .47, .16), 'Tail1', .05),
    'LeftShoulder': ((-.05, -.14, .42), (.01, -.18, .30), 'Chest', .04),
    'LeftArm': ((.01, -.18, .30), (.04, -.10, .19), 'LeftShoulder', .03),
    'LeftForeArm': ((.04, -.10, .19), (.05, -.23, .06), 'LeftArm', .02),
    'LeftHand': ((.05, -.23, .06), (.065, -.33, .01), 'LeftForeArm', .02),
    'RightShoulder': ((-.1, -.14, .42), (-.15, -.18, .30), 'Chest', .04),
    'RightArm': ((-.15, -.18, .30), (-.18, -.08, .19), 'RightShoulder', .03),
    'RightForeArm': ((-.18, -.08, .19), (-.235, -.24, .06), 'RightArm', .02),
    'RightHand': ((-.235, -.24, .06), (-.27, -.34, .01), 'RightForeArm', .02),
    'LeftUpLeg': ((.10, .19, .32), (.13, .13, .2), 'Hips', .04),
    'LeftLeg': ((.13, .13, .2), (.195, .235, .09), 'LeftUpLeg', .025),
    'LeftFoot': ((.195, .235, .09), (.24, .13, .01), 'LeftLeg', .02),
    'RightUpLeg': ((0, .2, .32), (-.07, .14, .19), 'Hips', .04),
    'RightLeg': ((-.07, .14, .19), (-.035, .29, .09), 'RightUpLeg', .025),
    'RightFoot': ((-.035, .29, .09), (-.11, .21, .01), 'RightLeg', .02),
}

# Antlered quadruped standing hunched on its long front legs, the head low in front and the hind legs
# curled up off the ground under the rump (the left one folded forward, the right one trailing back),
# with a tail that arches up and hangs down behind. Each antler rides on two stiff bones off the head.
GRIMM_BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .20, .47), (0, .06, .56), 'Root', .09),
    'Spine': ((0, .06, .56), (0, -.08, .60), 'Hips', .12),
    'Chest': ((0, -.08, .60), (0, -.20, .58), 'Spine', .12),
    'Neck': ((0, -.20, .58), (.02, -.30, .50), 'Chest', .07),
    'Head': ((.02, -.30, .50), (.03, -.47, .38), 'Neck', .06),
    'Jaw': ((.03, -.36, .40), (.04, -.45, .32), 'Head', .015),
    'LeftAntler': ((.06, -.30, .52), (.24, -.28, .68), 'Head', .05),
    'LeftAntler1': ((.24, -.28, .68), (.27, -.18, .90), 'LeftAntler', .06),
    'RightAntler': ((-.04, -.30, .52), (-.22, -.30, .68), 'Head', .05),
    'RightAntler1': ((-.22, -.30, .68), (-.27, -.18, .90), 'RightAntler', .06),
    'Tail': ((0, .20, .48), (0, .30, .53), 'Hips', .03),
    'Tail1': ((0, .30, .53), (0, .40, .46), 'Tail', .03),
    'Tail2': ((0, .40, .46), (0, .45, .20), 'Tail1', .03),
    'LeftShoulder': ((.05, -.14, .60), (.15, -.13, .50), 'Chest', .05),
    'LeftArm': ((.15, -.13, .50), (.21, -.16, .30), 'LeftShoulder', .035),
    'LeftForeArm': ((.21, -.16, .30), (.24, -.19, .08), 'LeftArm', .03),
    'LeftHand': ((.24, -.19, .08), (.21, -.26, .01), 'LeftForeArm', .025),
    'RightShoulder': ((-.05, -.12, .60), (-.16, -.10, .50), 'Chest', .05),
    'RightArm': ((-.16, -.10, .50), (-.25, -.10, .31), 'RightShoulder', .035),
    'RightForeArm': ((-.25, -.10, .31), (-.26, -.11, .08), 'RightArm', .03),
    'RightHand': ((-.26, -.11, .08), (-.31, -.18, .01), 'RightForeArm', .025),
    'LeftUpLeg': ((.05, .15, .45), (.15, .11, .22), 'Hips', .04),
    'LeftLeg': ((.15, .11, .22), (.03, .27, .22), 'LeftUpLeg', .03),
    'LeftFoot': ((.03, .27, .22), (.11, .18, .05), 'LeftLeg', .025),
    'RightUpLeg': ((-.04, .16, .43), (-.11, .28, .23), 'Hips', .04),
    'RightLeg': ((-.11, .28, .23), (-.05, .42, .27), 'RightUpLeg', .03),
    'RightFoot': ((-.05, .42, .27), (-.10, .48, .09), 'RightLeg', .025),
}

# Four-armed skeleton warrior in a wide, bandy-legged stance: the upper arms hold a scimitar (right,
# raised behind the head) and a spiked mace (left), the lower arms a sickle (right, blade forward) and a
# round shield (left). The weapons stay part of the body and ride rigidly on their hands (ENEMIES
# 'rigid'). Lower* bones are the second pair of arms, hung from the bottom of the ribcage.
SKELETON_BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .05, .42), (0, .06, .50), 'Root', .06),
    'Spine': ((0, .06, .50), (0, .05, .58), 'Hips', .035),
    'Chest': ((0, .05, .58), (-.01, .03, .69), 'Spine', .07),
    'Neck': ((-.01, .03, .69), (-.02, 0, .73), 'Chest', .025),
    'Head': ((-.02, 0, .73), (-.03, -.03, .88), 'Neck', .08),
    'RightShoulder': ((-.03, .04, .67), (-.11, .03, .68), 'Chest', .03),
    'RightArm': ((-.11, .03, .68), (-.22, .025, .677), 'RightShoulder', .025),
    'RightForeArm': ((-.22, .025, .677), (-.27, -.023, .77), 'RightArm', .022),
    'RightHand': ((-.27, -.023, .77), (-.30, -.04, .81), 'RightForeArm', .025),
    'RightLowerShoulder': ((-.03, .04, .60), (-.09, .03, .59), 'Chest', .025),
    'RightLowerArm': ((-.09, .03, .59), (-.198, .011, .556), 'RightLowerShoulder', .022),
    'RightLowerForeArm': ((-.198, .011, .556), (-.265, -.044, .47), 'RightLowerArm', .02),
    'RightLowerHand': ((-.265, -.044, .47), (-.28, -.04, .43), 'RightLowerForeArm', .022),
    'LeftShoulder': ((.03, .04, .67), (.11, .03, .69), 'Chest', .03),
    'LeftArm': ((.11, .03, .69), (.209, .027, .66), 'LeftShoulder', .025),
    'LeftForeArm': ((.209, .027, .66), (.27, -.016, .732), 'LeftArm', .022),
    'LeftHand': ((.27, -.016, .732), (.29, -.03, .77), 'LeftForeArm', .025),
    'LeftLowerShoulder': ((.03, .04, .60), (.085, .03, .59), 'Chest', .025),
    'LeftLowerArm': ((.085, .03, .59), (.176, .005, .556), 'LeftLowerShoulder', .022),
    'LeftLowerForeArm': ((.176, .005, .556), (.22, -.004, .534), 'LeftLowerArm', .02),
    'LeftLowerHand': ((.22, -.004, .534), (.26, -.02, .52), 'LeftLowerForeArm', .022),
    'RightUpLeg': ((-.055, .04, .43), (-.22, -.03, .27), 'Hips', .03),
    'RightLeg': ((-.22, -.03, .27), (-.264, .015, .094), 'RightUpLeg', .025),
    'RightFoot': ((-.264, .015, .094), (-.33, -.06, .03), 'RightLeg', .02),
    'LeftUpLeg': ((.066, .04, .43), (.198, 0, .226), 'Hips', .03),
    'LeftLeg': ((.198, 0, .226), (.264, .048, .072), 'LeftUpLeg', .025),
    'LeftFoot': ((.264, .048, .072), (.33, -.01, .012), 'LeftLeg', .02),
}

ENEMIES = {
    'goblin': {
        'bones': GOBLIN_BONES,
        # Proximity groups (vertices closer than this join one piece) whose bounds fall inside a
        # box are dropped: the cloth scrap and the sliver floating behind the goblin.
        'piece_gap': .015,
        'remove_inside': [((-.2, .25, .55), (.4, .5, .95)), ((0, .25, .05), (.12, .4, .2))],
        # The curved blade, cut out along the line from butt to tip: the blade (beyond blade_from,
        # in front of blade_max_y), the neck just past the fist and the thin handle through it.
        'weapon': {'id': 'scimitar', 'bone': 'RightHand', 'tip': (-.47, -.49, .72), 'butt': (-.25, 0, .33),
                   'grip_t': .10, 'blade_from': .22, 'blade_radius': .12, 'blade_max_y': -.1,
                   'neck_from': .15, 'neck_radius': .035, 'handle_radius': .02,
                   # What the cut leaves of the pommel strings the fist to the thigh: dropped from the body.
                   # (from butt, from the handle's axis). The fist is what lies this near the grip.
                   'stub': ((0, .045), .035), 'fist_radius': .058, 'shaft': (.0, .26, .014)},
        # The round shield is a separate proximity piece inside this box.
        'shield': {'id': 'round', 'bone': 'LeftHand', 'box': ((.18, -.35, .1), (.5, .02, .65))},
        # Above head_full everything is Head; between head_blend and head_full within head_reach of
        # the centre line it blends in (hood, ears).
        'head_full': .70, 'head_blend': .63, 'head_reach': .12,
        # The sword arm hangs beside the thigh: without this the fist drags threads of the leg along.
        'arms_off_legs': True,
        # The fist turns as one piece with the sword in it.
        'rigid': [('RightHand', {'sphere': (-.290, -.085, .375), 'radius': .062})],
    },
    'wolf': {
        'bones': WOLF_BONES,
        'piece_gap': .015,
        'remove_inside': [],
        # The body is turned a little: the chest is centred at x -.1, the hips at x .07. Left / right
        # limbs are kept to their side of this line instead of x = 0 ((y, x) points, interpolated).
        'midline': ((-.2, -.1), (.2, .07)),
        # Tripo painted the right flank much darker than the left (mean luminance .12 against .20).
        'even_sides': {'radius': .06, 'max_gain': 2.5, 'passes': 3, 'max_contrast': 1.8},
        'preview': {'scale': 1.3, 'target': (0, 0, .28), 'direction': (-1, -.55, .3)},
    },
    'grimm': {
        'bones': GRIMM_BONES,
        'piece_gap': .015,
        # A 3 mm sliver floating inside the mane.
        'remove_inside': [((.05, -.2, .73), (.08, -.16, .76))],
        # Only the front feet reach the ground and they stand off to the right; keep the body's own centre.
        'keep_x': True,
        'preview': {'scale': 2.1, 'target': (0, 0, .42), 'direction': (-1, -.55, .3)},
    },
    'skeleton': {
        'bones': SKELETON_BONES,
        'piece_gap': .015,
        'remove_inside': [],
        # The toes splay out to both sides; keep the model's own centre line.
        'keep_x': True,
        # Skull and hood: Head between z .71 and .77 (full above) within .1 of the skull's x. Unlike
        # head_full, nothing outside that reach goes to Head (the raised hands and weapons are as high).
        'head_region': {'x': -.03, 'reach': .1, 'blend': (.71, .77)},
        # Weapons move rigidly with the hand holding them: capsules along a polyline, or a sphere
        # cut by a plane x > min_x (the shield, without the forearm behind it).
        'rigid': [
            ('RightHand', {'path': [(-.317, -.083, .72), (-.25, .005, .81), (-.187, .104, .908), (-.11, .226, .965)], 'radius': .045}),
            ('RightLowerHand', {'path': [(-.237, .003, .40), (-.275, -.034, .446), (-.29, -.06, .48), (-.33, -.15, .53), (-.36, -.23, .575)], 'radius': .04}),
            ('LeftHand', {'path': [(.336, -.085, .677), (.187, .039, .908)], 'radius': .03}),
            ('LeftHand', {'sphere': (.187, .05, .908), 'radius': .065}),
            ('LeftLowerHand', {'sphere': (.31, -.05, .46), 'radius': .17, 'min_x': .235}),
        ],
        'preview': {'scale': 1.5, 'target': (0, 0, .47), 'direction': (-.7, -1, .25)},
    },
    'bear_claude': {'source': 'bear', 'bones': enemy_bear_claude.BONES, 'clean': enemy_bear_claude.clean, 'keep_x': True,
                    'preview': {'scale': 1.75, 'target': (0, 0, .62), 'direction': (-1, -.55, .2)}},
    # One closed mesh of boulders: weights that change over quickly, so that a rock turns rather than bends.
    'golem': {'bones': enemy_golem.BONES, 'piece_gap': .015, 'remove_inside': [], 'keep_x': True, 'skin_power': 7, 'skin_smooth': enemy_golem.smoothing,
              'rigid': enemy_golem.RIGID,
              'preview': {'scale': 1.75, 'target': (0, -.1, .58), 'direction': (-.8, -1, .2)}},
    'chimera': {'bones': enemy_chimera.BONES, 'clean': enemy_chimera.clean, 'midline': ((-.2, enemy_chimera.MID), (.2, enemy_chimera.MID)),
                'skin_smooth': enemy_chimera.smoothing, 'rigid': enemy_chimera.RIGID, 'weights': enemy_chimera.weights, 'finish': enemy_chimera.eyelids,
                'preview': {'scale': 1.45, 'target': (0, 0, .36), 'direction': (1, -1, .35)}},
    'orc_mage': {'bones': enemy_orc_mage.BONES, 'clean': enemy_orc_mage.clean, 'keep_x': True, 'weights': enemy_orc_mage.weights,
                 'held': enemy_orc_mage.STAFF | {'prepare': enemy_orc_mage.prepare_staff},
                 'preview': {'scale': 1.9, 'target': (0, -.1, .55), 'direction': (-.6, -1, .2)}},
    # 'held': a sword that comes as a model of its own, and where the hand holds it (enemy_zaifer.py SWORD).
    'zaifer': {'source': 'devil/0001_zaifer', 'bones': enemy_zaifer.BONES, 'piece_gap': .015, 'remove_inside': [], 'keep_x': True,
               'weights': enemy_zaifer.weights, 'held': enemy_zaifer.SWORD,
               'preview': {'scale': 1.9, 'target': (0, -.1, .55), 'direction': (-.7, -1, .2)}},
    # 'model': which GLB of the source folder. 'settle': stands in the ground, not on it.
    'zaifer2': {'source': 'devil/0001_zaifer', 'model': '2nd_model.glb', 'bones': enemy_zaifer2.BONES, 'clean': enemy_zaifer2.clean, 'settle': enemy_zaifer2.settle,
                'weights': enemy_zaifer2.weights,
                'preview': {'scale': 1.9, 'target': (0, -.15, .32), 'direction': (-.6, -1, .35)}},
    # The same from the finer 2nd_model_2.glb. Its weights() starts afresh, so nothing is smoothed before it.
    'zaifer2_2': {'source': 'devil/0001_zaifer', 'model': '2nd_model_2.glb', 'bones': enemy_zaifer2_2.BONES, 'clean': lambda mesh: None, 'settle': enemy_zaifer2.settle,
                  'skin_smooth': lambda p: 1e-6, 'weights': enemy_zaifer2_2.weights,
                  'preview': {'scale': 1.9, 'target': (0, -.15, .32), 'direction': (-.6, -1, .35)}},
    # The same again with an eighth of the faces.
    'zaifer2_3': {'source': 'devil/0001_zaifer', 'model': '2nd_model_3.glb', 'bones': enemy_zaifer2_2.BONES, 'clean': enemy_zaifer2_2.clean_low, 'settle': enemy_zaifer2.settle,
                  'skin_smooth': lambda p: 1e-6, 'weights': enemy_zaifer2_2.weights_low,
                  'preview': {'scale': 1.9, 'target': (0, -.15, .32), 'direction': (-.6, -1, .35)}},
    'boar': {
        'bones': BOAR_BONES,
        'piece_gap': .015,
        'remove_inside': [],
        'keep_x': True,
        # Tipped forward (radians) until the fore hooves reach the ground; BOAR_BONES already are.
        'pitch': BOAR_PITCH,
        'preview': {'scale': 3.2, 'target': (0, -.9, .3), 'direction': (-1, -.35, .2)},
    },
}


# Project weapons re-posed into the enemy grip / shield frames. Sources stand along +Z (Tripo units,
# about 0.98 tall); grip is the height of the hand on it, blade_down marks a sword standing on its tip.
EQUIPMENT = {
    'weapon': {
        'hand_axe': {'source': 'assets/weapons/gread_sword/002/model.glb', 'grip': .24, 'scale': .52},
        'longsword': {'source': 'assets/weapons/onehand_sword/001/001.glb', 'grip': .855, 'scale': .72, 'blade_down': True},
        'staff': {'source': 'assets/weapons/staff/001/model.glb', 'grip': .40, 'scale': .82},
    },
    'shield': {
        # Its face looks toward -Y; centre is the middle of its height.
        'kite': {'source': 'assets/weapons/shield/001/model.glb', 'center': .49, 'scale': .55},
    },
}


def enum(owner, prop, value):
    try:
        setattr(owner, prop, value)
    except TypeError as error:
        print('enum fallback', prop, error)


# --- Mesh -------------------------------------------------------------------------------------

def import_source(enemy_id):
    source = ROOT / f"assets/characters/tripo/enemy/{ENEMIES[enemy_id].get('source', enemy_id)}/{ENEMIES[enemy_id].get('model', 'model.glb')}"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(source))
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    assert len(meshes) == 1, f'expected one mesh, got {[o.name for o in meshes]}'
    mesh = meshes[0]
    # Bake the import transform so the mesh object is identity.
    mesh.data.transform(mesh.matrix_world)
    mesh.matrix_world = Matrix.Identity(4)
    mesh.name = mesh.data.name = enemy_id
    return mesh


def pieces(co, edges, gap):
    """Vertex index lists of the pieces left when vertices nearer than gap are joined."""
    parent = np.arange(len(co))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    def union(a, b):
        a, b = find(a), find(b)
        if a != b:
            parent[a] = b

    for a, b in edges:
        union(a, b)
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    for i, p in enumerate(co):
        for _, j, _ in kd.find_range(p, gap):
            union(i, j)
    groups = {}
    for i in range(len(co)):
        groups.setdefault(find(i), []).append(i)
    return sorted(groups.values(), key=len, reverse=True)


def inside(points, box):
    lo, hi = np.array(box[0]), np.array(box[1])
    return bool(np.all(points.min(0) >= lo) and np.all(points.max(0) <= hi))


def remove_strays(mesh, spec):
    co = np.array([v.co[:] for v in mesh.data.vertices])
    drop = [g for g in pieces(co, [e.vertices[:] for e in mesh.data.edges], spec['piece_gap'])
            if any(inside(co[g], box) for box in spec['remove_inside'])]
    assert len(drop) == len(spec['remove_inside']), f'expected {len(spec["remove_inside"])} strays, found {len(drop)}'
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    doomed = [bm.verts[i] for g in drop for i in g]
    bmesh.ops.delete(bm, geom=doomed, context='VERTS')
    bm.to_mesh(mesh.data)
    bm.free()
    print('Removed stray pieces:', [len(g) for g in drop], 'vertices')


def neighbour_mean(co, values, radius):
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    return np.array([values[[j for _, j, _ in kd.find_range(p, radius)]].mean(0) for p in co]), kd


def uv_gain_map(mesh, uv, gain, w, h):
    """Per-vertex gain interpolated over every triangle in UV space; 1 where no triangle lies."""
    total, count = np.zeros((h, w)), np.zeros((h, w))
    mesh.data.calc_loop_triangles()
    for tri in mesh.data.loop_triangles:
        corners = uv[list(tri.loops)] * (w, h) - .5
        g = gain[list(tri.vertices)]
        lo = np.floor(corners.min(0)).astype(int)
        hi = np.ceil(corners.max(0)).astype(int) + 1
        xs, ys = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], w)), np.arange(max(lo[1], 0), min(hi[1], h)))
        if xs.size == 0:
            continue
        (ax, ay), (bx, by), (cx, cy) = corners
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(area) < 1e-9:
            continue
        b0 = ((bx - xs) * (cy - ys) - (cx - xs) * (by - ys)) / area
        b1 = ((cx - xs) * (ay - ys) - (ax - xs) * (cy - ys)) / area
        b2 = 1 - b0 - b1
        # A little past the edges so texels the sampler blends in at seams are covered too.
        inside = (b0 > -.15) & (b1 > -.15) & (b2 > -.15)
        total[ys[inside], xs[inside]] += (b0 * g[0] + b1 * g[1] + b2 * g[2])[inside]
        count[ys[inside], xs[inside]] += 1
    return np.where(count > 0, total / np.maximum(count, 1), 1)


def even_sides(mesh, spec):
    """Brightens the painted texture wherever a side is darker than the mirrored point on the other side
    (across the midline). The ratio of the two smoothed brightnesses becomes a gain per vertex, which is
    interpolated over each triangle in UV space and multiplied into a copy of the texture, so the painted
    pattern is kept and only its overall level rises. Smoothing the gain softens it near the midline, so
    the measurement is repeated on the corrected texture for a few passes. Only ever brightens."""
    settings = spec['even_sides']
    node = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE')
    source = node.image
    w, h = source.size
    px = np.array(source.pixels[:]).reshape(h, w, 4)
    co = np.array([v.co[:] for v in mesh.data.vertices])
    uv = np.array([d.uv[:] for d in mesh.data.uv_layers.active.data])
    loop_vertex = np.array([l.vertex_index for l in mesh.data.loops])
    rows, cols = np.clip((uv[:, 1] * h).astype(int), 0, h - 1), np.clip((uv[:, 0] * w).astype(int), 0, w - 1)
    (y0, x0), (y1, x1) = spec['midline']
    mirrored = co.copy()
    mirrored[:, 0] = 2 * np.interp(co[:, 1], (y0, y1), (x0, x1)) - co[:, 0]
    darker = co[:, 0] < mirrored[:, 0]
    total_gain = np.ones(len(co))
    out = px.copy()
    for _ in range(settings['passes']):
        texel = out[rows, cols, :3] @ np.array((.299, .587, .114))
        vertex_lum = np.bincount(loop_vertex, texel, len(co)) / np.maximum(np.bincount(loop_vertex, minlength=len(co)), 1)
        smooth_lum, kd = neighbour_mean(co, vertex_lum, settings['radius'])
        other = smooth_lum[[kd.find(p)[1] for p in mirrored]]
        gain = np.clip(other / np.maximum(smooth_lum, 1e-3), 1, settings['max_gain'] / total_gain)
        gain = np.minimum(neighbour_mean(co, gain, settings['radius'])[0], settings['max_gain'] / total_gain)
        total_gain *= gain
        out[..., :3] = np.clip(out[..., :3] * uv_gain_map(mesh, uv, gain, w, h)[..., None], 0, 1)
    # The darker side is also flatter (fewer light patches): spread its texels around their local mean
    # until the local spread of brightness matches the mirrored side too.
    if settings.get('max_contrast', 1) > 1:
        texel = out[rows, cols, :3] @ np.array((.299, .587, .114))
        count = np.maximum(np.bincount(loop_vertex, minlength=len(co)), 1)
        vertex_lum = np.bincount(loop_vertex, texel, len(co)) / count
        local_mean, kd = neighbour_mean(co, vertex_lum, settings['radius'])
        local_square, _ = neighbour_mean(co, vertex_lum ** 2, settings['radius'])
        spread = np.sqrt(np.maximum(local_square - local_mean ** 2, 1e-6))
        other = spread[[kd.find(p)[1] for p in mirrored]]
        contrast = neighbour_mean(co, np.clip(other / spread, 1, settings['max_contrast']), settings['radius'])[0]
        mean_map = uv_gain_map(mesh, uv, local_mean, w, h)[..., None]
        out[..., :3] = np.clip(mean_map + (out[..., :3] - mean_map) * uv_gain_map(mesh, uv, contrast, w, h)[..., None], 0, 1)
        print('Evened contrast: mean %.2f on the darker side' % contrast[darker].mean())

    image = bpy.data.images.new(source.name + '_even', w, h, alpha=True)
    image.pixels[:] = out.ravel()
    image.file_format = 'PNG'
    image.pack()
    node.image = image
    print('Evened sides: mean gain %.2f on the darker side, max %.2f' % (total_gain[darker].mean(), total_gain.max()))


def center_on_feet(mesh, spec):
    """Puts the ground centre of the model at the origin (feet on z=0)."""
    co = np.array([v.co[:] for v in mesh.data.vertices])
    low = co[co[:, 2] < co[:, 2].min() + .03]
    x = 0 if spec.get('keep_x') else -(low[:, 0].min() + low[:, 0].max()) / 2
    shift = Vector((x, 0, -co[:, 2].min()))
    mesh.data.transform(Matrix.Translation(shift))
    print('Centred by', tuple(round(v, 4) for v in shift))
    return shift


# --- Equipment --------------------------------------------------------------------------------

def to_gltf(v):
    """Blender (Z-up) to glTF/Godot (Y-up) axes."""
    return [float(v[0]), float(v[2]), -float(v[1])]


def socket_extras(bone, origin, axes):
    return {'bone': bone, 'origin': to_gltf(origin), 'basis': [c for axis in axes for c in to_gltf(axis)]}


def cut_out(mesh, keep, name):
    """A new object holding only the vertices in keep; they are removed from mesh."""
    part = mesh.copy()
    part.data = mesh.data.copy()
    part.name = part.data.name = name
    bpy.context.scene.collection.objects.link(part)
    for obj, drop in ((part, ~keep), (mesh, keep)):
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(drop)[0]], context='VERTS')
        bm.to_mesh(obj.data)
        bm.free()
    return part


def into_frame(obj, origin, axes):
    """Re-expresses obj's vertices in the frame (origin, X/Y/Z axes, Blender coordinates) so that the
    exported glTF node has the frame's axes as its own +X/+Y/+Z."""
    x, y, z = (np.array(a) for a in axes)
    co = np.array([v.co[:] for v in obj.data.vertices]) - np.array(origin)
    local = np.stack([co @ x, co @ y, co @ z], 1)
    blender = np.stack([local[:, 0], -local[:, 2], local[:, 1]], 1)
    obj.data.vertices.foreach_set('co', blender.ravel())
    obj.data.update()


def split_equipment(mesh, spec):
    """Cuts the weapon and shield out of the body. Returns the parts and their socket frames."""
    co = np.array([v.co[:] for v in mesh.data.vertices])
    w = spec['weapon']
    tip, butt = np.array(w['tip']), np.array(w['butt'])
    length = np.linalg.norm(tip - butt)
    axis = (tip - butt) / length
    rel = co - butt
    t = rel @ axis
    d = np.linalg.norm(rel - np.outer(t, axis), axis=1)
    blade = (t > w['blade_from']) & (t < length + .02) & (d < w['blade_radius']) & (co[:, 1] < w['blade_max_y'])
    weapon = blade | ((t > w['neck_from']) & (t <= w['blade_from']) & (d < w['neck_radius'])) \
        | ((t > -.03) & (t < length) & (d < w['handle_radius']))
    across = co[blade] - co[blade].mean(0)
    across -= np.outer(across @ axis, axis)
    x = np.linalg.svd(across, full_matrices=False)[2][0]
    weapon_axes = (x, axis, np.cross(x, axis))
    weapon_origin = butt + axis * w['grip_t']

    groups = pieces(co, [e.vertices[:] for e in mesh.data.edges], spec['piece_gap'])
    match = [g for g in groups if inside(co[g], spec['shield']['box'])]
    assert len(match) == 1, f'shield: {len(match)} matches'
    shield = np.zeros(len(co), bool)
    shield[match[0]] = True
    disc = co[shield]
    center = disc.mean(0)
    normal = np.linalg.svd(disc - center, full_matrices=False)[2][2]
    # Out of the face: away from the body's centre line.
    if normal @ (center - np.array((0, 0, center[2]))) < 0:
        normal = -normal
    up = np.array((0., 0., 1.)) - normal * normal[2]
    up /= np.linalg.norm(up)
    shield_axes = (np.cross(up, normal), up, normal)
    shield_origin = center + normal * ((disc - center) @ normal).min()

    weapon &= ~shield
    shield_part = cut_out(mesh, shield, spec['shield']['id'])
    keep = np.ones(len(co), bool)
    keep[shield] = False
    weapon_part = cut_out(mesh, weapon[keep], w['id'])
    close_fist(mesh, w, weapon_origin)
    restore_handle(weapon_part, w)
    into_frame(weapon_part, weapon_origin, weapon_axes)
    into_frame(shield_part, shield_origin, shield_axes)
    print('Cut out weapon', int(weapon.sum()), 'and shield', int(shield.sum()), 'vertices')
    return weapon_part, shield_part, {
        'weapon_socket': (w['bone'], weapon_origin, weapon_axes),
        'shield_socket': (spec['shield']['bone'], shield_origin, shield_axes)}


def close_fist(mesh, weapon, origin):
    """Drops the pommel stub from the body and fills the fist the weapon was cut out of: a dark core, the hull of the
    fingers drawn in a little, shows through the holes instead of the inside of the skin."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    butt, tip = Vector(weapon['butt']), Vector(weapon['tip'])
    axis = (tip - butt).normalized()
    (lo, hi), radius = weapon['stub']
    stub = []
    for v in bm.verts:
        along = (v.co - butt).dot(axis)
        if lo < along < hi and (v.co - butt - axis * along).length < radius:
            stub.append(v)
    bmesh.ops.delete(bm, geom=stub, context='VERTS')
    fist = [v for v in bm.verts if (v.co - Vector(origin)).length < weapon['fist_radius']]
    centre = sum((v.co for v in fist), Vector()) / len(fist)
    uv = bm.loops.layers.uv.active
    skin = fist[0].link_loops[0][uv].uv.copy()
    material = fist[0].link_faces[0].material_index
    points = [bm.verts.new(centre + (v.co - centre) * .93) for v in fist]
    hull = bmesh.ops.convex_hull(bm, input=points)
    faces = [g for g in hull['geom'] if isinstance(g, bmesh.types.BMFace)]
    bmesh.ops.delete(bm, geom=[v for v in points if v.is_valid and not v.link_faces], context='VERTS')
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for face in faces:
        face.material_index = material
        for loop in face.loops:
            loop[uv].uv = skin
    bm.to_mesh(mesh.data)
    bm.free()
    print('Fist: dropped', len(stub), 'stub vertices, core of', len(faces), 'faces from', len(fist), 'vertices')


def restore_handle(part, weapon):
    """A plain shaft from the pommel to the guard: the cut loses the long triangles between fist and blade."""
    butt, tip = Vector(weapon['butt']), Vector(weapon['tip'])
    axis = (tip - butt).normalized()
    side = axis.orthogonal().normalized()
    start, end, radius = weapon['shaft']
    bm = bmesh.new()
    bm.from_mesh(part.data)
    guard = min(bm.verts, key=lambda v: (v.co - butt - axis * end).length)
    uv = bm.loops.layers.uv.active
    skin, material = guard.link_loops[0][uv].uv.copy(), guard.link_faces[0].material_index
    rings = [[bm.verts.new(butt + axis * t + Quaternion(axis, k * math.pi / 4) @ side * radius) for k in range(8)] for t in (start, end)]
    faces = [bm.faces.new((rings[0][k], rings[0][(k + 1) % 8], rings[1][(k + 1) % 8], rings[1][k])) for k in range(8)]
    faces += [bm.faces.new(rings[0][::-1]), bm.faces.new(rings[1])]
    for face in faces:
        face.material_index = material
        for loop in face.loops:
            loop[uv].uv = skin
    bm.to_mesh(part.data)
    bm.free()


def library_part(kind, part_id, entry):
    """Imports a project weapon or shield and re-poses it into the enemy grip / shield frame."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(ROOT / entry['source']))
    meshes = [o for o in set(bpy.data.objects) - before if o.type == 'MESH']
    assert len(meshes) == 1, f'{part_id}: expected one mesh'
    obj = meshes[0]
    obj.data.transform(obj.matrix_world)
    obj.parent = None
    obj.matrix_world = Matrix.Identity(4)
    for extra in set(bpy.data.objects) - before - {obj}:
        bpy.data.objects.remove(extra)
    obj.name = obj.data.name = part_id
    if 'prepare' in entry:
        entry['prepare'](obj)
    co = np.array([v.co[:] for v in obj.data.vertices])
    if kind == 'weapon':
        # Grip frame in Blender terms: +Z along the blade (glTF +Y).
        co[:, 2] -= entry['grip']
        if entry.get('blade_down'):
            co[:, 0] *= -1
            co[:, 2] *= -1
    else:
        # Back face on the origin, face toward -Y (glTF +Z).
        co[:, 2] -= entry['center']
        co[:, 1] -= co[:, 1].max()
    obj.data.vertices.foreach_set('co', (co * entry['scale']).ravel())
    obj.data.update()
    return obj


def export_part(obj, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False,
                              export_extras=True, export_yup=True)
    print('EQUIPMENT_EXPORT', path)


# --- Rig and skin -----------------------------------------------------------------------------

def build_armature(bones, shift):
    data = bpy.data.armatures.new('Armature')
    rig = bpy.data.objects.new('Armature', data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (head, tail, parent, _) in bones.items():
        bone = data.edit_bones.new(name)
        bone.head = Vector(head) + shift
        bone.tail = Vector(tail) + shift
        bone.roll = 0
        bone.use_deform = parent is not None
        if parent:
            bone.parent = data.edit_bones[parent]
            bone.use_connect = (Vector(bones[parent][1]) - Vector(head)).length < 1e-6
    bpy.ops.object.mode_set(mode='OBJECT')
    return rig


def segment_distance(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-12), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1)


def skin(mesh, rig, spec, shift):
    bones = spec['bones']
    names = [n for n, b in bones.items() if b[2] is not None]
    s = np.array(shift[:])
    co = np.array([v.co[:] for v in mesh.data.vertices])
    if 'midline' in spec:
        (y0, x0), (y1, x1) = spec['midline']
        mid = np.interp(co[:, 1] - s[1], (y0, y1), (x0, x1)) + s[0]
    else:
        mid = np.zeros(len(co))
    d = np.empty((len(co), len(names)))
    for k, name in enumerate(names):
        head, tail, _, radius = bones[name]
        dist = segment_distance(co, np.array(head) + s, np.array(tail) + s)
        # Limb bones only reach across the centre line reluctantly.
        side = 1 if name.startswith('Left') else -1 if name.startswith('Right') else 0
        if side:
            dist += np.maximum(0, -side * (co[:, 0] - mid) + .02) * 4
        d[:, k] = np.maximum(dist - radius, .005)
    w = d ** -spec.get('skin_power', 4)
    w[w < np.sort(w, axis=1)[:, -4:-3]] = 0
    w /= w.sum(1, keepdims=True)

    def one_hot(name):
        row = np.zeros(len(names))
        row[names.index(name)] = 1
        return row

    if 'head_full' in spec:
        head = one_hot('Head')
        z, reach = co[:, 2] - s[2], np.abs(co[:, 0] - s[0]) < spec['head_reach']
        t = np.clip((z - spec['head_blend']) / (spec['head_full'] - spec['head_blend']), 0, 1)
        t = np.where(z >= spec['head_full'], 1, np.where(reach, t * t * (3 - 2 * t), 0))
        w = w * (1 - t[:, None]) + head * t[:, None]
    if 'head_region' in spec:
        region, head = spec['head_region'], one_hot('Head')
        lo, hi = region['blend']
        t = np.clip((co[:, 2] - s[2] - lo) / (hi - lo), 0, 1)
        t = np.where(np.abs(co[:, 0] - s[0] - region['x']) < region['reach'], t * t * (3 - 2 * t), 0)
        w = w * (1 - t[:, None]) + head * t[:, None]
    # Tripo meshes are hundreds of loose islands; smoothing across a small radius keeps
    # neighbouring islands moving together instead of tearing apart.
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    reach = spec.get('skin_smooth', lambda p: .02)
    near = [[j for _, j, _ in kd.find_range(p, reach(p - s))] for p in co]
    for _ in range(3):
        smoothed = np.array([w[n].mean(0) for n in near])
        w = smoothed
    if spec.get('arms_off_legs'):
        arms = np.array([n.endswith(('Arm', 'Hand')) for n in names])
        legs = np.array([n.endswith(('Leg', 'Foot')) or n == 'Hips' for n in names])
        on_arm = w[:, arms].sum(1) > w[:, legs].sum(1)
        w[np.ix_(on_arm, legs)] = 0
        w[np.ix_(~on_arm, arms)] = 0
        w /= w.sum(1, keepdims=True)
        on_leg = w[:, legs].sum(1) > .5
        bm = bmesh.new()
        bm.from_mesh(mesh.data)
        strings = [f for f in bm.faces if any(on_arm[v.index] for v in f.verts) and any(on_leg[v.index] for v in f.verts)]
        bmesh.ops.delete(bm, geom=strings, context='FACES_ONLY')
        bm.to_mesh(mesh.data)
        bm.free()
        print('Cut', len(strings), 'faces between arm and leg')
    for bone, shape in spec.get('rigid', []):
        p = co - s
        if 'path' in shape:
            path = [np.array(q) for q in shape['path']]
            d = np.min([segment_distance(p, a, b) for a, b in zip(path, path[1:])], axis=0)
            hit = d < shape['radius']
        else:
            hit = (np.linalg.norm(p - np.array(shape['sphere']), axis=1) < shape['radius']) & (p[:, 0] > shape.get('min_x', -np.inf))
        w[hit] = one_hot(bone)
        print('Rigid', bone, int(hit.sum()), 'vertices')
    if 'weights' in spec:
        w = spec['weights'](mesh, co - s, names, w)
    w[w < .01] = 0
    w /= w.sum(1, keepdims=True)
    for k, name in enumerate(names):
        group = mesh.vertex_groups.new(name=name)
        for i in np.nonzero(w[:, k])[0]:
            group.add([int(i)], float(w[i, k]), 'REPLACE')
    mesh.parent = rig
    modifier = mesh.modifiers.new('Armature', 'ARMATURE')
    modifier.object = rig
    print('Skinned', len(co), 'vertices to', len(names), 'bones')


# --- Animation --------------------------------------------------------------------------------

def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def blend(a, b, t):
    """Mixes two poses ({bone: (x, y, z)}, plus 'loc' for the root offset)."""
    keys = set(a) | set(b)
    return {k: tuple(p + (q - p) * t for p, q in zip(a.get(k, (0, 0, 0)), b.get(k, (0, 0, 0)))) for k in keys}


def keyed(keys, frame):
    """Pose at frame from [(frame, pose), ...] with eased transitions."""
    for (f0, p0), (f1, p1) in zip(keys, keys[1:]):
        if f0 <= frame <= f1:
            return blend(p0, p1, smooth((frame - f0) / max(f1 - f0, 1)))
    return keys[-1][1]


def goblin_idle(frame, frames):
    w = math.sin(2 * math.pi * frame / frames)
    return {'loc': (0, 0, -.006 * (1 - math.cos(2 * math.pi * frame / frames))),
            'Chest': (.03 * w, 0, .02 * w), 'Head': (-.03 * w, 0, .05 * math.sin(2 * math.pi * frame / frames + 1)),
            'RightArm': (.06 * w, 0, 0), 'LeftArm': (-.04 * w, 0, 0),
            'LeftUpLeg': (-.03 * w, 0, 0), 'LeftLeg': (.05 * w, 0, 0),
            'RightUpLeg': (-.03 * w, 0, 0), 'RightLeg': (.05 * w, 0, 0)}


def goblin_walk(frame, frames):
    phase = 2 * math.pi * frame / frames
    w, c = math.sin(phase), math.cos(phase)
    return {'loc': (0, 0, -.012 + .012 * math.cos(2 * phase)),
            'Hips': (0, 0, .10 * w), 'Spine': (.06, 0, -.06 * w), 'Chest': (.08, .03 * w, -.08 * w),
            'Head': (-.12, 0, .06 * w),
            'LeftUpLeg': (-.45 * w, 0, 0), 'LeftLeg': (.6 * max(0, c), 0, 0), 'LeftFoot': (-.3 * max(0, c) + .2 * w, 0, 0),
            'RightUpLeg': (.45 * w, 0, 0), 'RightLeg': (.6 * max(0, -c), 0, 0), 'RightFoot': (-.3 * max(0, -c) - .2 * w, 0, 0),
            'RightArm': (-.35 * w, 0, 0), 'RightForeArm': (-.15 - .1 * w, 0, 0),
            'LeftArm': (.2 * w, 0, 0)}


GOBLIN_WINDUP = {'loc': (0, .02, -.02), 'Spine': (-.08, 0, -.2), 'Chest': (-.12, 0, -.35), 'Head': (.1, 0, .25),
                 'RightShoulder': (0, 0, -.1), 'RightArm': (-1.9, -.3, 0), 'RightForeArm': (-.7, 0, 0),
                 'LeftArm': (-.2, 0, -.2), 'LeftUpLeg': (.1, 0, 0), 'RightUpLeg': (-.1, 0, 0), 'RightLeg': (.15, 0, 0)}
GOBLIN_STRIKE = {'loc': (0, -.07, -.04), 'Spine': (.15, 0, .2), 'Chest': (.3, 0, .4), 'Head': (-.3, 0, -.25),
                 'RightShoulder': (0, 0, .1), 'RightArm': (-.25, .2, .3), 'RightForeArm': (-.15, 0, 0), 'RightHand': (.3, 0, 0),
                 'LeftArm': (.25, 0, .1), 'LeftUpLeg': (-.35, 0, 0), 'LeftLeg': (.3, 0, 0),
                 'RightUpLeg': (.25, 0, 0), 'RightLeg': (.15, 0, 0)}
GOBLIN_GUARD = {'loc': (0, .01, -.05), 'Spine': (.1, 0, -.15), 'Chest': (.12, 0, -.3), 'Head': (.12, 0, .3),
         'LeftShoulder': (0, 0, -.15), 'LeftArm': (-.35, 0, -.9), 'LeftForeArm': (-.2, 0, -.5), 'LeftHand': (0, 0, -.2),
         'RightArm': (.25, 0, 0), 'RightForeArm': (-.2, 0, 0),
         'LeftUpLeg': (-.25, 0, 0), 'LeftLeg': (.4, 0, 0), 'LeftFoot': (-.15, 0, 0),
         'RightUpLeg': (-.25, 0, 0), 'RightLeg': (.4, 0, 0), 'RightFoot': (-.15, 0, 0)}
GOBLIN_HIT = {'loc': (0, .05, -.01), 'Spine': (-.2, 0, .05), 'Chest': (-.3, 0, .12), 'Head': (-.35, 0, .2),
       'RightArm': (.35, 0, -.35), 'RightForeArm': (-.3, 0, 0), 'LeftArm': (.2, 0, .35),
       'LeftUpLeg': (.1, 0, 0), 'RightUpLeg': (.1, 0, 0)}
# Dying: the head thrown back to stare at the sky, then the strength drains out (arms go limp, knees
# give) until it sinks to its knees and slumps forward where it kneels.
GOBLIN_LOOK_UP = {'Root': (0, 0, 0), 'loc': (0, .03, -.01), 'Spine': (-.18, 0, 0), 'Chest': (-.35, 0, 0), 'Neck': (-.35, 0, 0),
                  'Head': (-.6, 0, .05), 'RightArm': (.15, 0, .15), 'RightForeArm': (.25, 0, 0),
                  'LeftArm': (.15, 0, -.15), 'LeftForeArm': (.25, 0, 0)}
GOBLIN_SAG = {'Root': (0, 0, 0), 'loc': (0, .03, -.06), 'Spine': (-.08, 0, .04), 'Chest': (-.2, 0, .04), 'Neck': (-.15, 0, 0),
              'Head': (-.45, 0, .1), 'RightShoulder': (0, 0, .1), 'RightArm': (.25, 0, .25), 'RightForeArm': (.5, 0, 0), 'RightHand': (.3, 0, 0),
              'LeftShoulder': (0, 0, -.1), 'LeftArm': (.25, 0, -.25), 'LeftForeArm': (.5, 0, 0),
              'LeftUpLeg': (-.35, 0, 0), 'LeftLeg': (.6, 0, 0), 'LeftFoot': (-.25, 0, 0),
              'RightUpLeg': (-.35, 0, 0), 'RightLeg': (.6, 0, 0), 'RightFoot': (-.25, 0, 0)}
GOBLIN_KNEEL = {'Root': (0, 0, 0), 'loc': (0, .04, -.2), 'Spine': (.05, 0, .06), 'Chest': (-.05, 0, .06), 'Neck': (-.1, 0, .1),
                'Head': (-.3, 0, .2), 'RightShoulder': (0, 0, .15), 'RightArm': (.3, 0, .3), 'RightForeArm': (.6, 0, 0), 'RightHand': (.4, 0, 0),
                'LeftShoulder': (0, 0, -.15), 'LeftArm': (.3, 0, -.3), 'LeftForeArm': (.6, 0, 0),
                'LeftUpLeg': (-1.1, 0, 0), 'LeftLeg': (1.6, 0, 0), 'LeftFoot': (-.5, 0, 0),
                'RightUpLeg': (-1.1, 0, 0), 'RightLeg': (1.6, 0, 0), 'RightFoot': (-.5, 0, 0)}
# Sunk back on its heels where it knelt, slumped forward a little with the head hanging and the arms
# dangling down in front. (The source model already stoops, so the back bends only slightly more.)
GOBLIN_SLUMP = {'Root': (0, 0, 0), 'loc': (0, .06, -.26), 'Spine': (0, 0, .04), 'Chest': (.1, 0, .06), 'Neck': (.05, 0, 0),
                'Head': (.2, 0, .15), 'RightShoulder': (0, 0, .1), 'RightArm': (-.2, 0, .2), 'RightForeArm': (.3, 0, 0), 'RightHand': (.3, 0, 0),
                'LeftShoulder': (0, 0, -.1), 'LeftArm': (-.2, 0, -.2), 'LeftForeArm': (.3, 0, 0),
                'LeftUpLeg': (-1.2, 0, .1), 'LeftLeg': (1.9, 0, 0), 'LeftFoot': (-.6, 0, 0),
                'RightUpLeg': (-1.2, 0, -.1), 'RightLeg': (1.9, 0, 0), 'RightFoot': (-.6, 0, 0)}


def wolf_idle(frame, frames):
    phase = 2 * math.pi * frame / frames
    w = math.sin(phase)
    return {'loc': (0, 0, -.004 * (1 - math.cos(phase))),
            'Spine': (.015 * w, 0, 0), 'Chest': (-.02 * w, 0, 0), 'Neck': (.03 * w, 0, .03 * math.sin(phase + 1)),
            'Head': (-.03 * w, 0, .05 * math.sin(phase + 1)), 'Jaw': (.06 + .06 * math.sin(4 * phase), 0, 0),
            'Tail': (.05 * w, 0, .12 * math.sin(phase + .5)), 'Tail1': (0, 0, .15 * math.sin(phase)),
            'Tail2': (0, 0, .15 * math.sin(phase - .5))}


def wolf_walk(frame, frames):
    """A trot: the left front and right hind leg swing together, then the other diagonal pair."""
    phase = 2 * math.pi * frame / frames
    w, c = math.sin(phase), math.cos(phase)
    pose = {'loc': (0, 0, -.008 + .008 * math.cos(2 * phase)),
            'Spine': (0, .03 * w, 0), 'Chest': (0, -.03 * w, 0), 'Head': (.03 * math.cos(2 * phase), 0, -.03 * w),
            'Tail': (.1, 0, .12 * w), 'Tail1': (0, 0, .12 * math.sin(phase - .6)), 'Tail2': (0, 0, .12 * math.sin(phase - 1.2))}
    # swing > 0 is back; a leg lifts while it swings forward.
    for side, swing, lift in (('Left', w, max(0, -c)), ('Right', -w, max(0, c))):
        other = 'Right' if side == 'Left' else 'Left'
        pose[side + 'Arm'] = (.35 * swing - .1 * lift, 0, 0)
        pose[side + 'ForeArm'] = (-.25 * lift, 0, 0)
        pose[side + 'Hand'] = (.9 * lift, 0, 0)
        pose[other + 'UpLeg'] = (.3 * swing - .25 * lift, 0, 0)
        pose[other + 'Leg'] = (.5 * lift, 0, 0)
        pose[other + 'Foot'] = (-.2 * lift, 0, 0)
    return pose


# attack, the claw: rearing back onto the haunches with the right foreleg raised high, then slamming it
# down and forward with the weight thrown after it.
WOLF_CLAW_RAISE = {'Root': (0, 0, 0), 'loc': (0, .06, .04), 'Hips': (-.3, 0, 0), 'Spine': (-.08, 0, -.05), 'Chest': (-.06, -.15, -.05),
                   'Neck': (0, 0, .05), 'Head': (-.05, 0, .1), 'Jaw': (.3, 0, 0),
                   'RightShoulder': (-.5, 0, 0), 'RightArm': (-2.0, 0, -.15), 'RightForeArm': (.9, 0, 0), 'RightHand': (.9, 0, 0),
                   'LeftArm': (.25, 0, 0), 'LeftForeArm': (.05, 0, 0),
                   'LeftUpLeg': (.15, 0, 0), 'LeftLeg': (.3, 0, 0), 'RightUpLeg': (.15, 0, 0), 'RightLeg': (.3, 0, 0),
                   'Tail': (.15, 0, 0)}
WOLF_CLAW_SLAM = {'Root': (0, 0, 0), 'loc': (0, -.1, -.06), 'Spine': (.04, 0, .05), 'Chest': (.12, .15, .05),
                  'Neck': (.1, 0, -.05), 'Head': (.12, 0, -.1), 'Jaw': (.4, 0, 0),
                  'RightShoulder': (0, 0, 0), 'RightArm': (-.3, 0, .1), 'RightForeArm': (.05, 0, 0), 'RightHand': (0, 0, 0),
                  # The left foreleg folds under the weight instead of propping the body up off the slammed paw.
                  'LeftArm': (.2, 0, 0), 'LeftForeArm': (-.6, 0, 0), 'LeftHand': (.6, 0, 0),
                  'LeftUpLeg': (.15, 0, 0), 'LeftLeg': (.1, 0, 0), 'RightUpLeg': (.15, 0, 0), 'RightLeg': (.1, 0, 0),
                  'Tail': (.05, 0, -.15)}

# attack_bite: crouched back with the jaws wide, it leaps (BITE_REACH forward, nose up, forelegs
# reaching), lands with its teeth in the target and shakes, then pushes off and hops back to its spot.
BITE_REACH = .45
WOLF_WINDUP = {'Root': (0, 0, 0), 'loc': (0, .05, -.04), 'Spine': (-.08, 0, 0), 'Chest': (-.05, 0, 0),
               'Neck': (-.15, 0, 0), 'Head': (-.25, 0, 0), 'Jaw': (.45, 0, 0),
               'LeftArm': (-.3, 0, 0), 'LeftForeArm': (.15, 0, 0), 'RightArm': (-.3, 0, 0), 'RightForeArm': (.15, 0, 0),
               'LeftUpLeg': (-.45, 0, 0), 'LeftLeg': (.45, 0, 0), 'LeftFoot': (-.1, 0, 0),
               'RightUpLeg': (-.45, 0, 0), 'RightLeg': (.45, 0, 0), 'RightFoot': (-.1, 0, 0),
               'Tail': (-.15, 0, 0), 'Tail1': (-.1, 0, 0)}
WOLF_LEAP = {'Root': (-.15, 0, 0), 'loc': (0, -BITE_REACH * .55, .14), 'Spine': (-.03, 0, 0), 'Neck': (-.05, 0, 0),
             'Head': (-.1, 0, 0), 'Jaw': (.55, 0, 0),
             'LeftArm': (-.9, 0, 0), 'LeftForeArm': (-.2, 0, 0), 'LeftHand': (.3, 0, 0),
             'RightArm': (-.9, 0, 0), 'RightForeArm': (-.2, 0, 0), 'RightHand': (.3, 0, 0),
             'LeftUpLeg': (.6, 0, 0), 'LeftLeg': (-.2, 0, 0), 'LeftFoot': (.3, 0, 0),
             'RightUpLeg': (.6, 0, 0), 'RightLeg': (-.2, 0, 0), 'RightFoot': (.3, 0, 0),
             'Tail': (.15, 0, 0), 'Tail1': (.05, 0, 0)}
WOLF_BITE = {'Root': (.05, 0, 0), 'loc': (0, -BITE_REACH, -.02), 'Spine': (.05, 0, 0), 'Chest': (.05, 0, 0),
             'Neck': (.15, 0, 0), 'Head': (.12, 0, 0), 'Jaw': (-.04, 0, 0),
             'LeftArm': (-.35, 0, 0), 'LeftForeArm': (.05, 0, 0), 'RightArm': (-.35, 0, 0), 'RightForeArm': (.05, 0, 0),
             'LeftUpLeg': (.2, 0, 0), 'LeftLeg': (.05, 0, 0), 'RightUpLeg': (.2, 0, 0), 'RightLeg': (.05, 0, 0),
             'Tail': (.1, 0, 0)}
WOLF_BITE_SHAKE = dict(WOLF_BITE, Neck=(.15, 0, .15), Head=(.12, .2, .12), Tail=(.1, 0, -.2))
WOLF_PUSH_OFF = {'Root': (0, 0, 0), 'loc': (0, -BITE_REACH + .02, -.05), 'Neck': (.05, 0, 0), 'Jaw': (.15, 0, 0),
                 'LeftArm': (-.5, 0, 0), 'LeftForeArm': (.15, 0, 0), 'RightArm': (-.5, 0, 0), 'RightForeArm': (.15, 0, 0),
                 'LeftUpLeg': (-.35, 0, 0), 'LeftLeg': (.4, 0, 0), 'RightUpLeg': (-.35, 0, 0), 'RightLeg': (.4, 0, 0),
                 'Tail': (-.1, 0, 0)}
WOLF_HOP_BACK = {'Root': (-.1, 0, 0), 'loc': (0, -BITE_REACH * .45, .12), 'Head': (-.1, 0, 0), 'Jaw': (.1, 0, 0),
                 'LeftArm': (.1, 0, 0), 'LeftForeArm': (-.4, 0, 0), 'LeftHand': (.8, 0, 0),
                 'RightArm': (.1, 0, 0), 'RightForeArm': (-.4, 0, 0), 'RightHand': (.8, 0, 0),
                 'LeftUpLeg': (-.4, 0, 0), 'LeftLeg': (.5, 0, 0), 'LeftFoot': (-.2, 0, 0),
                 'RightUpLeg': (-.4, 0, 0), 'RightLeg': (.5, 0, 0), 'RightFoot': (-.2, 0, 0),
                 'Tail': (.2, 0, 0)}
WOLF_LAND = {'Root': (0, 0, 0), 'loc': (0, .02, -.04), 'LeftArm': (-.2, 0, 0), 'LeftForeArm': (.1, 0, 0),
             'RightArm': (-.2, 0, 0), 'RightForeArm': (.1, 0, 0),
             'LeftUpLeg': (-.3, 0, 0), 'LeftLeg': (.35, 0, 0), 'RightUpLeg': (-.3, 0, 0), 'RightLeg': (.35, 0, 0)}
# Backing off low with the head down and teeth bared, forelegs braced, tail tucked.
WOLF_GUARD = {'Root': (0, 0, 0), 'loc': (0, .06, -.05), 'Spine': (.04, 0, 0), 'Chest': (.06, 0, 0),
              'Neck': (.12, 0, 0), 'Head': (.05, 0, 0), 'Jaw': (.25, 0, 0),
              'LeftArm': (-.35, 0, 0), 'LeftForeArm': (.1, 0, 0), 'LeftHand': (.1, 0, 0),
              'RightArm': (-.35, 0, 0), 'RightForeArm': (.1, 0, 0), 'RightHand': (.1, 0, 0),
              'LeftUpLeg': (-.4, 0, 0), 'LeftLeg': (.45, 0, 0), 'LeftFoot': (-.1, 0, 0),
              'RightUpLeg': (-.4, 0, 0), 'RightLeg': (.45, 0, 0), 'RightFoot': (-.1, 0, 0),
              'Tail': (-.45, 0, 0), 'Tail1': (-.3, 0, 0), 'Tail2': (-.1, 0, 0)}
# Knocked back: the front rears up, the head flies up with a yelp, the tail whips.
WOLF_HIT = {'loc': (0, .05, .01), 'Hips': (-.08, 0, 0), 'Spine': (-.08, 0, .04), 'Chest': (-.05, 0, .06),
            'Neck': (-.2, 0, .1), 'Head': (-.3, 0, .1), 'Jaw': (.35, 0, 0),
            'LeftArm': (.05, 0, 0), 'LeftForeArm': (-.3, 0, 0), 'LeftHand': (.5, 0, 0), 'RightArm': (.2, 0, 0),
            'LeftUpLeg': (.12, 0, 0), 'RightUpLeg': (.12, 0, 0), 'Tail': (.1, 0, -.35), 'Tail1': (0, 0, -.2)}
# Dying: the head flung up to the sky with the jaws slack, then the strength drains away: the hind legs
# give first, the forelegs fold under the chest and, sunk on its belly, its head sags forward to the ground.
WOLF_LOOK_UP = {'Root': (0, 0, 0), 'loc': (0, .03, 0), 'Hips': (-.08, 0, 0), 'Spine': (-.05, 0, 0), 'Chest': (-.1, 0, 0),
                'Neck': (-.55, 0, 0), 'Head': (-.45, 0, .05), 'Jaw': (.25, 0, 0),
                'LeftUpLeg': (.08, 0, 0), 'RightUpLeg': (.08, 0, 0), 'Tail': (-.2, 0, 0)}
WOLF_SAG = {'Root': (0, 0, 0), 'loc': (0, .05, -.05), 'Hips': (-.05, 0, 0), 'Chest': (-.05, 0, .04), 'Neck': (-.5, 0, .05),
            'Head': (-.4, 0, .1), 'Jaw': (.35, 0, 0), 'LeftArm': (-.1, 0, 0), 'LeftForeArm': (.1, 0, 0),
            'RightArm': (-.1, 0, 0), 'RightForeArm': (.1, 0, 0),
            'LeftUpLeg': (-.45, 0, 0), 'LeftLeg': (.55, 0, 0), 'LeftFoot': (-.15, 0, 0),
            'RightUpLeg': (-.45, 0, 0), 'RightLeg': (.55, 0, 0), 'RightFoot': (-.15, 0, 0),
            'Tail': (-.4, 0, 0), 'Tail1': (-.2, 0, 0)}
WOLF_SINK = {'Root': (0, 0, 0), 'loc': (0, .04, -.15), 'Hips': (.05, 0, 0), 'Spine': (.05, 0, 0), 'Neck': (-.2, 0, .1),
             'Head': (-.1, 0, .15), 'Jaw': (.3, 0, 0),
             'LeftArm': (.3, 0, 0), 'LeftForeArm': (-.7, 0, 0), 'LeftHand': (.7, 0, 0),
             'RightArm': (.3, 0, 0), 'RightForeArm': (-.7, 0, 0), 'RightHand': (.7, 0, 0),
             'LeftUpLeg': (-.8, 0, 0), 'LeftLeg': (.9, 0, 0), 'LeftFoot': (-.3, 0, 0),
             'RightUpLeg': (-.8, 0, 0), 'RightLeg': (.9, 0, 0), 'RightFoot': (-.3, 0, 0),
             'Tail': (-.4, 0, 0), 'Tail1': (-.2, 0, 0)}
# Crumpled forward on its belly: the legs folded under it, the head sunk onto the forepaws, tail flat.
WOLF_SLUMP = {'Root': (0, 0, 0), 'loc': (0, .04, -.25), 'Hips': (.05, 0, 0), 'Spine': (.05, 0, 0), 'Neck': (.35, 0, .05),
              'Head': (.3, 0, .1), 'Jaw': (.15, 0, 0),
              'LeftArm': (.4, 0, 0), 'LeftForeArm': (-1.1, 0, 0), 'LeftHand': (.9, 0, 0),
              'RightArm': (.4, 0, 0), 'RightForeArm': (-1.1, 0, 0), 'RightHand': (.9, 0, 0),
              'LeftUpLeg': (-1.2, 0, 0), 'LeftLeg': (2.0, 0, 0), 'LeftFoot': (-.3, 0, 0),
              'RightUpLeg': (-1.2, 0, 0), 'RightLeg': (2.0, 0, 0), 'RightFoot': (-.3, 0, 0),
              'Tail': (-.5, 0, .2), 'Tail1': (-.2, 0, .15)}


def grimm_idle(frame, frames):
    """Heavy breathing over the planted forelegs, the head weaving and the curled hind legs twitching."""
    phase = 2 * math.pi * frame / frames
    w = math.sin(phase)
    return {'loc': (0, 0, -.005 * (1 - math.cos(phase))),
            'Spine': (.02 * w, 0, 0), 'Chest': (-.02 * w, 0, 0),
            'Neck': (.04 * w, 0, .04 * math.sin(phase + 1)), 'Head': (-.03 * w, 0, .06 * math.sin(phase + 1)),
            'Jaw': (.08 + .06 * math.sin(2 * phase), 0, 0),
            'Tail': (.06 * w, 0, .1 * math.sin(phase + .5)), 'Tail1': (0, 0, .12 * math.sin(phase)),
            'Tail2': (0, 0, .15 * math.sin(phase - .5)),
            'LeftUpLeg': (.05 * w, 0, 0), 'LeftFoot': (.12 * math.sin(phase + 1), 0, 0),
            'RightUpLeg': (-.05 * w, 0, 0), 'RightFoot': (-.12 * math.sin(phase + 1), 0, 0)}


def grimm_walk(frame, frames):
    """A lurching stalk on the forelegs; the curled hind legs paddle against them and the head swings low."""
    phase = 2 * math.pi * frame / frames
    w, c = math.sin(phase), math.cos(phase)
    pose = {'loc': (0, 0, -.012 + .012 * math.cos(2 * phase)),
            'Spine': (0, .03 * w, 0), 'Chest': (0, -.05 * w, .04 * w),
            'Neck': (.04 * math.cos(2 * phase), 0, -.05 * w), 'Head': (.03 * math.cos(2 * phase), 0, -.04 * w),
            'Tail': (.08, 0, .15 * w), 'Tail1': (0, 0, .12 * math.sin(phase - .6)), 'Tail2': (0, 0, .15 * math.sin(phase - 1.2))}
    # swing > 0 is back; a foreleg lifts while it swings forward.
    for side, swing, lift in (('Left', w, max(0, -c)), ('Right', -w, max(0, c))):
        other = 'Right' if side == 'Left' else 'Left'
        pose[side + 'Shoulder'] = (.08 * swing, 0, 0)
        pose[side + 'Arm'] = (.3 * swing - .2 * lift, 0, 0)
        pose[side + 'ForeArm'] = (.45 * lift, 0, 0)
        pose[side + 'Hand'] = (.5 * lift, 0, 0)
        pose[other + 'UpLeg'] = (-.25 * swing, 0, 0)
        pose[other + 'Foot'] = (.3 * lift, 0, 0)
    return pose


# attack, the gore: rearing up with the head thrown back and a foreleg pawing the air, then lunging with
# the head down so the antlers drive forward, and tossing them up through the target.
GRIMM_REAR = {'Root': (0, 0, 0), 'loc': (0, .08, 0), 'Hips': (-.2, 0, 0), 'Spine': (-.05, 0, 0), 'Chest': (-.05, 0, 0),
              'Neck': (-.35, 0, 0), 'Head': (-.35, 0, 0), 'Jaw': (.35, 0, 0),
              'LeftArm': (.3, 0, 0), 'LeftForeArm': (-.1, 0, 0),
              'RightArm': (-.5, 0, 0), 'RightForeArm': (.8, 0, 0), 'RightHand': (.6, 0, 0),
              'LeftUpLeg': (.2, 0, 0), 'RightUpLeg': (.2, 0, 0), 'Tail': (.3, 0, 0), 'Tail1': (.15, 0, 0)}
GRIMM_GORE = {'Root': (0, 0, 0), 'loc': (0, -.14, -.03), 'Hips': (.1, 0, 0), 'Spine': (.05, 0, 0), 'Chest': (.08, 0, 0),
              'Neck': (.35, 0, 0), 'Head': (.35, 0, 0), 'Jaw': (.1, 0, 0),
              'LeftArm': (-.1, 0, 0), 'RightArm': (-.35, 0, 0), 'RightForeArm': (.1, 0, 0),
              'LeftUpLeg': (-.2, 0, 0), 'RightUpLeg': (-.2, 0, 0), 'Tail': (-.1, 0, 0)}
GRIMM_TOSS = {'Root': (0, 0, 0), 'loc': (0, -.12, 0), 'Chest': (-.05, 0, 0), 'Neck': (-.15, 0, .1), 'Head': (-.45, 0, .15),
              'Jaw': (.3, 0, 0), 'LeftArm': (-.1, 0, 0), 'RightArm': (-.25, 0, 0),
              'Tail': (.15, 0, -.2), 'Tail1': (0, 0, -.15)}

# attack_bite: drawn back low with the jaws wide, it lunges GRIMM_BITE_REACH forward with the neck
# stretched out, snaps the fangs shut, wrenches its head and pulls back to its spot.
GRIMM_BITE_REACH = .3
GRIMM_COIL = {'Root': (0, 0, 0), 'loc': (0, .06, -.05), 'Spine': (-.05, 0, 0), 'Chest': (-.05, 0, 0),
              'Neck': (-.2, 0, 0), 'Head': (-.15, 0, 0), 'Jaw': (.55, 0, 0),
              'LeftArm': (-.15, 0, 0), 'LeftForeArm': (.3, 0, 0), 'RightArm': (-.15, 0, 0), 'RightForeArm': (.3, 0, 0),
              'LeftUpLeg': (.25, 0, 0), 'RightUpLeg': (.25, 0, 0), 'Tail': (.25, 0, 0)}
GRIMM_LUNGE = {'Root': (0, 0, 0), 'loc': (0, -GRIMM_BITE_REACH, -.03), 'Hips': (.08, 0, 0), 'Chest': (.05, 0, 0),
               'Neck': (.05, 0, 0), 'Head': (-.1, 0, 0), 'Jaw': (.65, 0, 0),
               'LeftArm': (-.35, 0, 0), 'RightArm': (-.45, 0, 0), 'RightForeArm': (.1, 0, 0),
               'LeftUpLeg': (-.25, 0, 0), 'RightUpLeg': (-.25, 0, 0), 'Tail': (-.1, 0, 0)}
GRIMM_SNAP = dict(GRIMM_LUNGE, Neck=(.15, 0, 0), Head=(.12, 0, 0), Jaw=(-.03, 0, 0))
GRIMM_WRENCH = dict(GRIMM_SNAP, Neck=(.15, 0, .2), Head=(.12, .25, .15), Tail=(-.1, 0, -.25))
GRIMM_PULL_BACK = {'Root': (0, 0, 0), 'loc': (0, .03, -.02), 'Neck': (-.1, 0, 0), 'Head': (-.05, 0, 0), 'Jaw': (.15, 0, 0),
                   'LeftArm': (.15, 0, 0), 'RightArm': (.15, 0, 0), 'Tail': (.1, 0, 0)}
# Head down with the antlers levelled at the foe, the forelegs braced wide, backing off with the tail tucked.
GRIMM_GUARD = {'Root': (0, 0, 0), 'loc': (0, .05, -.04), 'Hips': (.05, 0, 0), 'Neck': (.3, 0, 0), 'Head': (.25, 0, 0),
               'Jaw': (.25, 0, 0), 'LeftArm': (-.15, -.12, 0), 'LeftForeArm': (.15, 0, 0),
               'RightArm': (-.15, .12, 0), 'RightForeArm': (.15, 0, 0),
               'LeftUpLeg': (.15, 0, 0), 'RightUpLeg': (.15, 0, 0), 'Tail': (-.3, 0, 0), 'Tail1': (-.2, 0, 0)}
# Struck: the front rears back, the head and antlers jerk up and aside with the jaws gaping, the tail whips.
GRIMM_HIT = {'loc': (0, .05, .01), 'Hips': (-.08, 0, 0), 'Spine': (-.06, 0, .04), 'Chest': (-.06, 0, .06),
             'Neck': (-.25, 0, .12), 'Head': (-.3, 0, .15), 'Jaw': (.4, 0, 0),
             'LeftArm': (.1, 0, 0), 'RightArm': (.15, 0, 0), 'RightForeArm': (-.15, 0, 0),
             'LeftUpLeg': (.15, 0, 0), 'RightUpLeg': (.15, 0, 0), 'Tail': (.2, 0, -.3), 'Tail1': (0, 0, -.2)}
# Dying: the antlers flung back as it howls at the sky, then the forelegs buckle under the chest and it
# sinks onto its belly and slumps forward, the head and antlers sagging down to the ground.
GRIMM_LOOK_UP = {'Root': (0, 0, 0), 'loc': (0, .03, 0), 'Hips': (-.1, 0, 0), 'Spine': (-.05, 0, 0), 'Chest': (-.1, 0, 0),
                 'Neck': (-.6, 0, 0), 'Head': (-.5, 0, .05), 'Jaw': (.45, 0, 0),
                 'LeftArm': (.2, 0, 0), 'RightArm': (.2, 0, 0), 'Tail': (.2, 0, 0)}
GRIMM_SAG = {'Root': (0, 0, 0), 'loc': (0, .04, -.06), 'Hips': (-.05, 0, 0), 'Chest': (-.05, 0, .04),
             'Neck': (-.45, 0, .05), 'Head': (-.35, 0, .1), 'Jaw': (.4, 0, 0),
             'LeftArm': (.05, 0, 0), 'LeftForeArm': (.25, 0, 0), 'RightArm': (.05, 0, 0), 'RightForeArm': (.25, 0, 0),
             'LeftUpLeg': (.2, 0, 0), 'RightUpLeg': (.2, 0, 0), 'Tail': (-.3, 0, 0), 'Tail1': (-.2, 0, 0)}
GRIMM_SINK = {'Root': (0, 0, 0), 'loc': (0, .04, -.25), 'Hips': (.1, 0, 0), 'Neck': (.15, 0, .1), 'Head': (.2, 0, .15),
              'Jaw': (.35, 0, 0), 'LeftArm': (.5, 0, 0), 'LeftForeArm': (-1.2, 0, 0), 'LeftHand': (.7, 0, 0),
              'RightArm': (.5, 0, 0), 'RightForeArm': (-1.2, 0, 0), 'RightHand': (.7, 0, 0),
              'LeftUpLeg': (.3, 0, 0), 'RightUpLeg': (.3, 0, 0), 'Tail': (-.4, 0, 0), 'Tail1': (-.2, 0, 0)}
GRIMM_SLUMP = {'Root': (0, 0, 0), 'loc': (0, .04, -.32), 'Hips': (.15, 0, 0), 'Neck': (.35, 0, .05), 'Head': (.35, 0, .1),
               'Jaw': (.2, 0, 0), 'LeftArm': (1.2, 0, 0), 'LeftForeArm': (-2.4, 0, 0), 'LeftHand': (1.0, 0, 0),
               'RightArm': (1.2, 0, 0), 'RightForeArm': (-2.4, 0, 0), 'RightHand': (1.0, 0, 0),
               # The curled hind legs swing back out from under the rump and the tail trails out behind, so
               # neither props the body up off the ground.
               'LeftUpLeg': (.7, 0, 0), 'LeftFoot': (.3, 0, 0), 'RightUpLeg': (.7, 0, 0), 'RightFoot': (.3, 0, 0),
               'Tail': (.15, 0, 0), 'Tail1': (.2, 0, 0), 'Tail2': (1.1, 0, 0)}

def skeleton_idle(frame, frames):
    """Swaying on its splayed legs with all four weapons weaving out of step, the skull tilting."""
    phase = 2 * math.pi * frame / frames
    w, v = math.sin(phase), math.sin(phase + 1.3)
    return {'loc': (0, 0, -.006 * (1 - math.cos(phase))),
            'Spine': (.02 * w, 0, .03 * v), 'Chest': (.03 * w, 0, .05 * v),
            'Head': (-.04 * w, .08 * math.sin(2 * phase + .5), -.04 * v),
            'RightArm': (0, .08 * w, .08 * v), 'RightForeArm': (.12 * v, 0, 0),
            'LeftArm': (0, -.08 * v, -.08 * w), 'LeftForeArm': (.12 * w, 0, 0),
            'RightLowerArm': (0, .06 * v, .1 * w), 'RightLowerForeArm': (.1 * w, 0, 0),
            'LeftLowerArm': (0, -.05 * w, -.06 * v),
            'LeftUpLeg': (-.03 * w, 0, 0), 'LeftLeg': (.05 * w, 0, 0),
            'RightUpLeg': (-.03 * w, 0, 0), 'RightLeg': (.05 * w, 0, 0)}


def skeleton_walk(frame, frames):
    """A rattling, bow-legged stalk; the upper arms swing against the legs and the lower pair against them."""
    phase = 2 * math.pi * frame / frames
    w, c = math.sin(phase), math.cos(phase)
    return {'loc': (0, 0, -.015 + .015 * math.cos(2 * phase)),
            'Hips': (0, .04 * w, .12 * w), 'Spine': (.05, 0, -.06 * w), 'Chest': (.06, .05 * w, -.1 * w),
            'Head': (-.08, -.06 * w, .08 * w),
            'LeftUpLeg': (-.4 * w, 0, 0), 'LeftLeg': (.55 * max(0, c), 0, 0), 'LeftFoot': (-.3 * max(0, c) + .15 * w, 0, 0),
            'RightUpLeg': (.4 * w, 0, 0), 'RightLeg': (.55 * max(0, -c), 0, 0), 'RightFoot': (-.3 * max(0, -c) - .15 * w, 0, 0),
            'RightArm': (0, .05 * c, .3 * w), 'LeftArm': (0, .05 * c, .3 * w),
            'RightForeArm': (.1 * w, 0, 0), 'LeftForeArm': (-.1 * w, 0, 0),
            'RightLowerArm': (0, 0, -.25 * w), 'LeftLowerArm': (0, 0, -.2 * w)}


# attack: the upper pair cocks back (scimitar behind the head, mace raised high) with the body wound to
# its right, then both come crashing down together as it lunges, and the sickle hooks in after them.
SKELETON_WINDUP = {'loc': (0, .03, -.03), 'Spine': (-.08, 0, -.2), 'Chest': (-.12, 0, -.3), 'Head': (.1, 0, .25),
                   'RightArm': (0, .5, -.4), 'RightForeArm': (-.45, 0, 0), 'RightHand': (-.3, 0, 0),
                   'LeftArm': (0, -.55, .3), 'LeftForeArm': (-.5, 0, 0),
                   'RightLowerArm': (0, .15, -.45), 'RightLowerForeArm': (-.2, 0, 0),
                   'LeftLowerArm': (0, 0, .2),
                   'LeftUpLeg': (-.2, 0, 0), 'LeftLeg': (.3, 0, 0), 'RightUpLeg': (-.15, 0, 0), 'RightLeg': (.25, 0, 0)}
SKELETON_SMASH = {'loc': (0, -.08, -.06), 'Spine': (.18, 0, .15), 'Chest': (.32, 0, .25), 'Head': (-.25, 0, -.2),
                  'RightArm': (0, -.35, .7), 'RightForeArm': (1.0, 0, 0), 'RightHand': (.4, 0, 0),
                  'LeftArm': (0, .45, -.7), 'LeftForeArm': (1.1, 0, 0), 'LeftHand': (.3, 0, 0),
                  'RightLowerArm': (0, .1, -.3), 'LeftLowerArm': (0, 0, -.2),
                  'LeftUpLeg': (-.45, 0, 0), 'LeftLeg': (.4, 0, 0), 'LeftFoot': (-.1, 0, 0),
                  'RightUpLeg': (.2, 0, 0), 'RightLeg': (.2, 0, 0)}
SKELETON_HOOK = dict(SKELETON_SMASH, Chest=(.3, 0, .05), Spine=(.15, 0, 0),
                     RightLowerArm=(0, .2, .75), RightLowerForeArm=(.5, 0, 0), RightLowerHand=(.3, 0, 0))
# attack_flurry: crouched with all four arms flung wide and the body wound back, it leaps into one
# full spin, the four blades sweeping a circle round it, and lands facing front again.
SKELETON_SPREAD = {'loc': (0, 0, -.06), 'Spine': (.06, 0, -.2), 'Chest': (.08, 0, -.3), 'Head': (.05, 0, .3),
                   'RightArm': (0, .15, -.2), 'RightForeArm': (.5, 0, 0),
                   'LeftArm': (0, -.15, .2), 'LeftForeArm': (.5, 0, 0),
                   'RightLowerArm': (0, .45, -.1), 'RightLowerForeArm': (0, .5, 0),
                   'LeftLowerArm': (0, -.45, .1),
                   'LeftUpLeg': (-.35, 0, 0), 'LeftLeg': (.6, 0, 0), 'LeftFoot': (-.25, 0, 0),
                   'RightUpLeg': (-.35, 0, 0), 'RightLeg': (.6, 0, 0), 'RightFoot': (-.25, 0, 0)}
SKELETON_SPIN_ARMS = {'Spine': (.04, 0, .1), 'Chest': (.06, 0, .15), 'Head': (0, 0, -.15),
                      'RightArm': (0, .2, .1), 'RightForeArm': (.8, 0, 0), 'RightHand': (.3, 0, 0),
                      'LeftArm': (0, -.2, -.1), 'LeftForeArm': (.8, 0, 0),
                      'RightLowerArm': (0, .5, .1), 'RightLowerForeArm': (0, .6, 0),
                      'LeftLowerArm': (0, -.5, -.1),
                      'LeftUpLeg': (-.15, 0, 0), 'LeftLeg': (.3, 0, 0), 'RightUpLeg': (-.15, 0, 0), 'RightLeg': (.3, 0, 0)}


def skeleton_flurry(frame, frames):
    turn = 2 * math.pi * smooth((frame - 8) / 12)
    hop = .06 * math.sin(math.pi * min(max((frame - 8) / 12, 0), 1))
    arms = keyed([(0, {}), (7, SKELETON_SPREAD), (10, SKELETON_SPIN_ARMS), (18, SKELETON_SPIN_ARMS), (22, SKELETON_SPREAD), (32, {})], frame)
    # Wound back -.5 before the spin; the spin carries it round to 2 pi and it eases back to 0.
    wind = keyed([(0, {'w': (0, 0, 0)}), (7, {'w': (0, 0, -.5)}), (8, {'w': (0, 0, -.5)}), (20, {'w': (0, 0, 0)})], frame)['w'][2]
    # Once round (frame 20) the turn wraps back to 0 so the clip ends on the rest rotation itself.
    pose = dict(arms, Root=(0, 0, turn + wind if 8 <= frame < 20 else wind))
    pose['loc'] = (0, 0, hop)
    # Crouching and landing bend the knees around the hips, not the root.
    pose['hips'] = keyed([(0, {'h': (0, 0, 0)}), (7, {'h': (0, 0, -.05)}), (9, {'h': (0, 0, 0)}), (20, {'h': (0, 0, 0)}), (22, {'h': (0, 0, -.05)}), (32, {'h': (0, 0, 0)})], frame)['h']
    return pose


SKELETON_GUARD = {'loc': (0, .02, -.05), 'Spine': (.1, 0, .1), 'Chest': (.14, 0, .2), 'Head': (.15, 0, -.15),
                  'LeftLowerShoulder': (0, 0, -.15), 'LeftLowerArm': (0, -.5, -.75), 'LeftLowerForeArm': (0, 0, -.3), 'LeftLowerHand': (0, 0, -.2),
                  'RightArm': (0, -.1, .55), 'RightForeArm': (.3, 0, 0),
                  'LeftArm': (0, .1, -.5), 'LeftForeArm': (.3, 0, 0),
                  'RightLowerArm': (0, .1, .2),
                  'LeftUpLeg': (-.25, 0, 0), 'LeftLeg': (.4, 0, 0), 'LeftFoot': (-.15, 0, 0),
                  'RightUpLeg': (-.25, 0, 0), 'RightLeg': (.4, 0, 0), 'RightFoot': (-.15, 0, 0)}
SKELETON_HIT = {'loc': (0, .05, -.01), 'Spine': (-.2, 0, .05), 'Chest': (-.3, 0, .12), 'Head': (-.35, .2, .25),
                'RightArm': (0, .3, -.35), 'RightForeArm': (-.3, 0, 0), 'LeftArm': (0, -.3, .35), 'LeftForeArm': (-.3, 0, 0),
                'RightLowerArm': (0, .3, -.2), 'LeftLowerArm': (0, -.3, .2),
                'LeftUpLeg': (.1, 0, 0), 'RightUpLeg': (.1, 0, 0)}
# Dying: it rattles with the skull thrown back and all four arms flung up, then the weapons sag, the
# bowed legs fold out sideways and it drops in a heap, the ribcage folding over and the skull lolling.
SKELETON_RATTLE = {'Root': (0, 0, 0), 'loc': (0, .02, -.01), 'Spine': (-.15, 0, 0), 'Chest': (-.3, 0, .1), 'Neck': (-.3, 0, 0),
                   'Head': (-.5, .15, .1), 'RightArm': (0, .35, 0), 'RightForeArm': (-.3, 0, 0),
                   'LeftArm': (0, -.35, 0), 'LeftForeArm': (-.3, 0, 0),
                   'RightLowerArm': (0, .35, 0), 'LeftLowerArm': (0, -.35, 0)}
SKELETON_SAG = {'Root': (0, 0, 0), 'loc': (0, .02, -.08), 'Spine': (.1, 0, .05), 'Chest': (.15, 0, .05), 'Neck': (.1, 0, 0),
                'Head': (.3, .1, .1), 'RightArm': (0, -.6, .1), 'RightForeArm': (.8, 0, 0), 'RightHand': (.3, 0, 0),
                'LeftArm': (0, .6, -.1), 'LeftForeArm': (.8, 0, 0),
                'RightLowerArm': (0, -.4, 0), 'RightLowerForeArm': (.3, 0, 0), 'LeftLowerArm': (0, .4, 0),
                'LeftUpLeg': (-.35, 0, 0), 'LeftLeg': (.6, 0, 0), 'LeftFoot': (-.25, 0, 0),
                'RightUpLeg': (-.35, 0, 0), 'RightLeg': (.6, 0, 0), 'RightFoot': (-.25, 0, 0)}
SKELETON_COLLAPSE = {'Root': (0, 0, 0), 'loc': (0, .04, -.25), 'Spine': (.3, 0, .05), 'Chest': (.3, 0, .05), 'Neck': (.2, 0, 0),
                     'Head': (.4, .2, .15), 'RightArm': (0, -.9, .2), 'RightForeArm': (1.0, 0, 0), 'RightHand': (.3, 0, 0),
                     'LeftArm': (0, .9, -.2), 'LeftForeArm': (1.0, 0, 0),
                     'RightLowerArm': (0, -.6, .1), 'RightLowerForeArm': (.4, 0, 0), 'LeftLowerArm': (0, .6, -.1),
                     'LeftUpLeg': (-.9, -.35, 0), 'LeftLeg': (1.4, 0, 0), 'LeftFoot': (-.4, 0, 0),
                     'RightUpLeg': (-.9, .35, 0), 'RightLeg': (1.4, 0, 0), 'RightFoot': (-.4, 0, 0)}
SKELETON_HEAP = {'Root': (0, 0, 0), 'loc': (0, .06, -.35), 'Spine': (.5, 0, .1), 'Chest': (.5, 0, .1), 'Neck': (.3, 0, 0),
                 'Head': (.5, .35, .25), 'RightArm': (0, -1.0, .4), 'RightForeArm': (1.1, 0, 0), 'RightHand': (.3, 0, 0),
                 'LeftArm': (0, 1.0, -.4), 'LeftForeArm': (1.1, 0, 0),
                 'RightLowerArm': (0, -.7, .3), 'RightLowerForeArm': (.5, 0, 0), 'LeftLowerArm': (0, .7, -.3),
                 'LeftUpLeg': (-1.1, -.5, 0), 'LeftLeg': (1.6, 0, 0), 'LeftFoot': (-.5, 0, 0),
                 'RightUpLeg': (-1.1, .5, 0), 'RightLeg': (1.6, 0, 0), 'RightFoot': (-.5, 0, 0)}

# The death clips slow down for the final fall (38 to 60), as if in slow motion. Their key frames are
# given at normal pace and stretched by DEATH_PACE (1.5 = the whole clip plays half again as slowly).
DEATH_PACE = 1.5


def death_frame(frame):
    return round(frame * DEATH_PACE)


def death_keys(keys):
    return [(death_frame(frame), pose) for frame, pose in keys]


# Per enemy: (name, frames, loops, pose(frame, frames)). Frames run 0..frames; looped clips end on their
# start pose.
CLIPS = {
    'goblin': [
        ('idle', 48, True, goblin_idle),
        ('walk', 24, True, goblin_walk),
        # At FINE_FPS, in the time of the mini body's slash (mini_sword.gd, CUT + CUT_END): it lands at .13 s.
        ('attack', 72, False, lambda f, n: keyed([(0, {}), (8, GOBLIN_WINDUP), (16, GOBLIN_STRIKE), (36, GOBLIN_STRIKE), (72, {})], f)),
        ('guard', 30, False, lambda f, n: blend(keyed([(0, {}), (7, GOBLIN_GUARD)], f), goblin_idle(f, 30), .3 * smooth(f / 7))),
        ('hit', 15, False, lambda f, n: keyed([(0, {}), (3, GOBLIN_HIT), (15, {})], f)),
        ('death', death_frame(82), False, lambda f, n: keyed(death_keys([(0, {}), (9, GOBLIN_LOOK_UP), (24, GOBLIN_SAG), (38, GOBLIN_KNEEL), (60, GOBLIN_SLUMP), (65, blend(GOBLIN_SLUMP, GOBLIN_KNEEL, .1)), (70, GOBLIN_SLUMP), (82, GOBLIN_SLUMP)]), f)),
        *goblin_attacks(GOBLIN_BONES),
    ],
    'bear_claude': enemy_bear_claude.CLIPS,
    'boar': BOAR_CLIPS,
    'golem': enemy_golem.CLIPS,
    'orc_mage': enemy_orc_mage.CLIPS,
    'chimera': enemy_chimera.CLIPS,
    'zaifer': enemy_zaifer.CLIPS,
    'zaifer2': enemy_zaifer2.CLIPS,
    'zaifer2_2': enemy_zaifer2_2.CLIPS,
    'zaifer2_3': enemy_zaifer2_2.CLIPS,
    'wolf': [
        ('idle', 48, True, wolf_idle),
        ('walk', 20, True, wolf_walk),
        ('attack', 30, False, lambda f, n: keyed([(0, {'Root': (0, 0, 0)}), (11, WOLF_CLAW_RAISE), (15, WOLF_CLAW_SLAM), (20, WOLF_CLAW_SLAM), (30, {'Root': (0, 0, 0)})], f)),
        ('attack_bite', 23, False, lambda f, n: keyed([(0, {'Root': (0, 0, 0)}), (4, WOLF_WINDUP), (6, WOLF_LEAP), (8, WOLF_BITE), (10, WOLF_BITE_SHAKE), (12, WOLF_BITE), (14, WOLF_PUSH_OFF), (16, WOLF_HOP_BACK), (19, WOLF_LAND), (23, {'Root': (0, 0, 0)})], f)),
        ('guard', 30, False, lambda f, n: blend(keyed([(0, {'Root': (0, 0, 0)}), (7, WOLF_GUARD)], f), wolf_idle(f, 30), .3 * smooth(f / 7))),
        ('hit', 15, False, lambda f, n: keyed([(0, {}), (3, WOLF_HIT), (15, {})], f)),
        ('death', death_frame(82), False, lambda f, n: keyed(death_keys([(0, {}), (9, WOLF_LOOK_UP), (24, WOLF_SAG), (38, WOLF_SINK), (60, WOLF_SLUMP), (65, blend(WOLF_SLUMP, WOLF_SINK, .1)), (70, WOLF_SLUMP), (82, WOLF_SLUMP)]), f)),
    ],
    'grimm': [
        ('idle', 54, True, grimm_idle),
        ('walk', 28, True, grimm_walk),
        ('attack', 34, False, lambda f, n: keyed([(0, {'Root': (0, 0, 0)}), (12, GRIMM_REAR), (16, GRIMM_GORE), (20, GRIMM_TOSS), (23, GRIMM_TOSS), (34, {'Root': (0, 0, 0)})], f)),
        ('attack_bite', 26, False, lambda f, n: keyed([(0, {'Root': (0, 0, 0)}), (6, GRIMM_COIL), (9, GRIMM_LUNGE), (11, GRIMM_SNAP), (13, GRIMM_WRENCH), (15, GRIMM_SNAP), (20, GRIMM_PULL_BACK), (26, {'Root': (0, 0, 0)})], f)),
        ('guard', 30, False, lambda f, n: blend(keyed([(0, {'Root': (0, 0, 0)}), (7, GRIMM_GUARD)], f), grimm_idle(f, 30), .3 * smooth(f / 7))),
        ('hit', 15, False, lambda f, n: keyed([(0, {}), (3, GRIMM_HIT), (15, {})], f)),
        ('death', death_frame(82), False, lambda f, n: keyed(death_keys([(0, {}), (9, GRIMM_LOOK_UP), (24, GRIMM_SAG), (38, GRIMM_SINK), (60, GRIMM_SLUMP), (65, blend(GRIMM_SLUMP, GRIMM_SINK, .1)), (70, GRIMM_SLUMP), (82, GRIMM_SLUMP)]), f)),
    ],
    'skeleton': [
        ('idle', 54, True, skeleton_idle),
        ('walk', 26, True, skeleton_walk),
        ('attack', 32, False, lambda f, n: keyed([(0, {}), (10, SKELETON_WINDUP), (14, SKELETON_SMASH), (17, SKELETON_SMASH), (20, SKELETON_HOOK), (23, SKELETON_HOOK), (32, {})], f)),
        ('attack_flurry', 32, False, skeleton_flurry),
        ('guard', 30, False, lambda f, n: blend(keyed([(0, {}), (7, SKELETON_GUARD)], f), skeleton_idle(f, 30), .3 * smooth(f / 7))),
        ('hit', 15, False, lambda f, n: keyed([(0, {}), (3, SKELETON_HIT), (15, {})], f)),
        ('death', death_frame(82), False, lambda f, n: keyed(death_keys([(0, {}), (9, SKELETON_RATTLE), (24, SKELETON_SAG), (38, SKELETON_COLLAPSE), (60, SKELETON_HEAP), (65, blend(SKELETON_HEAP, SKELETON_COLLAPSE, .1)), (70, SKELETON_HEAP), (82, SKELETON_HEAP)]), f)),
    ],
}
# Frames from which the death clip keeps the body on the ground instead of only above it: from the
# moment it has sunk to its knees / belly, so it slumps over along the ground rather than in the air.
# Clips keyed at FINE_FPS. Blender writes one frame rate per file, so quicken() divides their times in the GLB;
# the GLB's import setting animation/fps has to be as fine.
# {enemy: (clips, how many times faster)}; the boar's, the golem's and the chimera's are quickened because they are to move faster.
FINE = {'goblin': (FINE_CLIPS, FINE_FPS / FPS), 'boar': (BOAR_FAST, BOAR_PACE),
        'golem': (enemy_golem.FAST, enemy_golem.PACE), 'chimera': (enemy_chimera.FAST, enemy_chimera.PACE),
        'zaifer': (enemy_zaifer.FAST, enemy_zaifer.FINE_FPS / FPS),
        'zaifer2': (enemy_zaifer2.FAST, enemy_zaifer2.FINE_FPS / FPS),
        'zaifer2_2': (enemy_zaifer2.FAST, enemy_zaifer2.FINE_FPS / FPS),
        'zaifer2_3': (enemy_zaifer2.FAST, enemy_zaifer2.FINE_FPS / FPS)}
GROUNDED_FROM = {'goblin': {'death': death_frame(38)}, 'wolf': {'death': death_frame(38)}, 'grimm': {'death': death_frame(38)},
                 'skeleton': {'death': death_frame(38)}, 'boar': {}, 'bear_claude': {}, 'golem': {}, 'orc_mage': {'death' + ending: enemy_orc_mage.FALL_TO for ending in enemy_orc_mage.STANCES}, 'chimera': {}, 'zaifer': {}, 'zaifer2': {}, 'zaifer2_2': {}, 'zaifer2_3': {}}


def euler_quaternion(xyz):
    return Quaternion((0, 0, 1), xyz[2]) @ Quaternion((0, 1, 0), xyz[1]) @ Quaternion((1, 0, 0), xyz[0])


def turn_of(value):
    return value if isinstance(value, Quaternion) else euler_quaternion(value)


def apply_pose(rig, pose, lift=0.0):
    for p in rig.pose.bones:
        basis = p.bone.matrix_local.to_quaternion()
        p.rotation_quaternion = basis.inverted() @ turn_of(pose.get(p.name, (0, 0, 0))) @ basis
        p.location = (0, 0, 0)
    root = rig.pose.bones['Root']
    loc = Vector(pose.get('loc', (0, 0, 0))) + Vector((0, 0, lift))
    root.location = root.bone.matrix_local.to_quaternion().inverted() @ loc
    # Root-level offsets ride on Hips so Root can stay the fall pivot.
    hips = rig.pose.bones['Hips']
    if 'Root' not in pose:
        root.location = (0, 0, 0)
        hips.location = hips.bone.matrix_local.to_quaternion().inverted() @ loc
    elif 'hips' in pose:
        # A pose that turns Root can still crouch: 'hips' is an offset of the hips alone.
        hips.location = hips.bone.matrix_local.to_quaternion().inverted() @ Vector(pose['hips'])


def lowest_point(mesh):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    evaluated = mesh.evaluated_get(depsgraph)
    data = evaluated.to_mesh()
    z = min(v.co.z for v in data.vertices)
    evaluated.to_mesh_clear()
    return z


def create_animations(rig, mesh, enemy_id):
    scene = bpy.context.scene
    scene.render.fps = FPS
    rig.animation_data_create()
    for p in rig.pose.bones:
        enum(p, 'rotation_mode', 'QUATERNION')
    clips, grounded_from = CLIPS[enemy_id], GROUNDED_FROM[enemy_id]
    for name, frames, _, pose_at in clips:
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(frames + 1):
            pose = pose_at(frame, frames)
            apply_pose(rig, pose)
            # Keep feet (or the fallen body) on the ground: never below it, and resting on it
            # once the death fall lands.
            if 'Root' in pose:
                bpy.context.view_layer.update()
                low = lowest_point(mesh)
                if low < 0 or frame >= grounded_from.get(name, frames + 1):
                    apply_pose(rig, pose, -low)
            for p in rig.pose.bones:
                p.keyframe_insert('rotation_quaternion', frame=frame + 1, group=p.name)
                p.keyframe_insert('location', frame=frame + 1, group=p.name)
    rig.animation_data.action = bpy.data.actions['idle']
    apply_pose(rig, {})
    scene.frame_set(1)
    print('Clips:', [(name, frames) for name, frames, _, _ in clips])


# --- Output -----------------------------------------------------------------------------------

def quicken(path, names, factor):
    """Divides the key times of the named animations in a GLB by factor."""
    data = bytearray(path.read_bytes())
    size = struct.unpack_from('<I', data, 12)[0]
    gltf = json.loads(data[20:20 + size])
    times = {a['name']: {s['input'] for s in a['samplers']} for a in gltf['animations']}
    fast = set().union(*(times[name] for name in names))
    assert not any(fast & used for name, used in times.items() if name not in names), 'key times shared with another clip'
    binary = 28 + size
    for index in fast:
        accessor = gltf['accessors'][index]
        view = gltf['bufferViews'][accessor['bufferView']]
        start = binary + view.get('byteOffset', 0) + accessor.get('byteOffset', 0)
        values = np.frombuffer(data, '<f4', accessor['count'], start) / factor
        struct.pack_into(f"<{accessor['count']}f", data, start, *values)
        accessor['min'], accessor['max'] = [float(values.min())], [float(values.max())]
    text = json.dumps(gltf, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    rest = bytes(data[20 + size:])
    path.write_bytes(struct.pack('<4sII', b'glTF', 2, 20 + len(text) + len(rest)) + struct.pack('<I4s', len(text), b'JSON') + text + rest)


def export(enemy_id, rig, mesh, sockets, shift):
    out = ROOT / f'assets/characters/enemy/{enemy_id}/model.glb'
    out.parent.mkdir(parents=True, exist_ok=True)
    rig['looping_clips'] = [name for name, _, loops, _ in CLIPS[enemy_id] if loops]
    for key, (bone, origin, axes) in sockets.items():
        rig[key] = socket_extras(bone, Vector(origin) + shift, axes)
    bpy.ops.object.select_all(action='DESELECT')
    rig.select_set(True)
    mesh.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(out), use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_frame_range=False, export_extras=True, export_yup=True)
    if enemy_id in FINE:
        quicken(out, *FINE[enemy_id])
    print('ENEMY_EXPORT', out)


def preview(rig, mesh, enemy_id, directory, columns=6):
    """One row per clip, columns frames each, seen from the front-left."""
    view = ENEMIES[enemy_id].get('preview', {})
    scene = bpy.context.scene
    enum(scene.render, 'engine', 'BLENDER_WORKBENCH')
    scene.display.shading.light = 'FLAT'
    scene.display.shading.color_type = 'TEXTURE'
    size = 320
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.world = bpy.data.worlds.new('PreviewWorld')
    scene.world.color = (.55, .6, .65)
    camera = bpy.data.objects.new('PreviewCamera', bpy.data.cameras.new('PreviewCamera'))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = view.get('scale', 1.6)
    direction = Vector(view.get('direction', (-.7, -1, .25))).normalized()
    camera.location = Vector(view.get('target', (0, .1, .4))) + direction * 5
    camera.rotation_euler = (-direction).to_track_quat('-Z', 'Y').to_euler()
    directory = Path(directory)
    directory.mkdir(parents=True, exist_ok=True)
    rows = []
    for name, frames, _, _ in CLIPS[enemy_id]:
        rig.animation_data.action = bpy.data.actions[name]
        row = []
        for k in range(columns):
            scene.frame_set(1 + round(frames * k / (columns - 1)))
            path = directory / f'_frame.png'
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            image = bpy.data.images.load(str(path))
            row.append(np.array(image.pixels[:]).reshape(size, size, 4))
            bpy.data.images.remove(image)
        rows.append(np.concatenate(row, axis=1))
    sheet = np.concatenate(rows[::-1], axis=0)  # Blender images start at the bottom row.
    image = bpy.data.images.new('sheet', sheet.shape[1], sheet.shape[0])
    image.pixels[:] = sheet.ravel()
    image.filepath_raw = str(directory / 'clips.png')
    image.file_format = 'PNG'
    image.save()
    print('PREVIEW', directory / 'clips.png', 'rows:', [name for name, *_ in CLIPS[enemy_id]])


def hold(rig, part, socket, shift):
    """Puts an exported part (its vertices in its own frame) back into the hand for the preview."""
    bone, origin, axes = socket
    x, y, z = (Vector(a) for a in axes)
    frame = Matrix((x, -z, y)).transposed().to_4x4()
    frame.translation = Vector(origin) + shift
    part.hide_render = False
    group = part.vertex_groups.new(name=bone)
    group.add(range(len(part.data.vertices)), 1, 'REPLACE')
    part.data.transform(frame)
    modifier = part.modifiers.new('Armature', 'ARMATURE')
    modifier.object = rig


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument('--id', required=True, choices=sorted(ENEMIES))
    parser.add_argument('--preview')
    parser.add_argument('--columns', type=int, default=6, help='frames per clip in the contact sheet')
    parser.add_argument('--no-export', action='store_true')
    parser.add_argument('--clips', nargs='*', help='build only these clips besides idle (with --no-export, for a look)')
    args = parser.parse_args(argv)
    spec = ENEMIES[args.id]
    if args.clips is not None:
        assert args.no_export, '--clips leaves clips out: only for a look'
        CLIPS[args.id] = [clip for clip in CLIPS[args.id] if clip[0] == 'idle' or clip[0] in args.clips]
    mesh = import_source(args.id)
    if 'clean' in spec:
        spec['clean'](mesh)
    else:
        remove_strays(mesh, spec)
    if 'even_sides' in spec:
        even_sides(mesh, spec)
    # Enemies without equipment (the wolf) have no sockets and export only their body.
    parts, sockets = [], {}
    if 'weapon' in spec:
        weapon, shield, sockets = split_equipment(mesh, spec)
        weapon.hide_render = shield.hide_render = True
        parts = [('weapon', weapon), ('shield', shield)]
    elif 'held' in spec:
        held = spec['held']
        weapon = library_part('weapon', held['id'], held)
        weapon.hide_render = True
        parts, sockets = [('weapon', weapon)], {'weapon_socket': (held['bone'], held['origin'], held['axes'])}
    if 'pitch' in spec:
        mesh.data.transform(Matrix.Rotation(spec['pitch'], 4, 'X'))
    shift = spec['settle'](mesh) if 'settle' in spec else center_on_feet(mesh, spec)
    rig = build_armature(spec['bones'], shift)
    skin(mesh, rig, spec, shift)
    if 'finish' in spec:
        spec['finish'](mesh)
    create_animations(rig, mesh, args.id)
    if not args.no_export:
        export(args.id, rig, mesh, sockets, shift)
        equipment = ROOT / 'assets/characters/enemy/equipment'
        for kind, part in parts:
            export_part(part, equipment / f'{kind}/{part.name}/model.glb')
        if 'weapon' in spec:
            for kind, entries in EQUIPMENT.items():
                for part_id, entry in entries.items():
                    export_part(library_part(kind, part_id, entry), equipment / f'{kind}/{part_id}/model.glb')
    if args.preview:
        for kind, part in parts:
            hold(rig, part, sockets[kind + '_socket'], shift)
        preview(rig, mesh, args.id, args.preview, args.columns)


if __name__ == '__main__':
    main()
