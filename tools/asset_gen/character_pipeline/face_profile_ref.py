"""The male face base's side line fitted to a drawn reference (2026-12-12: human_male_001, after face_nasion.py).

REF is the reference picture's front line (the face looking left; px, y down): (row, column of the first skin pixel).
It is placed on the face by landmarks (rows -> heights, piecewise linear): the nose root's dip (row 90) at the eye
line, the nose tip (row 186) at NOSE_TIP_Z, the chin's underside (row 431) at 0.866; columns -> y at COL_SCALE per
pixel, the nose root (row 90, column 116) kept where the face has it (the nose tip lands where it was, the chin comes
forward a little).
Shapes kept from the picture: the upper lip's front upright and then rounding back into the mouth, the lower lip's
front upright and then sloping back (not pointed), the hollow under it, the chin.

1. Down (z), so the paint follows: the nose and the mouth by DROP(z) onto the picture's heights (the front skin,
   narrow in x; the eyes kept); the ears (v2_ears.mesh_ear_weights) by EAR_DROP, spread a little onto the skin round them.
2. Forward / back (y only), as profile_face.py: the front line onto the picture's line.

Usage: blender -b --factory-startup --python face_profile_ref.py -- <face model.glb> <out dir>
  human_male_001: ... -- <git human_male_001/model.glb before this edit> assets/characters/v2/face/human_male_001
Always start from the face before this edit (git history), not from an earlier output. Writes <out dir>/model.glb.
"""
import bpy, sys, os, numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v2_ears

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]

REF = [
    (0, 94), (3, 94), (6, 93), (9, 93), (12, 93), (15, 93), (18, 93), (21, 93), (24, 94), (27, 94), (30, 94), (33, 95),
    (36, 96), (39, 98), (42, 99), (45, 100), (48, 101), (51, 102), (54, 104), (57, 105), (60, 106), (63, 107), (66, 108),
    (69, 109), (72, 111), (75, 112), (78, 113), (81, 114), (84, 115), (87, 115), (90, 116), (93, 115), (96, 115),
    (99, 113), (102, 112), (105, 111), (108, 109), (111, 108), (114, 106), (117, 105), (120, 103), (123, 100), (126, 98),
    (129, 96), (132, 94), (135, 91), (138, 89), (141, 87), (144, 85), (147, 82), (150, 80), (153, 78), (156, 75),
    (159, 73), (162, 71), (165, 68), (168, 65), (171, 62), (174, 59), (177, 56), (180, 52), (183, 49), (186, 47),
    (189, 48), (192, 50), (195, 52), (198, 54), (201, 56), (204, 57), (207, 59), (210, 61), (213, 64), (216, 67),
    (219, 70), (222, 73), (225, 76), (228, 79), (231, 82), (234, 85), (237, 88), (240, 92), (243, 95), (246, 97),
    (249, 97), (252, 97), (255, 98), (258, 98), (261, 98), (264, 99), (267, 99), (270, 99), (273, 99), (276, 100),
    (279, 101), (282, 105), (285, 109), (288, 113), (291, 117), (294, 121), (297, 125), (300, 127), (303, 127),
    (306, 127), (309, 127), (312, 127), (315, 127), (318, 127), (321, 127), (324, 128), (327, 130), (330, 133),
    (333, 136), (336, 139), (339, 142), (342, 145), (345, 146), (348, 147), (351, 147), (354, 148), (357, 149),
    (360, 149), (363, 150), (366, 151), (369, 151), (372, 152), (375, 153), (378, 153), (381, 154), (384, 155),
    (387, 155), (390, 156), (393, 157), (396, 157), (399, 158), (402, 158), (405, 159), (408, 160), (411, 160),
    (414, 161), (417, 164), (420, 170), (423, 175), (426, 180),
]
NOSE_TIP_Z = 0.9005
ROW_Z = [(0, 0.9215 + 90 * 0.000163), (90, 0.9215), (186, NOSE_TIP_Z), (431, 0.866)]   # (row, z)
COL_SCALE = 0.000145
ANCHOR = (90, 116)                         # (row, column) kept on the face's present line at that height (the nose root:
#                                          behind it the eye cavities would show)
DROP = [(0.870, 0.0), (0.878, -0.0008), (0.886, -0.0016), (0.8925, -0.0018), (0.9025, -0.002), (0.912, -0.0012), (0.9215, 0.0)]
DROP_X = (0.012, 0.020)
EAR_DROP = 0.003
EAR_SPREAD = 4                             # mesh smoothing passes spreading the ear's move onto the skin round it
FIT_Z = (0.869, 0.932)
Z_FADE = 0.004
RES = 0.0002
DEPTH = (0.0015, 0.007)
NOSE_Z = (0.896, 0.924)
NOSE_X, WIDE_X = (0.003, 0.011), (0.008, 0.024)
EYES = [Vector((0.0256, -0.02262, 0.92147)), Vector((-0.0253, -0.02367, 0.92158))]   # eyes.json sides.*.centre
EYE_A, EYE_B = 0.0195, 0.0108
EYE_KEEP, EYE_FREE = 0.98, 1.12
PASSES, GAIN = 10, 0.9
Z_BLUR = 0.0005
MESH_SMOOTH = 1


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


def mesh_smooth(move, passes=MESH_SMOOTH):
    for _ in range(passes):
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
rows = np.array([r[0] for r in REF], float); cols = np.array([r[1] for r in REF], float)
rz = np.interp(rows, [r[0] for r in ROW_Z], [r[1] for r in ROW_Z])
anchor_z = np.interp(ANCHOR[0], [r[0] for r in ROW_Z], [r[1] for r in ROW_Z])
ry = np.interp(anchor_z, zs[okc], C0[okc]) + (cols - ANCHOR[1]) * COL_SCALE
tz, ty = rz[::-1], ry[::-1]

# 1. nose, mouth and ears down
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = y - np.interp(z, zs[okc], C0[okc])
w = (1 - smooth01(DROP_X[0], DROP_X[1], np.abs(x))) * (1 - smooth01(0.004, 0.012, depth)) * eye_keep(x, z)
move = np.zeros((G, 3)); move[:, 2] = np.interp(z, [d[0] for d in DROP], [d[1] for d in DROP], left=0.0, right=0.0) * w
pos += mesh_smooth(move)
ear_w, _ = v2_ears.mesh_ear_weights(head)
ew = np.zeros(G); np.maximum.at(ew, rep, ear_w)
move = np.zeros((G, 3)); move[:, 2] = -EAR_DROP * ew
move = mesh_smooth(move, EAR_SPREAD)
move[:, 2] = np.minimum(move[:, 2], -EAR_DROP * ew)   # the ear itself whole, the spread only round it
pos += move
print("ears: %d groups wholly, max %.4f" % ((ew > 0.99).sum(), np.abs(move[:, 2]).max()))

# 2. the front line onto the picture's line (y only)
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
for zz in np.arange(0.935, 0.865, -0.0015):
    print("z=%.4f old %.4f new %.4f target %.4f" % (zz, np.interp(zz, zs[okc], C0[okc]), np.interp(zz, zs, C), np.interp(zz, tz, ty, left=np.nan, right=np.nan)))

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
