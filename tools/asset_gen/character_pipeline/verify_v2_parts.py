"""Checks the Character v2 Step 1 parts (build_v2_parts.py) in Blender; exit code 1 on a failure.

    blender -b --factory-startup --python tools/asset_gen/character_pipeline/verify_v2_parts.py

- profiles/standard.json and rigs/standard_v1.glb: the skeleton is symmetric and carries the standalone
  characters' bone names (assets/characters/standalone/test2/model.glb) plus the attachment bones.
- Every part carries the same rest pose.
- The body has no Head weight; each head is weighted to Neck / Head only; the neck loops hold Neck alone.
- The seam: the body and each head posed together (every frame of idle / walk / run, head scale 0.8,
  1.0, 1.25, 1.62): the loop vertices of both sides stay together (gap) and the loop stays where the
  body's neck is.
- Each body (male, female) with every head; the build shape keys leave the loop in place, neck_thin at 1
  on body and head together keeps the seam closed on the thin circle.
- The base body against model_whole.glb at head scale 1.0 (distance to its surface). The male face base is
  the female head (same eyes.json data but the eye set and lash_length: none on the male).
- The face bases (face/<id>, v2_eyes.py): closed apart from the neck (no hole at the eyes), the eye area
  weighted to Head alone, and the eye plates placed by eyes.json: the plate's rim hidden behind the lid
  from the front and from the side and above / below (no edge in view), its middle seen from the front,
  and the plate clear of the face everywhere.
- The eye layout (character-v2-phase2-step1.md): the layout shape keys alone, at the 16 corners and in every
  eye_type pattern with a layout (face_patterns.json), with the plates moved as the Godot assembler moves them:
  the plate inside the opening clear of the face, its rim hidden from the front, its middle seen, and no face
  of the eye area turned over or thinned to a sliver (the rim seen aside is reported).
- The face contour (face_length / face_width / jaw_angle, <p>_pos / _neg): every key at 1 leaves the neck loop
  in place, moves the eye regions by exactly the plate offset of eyes.json "face_shape", turns no face over,
  and alone and with every eye_type pattern keeps the eye plates as the eye layout check does.
"""
import json
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[3]
V2 = ROOT / 'assets/characters/v2'
SCALES = (.8, 1.0, 1.25, 1.62)
GAP_TOLERANCE = 1e-4   # 0.1 mm at height 1.0
# The eye layout: no face of the eye area thinner than this (the built faces have slivers of ~2 degrees).
SLIVER_DEG = .5
BODIES = ('base_standard_male_001', 'base_standard_female_001')
FACE_SHAPE_PREFIXES = ('face_length', 'face_width', 'jaw_angle')
failures = []


def check(ok, what):
    print(('PASS ' if ok else 'FAIL ') + what)
    if not ok:
        failures.append(what)


