"""Prototype: the 002 base bodies (male / female) rebuilt from Tripo's split models, with the face of
tripo/base/standard_male/002/face.glb.

Sources (never overwritten):
  assets/characters/tripo/base/standard_{male,female}/002/model.glb   split base bodies (21 / 16 parts)
  assets/characters/tripo/base/standard_male/002/face.glb             a Tripo head; its face shape is used
Outputs (prototype, outside the v2 assets): artifacts/character_v2/base002/<sex>/{body,head}.glb, report.json

Geometry only: no texture yet (paint comes later). Tripo's part index is kept as the face attribute
`tripo_part` (for skin masks and weight seeds later).

Steps per sex:
  1. join the parts and weld them (Tripo's cuts share their vertices exactly), fill the few small holes;
  2. decimate (collapse, symmetric in x) to TARGET_FACES;
  3. pull the face (in front of the ears, chin to brow) onto face.glb's face, scaled and placed by the
     chin and the nose tip. The displacement is smoothed over the mesh, so the low-poly target's facets
     do not show and Tripo's surface keeps its flow;
  4. cut at the profile's neck height, both loops snapped onto one circle (build_v2_parts.snap_neck);
  5. carve the eye cavities (v2_eyes.carve_eye: lid edge, closed floor), geometry only.

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/proto_base002.py -- [male] [female]
"""
import json
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_v2_parts as v2  # noqa: E402
import v2_eyes  # noqa: E402

ROOT = v2.ROOT
SRC = ROOT / 'assets/characters/tripo/base'
FACE_SOURCE = SRC / 'standard_male/002/face.glb'
FACE_PARTS = ('tripo_part_2',)     # the face (with the ears); tripo_part_3 is the neck, tripo_part_0 the hair
OUT = ROOT / 'artifacts/character_v2/base002'
TARGET_FACES = {'body': 50000, 'head': 14000}
NECK_Z = v2.NECK_CUT_Z
# Where the face is pulled onto face.glb (Blender axes, faces -Y): weights fade in over these bands.
FACE_REGION = {
    'z_low': (.86, .872),         # the jaw's underside fades in above the neck (the neck stays Tripo's)
    'z_high': (.945, .932),       # full up to the brows, none from .945 (the forehead stays Tripo's)
    'y_back': (.004, -.008),      # behind the ears' front none, full in front of y -0.008
    'reject': .012,               # target farther than this: not this surface
    'edge': .0015,                # nearest point this close to face.glb's open border: not trusted
}
# The female 001 face's eye (same opening, so the shared plate and eye textures fit), the part rebuilt round
# it tighter: this face's brow ridge is steeper than the quadratic skin fit reaches.
SMOOTH = 120                      # smoothing passes over the displacement (full resolution: ~0.5 mm edges)
EYE_SPEC = dict(v2_eyes.FACES['human_female_001'], delete_r=(1.2, 1.3))


def log(*args):
    print('[base002]', *args, flush=True)


def smoothstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# --- 1. join and weld -------------------------------------------------------------------------------

