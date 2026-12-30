"""Rig and animate Hades, the black cat that goes with Allen, into a Godot-ready GLB.

The source (assets/characters/tripo/guardian/hades/model.glb, Tripo's own export with the mesh compression undone) is
read only. Tripo kept the pose of the design: one forepaw lifted, the head turned 41 degrees off the body. So the model
is thinned out, turned along its body, skinned as it stands and posed square on its four feet with the head straight;
that pose is made the rest pose and the clips are keyed from there. An open mouth and a tongue, which the painted face
does not have, are added as small meshes on bones of their own, shrunk out of sight until a clip wants them.

Tripo sank the eyes 4 cm deep, with black walls round them. A smooth sheet flush with the fur goes over each socket, and
the face as it is seen from the front is baked for it, taken apart into fur, eyeball and iris (hades_face.png), so that
hades.gdshader can lay any expression over it. A second UV set gives the place on the face. The result goes to
assets/characters/guardian/hades/; scripts/character/hades_cat.gd plays it.

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/build_hades.py -- [--preview <dir>] [--clips sit lick] [--no-export]

Blender metres, Z-up, the cat faces -Y and is 1 m tall. Turns are in armature axes: +X pitches the front of the body
down, +Z turns toward the cat's left (+X). Limbs by enemy_ik.py, the rest by build_enemy.py.
"""
import argparse
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_enemy as be  # noqa: E402
from enemy_ik import euler, solve, track, turn_between  # noqa: E402

SOURCE = be.ROOT / 'assets/characters/tripo/guardian/hades/model.glb'
OUT = be.ROOT / 'assets/characters/guardian/hades/model.glb'
FACES = 26000
# How far the body stands turned in the source, and the head on it (its place, yaw and roll).
BODY_YAW = math.radians(56.7585)
HEAD_AT, HEAD_YAW, HEAD_ROLL = Vector((.05, -.22, .52)), math.radians(41.13), math.radians(-6.41)
HEAD_STRAIGHT = Matrix.Rotation(HEAD_ROLL, 3, 'Y') @ Matrix.Rotation(-HEAD_YAW, 3, 'Z')
# Where that place of the head goes, with the middle of the face over the body.
HEAD_TO = Vector((.022, -.215, .52))

# In the source's pose: (head, tail, parent, radius).
BONES = {
    'Root': ((0, .05, 0), (0, .05, .15), None, None),
    'Hips': ((0, .27, .35), (0, .10, .35), 'Root', .11),
    'Spine': ((0, .10, .35), (0, -.05, .36), 'Hips', .11),
    'Chest': ((0, -.05, .36), (0, -.20, .38), 'Spine', .12),
    'Neck': ((0, -.16, .42), (.05, -.22, .51), 'Chest', .05),
    'Head': (tuple(HEAD_AT), (.05, -.22, .85), 'Neck', .2),
    'Tail': ((.03, .31, .45), (.045, .45, .475), 'Hips', .03),
    'Tail1': ((.045, .45, .475), (.06, .52, .60), 'Tail', .04),
    'Tail2': ((.06, .52, .60), (.055, .51, .73), 'Tail1', .04),
    'Tail3': ((.055, .51, .73), (.01, .44, .81), 'Tail2', .04),
    'Tail4': ((.01, .44, .81), (-.05, .38, .80), 'Tail3', .04),
    'LeftShoulder': ((.05, -.15, .42), (.11, -.18, .37), 'Chest', .04),
    'LeftArm': ((.11, -.18, .37), (.14, -.14, .22), 'LeftShoulder', .05),
    'LeftForeArm': ((.14, -.14, .22), (.148, -.205, .08), 'LeftArm', .04),
    'LeftHand': ((.148, -.205, .08), (.15, -.285, .02), 'LeftForeArm', .035),
    'RightShoulder': ((-.05, -.15, .42), (-.12, -.19, .37), 'Chest', .04),
    'RightArm': ((-.12, -.19, .37), (-.155, -.27, .255), 'RightShoulder', .05),
    'RightForeArm': ((-.155, -.27, .255), (-.09, -.395, .20), 'RightArm', .04),
    'RightHand': ((-.09, -.395, .20), (-.07, -.435, .13), 'RightForeArm', .035),
    'LeftUpLeg': ((.09, .25, .35), (.12, .24, .21), 'Hips', .06),
    'LeftLeg': ((.12, .24, .21), (.125, .335, .10), 'LeftUpLeg', .035),
    'LeftFoot': ((.125, .335, .10), (.134, .265, .02), 'LeftLeg', .035),
    'RightUpLeg': ((-.10, .20, .35), (-.15, .16, .21), 'Hips', .06),
    'RightLeg': ((-.15, .16, .21), (-.17, .25, .10), 'RightUpLeg', .035),
    'RightFoot': ((-.17, .25, .10), (-.195, .17, .02), 'RightLeg', .035),
}
# On the straightened head, from HEAD_AT.
FACE_BONES = {
    'LeftEar': ((.17, -.02, .33), (.205, -.02, .455)),
    'RightEar': ((-.215, -.02, .33), (-.25, -.02, .455)),
    'Mouth': ((-.032, -.225, .062), (-.032, -.225, .10)),
    'Tongue': ((-.032, -.215, .045), (-.032, -.215, .083)),
}
# On the face from HEAD_TO, seen from the front (x, z): what is baked, in pixels of this size.
FACE_LOW, FACE_HIGH, PIXEL = np.array((-.25, -.02)), np.array((.20, .25)), .0005
# The right eye, then the left: the middle of the socket, half its size, and the middle and half size of the iris.
EYES = [((-.146, .157), (.0635, .0580), (-.1315, .1500), (.0455, .0510)), ((.093, .160), (.0635, .0580), (.0835, .1510), (.0465, .0510))]
# How far the sheet reaches, in half sizes of the socket.
SHEET = 1.36
FEET = {'Left': (.13, .30), 'Right': (-.13, .30)}
HANDS = {'Left': (.115, -.215), 'Right': (-.115, -.215)}
SIDES = ('Left', 'Right')
FORE, HIND = ('LeftHand', 'RightHand'), ('LeftFoot', 'RightFoot')


