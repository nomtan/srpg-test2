"""Character v2 Step 1 (1E): the eye cavities of the face bases, the eye plates and the placeholder eye textures.

Used by build_v2_parts.py (Blender). character-creator-design-v1.md 5.3:
  - each face base gets two shallow cavities with a rounded lid edge; the floor is closed (no hole, no back
    faces in view). The cavity has the same opening and depth on every face, so one eye plate and one kind
    of eye texture fit all of them.
  - the eye plate (eyes/eye_plate.glb, EyeL / EyeR) is a slightly bent oval behind the lid edge: its rim lies
    behind the lid all round, so the lid hides the plate's edge. Its placement per face is in eyes.json.
  - the eye textures (eyes/placeholder_<sex>/): open and closed, RGBA (alpha = the eye's shape) and an iris
    mask (R) that the Godot shader tints with eye_color.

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
OPENING = {'a': .013, 'b': .0072}       # semi-axes of the lid edge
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

# Per face (left eye; the right mirrors): the eye's centre (x, z) on the head, its roll (degrees, the outer
# corner up) and the paint region in the eye's normalised coordinates: an ellipse (centre, radii) cut by
# the brow (a line through two points (x, z) on the head: texels above it keep their paint). Inside
# U^2 + V^2 <= PAINT_ALWAYS the old eye is always painted over.
PAINT_ALWAYS = 1.04
FACES = {
    # His brows come down to the eye's inner corner: the paint keeps close round the opening and below it.
    'human_male_001': {'centre': (.021, .9312), 'roll': 12.0, 'delete_r': 1.5,
                       'paint': {'centre': (0.0, -.3), 'radii': (1.45, 1.35),
                                 'brow': ((.004, .9292), (.0313, .9382))}},
    # Her painted eye and its recess reach r ~1.7 (the outer flick): a wider part is rebuilt.
    'human_female_001': {'centre': (.0235, .9245), 'roll': 4.0, 'delete_r': 2.0,
                         'paint': {'centre': (.3, -.2), 'radii': (2.7, 2.5),
                                   'brow': ((.0073, .9272), (.02, .9335))}},
}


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


def carve_eye(obj, frame, coeff, tag, delete_r, material_index, slot):
    """Replaces the faces round one eye by the lid rings, the lid edge and the closed cavity.
    Returns the plate's placement and the patch's extent."""
    a, b = OPENING['a'], OPENING['b']
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv_layer = bm.loops.layers.uv.active
    patch = bm.faces.layers.int.get('eye_patch') or bm.faces.layers.int.new('eye_patch')
    bm.verts.ensure_lookup_table()

    hidden = bm.faces.layers.int.get('eye_hidden')
    co = np.array([v.co[:] for v in bm.verts])
    U, V, w = frame.normalised(co)
    r = np.hypot(U, V)
    # Everything in a short cylinder through the eye (along its normal, round the skin).
    sunk = w - skin_w(coeff, U * a, V * b)
    doomed_vert = (r < delete_r) & (sunk > -CUT_DEPTH) & (sunk < CUT_HEIGHT)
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

    def skin_point(r_k, fraction_k):
        u, v = r_k * np.cos(theta) * a, r_k * np.sin(theta) * b
        w_k = skin_w(coeff, u, v) + res_at * fraction_k
        return u, v, w_k

    rings = []          # (positions (K, 3), uvs (K, 2) or None)
    for f in reversed(LID_RINGS):
        r_k = 1 + f * (rb - 1)
        u, v, w_k = skin_point(r_k, f * f)
        rings.append(np.array([frame.point(*p) for p in zip(u, v, w_k)]))
    u_rim, v_rim, w_rim = skin_point(np.ones(SEGMENTS), np.zeros(SEGMENTS))
    w_rim = w_rim - RIM_ROLL
    rings.append(np.array([frame.point(*p) for p in zip(u_rim, v_rim, w_rim)]))
    # Where the plate passes under the lid edge (U = cos theta) it lies PLATE_GAP below it.
    w0 = float(np.min(w_rim + a * (PLATE_BEND * np.cos(theta) ** 2 + PLATE_BEND_V * np.sin(theta) ** 2))) - PLATE_GAP

    def plate_w(u, v):
        return w0 - a * (PLATE_BEND * (u / a) ** 2 + PLATE_BEND_V * (v / b) ** 2)
    for r_c, ref, depth in CAVITY:
        u, v = r_c * np.cos(theta) * a, r_c * np.sin(theta) * b
        w_c = (w_rim if ref == 'rim' else plate_w(u, v)) - depth
        # Where the face curves back fast (the outer corner) the pocket keeps under the skin.
        # (The skin as the lid rings have it: the border's residual fades in from the rim.)
        fade = np.clip((r_c - 1) / np.maximum(rb - 1, 1e-6), 0, 1) ** 2
        w_c = np.minimum(w_c, skin_w(coeff, u, v) + res_at * fade - CAVITY_SKIN)
        rings.append(np.array([frame.point(*p) for p in zip(u, v, w_c)]))
    centre = frame.point(0, 0, w0 - CAVITY_CENTRE)

    verts = [[bm.verts.new(Vector(p)) for p in ring] for ring in rings]
    centre_vert = bm.verts.new(Vector(centre))
    # The patch has its own texture (the patch material, baked by bake_patch): planar coordinates in the eye
    # frame, so no seam runs through it. The lid edge's lip and the cavity take the texel of the painted-
    # over skin just under the eye.
    reach = float(rb.max()) * 1.04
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
    return {'plate_w': w0, 'border_r': [round(float(rb.min()), 3), round(float(rb.max()), 3)], 'reach': reach,
            'removed_faces': removed, 'new_faces': len(new_faces)}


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
    """Texels of the triangles near the eyes: (mask, known) boolean images (row 0 = v 0)."""
    width, height = size
    mask = np.zeros((height, width), bool)
    known = np.zeros((height, width), bool)
    for frame, spec in zip(frames, specs):
        U, V, w = frame.normalised(triangles.co.reshape(-1, 3))
        r = np.hypot(U, V).reshape(-1, 3)
        front = (np.abs(w) < .03).reshape(-1, 3)
        for t in np.nonzero(((r < reach) & front).any(1))[0]:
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
            near = np.hypot(*frame.normalised(p)[:2]) < reach
            known[px[near & ~painted, 1], px[near & ~painted, 0]] = True
    known &= ~mask
    return mask, known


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
        coarse = (blk(img) * kb[..., None]).sum((1, 3)) / np.maximum(weight, 1e-9)[..., None]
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
    (rows from the bottom); eyes: [(frame, reach, paint spec)] in slot order."""
    size = PATCH_SIZE
    src_h, src_w = source.shape[:2]
    out = np.zeros((size, size, 3))
    depth = np.full((size, size), -np.inf)
    painted = np.zeros((size, size), bool)
    for slot, (frame, reach, spec) in enumerate(eyes):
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
            painted[px[:, 1], px[:, 0]] = paint_mask_at(frame, spec, bary @ triangles.co[t])
    hit = depth > -np.inf
    fill = painted | ~hit
    known = hit & ~fill
    skin = np.median(out[known], 0)
    known &= np.linalg.norm(out - skin, axis=-1) < .09
    out = inpaint(out, fill, known)
    image = bpy.data.images.new('eye_patch', size, size, alpha=False)
    pixels = np.concatenate([out, np.ones((size, size, 1))], -1).astype(np.float32)
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    print(f'Patch texture {size}x{size}: {int(hit.sum())} texels from the face, {int((painted & hit).sum())} of them '
          f'painted over, {int((~hit).sum())} filled')
    return image


