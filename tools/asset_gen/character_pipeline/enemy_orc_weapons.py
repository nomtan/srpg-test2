"""The orcs' weapons for build_enemy.py: skull staff, stone hammer, wooden club and battle axe, each in the one grip frame, so
that any orc can hold any of them (enemy_orc.py).

The staff comes from assets/characters/tripo/enemy/orc_mage/staff_model.glb, the others from .../orc_weapon/<name>.glb.
prepare_*() stands the source upright on the origin, its front (skull, face of the hammer, big blade of the axe) along -Y.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

from enemy_side_paint import ink_off

STAFF_FACES, WEAPON_FACES = 14000, 9000


def lighten(mesh, faces):
    """Fewer faces; the vertices Tripo doubles along the seams of the texture are joined first, or the seams would open."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(mesh.data)
    bm.free()
    if mesh.data.has_custom_normals:
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    before = len(mesh.data.polygons)
    modifier = mesh.modifiers.new('Lighten', 'DECIMATE')
    modifier.ratio = faces / before
    data = bpy.data.meshes.new_from_object(mesh.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.modifiers.clear()
    mesh.data = data
    data.name = mesh.name
    print('Lightened', before, '->', len(data.polygons), 'faces')


STAFF_HOLLOWS = [(-.055, .838, .019, 0), (.0033, .838, .019, 0), (-.025, .818, .010, 0)]




def _hollows(p, n, hollows):
    return np.any([(np.hypot(p[:, 0] - x, p[:, 2] - z) < radius) & (p[:, 1] < far) & (n[:, 1] < .2) for x, z, radius, far in hollows], axis=0)


def _staff_paint(p, n):
    return {'keep': _hollows(p, n, STAFF_HOLLOWS), 'force': (p[:, 2] > .52) & (p[:, 2] < .545),
            'bone': (np.abs(p[:, 0] + .026) < .066) & (p[:, 2] > .76) & (p[:, 2] < .93)}


def prepare_staff(mesh):
    """Stands the staff upright on the origin, the skull looking along -Y; the source leans as the drawing does."""
    lighten(mesh, STAFF_FACES)
    mesh.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'Z'))
    co = np.array([v.co[:] for v in mesh.data.vertices])
    rows = [co[(co[:, 2] > z) & (co[:, 2] < z + .04)] for z in (.10, .14, .18, .22, .26, .30, .34)]
    middle = np.array([(r.min(0) + r.max(0)) / 2 for r in rows])
    centre = middle.mean(0)
    axis = np.linalg.svd(middle - centre)[2][0]
    axis = Vector(axis if axis[2] > 0 else -axis)
    mesh.data.transform(axis.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4() @ Matrix.Translation(-Vector(centre)))
    low = min(v.co.z for v in mesh.data.vertices)
    mesh.data.transform(Matrix.Translation((0, 0, -low)))
    _patch_shaft(mesh)
    ink_off(mesh, _staff_paint, side=.70)
    print('Staff: leaned', round(math.degrees(axis.angle(Vector((0, 0, 1)))), 1), 'degrees, height', round(max(v.co.z for v in mesh.data.vertices), 3))


def _patch_shaft(mesh):
    """What the drawing's fist and cloak left on the shaft: bumps are pressed back into it, red spots take the brown of the
    wood beside them."""
    pressed = 0
    for v in mesh.data.vertices:
        far = math.hypot(v.co.x, v.co.y)
        if .10 < v.co.z < .50 and far > .024:
            v.co.x, v.co.y = v.co.x * .022 / far, v.co.y * .022 / far
            pressed += 1
        elif .50 <= v.co.z < .57 and abs(v.co.x) < .03 and abs(v.co.y) > .024:
            v.co.y = math.copysign(.022, v.co.y)
            pressed += 1
    image = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE').image
    w, h = image.size
    px = np.array(image.pixels[:]).reshape(h, w, -1)[..., :3]
    uv = mesh.data.uv_layers.active.data
    brown, spots = None, []
    for face in mesh.data.polygons:
        if not .08 < face.center.z < .36:
            continue
        at = np.mean([uv[i].uv[:] for i in face.loop_indices], axis=0)
        r, g, b = px[min(int(at[1] * h), h - 1), min(int(at[0] * w), w - 1)]
        if r - g > .13 and b >= g or r > .25 and r - g < .03:
            spots.append(face)
        elif brown is None and .3 < r < .45 and g > b and r - g < .1:
            brown = at
    for face in spots:
        for i in face.loop_indices:
            uv[i].uv = brown
    print('Staff: pressed', pressed, 'vertices, patched', len(spots), 'faces')


def _upright(mesh, lows, turn=0.):
    """Turns the handle, measured at the heights lows, upright over the origin."""
    lighten(mesh, WEAPON_FACES)
    mesh.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'Z'))
    for _ in range(2):
        co = np.array([v.co[:] for v in mesh.data.vertices])
        rows = [co[(co[:, 2] > z) & (co[:, 2] < z + .03)] for z in lows]
        middle = np.array([(r.min(0) + r.max(0)) / 2 for r in rows])
        centre = middle.mean(0)
        axis = np.linalg.svd(middle - centre)[2][0]
        axis = Vector(axis if axis[2] > 0 else -axis)
        mesh.data.transform(axis.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4() @ Matrix.Translation(-Vector(centre)))
        mesh.data.transform(Matrix.Translation((0, 0, -min(v.co.z for v in mesh.data.vertices))))
    mesh.data.transform(Matrix.Rotation(turn, 4, 'Z'))


def _thin(mesh, low, high, radius, soft=.05):
    """Draws the handle in to radius from low to high, easing out over soft: the orcs' fists are small."""
    for v in mesh.data.vertices:
        share = min(max((v.co.z - low + soft) / soft, 0), 1) * min(max((high + soft - v.co.z) / soft, 0), 1)
        share = share * share * (3 - 2 * share)
        far = math.hypot(v.co.x, v.co.y)
        if share > 0 and far > radius:
            to = 1 + (radius / far - 1) * share
            v.co.x, v.co.y = v.co.x * to, v.co.y * to


def prepare_hammer(mesh):
    _upright(mesh, (.06, .12, .18, .24, .30, .36, .42), math.pi / 2)
    _thin(mesh, 0, .36, .029)


def prepare_club(mesh):
    _upright(mesh, (.10, .14, .18, .22, .26, .30), math.pi / 2)
    _thin(mesh, .06, .33, .031)


def prepare_axe(mesh):
    _upright(mesh, (.06, .12, .18, .24, .30, .36, .42, .48), math.pi / 2)
    _thin(mesh, 0, .44, .028)
    # Here the sides are what the drawing did not show: the handle's, and the edges of the blades.
    ink_off(mesh, side=.75, full=.5)


SOURCE = 'assets/characters/tripo/enemy/'
# grip: where along it the fist closes, before it takes its size.
WEAPONS = {
    'staff': {'id': 'orc_staff', 'source': SOURCE + 'orc_mage/staff_model.glb', 'grip': .446, 'scale': 1.08, 'prepare': prepare_staff},
    'hammer': {'id': 'orc_hammer', 'source': SOURCE + 'orc_weapon/hammer.glb', 'grip': .17, 'scale': .70, 'prepare': prepare_hammer},
    'club': {'id': 'orc_club', 'source': SOURCE + 'orc_weapon/club.glb', 'grip': .19, 'scale': .66, 'prepare': prepare_club},
    'axe': {'id': 'orc_axe', 'source': SOURCE + 'orc_weapon/axe.glb', 'grip': .20, 'scale': .70, 'prepare': prepare_axe},
}