def ramp(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


# --- Mesh and skin ----------------------------------------------------------------------------

def import_source():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    mesh = next(o for o in bpy.data.objects if o.type == 'MESH')
    mesh.data.transform(Matrix.Rotation(-BODY_YAW, 4, 'Z') @ mesh.matrix_world)
    mesh.matrix_world = Matrix.Identity(4)
    mesh.name = mesh.data.name = 'Hades'
    bpy.context.view_layer.objects.active = mesh
    # The export splits vertices along the seams of the texture; joined, the thinning does not open them.
    weld = mesh.modifiers.new('Weld', 'WELD')
    weld.merge_threshold = 1e-5
    bpy.ops.object.modifier_apply(modifier=weld.name)
    thin = mesh.modifiers.new('Thin', 'DECIMATE')
    thin.ratio = FACES / len(mesh.data.polygons)
    bpy.ops.object.modifier_apply(modifier=thin.name)
    print('Thinned to', len(mesh.data.polygons), 'faces')
    return mesh


def straight_head(co):
    """Points as they lie on the straightened head, from HEAD_AT."""
    return (co - np.array(HEAD_AT)) @ np.array(HEAD_STRAIGHT).T


def weights(_mesh, co, names, w):
    at = {n: k for k, n in enumerate(names)}

    def only(bones):
        kept = np.zeros_like(w)
        for bone in bones:
            kept[:, at[bone]] = w[:, at[bone]]
        total = kept.sum(1, keepdims=True)
        return np.where(total > 1e-9, kept / np.maximum(total, 1e-9), np.eye(len(names))[at[bones[0]]])

    x, y, z = co.T
    tail = [n for n in names if n.startswith('Tail')]
    trunk = [n for n in names if n not in tail and n != 'Head']
    body = only(trunk)
    # The tail from its root on, never the rump beside it.
    on_tail = np.maximum(ramp(y, .33, .40) * ramp(z, .40, .445), (y > .15) * ramp(z, .52, .56))[:, None]
    body = body * (1 - on_tail) + only(tail) * on_tail
    # The head is all that is over the collar.
    on_head = (ramp(z, .47, .53) * (1 - ramp(y, -.02, .05)))[:, None]
    row = np.eye(len(names))[at['Head']]
    return body * (1 - on_head) + row * on_head


def skin_ears(mesh):
    """The ears take over from the head toward their tips."""
    co = np.array([v.co[:] for v in mesh.data.vertices])
    p = co - np.array(HEAD_TO)
    head = mesh.vertex_groups['Head']
    for name in ('LeftEar', 'RightEar'):
        a, b = (np.array(q) for q in FACE_BONES[name])
        along = ramp((p - a) @ (b - a) / ((b - a) @ (b - a)), -.15, .45)
        near = 1 - ramp(np.abs(p[:, 0] - (a[0] + b[0]) / 2), .09, .13)
        share = along * near * (co[:, 1] < .1)
        group = mesh.vertex_groups.new(name=name)
        for i in np.nonzero(share > .01)[0]:
            group.add([int(i)], float(share[i]), 'REPLACE')
            head.add([int(i)], float(1 - share[i]), 'REPLACE')


def paint(name, size, colour_at):
    image = bpy.data.images.new(name, size, size)
    v, u = np.mgrid[0:size, 0:size] / (size - 1)
    px = np.ones((size, size, 4), np.float32)
    px[..., :3] = colour_at(u, v)
    image.pixels[:] = px.ravel()
    image.file_format = 'PNG'
    image.pack()
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    node = material.node_tree.nodes.new('ShaderNodeTexImage')
    node.image = image
    shader = next(n for n in material.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    material.node_tree.links.new(node.outputs['Color'], shader.inputs['Base Color'])
    return material


def layers(u, *painted):
    out = np.zeros((*u.shape, 3), np.float32)
    for colour, mask in painted:
        out[mask] = colour
    return out


# A part must not be called as a bone is: Godot would rename the bone.
def add_part(name, verts, faces, uvs, material, rig, bone):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    layer = data.uv_layers.new(name='UVMap')
    for loop in data.loops:
        layer.data[loop.index].uv = uvs[loop.vertex_index]
    data.materials.append(material)
    part = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(part)
    group = part.vertex_groups.new(name=bone)
    group.add(range(len(verts)), 1, 'REPLACE')
    part.parent = rig
    part.modifiers.new('Armature', 'ARMATURE').object = rig
    return part


def add_mouth(mesh, rig):
    """The open mouth lies on the face just under the painted lips, the tongue is a small tongue-shaped pad."""
    tree = BVHTree.FromPolygons([v.co for v in mesh.data.vertices], [p.vertices for p in mesh.data.polygons])
    middle = HEAD_TO + Vector((-.032, 0, .064))
    rings, sides = 6, 32
    verts, uvs = [], []

    def spot(px, pz):
        hit = tree.ray_cast(Vector((middle.x + px, -1, middle.z + pz)), Vector((0, 1, 0)))[0]
        verts.append((middle.x + px, hit.y - .004, middle.z + pz))
        uvs.append((.5 + px / .09, 1 + pz / .075))

    spot(0, -.030)
    for r in range(1, rings + 1):
        for s in range(sides):
            t = 2 * math.pi * s / sides
            px, up = math.cos(t), math.sin(t)
            # Wide and nearly flat on top, following the lips, round below.
            width = .043 * (1 - .22 * max(0, -up))
            pz = .024 * up + (-.007 * (1 - abs(px)) if up > 0 else 0) if up > 0 else .040 * up
            spot(px * width * r / rings, -.030 + pz * r / rings)
    faces = [(0, 1 + (s + 1) % sides, 1 + s) for s in range(sides)]
    for r in range(rings - 1):
        for s in range(sides):
            a, b = 1 + r * sides + s, 1 + r * sides + (s + 1) % sides
            faces.append((a, b, b + sides, a + sides))

    def inside(u, v):
        x, z = (u - .5) * .09, (v - 1) * .075
        edge = np.hypot(x / np.where(z > -.03, .043, .043 * (1 - .22 * np.clip((-.03 - z) / .04, 0, 1))), (z + .03) / np.where(z > -.03, .024, .040))
        tongue = np.hypot(x / .024, (z + .064) / .024) < 1
        fang = (np.abs(np.abs(x) - .021) < .0055 * np.clip((z + .032) / .016, 0, 1)) & (z > -.032)
        return layers(u, ((.36, .06, .10), u > -1), ((.89, .42, .47), tongue), ((.97, .95, .95), fang), ((.07, .03, .05), edge > .90))

    mouth = add_part('MouthMesh', verts, faces, uvs, paint('hades_mouth', 128, inside), rig, 'Mouth')
    # Outward is -Y.
    mouth.data.update()
    if mouth.data.polygons[0].normal.y > 0:
        mouth.data.flip_normals()

    verts, uvs, faces, long, round_ = [], [], [], 10, 12
    base = HEAD_TO + Vector((-.032, -.215, .045))
    for i in range(long + 1):
        t = i / long
        half = .021 * math.sqrt(max(1 - max(t - .55, 0) ** 2 / .45 ** 2, .0004))
        for k in range(round_):
            a = 2 * math.pi * k / round_
            verts.append(tuple(base + Vector((half * math.cos(a), -.068 * t, -.034 * t * t + half * .32 * math.sin(a)))))
            uvs.append((.5 + .5 * math.cos(a), t))
    for i in range(long):
        for k in range(round_):
            a, b = i * round_ + k, i * round_ + (k + 1) % round_
            faces.append((a, a + round_, b + round_, b))
    faces.append(tuple(long * round_ + k for k in range(round_)))
    tongue = add_part('TongueMesh', verts, faces, uvs, paint('hades_tongue', 32, lambda u, v: layers(
        u, ((.93, .47, .52), u > -1), ((.80, .32, .40), np.abs(u - .5) < .05), ((.70, .26, .34), np.abs(u - .5) > .46))), rig, 'Tongue')
    bpy.context.view_layer.objects.active = tongue
    tongue.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    tongue.select_set(False)
    return [mouth, tongue]


# --- The face -----------------------------------------------------------------------------------

def spread(colour, known):
    """Fills what is not known smoothly from what is around it: averaged down to a pixel and back up, then relaxed."""
    levels = [(colour * known[..., None], known.astype(np.float32))]
    while min(levels[-1][1].shape) > 2:
        c, w = levels[-1]
        c, w = (np.pad(a, [(0, a.shape[0] % 2), (0, a.shape[1] % 2)] + [(0, 0)] * (a.ndim - 2)) for a in (c, w))
        c, w = (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2] for a in (c, w))
        full = np.maximum(w, 1)
        levels.append((c / full[..., None], w / full))
    c, w = levels[-1]
    out = c / np.maximum(w, 1e-6)[..., None]
    for c, w in reversed(levels[:-1]):
        up = out.repeat(2, 0).repeat(2, 1)[:w.shape[0], :w.shape[1]]
        out = c + up * (1 - w)[..., None]
        for _ in range(60):
            e = np.pad(out, ((1, 1), (1, 1), (0, 0)), 'edge')
            out = c + (1 - w)[..., None] * (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:]) / 4
    return out


