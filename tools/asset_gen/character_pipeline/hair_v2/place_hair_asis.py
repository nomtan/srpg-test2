"""Hair part v2 ("as-is" route): the Tripo hair kept as Tripo made it, fitted to the face base by its own face.

Usage: blender -b -P place_hair_asis.py -- <tripo model.glb> <face base model.glb> <out prefix> <scale> <sx,sy,sz>
       [min_z 0.0] [keep_piece 300] [skin_v 0.8] [far_skin 0.004] [clear 0.0015] [side_fill 0] [fill_side both] [drop 0] [cap 0] [face_clear 0] [sideburn 0] [drop_hold 1] [max_inflate 1.1]
(<scale> <sx,sy,sz>: the rough ear placement of place_hair.py, p' = scale * (p - source_ear) + target_ear; it only
starts the fit.)
(side_fill z: Tripo's own skin on the sides of the head (|x| > 3 cm, -8 mm < y < 5 cm, fitted z above side_fill), not
within 3 mm of the face base's ear (ear_pointed) and not Tripo's ear (3 mm or more outside the base), kept as scalp:
painted in the hair's shadow tone and lifted 0.8 mm out of the base where it sinks. The face base's ear sits higher
and its head is wider than Tripo's, so between the strand tips above and in front of the ear the base's skin showed
as a bald patch (hair_006). 0: off, as before. fill_side -x / +x / both: the side(s) filled; hair_006 fills -x only,
its +x side is the undercut, painted by Tripo, which a fill would edge with a dark band.)
(drop: the whole hair moved down by this many metres after the fit, the same move as the character edit's
"hair_height" slider (8 mm at -1), but the scalp that would sink into the base's skull is held out of it (no
bald spots on the crown). 0: none. drop_hold 0: no hold, the drop is a plain move of the whole hair (hair_006 /
hair_007: the hair model is kept as Tripo made it; side_fill, cap, face_clear, sideburn are off for them too).)
(max_inflate: the cranium check's inflation goes no further than this (1.0: none, the similarity fit alone; hair_011,
whose long hair hangs behind the nape so the base's back of the head shows along the radius at any size).)
(face_clear m: the drop's strand mode (hair_007 0.0015). The inside test is a ray out from the head centre (the
nearest-face normal read the strands in front of the eye socket as inside and bent the side bangs inwards), the
pushes are spread over 8 mm so a strand moves out whole, and the strands at the temples and cheeks keep this far
off the face base. 0: the plain mode, each vertex pushed alone along the nearest-face normal (hair_006: the strand
mode brought hidden layers out onto its cheek as a dark lump).)
(sideburn z: with side_fill and cap, the base on the fill side around the ear is lined even where no hair is over
it, in the hair's middle tone: |x| > 3 cm, -8 mm < y < 7.5 cm, above z (behind the ear, y > 4.5 cm, above z - 18 mm),
up to the ear's root (not the ear's own vertices, 0.8 mm off them). The skin in front of, above and behind the face
base's ear looked bald; the Tripo reference has hair up to the ear (hair_006 0.906). 0: none.)
(cap z: an inner lining in the hair's shadow tone: the face base's skull above z (behind the forehead, y > -5 mm, and
only where a ray out from the head centre meets the hair) copied 0.4 mm out of the base into the hair mesh; with
side_fill, also the side_fill region of the base (above side_fill z, clear of the ear by 3 mm, under the hair). The
base's skull can rise inside the hair above Tripo's own scalp and show through the gaps between tufts (hair_006
lowered 5.6 mm: pale spots on the crown); the lining shows hair there. 0: none.)

Why: the colour route (cut_hair_by_color.py) warped the bangs onto the face base and pushed every strand behind
the ear out of the base's skull; on a bob (hair_009) that crushed the strands into a helmet and the face looked
small inside it. Here the hair's geometry is never moved vertex by vertex:
- Cut: each face is skin / hair / dark by 5 texture samples (as the colour route); the hair is kept as is (the
  largest piece and pieces of at least keep_piece faces), with its own scalp (Tripo paints it in hair colour) and
  the crown's skin-coloured whorl kept (repainted in the hair's shadow tone).
- Fit: one similarity map for the whole hair, p'' = k p' + t (one scale k, t in y / z; x stays symmetric; a
  per-axis scale follows Tripo's longer face and stretched the hair 1.14 tall), found by ICP of Tripo's own face skin (forehead to chin, cheeks, in front of the ears) onto the face base's surface, so
  the bangs and side locks frame the base's face where they framed Tripo's.
- Clearance: the face base's cranium (above the brow, and behind the ears) must stay under the hair: a ray out
  from the head centre through each cranium vertex has to meet the hair. Where it does not (the base's skull
  shows), the whole map is inflated about the head centre (x / y, and z above the brow) by 0.5 % steps until at
  most 2 are bare; the inflation is recorded. `clear` only counts the vertices closer than that under the hair.
Writes <out prefix>.blend (face base, its armature and Hair_001, for hair_contour_keys.py / finalize_hair.py),
<out prefix>_fit.json (the map, the residuals) and front / side / back renders of the hair on the base
(<out prefix>_{f,s,b,o}.png).
"""
import bpy, sys, bmesh, colorsys, json, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

