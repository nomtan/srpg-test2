"""Character v2 Step 1 (1E): the eye cavities of the face bases, the eye plates and the placeholder eye textures.

Used by build_v2_parts.py (Blender). character-creator-design-v1.md 5.3:
  - each face base gets two shallow cavities with a rounded lid edge; the floor is closed (no hole, no back
    faces in view). The cavity has the same opening and depth on every face, so one eye plate and one kind
    of eye texture fit all of them.
  - the eye plate (eyes/eye_plate.glb, EyeL / EyeR) is a slightly bent oval behind the lid edge: its rim lies
    behind the lid all round, so the lid hides the plate's edge. Its placement per face is in eyes.json.
  - the eye textures (eyes/placeholder_<sex>/): open and closed, RGBA (alpha = the eye's shape) and a mask:
    R = the iris that the Godot shader tints with eye_color, G = the lashes by length (the shader draws a texel
    as lash when the character's lash_length reaches its G; see LASH_MAX).

The faces are low poly (1.6k / 2.5k vertices) and their eyes are painted, the female's inside a broken
recess, so the eye area is rebuilt rather than cut: the faces around each eye (and the female's recess)
are removed and replaced by rings generated in the eye's own frame on a smooth surface fitted to the skin
around it: two lid rings, the lid edge, the undercut wall, the floor. The new faces take their texture
coordinates from the nearest point of the original skin, so the painted brows stay where they were; the
old painted eye (and the lid lines left outside the opening) is filled with the surrounding skin in the
texture (a harmonic in-paint over the texels whose surface point lies in the eye's paint region).

The eye frame (Blender axes, the character faces -Y): origin on the skin at the eye's centre, `ex` across
toward the outer corner, `ez` up (rolled with the eye), `en` out of the face. u = ex, v = ez, w = en.
Normalised: U = u / a, V = v / b; the opening is U^2 + V^2 = 1.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# --- The shared opening and plate (height-1.0 units) ------------------------------------------------
OPENING = {'a': .013, 'b': .0072}       # semi-axes of the lid edge (scaled per face by its opening_scale)
BASE_OPENING = dict(OPENING)
SEGMENTS = 32                           # points round every ring
PLATE_EXTENT = 1.3                      # the plate reaches U^2 + V^2 = 1.3^2 (0.3 behind the lid all round)
PLATE_BEND = .3                         # the plate bends back by a * (PLATE_BEND * U^2 + PLATE_BEND_V * V^2)
PLATE_BEND_V = .1                       # (U, V: the opening's normalised coordinates)
PLATE_GAP = .0015                       # the plate's rim lies at least this far behind the lid edge
RIM_ROLL = .0003                        # the lid edge turns in this much from the skin
# The cavity behind the lid edge: (r, depth) with depth below the lid edge ('rim'), or below the plate
# ('plate'). The wall flares out behind the lid (undercut) so the plate's rim has room.
# (radius, depth reference, depth below it): a pocket that widens under the lid (1.42, above the plate's level,
# then below it), so the plate's edge stays tucked behind the lid seen from aside.
CAVITY = [(1.04, 'rim', .0008), (1.42, 'plate', -.0007), (1.42, 'plate', .0005), (.85, 'plate', .0016)]
CAVITY_SKIN = .0008                     # every cavity ring stays at least this far under the skin
CAVITY_CENTRE = .002                    # the floor's centre, below the plate's centre
# Which faces go: any vertex inside the face's `delete_r` and within CUT_DEPTH (below) / CUT_HEIGHT (above)
# the fitted skin (a short cylinder through the eye along its normal), then the inner shells cut by it.
# The skin is fitted over FIT_RADIUS round the eye; points more than RECESS_DEPTH below the fit are left out
# of it (the female's recess).
RECESS_DEPTH = .0012
FIT_RADIUS = .03
CUT_DEPTH = .014
CUT_HEIGHT = .01
# The new lid rings lie this far from the lid edge toward the remaining faces (fraction of the gap).
LID_RINGS = (.25, .6)
TEXTURE_SIZE = (512, 256)
PATCH_SIZE = 1024                       # the patch texture: the left eye on the top half, the right below

# The eye layout (character-v2-phase2-step1.md): every face base carries the shape keys eye_<p>_pos /
# eye_<p>_neg (0..1), the eyes rebuilt with the opening moved / scaled / turned by these extents (height-1.0
# units; + : the eyes apart, up, larger, the outer corners up, on both sides alike). eyes.json "layout" gives
# the plate's placement at each key, so Godot moves the plate with the same linear mix as the shape keys.
LAYOUT = {'eye_spacing': .004, 'eye_height': .003, 'eye_size': .15, 'eye_tilt_deg': 10.0}
LAYOUT_PARAMS = ('eye_spacing', 'eye_height', 'eye_size', 'eye_tilt')
IDENTITY = {'offset': (0.0, 0.0), 'size': 0.0, 'tilt': 0.0}
# The shape key offsets per face, kept here between make_eyes and add_layout_keys (not JSON).
_LAYOUT_DELTAS = {}

# Per face (left eye; the right mirrors): the eye's centre (x, z) on the head, its roll (degrees, the outer
# corner up) and the paint region in the eye's normalised coordinates: an ellipse (centre, radii) cut by
# the brow (a line through two points (x, z) on the head: texels above it keep their paint). Inside
# U^2 + V^2 <= PAINT_ALWAYS the old eye is always painted over.
PAINT_ALWAYS = 1.04
FACES = {
    # Her painted eye and its recess reach r ~2.5 of the unscaled opening (the outer flick): a wider part is
    # rebuilt. opening_scale 1.5: her eyes 1.5 times his (2026-12-08); the radii below are in her (scaled)
    # opening's units. Her eye sits 1 mm lower and 2 mm further out so the larger opening keeps clear of the
    # nose and the brow; brow_lift (height-1.0 units) keeps the brow where it was drawn before (higher, it runs
    # onto the ridge above it and smears there).
    # layout_scale .85: at the full layout extents her larger lid edge would meet the outer lid ring.
    # delete_r (across, up): the part rebuilt reaches up over the ridge above her brow (its faces sample a
    # dark stretch of the texture), not further across (toward the nose).
    'human_female_001': {'centre': (.0255, .9235), 'roll': 4.0, 'delete_r': (1.45, 1.8), 'opening_scale': 1.5,
                         'brow_lift': .001, 'layout_scale': .85,
                         'paint': {'centre': (.15, -.07), 'radii': (1.85, 1.75),
                                   'brow': ((.0073, .9272), (.02, .9335))}},
}
# The male face base is cut from the female base body's head as well (2026-12-08: her face came out well; his
# own, from the male base body, was flat with small eyes). The same mesh and paint: the sex only picks the eye
# set and the lashes' default length (LASH_DEFAULT).
FACES['human_male_001'] = dict(FACES['human_female_001'])
# The face being carved (make_eyes): its brow lift, read by the brow functions.
_FACE = {'brow_lift': 0.0}


def unit(v):
    return v / np.linalg.norm(v)


class EyeFrame:
    """The eye frame of one side (sign +1: the character's left, x > 0)."""

    def __init__(self, origin, sign, roll):
        self.sign = sign
        self.o = np.array(origin, float)
        c, s = math.cos(math.radians(roll)), math.sin(math.radians(roll))
        x0, z0 = np.array((sign, 0, 0.0)), np.array((0, 0, 1.0))
        self.en = np.array((0, -1, 0.0))
        self.ez = -s * x0 + c * z0
        self.ex = c * x0 + s * z0

    def local(self, p):
        d = np.atleast_2d(p) - self.o
        return d @ self.ex, d @ self.ez, d @ self.en

    def normalised(self, p):
        u, v, w = self.local(p)
        return u / OPENING['a'], v / OPENING['b'], w

    def point(self, u, v, w):
        return self.o + u * self.ex + v * self.ez + w * self.en

    def turn_to(self, normal):
        """Re-aims the frame at a new normal, keeping the roll (ez as close to the old one as it goes)."""
        self.en = unit(normal)
        self.ez = unit(self.ez - (self.ez @ self.en) * self.en)
        self.ex = self.sign * np.cross(self.ez, self.en)


def layout_transform(frame, param, value, scale=1.0):
    """The eye transform (in the eye's frame) of one layout parameter at `value` (-1..1), the extents times
    `scale` (the face's layout_scale)."""
    value *= scale
    t = dict(IDENTITY)
    if param in ('eye_spacing', 'eye_height'):
        # Across: out from the face's middle; up: the head's up. Both taken into the eye's (rolled) plane.
        direction = np.array((frame.sign, 0, 0.0)) if param == 'eye_spacing' else np.array((0, 0, 1.0))
        d = value * LAYOUT[param] * direction
        t['offset'] = (float(d @ frame.ex), float(d @ frame.ez))
    elif param == 'eye_size':
        t['size'] = value * LAYOUT['eye_size']
    else:
        t['tilt'] = value * LAYOUT['eye_tilt_deg']
    return t


def layout_keys(frame, scale=1.0):
    """(shape key name, eye transform) for every layout key."""
    return [(f'{p}_{"pos" if sign > 0 else "neg"}', layout_transform(frame, p, sign, scale)) for p in LAYOUT_PARAMS for sign in (1, -1)]


def transformed_frame(frame, t):
    """A copy of the eye frame moved and turned in its plane by t (the size is passed on separately)."""
    moved = EyeFrame(frame.o, frame.sign, 0.0)
    c, s = math.cos(math.radians(t['tilt'])), math.sin(math.radians(t['tilt']))
    moved.o = frame.point(t['offset'][0], t['offset'][1], 0)
    moved.en = frame.en.copy()
    moved.ex = c * frame.ex + s * frame.ez
    moved.ez = -s * frame.ex + c * frame.ez
    return moved


def quadratic(u, v):
    return np.stack([np.ones_like(u), u, v, u * u, u * v, v * v], 1)


def fit_skin(frame, co, visible):
    """A quadratic w(u, v) through the visible skin within FIT_RADIUS of the eye's centre (later passes drop
    points sunk below it: the female's recess)."""
    U, V, w = frame.normalised(co)
    u, v = U * OPENING['a'], V * OPENING['b']
    sel = visible & (np.hypot(u, v) <= FIT_RADIUS) & (np.abs(w) < .02)
    for _ in range(6):
        assert sel.sum() >= 8, f'too few skin points round the eye ({sel.sum()})'
        coeff, *_ = np.linalg.lstsq(quadratic(u[sel], v[sel]), w[sel], rcond=None)
        residual = w - quadratic(u, v) @ coeff
        sel &= residual > -RECESS_DEPTH
    return coeff, int(sel.sum())


def skin_w(coeff, u, v):
    return quadratic(np.atleast_1d(u), np.atleast_1d(v)) @ coeff


def place_frame(co, visible, tree, spec, sign):
    """The eye frame: centred on the fitted skin at (x, z), turned to the skin's normal there. The skin is
    fitted just outside the part that is rebuilt."""
    x, z = sign * spec['centre'][0], spec['centre'][1]
    hit = tree.ray_cast(Vector((x, -.3, z)), Vector((0, 1, 0)))
    assert hit[0] is not None, f'no face at the eye centre {x, z}'
    frame = EyeFrame(hit[0], sign, spec['roll'])
    for _ in range(4):
        coeff, used = fit_skin(frame, co, visible)
        frame.o = frame.point(0, 0, coeff[0])
        frame.turn_to(frame.en - coeff[1] * frame.ex - coeff[2] * frame.ez)
    coeff, used = fit_skin(frame, co, visible)
    return frame, coeff, used


def face_visibility(bm, tree):
    """1 for faces no ray from outside reaches (inner shells): a fan of directions over the front and the
    sides. None points down: the head is open at the neck, and a ray from inside would leave through it."""
    directions = [Vector(d).normalized() for d in
                  [(0, -1, 0), (.6, -1, 0), (-.6, -1, 0), (0, -1, .6), (0, -1, -.6), (.8, -1, .5), (-.8, -1, .5),
                   (.8, -1, -.5), (-.8, -1, -.5), (1, 0, 0), (-1, 0, 0), (0, 0, 1), (1, .5, .3), (-1, .5, .3)]]
    hidden = []
    for f in bm.faces:
        c = f.calc_center_median()
        seen = False
        for d in directions:
            hit = tree.ray_cast(c + d * 2e-5, d)
            if hit[0] is None:
                seen = True
                break
        hidden.append(not seen)
    return hidden


class Triangles:
    """The face's triangles with their texture coordinates, for nearest-point UVs and the in-paint."""

    def __init__(self, bm, uv_layer, keep=None):
        tris = [t for t in bm.calc_loop_triangles() if keep is None or keep(t[0].face)]
        self.co = np.array([[l.vert.co[:] for l in t] for t in tris])
        self.uv = np.array([[l[uv_layer].uv[:] for l in t] for t in tris])
        verts = self.co.reshape(-1, 3)
        self.tree = BVHTree.FromPolygons([Vector(p) for p in verts], [(3 * i, 3 * i + 1, 3 * i + 2) for i in range(len(tris))])

    def uv_at(self, p):
        location, _, index, _ = self.tree.find_nearest(Vector(p))
        a, b, c = (Vector(q) for q in self.co[index])
        w = barycentric(Vector(location), a, b, c)
        return w @ self.uv[index]

    def project(self, p, direction):
        """The triangle seen from outside along -direction at p (front projection), else the nearest."""
        hit = self.tree.ray_cast(Vector(p) + Vector(direction) * .03, -Vector(direction))
        if hit[2] is None:
            hit = self.tree.find_nearest(Vector(p))
        return hit[2]

    def front_uvs(self, points, direction):
        """One new face's corners: each through the triangle in front of it; where they straddle a seam
        (texture coordinates much further apart than the corners' spacing), all through the centre's
        triangle's mapping instead."""
        corners = [self.project(p, direction) for p in points]
        uvs = np.array([self.affine_uv(t, p[None])[0] for t, p in zip(corners, points)])
        centre = self.project(points.mean(0), direction)
        a, b, c = self.co[centre]
        ua, ub, uc = self.uv[centre]
        area3 = np.linalg.norm(np.cross(b - a, c - a))
        area2 = abs(np.cross(ub - ua, uc - ua))
        scale = math.sqrt(area2 / area3) if area3 > 1e-18 and area2 > 0 else 0.0
        span = max(np.linalg.norm(points[i] - points[j]) for i in range(len(points)) for j in range(i))
        stretch = max(np.linalg.norm(uvs[i] - uvs[j]) for i in range(len(uvs)) for j in range(i))
        if scale > 0 and stretch > 3 * scale * span + 1e-4:
            return self.affine_uv(centre, points)
        return uvs

    def affine_uv(self, index, points):
        """The texture coordinates of points under triangle `index`'s own mapping, extended past its edges
        (the points projected onto its plane)."""
        a, b, c = self.co[index]
        e1, e2 = b - a, c - a
        gram = np.array([[e1 @ e1, e1 @ e2], [e1 @ e2, e2 @ e2]])
        if abs(np.linalg.det(gram)) < 1e-18:
            return np.tile(self.uv[index].mean(0), (len(points), 1))
        rhs = np.stack([(points - a) @ e1, (points - a) @ e2], 1)
        lam = np.linalg.solve(gram, rhs.T).T
        uv0, uv1, uv2 = self.uv[index]
        return uv0 + lam[:, :1] * (uv1 - uv0) + lam[:, 1:] * (uv2 - uv0)


def barycentric(p, a, b, c):
    v0, v1, v2 = b - a, c - a, p - a
    d00, d01, d11 = v0.dot(v0), v0.dot(v1), v1.dot(v1)
    d20, d21 = v2.dot(v0), v2.dot(v1)
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-20:
        return np.array((1.0, 0, 0))
    v = (d11 * d20 - d01 * d21) / den
    w = (d00 * d21 - d01 * d20) / den
    return np.clip(np.array((1 - v - w, v, w)), 0, 1) / max(np.clip(np.array((1 - v - w, v, w)), 0, 1).sum(), 1e-9)


def ordered_loop(edges):
    adjacent = {}
    for e in edges:
        a, b = e.verts
        adjacent.setdefault(a, []).append(b)
        adjacent.setdefault(b, []).append(a)
    loops, seen = [], set()
    for start in adjacent:
        if start in seen:
            continue
        loop, prev, v = [start], None, start
        seen.add(start)
        while True:
            nxt = [w for w in adjacent[v] if w is not prev and w not in seen]
            if not nxt:
                break
            prev, v = v, nxt[0]
            loop.append(v)
            seen.add(v)
        loops.append(loop)
    return loops


def ray_radius(poly, theta):
    """Where the ray from the origin at angle theta leaves the polygon (normalised coordinates)."""
    d = np.array((math.cos(theta), math.sin(theta)))
    best = None
    n = len(poly)
    for i in range(n):
        p, q = poly[i], poly[(i + 1) % n]
        e = q - p
        den = d[0] * (-e[1]) - d[1] * (-e[0])
        if abs(den) < 1e-12:
            continue
        t = (p[0] * (-e[1]) - p[1] * (-e[0])) / den
        s = (d[0] * p[1] - d[1] * p[0]) / den
        if t > 0 and -1e-9 <= s <= 1 + 1e-9:
            best = t if best is None else min(best, t)
    return best if best is not None else float(np.linalg.norm(poly, axis=1).max())


def patch_uv(U, V, reach, slot):
    """The patch texture's coordinates: the eye frame's normalised plane (-reach..reach) on its half of the
    image (slot 0: the left eye, the top half; slot 1: the right eye, the bottom half)."""
    u = (U / reach + 1) / 2
    v = (V / reach + 1) / 4 + (.5 if slot == 0 else 0)
    return np.stack([u, v], 1)


def carve_eye(obj, frame, coeff, tag, delete_r, material_index, slot, refit, layout_scale=1.0):
    """Replaces the faces round one eye by the lid rings, the lid edge and the closed cavity.
    Returns the plate's placement and the patch's extent."""
    a, b = OPENING['a'], OPENING['b']
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv_layer = bm.loops.layers.uv.active
    patch = bm.faces.layers.int.get('eye_patch') or bm.faces.layers.int.new('eye_patch')
    ids = bm.verts.layers.int.get('eye_vert') or bm.verts.layers.int.new('eye_vert')
    bm.verts.ensure_lookup_table()

    hidden = bm.faces.layers.int.get('eye_hidden')
    co = np.array([v.co[:] for v in bm.verts])
    U, V, w = frame.normalised(co)
    r = np.hypot(U, V)
    # Everything in a short cylinder through the eye (along its normal, round the skin).
    sunk = w - skin_w(coeff, U * a, V * b)
    # delete_r: a radius, or (across, up) radii of an ellipse.
    ru, rv = delete_r if isinstance(delete_r, (tuple, list)) else (delete_r, delete_r)
    doomed_vert = (np.hypot(U / ru, V / rv) < 1) & (sunk > -CUT_DEPTH) & (sunk < CUT_HEIGHT)
    doomed = [f for f in bm.faces if f[patch] == 0 and any(doomed_vert[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=doomed, context='FACES_ONLY')
    removed = len(doomed)

    def near(v):
        Uv, Vv, wv = frame.normalised(np.array(v.co[:]))
        return math.hypot(Uv[0], Vv[0]) < 6 and -.06 < wv[0] < .03

    def tidy():
        """Drops the pieces cut off from the head and loose vertices; returns the faces dropped."""
        pieces = face_components(bm)
        main = max(pieces, key=len)
        stray = [f for part in pieces if part is not main for f in part]
        if stray:
            bmesh.ops.delete(bm, geom=stray, context='FACES_ONLY')
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
        return len(stray)

    removed += tidy()
    # Inner shells (faces no outside ray reaches, as behind the female's recess) cut by the cylinder leave
    # loops inside the head: they are flooded away through hidden faces. A vertex touching the hole twice
    # (a bow-tie) splits the border: its faces go too. Until the border is one clean loop.
    for _ in range(30):
        edges = [e for e in bm.edges if e.is_boundary and all(near(v) for v in e.verts)]
        degree = {}
        for e in edges:
            for v in e.verts:
                degree[v] = degree.get(v, 0) + 1
        bad = [v for v, d in degree.items() if d > 2]
        loops = ordered_loop(edges)
        if not bad and len(loops) == 1:
            break
        kill = {f for v in bad for f in v.link_faces if f[patch] == 0}
        if len(loops) > 1:
            depth = [np.mean(frame.normalised(np.array([v.co[:] for v in loop]))[2]) for loop in loops]
            skin = int(np.argmax(depth))
            front = {v for k, loop in enumerate(loops) if k != skin for v in loop}
            seen = set()
            while front:
                grow = {f for v in front for f in v.link_faces if f not in seen and f[patch] == 0 and f[hidden]}
                seen |= grow
                front = {v for f in grow for v in f.verts}
            kill |= seen
        if not kill:
            break
        removed += len(kill)
        bmesh.ops.delete(bm, geom=list(kill), context='FACES_ONLY')
        removed += tidy()
    edges = [e for e in bm.edges if e.is_boundary and all(near(v) for v in e.verts)]
    loops = ordered_loop(edges)
    if len(loops) != 1:
        # Diagnostics for the assertion below.
        for loop in loops:
            Ul, Vl, wl = frame.normalised(np.array([v.co[:] for v in loop]))
            print(f'  loop of {len(loop)}: U {Ul.min():.2f}..{Ul.max():.2f}, V {Vl.min():.2f}..{Vl.max():.2f}, '
                  f'w {wl.min() * 1000:.1f}..{wl.max() * 1000:.1f} mm')
            for f in list({f for v in loop for f in v.link_faces})[:6]:
                c = f.calc_center_median()
                print('    face', np.round(c[:], 4), 'hidden', f[hidden], 'normal', np.round(f.normal[:], 2))
    assert len(loops) == 1, f'{obj.name}: {len(loops)} open loops round the eye (sizes {[len(l) for l in loops]})'
    border = loops[0]
    bco = np.array([v.co[:] for v in border])
    bU, bV, bw = frame.normalised(bco)
    poly = np.stack([bU, bV], 1)
    area = .5 * np.sum(poly[:, 0] * np.roll(poly[:, 1], -1) - np.roll(poly[:, 0], -1) * poly[:, 1])
    if area < 0:
        border.reverse()
        poly = poly[::-1]
        bU, bV, bw = bU[::-1], bV[::-1], bw[::-1]
    phi = np.arctan2(bV, bU) % (2 * np.pi)
    residual = bw - skin_w(coeff, bU * a, bV * b)

    theta = 2 * np.pi * np.arange(SEGMENTS) / SEGMENTS
    rb = np.array([ray_radius(poly, t) for t in theta])
    order = np.argsort(phi)
    res_at = np.interp(theta, phi[order], residual[order], period=2 * np.pi)

    # The remaining faces' border, sampled at the rings' angles (where the outer lid ring meets it): fixed
    # points on the head that every layout key keeps.
    bu, bv = rb * np.cos(theta) * a, rb * np.sin(theta) * b
    border_points = np.array([frame.point(*p) for p in zip(bu, bv, skin_w(coeff, bu, bv) + res_at)])
    # The outer lid ring, as built: it stays put for every layout key (the zipper to the border never moves,
    # so its thin faces cannot turn over); the inner lid rings take up the lid edge's move.
    f_out = max(LID_RINGS)
    ro = 1 + f_out * (rb - 1)
    ou, ov = ro * np.cos(theta) * a, ro * np.sin(theta) * b
    outer_points = np.array([frame.point(*p) for p in zip(ou, ov, skin_w(coeff, ou, ov) + res_at * f_out * f_out)])

    def aim(du, dv):
        """The eye frame moved by (du, dv) in its plane onto the skin there and turned to the skin's normal
        (as place_frame does), and the skin fitted again in it: a moved eye sits on the face as the built one
        does (the face curves away under a fixed frame, and the plate would meet the lid)."""
        if du == 0 and dv == 0:
            return frame, coeff
        moved = EyeFrame(frame.o, frame.sign, 0.0)
        moved.ex, moved.ez, moved.en = frame.ex.copy(), frame.ez.copy(), frame.en.copy()
        moved.o = frame.point(du, dv, skin_w(coeff, du, dv)[0])
        k = coeff
        moved.turn_to(frame.en - (k[1] + 2 * k[3] * du + k[4] * dv) * frame.ex - (k[2] + k[4] * du + 2 * k[5] * dv) * frame.ez)
        for _ in range(3):
            k = refit(moved)
            moved.o = moved.point(0, 0, k[0])
            moved.turn_to(moved.en - k[1] * moved.ex - k[2] * moved.ez)
        return moved, refit(moved)

    def shape(t):
        """The rebuilt rings (lid rings, lid edge, cavity), the cavity's centre, the plate's depth and the
        frame they are built in, for the eye transform t (layout_transform; IDENTITY: the eye as built). The
        frame is moved onto the skin (aim), the opening scaled and turned in it; the lid rings run from the
        moved lid edge to the remaining faces' border, which never moves (so every t has the same topology)."""
        f_t, k_t = aim(*t['offset'])
        s = 1 + t['size']
        c, sn = math.cos(math.radians(t['tilt'])), math.sin(math.radians(t['tilt']))

        def opening(R):
            x, y = R * np.cos(theta) * a * s, R * np.sin(theta) * b * s
            return c * x - sn * y, sn * x + c * y
        # The border points and the outer lid ring in this frame, and their height above its fitted skin.
        Bu, Bv, Bw = f_t.local(border_points)
        res_t = Bw - skin_w(k_t, Bu, Bv)
        Ou, Ov, Ow = f_t.local(outer_points)
        res_o = Ow - skin_w(k_t, Ou, Ov)
        rings = []
        u_rim, v_rim = opening(np.ones(SEGMENTS))
        for f in reversed(LID_RINGS):
            if f == f_out:
                rings.append(outer_points.copy())
                continue
            # From the lid edge toward the outer lid ring (as built: the same point as toward the border at f).
            g = f / f_out
            u, v = u_rim + g * (Ou - u_rim), v_rim + g * (Ov - v_rim)
            w_k = skin_w(k_t, u, v) + res_o * g * g
            rings.append(np.array([f_t.point(*p) for p in zip(u, v, w_k)]))
        w_rim = skin_w(k_t, u_rim, v_rim) - RIM_ROLL
        rings.append(np.array([f_t.point(*p) for p in zip(u_rim, v_rim, w_rim)]))
        # Where the plate passes under the lid edge (U = cos theta) it lies PLATE_GAP below it.
        w0 = float(np.min(w_rim + a * s * (PLATE_BEND * np.cos(theta) ** 2 + PLATE_BEND_V * np.sin(theta) ** 2))) - PLATE_GAP
        for r_c, ref, depth in CAVITY:
            u, v = opening(np.full(SEGMENTS, r_c))
            plate = w0 - a * s * (PLATE_BEND * (r_c * np.cos(theta)) ** 2 + PLATE_BEND_V * (r_c * np.sin(theta)) ** 2)
            w_c = (w_rim if ref == 'rim' else plate) - depth
            # Where the face curves back fast (the outer corner) the pocket keeps under the skin.
            # (The skin as the lid rings have it: the border's residual fades in from the rim.)
            fade = np.clip((r_c - 1) / np.maximum(rb - 1, 1e-6), 0, 1) ** 2
            w_c = np.minimum(w_c, skin_w(k_t, u, v) + res_t * fade - CAVITY_SKIN)
            rings.append(np.array([f_t.point(*p) for p in zip(u, v, w_c)]))
        centre = f_t.point(0, 0, w0 - CAVITY_CENTRE)
        # How far the moved lid edge keeps from the outer lid ring (normalised units of the built opening).
        Ur, Vr, _ = frame.normalised(rings[len(LID_RINGS)])
        Uo, Vo, _ = frame.normalised(outer_points)
        room = float(np.min([ray_radius(np.stack([Uo, Vo], 1), math.atan2(y, x)) - math.hypot(x, y) for x, y in zip(Ur, Vr)]))
        return rings, centre, w0, room, f_t

    rings, centre, w0, room, _ = shape(IDENTITY)

    # Every rebuilt vertex carries its id (eye_vert, 1-based) so the layout shape keys can find it later.
    # (The layer is made first thing: adding one invalidates the vertices already referenced.)
    verts = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    centre_vert = bm.verts.new(Vector(centre))
    base_id = 1 + slot * 10000
    for k, ring in enumerate(verts):
        for j, vert in enumerate(ring):
            vert[ids] = base_id + k * 100 + j
    centre_vert[ids] = base_id + 9999
    layout = {}
    for key, t in layout_keys(frame, layout_scale):
        k_rings, k_centre, k_w0, k_room, k_frame = shape(t)
        moved = {base_id + k * 100 + j: k_rings[k][j] - rings[k][j] for k in range(len(rings)) for j in range(SEGMENTS)}
        moved[base_id + 9999] = k_centre - centre
        blender, godot = godot_transform(transformed_frame(k_frame, dict(t, offset=(0.0, 0.0))), k_w0, 1 + t['size'])
        layout[key] = {'delta': moved, 'room': k_room, 'transform_blender': blender, 'transform_godot': godot}
    # The patch has its own texture (the patch material, baked by bake_patch): planar coordinates in the eye
    # frame, so no seam runs through it. The lid edge's lip and the cavity take the texel of the painted-
    # over skin just under the eye.
    # (Every border vertex inside: a border that is not star-shaped round the eye reaches past rb, and a corner
    # past the reach would wrap round into the other side of the patch.)
    reach = float(max(rb.max(), np.abs(poly).max())) * 1.04
    floor_uv = patch_uv(np.array([0.0]), np.array([-1.25]), reach, slot)[0]
    cavity_verts = {v for ring in verts[len(LID_RINGS) + 1:] for v in ring} | {centre_vert}
    rim_verts = set(verts[len(LID_RINGS)])
    new_faces = []
    flip = frame.sign < 0

    def face(vs):
        vs = list(reversed(vs)) if flip else list(vs)
        try:
            f = bm.faces.new(vs)
        except ValueError:
            return
        f[patch] = tag
        f.smooth = True
        f.material_index = material_index
        if any(v in cavity_verts for v in vs) or all(v in rim_verts for v in vs):
            uvs = np.tile(floor_uv, (len(vs), 1))
        else:
            Uf, Vf, _ = frame.normalised(np.array([v.co[:] for v in vs]))
            uvs = patch_uv(Uf, Vf, reach, slot)
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = tuple(uv)
        new_faces.append(f)

    # The remaining faces' border to the outer lid ring: a zipper by arc length (the border need not be
    # star-shaped round the eye), both starting at angle 0.
    outer = verts[0]
    n_b = len(border)
    start = int(np.argmin(np.abs((phi + np.pi) % (2 * np.pi) - np.pi)))
    ordered = [border[(start + j) % n_b] for j in range(n_b)] + [border[start]]
    pts = np.array([poly[(start + j) % n_b] for j in range(n_b + 1)])
    arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    arc /= arc[-1]
    ring_s = np.arange(SEGMENTS + 1) / SEGMENTS
    ring = outer + [outer[0]]
    i = k = 0
    while i < n_b or k < SEGMENTS:
        if k >= SEGMENTS or (i < n_b and arc[i + 1] <= ring_s[k + 1]):
            face([ring[k], ordered[i], ordered[i + 1]])
            i += 1
        else:
            face([ring[k], ordered[i], ring[k + 1]])
            k += 1
    for prev, cur in zip(verts, verts[1:]):
        for j in range(SEGMENTS):
            j1 = (j + 1) % SEGMENTS
            face([cur[j], prev[j], prev[j1], cur[j1]])
    last = verts[-1]
    for j in range(SEGMENTS):
        face([centre_vert, last[j], last[(j + 1) % SEGMENTS]])

    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    holes = boundary_count(obj)
    print(f'{obj.name} eye {"L" if frame.sign > 0 else "R"}: removed {removed} faces, '
          f'border {n_b} vertices (r {rb.min():.2f}-{rb.max():.2f}), {len(new_faces)} new faces; '
          f'plate {(-w0) * 1000:.2f} mm behind the skin centre; open loops on the head: {holes}')
    for key, data in layout.items():
        print(f'  layout {key}: the lid edge keeps {data["room"]:.2f} a from the outer lid ring (built: {room:.2f} a)')
    return {'plate_w': w0, 'border_r': [round(float(rb.min()), 3), round(float(rb.max()), 3)], 'reach': reach,
            'removed_faces': removed, 'new_faces': len(new_faces), 'room': room, 'layout': layout}


def face_components(bm):
    seen, parts = set(), []
    for start in bm.faces:
        if start in seen:
            continue
        seen.add(start)
        stack, part = [start], []
        while stack:
            f = stack.pop()
            part.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g not in seen:
                        seen.add(g)
                        stack.append(g)
        parts.append(part)
    return parts


def boundary_count(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    loops = ordered_loop([e for e in bm.edges if e.is_boundary])
    bm.free()
    return len(loops)


# --- The brows: one brow for every face base ------------------------------------------------------------
# The faces' own painted brows (his low over the outer half, hers a steep stroke from the inner corner) are
# painted over with the skin, and one brow is drawn in their place on both faces (character sheet 2026-12-07):
# a thin arc, blunt at the inner end, rising to its highest past the middle and tapering into the tail.
# Head-level coordinates from the eye's centre, in 1e-3 height units, projected from the front: x toward the
# outer corner, z up. width: the full thickness along x.
BROW = {
    'centre': [(-12.5, 8.8), (-6.0, 11.4), (1.0, 12.6), (7.0, 12.0), (12.5, 9.0)],
    'width': [(-12.5, 1.5), (-6.0, 1.35), (1.0, 1.1), (7.0, .7), (12.5, .22)],
    'color': (.13, .1, .1),
    'feather': .22,                     # the soft edge (same units)
}
# The old brows: texels in this box (same coordinates) whose colour is `differ` or more from the skin's (the
# brow and the light fringe along her brow's top), grown by `grow` texels, are painted over. Her brow runs out
# onto the temple: the box reaches past rasterise's reach there.
BROW_ERASE = {'x': (-24.0, 34.0), 'z': (-2.0, 26.0), 'differ': .03, 'grow': 2}


def brow_xz(frame, p):
    d = np.atleast_2d(p) - frame.o
    return d[:, 0] * frame.sign * 1000, (d[:, 2] - _FACE['brow_lift']) * 1000


def brow_cover(frame, p):
    """How much of the brow covers surface points p (N, 3): 0..1."""
    x, z = brow_xz(frame, p)
    c = BROW['centre']
    xc = np.clip(x, c[0][0], c[-1][0])
    zc = _curve(c, xc)
    half = np.interp(xc, [q[0] for q in BROW['width']], [q[1] for q in BROW['width']]) / 2
    dist = np.hypot(x - xc, z - zc) - half          # round caps past both ends
    return np.clip(.5 - dist / BROW['feather'], 0, 1)


def brow_box(frame, p):
    x, z = brow_xz(frame, p)
    (x0, x1), (z0, z1) = BROW_ERASE['x'], BROW_ERASE['z']
    return (x > x0) & (x < x1) & (z > z0) & (z < z1)


def brow_layers(points, owner, frames):
    """Per texel (points: (h, w, 3) surface points, owner: the eye frame index or -1): the erase box and the
    brow's cover."""
    box = np.zeros(owner.shape, bool)
    cover = np.zeros(owner.shape)
    for index, frame in enumerate(frames):
        at = owner == index
        if at.any():
            box[at] = brow_box(frame, points[at])
            cover[at] = brow_cover(frame, points[at])
    return box, cover


def erase_brows(rgb, box, skin):
    """The old brows' texels (in box, off the skin's colour), grown a little within the box."""
    dark = box & (np.linalg.norm(rgb - skin, axis=-1) > BROW_ERASE['differ'])
    for _ in range(BROW_ERASE['grow']):
        grown = dark.copy()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            grown |= np.roll(np.roll(dark, dy, 0), dx, 1)
        dark = grown & box
    return dark


def draw_brows(rgb, cover):
    return rgb * (1 - cover[..., None]) + np.array(BROW['color']) * cover[..., None]


# --- The texture: paint the old eye over with the skin round it --------------------------------------

def paint_mask_at(frame, spec, p):
    """Whether surface points p (N, 3) lie in the eye's paint region."""
    U, V, w = frame.normalised(p)
    pc, (ru, rv) = spec['centre'], spec['radii']
    inside = ((U - pc[0]) / ru) ** 2 + ((V - pc[1]) / rv) ** 2 <= 1
    (x1, z1), (x2, z2) = spec['brow']
    x = p[:, 0] * frame.sign
    brow = z1 + (z2 - z1) * (x - x1) / (x2 - x1)
    keep = p[:, 2] > brow
    always = U * U + V * V <= PAINT_ALWAYS ** 2
    return ((inside & ~keep) | always) & (np.abs(w) < .02)


def rasterise(triangles, size, frames, specs, reach=3.6):
    """Texels of the triangles near the eyes: (mask, known) boolean images (row 0 = v 0), and each texel's
    surface point and eye (points, owner: -1 for none) for the brows."""
    width, height = size
    mask = np.zeros((height, width), bool)
    known = np.zeros((height, width), bool)
    points = np.zeros((height, width, 3), np.float32)
    owner = np.full((height, width), -1, np.int8)
    for index, (frame, spec) in enumerate(zip(frames, specs)):
        U, V, w = frame.normalised(triangles.co.reshape(-1, 3))
        r = np.hypot(U, V).reshape(-1, 3)
        front = (np.abs(w) < .03).reshape(-1, 3)
        in_box = brow_box(frame, triangles.co.reshape(-1, 3)).reshape(-1, 3)
        for t in np.nonzero((((r < reach) | in_box) & front).any(1))[0]:
            uv = triangles.uv[t] * (width, height) - .5
            lo = np.floor(uv.min(0)).astype(int)
            hi = np.ceil(uv.max(0)).astype(int)
            lo = np.clip(lo, 0, (width - 1, height - 1))
            hi = np.clip(hi, 0, (width - 1, height - 1))
            xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            pts = np.stack([xs.ravel(), ys.ravel()], 1).astype(float)
            a, b, c = uv
            m = np.array([[b[0] - a[0], c[0] - a[0]], [b[1] - a[1], c[1] - a[1]]])
            if abs(np.linalg.det(m)) < 1e-9:
                continue
            lam = np.linalg.solve(m, (pts - a).T).T
            l0 = 1 - lam.sum(1)
            inside = (lam[:, 0] >= -1e-3) & (lam[:, 1] >= -1e-3) & (l0 >= -1e-3)
            if not inside.any():
                continue
            bary = np.stack([l0, lam[:, 0], lam[:, 1]], 1)[inside]
            p = bary @ triangles.co[t]
            px = pts[inside].astype(int)
            painted = paint_mask_at(frame, spec, p)
            mask[px[painted, 1], px[painted, 0]] = True
            near = (np.hypot(*frame.normalised(p)[:2]) < reach) | brow_box(frame, p)
            known[px[near & ~painted, 1], px[near & ~painted, 0]] = True
            points[px[near, 1], px[near, 0]] = p[near]
            owner[px[near, 1], px[near, 0]] = index
    known &= ~mask
    return mask, known, points, owner


def inpaint(img, mask, known):
    """A harmonic fill of the masked texels from the known ones (other texels are left out: the UV gutters
    and other islands do not bleed in). Coarse to fine so it converges in few sweeps."""
    if not mask.any():
        return img
    if min(img.shape[:2]) > 24:
        h, w = img.shape[0] // 2 * 2, img.shape[1] // 2 * 2
        blk = lambda a: a[:h, :w].reshape(h // 2, 2, w // 2, 2, *a.shape[2:])
        kb = blk(known.astype(float))
        mb = blk(mask)
        weight = kb.sum((1, 3))
        # (A block with no known texel keeps its own mean: the caller fills the masked texels with the skin
        # first, so a masked patch out of reach of any known texel comes out skin, not black.)
        coarse = np.where(weight[..., None] > 0, (blk(img) * kb[..., None]).sum((1, 3)) / np.maximum(weight, 1e-9)[..., None],
                          blk(img).mean((1, 3)))
        cmask = mb.any((1, 3))
        cknown = (weight > 0) & ~cmask
        coarse = inpaint(coarse, cmask, cknown)
        up = np.repeat(np.repeat(coarse, 2, 0), 2, 1)
        fill = np.zeros_like(img)
        fill[:h, :w] = up
        img = img.copy()
        img[mask] = fill[mask]
    valid = (mask | known).astype(float)
    img = img.copy()
    for _ in range(80):
        total = np.zeros_like(img)
        count = np.zeros(img.shape[:2])
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            total += np.roll(np.roll(img * valid[..., None], dy, 0), dx, 1)
            count += np.roll(np.roll(valid, dy, 0), dx, 1)
        fresh = total / np.maximum(count, 1e-9)[..., None]
        update = mask & (count > 0)
        img[update] = fresh[update]
    return img


def bake_patch(source, triangles, eyes):
    """The patch texture: the original surface as seen along each eye's normal (the outermost triangle over
    every texel), its old eye painted over with the skin round it. `source`: the face texture's pixels
    (rows from the bottom); eyes: [(frame, reach, paint spec, skin fit)] in slot order."""
    size = PATCH_SIZE
    src_h, src_w = source.shape[:2]
    out = np.zeros((size, size, 3))
    depth = np.full((size, size), -np.inf)
    painted = np.zeros((size, size), bool)
    points = np.zeros((size, size, 3), np.float32)
    owner = np.full((size, size), -1, np.int8)
    for slot, (frame, reach, spec, _) in enumerate(eyes):
        U, V, w = frame.normalised(triangles.co.reshape(-1, 3))
        U, V, w = U.reshape(-1, 3), V.reshape(-1, 3), w.reshape(-1, 3)
        near = ((np.hypot(U, V) < reach * 1.3) & (np.abs(w) < .03)).any(1)
        for t in np.nonzero(near)[0]:
            corners = patch_uv(U[t], V[t], reach, slot) * size - .5
            lo = np.clip(np.floor(corners.min(0)).astype(int), 0, size - 1)
            hi = np.clip(np.ceil(corners.max(0)).astype(int), 0, size - 1)
            xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
            pts = np.stack([xs.ravel(), ys.ravel()], 1).astype(float)
            a, b, c = corners
            m = np.array([[b[0] - a[0], c[0] - a[0]], [b[1] - a[1], c[1] - a[1]]])
            if abs(np.linalg.det(m)) < 1e-9:
                continue
            lam = np.linalg.solve(m, (pts - a).T).T
            bary = np.stack([1 - lam.sum(1), lam[:, 0], lam[:, 1]], 1)
            inside = (bary >= -1e-3).all(1)
            # Keep to the slot's own half.
            half = (pts[:, 1] >= size / 2) if slot == 0 else (pts[:, 1] < size / 2)
            inside &= half
            if not inside.any():
                continue
            bary, px = bary[inside], pts[inside].astype(int)
            wt = bary @ w[t]
            front = wt > depth[px[:, 1], px[:, 0]]
            if not front.any():
                continue
            bary, px, wt = bary[front], px[front], wt[front]
            uv = bary @ triangles.uv[t]
            sx = np.clip((uv[:, 0] * src_w).astype(int), 0, src_w - 1)
            sy = np.clip((uv[:, 1] * src_h).astype(int), 0, src_h - 1)
            out[px[:, 1], px[:, 0]] = source[sy, sx, :3]
            depth[px[:, 1], px[:, 0]] = wt
            p = bary @ triangles.co[t]
            painted[px[:, 1], px[:, 0]] = paint_mask_at(frame, spec, p)
            points[px[:, 1], px[:, 0]] = p
            owner[px[:, 1], px[:, 0]] = slot
    hit = depth > -np.inf
    fill = painted | ~hit
    known = hit & ~fill
    skin = np.median(out[known], 0)
    # The old brows go with the old eye; the common brow is drawn after the fill, placed by where each texel
    # lands on the rebuilt surface (the patch's planar mapping on the fitted skin), not by the original
    # surface: where that folds (the ridge over her brow) the brow would be drawn twice.
    frames = [frame for frame, _, _, _ in eyes]
    box, _ = brow_layers(points, owner, frames)
    _, cover = brow_layers(*patch_points(eyes, size), frames)
    brows = erase_brows(out, box & hit, skin)
    fill |= brows
    known &= ~brows & (np.linalg.norm(out - skin, axis=-1) < .09)
    out[fill] = skin
    out = draw_brows(inpaint(out, fill, known), cover * hit)
    image = bpy.data.images.new('eye_patch', size, size, alpha=False)
    pixels = np.concatenate([out, np.ones((size, size, 1))], -1).astype(np.float32)
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    print(f'Patch texture {size}x{size}: {int(hit.sum())} texels from the face, {int((painted & hit).sum())} of them '
          f'painted over, {int(brows.sum())} of the old brows, {int((~hit).sum())} filled')
    return image


def patch_points(eyes, size):
    """Every patch texel's point on its eye's fitted skin (inverse of patch_uv) and its eye (the half)."""
    a, b = OPENING['a'], OPENING['b']
    points = np.zeros((size, size, 3))
    owner = np.zeros((size, size), np.int8)
    rows = (np.arange(size) + .5) / size
    cols = (np.arange(size) + .5) / size
    for slot, (frame, reach, _, coeff) in enumerate(eyes):
        half = rows >= .5 if slot == 0 else rows < .5
        v = rows[half] - (.5 if slot == 0 else 0)
        Vg, Ug = np.meshgrid((v * 4 - 1) * reach, (cols * 2 - 1) * reach, indexing='ij')
        u, vv = Ug.ravel() * a, Vg.ravel() * b
        w = skin_w(coeff, u, vv)
        p = frame.o + u[:, None] * frame.ex + vv[:, None] * frame.ez + w[:, None] * frame.en
        points[half] = p.reshape(Vg.shape + (3,))
        owner[half] = slot
    return points, owner


def paint_texture(image, mask, known, brows=None):
    """Paints the old eyes over (mask, from rasterise) in a copy of the face's texture. brows: (points, owner,
    frames) from rasterise: the old brows are painted over too and the common brow drawn. Returns the new
    image."""
    width, height = image.size
    known = known.copy()
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    # Only skin texels feed the fill: brows, lid lines and other paint next to the region are left out
    # (they would bleed into it).
    skin = np.median(pixels[known][:, :3], 0)
    known &= np.linalg.norm(pixels[..., :3] - skin, axis=-1) < .09
    cover = None
    if brows is not None:
        box, cover = brow_layers(*brows)
        old = erase_brows(pixels[..., :3].astype(float), box, skin)
        mask = mask | old
        known &= ~old
        print(f'Painting over {int(old.sum())} texels of the old brows')
    rows, cols = np.nonzero(mask | known)
    r0, r1, c0, c1 = rows.min(), rows.max() + 1, cols.min(), cols.max() + 1
    crop = pixels[r0:r1, c0:c1, :3].astype(float)
    crop[mask[r0:r1, c0:c1]] = skin
    pixels[r0:r1, c0:c1, :3] = inpaint(crop, mask[r0:r1, c0:c1], known[r0:r1, c0:c1])
    if cover is not None:
        pixels[..., :3] = draw_brows(pixels[..., :3].astype(float), cover)
    copy = bpy.data.images.new(image.name + '_eyes', width, height, alpha=False)
    copy.pixels.foreach_set(pixels.ravel())
    copy.update()
    print(f'Painted over {int(mask.sum())} texels of the old eyes ({int(known.sum())} skin texels round them)')
    return copy, int(mask.sum())


# --- The face: both eyes ----------------------------------------------------------------------------

def make_eyes(obj, face_id):
    """Carves both eyes of a face base (obj: its mesh in the final head coordinates) and paints the old
    eyes over. Returns the eyes.json data (without the file references). The face's opening_scale scales the
    opening (OPENING) while it is carved."""
    spec = FACES[face_id]
    k = spec.get('opening_scale', 1.0)
    OPENING.update(a=BASE_OPENING['a'] * k, b=BASE_OPENING['b'] * k)
    _FACE['brow_lift'] = spec.get('brow_lift', 0.0)
    try:
        return _make_eyes(obj, face_id, spec)
    finally:
        OPENING.update(BASE_OPENING)
        _FACE['brow_lift'] = 0.0


def _make_eyes(obj, face_id, spec):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv_layer = bm.loops.layers.uv.active
    all_tris = Triangles(bm, uv_layer)
    co = np.array([v.co[:] for v in bm.verts])
    hidden = face_visibility(bm, BVHTree.FromBMesh(bm))
    layer = bm.faces.layers.int.new('eye_hidden')
    visible = np.zeros(len(bm.verts), bool)
    for f, h in zip(bm.faces, hidden):
        f[layer] = int(h)
        if not h:
            for v in f.verts:
                visible[v.index] = True
    print(f'{obj.name}: {sum(hidden)} of {len(hidden)} faces hidden from outside (inner shells)')
    bm.to_mesh(obj.data)
    frames, sides = [], {}
    for side, sign in (('left', 1), ('right', -1)):
        frame, coeff, used = place_frame(co, visible, all_tris.tree, spec, sign)
        frames.append((side, frame, coeff, used))
        print(f'  eye {side}: centre {np.round(frame.o, 4)}, normal {np.round(frame.en, 3)}, skin fit on {used} points')

    # The patch texture comes from the original surface as seen from the front (inner shells left out).
    front_tris = Triangles(bm, uv_layer, lambda face: not face[layer])
    bm.free()
    # The face's own material (the cut part shares the whole mesh's, which the body and the rig export).
    material = obj.data.materials[0].copy()
    material.name = face_id
    obj.data.materials[0] = material
    node = next(n for n in material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image)
    width, height = node.image.size
    source = np.empty(width * height * 4, np.float32)
    node.image.pixels.foreach_get(source)
    source = source.reshape(height, width, 4)
    patch_material = material.copy()
    patch_material.name = face_id + '_eye_patch'
    obj.data.materials.append(patch_material)
    patch_index = len(obj.data.materials) - 1
    for slot, (side, frame, coeff, used) in enumerate(frames):
        result = carve_eye(obj, frame, coeff, slot + 1, spec['delete_r'], patch_index, slot,
                           lambda f: fit_skin(f, co, visible)[0], spec.get('layout_scale', 1.0))
        sides[side] = (frame, coeff, used, result)
    _LAYOUT_DELTAS[obj.name] = {}
    for side, (frame, coeff, used, result) in sides.items():
        for key, data in result['layout'].items():
            _LAYOUT_DELTAS[obj.name].setdefault(key, {}).update(data['delta'])
    for name in ('eye_hidden', 'eye_patch'):
        if name in obj.data.attributes:
            obj.data.attributes.remove(obj.data.attributes[name])
    patch_image = bake_patch(source, front_tris, [(sides[s][0], sides[s][3]['reach'], spec['paint'], sides[s][1])
                                                  for s in ('left', 'right')])
    patch_image.name = face_id + '_eye_patch'
    next(n for n in patch_material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image).image = patch_image
    # The old eye's paint left on the remaining faces round the patch.
    eye_frames = [f for _, f, _, _ in frames]
    mask, known, points, owner = rasterise(all_tris, (width, height), eye_frames, [spec['paint']] * 2)
    painted, count = paint_texture(node.image, mask, known, (points, owner, eye_frames))
    painted.name = face_id + '_basecolor'
    node.image = painted
    return eyes_data(face_id, sides, count)


def godot_transform(frame, w0, scale=1.0):
    """The plate's placement (EyeL / EyeR local axes -> head model space), Blender and glTF/Godot axes.
    Local plate axes: X along the eye (EyeL: outer, EyeR: toward the character's left), Y back, Z up,
    in units of the opening's semi-axis a."""
    origin = frame.point(0, 0, w0)
    x_axis = frame.ex if frame.sign > 0 else -frame.ex
    basis = np.stack([x_axis, -frame.en, frame.ez], 1) * OPENING['a'] * scale   # columns
    convert = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]], float)
    g_basis = convert @ basis @ convert.T
    g_origin = convert @ origin
    return ({'origin': [round(float(v), 6) for v in origin], 'columns': [[round(float(v), 6) for v in c] for c in basis.T]},
            {'origin': [round(float(v), 6) for v in g_origin], 'columns': [[round(float(v), 6) for v in c] for c in g_basis.T]})


def eyes_data(face_id, sides, painted):
    spec = FACES[face_id]
    out = {'opening': {'a': OPENING['a'], 'b': OPENING['b'], 'shape': 'ellipse', 'segments': SEGMENTS},
           'plate': {'extent': PLATE_EXTENT, 'bend': PLATE_BEND, 'bend_v': PLATE_BEND_V, 'gap_behind_lid': PLATE_GAP, 'mesh': {'left': 'EyeL', 'right': 'EyeR'}},
           'cavity': {'rim_roll': RIM_ROLL, 'rings': [list(c) for c in CAVITY], 'floor_below_plate': CAVITY_CENTRE, 'under_skin': CAVITY_SKIN},
           'opening_scale': spec.get('opening_scale', 1.0), 'roll_deg': spec['roll'], 'painted_texels': painted, 'sides': {}}
    for side, (frame, coeff, used, result) in sides.items():
        blender, godot = godot_transform(frame, result['plate_w'])
        out['sides'][side] = {
            'centre': [round(float(v), 5) for v in frame.o],
            'normal': [round(float(v), 4) for v in frame.en],
            'plate_depth': round(-result['plate_w'], 5),
            'skin_fit': {'coefficients': [round(float(c), 6) for c in coeff], 'points': used},
            'border_r': result['border_r'],
            'transform_blender': blender, 'transform_godot': godot,
        }
    out['layout'] = {
        'note': 'shape keys eye_<p>_pos / eye_<p>_neg (0..1) of the face; per side and key the plate placement '
                'at that key at 1 (same form as transform_*). Godot: M = I + sum(w_k * (T_k * T0^-1 - I))',
        'extent': {k: round(v * spec.get('layout_scale', 1.0), 6) for k, v in LAYOUT.items()},
        'layout_scale': spec.get('layout_scale', 1.0), 'params': list(LAYOUT_PARAMS),
        'room': {side: {'built': round(result['room'], 3), **{k: round(d['room'], 3) for k, d in result['layout'].items()}}
                 for side, (_, _, _, result) in sides.items()},
    }
    for side, (frame, coeff, used, result) in sides.items():
        out['layout'][side] = {k: {'transform_blender': d['transform_blender'], 'transform_godot': d['transform_godot']}
                               for k, d in result['layout'].items()}
    return out


def add_layout_keys(obj):
    """Adds the layout shape keys to a face base carved by make_eyes (after its other shape keys; the
    rebuilt vertices are found by their eye_vert id). Drops the eye_vert attribute."""
    deltas = _LAYOUT_DELTAS.pop(obj.name)
    attribute = obj.data.attributes['eye_vert']
    ids = np.zeros(len(obj.data.vertices), np.int32)
    attribute.data.foreach_get('value', ids)
    co = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    if obj.data.shape_keys is None:
        obj.shape_key_add(name='Basis', from_mix=False)
    for key, moved in deltas.items():
        target = co.copy()
        found = 0
        for index in np.nonzero(ids)[0]:
            delta = moved.get(int(ids[index]))
            if delta is not None:
                target[index] += delta
                found += 1
        assert found == len(moved), f'{obj.name} {key}: {found} of {len(moved)} rebuilt vertices found'
        block = obj.shape_key_add(name=key, from_mix=False)
        block.value = 0.0
        block.data.foreach_set('co', target.ravel())
        shift = np.linalg.norm(target - co, axis=1).max()
        print(f'Shape key {key} on {obj.name}: {found} vertices, largest move {shift * 1000:.2f} mm')
    obj.data.attributes.remove(attribute)


# --- The plate mesh -------------------------------------------------------------------------------

def plate_objects():
    """EyeL and EyeR: the bent oval plate (local units: a), UV 0-1 over its bounding box."""
    ratio = OPENING['b'] / OPENING['a']
    radii = [0, .2, .4, .6, .8, .92, 1.0]
    objects = []
    for name, mirror in (('EyeL', 1), ('EyeR', -1)):
        verts, uvs, faces = [], [], []
        for r in radii:
            count = 1 if r == 0 else SEGMENTS
            for j in range(count):
                t = 2 * math.pi * j / SEGMENTS
                x, z = r * PLATE_EXTENT * math.cos(t), r * PLATE_EXTENT * math.sin(t) * ratio
                verts.append((mirror * x, PLATE_BEND * x * x + PLATE_BEND_V * (z / ratio) ** 2, z))
                uvs.append(((x / PLATE_EXTENT + 1) / 2, (z / (PLATE_EXTENT * ratio) + 1) / 2))
        for j in range(SEGMENTS):
            faces.append((0, 1 + j, 1 + (j + 1) % SEGMENTS))
        for ring in range(1, len(radii) - 1):
            base, nxt = 1 + (ring - 1) * SEGMENTS, 1 + ring * SEGMENTS
            for j in range(SEGMENTS):
                j1 = (j + 1) % SEGMENTS
                faces.append((base + j, nxt + j, nxt + j1, base + j1))
        # Counter-clockwise in (x, z) faces -Y (out of the face); the mirrored plate turns it round.
        faces = [tuple(reversed(f)) for f in faces] if mirror < 0 else faces
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(verts, [], faces)
        uv = mesh.uv_layers.new(name='UVMap')
        for poly in mesh.polygons:
            for li in poly.loop_indices:
                uv.data[li].uv = uvs[mesh.loops[li].vertex_index]
        mesh.shade_smooth()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        normal = obj.data.polygons[0].normal
        assert normal.y < 0, f'{name} faces {tuple(normal)}'
        objects.append(obj)
    material = bpy.data.materials.new('eye_plate')
    for obj in objects:
        obj.data.materials.append(material)
    return objects


# --- The eye textures ---------------------------------------------------------------------------------
# Drawn in the plate's normalised coordinates (U, V in -PLATE_EXTENT..PLATE_EXTENT; the opening is the unit
# circle), the character's left eye: the outer corner at +U (EyeR mirrors the plate, not the texture). On the
# head V is squashed by b / a, so a round iris is drawn with V scaled by that ratio.
SUPERSAMPLE = 4


def _grid(size):
    width, height = size[0] * SUPERSAMPLE, size[1] * SUPERSAMPLE
    U = ((np.arange(width) + .5) / width * 2 - 1) * PLATE_EXTENT
    V = ((np.arange(height) + .5) / height * 2 - 1) * PLATE_EXTENT
    return np.meshgrid(U, V)        # row 0 = V lowest (Blender pixel order)


def _down(a):
    h, w = a.shape[0] // SUPERSAMPLE, a.shape[1] // SUPERSAMPLE
    return a.reshape(h, SUPERSAMPLE, w, SUPERSAMPLE, *a.shape[2:]).mean((1, 3))


def _curve(points, x):
    """A smooth curve through control points (x ascending, Catmull-Rom), sampled at x."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    xs, ys = [], []
    for i in range(1, len(p) - 2):
        s = np.linspace(0, 1, 40, endpoint=False)[:, None]
        p0, p1, p2, p3 = p[i - 1], p[i], p[i + 1], p[i + 2]
        c = .5 * (2 * p1 + (p2 - p0) * s + (2 * p0 - 5 * p1 + 4 * p2 - p3) * s ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * s ** 3)
        xs.append(c[:, 0])
        ys.append(c[:, 1])
    xs.append([p[-2, 0]])
    ys.append([p[-2, 1]])
    return np.interp(x, np.concatenate(xs), np.concatenate(ys))


def _stroke(U, V, x0, y0, dx, dy, length, width, bend):
    """A tapering stroke (a lash): from (x0, y0) along the unit direction (dx, dy) for `length`, `width` thick
    at the root and curling by `bend` (sideways, toward +U) at the tip."""
    s = (U - x0) * dx + (V - y0) * dy                 # along
    n = (U - x0) * dy - (V - y0) * dx                 # across (+: to the right of the direction)
    t = s / length
    inside = (t > 0) & (t < 1)
    centre = bend * t * t
    return inside & (np.abs(n - centre) < width * (1 - t) * .5 + .004)


# The eye (character sheet 2026-12-08, both sexes): a sharp, upturned almond. The inner corner low and pointed,
# the upper lid a long, nearly straight rise to the lifted outer corner, the lower lid round. A heavy upper line,
# thicker toward the outer corner, runs out into a pointed wing; a fine lower line runs the whole lower lid and
# meets the wing. A large iris cut by the upper lid and touching the lower line. Control points (U, V) in the
# opening's normalised coordinates; everything stays inside U^2 + V^2 = .97^2 (the lid's rolled edge).
EYE = {
    'inner': (-.82, -.32), 'outer': (.62, .3),
    'top': [(-.82, -.32), (-.66, -.08), (-.45, .1), (-.15, .21), (.2, .26), (.45, .29), (.62, .3)],
    'bottom': [(-.82, -.32), (-.62, -.58), (-.3, -.71), (0., -.72), (.28, -.62), (.47, -.4), (.58, -.08), (.62, .3)],
    # The upper line's top edge, out to the wing's tip; the wing's lower edge from the outer corner.
    'lash_top': [(-.87, -.27), (-.68, .03), (-.45, .22), (-.15, .35), (.2, .42), (.45, .46), (.66, .48), (.8, .475), (.88, .44)],
    'wing_bottom': [(.56, .3), (.7, .36), (.8, .41), (.88, .44)],
    # The iris toward the inner corner: the plates face out with the head's curve, so a centred iris looks
    # outward (2026-12-08).
    'iris': (-.18, .1, .45),            # centre U, V and radius (in a)
    'lash_color': (.07, .05, .05),
    'lower_color': (.2, .13, .12),
    # The closed eye: a lash line bowed down, keeping the lifted outer corner and the wing.
    'closed': [(-.86, -.26), (-.5, -.44), (0., -.48), (.45, -.32), (.72, -.02), (.88, .22)],
}
# The lashes (both sexes alike): over the upper line's outer half (root U, length, lean outward 0..1), under the
# lower line, hanging from the closed line (root U, length) and at the outer end of the 糸目 arc, and their
# weight. The lengths are those of lash length LASH_REF.
LASHES = {'upper': [(.04, .2, .3), (.25, .25, .5), (.45, .26, .75), (.63, .22, 1.05), (.77, .15, 1.5)],
          'lower': [(.22, .15, .2), (.4, .16, .45)],
          'closed': [(.05, .2), (.28, .23), (.5, .2)],
          'line': [(.4, .2, .5), (.6, .2, .85), (.76, .14, 1.3)],
          'width': .085}
# Lash length (the edit screen's まつ毛 slider, 0 none .. 1 long): the lashes are not painted into the eye texture.
# The mask's G channel holds per texel the length (0..1) from which the texel is lash, 1 where it never is; the
# shader draws lash_color where the character's lash_length reaches G. The strokes are drawn at LASH_LEVELS
# lengths, each LASHES' lengths times level / LASH_REF; at 1 the longest lashes still end inside the lid's edge.
LASH_REF = .7
LASH_LEVELS = 28
# The length each face base starts with (eyes.json "lash_length"), by its sex: the female's lashes as drawn
# before (LASH_REF), none on the male.
LASH_DEFAULT = {'male': 0.0, 'female': LASH_REF}
LINE_EYE = [(-.86, -.2), (-.45, .06), (0., .16), (.45, .14), (.86, .0)]   # 糸目: the arc


def _lid(points, k, centre):
    """A lid curve with its height about `centre` scaled by k."""
    return [(u, centre + (v - centre) * k) for u, v in points]


def _upper_lashes(U, V, scale, lash_top_at, closed_at=None):
    """The upper lashes at `scale` times LASHES' lengths: rooted on the upper line's top edge, leaning outward
    and curling up (or, closed, hanging from the closed line)."""
    out = np.zeros(U.shape, bool)
    if closed_at is not None:
        for x, length in LASHES['closed']:
            y = float(closed_at(np.array([x]))[0])
            d = np.array((.35, -1.0)) / math.hypot(.35, 1.0)
            out |= _stroke(U, V, x, y + .02, d[0], d[1], length * scale, LASHES['width'], -.05)
        return out
    for x, length, lean in LASHES['upper']:
        y = float(lash_top_at(np.array([x]))[0]) - .03
        d = np.array((lean, 1.0)) / math.hypot(lean, 1.0)
        out |= _stroke(U, V, x, y, d[0], d[1], length * scale, LASHES['width'], .07)
    return out


def _lash_lengths(draw, shape):
    """The mask's G channel (supersampled): per texel the lash length (0..1) from which draw(scale) covers it,
    1 where no length does. draw(scale) -> bool array, scale = the lengths' factor against LASHES."""
    lengths = np.ones(shape)
    for k in range(LASH_LEVELS, 0, -1):
        level = k / LASH_LEVELS
        lengths = np.where(draw(level / LASH_REF), level, lengths)
    return lengths


def _eye_textures(U, V, ratio, spec):
    """(open_rgba, mask, open_lashes, closed_rgba, closed_lashes) of one eye (EYE's lids) for one EYE_TYPES
    entry ({}: the standard eye). *_lashes: the mask's G channel (_lash_lengths)."""
    e = EYE
    lash_color = np.array(e['lash_color'])
    closed_rgba, closed_lashes = _closed_eye(U, V, lash_color)
    if spec.get('line'):
        (line, line_lashes), (shut, shut_lashes) = _line_eye(U, V, lash_color, 0.0), _line_eye(U, V, lash_color, -.06)
        return line, np.zeros(U.shape), line_lashes, shut, shut_lashes
    k = spec.get('narrow', 1.0)
    mid = -.2                                          # a narrowed eye closes toward this height
    top_raw = _curve(e['top'], U)
    top = _curve(_lid(e['top'], k, mid), U)
    bottom = _curve(_lid(e['bottom'], k, mid), U)
    x_in, x_out = e['inner'][0], e['outer'][0]
    span = (U > x_in) & (U < x_out)
    eye = span & (V < top) & (V > bottom)
    t = np.clip((U - x_in) / (x_out - x_in), 0, 1)

    # The white (whatever its colour) with the upper lid's shadow and a soft shade into both corners.
    sclera = np.array(spec.get('sclera', (.98, .97, .97)))
    shade = np.clip((top - V) / .34, 0, 1) * np.clip(1 - np.abs(t - .5) * 2.2 + .55, 0, 1)
    rgb = sclera * (.72 + .28 * shade[..., None])
    mask = np.zeros(U.shape)
    ui, vi, _ = e['iris']
    ri = spec.get('iris', e['iris'][2])
    # The iris keeps touching the lower line: its centre rides up with a narrowed lid, down for a smaller iris.
    bottom_at = float(_curve(_lid(e['bottom'], k, mid), np.array([ui]))[0]) * ratio
    vc = bottom_at + ri * .92
    du, dv = U - ui, V * ratio - vc
    d = np.hypot(du, dv) / ri
    lid_shadow = 1 - .45 * np.clip(1 - (top - V) / .3, 0, 1)
    highlight = np.zeros(U.shape, bool)
    if spec.get('blank'):
        # A clouded eye: a pale grey-white, a faint ring where the iris would be.
        ring = eye & (d > .86) & (d < 1)
        rgb = np.where(eye[..., None], np.array((.9, .91, .93)) * (.8 + .2 * shade[..., None]), rgb)
        rgb = np.where(ring[..., None], np.array((.76, .77, .8)), rgb)
    else:
        iris = eye & (d < 1)
        light = spec.get('iris_light', .5)
        g = (light - .16) + .34 * np.clip(.45 - dv / ri * .55, 0, 1)      # lighter toward the bottom
        if spec.get('pattern') == 'spiral':
            g = .52 + .3 * np.cos(2 * np.pi * d * 4.2)
            g = np.where(d < .12, .12, g)
        g = np.where(d > .86, g * .45, g)                                 # the limbal ring
        g = g * lid_shadow
        pupil = spec.get('pupil', 'round')
        if pupil == 'round':
            g = np.where(np.hypot(du / .26, dv / .46) / ri < 1, .07, g)
        elif pupil == 'slit':
            h = dv / (ri * .9)
            g = np.where((np.abs(h) < 1) & (np.abs(du) < ri * .11 * (1 - h * h)), .05, g)
        elif pupil == 'small':
            g = np.where(d < .3, g * .55, g)
        rgb = np.where(iris[..., None], g[..., None] * np.ones(3), rgb)
        star = np.zeros(U.shape, bool)
        if spec.get('pattern') == 'star':
            # A four-pointed star (an astroid) in the middle, white.
            r = ri * .66
            star = iris & ((np.abs(du) / r) ** .5 + (np.abs(dv) / r) ** .5 < 1)
            rgb = np.where(star[..., None], np.ones(3), rgb)
        if spec.get('shine', True):
            f = ri / .45
            big = np.hypot((du + .14 * f) / .9, (dv - .1 * f) / 1.1) < .09 * f
            small = np.hypot(du - .17 * f, dv + .2 * f) < .038 * f
            highlight = (big | small) & eye & ~star
            rgb = np.where(highlight[..., None], np.ones(3), rgb)
        mask = (iris & ~highlight & ~star) * float(spec.get('tint', 1.0))

    # The upper line and its wing (moved with a narrowed lid), the pointed inner corner, the lower line.
    lift = top - top_raw
    lash_top_at = lambda x: _curve(e['lash_top'], x) + (_curve(_lid(e['top'], k, mid), x) - _curve(e['top'], x))
    lash_top = _curve(e['lash_top'], U) + lift
    wing_start, wing_end = e['wing_bottom'][0][0], e['lash_top'][-1][0]
    lower_edge = np.where(U < wing_start, top - .03, np.minimum(top - .03, _curve(e['wing_bottom'], U) + lift))
    lower_edge = np.where(U > x_out, _curve(e['wing_bottom'], U) + lift, lower_edge)
    lash = (U > e['lash_top'][0][0]) & (U < wing_end) & (V > lower_edge) & (V < lash_top)
    lash |= span & (V >= top - .03) & (V < top + .05)
    tick = (U > x_in - .03) & (U < x_in + .2) & (V <= bottom + .05) & (V > bottom - .035 - .08 * (1 - (U - x_in) / .2))
    weight = spec.get('lower', 1.0)
    lower = span & (V <= bottom + .015) & (V > bottom - (.022 + .03 * t) * weight) & ~eye
    def lashes(scale):
        out = _upper_lashes(U, V, scale, lash_top_at)
        for x, length, lean in LASHES['lower']:
            y = float(_curve(_lid(e['bottom'], k, mid), np.array([x]))[0]) - .02
            d = np.array((lean, -1.0)) / math.hypot(lean, 1.0)
            out |= _stroke(U, V, x, y, d[0], d[1], length * scale, LASHES['width'] * .7, -.03)
        return out
    lower_rgb = np.array(e['lower_color']) * (1 if weight <= 1 else .6)
    rgb = np.where(lower[..., None], lower_rgb, rgb)
    lines = lash | tick
    rgb = np.where(lines[..., None], lash_color, rgb)
    alpha = (eye | lines | lower).astype(float)
    mask = mask * ~lines
    return np.concatenate([rgb, alpha[..., None]], -1), mask, _lash_lengths(lashes, U.shape), closed_rgba, closed_lashes


def _closed_eye(U, V, lash_color):
    """The closed eye: the lash line bowed down, thickest in the middle, the wing kept, and the lashes hanging
    from it ((rgba, lashes))."""
    points = EYE['closed']
    x0, x1 = points[0][0], points[-1][0]
    curve = _curve(points, U)
    width = .04 + .075 * np.sin(np.pi * np.clip((U - x0) / (x1 - x0), 0, 1)) ** .6
    closed = (U > x0) & (U < x1) & (np.abs(V - curve) < width)
    lashes = _lash_lengths(lambda scale: _upper_lashes(U, V, scale, None, lambda x: _curve(points, x) - .04), U.shape)
    rgba = np.zeros(U.shape + (4,))
    rgba[..., :3] = lash_color
    rgba[..., 3] = closed
    return rgba, lashes


def _line_eye(U, V, lash_color, drop):
    """糸目: a bold arc, the middle raised, both ends tapering (the outer end a little higher), and three short
    lashes at its outer end ((rgba, lashes))."""
    points = [(u, v + drop) for u, v in LINE_EYE]
    x0, x1 = points[0][0], points[-1][0]
    curve = _curve(points, U)
    width = .03 + .075 * np.sin(np.pi * np.clip((U - x0) / (x1 - x0), 0, 1)) ** .6
    line = (U > x0) & (U < x1) & (np.abs(V - curve) < width)

    def lashes(scale):
        out = np.zeros(U.shape, bool)
        for x, length, lean in LASHES['line']:
            y = float(_curve(points, np.array([x]))[0]) + .06
            d = np.array((lean, 1.0)) / math.hypot(lean, 1.0)
            out |= _stroke(U, V, x, y, d[0], d[1], length * scale, LASHES['width'], .05)
        return out
    rgba = np.zeros(U.shape + (4,))
    rgba[..., :3] = lash_color
    rgba[..., 3] = line
    return rgba, _lash_lengths(lashes, U.shape)


# --- The eye types (face_patterns.json "eye_type", character sheet 2026-12-07) -----------------------------
# One texture set per type and sex (eyes/types/<id>/<sex>/, the same for both sexes now that the lashes are the
# shader's), drawn on EYE's lids and lines. Keys:
#   line: the eye is a bold arc (糸目); narrow: the lids' height (1 = EYE's);
#   sclera: the white's colour; blank: no iris, a clouded eye with a faint ring;
#   iris: its radius (in a); iris_light: its brightness (the paint eye_color tints at that brightness);
#   pupil: round / slit / small / none; pattern: spiral / star (drawn over the iris);
#   tint: how much eye_color tints the iris (the mask's value); shine: the highlights; lower: the lower line's
#   weight (1 = EYE's).
EYE_TYPES = {
    'itome': {'line': True},                                                          # ① 糸目
    'dragon': {'iris': .62, 'iris_light': .62, 'pupil': 'slit'},                      # ② 竜眼: the iris fills the eye
    'demon': {'sclera': (.08, .07, .08), 'iris': .44, 'pupil': 'slit'},               # ③ 魔族: a black white
    'mystic': {'narrow': .82, 'iris': .4, 'pupil': 'slit'},                           # ④ 魔眼: narrow, a slit pupil
    'devil': {'sclera': (.66, .1, .09), 'iris': .42, 'iris_light': .6, 'pupil': 'slit'},  # ⑤ 悪魔: a red white
    'spiral': {'iris': .52, 'pattern': 'spiral', 'pupil': 'none', 'shine': False},    # ⑥ 渦巻き
    'star': {'iris': .48, 'iris_light': .26, 'pattern': 'star', 'pupil': 'none'},     # ⑦ 星眼
    'blank': {'blank': True, 'shine': False},                                         # ⑧ 白濁
    'pale': {'iris': .44, 'iris_light': .8, 'pupil': 'small', 'tint': .45, 'lower': 2.2},  # ⑨ 異形: a pale iris
}
SEXES = ('male', 'female')


def type_textures(kind, sex):
    """eye_textures for an EYE_TYPES entry (sex: the folder only, the textures are the same)."""
    U, V = _grid(TEXTURE_SIZE)
    return _finish(*_eye_textures(U, V, OPENING['b'] / OPENING['a'], EYE_TYPES[kind]))


def eye_textures(sex):
    """The standard eye (the same for both sexes): {'open': (rgba, mask), 'closed': (rgba, mask)} as float
    arrays, row 0 = the bottom; mask: (h, w, 2), the iris and the lash lengths."""
    U, V = _grid(TEXTURE_SIZE)
    return _finish(*_eye_textures(U, V, OPENING['b'] / OPENING['a'], {}))


def _down_median(a):
    """Downsampled by the median of each texel's samples (a threshold map: no averaged-in levels)."""
    h, w = a.shape[0] // SUPERSAMPLE, a.shape[1] // SUPERSAMPLE
    return np.median(a.reshape(h, SUPERSAMPLE, w, SUPERSAMPLE).transpose(0, 2, 1, 3).reshape(h, w, -1), -1)


def _finish(open_rgba, mask, open_lashes, closed_rgba, closed_lashes):
    result = {}
    for name, rgba, m, lashes in (('open', open_rgba, mask, open_lashes),
                                  ('closed', closed_rgba, np.zeros_like(mask), closed_lashes)):
        rgba = _down(rgba)
        a = rgba[..., 3:4]
        # Colour of the covered texels only (no dark fringe at the cut-out's edge).
        rgba[..., :3] = np.where(a > 0, rgba[..., :3] / np.maximum(a, 1e-6), rgba[..., :3])
        result[name] = (np.clip(rgba, 0, 1), np.clip(np.stack([_down(m), _down_median(lashes)], -1), 0, 1))
    return result


def mask_rgba(mask):
    """The mask image: R = the iris, G = the lash lengths, B = 0, opaque."""
    out = np.zeros(mask.shape[:2] + (4,))
    out[..., :2] = mask
    out[..., 3] = 1
    return out


def save_png(path, rgba):
    path.parent.mkdir(parents=True, exist_ok=True)
    height, width = rgba.shape[:2]
    image = bpy.data.images.new(path.stem, width, height, alpha=True)
    image.pixels.foreach_set(rgba.astype(np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = 'PNG'
    image.save()
    bpy.data.images.remove(image)
