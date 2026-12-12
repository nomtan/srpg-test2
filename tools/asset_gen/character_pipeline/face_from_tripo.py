"""Face base from a Tripo head: the male face base (human_male_001) re-shaped after a Tripo head-with-hair and
its ears re-painted (2026-12-10: assets/characters/tripo/hair/007, its face contour and ears).

Usage: blender -b -P face_from_tripo.py -- <face base model.glb (the original)> <tripo model.glb> <scale> <sx,sy,sz> <out dir> [preview 0/1]
  007: blender -b -P face_from_tripo.py -- <git HEAD human_male_001/model.glb> assets/characters/tripo/hair/007/model.glb
       0.235 0,0.05,0.465 assets/characters/v2/face/human_male_001
  001-test (2026-12-11, in use: hair_001's head): ... assets/characters/tripo/hair/001-test/model.glb 0.2257 0,0.06,0.49
       assets/characters/v2/face/human_male_001
Always start from the original face base (git history), not from an earlier output.

The Tripo head is placed as the hair parts are (p' = scale * (p - source_ear) + target_ear, hair_v2/place_hair.py).
Everything the other parts depend on stays: the cranium above the eyes and the back of the head (the hair parts
are fitted to the female face base, the same head), the eye region (eyes.json: the cavities and plates), the neck
loop (the body seam), the skeleton and skin, the UV and the materials.
- Lower face: each vertex in the region (eyes / cranium / back / neck faded out) moves onto the Tripo skin (faces
  painted in skin colour, hair_v2/cut_hair_by_color.py's test) along its normal, else to the nearest point; faces
  turned down get no target of their own and are filled in from around; the moves are smoothed over the mesh
  (co-located seam vertices as one), then weighted. Moved vertices get new smooth normals (the glTF import keeps the
  old ones as custom normals). Paint: the face base's own (FACE_PAINT 0: Tripo's line art and the streaky brown it
  paints under the jaw land off the face base's lines; its mouth sits higher, so the face base's nose and mouth
  stay); the underside of the jaw goes plain (the face base's old jaw-line shadow came into sight).
- Ears: the face base's ear (the ear_pointed vertices and the lobe under them) affine-fitted to Tripo's ear (ICP
  both ways, pulled lightly towards the identity), the rings round it taking the move in steps and smoothed. Every
  shape key keeps its own move, ear_pointed's turned with the ear. Paint: the ear and its rings plain skin, then
  Tripo's ear paint baked (Cycles, selected to active, Tripo's texture islands grown first: dark gutters) on the
  faces turned out sideways, not where Tripo's hair lies on the ear, not on texels in hair colour, the darkest
  lifted, its skin matched to the face base's skin median (the body's skin_tint and the skin tones are set against it).
Writes <out dir>/model.glb (export as build_v2_parts.export_glb: JPEG 92). preview 1: also <out dir>/preview.blend.
"""
import bpy, sys, os, math, colorsys, numpy as np, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
BASE, SRC, SC, T, OUTDIR = argv[0], argv[1], float(argv[2]), Vector(map(float, argv[3].split(","))), argv[4]
PREVIEW = len(argv) > 5 and argv[5] == "1"
B_EAR = Vector((0, 0.036, 0.918))
EYES = [Vector((0.0256, -0.02262, 0.92347)), Vector((-0.0256, -0.02262, 0.92347))]  # eyes.json sides.*.centre
EYE_A, EYE_B = 0.0195, 0.0108       # eyes.json opening (a, b)
EYE_KEEP, EYE_FREE = 1.7, 2.5        # eye ellipse radius: kept inside EYE_KEEP, free past EYE_FREE
NECK_KEEP, NECK_FREE = 0.858, 0.872  # z: the neck loop (0.855) stays
TOP_FREE, TOP_KEEP = 0.915, 0.935    # z: the cranium stays above TOP_KEEP
BACK_FREE, BACK_KEEP = 0.030, 0.050  # y: the back of the head stays behind BACK_KEEP
EAR_RINGS = 3
LOBE = (0.0435, 0.02, 0.897)          # the lobe: |x| beyond, |y - ear centre| within, z above
EAR_BOX = (0.040, 0.026, 0.026)      # Tripo's ear: skin faces with |x| beyond, and within (y, z) of the face base's ear centre
EAR_ICP, EAR_REG, EAR_SNAP = 20, 0.3, 0.0       # EAR_SNAP: onto Tripo's ear along the normal after the fit (0: affine only; its deep concha crumples the face base's ear)
EAR_PLAIN = (1.0, 1.0, 1.0, 0.5)         # the face base's paint on the ear and its rings goes plain skin (its ear lines no longer fit)
EAR_LINE_FLOOR = 0.5                 # the ear's darkest texels lifted to this of its skin
EAR_SMOOTH = 6
EAR_PAINT = (1.0,)                   # Tripo's paint on the ear (ring 0) and the rings round it (behind it Tripo has hair)
EAR_BACK = (0.15, 0.45)              # normal.y: the ear paint fades out on faces turned back
EAR_SIDE = (0.35, 0.65)              # |normal.x| (outward): the ear paint fades in over it
HAIR_TEXEL = (0.4, 0.55)             # a baked ear texel in hair colour: saturation over, value under
EAR_HAIR = (0.0015, 0.004)           # distance to Tripo's hair: the ear paint fades in over it
FACE_PAINT = 0.0                     # Tripo's paint on the lower face (0: the shape only; its line art lands off the face base's)
RAY = 0.016
SMOOTH = 20
FILL = 40
DOWN_SKIP = -0.4                     # normal.z below this: no target of its own
TEX_NECK = (0.864, 0.874)            # z: the paint fades in above the neck (the neck keeps the face base's shading)
TEX_TOP, TEX_BACK = (0.905, 0.925), (0.020, 0.040)
DILATE = 12
UNDER_JAW = (0.3, 0.55)              # -normal.z: the paint fades out over this on faces turned down
MOUTH, MOUTH_A, MOUTH_B = (0.0, 0.896), 0.018, 0.012  # (y below, z): the face base's nose and mouth keep their paint (Tripo's mouth sits higher)
LINE_FLOOR = 0.62
JAW_SHADE = 1.0                      # the underside of the jaw: the face base's median there, times this
BLUR = 5
PAINT_FROM = "skin"                  # "skin": skin faces only; "skin+dark": with the dark shading lines
CAGE = 0.006                         # bake rays start this far outside the face base (the shape already lies on the Tripo skin)