def paint_texture(image, mask, known):
    """Paints the old eyes over (mask, from rasterise) in a copy of the face's texture. Returns the new image."""
    width, height = image.size
    known = known.copy()
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    # Only skin texels feed the fill: brows, lid lines and other paint next to the region are left out
    # (they would bleed into it).
    skin = np.median(pixels[known][:, :3], 0)
    known &= np.linalg.norm(pixels[..., :3] - skin, axis=-1) < .09
    rows, cols = np.nonzero(mask | known)
    r0, r1, c0, c1 = rows.min(), rows.max() + 1, cols.min(), cols.max() + 1
    crop = pixels[r0:r1, c0:c1, :3].astype(float)
    pixels[r0:r1, c0:c1, :3] = inpaint(crop, mask[r0:r1, c0:c1], known[r0:r1, c0:c1])
    copy = bpy.data.images.new(image.name + '_eyes', width, height, alpha=False)
    copy.pixels.foreach_set(pixels.ravel())
    copy.update()
    print(f'Painted over {int(mask.sum())} texels of the old eyes ({int(known.sum())} skin texels round them)')
    return copy, int(mask.sum())


# --- The face: both eyes ----------------------------------------------------------------------------

def make_eyes(obj, face_id):
    """Carves both eyes of a face base (obj: its mesh in the final head coordinates) and paints the old
    eyes over. Returns the eyes.json data (without the file references)."""
    spec = FACES[face_id]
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
        result = carve_eye(obj, frame, coeff, slot + 1, spec['delete_r'], patch_index, slot)
        sides[side] = (frame, coeff, used, result)
    for name in ('eye_hidden', 'eye_patch'):
        if name in obj.data.attributes:
            obj.data.attributes.remove(obj.data.attributes[name])
    patch_image = bake_patch(source, front_tris, [(sides[s][0], sides[s][3]['reach'], spec['paint']) for s in ('left', 'right')])
    patch_image.name = face_id + '_eye_patch'
    next(n for n in patch_material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image).image = patch_image
    # The old eye's paint left on the remaining faces round the patch.
    mask, known = rasterise(all_tris, (width, height), [f for _, f, _, _ in frames], [spec['paint']] * 2)
    painted, count = paint_texture(node.image, mask, known)
    painted.name = face_id + '_basecolor'
    node.image = painted
    return eyes_data(face_id, sides, count)


