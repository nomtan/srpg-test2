"""The male face base's nose root (2026-12-12: human_male_001, after face_lines.py).

Seen from the side the front line runs: forehead -> the dip at the nose root -> the bridge -> the nose tip -> the mouth.
The dip's bottom sat above the eyes (z 0.925, eye centre 0.9215); it is lowered to the eye line, and the nose and the
mouth follow a little lower.

1. Down (z), so their paint follows: the nose and the mouth, by DROP(z) (the front skin, narrow in x; the eyes kept).
2. Forward / back (y only), as profile_face.py: the front line is fitted onto TARGET, the old line C(z) re-timed by
   ZMAP (old z -> new z) and deepened by DIP: the dip at the eye line, the forehead's slope running down to it, the
   bridge shorter.

Usage: blender -b --factory-startup --python face_nasion.py -- <face model.glb> <out dir>
  human_male_001: ... -- <git human_male_001/model.glb before this edit> assets/characters/v2/face/human_male_001
Always start from the face before this edit (git history), not from an earlier output. Writes <out dir>/model.glb.
"""
import bpy, sys, os, numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]

DROP = [(0.872, 0.0), (0.880, -0.0007), (0.8875, -0.0015), (0.897, -0.002), (0.905, -0.0025), (0.917, -0.0025), (0.929, 0.0)]
DROP_X = (0.012, 0.020)
ZMAP = [(0.872, 0.872), (0.8875, 0.886), (0.905, 0.9025), (0.925, 0.9215), (0.946, 0.946)]   # (old z, new z)
FIT_Z = (0.874, 0.945)
DIP = (0.9215, 0.0018, 0.0028)          # the dip deepened: (z, back, sigma z), at the eye line
Z_FADE = 0.004
RES = 0.0002
DEPTH = (0.0015, 0.007)
NOSE_Z = (0.899, 0.926)
NOSE_X, WIDE_X = (0.003, 0.011), (0.008, 0.024)
EYES = [Vector((0.0256, -0.02262, 0.92147)), Vector((-0.0253, -0.02367, 0.92158))]   # eyes.json sides.*.centre
EYE_A, EYE_B = 0.0195, 0.0108
EYE_KEEP, EYE_FREE = 0.98, 1.12          # eye opening ellipse: kept inside, free past (the nose root's vertices sit at ~1.15; the cavity behind is kept by DEPTH)
PASSES, GAIN = 6, 0.8
Z_BLUR = 0.0010
MESH_SMOOTH = 2