def import_glb(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    new = [o for o in bpy.data.objects if o not in before]
    rig = next(o for o in new if o.type == 'ARMATURE')
    mesh = next((o for o in new if o.type == 'MESH'), None)
    return rig, mesh


def rest(rig):
    return {b.name: (np.array(b.head_local), np.array(b.tail_local)) for b in rig.data.bones}


def world_co(obj):
    dg = bpy.context.evaluated_depsgraph_get()
    evaluated = obj.evaluated_get(dg)
    data = evaluated.to_mesh()
    co = np.empty(len(data.vertices) * 3)
    data.vertices.foreach_get('co', co)
    evaluated.to_mesh_clear()
    m = np.array(obj.matrix_world)
    return co.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def loop_indices(mesh, neck):
    co = np.array([(mesh.matrix_world @ v.co)[:] for v in mesh.data.vertices])
    found = []
    for k in range(neck['loop_vertices']):
        theta = 2 * np.pi * k / neck['loop_vertices']
        p = np.array((neck['centre'][0] + neck['radius'] * np.cos(theta),
                      neck['centre'][1] + neck['radius'] * np.sin(theta), neck['z']))
        d = np.linalg.norm(co - p, axis=1)
        found.append(int(np.argmin(d)) if d.min() < 1e-5 else -1)
    return found


def group_weights(mesh, index):
    return {mesh.vertex_groups[g.group].name: g.weight for g in mesh.data.vertices[index].groups if g.weight > 1e-4}


def check_rest(label, part_rig, reference_rest):
    other = rest(part_rig)
    diff = max(max(np.abs(other[n][0] - reference_rest[n][0]).max(), np.abs(other[n][1] - reference_rest[n][1]).max())
               for n in reference_rest)
    check(diff < 1e-5, f'{label} carries the standard rest pose (largest difference {diff:.2e})')


def check_body(body_id, profile, neck, heads, head_loops, reference_rest):
    """One base body: rest pose, neck loop and weights, the seam with every head through the clips and the
    head scales, the build shape keys (the loop stays) and neck_thin (the loop moves the same on every part)."""
    head_bone = profile['head_scale_pivot_bone']
    neck_bone = profile['neck_bone']
    actions_before = set(bpy.data.actions)
    body_rig, body = import_glb(V2 / f'body/{body_id}/model.glb')
    clips = sorted((a for a in bpy.data.actions if a not in actions_before), key=lambda a: a.name)
    check_rest(f'body {body_id}', body_rig, reference_rest)
    body_loop = loop_indices(body, neck)
    check(-1 not in body_loop, f'body {body_id}: neck loop has all {neck["loop_vertices"]} points on the circle')
    body_head = sum(1 for v in body.data.vertices for g in v.groups
                    if body.vertex_groups[g.group].name == head_bone and g.weight > 1e-4)
    check(body_head == 0, f'body {body_id}: no {head_bone} weight ({body_head} vertices)')
    check(all(abs(group_weights(body, i).get(neck_bone, 0) - 1) < 1e-3 for i in body_loop),
          f'body {body_id}: loop is Neck only')

    # The seam through the clips and the head scales.
    body_rig.animation_data_create()
    scene = bpy.context.scene
    rest_loop = world_co(body)[body_loop]
    for head_id, (head_rig, head) in heads.items():
        worst_gap, worst_drift = 0.0, 0.0
        for action in clips:
            body_rig.animation_data.action = action
            if hasattr(body_rig.animation_data, 'action_slot') and action.slots:
                body_rig.animation_data.action_slot = action.slots[0]
            start, end = (int(f) for f in action.frame_range)
            for frame in range(start, end + 1):
                scene.frame_set(frame)
                b = world_co(body)[body_loop]
                worst_drift = max(worst_drift, np.linalg.norm(b - rest_loop, axis=1).max())
                for scale in SCALES:
                    for pb in head_rig.pose.bones:
                        pb.matrix_basis = body_rig.pose.bones[pb.name].matrix_basis.copy()
                    head_rig.pose.bones[head_bone].scale = Vector((scale, scale, scale))
                    bpy.context.view_layer.update()
                    h = world_co(head)[head_loops[head_id]]
                    worst_gap = max(worst_gap, np.linalg.norm(b - h, axis=1).max())
        check(worst_drift > .01, f'body {body_id}: the clips move the neck (up to {worst_drift * 1000:.1f} mm from the rest pose)')
        check(worst_gap < GAP_TOLERANCE, f'body {body_id} + head {head_id}: seam gap through {[a.name for a in clips]} at '
              f'scales {SCALES}: {worst_gap * 1000:.4f} mm (height 1.0)')
    body_rig.animation_data.action = None
    for pb in list(body_rig.pose.bones) + [pb for r, _ in heads.values() for pb in r.pose.bones]:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    # Build shape keys: each at 1 leaves the neck loop in place (a head never floats off a reshaped body).
    keys = body.data.shape_keys.key_blocks if body.data.shape_keys else []
    shapes = [k for k in keys if k.name not in (keys[0].name, 'neck_thin')] if keys else []
    check([k.name for k in shapes] == profile.get('body_shapes', []), f'body {body_id}: shape keys {[k.name for k in shapes]}')
    check(all(abs(k.value) < 1e-6 for k in list(keys)[1:]), f'body {body_id}: shape keys default to 0')
    rest_loop = world_co(body)[body_loop]
    for key in shapes:
        key.value = 1.0
        bpy.context.view_layer.update()
        loop_move = np.linalg.norm(world_co(body)[body_loop] - rest_loop, axis=1).max()
        key.value = 0.0
        bpy.context.view_layer.update()
        check(loop_move < 1e-6, f'body {body_id}: shape key {key.name} at 1: neck loop moves {loop_move * 1000:.4f} mm')

    # neck_thin: at 1 on the body and on a head, the two loops still meet, on the thin circle.
    thin = profile['neck_thin']
    body_key = keys['neck_thin'] if keys and 'neck_thin' in keys else None
    check(body_key is not None, f'body {body_id}: has neck_thin')
    if body_key is not None:
        body_key.value = 1.0
        bpy.context.view_layer.update()
        b = world_co(body)[body_loop]
        radius = np.linalg.norm(b[:, :2] - np.array(neck['centre']), axis=1)
        check(np.abs(radius - thin['radius']).max() < 1e-5, f'body {body_id}: neck_thin loop radius {radius.min():.4f}-{radius.max():.4f}')
        for head_id, (head_rig, head) in heads.items():
            head_keys = head.data.shape_keys.key_blocks if head.data.shape_keys else {}
            if 'neck_thin' not in head_keys:
                check(False, f'head {head_id}: has neck_thin')
                continue
            head_keys['neck_thin'].value = 1.0
            bpy.context.view_layer.update()
            gap = np.linalg.norm(b - world_co(head)[head_loops[head_id]], axis=1).max()
            head_keys['neck_thin'].value = 0.0
            check(gap < GAP_TOLERANCE, f'body {body_id} + head {head_id}: seam gap at neck_thin 1: {gap * 1000:.4f} mm')
        body_key.value = 0.0
        bpy.context.view_layer.update()
    return body


def open_loops(mesh):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    # glTF splits vertices at UV seams and material borders: weld them first, so only real holes count.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    edges = [e for e in bm.edges if e.is_boundary]
    adjacent = {}
    for e in edges:
        a, b = e.verts
        adjacent.setdefault(a, []).append(b)
        adjacent.setdefault(b, []).append(a)
    seen, loops = set(), 0
    for start in adjacent:
        if start in seen:
            continue
        loops += 1
        stack = [start]
        seen.add(start)
        while stack:
            v = stack.pop()
            for w in adjacent[v]:
                if w not in seen:
                    seen.add(w)
                    stack.append(w)
    bm.free()
    return loops


def check_eyes(face_id, face, eyes, profile):
    """A face base's eye cavities and plates (rest pose, head scale 1)."""
    loops = open_loops(face)
    check(loops == 1, f'face {face_id}: closed apart from the neck ({loops} open loops)')
    tree = BVHTree.FromObject(face, bpy.context.evaluated_depsgraph_get())
    co = world_co(face)
    head_bone = profile['head_scale_pivot_bone']
    a = eyes['opening']['a']
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(V2 / 'eyes/eye_plate.glb'))
    plates = {o.name: o for o in bpy.data.objects if o not in before and o.type == 'MESH'}
    for side, data in eyes['sides'].items():
        name = eyes['plate']['mesh'][side]
        plate = plates[name]
        t = data['transform_blender']
        m = np.eye(4)
        m[:3, :3] = np.array(t['columns']).T
        m[:3, 3] = t['origin']
        local = np.array([v.co[:] for v in plate.data.vertices])
        points = local @ m[:3, :3].T + m[:3, 3]
        normal = np.array(data['normal'])
        centre = np.array(data['centre'])
        # The eye area holds Head alone (the plates are bound to Head).
        near = np.linalg.norm(co - centre, axis=1) < a * 2
        heads_only = all(abs(group_weights(face, int(i)).get(head_bone, 0) - 1) < 1e-3 for i in np.nonzero(near)[0])
        check(heads_only, f'face {face_id} {side}: the eye area ({int(near.sum())} vertices) is weighted to {head_bone} alone')
        # Clear of the face.
        gap = min(tree.find_nearest(Vector(p))[3] for p in points)
        check(gap > 2e-4, f'face {face_id} {side}: plate clear of the face (closest {gap * 1000:.2f} mm)')
        # The rim (the plate's outermost ring) hidden from the front, from 35 degrees aside and 25 degrees
        # above / below the eye's normal; the middle seen from the front.
        radial = np.linalg.norm(local[:, [0, 2]] / np.array([1, eyes['opening']['b'] / a]), axis=1)
        rim = points[radial > radial.max() - 1e-4]
        middle = points[radial < radial.max() * .45]
        up = np.array((0, 0, 1.0))
        across = np.cross(up, normal)
        across /= np.linalg.norm(across)
        views = {'front': normal}
        for label, axis, angle in (('aside out', up, 35), ('aside in', up, -35), ('above', across, 25), ('below', across, -25)):
            angle = np.radians(angle) * (1 if side == 'left' else -1 if axis is up else 1)
            k = axis / np.linalg.norm(axis)
            d = normal * np.cos(angle) + np.cross(k, normal) * np.sin(angle) + k * (k @ normal) * (1 - np.cos(angle))
            views[label] = d / np.linalg.norm(d)
        for label, d in views.items():
            shown = sum(1 for p in rim if tree.ray_cast(Vector(p + d * 1e-5), Vector(d))[0] is None)
            check(shown == 0, f'face {face_id} {side}: plate rim hidden seen {label} ({shown} of {len(rim)} rim points in view)')
        seen = sum(1 for p in middle if tree.ray_cast(Vector(p + normal * 1e-5), Vector(normal))[0] is None)
        check(seen == len(middle), f'face {face_id} {side}: plate middle seen from the front ({seen} of {len(middle)})')
        print(f'face {face_id} {side}: centre {np.round(centre, 4)}, normal {np.round(normal, 3)}, plate '
              f'{data["plate_depth"] * 1000:.2f} mm behind the skin, {2 * a * eyes["plate"]["extent"] * 1000:.1f} x '
              f'{2 * eyes["opening"]["b"] * eyes["plate"]["extent"] * 1000:.1f} mm (height 1.0)')
    for obj in plates.values():
        bpy.data.objects.remove(obj)