argv = sys.argv[sys.argv.index("--") + 1:]
src_path, base_path, out = argv[0], argv[1], argv[2]
SC = float(argv[3]); T = Vector(map(float, argv[4].split(","))); B = Vector((0, 0.036, 0.918))
MIN_Z = float(argv[5]) if len(argv) > 5 else 0.0
KEEP_PIECE = int(argv[6]) if len(argv) > 6 else 300
SKIN_V = float(argv[7]) if len(argv) > 7 else 0.8
FAR_SKIN = float(argv[8]) if len(argv) > 8 else 0.004
CLEAR = float(argv[9]) if len(argv) > 9 else 0.0015
SIDE_FILL = float(argv[10]) if len(argv) > 10 else 0.0
FILL_LIFT = 0.0008
FILL_SIDE = argv[11] if len(argv) > 11 else "both"
DROP = float(argv[12]) if len(argv) > 12 else 0.0
CAP = float(argv[13]) if len(argv) > 13 else 0.0
DROP_SPREAD = 0.008
SIDEBURN = float(argv[15]) if len(argv) > 15 else 0.0  # visible lining on the fill side above this z (0 = off)
SIDEBURN_LOW = SIDEBURN - 0.018  # behind the ear (y > 4.5 cm) the sideburn lining goes down to here
SIDEBURN_EAR = 0.0008  # the sideburn lining keeps this far from the ear's vertices
MAX_INFLATE = float(argv[17]) if len(argv) > 17 else 1.1  # the cranium check inflates no further than this
DROP_HOLD = int(argv[16]) if len(argv) > 16 else 1  # 0: the drop is a plain move (the hair model as Tripo made it)
FACE_CLEAR = float(argv[14]) if len(argv) > 14 else 0.0  # temple/cheek strand clearance (0 = off)
CAP_OUT = 0.0004
CAP_FRONT_Y = -0.005  # behind the forehead: further forward the lining showed under the bangs as a dark flap
CROWN_Z = 0.975; CROWN_FRONT_Y = -0.02; BROW_Z = 0.935

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=base_path)
for o in list(bpy.data.objects):
    if o.type == "MESH" and len(o.data.vertices) < 100: bpy.data.objects.remove(o)
base = [o for o in bpy.data.objects if o.type == "MESH"][0]
base.name = "Head_base"  # consumed by hair_contour_keys.py and finalize_hair.py
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=src_path)
src = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
M = Matrix.Translation(B) @ Matrix.Scale(SC, 4) @ Matrix.Translation(-T)
src.data.transform(M @ src.matrix_world); src.matrix_world = Matrix.Identity(4)
for o in bpy.data.objects:
    if o in before or o is src: continue
    if o.type != "ARMATURE": bpy.data.objects.remove(o)

dg = bpy.context.evaluated_depsgraph_get(); bvh = BVHTree.FromObject(base, dg)
bw = base.matrix_world; bwi = bw.inverted()
base_imgs = {n.image.name for m in base.data.materials for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image}
img = [i for i in bpy.data.images if i.size[0] > 1000 and i.users and i.name not in base_imgs][0]
W, H = img.size; px = np.array(img.pixels[:]).reshape(H, W, 4)