def blur(mask, by):
    out = mask.astype(np.float32)
    for _ in range(by):
        e = np.pad(out, 1, 'edge')
        out = (e[:-2, 1:-1] + e[2:, 1:-1] + e[1:-1, :-2] + e[1:-1, 2:] + 2 * out) / 6
    return out


def grow(mask, by):
    for k in range(by):
        e = np.pad(mask, 1)
        mask = e[1:-1, 1:-1] | e[:-2, 1:-1] | e[2:, 1:-1] | e[1:-1, :-2] | e[1:-1, 2:]
        if k % 2:
            mask |= e[:-2, :-2] | e[2:, 2:] | e[:-2, 2:] | e[2:, :-2]
    return mask


def hull(mask):
    """The convex hull of a mask, filled."""
    rows, cols = np.nonzero(mask)
    out = np.ones_like(mask)
    j, i = np.mgrid[0:mask.shape[0], 0:mask.shape[1]]
    for turn in np.linspace(0, 2 * np.pi, 90, endpoint=False):
        far = (cols * np.cos(turn) + rows * np.sin(turn)).max()
        out &= i * np.cos(turn) + j * np.sin(turn) <= far
    return out


def look_from_front(mesh):
    """Colour and depth of the face at every pixel, seen from the front."""
    data = mesh.data
    data.calc_loop_triangles()
    co = np.array([v.co[:] for v in data.vertices]) - np.array(HEAD_TO)
    corners = np.array([t.vertices[:] for t in data.loop_triangles])
    loops = np.array([t.loops[:] for t in data.loop_triangles])
    uv = np.array([entry.uv[:] for entry in data.uv_layers[0].data])
    image = next(n for n in data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE').image
    wide, high = image.size
    px = np.empty(wide * high * 4, np.float32)
    image.pixels.foreach_get(px)
    px = px.reshape(high, wide, 4)[..., :3]
    tree = BVHTree.FromPolygons(co.tolist(), corners.tolist())
    nx, nz = np.round((FACE_HIGH - FACE_LOW) / PIXEL).astype(int)
    xs, zs = FACE_LOW[0] + (np.arange(nx) + .5) * PIXEL, FACE_LOW[1] + (np.arange(nz) + .5) * PIXEL
    ahead = Vector((0, 1, 0))
    hits = [tree.ray_cast(Vector((x, -1, z)), ahead) for z in zs.tolist() for x in xs.tolist()]
    # Past the cheeks the corners of the picture are empty.
    empty = np.array([h[0] is None for h in hits])
    at, which = np.array([h[0][:] if h[0] else (0, 0, 0) for h in hits]), np.array([h[2] or 0 for h in hits])
    a, b, c = (co[corners[which, k]][:, [0, 2]] for k in range(3))
    p, u, v = at[:, [0, 2]] - a, b - a, c - a
    cross = u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    cross = np.where(np.abs(cross) < 1e-14, 1e-14, cross)
    s, t = (p[:, 0] * v[:, 1] - p[:, 1] * v[:, 0]) / cross, (u[:, 0] * p[:, 1] - u[:, 1] * p[:, 0]) / cross
    share = np.clip(np.stack([1 - s - t, s, t], 1), 0, 1)
    spot = (share[..., None] * uv[loops[which]]).sum(1) % 1 * (wide, high) - .5
    low = np.floor(spot).astype(int)
    f = spot - low
    texel = lambda i, j: px[(low[:, 1] + j) % high, (low[:, 0] + i) % wide]
    colour = ((texel(0, 0) * (1 - f[:, :1]) + texel(1, 0) * f[:, :1]) * (1 - f[:, 1:]) + (texel(0, 1) * (1 - f[:, :1]) + texel(1, 1) * f[:, :1]) * f[:, 1:])
    colour[empty] = np.median(colour[~empty], 0)
    return colour.reshape(nz, nx, 3).astype(np.float32), at[:, 1].reshape(nz, nx)


def add_face(mesh, rig):
    """The sheets over the sockets, and hades_face.png: from the top the fur alone, the eyeballs without the iris, the irises,
    and masks (red: eyeball with its rim, green: the opening between the lids, blue: iris)."""
    colour, depth = look_from_front(mesh)
    j, i = np.mgrid[0:colour.shape[0], 0:colour.shape[1]]
    x, z = FACE_LOW[0] + (i + .5) * PIXEL, FACE_LOW[1] + (j + .5) * PIXEL
    light = colour.max(2)
    ball, iris = colour.copy(), np.zeros_like(colour)
    covers, opening, irises = (np.zeros(light.shape, np.float32) for _ in range(3))
    marked = np.zeros(light.shape, bool)
    parts = []
    for number, ((ex, ez), (ew, eh), (ix, iz), (iw, ih)) in enumerate(EYES):
        u, v = (x - ex) / ew, (z - ez) / eh
        r = np.hypot(u, v)
        # The surface the fur would have here, from the fur round the socket; whiskers stand off it and fall out.
        terms = lambda u, v: np.stack([u ** a * v ** b for a in range(5) for b in range(5 - a)], -1)
        ring = (r > 1.08) & (r < 1.5) & (i % 3 == 0) & (j % 3 == 0)
        fit, good = terms(u[ring], v[ring]), np.ones(ring.sum(), bool)
        for _ in range(6):
            smooth = np.linalg.lstsq(fit[good], depth[ring][good], rcond=None)[0]
            good = np.abs(fit @ smooth - depth[ring]) < .004
        surface = terms(u, v) @ smooth
        # The socket, and the black painted round it.
        dark = blur((r < 1.42) & (((depth - surface > .005) & (r < 1.2)) | (light < .165)), 2) > .5
        dark = grow(dark, 5)
        marked |= dark
        covers = np.maximum(covers, blur(grow(dark, 2), 4) * (r < 1.5))
        red = colour[..., 0] - colour[..., 1]
        gap = hull((r < 1.05) & (dark | (r < .9)) & ((light > .36) | (red > .12)))
        opening = np.maximum(opening, blur(gap, 2))
        across = np.hypot((x - ix) / iw, (z - iz) / ih)
        irises = np.maximum(irises, np.clip((1 - across) * iw / PIXEL / 2 + .5, 0, 1))
        near = r < 1.6
        whole = spread(colour, gap & (across < .93) & ((red > .1) | (across < .78)))
        edge = np.clip((across - .90) / .08, 0, 1)[..., None]
        iris = np.where(near[..., None], whole * (1 - .82 * edge), iris)
        white = spread(colour, gap & (across > 1.04) & (light > .55) & (np.abs(red) < .12))
        ball = np.where((gap & near)[..., None], white, ball)
        # The sheet: rings of points from the middle out, on the fur at its edge.
        rings, sides = 14, 56
        verts, places = [], []
        for ring_at in range(rings + 1):
            for side in range(sides if ring_at else 1):
                turn, far = 2 * math.pi * side / sides, SHEET * ring_at / rings
                px, pz = ex + ew * far * math.cos(turn), ez + eh * far * math.sin(turn)
                y = float(terms(np.array((px - ex) / ew), np.array((pz - ez) / eh)) @ smooth)
                real = float(depth[int((pz - FACE_LOW[1]) / PIXEL), int((px - FACE_LOW[0]) / PIXEL)])
                if abs(real - y) < .006:
                    y += (real - y) * float(ramp(far, 1.1, 1.28))
                verts.append(tuple(HEAD_TO + Vector((px, y - .0012, pz))))
                places.append((px, pz))
        faces = [(0, 1 + side, 1 + (side + 1) % sides) for side in range(sides)]
        for k in range(rings - 1):
            for side in range(sides):
                a, b = 1 + k * sides + side, 1 + k * sides + (side + 1) % sides
                faces.append((a, a + sides, b + sides, b))
        inner = r < 1.25
        print('Eye %d: the socket was %.0f mm deep, the fur stands %.1f mm over its sheet at most' % (
            number + 1, 1000 * (depth - surface)[inner].max(), 1000 * np.percentile((surface - depth)[inner], 99.5)))
        parts.append((verts, faces, places))
    # The painted mouth goes too, for the drawn ones.
    lips = (np.abs(x + .0305) < .066) & (z < .0885) & (z > .035) & (light < .19)
    marked |= grow(lips, 7) & (z < .0885)
    fur = np.where(marked[..., None], spread(colour, ~grow(marked, 2)), colour)
    masks = np.stack([covers, opening, irises], -1)
    sheet = np.concatenate([masks, iris, ball, fur], 0)
    out = np.ones((*sheet.shape[:2], 4), np.float32)
    out[..., :3] = np.clip(sheet, 0, 1)
    image = bpy.data.images.new('hades_face', out.shape[1], out.shape[0])
    image.pixels.foreach_set(out.ravel())
    image.filepath_raw = str(OUT.parent / 'hades_face.png')
    image.file_format = 'PNG'
    image.save()

    verts, faces, places = [], [], []
    for v, f, at in parts:
        faces += [tuple(k + len(verts) for k in face) for face in f]
        verts += v
        places += at
    eyes = add_part('Eyes', verts, faces, [(0, 0)] * len(verts), mesh.data.materials[0], rig, 'Head')
    eyes.data.update()
    if eyes.data.polygons[0].normal.y > 0:
        eyes.data.flip_normals()
    mark_places(eyes, lambda points: True)
    mark_places(mesh, lambda points: all(p.y < -.06 and -.10 < p.z < .36 for p in points))
    return eyes


def mark_places(part, on_face):
    """The second UV set: 10 + the place on the face (x, z), 0 off it. Straight across every triangle, whatever its depth."""
    data = part.data
    layer = data.uv_layers.new(name='Face', do_init=False)
    for face in data.polygons:
        points = [data.vertices[data.loops[i].vertex_index].co - HEAD_TO for i in face.loop_indices]
        here = on_face(points)
        for i, p in zip(face.loop_indices, points):
            layer.data[i].uv = (10 + p.x, 10 + p.z) if here else (0, 0)


# --- Rest pose --------------------------------------------------------------------------------

def stand_square(rig, mesh):
    """Poses the source's skeleton on four square feet with the head straight and makes that the rest pose."""
    pose = {}
    for side in SIDES:
        for bone, (x, y), high in ((side + 'Foot', FEET[side], .10), (side + 'Hand', HANDS[side], .08)):
            head = Vector(BONES[bone][0])
            pose['foot.' + bone] = (x - head.x, y - head.y, high - head.z, 0)
    turned = solve(BONES, pose)
    # The lifted paw shows its sole to the side: it turns flat on the ground, toes ahead.
    arm = turned['RightArm'] @ turned['RightForeArm']
    turned['RightHand'] = arm.inverted() @ turn_between(Vector((-.06, -.8, -.49)), Vector((.80, .25, -.53)), Vector((0, -1, 0)), Vector((0, 0, -1)))
    be.apply_pose(rig, turned)
    bpy.context.view_layer.update()
    head = rig.pose.bones['Head']
    head.matrix = Matrix.Translation(HEAD_TO) @ HEAD_STRAIGHT.to_4x4() @ rig.data.bones['Head'].matrix_local.to_3x3().to_4x4()
    bpy.context.view_layer.update()
    bpy.context.view_layer.objects.active = mesh
    bpy.ops.object.modifier_apply(modifier='Armature')
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='POSE')
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (a, b) in FACE_BONES.items():
        bone = rig.data.edit_bones.new(name)
        bone.head, bone.tail, bone.roll = HEAD_TO + Vector(a), HEAD_TO + Vector(b), 0
        bone.parent = rig.data.edit_bones['Head']
    bpy.ops.object.mode_set(mode='OBJECT')
    mesh.modifiers.new('Armature', 'ARMATURE').object = rig
    low = min(v.co.z for v in mesh.data.vertices)
    print('Lowest point standing square: %.3f' % low)
    return {b.name: (tuple(b.head_local), tuple(b.tail_local), b.parent.name if b.parent else None, .05) for b in rig.data.bones}