def godot_transform(frame, w0):
    """The plate's placement (EyeL / EyeR local axes -> head model space), Blender and glTF/Godot axes.
    Local plate axes: X along the eye (EyeL: outer, EyeR: toward the character's left), Y back, Z up,
    in units of the opening's semi-axis a."""
    origin = frame.point(0, 0, w0)
    x_axis = frame.ex if frame.sign > 0 else -frame.ex
    basis = np.stack([x_axis, -frame.en, frame.ez], 1) * OPENING['a']   # columns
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
           'roll_deg': spec['roll'], 'painted_texels': painted, 'sides': {}}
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
    return out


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


# --- The placeholder textures ------------------------------------------------------------------------
# Drawn in the plate's normalised coordinates (U, V in -PLATE_EXTENT..PLATE_EXTENT; the opening is the unit
# circle), the character's left eye: the outer corner at +U (EyeR mirrors the plate, not the texture).
EYE_STYLE = {
    'male': {'corners': (-.9, .9), 'top': .62, 'bottom': .5, 'iris': .33, 'lash': (.08, .13), 'flick': .0,
             'lash_color': (.16, .11, .1), 'spikes': 0},
    'female': {'corners': (-.88, .92), 'top': .84, 'bottom': .66, 'iris': .4, 'lash': (.12, .24), 'flick': .16,
               'lash_color': (.09, .06, .07), 'spikes': 3},
}
SUPERSAMPLE = 4


def _grid(size):
    width, height = size[0] * SUPERSAMPLE, size[1] * SUPERSAMPLE
    U = ((np.arange(width) + .5) / width * 2 - 1) * PLATE_EXTENT
    V = ((np.arange(height) + .5) / height * 2 - 1) * PLATE_EXTENT
    return np.meshgrid(U, V)        # row 0 = V lowest (Blender pixel order)


def _down(a):
    h, w = a.shape[0] // SUPERSAMPLE, a.shape[1] // SUPERSAMPLE
    return a.reshape(h, SUPERSAMPLE, w, SUPERSAMPLE, *a.shape[2:]).mean((1, 3))


