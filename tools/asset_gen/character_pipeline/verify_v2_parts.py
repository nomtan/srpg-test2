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
- The base body + base head against model_whole.glb at head scale 1.0 (distance to its surface), the eye
  patches left out.
- The face bases (face/<id>, v2_eyes.py): closed apart from the neck (no hole at the eyes), the eye area
  weighted to Head alone, and the eye plates placed by eyes.json: the plate's rim hidden behind the lid
  from the front and from the side and above / below (no edge in view), its middle seen from the front,
  and the plate clear of the face everywhere.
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
BODIES = ('base_standard_male_001', 'base_standard_female_001')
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

    # Base body + base head against the source.
    bpy.ops.import_scene.gltf(filepath=str(ROOT / 'assets/characters/tripo/base/standard_male/001/model_whole.glb'))
    source = [o for o in bpy.context.selected_objects if o.type == 'MESH'][0]
    source.data.transform(source.matrix_world)
    source.matrix_world.identity()
    tree = BVHTree.FromObject(source, bpy.context.evaluated_depsgraph_get())
    base_head = heads.get('human_male_001')
    parts = np.vstack([world_co(body), world_co(base_head[1])]) if base_head else world_co(body)
    # The fists are baked into the parts' rest pose, so the hands are left out of the comparison, and so
    # are the rebuilt eye patches (the cavities are meant to differ).
    keep = np.abs(parts[:, 0]) < .34
    eyes = faces.get('human_male_001')
    if eyes:
        reach = eyes['opening']['a'] * max(s['border_r'][1] for s in eyes['sides'].values()) * 1.05
        for side in eyes['sides'].values():
            keep &= np.linalg.norm(parts - np.array(side['centre']), axis=1) > reach
    distance = np.array([(tree.find_nearest(Vector(p))[3] or 0) for p in parts[keep]])
    print(f'base body + head vs model_whole (|x| < 0.34): mean {distance.mean() * 1000:.3f} mm, '
          f'99% {np.percentile(distance, 99) * 1000:.3f} mm, max {distance.max() * 1000:.3f} mm (height 1.0)')
    check(np.percentile(distance, 99) < .002 and distance.max() < .008, 'base body + head match model_whole (99% < 2 mm, max < 8 mm)')

    print('V2_VERIFY failures=', len(failures))
    sys.exit(1 if failures else 0)


if __name__ == '__main__':
    main()