def smooth01(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=BASE)
head = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Head_")][0]
rig = [o for o in bpy.data.objects if o.type == "ARMATURE"][0]
hw = head.matrix_world.copy(); hwi = hw.inverted(); h3i = hwi.to_3x3()
me = head.data; kb = me.shape_keys.key_blocks
basis = [hw @ v.co for v in me.vertices]
N = len(basis)
normals = [(hw.to_3x3() @ v.normal).normalized() for v in me.vertices]

# --- the Tripo skin -----------------------------------------------------------------------------------
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=SRC)
src = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
M = Matrix.Translation(B_EAR) @ Matrix.Scale(SC, 4) @ Matrix.Translation(-T)
src.data.transform(M @ src.matrix_world); src.matrix_world = Matrix.Identity(4); src.name = "Src"
simg = [i for i in bpy.data.images if i.size[0] > 1000 and i.users and i.name.lower().find("human") < 0][-1]
W, H = simg.size; spx = np.array(simg.pixels[:]).reshape(H, W, 4)
sbm = bmesh.new(); sbm.from_mesh(src.data); uvl = sbm.loops.layers.uv.active


def classify(f):
    uvs = [l[uvl].uv.copy() for l in f.loops]; c = sum(uvs, Vector((0, 0))) / len(uvs); n = {"skin": 0, "hair": 0, "dark": 0}
    for u in [c] + [(c + u) / 2 for u in uvs]:
        r, g, b = spx[min(H - 1, int(u.y % 1 * H)), min(W - 1, int(u.x % 1 * W)), :3]; h, s, v = colorsys.rgb_to_hsv(r, g, b)
        n["dark" if v < 0.12 else ("skin" if (s < 0.42 and v > 0.45) or (0.048 < h < 0.2 and v > 0.45) else "hair")] += 1
    return max(n, key=n.get)