def smooth01(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
head = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_")][0]
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
hw = head.matrix_world.copy(); h3i = hw.to_3x3().inverted()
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
faces = [np.array([rep[v] for v in f.vertices]) for f in me.polygons]


def mesh_smooth(move):
    for _ in range(MESH_SMOOTH):
        move = np.array([0.5 * move[k] + 0.5 * move[adj[k]].mean(axis=0) if len(adj[k]) else move[k] for k in range(G)])
    return move


def front_line(pos):
    z0, z1 = 0.86, 0.97
    rows = int((z1 - z0) / RES) + 1
    front = np.full(rows, np.inf)
    for f in faces:
        p = pos[f]
        if p[:, 1].min() > -0.01 or p[:, 2].max() < z0 or p[:, 2].min() > z1: continue
        for k in range(1, len(f) - 1):
            tri = p[[0, k, k + 1]]
            for a, b in ((0, 1), (1, 2), (2, 0)):
                n = int(abs(tri[b, 2] - tri[a, 2]) / RES) + 2
                t = np.linspace(0, 1, n)
                zz = tri[a, 2] + (tri[b, 2] - tri[a, 2]) * t
                yy = tri[a, 1] + (tri[b, 1] - tri[a, 1]) * t
                r = np.round((zz - z0) / RES).astype(int)
                ok = (r >= 0) & (r < rows)
                np.minimum.at(front, r[ok], yy[ok])
    return z0 + np.arange(rows) * RES, front


def blur(v, sigma_rows):
    k = np.arange(-3 * sigma_rows, 3 * sigma_rows + 1)
    g = np.exp(-0.5 * (k / sigma_rows) ** 2); g /= g.sum()
    return np.convolve(np.pad(v, len(k) // 2, mode="edge"), g, mode="valid")


def eye_keep(x, z):
    w = np.ones(len(x))
    for c in EYES:
        r = np.sqrt(((x - c.x) / EYE_A) ** 2 + ((z - c.z) / EYE_B) ** 2)
        w = np.minimum(w, smooth01(EYE_KEEP, EYE_FREE, r))
    return w


pos = gpos.copy()
zs, C0 = front_line(pos)
okc = np.isfinite(C0)
# the target: the old line re-timed (T(new z) = C0(old z))
mo = np.array([m[0] for m in ZMAP]); mn = np.array([m[1] for m in ZMAP])
tz = np.arange(FIT_Z[0] - Z_FADE, FIT_Z[1] + Z_FADE, RES)
ty = np.interp(np.interp(tz, mn, mo), zs[okc], C0[okc]) + DIP[1] * np.exp(-0.5 * ((tz - DIP[0]) / DIP[2]) ** 2)

# 1. nose and mouth down
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = y - np.interp(z, zs[okc], C0[okc])
w = (1 - smooth01(DROP_X[0], DROP_X[1], np.abs(x))) * (1 - smooth01(0.004, 0.012, depth)) * eye_keep(x, z)
dz = np.interp(z, [d[0] for d in DROP], [d[1] for d in DROP], left=0.0, right=0.0)
move = np.zeros((G, 3)); move[:, 2] = dz * w
pos += mesh_smooth(move)
print("drop: max %.4f" % np.abs(move[:, 2]).max())

# 2. the front line onto the target (y only)
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
nose = smooth01(NOSE_Z[0] - 0.004, NOSE_Z[0], z) * (1 - smooth01(NOSE_Z[1], NOSE_Z[1] + 0.004, z))
xa = NOSE_X[0] * nose + WIDE_X[0] * (1 - nose); xb = NOSE_X[1] * nose + WIDE_X[1] * (1 - nose)
w_x = 1 - smooth01(0, 1, (np.abs(x) - xa) / (xb - xa))
w_z = smooth01(FIT_Z[0] - Z_FADE, FIT_Z[0], z) * (1 - smooth01(FIT_Z[1], FIT_Z[1] + Z_FADE, z))
w_static = w_x * w_z * eye_keep(x, z)
for it in range(PASSES):
    zs, C = front_line(pos)
    T = np.interp(zs, tz, ty, left=np.nan, right=np.nan)
    D = np.where(np.isfinite(T) & np.isfinite(C), T - C, 0.0)
    D = blur(D, max(1, int(Z_BLUR / RES)))
    Cf = np.where(np.isfinite(C), C, 1.0)
    d_v = np.interp(pos[:, 2], zs, D)
    depth = pos[:, 1] - np.interp(pos[:, 2], zs, Cf)
    m = np.zeros((G, 3)); m[:, 1] = d_v * w_static * (1 - smooth01(DEPTH[0], DEPTH[1], depth)) * GAIN
    m = mesh_smooth(m)
    pos += m
    sel = np.isfinite(T) & np.isfinite(C) & (zs > FIT_Z[0]) & (zs < FIT_Z[1])
    print("pass %d: max move %.4f, residual max %.4f mean %.4f" % (it, np.abs(m).max(), np.abs((T - C)[sel]).max(), np.abs((T - C)[sel]).mean()))
zs, C = front_line(pos)
for zz in np.arange(0.95, 0.869, -0.0025):
    print("z=%.4f old %.4f new %.4f target %.4f" % (zz, np.interp(zz, zs[okc], C0[okc]), np.interp(zz, zs, C), np.interp(zz, tz, ty)))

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
