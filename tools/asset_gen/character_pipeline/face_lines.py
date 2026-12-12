"""The male face base's side lines (2026-12-12: human_male_001, after profile_face.py).

Four moves, each a smooth displacement field on the head mesh (Blender Z-up, faces -Y, height 1.0), applied in order:
- eyes down EYE_DROP: the eye regions (cavity, lids, brow paint) move down whole, fading out around them;
  eyes.json's plate placements (centre, transform_*, layout, face_shape.eye_z) move with them.
- nose down NOSE_DROP: the nose (narrow in x, the front skin only) moves down; the bridge stretches, the upper lip
  under it takes the rest.
- lips: the upper lip and the lower lip bulge forward (-y) as two bumps either side of the mouth line, the
  mouth line set back a little and a slight hollow under the lower lip.
- jaw: the jaw's edge seen from the side (the occluding contour between the cheek and the neck, from the chin's
  underside to the jaw angle under the ear) was an ellipse sagging below its chord; it is raised onto the straight
  line JAW_A -> JAW_B. The jaw's underside moves with it, the neck under it does not.
The moves are smoothed over the mesh (co-located seam vertices as one). Every shape key takes the same move.
Moved vertices get new smooth normals. Paint follows the UV, so it moves with the skin.

Usage: blender -b --factory-startup --python face_lines.py -- <face model.glb> <out dir>
  human_male_001: ... -- <git human_male_001/model.glb before this edit> assets/characters/v2/face/human_male_001
Always start from the face before this edit (git history), not from an earlier output.
Writes <out dir>/model.glb and updates <out dir>/eyes.json (its plate placements, by EYE_DROP; run once per source).
"""
import bpy, sys, os, json, numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]

EYE_DROP = 0.002
EYES = [(0.0256, 0.92347), (-0.0253, 0.92358)]     # eyes.json sides.*.centre (x, z)
EYE_A, EYE_B = 0.0195, 0.0108                      # eyes.json opening (a, b)
EYE_FULL, EYE_ZERO = 1.7, 2.7                      # ellipse radius: moved fully inside, not past

NOSE_DROP = 0.0025
NOSE_X = (0.009, 0.016)                            # |x|: fully, not past
NOSE_Z = (0.8915, 0.899, 0.915, 0.931)             # z: 0 at [0], full [1]..[2], 0 at [3]

LIPS = [(0.8915, 0.0030, 0.0017), (0.8843, 0.0028, 0.0015), (0.8876, -0.0010, 0.0007), (0.8800, -0.0008, 0.0013)]
# (centre z, forward, sigma z): upper lip, lower lip, the mouth line between them, the hollow under the lower lip
LIP_X = (0.008, 0.015)

JAW_A, JAW_B = (-0.018, 0.8675), (0.0165, 0.8862)  # the straight jaw line, (y, z): chin underside -> jaw angle
JAW_ABOVE, JAW_BELOW = (0.003, 0.014), (0.002, 0.006)   # |z - edge|: fully up to [0], not past [1]

DEPTH = (0.004, 0.010)                             # nose / lips: behind the front line, fully up to [0], not past [1]
MESH_SMOOTH = 2


def smooth01(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
head = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_")][0]
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
hw = head.matrix_world.copy(); h3 = hw.to_3x3(); h3i = h3.inverted()
me = head.data; kb = me.shape_keys.key_blocks
N = len(me.vertices)
basis = np.array([tuple(hw @ kb["Basis"].data[i].co) for i in range(N)])

keys = [tuple(np.round(p, 6)) for p in basis]
gid = {}
rep = np.array([gid.setdefault(k, len(gid)) for k in keys])
G = len(gid)
gpos = np.zeros((G, 3)); gpos[rep] = basis
adj = [set() for _ in range(G)]
for e in me.edges:
    a, b = rep[e.vertices[0]], rep[e.vertices[1]]
    if a != b: adj[a].add(b); adj[b].add(a)
adj = [np.array(sorted(s)) for s in adj]


def mesh_smooth(move, passes=MESH_SMOOTH):
    for _ in range(passes):
        move = np.array([0.5 * move[k] + 0.5 * move[adj[k]].mean(axis=0) if len(adj[k]) else move[k] for k in range(G)])
    return move


def face_normals(pos):
    out = []
    for f in me.polygons:
        p = pos[[rep[v] for v in f.vertices]]
        n = np.cross(p[1] - p[0], p[2] - p[0]); out.append(n / (np.linalg.norm(n) + 1e-12))
    return np.array(out)


def front_depth(pos):
    """Each vertex's depth behind the face's front (min y over the middle |x| < 0.01) at its height."""
    zs = np.arange(0.86, 0.97, 0.0005)
    mid = np.abs(pos[:, 0]) < 0.01
    front = np.array([pos[mid & (np.abs(pos[:, 2] - z) < 0.0012), 1].min() if (mid & (np.abs(pos[:, 2] - z) < 0.0012)).any() else 1.0 for z in zs])
    return pos[:, 1] - np.interp(pos[:, 2], zs, front)


pos = gpos.copy()
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]

# 1. eyes
w = np.zeros(G)
for cx, cz in EYES:
    r = np.sqrt(((x - cx) / EYE_A) ** 2 + ((z - cz) / EYE_B) ** 2)
    w = np.maximum(w, 1 - smooth01(EYE_FULL, EYE_ZERO, r))
