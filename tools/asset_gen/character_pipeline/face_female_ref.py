"""The female face base's eyes, nose, mouth, ears and side line (2026-12-12: human_female_001), as the male's
(face_lines.py, face_nasion.py, face_profile_ref.py) but in one pass, onto a drawn female reference profile.

REF is the reference picture's front line (the face looking left; px, y down): (row, column of the first skin pixel),
from the nose bridge (above row 130 the hair covers it) to the chin's underside. It is placed on the face by the nose
tip (row 236 -> NOSE_TIP_Z) and the chin's underside (row 564 -> 0.866), ROW_SCALE per pixel both ways (columns ->
y), tilted by SHEAR (the picture's head is pitched a little: the bridge's top lands on the face's present line, the
chin's underside a little forward of it). Above the bridge the line fades into the face's own (the nose root, behind
it the eye cavities).
Shapes kept from the picture: the bridge into a rounded tip, the underside of the nose sloping back to the upper lip,
the upper lip upright then rounding back into the mouth, the lower lip a rounded bump, the hollow under it, then a
straight slope back to a small chin.

1. Eyes down EYE_DROP (the eye regions with the brow paint; eyes.json plate placements and face_shape.eye_z too).
2. Down (z), so the paint follows: the nose and the mouth by DROP(z) onto the picture's heights (the front skin,
   narrow in x; the eyes kept); the ears (v2_ears.mesh_ear_weights) by EAR_DROP, spread a little onto the skin round them.
3. Jaw: the jaw's lower edge seen from the side (as face_lines.py, the edge taken off the skin facing down: the female
   jaw rounds into the neck) moved up or down onto the drawn jaw line USER_JAW: straight back from the chin to the
   jaw's corner, then steeply up to under the ear; behind its end the move fades out.
4. Forward / back (y only), as profile_face.py: the front line onto the drawn line USER_FRONT (over the picture's).
5. Lips (y only): the front skin snapped onto the picture's line at each vertex's height, unblurred (the upper lip's
   round corner, the lower lip a broad bump, not a point); LIPS sets the mouth line back a little.
Every shape key takes the same move. Moved vertices get new smooth normals. Paint follows the UV.

Usage: blender -b --factory-startup --python face_female_ref.py -- <face model.glb> <out dir>
  human_female_001: ... -- <git human_female_001/model.glb before this edit> assets/characters/v2/face/human_female_001
Always start from the face before this edit (git history), not from an earlier output.
Writes <out dir>/model.glb and updates <out dir>/eyes.json (its plate placements, by EYE_DROP; run once per source).
"""
import bpy, sys, os, json, numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import v2_ears

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUTDIR = argv[0], argv[1]

REF = [
    (130, 185), (133, 185), (136, 184), (139, 184), (142, 183), (145, 182), (148, 182), (151, 181), (154, 179),
    (157, 178), (160, 176), (163, 174), (166, 172), (169, 170), (172, 168), (175, 166), (178, 164), (181, 161),
    (184, 158), (187, 154), (190, 150), (193, 146), (196, 142), (199, 138), (202, 134), (205, 130), (208, 125),
    (211, 121), (214, 117), (217, 113), (220, 109), (223, 105), (226, 101), (229, 97), (232, 95), (235, 95),
    (238, 95), (241, 95), (244, 97), (247, 98), (250, 100), (253, 102), (256, 103), (259, 105), (262, 107),
    (265, 109), (268, 110), (271, 112), (274, 113), (277, 115), (280, 115), (283, 117), (286, 119), (289, 122),
    (292, 124), (295, 126), (298, 128), (301, 130), (304, 133), (307, 135), (310, 137), (313, 139), (316, 141),
    (319, 141), (322, 142), (325, 143), (328, 144), (331, 144), (334, 145), (337, 146), (340, 146), (343, 147),
    (346, 147), (349, 148), (352, 148), (355, 149), (358, 149), (361, 150), (364, 152), (367, 154), (370, 156),
    (373, 158), (376, 160), (379, 164), (382, 169), (385, 174), (388, 179), (391, 180), (394, 179), (397, 178),
    (400, 176), (403, 176), (406, 175), (409, 174), (412, 173), (415, 173), (418, 172), (421, 174), (424, 176),
    (427, 178), (430, 181), (433, 183), (436, 185), (439, 188), (442, 189), (445, 190), (448, 191), (451, 192),
    (454, 193), (457, 194), (460, 195), (463, 196), (466, 197), (469, 198), (472, 199), (475, 199), (478, 200),
    (481, 201), (484, 202), (487, 203), (490, 203), (493, 204), (496, 205), (499, 206), (502, 206), (505, 207),
    (508, 208), (511, 209), (514, 210), (517, 210), (520, 211), (523, 212), (526, 213), (529, 213), (532, 214),
    (535, 215), (538, 216), (541, 217), (544, 217), (547, 218), (550, 220), (553, 223), (556, 226), (559, 228),
    (562, 231),
]
NOSE_TIP_Z = 0.8985
ROW_TIP, ROW_CHIN = 236, 564
ROW_SCALE = (NOSE_TIP_Z - 0.866) / (ROW_CHIN - ROW_TIP)
CHIN_FORWARD = 0.001                       # the chin's underside (row 360) this far forward of the face's line
FIT_Z = (0.8645, 0.919)
Z_FADE = 0.004