# the paint comes from skin and the dark shading lines on it (no holes under the jaw); the shape from skin only
cls = {f.index: classify(f) for f in sbm.faces}
low = {f.index for f in sbm.faces if f.calc_center_median().z < 0.80}
gbm = sbm.copy(); gbm.faces.ensure_lookup_table()
bmesh.ops.delete(gbm, geom=[f for f in gbm.faces if cls[f.index] != "skin" or f.index in low], context="FACES")
skin_bvh = BVHTree.FromBMesh(gbm)
hbm = sbm.copy(); hbm.faces.ensure_lookup_table()
bmesh.ops.delete(hbm, geom=[f for f in hbm.faces if cls[f.index] != "hair"], context="FACES")
hair_bvh = BVHTree.FromBMesh(hbm)
print("tripo skin faces", len(gbm.faces))
bmesh.ops.delete(sbm, geom=[f for f in sbm.faces if cls[f.index] != PAINT_FROM and (PAINT_FROM == "skin" or cls[f.index] == "hair") or f.index in low], context="FACES")
bmesh.ops.delete(sbm, geom=[v for v in sbm.verts if not v.link_faces], context="VERTS")
sbm.to_mesh(src.data); src.data.update()
print("tripo paint faces", len(sbm.faces))

# --- weights ------------------------------------------------------------------------------------------
def eye_r(p):
    return min(math.hypot((p.x - e.x) / EYE_A, (p.z - e.z) / EYE_B) for e in EYES)


ear = {i for i in range(N) if (kb["ear_pointed"].data[i].co - kb["Basis"].data[i].co).length > 1e-4}
# co-located vertices (UV seams) as one: groups by position
key = lambda p: (round(p.x, 6), round(p.y, 6), round(p.z, 6))
groups = {}
for i, p in enumerate(basis): groups.setdefault(key(p), []).append(i)
rep = {i: key(p) for i, p in enumerate(basis)}
adj = {k: set() for k in groups}
for e in me.edges:
    a, b = rep[e.vertices[0]], rep[e.vertices[1]]
    if a != b: adj[a].add(b); adj[b].add(a)
ear_core = {rep[i] for i in ear}
# ear_pointed moves only the upper ear: the lobe below it (out from the head, under its lowest vertex) joins
ez = min(pos_ := [basis[i] for i in ear], key=lambda p: p.z).z if ear else 0
ear_core |= {rep[i] for i, p in enumerate(basis) if abs(p.x) > LOBE[0] and abs(p.y - B_EAR.y) < LOBE[1] and LOBE[2] < p.z <= ez + 0.002}
ear_ring = {k: 0 for k in ear_core}  # ring index from the ear (0: the ear_pointed vertices)
for r in range(1, EAR_RINGS + 1):
    for k in [n for k in ear_ring if ear_ring[k] == r - 1 for n in adj[k] if n not in ear_ring]: ear_ring[k] = r
ear_k = set(ear_ring)
pos = {k: basis[g[0]] for k, g in groups.items()}


def mouth_r(p):
    return math.hypot(p.x / MOUTH_A, (p.z - MOUTH[1]) / MOUTH_B) if p.y < MOUTH[0] else 9.0