# --- Poses ------------------------------------------------------------------------------------
# Channels as in enemy_ik.py, and 'open' / 'lick': how far the mouth is open and the tongue out (0 to 1), and 'tuck': the
# head moved off its place, drawn in between the shoulders where the back is steep.

def pose_of(**bones):
    pose = {'foot.' + foot: bones.pop(foot, (0, 0, 0, 0)) for foot in FORE + HIND}
    pose.update(bones)
    return pose


def step(phase, stride, lift, duty):
    phase %= 1
    if phase < duty:
        return (0, stride * (phase / duty - .5), 0, 0)
    t = (phase - duty) / (1 - duty)
    return (0, stride * (.5 - t * t * (3 - 2 * t)), lift * math.sin(math.pi * t), .8 * math.sin(math.pi * min(t * 1.15, 1)))


def gait(phase, beats, stride, lift, duty):
    return {'foot.' + foot: step(phase + beat, stride, lift, duty) for foot, beat in beats.items()}


def sway(p, wide, lag=.75):
    """The tail, each joint a little after the one before."""
    return {'Tail' + (str(k) if k else ''): (0, 0, wide * (.6 + .25 * k) * math.sin(p - lag * k)) for k in range(5)}


def add(pose, **more):
    out = dict(pose)
    for key, value in more.items():
        key = key.replace('__', '.')
        old = out.get(key, (0,) * len(value))
        out[key] = tuple(a + b for a, b in zip(old, value))
    return out