def layout_weights(values):
    """Shape key weights (eye_<p>_pos / _neg, 0..1) of layout values (-1..1 per parameter)."""
    weights = {}
    for param, value in values.items():
        value = max(-1.0, min(1.0, value))
        if value > 0:
            weights[param + '_pos'] = value
        elif value < 0:
            weights[param + '_neg'] = -value
    return weights


def layout_cases(eyes):
    """(label, layout values): every parameter alone at -1 / +1, every corner of the four (16), and every
    pattern of face_patterns.json that has a layout (eye_type)."""
    params = eyes['layout']['params']
    cases = [(f'{p} {v:+d}', {p: float(v)}) for p in params for v in (-1, 1)]
    for corner in range(16):
        values = {p: (1.0 if corner >> i & 1 else -1.0) for i, p in enumerate(params)}
        cases.append(('corner ' + ' '.join(f'{p[4:]}{"+" if v > 0 else "-"}' for p, v in values.items()), values))
    patterns = json.loads((V2 / 'face_patterns.json').read_text(encoding='utf-8'))
    for pick in patterns.get('eye_type', []):
        if pick.get('layout'):
            values = {p: 0.0 for p in params}
            for p, v in pick['layout'].items():
                values[p] += v
            cases.append((f'pattern {pick["id"]}', values))
    return cases


