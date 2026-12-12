"""The face base's side profile fitted to a reference line (2026-12-12: human_male_001, forehead / nose / mouth / chin).

TARGET is the reference's front line seen from the side (the face looking -Y): y of the front-most point at each
height z, in the face base's coordinates (Blender Z-up, height 1.0). It was traced off the reference picture (a
side view of a male head) placed on the face base by its brow (the forehead's front-most point, z 0.9425,
y -0.0386) and the chin's underside (z 0.866), 0.000296 per pixel; the eye line and the cranium already sat on it.

Each pass rasterises the face base's side silhouette, takes its front line C(z), and moves every vertex forward /
back (y only) by TARGET(z) - C(z) (smoothed over z), weighted by
- its depth behind the front line at its height (the front skin moves fully, the cheeks behind it not),
- its distance from the middle (narrow at the nose, wider at the brow, mouth and chin),
- the eyes (eyes.json: the cavities and plates stay), and fading out above the forehead and at the jaw's underside.
The moves are smoothed over the mesh (co-located seam vertices as one). Every shape key takes the same move.
Moved vertices get new smooth normals. Paint (the nose and mouth lines) follows the UV, so it moves with the skin.

Usage: blender -b --factory-startup --python profile_face.py -- <face model.glb> <out dir>
  human_male_001: ... -- <git HEAD human_male_001/model.glb> assets/characters/v2/face/human_male_001
Always start from the face before this fit (git history), not from an earlier output.
Writes <out dir>/model.glb (export as thicken_face_neck.py: JPEG 92).
"""
import bpy, sys, os, numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]

TARGET = [
    (0.96, -0.0358), (0.9575, -0.0364), (0.955, -0.037), (0.9525, -0.0372), (0.95, -0.0376), (0.9475, -0.0382),
    (0.945, -0.0384), (0.9425, -0.0388), (0.94, -0.0388), (0.9375, -0.0376), (0.935, -0.0366), (0.9325, -0.0358),
    (0.93, -0.035), (0.9275, -0.035), (0.925, -0.036), (0.9225, -0.0376), (0.92, -0.0394), (0.9175, -0.0412),
    (0.915, -0.0434), (0.9125, -0.0458), (0.91, -0.0464), (0.9075, -0.0452), (0.905, -0.0428), (0.9025, -0.0406),
    (0.9, -0.0382), (0.8975, -0.0378), (0.895, -0.0378), (0.8925, -0.0352), (0.89, -0.0328), (0.8875, -0.0328),
    (0.885, -0.0316), (0.8825, -0.0296), (0.88, -0.029), (0.8775, -0.0284), (0.875, -0.0278), (0.8725, -0.0276),
    (0.87, -0.027), (0.8675, -0.0242),
]
Z_RANGE = (0.869, 0.958)            # the fit runs over these heights; outside it fades out over Z_FADE
Z_FADE = 0.004
RES = 0.0002                         # silhouette raster (face units per pixel)
DEPTH = (0.0015, 0.011)              # behind the front line: moved fully up to [0], not past [1]
NOSE_Z = (0.899, 0.928)              # the nose's heights: narrow in x
NOSE_X, WIDE_X = (0.003, 0.011), (0.008, 0.024)   # |x|: moved fully up to [0], not past [1]
EYES = [Vector((0.0256, -0.02262, 0.92347)), Vector((-0.0256, -0.02262, 0.92347))]  # eyes.json sides.*.centre
EYE_A, EYE_B = 0.0195, 0.0108        # eyes.json opening (a, b)
EYE_KEEP, EYE_FREE = 1.3, 1.9        # eye ellipse radius: kept inside EYE_KEEP, free past EYE_FREE
PASSES, GAIN = 6, 0.8
Z_BLUR = 0.0012                      # the per-height move, smoothed over z (sigma)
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

# co-located vertices (UV seams) move as one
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

tz = np.array([t[0] for t in TARGET])[::-1]; ty = np.array([t[1] for t in TARGET])[::-1]