def region(p, z_low, top=None, back=None):
    top = top or (TOP_FREE, TOP_KEEP); back = back or (BACK_FREE, BACK_KEEP)
    w = smooth01(EYE_KEEP, EYE_FREE, eye_r(p))
    w *= 1 - smooth01(*top, p.z)
    w *= 1 - smooth01(*back, p.y)
    w *= smooth01(*z_low, p.z)
    return w


geo_w = {k: (0.0 if k in ear_k else region(p, (NECK_KEEP, NECK_FREE))) for k, p in pos.items()}
nrm = {k: sum((normals[i] for i in g), Vector()).normalized() for k, g in groups.items()}

# --- moves onto the Tripo skin ------------------------------------------------------------------------
# targets: along the normal (else the nearest point), not for faces turned down (the underside of the jaw
# would catch Tripo's neck or chin at random): those are filled in from around
move = {}
for k, p in pos.items():
    if geo_w[k] <= 0 or nrm[k].z < DOWN_SKIP: continue
    n = nrm[k]; best = None
    for d in (n, -n):
        loc, _, _, dist = skin_bvh.ray_cast(p, d, RAY)
        if loc is not None and (best is None or dist < best[1]): best = (loc - p, dist)
    if best is None:
        loc, _, _, dist = skin_bvh.find_nearest(p, RAY * 0.6)
        if loc is not None: best = (loc - p, dist)
    if best is not None: move[k] = best[0]
print("verts in region", sum(1 for w in geo_w.values() if w > 0), "with a target", len(move))
field = {k: move.get(k, Vector()) for k in pos}
for it in range(FILL):  # the rest of the region: the mean of its neighbours (targets fixed)
    field = {k: (field[k] if k in move or not adj[k] else sum((field[n] for n in adj[k]), Vector()) / len(adj[k])) for k in pos}
# the moves smoothed (Laplacian, half steps: Tripo's surface is noisy at the face base's scale), then weighted
for it in range(SMOOTH):
    field = {k: (field[k] if not adj[k] else field[k] * 0.5 + sum((field[n] for n in adj[k]), Vector()) / len(adj[k]) * 0.5) for k in pos}