w *= (y < 0.02)   # the face, not the back of the head
move = np.zeros((G, 3)); move[:, 2] = -EYE_DROP * w
pos += mesh_smooth(move)
print("eyes: %d groups moved" % (w > 1e-4).sum())

# 2. nose
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = front_depth(pos)
w = (1 - smooth01(NOSE_X[0], NOSE_X[1], np.abs(x))) * smooth01(NOSE_Z[0], NOSE_Z[1], z) * (1 - smooth01(NOSE_Z[2], NOSE_Z[3], z)) \
    * (1 - smooth01(DEPTH[0], DEPTH[1], depth))
move = np.zeros((G, 3)); move[:, 2] = -NOSE_DROP * w
pos += mesh_smooth(move)
print("nose: %d groups moved" % (w > 1e-4).sum())

# 3. lips
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = front_depth(pos)
wx = (1 - smooth01(LIP_X[0], LIP_X[1], np.abs(x))) * (1 - smooth01(DEPTH[0], DEPTH[1], depth))
fwd = np.zeros(G)
for cz, amount, sigma in LIPS:
    fwd += amount * np.exp(-0.5 * ((z - cz) / sigma) ** 2)
move = np.zeros((G, 3)); move[:, 1] = -fwd * wx
pos += mesh_smooth(move, 0)   # the bumps are smooth already; mesh smoothing on this coarse mesh flattens them
print("lips: max forward %.4f" % (fwd * wx).max())

# 4. jaw: the side view's occluding contour (x > 0 half, lower face) -> E(y)
FN = face_normals(pos)
ef = {}
for f in me.polygons:
    for ek in f.edge_keys: ef.setdefault(ek, []).append(f.index)
pts = []
for ek, fs in ef.items():
    if len(fs) != 2 or FN[fs[0], 0] * FN[fs[1], 0] >= 0: continue
    m = (pos[rep[ek[0]]] + pos[rep[ek[1]]]) / 2
    if m[0] > 0.005 and 0.85 < m[2] < 0.892 and JAW_A[0] - 0.004 < m[1] < JAW_B[0] + 0.002: pts.append(m)
pts = np.array(pts); pts = pts[np.argsort(pts[:, 1])]
ey = np.linspace(JAW_A[0], JAW_B[0], 15)
ez = np.array([np.median(pts[np.abs(pts[:, 1] - v) < 0.002, 2]) if (np.abs(pts[:, 1] - v) < 0.002).any() else np.nan for v in ey])
ok = np.isfinite(ez); ez = np.interp(ey, ey[ok], ez[ok])
line = JAW_A[1] + (ey - JAW_A[0]) / (JAW_B[0] - JAW_A[0]) * (JAW_B[1] - JAW_A[1])
lift = np.maximum(line - ez, 0.0)
lift *= smooth01(JAW_A[0], JAW_A[0] + 0.003, ey) * (1 - smooth01(JAW_B[0] - 0.002, JAW_B[0], ey))
for a, b, c in zip(ey, ez, lift): print("jaw y %.4f edge %.4f lift %.4f" % (a, b, c))
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
edge = np.interp(y, ey, ez); lv = np.interp(y, ey, lift, left=0.0, right=0.0)
dz = z - edge
w = np.where(dz >= 0, 1 - smooth01(JAW_ABOVE[0], JAW_ABOVE[1], dz), 1 - smooth01(JAW_BELOW[0], JAW_BELOW[1], -dz))
move = np.zeros((G, 3)); move[:, 2] = lv * w
pos += mesh_smooth(move)
print("jaw: max lift %.4f" % (lv * w).max())

total = pos - gpos
print("moved: %d vertex groups, max %.4f" % ((np.abs(total).max(axis=1) > 1e-5).sum(), np.abs(total).max()))
old = {name: [blk.data[i].co.copy() for i in range(N)] for name, blk in kb.items()}
for i in range(N):
    d = h3i @ Vector(total[rep[i]])
    for name, blk in kb.items():
        blk.data[i].co = old[name][i] + d
for i, v in enumerate(me.vertices): v.co = kb["Basis"].data[i].co
me.update()
old_n = [Vector(c.vector) for c in me.corner_normals]
fn = [Vector() for _ in range(G)]
for f in me.polygons:
    for vi in f.vertices: fn[rep[vi]] += f.normal * f.area
moved = set(np.nonzero(np.abs(total).max(axis=1) > 1e-6)[0].tolist())
moved |= {int(n) for k in list(moved) for n in adj[k]}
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

# eyes.json: the plates move down with the eye regions
path = os.path.join(OUTDIR, "eyes.json")
if os.path.exists(path):
    data = json.load(open(path, encoding="utf-8"))

    def drop(t):
        t["transform_blender"]["origin"][2] = round(t["transform_blender"]["origin"][2] - EYE_DROP, 6)
        t["transform_godot"]["origin"][1] = round(t["transform_godot"]["origin"][1] - EYE_DROP, 6)
    for side in ("left", "right"):
        s = data["sides"][side]
        s["centre"][2] = round(s["centre"][2] - EYE_DROP, 5)
        drop(s)
        for t in data.get("layout", {}).get(side, {}).values(): drop(t)
    if "face_shape" in data: data["face_shape"]["eye_z"] = round(data["face_shape"]["eye_z"] - EYE_DROP, 5)
    json.dump(data, open(path, "w", encoding="utf-8", newline="\n"), indent=2, ensure_ascii=False)
    print("eyes.json: plates down", EYE_DROP)