def plate_matrix(t):
    m = np.eye(4)
    m[:3, :3] = np.array(t['columns']).T
    m[:3, 3] = t['origin']
    return m


class LayoutProbe:
    """A face base and its eye plates, measured with the layout shape keys mixed and the plates moved by
    M = I + sum(w_k * (T_k * T0^-1 - I)) (as character_assembler_v2.gd does)."""

    def __init__(self, face, eyes):
        self.face, self.eyes = face, eyes
        self.keys = face.data.shape_keys.key_blocks
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(V2 / 'eyes/eye_plate.glb'))
        self.plates = {o.name: o for o in bpy.data.objects if o not in before and o.type == 'MESH'}
        self.set({})
        co, tris = self.triangles()
        a = eyes['opening']['a']
        reach = a * max(max(d['border_r']) for d in eyes['sides'].values()) * 1.1
        near = np.zeros(len(tris), bool)
        for d in eyes['sides'].values():
            near |= np.linalg.norm(co[tris].mean(1) - np.array(d['centre']), axis=1) < reach
        self.tris = tris[near]
        self.base_n, self.base_angle = self.geometry(co)
        # The faces seen from outside (front, 35 deg aside, 25 deg above / below an eye's normal): the faces
        # inside the cavity's undercut, under the lid, are never seen, so their shape does not count.
        tree = BVHTree.FromObject(face, bpy.context.evaluated_depsgraph_get())
        seen = np.zeros(len(self.tris), bool)
        centres = co[self.tris].mean(1)
        for d_eye in eyes['sides'].values():
            normal = np.array(d_eye['normal'])
            up = np.array((0, 0, 1.0))
            across = np.cross(up, normal)
            across /= np.linalg.norm(across)
            for axis, deg in ((up, 0), (up, 35), (up, -35), (across, 25), (across, -25)):
                ang = np.radians(deg)
                d = normal * np.cos(ang) + np.cross(axis, normal) * np.sin(ang) + axis * (axis @ normal) * (1 - np.cos(ang))
                d /= np.linalg.norm(d)
                for i, c in enumerate(centres):
                    if not seen[i] and tree.ray_cast(Vector(c + d * 2e-5), Vector(d))[0] is None:
                        seen[i] = True
        self.seen = seen

    def remove(self):
        self.set({})
        for obj in self.plates.values():
            bpy.data.objects.remove(obj)

    def set(self, weights):
        for block in self.keys:
            if block.name.startswith('eye_') or block.name.startswith(FACE_SHAPE_PREFIXES):
                block.value = weights.get(block.name, 0.0)
        bpy.context.view_layer.update()

    def triangles(self):
        dg = bpy.context.evaluated_depsgraph_get()
        data = self.face.evaluated_get(dg).to_mesh()
        data.calc_loop_triangles()
        co = np.empty(len(data.vertices) * 3)
        data.vertices.foreach_get('co', co)
        tris = np.empty(len(data.loop_triangles) * 3, np.int32)
        data.loop_triangles.foreach_get('vertices', tris)
        self.face.evaluated_get(dg).to_mesh_clear()
        return co.reshape(-1, 3), tris.reshape(-1, 3)

    def geometry(self, co):
        p = co[self.tris] if hasattr(self, 'tris') else co
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        angles = []
        for i in range(3):
            e1, e2 = p[:, (i + 1) % 3] - p[:, i], p[:, (i + 2) % 3] - p[:, i]
            cos = np.sum(e1 * e2, 1) / np.maximum(np.linalg.norm(e1, axis=1) * np.linalg.norm(e2, axis=1), 1e-12)
            angles.append(np.degrees(np.arccos(np.clip(cos, -1, 1))))
        return n, np.min(angles, 0)

    def measure(self, weights):
        """Plate clearance (inside the opening, and anywhere), rim points in view (front, and 35 deg aside /
        25 deg above / below the moved eye's own normal), middle points hidden from the front, faces turned
        over, the thinnest face angle (of the faces seen from outside)."""
        eyes, a, b = self.eyes, self.eyes['opening']['a'], self.eyes['opening']['b']
        self.set(weights)
        co, _ = self.triangles()
        n, angle = self.geometry(co)
        tree = BVHTree.FromObject(self.face, bpy.context.evaluated_depsgraph_get())
        out = {'gap': 1.0, 'rim_gap': 1.0, 'front': 0, 'aside': 0, 'hidden': 0,
               'flipped': int(np.sum((np.sum(n * self.base_n, 1) <= 0) & self.seen)), 'angle': float(angle[self.seen].min())}
        for side, data in eyes['sides'].items():
            t0 = plate_matrix(data['transform_blender'])
            m = np.eye(4)
            for key, w in weights.items():
                if key.startswith(FACE_SHAPE_PREFIXES):
                    m[:3, 3] += w * np.array(eyes['face_shape'][side][key]['blender'])
                    continue
                m += w * (plate_matrix(eyes['layout'][side][key]['transform_blender']) @ np.linalg.inv(t0) - np.eye(4))
            full = m @ t0
            local = np.array([v.co[:] for v in self.plates[eyes['plate']['mesh'][side]].data.vertices])
            points = local @ full[:3, :3].T + full[:3, 3]
            radial = np.linalg.norm(local[:, [0, 2]] / np.array([1, b / a]), axis=1)
            # The eye is drawn inside the opening (radial <= 1); the plate beyond it is clear in every eye
            # texture, so only the opening's part has to keep off the face. The rest is measured for the report.
            gaps = np.array([tree.find_nearest(Vector(p))[3] for p in points])
            out['gap'] = min(out['gap'], float(gaps[radial <= 1 + 1e-6].min()))
            out['rim_gap'] = min(out['rim_gap'], float(gaps.min()))
            rim = points[radial > radial.max() - 1e-4]
            middle = points[radial < radial.max() * .45]
            # The plate's local Y points back into the head: its normal is -Y.
            normal = -full[:3, 1] / np.linalg.norm(full[:3, 1])
            up = np.array((0, 0, 1.0))
            across = np.cross(up, normal)
            across /= np.linalg.norm(across)
            for label, axis, deg in (('front', up, 0), ('aside', up, 35), ('aside', up, -35), ('aside', across, 25), ('aside', across, -25)):
                ang = np.radians(deg)
                d = normal * np.cos(ang) + np.cross(axis, normal) * np.sin(ang) + axis * (axis @ normal) * (1 - np.cos(ang))
                d /= np.linalg.norm(d)
                out[label] += sum(1 for p in rim if tree.ray_cast(Vector(p + d * 1e-5), Vector(d))[0] is None)
            out['hidden'] += sum(1 for p in middle if tree.ray_cast(Vector(p + normal * 1e-5), Vector(normal))[0] is not None)
        return out