final = {k: field[k] * geo_w[k] for k in pos}
# --- the ear: the face base's ear fitted onto Tripo's -------------------------------------------------
# per side: an affine fit (ICP both ways: ear vertex -> nearest Tripo ear point and Tripo ear point -> nearest
# ear vertex, pulled lightly towards the identity), then the ear vertices onto Tripo's ear along their normal;
# the rings round it take the move in steps (ring r: 1 - r / (EAR_RINGS + 1)), so the head round the ear stays
ring = {n for k in ear_k for n in adj[k]} - ear_k
ear_base_move = sum((final[k] for k in ring), Vector()) / max(1, len(ring))
ear_lin = {}
for side in (1, -1):
    ebm = gbm.copy(); ebm.faces.ensure_lookup_table()
    keep = lambda c: side * c.x > EAR_BOX[0] and abs(c.y - B_EAR.y) < EAR_BOX[1] and abs(c.z - B_EAR.z) < EAR_BOX[2]
    bmesh.ops.delete(ebm, geom=[f for f in ebm.faces if not keep(f.calc_center_median())], context="FACES")
    ebvh = BVHTree.FromBMesh(ebm)
    samples = np.array([tuple(f.calc_center_median()) for f in ebm.faces])
    core = [k for k in ear_core if side * pos[k].x > 0]
    P = np.array([tuple(pos[k]) for k in core]); A = np.eye(3); t = np.zeros(3)
    for it in range(EAR_ICP):
        Q = P @ A.T + t
        near = np.array([tuple(ebvh.find_nearest(Vector(q))[0]) for q in Q])
        kd = KDTree(len(Q)); [kd.insert(Vector(q), i) for i, q in enumerate(Q)]; kd.balance()
        back = [kd.find(Vector(q))[1] for q in samples]
        c = P.mean(0); X = np.vstack([P, P[back]]) - c; Y = np.vstack([near, samples]) - c  # about the ear's centre
        Xh = np.hstack([X, np.ones((len(X), 1))]); lam = EAR_REG * len(X) * float(np.mean(X * X))
        R = np.vstack([np.eye(3), np.zeros((1, 3))])  # pull A towards I, t free
        sol = np.linalg.solve(Xh.T @ Xh + lam * np.diag([1, 1, 1, 0]), Xh.T @ Y + lam * R)
        A = sol[:3].T; t = sol[3] + c - A @ c
    Q = P @ A.T + t
    print("ear side", side, "faces", len(ebm.faces), "affine", np.round(A, 3).tolist(), "t", np.round(t, 4).tolist(),
          "mean dist %.4f" % np.mean([ebvh.find_nearest(Vector(q))[3] for q in Q]))
    # onto the surface along the (affine) normal, smoothed over the ear
    An = np.linalg.inv(A).T; proj = {}
    for k, q in zip(core, Q):
        n = Vector(An @ np.array(tuple(nrm[k]))).normalized(); q = Vector(q); best = None
        for d in (n, -n):
            loc, _, _, dist = ebvh.ray_cast(q, d, max(EAR_SNAP, 1e-6))
            if loc is not None and (best is None or dist < best[1]): best = (loc - q, dist)
        proj[k] = best[0] if best and EAR_SNAP > 0 else Vector()
    for it in range(4):
        proj = {k: proj[k] * 0.5 + sum((proj[n] for n in adj[k] if n in proj), Vector()) * 0.5 / max(1, sum(1 for n in adj[k] if n in proj)) for k in proj}
    for k, q in zip(core, Q): final[k] = Vector(q) + proj[k] - pos[k]; ear_lin[k] = Matrix([list(r) for r in A])
    for k, r in ear_ring.items():
        if r == 0 or side * pos[k].x <= 0: continue
        f = 1 - r / (EAR_RINGS + 1); q = Vector(A @ np.array(tuple(pos[k])) + t)
        final[k] = (q - pos[k]) * f + ear_base_move * (1 - f)
for it in range(EAR_SMOOTH):  # the ear's edge to the head (the rings and the lobe's join) smoothed
    final = {k: (final[k] * 0.5 + sum((final[n] for n in adj[k]), Vector()) / len(adj[k]) * 0.5 if k in ear_ring and ear_ring[k] >= 1 else final[k]) for k in pos}
mx = max(v.length for v in final.values()); print("max move %.4f" % mx)
old = {name: [blk.data[i].co.copy() for i in range(N)] for name, blk in kb.items()}
h3 = hw.to_3x3()
for i in range(N):
    d = h3i @ final[rep[i]]; lin = ear_lin.get(rep[i])
    for name, blk in kb.items():
        delta = old[name][i] - old["Basis"][i]
        if lin is not None and name != "Basis": delta = h3i @ (lin @ (h3 @ delta))
        blk.data[i].co = old["Basis"][i] + d + delta
for i, v in enumerate(me.vertices): v.co = kb["Basis"].data[i].co
me.update()
# normals: the glTF import keeps the old ones as custom normals; where the surface moved they are the new
# smooth normals (co-located seam vertices as one, so no seam shows), elsewhere the old ones stay
old_n = [Vector(c.vector) for c in me.corner_normals]
fn = {}
for f in me.polygons:
    for vi in f.vertices: fn.setdefault(rep[vi], Vector()); fn[rep[vi]] += f.normal * f.area
moved = {k for k, v in final.items() if v.length > 1e-6}
moved |= {n for k in moved for n in adj[k]}
loop_n = [(fn[rep[l.vertex_index]].normalized() if rep[l.vertex_index] in moved else old_n[l.index]) for l in me.loops]
me.normals_split_custom_set(loop_n); me.update()