# static weights
x, y, z = gpos[:, 0], gpos[:, 1], gpos[:, 2]
nose = smooth01(NOSE_Z[0] - 0.004, NOSE_Z[0], z) * (1 - smooth01(NOSE_Z[1], NOSE_Z[1] + 0.004, z))
xa = NOSE_X[0] * nose + WIDE_X[0] * (1 - nose); xb = NOSE_X[1] * nose + WIDE_X[1] * (1 - nose)
w_x = 1 - smooth01(0, 1, (np.abs(x) - xa) / (xb - xa))
w_z = smooth01(Z_RANGE[0] - Z_FADE, Z_RANGE[0], z) * (1 - smooth01(Z_RANGE[1], Z_RANGE[1] + Z_FADE, z))
w_eye = np.ones(G)
for c in EYES:
    r = np.sqrt(((x - c.x) / EYE_A) ** 2 + ((z - c.z) / EYE_B) ** 2)
    w_eye = np.minimum(w_eye, smooth01(EYE_KEEP, EYE_FREE, r))
w_static = w_x * w_z * w_eye


def front_line(pos):
    """C(z) on a grid: the side silhouette's front-most y per raster row (faces near the front only)."""
    z0, z1 = 0.86, 0.97
    rows = int((z1 - z0) / RES) + 1
    front = np.full(rows, np.inf)
    for f in faces:
        p = pos[f]
        if p[:, 1].min() > -0.01 or p[:, 2].max() < z0 or p[:, 2].min() > z1: continue
        for k in range(1, len(f) - 1):
            tri = p[[0, k, k + 1]]
            # each edge sampled densely enough: the front line is the min y per row over the triangle's edges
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
    pad = np.pad(v, len(k) // 2, mode="edge")
    return np.convolve(pad, g, mode="valid")


pos = gpos.copy()
for it in range(PASSES):
    zs, C = front_line(pos)
    T = np.interp(zs, tz, ty, left=np.nan, right=np.nan)
    D = np.where(np.isfinite(T) & np.isfinite(C), T - C, 0.0)
    D = blur(D, max(1, int(Z_BLUR / RES)))
    Cf = np.where(np.isfinite(C), C, 1.0)
    d_v = np.interp(pos[:, 2], zs, D)
    depth = pos[:, 1] - np.interp(pos[:, 2], zs, Cf)
    w = w_static * (1 - smooth01(DEPTH[0], DEPTH[1], depth))
    move = d_v * w * GAIN
    for _ in range(MESH_SMOOTH):
        move = np.array([0.5 * move[k] + 0.5 * move[adj[k]].mean() if len(adj[k]) else move[k] for k in range(G)])
    pos[:, 1] += move
    sel = np.isfinite(T) & np.isfinite(C) & (zs > Z_RANGE[0]) & (zs < Z_RANGE[1])
    print("pass %d: max move %.4f, residual max %.4f mean %.4f" % (it, np.abs(move).max(), np.abs((T - C)[sel]).max(), np.abs((T - C)[sel]).mean()))

zs, C = front_line(pos)
for zz in np.arange(0.955, 0.866, -0.005):
    print("z=%.3f front %.4f target %.4f" % (zz, np.interp(zz, zs, C), np.interp(zz, tz, ty)))

total = pos - gpos
print("moved: %d vertex groups, max %.4f" % ((np.abs(total[:, 1]) > 1e-5).sum(), np.abs(total[:, 1]).max()))
old = {name: [blk.data[i].co.copy() for i in range(N)] for name, blk in kb.items()}
for i in range(N):
    d = h3i @ Vector(total[rep[i]])
    for name, blk in kb.items():
        blk.data[i].co = old[name][i] + d
for i, v in enumerate(me.vertices): v.co = kb["Basis"].data[i].co
me.update()
# normals: the glTF import keeps the old ones as custom normals; where the surface moved, new smooth normals
old_n = [Vector(c.vector) for c in me.corner_normals]
fn = [Vector() for _ in range(G)]
for f in me.polygons:
    for vi in f.vertices: fn[rep[vi]] += f.normal * f.area
moved = set(np.nonzero(np.abs(total[:, 1]) > 1e-6)[0].tolist())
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