def import_joined(path, name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    parts = [o for o in bpy.data.objects if o.type == 'MESH']
    bm = bmesh.new()
    layer = bm.faces.layers.int.new('tripo_part')
    for o in sorted(parts, key=lambda o: int(o.name.split('_')[-1].split('.')[0])):
        index = int(o.name.split('_')[-1].split('.')[0])
        data = o.data.copy()
        data.transform(o.matrix_world)
        start = len(bm.faces)
        bm.from_mesh(data)
        bm.faces.ensure_lookup_table()
        for f in bm.faces[start:]:
            f[layer] = index
        bpy.data.meshes.remove(data)
    before = len(bm.verts)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    holes = [e for e in bm.edges if e.is_boundary]
    if holes:
        bmesh.ops.holes_fill(bm, edges=holes, sides=0)
    left = sum(1 for e in bm.edges if e.is_boundary)
    for o in parts:
        bpy.data.objects.remove(o)
    data = bpy.data.meshes.new(name)
    bm.to_mesh(data)
    bm.free()
    # Tripo's custom normals belong to its own surface; after the face is moved and the mesh decimated they
    # shade as dark / bright dots. Plain smooth shading from the geometry instead.
    if 'custom_normal' in data.attributes:
        data.attributes.remove(data.attributes['custom_normal'])
    data.shade_smooth()
    data.materials.append(skin_material())
    obj = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(obj)
    log(f'{name}: {len(parts)} parts, {before} -> {len(data.vertices)} vertices welded, '
        f'{len(holes)} hole edges filled, {left} left open, {len(data.polygons)} faces')
    return obj


# The unpainted skin: character_toon.gdshader's skin_reference (sRGB 0.96, 0.83, 0.71) in Blender's linear colour,
# so in Godot the standard skin and the skin recolor's reference are the same tone.
SKIN_LINEAR = (.913, .651, .462, 1)


def skin_material():
    m = bpy.data.materials.get('skin') or bpy.data.materials.new('skin')
    m.diffuse_color = SKIN_LINEAR
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = SKIN_LINEAR
    bsdf.inputs['Roughness'].default_value = .8
    # carve_eye's Triangles read an image node only in make_eyes' paint path, which is not used here.
    return m


def flatten_cut(obj, z):
    """Puts the cut's boundary vertices back on the cut plane after decimation."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    n = 0
    for e in bm.edges:
        if e.is_boundary:
            for v in e.verts:
                if abs(v.co.z - z) < .004 and v.co.z != z:
                    v.co.z = z
                    n += 1
    bm.to_mesh(obj.data)
    bm.free()
    return n


def fill_small_holes(obj, z_cut):
    """Holes other than the neck cut (decimation can open one where Tripo's waistband shells overlap):
    filled; edges with more than two faces are dissolved with their faces' smallest neighbours."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bad = [e for e in bm.edges if len(e.link_faces) > 2]
    if bad:
        # Every face round the bad edges (and their first ring) goes; the hole left is filled below.
        doomed = {f for e in bad for v in e.verts for f in v.link_faces}
        bmesh.ops.delete(bm, geom=list(doomed), context='FACES')
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    holes = [e for e in bm.edges if e.is_boundary and not all(abs(v.co.z - z_cut) < 1e-6 for v in e.verts)]
    if holes:
        bmesh.ops.holes_fill(bm, edges=holes, sides=0)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    left = sum(1 for e in bm.edges if (e.is_boundary or len(e.link_faces) > 2)
               and not all(abs(v.co.z - z_cut) < 1e-6 for v in e.verts))
    bm.to_mesh(obj.data)
    bm.free()
    log(f'{obj.name}: {len(bad)} non-manifold edges, {len(holes)} hole edges filled, {left} left')


def decimate(obj, target):
    ratio = min(1.0, target / len(obj.data.polygons))
    mod = obj.modifiers.new('decimate', 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = ratio
    mod.use_symmetry = True
    mod.symmetry_axis = 'X'
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    log(f'{obj.name}: decimated by {ratio:.3f} to {len(obj.data.polygons)} faces')


def vertex_co(obj):
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get('co', co)
    return co.reshape(-1, 3)


def set_co(obj, co):
    obj.data.vertices.foreach_set('co', co.ravel())
    obj.data.update()


# --- landmarks -----------------------------------------------------------------------------------

def landmarks(co, chin_above, band):
    """The chin (the midline point furthest out down-and-forward, the corner of the profile under the
    mouth) and the nose tip (the front-most midline point a little above the chin)."""
    mid = np.abs(co[:, 0]) < band
    front = mid & (co[:, 2] > chin_above)
    chin = co[front][np.argmax(-co[front, 1] - co[front, 2])]
    nose_zone = mid & (co[:, 2] > chin[2]) & (co[:, 2] < chin[2] + (co[:, 2].max() - chin[2]) * .45)
    nose = co[nose_zone][np.argmin(co[nose_zone, 1])]
    return chin, nose


# --- 3. the face of face.glb ----------------------------------------------------------------------

def face_target(chin, nose):
    """face.glb's face + neck, subdivided (smooth), scaled and moved so its chin and nose tip land on the
    body's (scale: chin-to-nose height; the chin's x on the midline)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(FACE_SOURCE))
    new = [o for o in bpy.data.objects if o not in before]
    keep = [o for o in new if o.type == 'MESH' and o.name.split('.')[0] in FACE_PARTS]
    face = next(o for o in keep if o.name.startswith(FACE_PARTS[0]))
    bm = bmesh.new()
    for o in keep:
        data = o.data.copy()
        data.transform(o.matrix_world)
        bm.from_mesh(data)
        bpy.data.meshes.remove(data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    fco = np.array([v.co[:] for v in bm.verts])
    face_co = vertex_co(face) @ np.array(face.matrix_world)[:3, :3].T + np.array(face.matrix_world)[:3, 3]
    fchin, fnose = landmarks(face_co, face_co[:, 2].min() - 1, .01)
    scale = (nose[2] - chin[2]) / (fnose[2] - fchin[2])
    offset = chin - scale * fchin
    offset[0] = 0.0
    m = Matrix.Translation(Vector(offset)) @ Matrix.Scale(scale, 4)
    bm.transform(m)
    for o in new:
        bpy.data.objects.remove(o)
    # Smooth subdivision of the low-poly target (its facets would print onto the face otherwise).
    for _ in range(2):
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=1, use_grid_fill=True, smooth=1.0)
    border = []
    for e in bm.edges:
        if e.is_boundary:
            a, b = (np.array(v.co[:]) for v in e.verts)
            for t in np.linspace(0, 1, 6):
                border.append(a + (b - a) * t)
    tree = BVHTree.FromBMesh(bm)
    kd = KDTree(len(border))
    for i, p in enumerate(border):
        kd.insert(p, i)
    kd.balance()
    log(f'face.glb: chin {np.round(fchin, 4)} nose {np.round(fnose, 4)} -> scale {scale:.4f}, offset {np.round(offset, 4)}')
    data = bpy.data.meshes.new('face_target')
    bm.to_mesh(data)
    bm.free()
    return tree, kd, {'scale': round(float(scale), 5), 'offset': [round(float(v), 5) for v in offset],
                      'source_chin': [round(float(v), 4) for v in fchin], 'source_nose': [round(float(v), 4) for v in fnose]}, data


def edges_of(obj):
    e = np.empty(len(obj.data.edges) * 2, np.int64)
    obj.data.edges.foreach_get('vertices', e)
    return e.reshape(-1, 2)


def smooth_field(field, edges, movable, iterations):
    n = len(field)
    deg = np.zeros(n)
    np.add.at(deg, edges[:, 0], 1)
    np.add.at(deg, edges[:, 1], 1)
    for _ in range(iterations):
        acc = np.zeros_like(field)
        np.add.at(acc, edges[:, 0], field[edges[:, 1]])
        np.add.at(acc, edges[:, 1], field[edges[:, 0]])
        avg = acc / np.maximum(deg, 1)[:, None]
        field[movable] = avg[movable]
    return field


def pull_face(obj, ear_parts):
    co = vertex_co(obj)
    chin, nose = landmarks(co[co[:, 2] > NECK_Z], NECK_Z, .004)
    log(f'{obj.name}: chin {np.round(chin, 4)} nose {np.round(nose, 4)}')
    tree, border, fit, target_data = face_target(chin, nose)
    r = FACE_REGION
    w = (smoothstep(co[:, 2], *r['z_low']) * smoothstep(co[:, 2], *r['z_high'])
         * smoothstep(co[:, 1], *r['y_back']))
    # The ears stay Tripo's: none on them, fading in over 6 mm from them.
    ears = ear_vertices(obj, ear_parts, co)
    if ears.any():
        kd = KDTree(int(ears.sum()))
        for i, p in enumerate(co[ears]):
            kd.insert(p, i)
        kd.balance()
        for i in np.nonzero(w > 0)[0]:
            w[i] *= smoothstep(kd.find(co[i])[2], .0, .006)
    region = w > 0
    disp = np.zeros_like(co)
    known = np.zeros(len(co), bool)
    for i in np.nonzero(region)[0]:
        p, _, _, d = tree.find_nearest(Vector(co[i]))
        if p is None or d > r['reject'] or border.find(p)[2] < r['edge']:
            continue
        disp[i] = np.array(p) - co[i]
        known[i] = True
    edges = edges_of(obj)
    # Fill the untrusted points of the region from their neighbours, then smooth the whole field a little.
    grow = region & ~known
    disp = smooth_field(disp, edges, grow, 200)
    disp = smooth_field(disp, edges, region, SMOOTH)
    moved = w[:, None] * disp
    set_co(obj, co + moved)
    size = np.linalg.norm(moved, axis=1)
    log(f'{obj.name}: face pulled on {int(region.sum())} vertices ({int(known.sum())} with a target), '
        f'mean {size[region].mean() * 1000:.2f} mm, max {size.max() * 1000:.2f} mm')
    bpy.data.meshes.remove(target_data)
    fit.update(chin=[round(float(v), 4) for v in chin], nose=[round(float(v), 4) for v in nose],
               moved_max_mm=round(float(size.max() * 1000), 2), moved_mean_mm=round(float(size[region].mean() * 1000), 2))
    return fit


def ear_vertices(obj, ear_parts, co):
    ears = np.zeros(len(co), bool)
    if ear_parts:
        part = np.empty(len(obj.data.polygons), np.int64)
        obj.data.attributes['tripo_part'].data.foreach_get('value', part)
        for poly, p in zip(obj.data.polygons, part):
            if p in ear_parts:
                ears[list(poly.vertices)] = True
    else:
        # One head part: the ears are what sticks out sideways behind the cheek.
        ears = (np.abs(co[:, 0]) > .043) & (co[:, 1] > -.012) & (co[:, 2] > .88) & (co[:, 2] < .95)
    return ears


# --- 5. the eyes ----------------------------------------------------------------------------------

def carve_eyes(head, centre):
    spec = dict(EYE_SPEC, centre=centre)
    k = spec.get('opening_scale', 1.0)
    v2_eyes.OPENING.update(a=v2_eyes.BASE_OPENING['a'] * k, b=v2_eyes.BASE_OPENING['b'] * k)
    try:
        bm = bmesh.new()
        bm.from_mesh(head.data)
        co = np.array([v.co[:] for v in bm.verts])
        tree = BVHTree.FromBMesh(bm)
        hidden = v2_eyes.face_visibility(bm, tree)
        layer = bm.faces.layers.int.new('eye_hidden')
        visible = np.zeros(len(bm.verts), bool)
        for f, h in zip(bm.faces, hidden):
            f[layer] = int(h)
            if not h:
                for v in f.verts:
                    visible[v.index] = True
        bm.to_mesh(head.data)
        bm.free()
        head.data.materials.append(eye_material())
        out = {}
        for slot, (side, sign) in enumerate((('left', 1), ('right', -1))):
            frame, coeff, used = v2_eyes.place_frame(co, visible, tree, spec, sign)
            result = v2_eyes.carve_eye(head, frame, coeff, slot + 1, spec['delete_r'], 1, slot,
                                       lambda f: v2_eyes.fit_skin(f, co, visible)[0], spec.get('layout_scale', 1.0))
            out[side] = {'centre': [round(float(v), 5) for v in frame.o], 'normal': [round(float(v), 4) for v in frame.en],
                         'plate_depth': round(-result['plate_w'], 5)}
            log(f'eye {side}: centre {np.round(frame.o, 4)} normal {np.round(frame.en, 3)}')
        relax_eye_borders(head)
        ids = np.empty(len(head.data.vertices), np.int64)
        head.data.attributes['eye_vert'].data.foreach_get('value', ids)
        despike(head, NECK_Z, .3, 6, 0.0, hold=(ids > 0) & (((ids - 1) % 10000) >= 100))
        for name in ('eye_hidden', 'eye_patch', 'eye_vert'):
            if name in head.data.attributes:
                head.data.attributes.remove(head.data.attributes[name])
        out['opening'] = dict(v2_eyes.OPENING)
        return out
    finally:
        v2_eyes.OPENING.update(v2_eyes.BASE_OPENING)


def relax(obj, movable, iterations, factor=.5):
    """Laplacian relaxation of the movable vertices (the others hold)."""
    co = vertex_co(obj)
    edges = edges_of(obj)
    deg = np.zeros(len(co))
    np.add.at(deg, edges[:, 0], 1)
    np.add.at(deg, edges[:, 1], 1)
    for _ in range(iterations):
        acc = np.zeros_like(co)
        np.add.at(acc, edges[:, 0], co[edges[:, 1]])
        np.add.at(acc, edges[:, 1], co[edges[:, 0]])
        avg = acc / np.maximum(deg, 1)[:, None]
        co[movable] += factor * (avg[movable] - co[movable])
    set_co(obj, co)


def taubin(obj, movable, iterations, lam=.5, mu=-.53):
    """Taubin smoothing (relax forth, then back) of the movable vertices: smooths without shrinking."""
    for _ in range(iterations):
        relax(obj, movable, 1, lam)
        relax(obj, movable, 1, mu)


def rings_around(obj, seed, rings):
    edges = edges_of(obj)
    grown = seed.copy()
    for _ in range(rings):
        nxt = grown.copy()
        nxt[edges[grown[edges[:, 0]], 1]] = True
        nxt[edges[grown[edges[:, 1]], 0]] = True
        grown = nxt
    return grown


def flipped_vertices(obj, limit):
    """Vertices of faces turned against their neighbours (decimation flips a triangle now and then: a dark
    dot): the face's normal against the mean of its edge neighbours' below `limit`."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.normal_update()
    out = np.zeros(len(bm.verts), bool)
    for f in bm.faces:
        nb = [g.normal for e in f.edges for g in e.link_faces if g is not f]
        if not nb:
            continue
        mean = sum(nb, Vector()).normalized()
        if f.normal.dot(mean) < limit:
            for v in f.verts:
                out[v.index] = True
    bm.free()
    return out


def despike(obj, z_cut, threshold=.35, passes=4, flip=0.0, hold=None):
    """Decimation leaves single vertices popped in or out (a pit on a cheek, a bump on a temple): a vertex
    whose offset from its neighbours' mean, along the surface normal, exceeds `threshold` times its mean
    edge length is relaxed with its first ring. The cut loop holds."""
    total = 0
    for _ in range(passes):
        co = vertex_co(obj)
        edges = edges_of(obj)
        deg = np.zeros(len(co))
        np.add.at(deg, edges[:, 0], 1)
        np.add.at(deg, edges[:, 1], 1)
        acc = np.zeros_like(co)
        np.add.at(acc, edges[:, 0], co[edges[:, 1]])
        np.add.at(acc, edges[:, 1], co[edges[:, 0]])
        length = np.linalg.norm(co[edges[:, 0]] - co[edges[:, 1]], axis=1)
        mean_len = np.zeros(len(co))
        np.add.at(mean_len, edges[:, 0], length)
        np.add.at(mean_len, edges[:, 1], length)
        mean_len /= np.maximum(deg, 1)
        normals = np.empty(len(co) * 3)
        obj.data.vertices.foreach_get('normal', normals)
        normals = normals.reshape(-1, 3)
        offset = np.abs(np.sum((co - acc / np.maximum(deg, 1)[:, None]) * normals, 1))
        spikes = (offset > threshold * mean_len) & (np.abs(co[:, 2] - z_cut) > 1e-6) & (deg > 2)
        spikes |= flipped_vertices(obj, flip) & (np.abs(co[:, 2] - z_cut) > 1e-6)
        if hold is not None:
            spikes &= ~hold
        if not spikes.any():
            break
        total += int(spikes.sum())
        movable = rings_around(obj, spikes, 1) & (np.abs(co[:, 2] - z_cut) > 1e-6)
        if hold is not None:
            movable &= ~hold
        relax(obj, movable, 3)
    log(f'{obj.name}: despiked {total} vertices')


def relax_eye_borders(head):
    """The zipper between the outer lid ring and the decimated skin folds where the border is ragged: the
    outer lid ring and two rings of the old skin round it are relaxed (the lid edge, the inner lid ring and
    the cavity hold, so the plate's fit is unchanged)."""
    ids = np.empty(len(head.data.vertices), np.int64)
    head.data.attributes['eye_vert'].data.foreach_get('value', ids)
    new = ids > 0
    outer = new & (((ids - 1) % 10000) < 100)
    movable = rings_around(head, outer, 2) & ~(new & ~outer)
    relax(head, movable, 10)
    log(f'{head.name}: relaxed {int(movable.sum())} vertices round the eyes')


def relax_neck(obj, z, reach=.006):
    """After snap_neck's welds: the vertices within `reach` above / below the loop (not the loop) relaxed."""
    co = vertex_co(obj)
    on_loop = np.abs(co[:, 2] - z) < 1e-6
    movable = (np.abs(co[:, 2] - z) < reach) & ~on_loop
    relax(obj, movable, 4)


def eye_material():
    """The eye cavity's own surface (the plates sit in it), skin coloured until the paint pass (no textures yet)."""
    m = bpy.data.materials.new('eye_cavity')
    m.diffuse_color = SKIN_LINEAR
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = SKIN_LINEAR
    bsdf.inputs['Roughness'].default_value = .8
    return m


# --- export ------------------------------------------------------------------------------------------

def export(obj, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False, export_yup=True,
                              export_attributes=True)
    log('export', path.relative_to(ROOT).as_posix())


SEXES = {
    # ear parts: Tripo's separate ears (male: tripo_part_8 / 14); the female head is one part.
    'male': {'source': SRC / 'standard_male/002/model.glb', 'ears': (8, 14), 'adapt': .012},
    'female': {'source': SRC / 'standard_female/002/model.glb', 'ears': (), 'adapt': .02},
}


def build(sex, neck):
    spec = SEXES[sex]
    obj = import_joined(spec['source'], f'base002_{sex}')
    fit = pull_face(obj, spec['ears'])
    co = vertex_co(obj)
    chin = float(co[(np.abs(co[:, 0]) < .004) & (co[:, 2] > NECK_Z) & (co[:, 1] < -.02), 2].min())
    top = float(co[:, 2].max())
    if neck is None:
        centre, radius, rmin, rmax = v2.measure_loop(obj, NECK_Z)
        neck = {'z': NECK_Z, 'centre': [0.0, round(float(centre[1]), 3)], 'radius': round(float(radius), 3),
                'loop_vertices': v2.LOOP_VERTICES}
        log(f'neck circle from {sex}: {neck} (radius {rmin:.4f}-{rmax:.4f})')
    body = v2.cut_part(obj, NECK_Z, 'below', f'Body_{sex}')
    head = v2.cut_part(obj, NECK_Z, 'above', f'Head_{sex}')
    bpy.data.objects.remove(obj)
    for part, key in ((body, 'body'), (head, 'head')):
        decimate(part, TARGET_FACES[key])
        log(f'{part.name}: {flatten_cut(part, NECK_Z)} cut vertices put back on the plane')
        # The body keeps Tripo's own creases (shorts' hems, muscles): only true spikes there.
        fill_small_holes(part, NECK_Z)
        despike(part, NECK_Z, *((.35, 4, 0.0) if key == 'head' else (.9, 4, -2.0)))
    # Eye centre: the share of the head's height the current face base uses (0.43 above the chin), across 25.5 mm.
    eye_z = chin + .43 * (top - chin)
    eyes = carve_eyes(head, (EYE_SPEC['centre'][0], round(eye_z, 4)))
    for part in (body, head):
        v2.snap_neck(part, NECK_Z, neck, neck['centre'], spec['adapt'])
        relax_neck(part, NECK_Z)
    export(body, OUT / sex / 'body.glb')
    export(head, OUT / sex / 'head.glb')
    report = {'source': spec['source'].relative_to(ROOT).as_posix(), 'face_source': FACE_SOURCE.relative_to(ROOT).as_posix(),
              'faces': {'body': len(body.data.polygons), 'head': len(head.data.polygons)},
              'chin_z': round(chin, 4), 'top_z': round(top, 4), 'head_height': round(top - chin, 4),
              'neck_cut': neck, 'face_fit': fit, 'eyes': eyes}
    (OUT / sex / 'report.json').write_text(json.dumps(report, indent=2), encoding='utf-8')
    return neck


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    sexes = argv or ['male', 'female']
    neck = None
    for sex in ('male', 'female'):
        if sex in sexes:
            neck = build(sex, neck)


if __name__ == '__main__':
    main()
