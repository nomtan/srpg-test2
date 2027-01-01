"""The orcs' faces: eyes, mouth and nostrils are taken off the texture for orc_face.gdshaderinc to draw them, and the tusks
become solid ones of their own. Skin, scars and all round about stay as painted.

The shader draws one face, with the eyes at EYE and the mouth at MOUTH about a middle. Every body says where its own are, and
the second UV set of its mesh takes each point of its face to the place in the drawn one:
    FACE + across * SCALE, up * SCALE    the face
    TUSK + round, up                     a tusk: -1 to 1 round it, 0 to 1 up it
    NOWHERE                              anything else
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from enemy_side_paint import _texels

FACE, TUSK, SCALE, NOWHERE = 160, 200, 50, (0, 20)
EYE, MOUTH, TUSK_X = (.0755, .028), -.0465, .0605


def onto_drawn(face, x, z):
    """Model to drawn face, for arrays. face: 'eye' (x, z), 'mouth' z, 'tusk' (x, z of its foot), 'middle' x."""
    size, low = face['eye'][0] / EYE[0], face['tusk'][0] / TUSK_X
    up = (z - face['eye'][1]) / size + EYE[1]
    # From below the eyes on, drawn together or apart so that the mouth comes where it is.
    share = np.clip((-.006 - up) / .030, 0, 1)
    share = share * share * (3 - 2 * share)
    off = MOUTH - ((face['mouth'] - face['eye'][1]) / size + EYE[1])
    across = x - face['middle']
    return across / size * (1 - share) + across / low * share, up + off * share


def drawn(x, z):
    """How far (0 to 1) a point of the drawn face belongs to what the shader draws."""
    q = np.abs(x)
    eye = np.hypot(q - EYE[0], z - EYE[1]) - .0395
    nose = np.hypot(q - .014, (z + .0015) * .75) - .0115
    lips = np.maximum(np.abs(q) - .0900, np.abs(z + .0545) - .0250)
    tusk = np.maximum(np.abs(q - TUSK_X) - .0190, np.abs(z + .0350) - .0270)
    return np.clip((.004 - np.minimum(np.minimum(eye, nose), np.minimum(lips, tusk))) / .005, 0, 1)


def _window(x, z):
    return (np.abs(x) < .128) & (z > -.100) & (z < .078)


def _terms(x, z, order):
    return np.stack([(x * 8) ** i * (z * 8) ** j for i in range(order + 1) for j in range(order + 1) if i + j <= order], -1)


def _fit(x, z, value, order, slack):
    """An even surface (or colour) through most of the values."""
    terms, power = _terms(x, z, order), np.ones(len(x))
    for _ in range(8):
        root = np.sqrt(power)[:, None]
        fit = np.linalg.lstsq(terms * root, value * root, rcond=None)[0]
        power = 1 / (1 + (np.linalg.norm(terms @ fit - value, axis=1) / slack) ** 2)
    return lambda x, z: _terms(x, z, order) @ fit


def draw_on(mesh, face):
    data = mesh.data
    size = face['eye'][0] / EYE[0]
    tree = BVHTree.FromPolygons([v.co for v in data.vertices], [p.vertices for p in data.polygons])
    seen = []
    for x in np.arange(-.14, .14, .004) * size + face['middle']:
        for z in np.arange(-.11, .09, .004) * size + face['eye'][1] - .028 * size:
            at = onto_drawn(face, x, z)
            if _window(*at) and drawn(*at) < .01:
                hit = tree.ray_cast(Vector((x, -1, z)), Vector((0, 1, 0)))[0]
                if hit is not None and hit.y < -.02:
                    seen.append((*at, hit.y))
    seen = np.array(seen)
    surface = _fit(seen[:, 0], seen[:, 1], seen[:, 2:], 5, .003)
    # The pits of the eyes and the mouth are filled, the tusks pressed in.
    co = np.array([v.co[:] for v in data.vertices])
    x, z = onto_drawn(face, co[:, 0], co[:, 2])
    even = surface(x, z)[:, 0]
    share = np.where(_window(x, z) & (np.abs(co[:, 1] - even) < .05) & (co[:, 1] < -.02), drawn(x, z), 0)
    co[:, 1] += (even - co[:, 1]) * share
    data.vertices.foreach_set('co', co.ravel())
    data.update()
    _skin_over(mesh, face, surface)
    layer = data.uv_layers.new(name='Drawn', do_init=False)
    for loop in layer.data:
        loop.uv = NOWHERE
    count = 0
    for polygon in data.polygons:
        p = co[list(polygon.vertices)]
        x, z = onto_drawn(face, p[:, 0], p[:, 2])
        if not _window(x, z).all() or np.abs(p[:, 1] - surface(x, z)[:, 0]).max() > .03 or polygon.normal.y > .2:
            continue
        count += 1
        for loop, u, v in zip(polygon.loop_indices, x, z):
            layer.data[loop].uv = (FACE + u * SCALE, v * SCALE)
    _tusks(data, face, surface)
    print('Face: evened', int((share > 0).sum()), 'vertices, drawn on', count, 'polygons')


def _skin_over(mesh, face, surface):
    """Paints even skin over what is to be drawn."""
    node = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE')
    w, h = node.image.size
    px = np.array(node.image.pixels[:]).reshape(h, w, -1)
    place, facing, used = _texels(mesh, w, h)
    rows = np.nonzero(used & (place[..., 1] < -.02) & (facing[..., 1] < .2))
    p = place[rows]
    x, z = onto_drawn(face, p[:, 0], p[:, 2])
    near = _window(x, z) & (np.abs(p[:, 1] - surface(x, z)[:, 0]) < .03)
    rows, x, z = tuple(r[near] for r in rows), x[near], z[near]
    color, share = px[rows][:, :3], drawn(x, z)
    clean = (share == 0) & (color[:, 1] > color[:, 0]) & (color[:, 1] > color[:, 2])
    middle = np.median(color[clean], axis=0)
    clean &= np.linalg.norm(color - middle, axis=1) < .13
    pick = np.nonzero(clean)[0][::max(int(clean.sum()) // 20000, 1)]
    skin = _fit(x[pick], z[pick], color[pick], 3, .03)(x, z)
    px[rows[0], rows[1], :3] = color + (np.clip(skin, 0, 1) - color) * share[:, None]
    made = bpy.data.images.new('orc', w, h, alpha=False)
    made.pixels[:] = px.ravel()
    made.file_format = 'PNG'
    made.pack()
    node.image = made


def _tusks(data, face, surface):
    size = face['tusk'][0] / TUSK_X
    bm = bmesh.new()
    bm.from_mesh(data)
    main, second = bm.loops.layers.uv[0], bm.loops.layers.uv['Drawn']
    around, rows = 18, 9
    for side in (-1, 1):
        x, z = side * face['tusk'][0] + face['middle'], face['tusk'][1]
        y = float(surface(*(np.array([v]) for v in onto_drawn(face, x, z)))[0, 0])
        rings = []
        for row in range(rows):
            t = row / (rows - 1)
            wide = (.0128 * (1 - t ** 1.7) + .0004) * size
            # Out of the lip, forward and up, the tip curling a little outward.
            at = Vector((x + side * .0035 * t * t * size, y + (.010 - .026 * math.sin(min(t * 2.6, 1.75))) * size, z + (-.006 + .042 * t) * size))
            rings.append([bm.verts.new(at + Vector((wide * math.sin(a), -wide * .85 * math.cos(a), 0))) for a in (math.tau * k / around for k in range(around))])
        for row in range(rows - 1):
            for k in range(around):
                n = (k + 1) % around
                made = bm.faces.new((rings[row][k], rings[row][n], rings[row + 1][n], rings[row + 1][k]))
                made.smooth = True
                for loop, (up, turn) in zip(made.loops, ((row, k), (row, k + 1), (row + 1, k + 1), (row + 1, k))):
                    loop[main].uv = (.5, .5)
                    loop[second].uv = (TUSK + math.sin(math.tau * turn / around), up / (rows - 1))
        cap = bm.faces.new(rings[-1])
        for loop in cap.loops:
            loop[main].uv, loop[second].uv = (.5, .5), (TUSK, 1)
    bm.to_mesh(data)
    bm.free()
    data.update()