EYE_DROP = 0.0055
EYES0 = [(0.0256, -0.02262, 0.92347), (-0.0253, -0.02367, 0.92358)]   # eyes.json sides.*.centre before
EYE_A, EYE_B = 0.0195, 0.0108
EYE_FULL, EYE_ZERO = 1.7, 2.7
EYE_KEEP, EYE_FREE = 0.98, 1.12

DROP = [(0.869, 0.0), (0.876, -0.002), (0.8835, -0.0035), (0.8865, -0.0034), (0.892, -0.0038), (0.895, -0.0045),
        (0.904, -0.0055), (0.911, -0.004), (0.919, 0.0)]
# (old z, down) onto the picture's heights: the lower lip 0.8805, the mouth 0.8831, the upper lip's foot 0.8905, the tip 0.8985
DROP_X = (0.012, 0.020)
EAR_DROP = 0.008
EAR_SPREAD = 4
EAR_SCALE = (0.92, 0.66)                   # the ear smaller (y, z): to the picture's proportions (1.4 tall to 1 wide)
EAR_ANCHOR = (0.0212, 0.9121)              # (y, z) after EAR_DROP: the ear's front root, its middle height
EAR_OVAL = ((0.0322, 0.9121), (0.0125, 0.0240), (1.0, 1.5))
# the side view's oval round the ear (centre, radii, wholly / no move): the skin round it follows the ear in
EAR_SIDE_X = (0.018, 0.026)                # |x|: the head's side only
EAR_PICTURE =os.path.join(os.path.dirname(os.path.abspath(__file__)), "reference", "ear_female_001.png")

# The line drawn (red) on the 2026-12-13 side view of this face, read back into model space (final coordinates,
# the face looking -y): it overrides the picture's line where it runs.
USER_FRONT = [
    (0.9209, -0.0338), (0.9196, -0.0336), (0.9182, -0.0336), (0.9169, -0.0336), (0.9156, -0.0336), (0.9142, -0.0338),
    (0.9129, -0.0342), (0.9116, -0.0344), (0.9102, -0.0349), (0.9089, -0.0356), (0.9076, -0.0362), (0.9062, -0.0371),
    (0.9049, -0.0382), (0.9036, -0.0393), (0.9022, -0.0407), (0.9009, -0.0422), (0.8996, -0.0422), (0.8982, -0.0418),
    (0.8969, -0.0409), (0.8956, -0.0400), (0.8942, -0.0389), (0.8929, -0.0380), (0.8916, -0.0373), (0.8902, -0.0369),
    (0.8889, -0.0364), (0.8876, -0.0362), (0.8862, -0.0362), (0.8849, -0.0351), (0.8836, -0.0336), (0.8796, -0.0322),
    (0.8782, -0.0311), (0.8769, -0.0300), (0.8756, -0.0291), (0.8742, -0.0287), (0.8729, -0.0282), (0.8716, -0.0278),
    (0.8702, -0.0273), (0.8689, -0.0269), (0.8676, -0.0264), (0.8662, -0.0260), (0.8649, -0.0249), (0.8638, -0.0233),
]
# (z, y): the side line from the nose bridge down round the chin
USER_JAW = [
    (-0.0233, 0.8638), (-0.0216, 0.8633), (-0.0198, 0.8638), (-0.0180, 0.8644), (-0.0162, 0.8651), (-0.0144, 0.8660),
    (-0.0127, 0.8667), (-0.0109, 0.8676), (-0.0091, 0.8682), (-0.0073, 0.8691), (-0.0056, 0.8698), (-0.0038, 0.8707),
    (-0.0020, 0.8716), (-0.0002, 0.8724), (0.0016, 0.8731), (0.0033, 0.8740), (0.0051, 0.8749), (0.0069, 0.8758),
    (0.0087, 0.8767), (0.0104, 0.8778), (0.0122, 0.8787), (0.0140, 0.8796), (0.0158, 0.8804), (0.0176, 0.8816),
    (0.0193, 0.8831), (0.0211, 0.8856), (0.0229, 0.8887), (0.0247, 0.8916), (0.0264, 0.8947),
]
# (y, z): the jaw's lower edge from the chin's underside straight back to the jaw's corner (y 0.0176), then up
# steeply behind it to under the ear's back
JAW_FADE_Y = 0.004                         # behind the drawn line's end the move fades out over this
JAW_ABOVE, JAW_BELOW = (0.003, 0.014), (0.002, 0.006)
JAW_BELOW_STRETCH = 3.0                    # lowering: the skin below spreads over at least this times the move