def raster(mesh, RW, RH, wfun):
    """Per-vertex weights (wfun(vertex index) -> 0..1) interpolated over the mesh's UV triangles: an RH x RW map."""
    out = np.zeros((RH, RW), np.float32); uvd = mesh.uv_layers.active.data; mesh.calc_loop_triangles()
    for t in mesh.loop_triangles:
        ws = [wfun(v) for v in t.vertices]
        if max(ws) <= 0: continue
        (ax, ay), (bx, by), (cx, cy) = [(uvd[l].uv.x * RW, uvd[l].uv.y * RH) for l in t.loops]
        x0, x1 = int(max(0, min(ax, bx, cx) - 2)), int(min(RW - 1, max(ax, bx, cx) + 2)); y0, y1 = int(max(0, min(ay, by, cy) - 2)), int(min(RH - 1, max(ay, by, cy) + 2))
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if x1 < x0 or y1 < y0 or abs(den) < 1e-12: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        w0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / den; w1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / den; w2 = 1 - w0 - w1
        m = (w0 > -0.1) & (w1 > -0.1) & (w2 > -0.1)
        val = np.clip(w0 * ws[0] + w1 * ws[1] + w2 * ws[2], 0, 1)
        sub = out[y0:y1 + 1, x0:x1 + 1]; sub[m] = np.maximum(sub[m], val[m])
    return out


# --- paint --------------------------------------------------------------------------------------------
# Tripo's texture gutters are dark: its islands are grown DILATE texels first, so a bake ray on a seam
# (the jaw line) never picks the gutter up
cov = raster(src.data, W, H, lambda v: 1.0) > 0
px = spx[:, :, :3].astype(np.float32) * cov[..., None]; filled = cov.copy()
for _ in range(DILATE):
    acc = np.zeros_like(px); cnt = np.zeros(filled.shape, np.float32)
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        acc += np.roll(np.roll(px, dy, 0), dx, 1); cnt += np.roll(np.roll(filled, dy, 0), dx, 1)
    grow = (~filled) & (cnt > 0)
    px[grow] = acc[grow] / cnt[grow][:, None]; filled |= grow
spx[:, :, :3] = px; simg.pixels.foreach_set(spx.astype(np.float32).ravel())
print("tripo texture islands grown, coverage %.3f" % cov.mean())
mats = [m for m in me.materials]
bimg = [n.image for n in mats[0].node_tree.nodes if n.type == "TEX_IMAGE" and n.image][0]
BW, BH = bimg.size
bake = bpy.data.images.new("bake", BW, BH, alpha=True); bake.generated_color = (0, 0, 0, 0)
for m in mats:
    nd = m.node_tree.nodes.new("ShaderNodeTexImage"); nd.image = bake; m.node_tree.nodes.active = nd
sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 1; sc.cycles.device = "CPU"
bk = sc.render.bake; bk.use_selected_to_active = True; bk.cage_extrusion = CAGE; bk.max_ray_distance = CAGE * 2.5; bk.margin = 4
bk.use_pass_direct = False; bk.use_pass_indirect = False; bk.use_pass_color = True
for o in bpy.context.view_layer.objects: o.select_set(False)
head.data.shape_keys.use_relative = True
src.select_set(True); head.select_set(True); bpy.context.view_layer.objects.active = head
bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_clear=False)
bp = np.array(bake.pixels[:]).reshape(BH, BW, 4); base_px = np.array(bimg.pixels[:]).reshape(BH, BW, 4)
hit = (bp[:, :, 3] > 0.5) & (bp[:, :, :3].max(2) > 0.02)  # a missed ray bakes black
print("baked texels", int(hit.sum()))
# TEX weight per vertex (the shaped region, a little tighter at the top and back), rasterised in UV
# the underside of the jaw (normal pointing down) keeps the face base's paint: Tripo paints it in streaky brown
me.update(); nn = {k: sum(((hw.to_3x3() @ me.vertices[i].normal) for i in g), Vector()).normalized() for k, g in groups.items()}
tex_w = {k: (0.0 if k in ear_k else region(p, TEX_NECK, TEX_TOP, TEX_BACK)
             * (1 - smooth01(*UNDER_JAW, -nn[k].z)) * smooth01(1.0, 1.6, mouth_r(p))) for k, p in pos.items()}
