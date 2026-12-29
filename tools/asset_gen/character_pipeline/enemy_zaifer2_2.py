"""Zaifer's second form from the finer source: the skeleton and the skin's rules of --id zaifer2_2 and zaifer2_3 for
build_enemy.py.

Made from assets/characters/tripo/enemy/devil/0001_zaifer/2nd_model_2.glb (one closed mesh, 200,000 faces), and zaifer2_3 from
2nd_model_3.glb, the same shape in the same place brought down to 26,000 faces. The clips, the
height of the ground and the names of the bones are those of enemy_zaifer2.py, so that either model can stand in the scene.
"""
import bmesh
import numpy as np

import enemy_zaifer2
from enemy_zaifer2 import SIDES, islands, step, welded

# The points of the claw and of the scythe.
TIPS = {'Left': (.033, -.325, .0), 'Right': (-.145, -.30, .028)}

BONES = {
    'Root': ((0, -.08, .20), (0, -.08, .28), None, None),
    'Hips': ((0, -.08, .20), (0, -.08, .30), 'Root', .10),
    'Spine': ((0, -.08, .30), (0, -.09, .44), 'Hips', .10),
    'Chest': ((0, -.09, .44), (0, -.12, .70), 'Spine', .16),
    'Head': ((0, -.21, .66), (0, -.47, .66), 'Chest', .06),
    'Jaw': ((0, -.24, .47), (0, -.39, .32), 'Chest', .05),
    'Tail': ((0, .07, .20), (0, .21, .135), 'Hips', .04),
    'Tail1': ((0, .21, .135), (0, .34, .13), 'Tail', .03),
    'Tail2': ((0, .34, .13), (.03, .395, .29), 'Tail1', .02),
    'Tail3': ((.03, .395, .29), (0, .49, .50), 'Tail2', .01),
}
for side, x in SIDES:
    BONES.update({
        side + 'Shoulder': ((x * .16, -.15, .62), (x * .265, -.18, .57), 'Chest', .08),
        side + 'Arm': ((x * .265, -.18, .57), (x * .325, -.18, .44), side + 'Shoulder', .05),
        side + 'ForeArm': ((x * .325, -.18, .44), (x * .30, -.245, .21), side + 'Arm', .05),
        side + 'Hand': ((x * .30, -.245, .21), TIPS[side], side + 'ForeArm', .02),
    })


def clean_low(mesh):
    """2nd_model_3.glb: drops the shard that hangs in the air behind the back, and the normal map, which the game's flat
    material does not use."""
    co = np.array([v.co[:] for v in mesh.data.vertices])
    weld = welded(mesh)
    island = islands(mesh, weld)
    shards = [i for i in np.unique(island) if (co[island == i].min(0) > (0, .08, .45)).all() and (co[island == i].max(0) < (.04, .17, .52)).all()]
    assert len(shards) == 1, f'expected 1 shard, found {len(shards)}'
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(island == shards[0])[0]], context='VERTS')
    bm.to_mesh(mesh.data)
    bm.free()
    for material in mesh.data.materials:
        tree = material.node_tree
        for link in [link for link in tree.links if link.to_socket.name == 'Normal']:
            tree.links.remove(link)


def weights_low(mesh, co, names, w):
    """Its edges are 2.7 times as long, so evening out reaches as far in a seventh of the turns."""
    return weights(mesh, co, names, w, 1, 12)


def weights(mesh, co, names, w, turns=6, armpit_turns=90):
    """Bone does not bend: jaws, shoulder plates, forearms and scythe each move in one piece and only the flesh between gives.
    Under z .43 the arms stand clear of the body all round, but for the strings of sinew."""
    index = {name: k for k, name in enumerate(names)}
    x, y, z = co.T
    out_x = np.abs(x)
    w = np.zeros_like(w)

    def give(name, share):
        """name takes share of what the others had."""
        w[:] = w * (1 - share[:, None])
        w[:, index[name]] += share

    w[:, index['Hips']] = 1
    give('Spine', step(.27, .36, z))
    give('Chest', step(.38, .50, z))
    # The tail lies along the ground, then forks: one end goes up, the short one down.
    give('Tail', step(.06, .12, y) * np.where(y > .28, 1, 1 - step(.22, .27, z)))
    give('Tail1', step(.18, .24, y) * np.where(y > .28, 1, 1 - step(.22, .27, z)))
    give('Tail2', step(.31, .36, y))
    give('Tail3', step(.26, .32, z) * (y > .30))
    # The jaws. The corner of the mouth is a sheet of sinew that stretches between them. The horns beside the face on the
    # brow stay with the body.
    mouth = 1 - step(.095, .19, out_x)
    beside = step(.07, .11, out_x)
    give('Head', step(.55, .66, z + .25 * np.minimum(y + .34, 0)) * step(.20 + .07 * beside, .31 + .05 * beside, -y) * (1 - step(.13, .20, out_x)))
    give('Head', step(.30, .37, -y) * step(.50, .56, z) * (1 - step(.10, .16, out_x)))
    give('Jaw', (1 - step(.40, .54, z)) * step(.25, .33, -y) * mouth * (z > .22))
    for side, sign in SIDES:
        along = sign * x
        give(side + 'Shoulder', step(.185, .235, along) * step(.44, .50, z) * step(.03, .09, -y) * (y > -.345))
        # Claw and scythe reach in before the hips.
        clear = (along > .215) | (z < .32) & (along > .198) & (y < -.12) | (y < -.215) & (z < .32) & (along > .12) | (y < -.215) & (z < .2) & (along > 0) | (z < .13) & (along > .15) & (y < -.17)
        # The strings hang from the chest to the arm.
        string = (y < -.235) & (z > .31) & (z < .45) & (along < .245)
        clear = np.where(string, step(.17, .245, along), clear)
        joined = step(.42, .45, z)
        arm = (clear * (1 - joined) + step(.195, .245, along) * joined) * (1 - step(.465, .515, z)) * (y < -.05)
        give(side + 'Arm', arm)
        spikes = step(.36, .385, along) * (z < .575)
        give(side + 'ForeArm', np.maximum(clear * (1 - step(.41, .445, z)) * (y < -.05), spikes))
        if side == 'Right':
            give('RightHand', clear * (1 - step(.195, .225, z)) * (y < -.13))
    # Evened out along the surface; both sides of a seam of the texture stay the same.
    weld = welded(mesh, co)
    count = weld.max() + 1
    even = np.zeros((count, len(names)))
    even[weld] = w
    edges = weld[np.array([e.vertices[:] for e in mesh.data.edges])]
    a, b = np.concatenate([edges, edges[:, ::-1]]).T
    many = np.bincount(a, minlength=count)[:, None]
    # The armpits, where the arm goes over into the body within a few faces, give over a wider stretch.
    armpit = np.zeros(count)
    armpit[weld] = step(.13, .17, out_x) * (1 - step(.27, .32, out_x)) * step(.35, .39, z) * (1 - step(.48, .53, z)) * (y < -.05)
    for turn in range(armpit_turns):
        share = .5 * (np.ones(count) if turn < turns else armpit)[:, None]
        even = (1 - share) * even + share * np.stack([np.bincount(a, even[b, k], count) for k in range(len(names))], 1) / many
    # Four bones a vertex, as the GLB takes them.
    even[even < np.sort(even, axis=1)[:, -4:-3]] = 0
    return (even / even.sum(1, keepdims=True))[weld]


CLIPS = enemy_zaifer2.clips(BONES, TIPS)