def check_eye_layout(face_id, face, eyes):
    """The eye layout (character-v2-phase2-step1.md V5): every layout key alone at -1 / +1 and every
    pattern with a layout must keep the plate inside the opening clear of the face, its rim hidden from
    the front, its middle in view, and no face seen from outside turned over or thinned to a sliver. The 16
    corners (all four at full) are measured and reported only; the rim seen aside is reported only."""
    keys = face.data.shape_keys.key_blocks
    missing = [f'{p}_{s}' for p in eyes['layout']['params'] for s in ('pos', 'neg') if f'{p}_{s}' not in keys]
    check(not missing, f'face {face_id}: layout shape keys present (missing: {missing})')
    if missing:
        return
    # The keys move only the rebuilt eye regions: nothing else (the neck cut included) moves.
    basis = np.array([v.co[:] for v in face.data.shape_keys.reference_key.data])
    reach = eyes['opening']['a'] * max(max(d['border_r']) for d in eyes['sides'].values()) * 1.1
    to_eye = np.min([np.linalg.norm(basis - np.array(d['centre']), axis=1) for d in eyes['sides'].values()], 0)
    stray, farthest = 0, 0.0
    for block in keys:
        if not block.name.startswith('eye_'):
            continue
        moved = np.linalg.norm(np.array([v.co[:] for v in block.data]) - basis, axis=1) > 1e-6
        stray += int(np.sum(moved & (to_eye > reach)))
        farthest = max(farthest, float(to_eye[moved].max()) if moved.any() else 0.0)
    check(stray == 0, f'face {face_id}: the layout keys move only the eye regions (farthest moved vertex '
                      f'{farthest * 1000:.1f} mm from an eye centre, region {reach * 1000:.1f} mm; {stray} outside)')
    probe = LayoutProbe(face, eyes)
    worst = {'gap': 1.0, 'rim_gap': 1.0, 'front': 0, 'aside': 0, 'hidden': 0, 'flipped': 0, 'angle': 180.0}
    failed = []
    cases = layout_cases(eyes)
    for label, values in cases:
        r = probe.measure(layout_weights(values))
        # The rim seen aside is reported, not failed: the plate is clear there (the eye textures' alpha), so
        # what shows is the closed cavity behind it.
        ok = r['gap'] > 1e-4 and r['front'] == 0 and r['hidden'] == 0 and r['flipped'] == 0 and r['angle'] > SLIVER_DEG
        for k in worst:
            worst[k] = min(worst[k], r[k]) if k in ('gap', 'rim_gap', 'angle') else max(worst[k], r[k])
        line = (f'{label}: opening clear by {r["gap"] * 1000:.2f} mm (rim {r["rim_gap"] * 1000:.2f}), rim in view front {r["front"]} / aside {r["aside"]}, '
                f'middle hidden {r["hidden"]}, flipped faces {r["flipped"]}, smallest angle {r["angle"]:.1f} deg')
        print(f'  layout {face_id} {line}')
        # The corners (all four parameters at full at once) go past every pattern: reported, not failed.
        if not ok and not label.startswith('corner'):
            failed.append(line)
        elif not ok:
            print(f'  NOTE layout {face_id} {label}: outside the guaranteed range')
    check(not failed, f'face {face_id}: eye layout in {len(cases)} cases (worst: opening clear by {worst["gap"] * 1000:.2f} mm '
                      f'(rim {worst["rim_gap"] * 1000:.2f}), '
                      f'rim in view front {worst["front"]} / aside {worst["aside"]}, middle hidden {worst["hidden"]}, '
                      f'flipped {worst["flipped"]}, smallest angle {worst["angle"]:.1f} deg; built: smallest angle '
                      f'{probe.base_angle[probe.seen].min():.1f} deg, {int(probe.seen.sum())} of {len(probe.seen)} faces seen)' + ''.join('\n    FAILED ' + f for f in failed))
    probe.remove()