wmap = raster(me, BW, BH, lambda v: tex_w[rep[v]])
# the underside of the jaw: plain skin (the face base painted its old jaw line's shadow there, now in sight)
jaw_w = {k: (0.0 if k in ear_k else region(p, (NECK_KEEP, NECK_FREE)) * smooth01(UNDER_JAW[0] - 0.15, UNDER_JAW[0] + 0.1, -nn[k].z)
                       * smooth01(1.0, 1.6, mouth_r(p)))
         for k, p in pos.items()}
jmap = raster(me, BW, BH, lambda v: jaw_w[rep[v]])
# the back of the ear (normal turned back) keeps the face base's paint: Tripo's hair lies on it
# and where Tripo's hair lies on the ear (within EAR_HAIR) Tripo painted the hair's shadow on it: the face base's paint too
def hair_free(k):
    hit_ = hair_bvh.find_nearest(pos[k] + final[k], EAR_HAIR[1])
    return 1.0 if hit_[0] is None else smooth01(EAR_HAIR[0], EAR_HAIR[1], hit_[3])
# only the faces turned out sideways (the concha and the inside of the rim); the rim's edges (top, back, lobe) touch
# Tripo's hair and keep the face base's paint
ear_tw = {k: (EAR_PAINT[ear_ring[k]] * (1 - smooth01(*EAR_BACK, nn[k].y)) * hair_free(k) * smooth01(*EAR_SIDE, math.copysign(1, pos[k].x) * nn[k].x)
              if k in ear_ring and ear_ring[k] < len(EAR_PAINT) else 0.0) for k in pos}
emap = raster(me, BW, BH, lambda v: ear_tw[rep[v]])
# under it the whole ear goes plain skin: the face base's own ear lines no longer fit the fitted ear
ear_plain = {k: (EAR_PLAIN[ear_ring[k]] if k in ear_ring and ear_ring[k] < len(EAR_PLAIN) else 0.0) for k in pos}
pmap = raster(me, BW, BH, lambda v: ear_plain[rep[v]])
for ax in (0, 1):  # soften the edge (box blur, BLUR texels): the face base's triangles are large
    acc = np.zeros_like(wmap)
    for d in range(-BLUR, BLUR + 1): acc += np.roll(wmap, d, ax)
    wmap = acc / (2 * BLUR + 1)
    acc = np.zeros_like(jmap)
    for d in range(-BLUR, BLUR + 1): acc += np.roll(jmap, d, ax)
    jmap = acc / (2 * BLUR + 1)
    acc = np.zeros_like(emap)
    for d in range(-BLUR, BLUR + 1): acc += np.roll(emap, d, ax)
    emap = acc / (2 * BLUR + 1)
    acc = np.zeros_like(pmap)
    for d in range(-BLUR, BLUR + 1): acc += np.roll(pmap, d, ax)
    pmap = acc / (2 * BLUR + 1)