bm = bmesh.new(); bm.from_mesh(src.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table(); uvl = bm.loops.layers.uv.active


def classify(f):
    uvs = [l[uvl].uv.copy() for l in f.loops]; c = sum(uvs, Vector((0, 0))) / len(uvs); n = {"skin": 0, "hair": 0, "dark": 0}
    for u in [c] + [(c + u) / 2 for u in uvs]:
        r, g, b = px[min(H - 1, int(u.y % 1 * H)), min(W - 1, int(u.x % 1 * W)), :3]; h, s, v = colorsys.rgb_to_hsv(r, g, b)
        n["dark" if v < 0.12 or s < 0.2 and v < 0.6 else ("skin" if (s < 0.42 and v > SKIN_V) or (0.048 < h < 0.2 and v > SKIN_V) else "hair")] += 1
    return max(n, key=n.get)


cls = {f.index: classify(f) for f in bm.faces}
centre = {f.index: f.calc_center_median() for f in bm.faces}


# ---- the fit: ICP of Tripo's face skin onto the face base ----------------------------------------------------
def face_skin(c):
    # the face (forehead to chin, cheeks) and in front of the ears; not the neck, not the ears' backs
    return c.y < 0.02 and 0.872 < c.z < 0.955 and abs(c.x) < 0.065


pts0 = np.array([tuple(v.co) for v in {v for f in bm.faces if cls[f.index] == "skin" and face_skin(centre[f.index]) for v in f.verts}])
print("fit points", len(pts0))
s = np.ones(3); t = np.zeros(3)
for it in range(40):
    p = pts0 * s + t
    q = np.array([tuple(bw @ bvh.find_nearest(bwi @ Vector(x))[0]) for x in p])
    # trim the worst 10 % (ears, lips the base has not)
    d = np.linalg.norm(p - q, axis=1); keep = d <= np.percentile(d, 90)
    a, b = pts0[keep], q[keep]
    # one scale for every axis (a per-axis scale follows Tripo's longer face and stretches the hair), x symmetric
    A = np.zeros((3 * len(a), 3)); A[0::3, 0] = a[:, 0]; A[1::3, 0] = a[:, 1]; A[2::3, 0] = a[:, 2]
    A[1::3, 1] = 1; A[2::3, 2] = 1
    k_, ty, tz = np.linalg.lstsq(A, b.reshape(-1), rcond=None)[0]
    s_new = np.full(3, k_); t_new = np.array([0.0, ty, tz])
    done = np.abs(s_new - s).max() < 1e-5 and np.abs(t_new - t).max() < 1e-6
    s, t = s_new, t_new
    if done: break
p = pts0 * s + t
q = np.array([tuple(bw @ bvh.find_nearest(bwi @ Vector(x))[0]) for x in p]); res = np.linalg.norm(p - q, axis=1)
print("ICP it", it, "scale", s.round(4), "offset", t.round(4), "residual mm p50/p90", (np.percentile(res, [50, 90]) * 1000).round(2))

# ---- the cut: hair faces only, the geometry untouched -----------------------------------------------------------
hair = {i for i, k in cls.items() if k == "hair" and centre[i].z > MIN_Z}
# the crown is judged where the fit puts it (above CROWN_Z, behind CROWN_FRONT_Y): before the fit a head that sits
# low (hair_007: 4.5 cm) passed the top of Tripo's forehead for the crown, and its skin was kept and painted in the
# shadow tone (a dark band, stepped by the faces, above the face base's forehead). 0.965 also caught the top of
# hair_006's forehead (a dark flap in front of the base's forehead); the holes the crown's skin faces leave are lined
# by cap instead
crown = {i for i, k in cls.items() if k == "skin" and centre[i].z * s[2] + t[2] > CROWN_Z
         and centre[i].y * s[1] + t[1] > CROWN_FRONT_Y}
if FAR_SKIN > 0:
    def _sd(c):
        c2 = Vector(np.array(c) * s + t); loc, n, _, _ = bvh.find_nearest(bwi @ c2)
        return (bwi @ c2 - loc).dot(n) if loc is not None else 1.0
    def _ear(c): return abs(c.x) > 0.05 and 0.885 < c.z < 0.95 and -0.01 < c.y < 0.065
    far = {i for i, k in cls.items() if k == "skin" and centre[i].z > 0.885 and not _ear(centre[i]) and _sd(centre[i]) > FAR_SKIN}
    crown -= far; hair |= far; print("far skin faces (highlights) kept as hair", len(far))
hair |= crown
fill = set()
if SIDE_FILL > 0:
    kb = base.data.shape_keys.key_blocks
    ear_idx = {k for k, (a, b_) in enumerate(zip(kb[0].data, kb["ear_pointed"].data)) if (a.co - b_.co).length > 1e-5}
    ear = [bw @ kb[0].data[k].co for k in sorted(ear_idx)]
    ear_tree = KDTree(len(ear))
    for n_, e in enumerate(ear): ear_tree.insert(e, n_)
    ear_tree.balance()
    for i, k in cls.items():
        if k != "skin" or i in hair: continue
        c2 = Vector(np.array(centre[i]) * s + t)
        if not (abs(c2.x) > 0.03 and -0.008 < c2.y < 0.05 and c2.z > SIDE_FILL): continue
        if FILL_SIDE == "-x" and c2.x > 0 or FILL_SIDE == "+x" and c2.x < 0: continue
        if ear_tree.find(c2)[2] < 0.003: continue
        loc, n, _, _ = bvh.find_nearest(bwi @ c2)
        if loc is None or (bwi @ c2 - loc).dot(n) > 0.003: continue  # Tripo's own ear
        fill.add(i)
    hair |= fill; print("side fill faces", len(fill))
for _ in range(2):
    add = set()
    for i, k in cls.items():
        if k != "dark" or i in hair: continue
        nb = [g.index for e in bm.faces[i].edges for g in e.link_faces if g.index != i]
        if nb and sum(n in hair for n in nb) / len(nb) >= 0.5: add.add(i)
    hair |= add
# skin specks (<= 6 faces) enclosed by hair join
seen = set()
for i in list(cls):
    if i in hair or i in seen: continue
    st = [i]; seen.add(i); comp = []
    # Visit the whole component: stopping at seven leaves unvisited fragments of
    # the forehead that a later seed mistakes for a small enclosed speck.
    while st:
        a_ = st.pop(); comp.append(a_)
        for e in bm.faces[a_].edges:
            for g in e.link_faces:
                if g.index not in hair and g.index not in seen: seen.add(g.index); st.append(g.index)
    if len(comp) <= 6: hair |= set(comp)
seen = set(); comps = []
for i in hair:
    if i in seen: continue
    st = [i]; seen.add(i); c = []
    while st:
        a_ = st.pop(); c.append(a_)
        for e in bm.faces[a_].edges:
            for g in e.link_faces:
                if g.index in hair and g.index not in seen: seen.add(g.index); st.append(g.index)
    comps.append(c)
comps.sort(key=len, reverse=True); print("pieces", [len(c) for c in comps[:8]])
keep = set(comps[0]) | {i for c in comps[1:] if len(c) >= KEEP_PIECE for i in c}
# the crown's skin-coloured whorl: repainted in the hair's shadow tone
hs = []
for i in list(keep)[::7]:
    if cls[i] != "hair": continue
    uvs = [l[uvl].uv for l in bm.faces[i].loops]; c = sum(uvs, Vector((0, 0))) / len(uvs)
    hs.append(px[min(H - 1, int(c.y % 1 * H)), min(W - 1, int(c.x % 1 * W)), :3])
hs = np.array(hs); lum = hs.max(1); scalp_rgb = np.median(hs[lum < np.median(lum)], 0)
painted = 0
for i in (crown | fill) & keep:
    uvs = [(l[uvl].uv.x * W, l[uvl].uv.y * H) for l in bm.faces[i].loops]
    for k in range(1, len(uvs) - 1):
        (ax, ay), (bx, by), (cx, cy) = uvs[0], uvs[k], uvs[k + 1]
        x0, x1 = int(max(0, min(ax, bx, cx) - 2)), int(min(W - 1, max(ax, bx, cx) + 2)); y0, y1 = int(max(0, min(ay, by, cy) - 2)), int(min(H - 1, max(ay, by, cy) + 2))
        if x1 < x0 or y1 < y0: continue
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-9: continue
        w0 = ((by - cy) * (X - cx) + (cx - bx) * (Y - cy)) / den; w1 = ((cy - ay) * (X - cx) + (ax - cx) * (Y - cy)) / den; w2 = 1 - w0 - w1
        m = (w0 > -0.15) & (w1 > -0.15) & (w2 > -0.15)
        px[y0:y1 + 1, x0:x1 + 1, :3][m] = scalp_rgb; painted += int(m.sum())
img.pixels.foreach_set(px.astype(np.float32).ravel()); img.pack()
print("crown faces", len(crown & keep), "texels repainted", painted)
fill_layer = bm.faces.layers.int.new("side_fill")
for i in fill & keep: bm.faces[i][fill_layer] = 1
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')

# ---- clearance: the base's cranium under the hair ----------------------------------------------------------------
co0 = np.array([tuple(v.co) for v in bm.verts])
ctr = np.array([0.0, 0.02, BROW_Z])
base_kb = base.data.vertices
cran = []
for v in base_kb:
    c = bw @ v.co
    behind_ear = c.y > 0.03 and c.z > 0.89
    if (c.z > BROW_Z + 0.01 or behind_ear) and not (abs(c.x) > 0.04 and 0.885 < c.z < 0.95 and -0.01 < c.y < 0.045): cran.append(np.array(c))  # not the ears
cran = np.array(cran); print("cranium vertices", len(cran))


def place(g):
    p = co0 * s + t
    d = p - ctr; up = np.where(d[:, 2] > 0, 1.0, 0.0)
    return ctr + d * np.stack([np.full(len(p), g), np.full(len(p), g), 1 + (g - 1) * up], 1)


def pokes(g):
    """Cranium vertices bare (no hair out along the radius) and those closer than CLEAR under it."""
    p = place(g)
    for v, x in zip(bm.verts, p): v.co = Vector(x)
    bm.normal_update(); tree = BVHTree.FromBMesh(bm)
    bare = []; near = 0
    for c in cran:
        hit = tree.ray_cast(Vector(c), Vector(c - ctr).normalized(), 0.1)
        if hit[0] is None: bare.append(c)
        elif (Vector(hit[0]) - Vector(c)).length < CLEAR: near += 1
    return bare, near


# the smallest inflation that bares no more cranium than any up to +10 % does (some vertices, e.g. in a gap between
# locks, stay bare at any size: inflating for them only makes a helmet)
trial = {}
for k in range(int(round((MAX_INFLATE - 1.0) / 0.005)) + 1):
    g = round(1.0 + 0.005 * k, 4); trial[g] = pokes(g); print("inflate %.4f: bare %d near %d" % (g, len(trial[g][0]), trial[g][1]))
floor = min(len(b) for b, _ in trial.values())
g = min(g for g, (b, _) in trial.items() if len(b) <= floor)
bare, near = pokes(g)
print("chosen inflate", g, "bare", len(bare), [tuple(round(float(x), 3) for x in c) for c in bare][:20])
bare = len(bare)
# the drop comes before the side fill is lifted out of the base, so the fill stays out of it where it ends up
if DROP:
    ctr_v = Vector(ctr.tolist())
    def _sdn(p_):
        # signed distance to the face base and the way out: inside when a ray out from the head centre's side
        # meets the base beyond the vertex (the nearest-face normal misreads strands in front of the eye socket as
        # inside and pushed them up and in)
        if FACE_CLEAR <= 0:  # plain mode (hair_006): nearest-face normal, as before the strand mode
            loc, n, _, _ = bvh.find_nearest(bwi @ p_)
            return ((bwi @ p_ - loc).dot(n), (bw.to_3x3() @ n).normalized()) if loc is not None else (1.0, None)
        d_ = (p_ - ctr_v).normalized(); hit = bvh.ray_cast(bwi @ p_, (bwi.to_3x3() @ d_).normalized(), 0.05)
        if hit[0] is not None and (bw.to_3x3() @ hit[1]).dot(d_) > 0: return -(bw @ hit[0] - p_).length, d_  # leaving the base: inside
        loc, n, _, dist = bvh.find_nearest(bwi @ p_)
        if loc is None: return 1.0, None
        w_ = bw @ loc; return (p_ - w_).length, ((p_ - w_).normalized() if (p_ - w_).length > 1e-9 else d_)
    sd0 = [_sdn(v.co)[0] for v in bm.verts] if DROP_HOLD else []
    for v in bm.verts: v.co.z -= DROP
    # the scalp must not sink into the base's skull where the drop brought it down (the crown showed bald spots):
    # each vertex keeps at least min(its depth before the drop, FILL_LIFT) out of the base; vertices already
    # hidden inside before the drop stay as hidden, the strands (far out) do not move
    # The push is spread over DROP_SPREAD with a smooth falloff (the largest weighted push nearby wins), so a strand
    # that the drop brought into the face base's wider temples moves out whole; pushing each vertex alone flattened
    # the strand tips onto the face (hair_007's side bangs bent inwards).
    needs = []
    for v, d0 in zip(bm.verts, sd0):
        d1, n = _sdn(v.co); want = min(d0, FILL_LIFT)
        # in front of the ears at the temples and cheeks there is no scalp, only strands: they clear the face
        # base (wider there than Tripo's face); layers hidden deeper than 2 mm inside before the drop stay hidden
        # (pushing them out showed a dark lump on hair_006's cheek)
        if abs(v.co.x) > 0.03 and v.co.y < 0.005 and 0.88 < v.co.z < 0.95 and d0 > -0.002 and FACE_CLEAR > 0: want = FACE_CLEAR
        if n is not None and d1 < want: needs.append((v.co.copy(), n * (want - d1)))
    if needs:
        kd_need = KDTree(len(needs))
        for k_, (p_, _) in enumerate(needs): kd_need.insert(p_, k_)
        kd_need.balance()
        moves = []
        for v in bm.verts:
            best_v, best_m = None, 0.0
            r_ = DROP_SPREAD if FACE_CLEAR > 0 else 1e-6  # plain mode: each vertex alone
            for p_, k_, dist in kd_need.find_range(v.co, r_):
                w = (1 - (dist / r_) ** 2) ** 2; m = needs[k_][1].length * w
                if m > best_m: best_m, best_v = m, needs[k_][1] * w
            moves.append(best_v)
        for v, mv in zip(bm.verts, moves):
            if mv is not None: v.co = v.co + mv
    print("drop: vertices sunk into the base", len(needs), "pushed out with a %.0f mm falloff" % ((DROP_SPREAD if FACE_CLEAR > 0 else 0) * 1000))
    bm.normal_update(); tree = BVHTree.FromBMesh(bm)
    bare = sum(tree.ray_cast(Vector(c), Vector(c - ctr).normalized(), 0.1)[0] is None for c in cran)
    print("drop %.4f: bare after %d" % (DROP, bare))
if fill:
    # the kept side skin: out of the base where it sinks (only the vertices of fill faces, the strands stay)
    fill_verts = {v for f in bm.faces if f[fill_layer] for v in f.verts}
    lifted = 0
    for v in fill_verts:
        loc, n, _, _ = bvh.find_nearest(bwi @ v.co)
        if loc is None: continue
        d_ = (bwi @ v.co - loc).dot(n)
        if d_ < FILL_LIFT: v.co = v.co + (bw.to_3x3() @ n).normalized() * (FILL_LIFT - d_); lifted += 1
    bm.normal_update(); tree = BVHTree.FromBMesh(bm)
    bare = sum(tree.ray_cast(Vector(c), Vector(c - ctr).normalized(), 0.1)[0] is None for c in cran)
    print("side fill lifted vertices", lifted, "bare after", bare)
cap_faces = 0
if CAP:
    # one texel in the shadow tone for the whole lining: the kept face whose samples sit closest to scalp_rgb
    best, cap_uv = 9.0, None
    for f in bm.faces:
        uvs = [l[uvl].uv.copy() for l in f.loops]; c = sum(uvs, Vector((0, 0))) / len(uvs)
        e = max(float(np.abs(px[min(H - 1, int(u.y % 1 * H)), min(W - 1, int(u.x % 1 * W)), :3] - scalp_rgb).max())
                for u in [c] + [(c + u) / 2 for u in uvs])
        if e < best: best, cap_uv = e, c
    # the sideburn lining shows, so it takes the hair's middle tone (the shadow tone read as a dark patch)
    burn_rgb = np.median(hs, 0); best_b, burn_uv = 9.0, None
    for f in bm.faces:
        uvs = [l[uvl].uv.copy() for l in f.loops]; c = sum(uvs, Vector((0, 0))) / len(uvs)
        e = max(float(np.abs(px[min(H - 1, int(u.y % 1 * H)), min(W - 1, int(u.x % 1 * W)), :3] - burn_rgb).max())
                for u in [c] + [(c + u) / 2 for u in uvs])
        if e < best_b: best_b, burn_uv = e, c
    hair_tree = BVHTree.FromBMesh(bm); bverts = {}; burn_faces = 0
    for poly in base.data.polygons:
        ws = [bw @ base.data.vertices[k].co for k in poly.vertices]
        c = sum(ws, Vector()) / len(ws)
        side = (SIDE_FILL > 0 and abs(c.x) > 0.03 and -0.008 < c.y < 0.05 and min(w.z for w in ws) > SIDE_FILL
                and not (FILL_SIDE == "-x" and c.x > 0 or FILL_SIDE == "+x" and c.x < 0)
                and min(ear_tree.find(w)[2] for w in ws) > 0.003)
        # sideburn: up to the ear's root (not the ear's own vertices), in front of, above and behind it; behind
        # the ear it goes down to SIDEBURN_LOW
        burn = (SIDEBURN > 0 and abs(c.x) > 0.03 and -0.008 < c.y < 0.075
                and min(w.z for w in ws) > (SIDEBURN_LOW if c.y > 0.045 else SIDEBURN)
                and not (FILL_SIDE == "-x" and c.x > 0 or FILL_SIDE == "+x" and c.x < 0)
                and not set(poly.vertices) & ear_idx and min(ear_tree.find(w)[2] for w in ws) > SIDEBURN_EAR)
        if not (side or burn) and (min(w.z for w in ws) < CAP or c.y < CAP_FRONT_Y): continue
        if not burn and hair_tree.ray_cast(c, (c - Vector(ctr.tolist())).normalized(), 0.06)[0] is None: continue
        vs = []
        for k, w in zip(poly.vertices, ws):
            if k not in bverts:
                bverts[k] = bm.verts.new(w + (bw.to_3x3() @ base.data.vertices[k].normal).normalized() * CAP_OUT)
            vs.append(bverts[k])
        try:
            f = bm.faces.new(vs)
        except ValueError:
            continue
        f.smooth = True
        for l in f.loops: l[uvl].uv = burn_uv if burn else cap_uv
        cap_faces += 1; burn_faces += burn
    bm.normal_update()
    print("cap faces", cap_faces, "texel error %.3f" % best, "sideburn faces", burn_faces, "texel error %.3f" % best_b)
bm.to_mesh(src.data); src.data.update(); src.name = "Hair_001"
fit = {"icp_scale": [round(float(x), 5) for x in s], "icp_offset": [round(float(x), 5) for x in t],
       "icp_residual_mm_p50_p90": [round(float(x), 2) for x in np.percentile(res, [50, 90]) * 1000],
       "inflate": round(g, 4), "inflate_centre": ctr.tolist(), "cranium_bare_after": bare,
       **({"drop": DROP} if DROP else {}),
       **({"cap_z": CAP, "cap_faces": cap_faces} if CAP else {}),
       **({"side_fill_z": SIDE_FILL, "side_fill_side": FILL_SIDE, "side_fill_faces": len(fill & keep)} if SIDE_FILL > 0 else {}),
       "faces": len(src.data.polygons)}
json.dump(fit, open(out + "_fit.json", "w"), indent=2); print("FIT", fit)
bpy.ops.wm.save_as_mainfile(filepath=out + ".blend")

sc = bpy.context.scene; sc.render.resolution_x = sc.render.resolution_y = 500
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.25, 0.27, 0.3, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 2.5
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 0.24; c0 = Vector((0, 0.01, 0.94))
for name, d in [("f", (0, -1, 0)), ("o", (0.7, -0.7, 0)), ("s", (1, 0, 0)), ("b", (0, 1, 0))]:
    d = Vector(d).normalized(); cam.location = c0 + d; cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = f"{out}_{name}.png"; bpy.ops.render.render(write_still=True)