STAND = pose_of()
SIT = pose_of(tuck=(0, .055, -.035), loc=(0, .035, -.205), Hips=(-.52, 0, 0), Spine=(-.05, 0, 0), Chest=(.12, 0, 0), Neck=(.19, 0, 0), Head=(.24, 0, 0),
              LeftHand=(-.035, .05, 0, 0), RightHand=(.035, .05, 0, 0), LeftFoot=(.03, -.075, -.03, 0), RightFoot=(-.03, -.075, -.03, 0),
              Tail=(-.15, 0, -.5), Tail1=(0, 0, -.25), Tail2=(.1, 0, 0), Tail3=(.1, 0, 0))
# Flat on its belly, the forepaws out ahead and hanging a little: over the brow of whoever carries it.
LIE = pose_of(loc=(0, .02, -.155), Hips=(-.03, 0, 0), Chest=(.05, 0, 0), Neck=(-.03, 0, 0), Head=(.02, 0, 0),
              LeftHand=(.0, -.10, -.045, .35), RightHand=(-.0, -.10, -.045, .35), LeftFoot=(.045, -.10, -.045, 0), RightFoot=(-.045, -.10, -.045, 0),
              Tail=(-.35, 0, -.35), Tail1=(-.35, 0, -.2), Tail2=(-.1, 0, 0))


