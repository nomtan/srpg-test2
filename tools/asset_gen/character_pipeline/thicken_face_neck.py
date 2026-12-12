"""The face base's neck thickened onto the body's (2026-12-12: human_male_001 dented in under the jaw).

The face bases are the female base body's head (build_v2_parts.HEADS), whose own neck is thin (radius ~0.022).
Only the cut loop is widened onto the profile's circle (radius 0.035; straighten_neck sets the width across, x,
not the depth, y), so above the loop the neck narrows back to hers. On a thick-necked body (the male, neck_thin
0) the head's neck then pinches in between the loop and the jaw, a dent under the jaw seen from the side.

Here every vertex of the head's neck column is pushed out from the neck's axis (or drawn in, where it flares out
just above the loop) to a column of the loop's radius,
tapering by TAPER above the loop and fading out over FADE (the jaw, chin and skull lie outside it and
stay); the move is smoothed over the mesh (co-located seam vertices as one; the pinned loop left out of the average). Every shape key
takes the same move except neck_thin, which keeps its own positions (neck_thin 1 is the thin neck as before, so
the seam stays shared with a thin-necked body). Moved vertices get new smooth normals.
The game scales the head about the Head bone (head_scale_modifier.gd; 1.29 at the default 6 heads), and the
neck's upper part goes with it as far as it is weighted to the head: the column is set as it shows at
HEAD_SCALE (its radius divided by 1 + w_head (HEAD_SCALE - 1)), so it does not bulge out once scaled.

Usage: blender -b --factory-startup --python thicken_face_neck.py -- <face model.glb> <out dir>
  human_male_001: ... -- assets/characters/v2/face/human_male_001/model.glb assets/characters/v2/face/human_male_001
Run it once on a face (a second run finds nothing left to push).
Writes <out dir>/model.glb (export as face_from_tripo.py: JPEG 92).
"""
import bpy, sys, os, numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]
CUT = 0.855                    # profiles/standard.json neck_cut
CENTRE = Vector((0.0, 0.023))
RADIUS = 0.035
TAPER = (0.035, 0.004)          # over this height above the loop the column narrows by this
FADE = (0.03, 0.05)          # above the loop: the push fades out over this (the jaw and the skull's base)
SMOOTH = 1              # the target is smooth in itself (height, head weight); one pass only evens the mesh
BAND = (0.004, 0.009)          # beyond the column: pulled in fully up to [0], not past [1]
KEEP_KEY = "neck_thin"
HEAD_SCALE = 0.866 / ((6.0 - 1.0) * 0.134)   # the default head ratio (profile body_chin_z, head_reference.height)
HEAD_GROUP = "head"


def smooth01(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
head = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_")][0]
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
hw = head.matrix_world.copy(); h3 = hw.to_3x3(); h3i = h3.inverted()
me = head.data; kb = me.shape_keys.key_blocks
N = len(me.vertices)
basis = [hw @ kb["Basis"].data[i].co for i in range(N)]

key = lambda p: (round(p.x, 6), round(p.y, 6), round(p.z, 6))
groups = {}
for i, p in enumerate(basis): groups.setdefault(key(p), []).append(i)
rep = {i: key(p) for i, p in enumerate(basis)}
adj = {k: set() for k in groups}
for e in me.edges:
    a, b = rep[e.vertices[0]], rep[e.vertices[1]]
    if a != b: adj[a].add(b); adj[b].add(a)
pos = {k: basis[g[0]] for k, g in groups.items()}
pinned = {k for k, p in pos.items() if p.z < CUT + 1e-4}
hg = head.vertex_groups[HEAD_GROUP].index
def head_weight(i):
    ws = {g.group: g.weight for g in me.vertices[i].groups}
    total = sum(ws.values())
    return ws.get(hg, 0.0) / total if total > 0 else 0.0
w_head = {k: head_weight(g[0]) for k, g in groups.items()}

move = {}
for k, p in pos.items():
    above = p.z - CUT
    if k in pinned or above > FADE[1]:
        move[k] = Vector(); continue
    d = Vector((p.x, p.y)) - CENTRE
    r = d.length
    target = (RADIUS - TAPER[1] * min(above / TAPER[0], 1.0)) / (1 + w_head[k] * (HEAD_SCALE - 1))
    # in to the column too where it flares just past it (the loop's adapter ring); the jaw and the chin lie
    # further out (BAND) and stay
    out = r - target
    push = -out * (1 - smooth01(*BAND, out)) * (1 - smooth01(*FADE, above))
    move[k] = Vector((d.x, d.y, 0.0)).normalized() * push if r > 1e-6 else Vector()
for _ in range(SMOOTH):
    # the pinned loop is left out of the average (it is on the column already: no drag back to 0 above it)
    free = {k: [n for n in adj[k] if n not in pinned] for k in pos}
    move = {k: (Vector() if k in pinned or not free[k] else move[k] * 0.5 + sum((move[n] for n in free[k]), Vector()) / len(free[k]) * 0.5)
            for k in pos}
mx = max(v.length for v in move.values())
print("neck pushed: %d vertices, max %.4f" % (sum(v.length > 1e-5 for v in move.values()), mx))
if mx < 1e-4:
    print("nothing to push"); sys.exit(0)

old = {name: [blk.data[i].co.copy() for i in range(N)] for name, blk in kb.items()}
for i in range(N):
    d = h3i @ move[rep[i]]
    for name, blk in kb.items():
        if name == KEEP_KEY: continue
        blk.data[i].co = old[name][i] + d
for i, v in enumerate(me.vertices): v.co = kb["Basis"].data[i].co
me.update()
# normals: the glTF import keeps the old ones as custom normals; where the surface moved, new smooth normals
old_n = [Vector(c.vector) for c in me.corner_normals]
fn = {}
for f in me.polygons:
    for vi in f.vertices: fn.setdefault(rep[vi], Vector()); fn[rep[vi]] += f.normal * f.area
moved = {k for k, v in move.items() if v.length > 1e-6}
moved |= {n for k in moved for n in adj[k]}
moved -= pinned  # the seam keeps the body's normals
loop_n = [(fn[rep[l.vertex_index]].normalized() if rep[l.vertex_index] in moved else old_n[l.index]) for l in me.loops]
me.normals_split_custom_set(loop_n); me.update()

os.makedirs(OUTDIR, exist_ok=True)
for o in bpy.context.view_layer.objects: o.select_set(o in (head, rig))
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(
    filepath=os.path.join(OUTDIR, "model.glb"), use_selection=True, export_animations=False, export_animation_mode="ACTIONS",
    export_force_sampling=True, export_frame_range=False, export_extras=True, export_yup=True,
    export_image_format="JPEG", export_image_quality=92, export_jpeg_quality=92)
print("exported", os.path.join(OUTDIR, "model.glb"))