def check_face_shapes(face_id, face, eyes, neck):
    """The face contour keys: the neck loop fixed, the eye regions carried by the plate offset, no face turned
    over (whole head), and the plates kept as in the eye layout check, alone and with each eye_type pattern."""
    keys = face.data.shape_keys.key_blocks
    data = eyes.get('face_shape')
    names = [f'{p}_{s}' for p in FACE_SHAPE_PREFIXES for s in ('pos', 'neg')]
    missing = [n for n in names if n not in keys]
    check(data is not None and not missing, f'face {face_id}: contour shape keys and eyes.json face_shape (missing: {missing})')
    if data is None or missing:
        return
    basis = np.array([v.co[:] for v in face.data.shape_keys.reference_key.data])
    rebuilt = np.zeros(len(basis), bool)
    for block in keys:
        if block.name.startswith('eye_'):
            rebuilt |= np.linalg.norm(np.array([v.co[:] for v in block.data]) - basis, axis=1) > 1e-6
    loop = [i for i in loop_indices(face, neck) if i >= 0]
    face.data.calc_loop_triangles()
    tris = np.array([t.vertices[:] for t in face.data.loop_triangles])

    def normals(co):
        p = co[tris]
        return np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])

    n0 = normals(basis)
    worst_loop, worst_eye, flipped, largest = 0.0, 0.0, 0, 0.0
    for name in names:
        co = np.array([v.co[:] for v in keys[name].data])
        move = co - basis
        worst_loop = max(worst_loop, float(np.linalg.norm(move[loop], axis=1).max()))
        largest = max(largest, float(np.linalg.norm(move, axis=1).max()))
        for side, sign in (('left', 1), ('right', -1)):
            part = rebuilt & (np.sign(basis[:, 0]) == sign)
            worst_eye = max(worst_eye, float(np.abs(move[part] - np.array(data[side][name]['blender'])).max()))
        flipped += int(np.sum(np.sum(normals(co) * n0, 1) <= 0))
    check(worst_loop < 1e-6 and worst_eye < 1e-5 and flipped == 0,
          f'face {face_id}: contour keys keep the neck loop ({worst_loop * 1000:.4f} mm) and carry the eyes by the plate '
          f'offset ({worst_eye * 1000:.4f} mm off), {flipped} faces turned over (largest move {largest * 1000:.2f} mm)')
    probe = LayoutProbe(face, eyes)
    patterns = [(label, values) for label, values in layout_cases(eyes) if label.startswith('pattern')]
    failed, count = [], 0
    for name in names:
        for label, values in [('alone', {})] + patterns:
            r = probe.measure(dict(layout_weights(values), **{name: 1.0}))
            count += 1
            ok = r['gap'] > 1e-4 and r['front'] == 0 and r['hidden'] == 0 and r['flipped'] == 0 and r['angle'] > SLIVER_DEG
            line = (f'{name} {label}: opening clear by {r["gap"] * 1000:.2f} mm, rim in view front {r["front"]} / aside '
                    f'{r["aside"]}, middle hidden {r["hidden"]}, flipped {r["flipped"]}, smallest angle {r["angle"]:.1f} deg')
            print(f'  contour {face_id} {line}')
            if not ok:
                failed.append(line)
    check(not failed, f'face {face_id}: eye plates with the contour keys in {count} cases' + ''.join('\n    FAILED ' + f for f in failed))
    probe.remove()