def breathe(base, frame, frames, deep=1., tail=.16):
    p = 2 * math.pi * frame / frames
    w = math.sin(p)
    pose = add(base, loc=(0, 0, -.003 * deep * (1 - math.cos(p))), Chest=(-.014 * deep * w, 0, 0), Neck=(.012 * w, 0, 0),
               Head=(-.012 * w, .02 * math.sin(p + .6), .03 * math.sin(p + 1)))
    pose = add(pose, **sway(p, tail))
    # One ear twitches, then the other.
    for ear, when, way in (('LeftEar', .30, -1), ('RightEar', .72, 1)):
        t = (frame / frames - when) * frames / 8
        if 0 < t < 1:
            pose[ear] = (0, way * .28 * math.sin(2 * math.pi * t) * math.sin(math.pi * t), 0)
    return pose


def walk(frame, frames):
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    pose = gait(phase, {'LeftFoot': 0, 'LeftHand': .75, 'RightFoot': .5, 'RightHand': .25}, .24, .06, .62)
    pose.update({'loc': (0, 0, -.012 + .006 * math.cos(2 * p)), 'Hips': (0, .04 * w, .05 * w), 'Spine': (0, 0, -.03 * w), 'Chest': (0, -.04 * w, -.04 * w),
                 'Neck': (.02 * math.cos(2 * p), 0, 0), 'Head': (.03 * math.cos(2 * p + .6), .02 * w, .02 * w)})
    pose.update(sway(p, .13))
    return pose


def run(frame, frames):
    """A springy trot on diagonal pairs, off the ground between them."""
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    pose = gait(phase, {'LeftFoot': 0, 'RightHand': .03, 'RightFoot': .5, 'LeftHand': .53}, .33, .09, .42)
    pose.update({'loc': (0, 0, -.006 + .022 * math.cos(2 * p - 1.4)), 'Hips': (.05, .03 * w, .05 * w), 'Chest': (0, -.03 * w, -.05 * w),
                 'Neck': (.05, 0, 0), 'Head': (-.04 + .05 * math.cos(2 * p - .6), 0, .02 * w), 'LeftEar': (-.15, 0, 0), 'RightEar': (-.15, 0, 0)})
    tail = sway(p, .10)
    return add({**pose, **tail}, Tail=(-.15, 0, 0), Tail1=(-.1 + .06 * math.sin(2 * p), 0, 0))