RES = 0.0002
DEPTH = (0.0015, 0.007)
NOSE_Z = (0.893, 0.92)
NOSE_X, WIDE_X = (0.003, 0.011), (0.008, 0.024)
PASSES, GAIN = 10, 0.9
Z_BLUR = 0.0005
MESH_SMOOTH = 1

SNAP_Z = (0.8745, 0.8935)                 # the lips: from the hollow under the lower lip to under the nose
SNAP_PASSES = 8
SNAP_DEPTH = (0.0008, 0.0025)
LIPS = [(0.8836, -0.0006, 0.0005)]
# (centre z, forward, sigma z) after the snap: the mouth line set back a little between the lips
LIP_X = (0.008, 0.015)
LIP_DEPTH = (0.004, 0.010)


def smooth01(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
head = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_")][0]
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
# 0. the ears' drawn lines replaced by the ear picture (on the source head, before any move; paint follows the UV)
v2_ears.paint_ears(head, picture=v2_ears.EarPicture(EAR_PICTURE))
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


EYES = [(cx, cy, cz - EYE_DROP) for cx, cy, cz in EYES0]


def eye_keep(x, z):
    w = np.ones(len(x))
    for cx, _, cz in EYES:
        r = np.sqrt(((x - cx) / EYE_A) ** 2 + ((z - cz) / EYE_B) ** 2)
        w = np.minimum(w, smooth01(EYE_KEEP, EYE_FREE, r))
    return w


def face_normals(pos):
    out = []
    for f in me.polygons:
        p = pos[[rep[v] for v in f.vertices]]
        n = np.cross(p[1] - p[0], p[2] - p[0]); out.append(n / (np.linalg.norm(n) + 1e-12))
    return np.array(out)


pos = gpos.copy()

# 1. eyes down
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
w = np.zeros(G)
for cx, _, cz in EYES0:
    r = np.sqrt(((x - cx) / EYE_A) ** 2 + ((z - cz) / EYE_B) ** 2)
    w = np.maximum(w, 1 - smooth01(EYE_FULL, EYE_ZERO, r))
w *= (y < 0.02)
move = np.zeros((G, 3)); move[:, 2] = -EYE_DROP * w
pos += mesh_smooth(move, 2)
print("eyes: %d groups moved" % (w > 1e-4).sum())

# 2. nose, mouth and ears down
zs, C0 = front_line(pos)
okc = np.isfinite(C0)
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = y - np.interp(z, zs[okc], C0[okc])
w = (1 - smooth01(DROP_X[0], DROP_X[1], np.abs(x))) * (1 - smooth01(0.004, 0.012, depth)) * eye_keep(x, z)
move = np.zeros((G, 3)); move[:, 2] = np.interp(z, [d[0] for d in DROP], [d[1] for d in DROP], left=0.0, right=0.0) * w
pos += mesh_smooth(move)
print("drop: max %.4f" % np.abs(move[:, 2]).max())
ear_w, _ = v2_ears.mesh_ear_weights(head)
ew = np.zeros(G); np.maximum.at(ew, rep, ear_w)
move = np.zeros((G, 3)); move[:, 2] = -EAR_DROP * ew
move = mesh_smooth(move, EAR_SPREAD)
move[:, 2] = np.minimum(move[:, 2], -EAR_DROP * ew)
pos += move
print("ears: %d groups wholly, max %.4f" % ((ew > 0.99).sum(), np.abs(move[:, 2]).max()))
# the ear smaller in the side view (y, z) toward its front root, the skin round it following (the oval)
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
(oc_y, oc_z), (or_y, or_z), (o_in, o_out) = EAR_OVAL
r = np.sqrt(((y - oc_y) / or_y) ** 2 + ((z - oc_z) / or_z) ** 2)
w = np.maximum(ew, (1 - smooth01(o_in, o_out, r)) * smooth01(EAR_SIDE_X[0], EAR_SIDE_X[1], np.abs(x)))
move = np.zeros((G, 3))
move[:, 1] = (EAR_SCALE[0] - 1) * (y - EAR_ANCHOR[0]) * w
move[:, 2] = (EAR_SCALE[1] - 1) * (z - EAR_ANCHOR[1]) * w
pos += move
print("ear smaller: %d groups, max %.4f" % ((w > 1e-4).sum(), np.abs(move).max()))

# the picture placed on the face: rows -> z by the nose tip and the chin's underside, columns -> y from the bridge's
# top, sheared so the chin's underside lands CHIN_FORWARD ahead of the face's line
zs, C1 = front_line(pos)
ok1 = np.isfinite(C1)
rows = np.array([r[0] for r in REF], float); cols = np.array([r[1] for r in REF], float)
rz = NOSE_TIP_Z - (rows - ROW_TIP) * ROW_SCALE
top, bot = 0, len(REF) - 2                  # the bridge's top and the chin's underside
y_top = np.interp(rz[top], zs[ok1], C1[ok1])
y_bot = np.interp(rz[bot], zs[ok1], C1[ok1]) - CHIN_FORWARD
plain = (cols - cols[top]) * ROW_SCALE
shear = ((y_bot - y_top) - plain[bot]) / (rows[bot] - rows[top])
ry = y_top + plain + shear * (rows - rows[top])
print("shear %.7f per row (%.4f over the picture)" % (shear, shear * (rows[bot] - rows[top])))


# 3. jaw: seen from the side, the jaw's lower edge (the lowest skin facing down at each depth y, over both halves; the
#    female's jaw has no hard edge, it rounds into the neck) moved up or down onto the picture's straight jaw line,
#    carried on straight back to the jaw angle JAW_ANGLE_Y; behind it the move fades out by JAW_BACK_Y
FN = face_normals(pos)
vn = np.zeros((G, 3))
for fi, f in enumerate(me.polygons):
    for vi in f.vertices: vn[rep[vi]] += FN[fi]
vn /= np.linalg.norm(vn, axis=1, keepdims=True) + 1e-12
under = (vn[:, 2] < -0.3) & (pos[:, 2] > 0.862) & (pos[:, 2] < 0.905)
jy0, jy1 = USER_JAW[0][0], USER_JAW[-1][0]
ey = np.arange(jy0, jy1 + JAW_FADE_Y + 1e-6, 0.001)
ez = np.array([pos[under & (np.abs(pos[:, 1] - v) < 0.0012), 2].min() if (under & (np.abs(pos[:, 1] - v) < 0.0012)).any() else np.nan for v in ey])
ok = np.isfinite(ez); ez = np.interp(ey, ey[ok], ez[ok])
line = np.interp(ey, [p[0] for p in USER_JAW], [p[1] for p in USER_JAW])
lift = (line - ez) * (1 - smooth01(jy1, jy1 + JAW_FADE_Y, ey))
for a_, b_, c_ in zip(ey, ez, lift): print("jaw y %.4f edge %.4f move %+.4f" % (a_, b_, c_))
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
edge = np.interp(y, ey, ez); lv = np.interp(y, ey, lift, left=0.0, right=0.0)
dz = z - edge
below = np.maximum(JAW_BELOW[1], JAW_BELOW_STRETCH * np.maximum(-lv, 0.0))
w = np.where(dz >= 0, 1 - smooth01(JAW_ABOVE[0], JAW_ABOVE[1], dz), 1 - smooth01(JAW_BELOW[0], below, -dz))
move = np.zeros((G, 3)); move[:, 2] = lv * w
pos += mesh_smooth(move, 2)
print("jaw: max up %.4f, down %.4f" % ((lv * w).max(), -(lv * w).min()))

# 4. the front line onto the picture's line (y only)
# above the bridge's top: the face's own line, joined smoothly
up = np.arange(rz[top] + RES, FIT_Z[1] + Z_FADE + RES, RES)
up_y = np.interp(up, zs[ok1], C1[ok1]) + (ry[top] - y_top)
tz = np.concatenate([rz[::-1], up]); ty = np.concatenate([ry[::-1], up_y])
# the drawn line over the picture's where it runs; above its top the face's own line, joined smoothly
uz = np.array([p[0] for p in USER_FRONT][::-1]); uy = np.array([p[1] for p in USER_FRONT][::-1])
up = np.arange(uz[-1] + RES, FIT_Z[1] + Z_FADE + RES, RES)
up_y = np.interp(up, zs[ok1], C1[ok1]) + (uy[-1] - np.interp(uz[-1], zs[ok1], C1[ok1]))
tz = np.concatenate([uz, up]); ty = np.concatenate([uy, up_y])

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
# 5. lips: the front skin snapped onto the picture's line at each vertex's own height (y only, no blur, not smoothed
#    over the mesh: the fit's smoothing squares the upper lip off and leaves the lower lip a point), then the mouth
#    line set back a little
x = pos[:, 0]
w_snap = (1 - smooth01(LIP_X[0], LIP_X[1], np.abs(x))) * smooth01(SNAP_Z[0] - 0.002, SNAP_Z[0], pos[:, 2]) \
    * (1 - smooth01(SNAP_Z[1], SNAP_Z[1] + 0.002, pos[:, 2]))
for it in range(SNAP_PASSES):
    zs, C = front_line(pos)
    T = np.interp(zs, tz, ty, left=np.nan, right=np.nan)
    D = np.where(np.isfinite(T) & np.isfinite(C), T - C, 0.0)
    Cf = np.where(np.isfinite(C), C, 1.0)
    depth = pos[:, 1] - np.interp(pos[:, 2], zs, Cf)
    m = np.interp(pos[:, 2], zs, D) * w_snap * (1 - smooth01(SNAP_DEPTH[0], SNAP_DEPTH[1], depth))
    pos[:, 1] += m
    sel = np.isfinite(T) & np.isfinite(C) & (zs > SNAP_Z[0]) & (zs < SNAP_Z[1])
    print("snap %d: max move %.4f, residual max %.4f mean %.4f" % (it, np.abs(m).max(), np.abs((T - C)[sel]).max(), np.abs((T - C)[sel]).mean()))
zs, C = front_line(pos)
okl = np.isfinite(C)
x, y, z = pos[:, 0], pos[:, 1], pos[:, 2]
depth = y - np.interp(z, zs[okl], C[okl])
wx = (1 - smooth01(LIP_X[0], LIP_X[1], np.abs(x))) * (1 - smooth01(LIP_DEPTH[0], LIP_DEPTH[1], depth))
fwd = np.zeros(G)
for cz, amount, sigma in LIPS:
    fwd += amount * np.exp(-0.5 * ((z - cz) / sigma) ** 2)
pos[:, 1] -= fwd * wx
print("lips: max forward %.4f, back %.4f" % ((fwd * wx).max(), -(fwd * wx).min()))

zs, C = front_line(pos)
zs0, Cg = front_line(gpos)
okg = np.isfinite(Cg)
for zz in np.arange(0.935, 0.865, -0.0015):
    print("z=%.4f orig %.4f new %.4f target %.4f" % (zz, np.interp(zz, zs0[okg], Cg[okg]), np.interp(zz, zs, C), np.interp(zz, tz, ty, left=np.nan, right=np.nan)))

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