def eye_textures(sex):
    """{'open': (rgba, mask), 'closed': (rgba, mask)} as float arrays, row 0 = the bottom."""
    style = EYE_STYLE[sex]
    U, V = _grid(TEXTURE_SIZE)
    ratio = OPENING['b'] / OPENING['a']
    x_in, x_out = style['corners']
    t = np.clip((U - x_in) / (x_out - x_in), 0, 1)
    inside_t = (U > x_in) & (U < x_out)
    top = style['top'] * np.sin(np.pi * t ** .85) ** .7
    bottom = -style['bottom'] * np.sin(np.pi * t ** 1.15) ** .9
    eye = inside_t & (V < top) & (V > bottom)

    # Sclera with the upper lid's shadow.
    rgb = np.zeros(U.shape + (3,))
    sclera = np.array((.97, .97, 1.0))
    shadow = np.array((.70, .72, .82))
    s = np.clip((top - V) / .3, 0, 1)
    rgb[:] = sclera * s[..., None] + shadow * (1 - s[..., None])
    # Iris (round on the head: V scaled by b / a), lighter toward the bottom, a dark limbal ring, the pupil.
    ui, vi, ri = .02, -.04, style['iris']
    d = np.hypot(U - ui, (V - vi) * ratio) / ri
    iris = eye & (d < 1)
    grad = np.clip(.5 - (V - vi) * ratio / ri * .5, 0, 1)
    g = .42 + .5 * grad
    g = np.where(d > .82, g * .55, g)
    g = np.where(d < .42, .1, g)
    g = g * (1 - .45 * np.clip((top - V) < .18, 0, 1))      # the lid's shadow over the iris
    rgb = np.where(iris[..., None], g[..., None] * np.ones(3), rgb)
    highlight = np.hypot(U - (ui + .13), (V - (vi + .5 * ri / ratio)) * ratio) < .075
    rgb = np.where((highlight & eye)[..., None], np.ones(3), rgb)
    mask = (iris & ~highlight).astype(float)

    # Upper lash line (thicker toward the outer corner, a flick past it), a thin lower line.
    lash_lo, lash_hi = style['lash']
    thick = lash_lo + (lash_hi - lash_lo) * t
    flick_t = np.clip((U - x_out + .12) / (.12 + style['flick'] + 1e-6), 0, 1)
    flick = (style['flick'] > 0) & (U > x_out - .12) & (U < x_out + style['flick']) & \
        (V > top + .02 * flick_t - .02) & (V < top + thick * (1 - flick_t) + .25 * flick_t * (1 - flick_t) + .05 * flick_t)
    upper = inside_t & (V >= top - .03) & (V < top + thick)
    lower = inside_t & (t > .45) & (V <= bottom + .02) & (V > bottom - .045 - .03 * t)
    lash_color = np.array(style['lash_color'])
    lines = upper | flick
    rgb = np.where(lines[..., None], lash_color, rgb)
    rgb = np.where((lower & ~eye)[..., None], np.array((.42, .28, .25)), rgb)
    for k in range(style['spikes']):
        cx = x_out - .1 - .14 * k
        tk = (cx - x_in) / (x_out - x_in)
        base = style['top'] * math.sin(math.pi * tk ** .85) ** .7
        spike = (np.abs(U - cx - (V - base) * .35) < .035 * (1 - np.clip((V - base) / .3, 0, 1))) & (V > base) & (V < base + .3)
        rgb = np.where(spike[..., None], lash_color, rgb)
        lines |= spike
    alpha = (eye | lines | lower).astype(float)
    open_rgba = np.concatenate([rgb, alpha[..., None]], -1)

    # Closed: the lash line curved down, short lashes below it.
    curve = .02 - .32 * np.sin(np.pi * t) ** .8
    width = .05 + (lash_hi - .04) * .6 * np.sin(np.pi * t) ** .5
    closed = inside_t & (np.abs(V - curve) < width)
    for k in range(style['spikes'] + 2):
        cx = x_in + (x_out - x_in) * (.45 + .12 * k)
        if cx >= x_out:
            continue
        tk = (cx - x_in) / (x_out - x_in)
        base = .02 - .32 * math.sin(math.pi * tk) ** .8
        spike = (np.abs(U - cx + (V - base) * .3) < .03 * (1 - np.clip((base - V) / .22, 0, 1))) & (V < base) & (V > base - .22)
        closed |= spike & (style['spikes'] > 0)
    closed_rgba = np.zeros(U.shape + (4,))
    closed_rgba[..., :3] = lash_color
    closed_rgba[..., 3] = closed

    result = {}
    for name, rgba, m in (('open', open_rgba, mask), ('closed', closed_rgba, np.zeros_like(mask))):
        rgba = _down(rgba)
        a = rgba[..., 3:4]
        # Colour of the covered texels only (no dark fringe at the cut-out's edge).
        rgba[..., :3] = np.where(a > 0, rgba[..., :3] / np.maximum(a, 1e-6), rgba[..., :3])
        result[name] = (np.clip(rgba, 0, 1), np.clip(_down(m), 0, 1))
    return result


def save_png(path, rgba):
    path.parent.mkdir(parents=True, exist_ok=True)
    height, width = rgba.shape[:2]
    image = bpy.data.images.new(path.stem, width, height, alpha=True)
    image.pixels.foreach_set(rgba.astype(np.float32).ravel())
    image.filepath_raw = str(path)
    image.file_format = 'PNG'
    image.save()
    bpy.data.images.remove(image)