def dash(frame, frames):
    """Full gallop: the back folds as the hind paws come forward and stretches out as they push."""
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    pose = gait(phase, {'LeftFoot': .05, 'RightFoot': -.05, 'LeftHand': .57, 'RightHand': .47}, .38, .10, .36)
    pose.update({'loc': (0, 0, -.025 + .04 * math.sin(p + 2.4)), 'Hips': (.06 + .17 * w, 0, 0), 'Spine': (-.13 * w, 0, 0), 'Chest': (-.12 * w, 0, 0),
                 'Neck': (.14 + .03 * w, 0, 0), 'Head': (-.10 + .06 * math.sin(p - .5), 0, 0), 'LeftEar': (-.35, 0, 0), 'RightEar': (-.35, 0, 0),
                 'Tail': (-.45 - .10 * w, 0, 0), 'Tail1': (-.45 + .15 * math.sin(p - .8), 0, 0), 'Tail2': (-.35 + .18 * math.sin(p - 1.5), 0, 0),
                 'Tail3': (-.30 + .2 * math.sin(p - 2.2), 0, 0), 'Tail4': (-.35, 0, 0)})
    return pose


def meow(frame, frames):
    """A small breath, then the chin goes up and the mouth opens wide; a second, shorter one after it."""
    breath = pose_of(loc=(0, .008, -.012), Chest=(.03, 0, 0), Neck=(.08, 0, 0), Head=(.10, 0, 0))
    cry = pose_of(loc=(0, -.012, .006), Chest=(-.05, 0, 0), Neck=(-.12, 0, 0), Head=(-.20, .05, 0), open=(1.,), LeftEar=(-.2, 0, 0), RightEar=(-.2, 0, 0))
    short = pose_of(loc=(0, -.006, .003), Chest=(-.03, 0, 0), Neck=(-.07, 0, 0), Head=(-.12, -.06, 0), open=(.72,), LeftEar=(-.1, 0, 0), RightEar=(-.1, 0, 0))
    between = pose_of(Head=(-.02, 0, 0), open=(.0,))
    pose = track([(0, STAND), (8, breath), (14, cry, 'out'), (27, add(cry, open=(-.12,), Head=(-.03, 0, 0))), (33, between), (38, short, 'out'), (45, short), (51, between), (frames, STAND)], frame)
    if 14 <= frame <= 27 or 38 <= frame <= 45:
        pose = add(pose, open=(.07 * math.sin(frame * 2.1),), Head=(.008 * math.sin(frame * 2.1), 0, 0))
    return add(pose, **sway(2 * math.pi * frame / frames, .16))


SETTLE = 14  # frames to sit down in, and to get up


def seated(frame, frames, act):
    """From standing to sitting, act(frame - SETTLE) over the seat, and up again."""
    if frame < SETTLE:
        return track([(0, STAND), (SETTLE, SIT)], frame)
    if frame > frames - SETTLE:
        return track([(frames - SETTLE, SIT), (frames, STAND)], frame)
    return act(frame - SETTLE, frames - 2 * SETTLE)


def raise_paw(pose, bones, at, toes, sole):
    """Takes the right forepaw's wrist to a place, its toes and its sole pointing these ways."""
    pose['foot.RightHand'] = (*(Vector(at) - Vector(bones['RightHand'][0])), 0)
    pose['grip.RightHand'] = turn_between(Vector((0, -1, 0)), Vector((0, 0, -1)), Vector(toes), Vector(sole))
    pose['pole.RightHand'] = (-.7, .2, -1)


def grooming(bones):
    # The right cheek and the front of the mouth, seated.
    cheek = add(SIT, Head=(.10, -.20, -.12), Neck=(.03, 0, 0), Hips=(0, 0, .02), loc=(.012, 0, 0))
    cheek['RightEar'] = (-.25, 0, 0)
    rub = dict(cheek, Head=tuple(a + b for a, b in zip(cheek['Head'], (.07, .05, .05))))
    raise_paw(cheek, bones, (-.225, -.235, .53), (.25, .05, 1), (.6, .8, 0))
    raise_paw(rub, bones, (-.165, -.315, .455), (.45, -.05, 1), (.3, .9, .1))
    paw = add(SIT, Neck=(.10, 0, -.02), Head=(.16, 0, -.10), loc=(.010, 0, 0))
    raise_paw(paw, bones, (-.10, -.375, .385), (.25, -.05, 1), (.1, 1, .2))
    down = add(paw, Head=(.11, 0, 0))
    up = add(paw, Head=(-.07, 0, .02), lick=(1.,))

    def face(frame, frames):
        if frame <= 9:
            return track([(0, SIT), (9, cheek)], frame)
        if frame >= frames - 9:
            return track([(frames - 9, cheek), (frames, SIT)], frame)
        # Quick strokes, a breath in the middle.
        t = (frame - 9) / (frames - 18)
        stroke = .5 - .5 * math.cos(2 * math.pi * 7 * t)
        return add(track([(0, cheek), (1, rub, 'line')], stroke), Tail2=(0, 0, .12 * math.sin(6 * math.pi * t)))

    def licking(frame, frames):
        if frame <= 11:
            return track([(0, SIT), (11, down)], frame)
        if frame >= frames - 11:
            return track([(frames - 11, down), (frames, SIT)], frame)
        t = (frame - 11) / (frames - 22) * 5 % 1
        # The tongue comes out low on the paw and is drawn up over it.
        pose = track([(0, down), (.18, add(down, lick=(1.,)), 'out'), (.68, up), (.82, add(up, lick=(-1.,))), (1, down)], t) if frame < frames - 11 else down
        return add(pose, Tail1=(0, 0, .10 * math.sin(2 * math.pi * frame / (frames / 2))))

    return face, licking