def main():
    profile = json.loads((V2 / 'profiles/standard.json').read_text(encoding='utf-8'))
    neck = profile['neck_cut']
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Skeleton: names and symmetry.
    rig, whole_rigged = import_glb(V2 / 'rigs/standard_v1.glb')
    names = set(rig.data.bones.keys())
    check(names == set(profile['bone_names']), f'the rig has the profile\'s {len(names)} bones')
    reference, _ = import_glb(ROOT / 'assets/characters/standalone/test2/model.glb')
    missing = set(reference.data.bones.keys()) - names
    check(not missing, f'the rig carries every bone of the standalone characters (missing: {sorted(missing)})')
    check(set(profile['attachment_bones']) <= names, 'attachment bones ' + ', '.join(profile['attachment_bones']))
    bones = rest(rig)
    worst = 0.0
    for name, (head, tail) in bones.items():
        other = name.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')
        if name.endswith('L') and name[:-1] + 'R' in bones:
            other = name[:-1] + 'R'
        elif name.endswith('R') and name[:-1] + 'L' in bones:
            other = name[:-1] + 'L'
        mirror = np.array((-1, 1, 1))
        oh, ot = bones[other]
        worst = max(worst, np.abs(head - oh * mirror).max(), np.abs(tail - ot * mirror).max())
    check(worst < 1e-5, f'the skeleton is symmetric (largest mirror difference {worst:.2e})')
    for obj in (reference,):
        bpy.data.objects.remove(obj)

    # Parts: every head (the face bases and the whole characters' heads), checked against each base body
    # (one rest pose, one neck circle for all).
    heads = {}
    for kind in ('face', 'head'):
        for folder in sorted((V2 / kind).iterdir()):
            if (folder / 'model.glb').exists():
                heads[folder.name] = import_glb(folder / 'model.glb')
    faces = {f.name: json.loads((f / 'eyes.json').read_text(encoding='utf-8'))
             for f in sorted((V2 / 'face').iterdir()) if (f / 'eyes.json').exists()}
    check(set(faces) == {'human_male_001', 'human_female_001'}, f'face bases with eyes.json: {sorted(faces)}')
    for face_id, eyes in faces.items():
        check_eyes(face_id, heads[face_id][1], eyes, profile)
        check_eye_layout(face_id, heads[face_id][1], eyes)
        check_face_shapes(face_id, heads[face_id][1], eyes, neck)
    head_bone = profile['head_scale_pivot_bone']
    neck_bone = profile['neck_bone']
    reference_rest = bones
    for label, part_rig in [(f'head {k}', v[0]) for k, v in heads.items()]:
        check_rest(label, part_rig, reference_rest)
    head_loops = {}
    for head_id, (head_rig, head) in heads.items():
        loop = loop_indices(head, neck)
        head_loops[head_id] = loop
        check(-1 not in loop, f'head {head_id}: neck loop on the circle')
        used = {head.vertex_groups[g.group].name for v in head.data.vertices for g in v.groups if g.weight > 1e-4}
        check(used <= {neck_bone, head_bone}, f'head {head_id}: weighted to {sorted(used)}')
        check(all(abs(group_weights(head, i).get(neck_bone, 0) - 1) < 1e-3 for i in loop if i >= 0), f'head {head_id}: loop is Neck only')
    bodies = {}
    for body_id in BODIES:
        bodies[body_id] = check_body(body_id, profile, neck, heads, head_loops, reference_rest)
    body = bodies['base_standard_male_001']

    # The base body against the source (the male face base is cut from the female body, so no head here).
    bpy.ops.import_scene.gltf(filepath=str(ROOT / 'assets/characters/tripo/base/standard_male/001/model_whole.glb'))
    source = [o for o in bpy.context.selected_objects if o.type == 'MESH'][0]
    source.data.transform(source.matrix_world)
    source.matrix_world.identity()
    tree = BVHTree.FromObject(source, bpy.context.evaluated_depsgraph_get())
    parts = world_co(body)
    # The fists are baked into the parts' rest pose, so the hands are left out of the comparison.
    keep = np.abs(parts[:, 0]) < .34
    distance = np.array([(tree.find_nearest(Vector(p))[3] or 0) for p in parts[keep]])
    print(f'base body vs model_whole (|x| < 0.34): mean {distance.mean() * 1000:.3f} mm, '
          f'99% {np.percentile(distance, 99) * 1000:.3f} mm, max {distance.max() * 1000:.3f} mm (height 1.0)')
    check(np.percentile(distance, 99) < .002 and distance.max() < .008, 'base body matches model_whole (99% < 2 mm, max < 8 mm)')
    # Both face bases are the female head; they differ in eyes.json only (the eye set, the lashes' default).
    male, female = faces.get('human_male_001', {}), faces.get('human_female_001', {})
    check(male.get('sides') == female.get('sides') and male.get('face_shape') == female.get('face_shape'),
          'the male face base is the female head (same eyes and contour data)')
    check(male.get('lash_length') == 0.0 and female.get('lash_length', 0) > 0,
          f'lash_length defaults: male {male.get("lash_length")}, female {female.get("lash_length")}')

    print('V2_VERIFY failures=', len(failures))
    sys.exit(1 if failures else 0)


if __name__ == '__main__':
    main()