wmap *= hit; emap *= hit
mxc = bp[:, :, :3].max(2); mnc = bp[:, :, :3].min(2); sat = (mxc - mnc) / np.maximum(mxc, 1e-4)
# Tripo paints its hair's shadow on the ear in hair colour (dark and saturated; the pink concha is lighter)
hairish = (sat > HAIR_TEXEL[0]) & (mxc < HAIR_TEXEL[1]) & (bp[:, :, 0] > bp[:, :, 2])
for ax in (0, 1): hairish = hairish | np.roll(hairish, 2, ax) | np.roll(hairish, -2, ax)
print("hair-coloured ear texels", int((hairish & (emap > 0)).sum()))
emap = emap * ~hairish
core = wmap > 0.9
ratio = np.median(base_px[core][:, :3], 0) / np.maximum(np.median(bp[core][:, :3], 0), 1e-3)
print("skin median base", np.median(base_px[core][:, :3], 0).round(3), "tripo", np.median(bp[core][:, :3], 0).round(3), "ratio", ratio.round(3))
# Tripo's line art (the mouth, the jaw line) lands off the face base's lines: no texel darker than LINE_FLOOR of the skin
lum = bp[:, :, :3].max(2); floor = LINE_FLOOR * float(np.median(lum[core]))
lift = np.maximum(1.0, floor / np.maximum(lum, 1e-3)); bp[:, :, :3] = np.clip(bp[:, :, :3] * lift[..., None], 0, 1)
print("line texels lifted", int(((lift > 1) & (wmap > 0)).sum()))
out = base_px.copy()
skin = np.median(base_px[jmap > 0.5][:, :3], 0) * JAW_SHADE  # the face base's own tone there (darker than the cheeks)
out[:, :, :3] = base_px[:, :, :3] * (1 - jmap[..., None]) + skin * jmap[..., None]; base_px = out.copy()
print("jaw underside texels", int((jmap > 0).sum()))
ear_skin = np.median(base_px[pmap > 0.9][:, :3], 0)
out[:, :, :3] = base_px[:, :, :3] * (1 - pmap[..., None]) + ear_skin * pmap[..., None]; base_px = out.copy()
# the ear keeps Tripo's lines; its skin (paler than Tripo's face) matched to the face base's skin median
ecore = (emap > 0.9) & (sat < 0.42) & (mxc > 0.45)
ratio_ear = np.median(base_px[core][:, :3], 0) / np.maximum(np.median((bp[:, :, :3] / lift[..., None])[ecore], 0), 1e-3) if ecore.any() else ratio
print("ear skin ratio", np.round(ratio_ear, 3))
raw = bp[:, :, :3] / lift[..., None]
elum = raw.max(2); efloor = EAR_LINE_FLOOR * float(np.median(elum[ecore])) if ecore.any() else 0.0
raw = np.clip(raw * np.maximum(1.0, efloor / np.maximum(elum, 1e-3))[..., None] * ratio_ear, 0, 1)  # no near-black (hair shadow) on the ear
wmap *= FACE_PAINT
out[:, :, :3] = base_px[:, :, :3] * (1 - wmap[..., None]) + np.clip(bp[:, :, :3] * ratio, 0, 1) * wmap[..., None]
out[:, :, :3] = out[:, :, :3] * (1 - emap[..., None]) + raw * emap[..., None]
print("ear texels", int((emap > 0).sum()))
bimg.pixels.foreach_set(out.astype(np.float32).ravel()); bimg.pack()
for m in mats:
    nd = m.node_tree.nodes.active
    if nd and nd.type == "TEX_IMAGE" and nd.image == bake: m.node_tree.nodes.remove(nd)
bpy.data.images.remove(bake)
print("painted texels", int((wmap > 0).sum()))

os.makedirs(OUTDIR, exist_ok=True)
if PREVIEW: bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUTDIR, "preview.blend"))
bpy.data.objects.remove(src)
for o in bpy.context.view_layer.objects: o.select_set(o in (head, rig))
bpy.context.view_layer.objects.active = rig
bpy.ops.export_scene.gltf(
    filepath=os.path.join(OUTDIR, "model.glb"), use_selection=True, export_animations=False, export_animation_mode="ACTIONS",
    export_force_sampling=True, export_frame_range=False, export_extras=True, export_yup=True,
    export_image_format="JPEG", export_image_quality=92, export_jpeg_quality=92)
print("exported", os.path.join(OUTDIR, "model.glb"))