def leap(frame, frames):
    crouch = pose_of(loc=(0, .02, -.09), Hips=(-.12, 0, 0), Neck=(.05, 0, 0), Head=(-.12, 0, 0), Tail=(-.2, 0, 0))
    out = pose_of(loc=(0, 0, .03), Hips=(-.16, 0, 0), Head=(.10, 0, 0), LeftHand=(0, -.13, .07, -.3), RightHand=(0, -.11, .06, -.3),
                  LeftFoot=(0, .13, .05, .7), RightFoot=(0, .15, .04, .7), Tail=(-.35, 0, 0), Tail1=(-.3, 0, 0))
    land = pose_of(loc=(0, 0, -.075), Hips=(.06, 0, 0), Neck=(.05, 0, 0), Head=(.03, 0, 0), Tail=(.15, 0, 0))
    return track([(0, STAND), (4, crouch, 'out'), (8, out, 'out'), (13, out), (17, land), (frames, STAND)], frame)


def clips(bones):
    face, licking = grooming(bones)
    return [
        ('idle', 90, True, lambda f, n: breathe(STAND, f, n)),
        ('walk', 22, True, walk),
        ('run', 14, True, run),
        ('dash', 12, True, dash),
        ('meow', 60, False, meow),
        ('scratch', 96, False, lambda f, n: seated(f, n, face)),
        ('lick', 128, False, lambda f, n: seated(f, n, licking)),
        ('sit', 90, True, lambda f, n: breathe(SIT, f, n, tail=.13)),
        ('lie', 90, True, lambda f, n: breathe(LIE, f, n, 1.3, .13)),
        ('leap', 22, False, leap),
    ]


def create_animations(rig, bones, made):
    scene = bpy.context.scene
    scene.render.fps = be.FPS
    rig.animation_data_create()
    for p in rig.pose.bones:
        p.rotation_mode = 'QUATERNION'
    for name, frames, _, pose_at in made:
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        for frame in range(frames + 1):
            pose = pose_at(frame, frames)
            shown = {'Mouth': pose.pop('open', (0,))[0], 'Tongue': pose.pop('lick', (0,))[0]}
            tuck = Vector(pose.pop('tuck', (0, 0, 0)))
            be.apply_pose(rig, solve(bones, pose))
            head = rig.pose.bones['Head']
            head.location = head.bone.matrix_local.to_3x3().inverted() @ tuck
            for bone, size in shown.items():
                size = min(max(size, .01), 1.1)
                p = rig.pose.bones[bone]
                # The mouth keeps to the curve of the face from the first; the tongue grows out of it.
                p.scale = (size ** .35 if size > .05 else size, size, 1 if bone == 'Mouth' and size > .05 else size)
                # Shut, it sinks into the head. Half open, the mouth's lower edge, made for the chin, has to come forward.
                back = .03 * (1 - min(size * 4, 1))
                if bone == 'Mouth':
                    back = -.014 * max(1 - size, 0) if size > .05 else .03
                p.location = p.bone.matrix_local.to_3x3().inverted() @ Vector((0, back, 0))
            for p in rig.pose.bones:
                p.keyframe_insert('rotation_quaternion', frame=frame + 1, group=p.name)
                p.keyframe_insert('location', frame=frame + 1, group=p.name)
                if p.name in shown:
                    p.keyframe_insert('scale', frame=frame + 1, group=p.name)
    rig.animation_data.action = bpy.data.actions['idle']
    scene.frame_set(1)
    print('Clips:', [(name, frames) for name, frames, *_ in made])


def export(rig, parts):
    OUT.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for part in [rig, *parts]:
        part.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.export_scene.gltf(
        filepath=str(OUT), use_selection=True, export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_frame_range=False, export_yup=True, export_image_format='AUTO')
    print('HADES_EXPORT', OUT)


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument('--preview')
    parser.add_argument('--clips', nargs='*', help='only these besides idle, with --no-export')
    parser.add_argument('--no-export', action='store_true')
    args = parser.parse_args(argv)
    assert args.no_export or not args.clips, '--clips leaves clips out: only for a look'
    mesh = import_source()
    rig = be.build_armature(BONES, Vector())
    be.skin(mesh, rig, {'bones': BONES, 'weights': weights, 'skin_smooth': lambda p: .025}, Vector())
    bones = stand_square(rig, mesh)
    skin_ears(mesh)
    parts = [mesh, add_face(mesh, rig), *add_mouth(mesh, rig)]
    made = [clip for clip in clips(bones) if not args.clips or clip[0] in ['idle', *args.clips]]
    create_animations(rig, bones, made)
    if not args.no_export:
        export(rig, parts)
    if args.preview:
        be.ENEMIES['hades'] = {'preview': {'scale': 1.45, 'target': (0, .03, .47), 'direction': (-.75, -1, .22)}}
        be.CLIPS['hades'] = made
        be.preview(rig, mesh, 'hades', args.preview, 8)


if __name__ == '__main__':
    main()
