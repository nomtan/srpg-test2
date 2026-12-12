"""The ears of the v2 face bases (character-creator-design-v1.md): the ear type and the ears' paint.

Both face bases are the female base body's head (build_v2_parts.HEADS), so one set of measurements serves
both. Coordinates: the head in its final model space (Blender Z-up, faces -Y, height 1.0, chin .866).

- Which vertices are ear (`ear_weights`): the ear stands out of the skull's side between z EAR_Z and y EAR_Y;
  the skull's side there is taken from the head itself (per height, the widest point just in front of and
  just behind the ear, joined by a line), and a vertex is ear by how far it stands out of that line.
- The ear type: the shape key `ear_pointed` (0 human, 1 pointed: an elf / demon ear). The ear's upper back is
  drawn up, back and a little out toward one tip (POINT_TIP), the most at the helix's top-back point
  (POINT_ANCHOR) and fading out over POINT_RADIUS round it and below POINT_Z; the root stays (the move is
  scaled by the ear weight).
- The paint (`paint_ears`): Tripo's ear texture (dark smears on the rim and behind, a brown blot inside) is
  painted over with the skin colour round the ear, and an anime-style line drawn on the ear's outer side,
  designed on the side view (y, z): the helix's inner line (an arc round the ear's middle, open toward the
  face) and a short line of the concha. The lines are drawn where the surface looks outward (+x on the left),
  so the ear's back stays plain. The rest of the texture is untouched (texels are blended by the ear weight).
"""
import bmesh
import numpy as np
from mathutils import Matrix

# The ear's box (it lies within): heights and depth (y: + toward the back of the head), with the fade.
EAR_Z = (.893, .941)
EAR_Y = (.016, .052)
EAR_FADE = .004
# The skull's side is read in front of / behind the ear over these y bands.
SKULL_FRONT = (.008, .015)
SKULL_BACK = (.050, .058)
# How far (x) a vertex stands out of the skull's side line: ear from OUT[0], wholly from OUT[1].
OUT = (.0008, .004)

# ear_pointed: the tip's move (x outward, y back, z up) and where it is strongest.
POINT_TIP = np.array((.009, .018, .026))
POINT_ANCHOR = np.array((.054, .040, .936))
POINT_RADIUS = .024
POINT_Z = (.905, .936)
# The move grows with how far a vertex stands out of the skull's side (0 at POINT_ROOT[0], full at [1]), so the
# ear's back where it meets the head stays put (else it is drawn out into a thin spike behind the ear's top).
POINT_ROOT = (.001, .009)

# The paint: the ear in the side view, an ellipse (centre y, z; radii y, z), the lines on it.
EAR_CENTRE = np.array((.0345, .917))
EAR_RADII = np.array((.0105, .0205))
# helix line: an arc at HELIX_SCALE of the ear's radii, from angle HELIX_ARC[0] to [1] (degrees; 0 = back
# (+y), 90 = up), so it runs from the top-front over the back down to the lobe.
HELIX_SCALE = .66
HELIX_ARC = (118.0, -112.0)
# concha: a short arc nearer the front, smaller.
CONCHA_CENTRE = np.array((.0315, .913))
CONCHA_RADII = np.array((.0045, .0075))
CONCHA_ARC = (70.0, -80.0)
LINE_WIDTH = .0006           # half width (model units)
LINE_SOFT = .0003
LINE_COLOR = np.array((.58, .36, .29))
LINE_STRENGTH = .8
# the lines show where the surface faces the ear's front (FACING: out and forward, on the left; mirrored on
# the right) by OUTWARD[0] .. [1], so the ear's back (facing back and in) stays plain.
FACING = np.array((1.0, -.55, 0.0)) / np.linalg.norm((1.0, -.55))
OUTWARD = (.25, .55)
# Round the ear and under it (the side view's ellipse AROUND_CENTRE / AROUND_RADII, |x| over AROUND_X): the
# old paint's smears (dark blots and their grey highlights: off the skin colour by OFF_SKIN[0] .. [1]) are
# painted over with the skin too.
AROUND_CENTRE = np.array((.034, .905))
AROUND_RADII = np.array((.021, .034))
AROUND_X = .018
OFF_SKIN = (.05, .16)
# a light warm shade inside the helix line (the hollow), a fraction of the line colour.
HOLLOW = .04


def smoothstep(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def _world(obj):
    m = np.array(obj.matrix_world)
    co = np.array([v.co[:] for v in obj.data.vertices])
    return co @ m[:3, :3].T + m[:3, 3], m


def skull_side(co):
    """Per height bin: the skull's side x in front of and behind the ear (bins of .0025 over EAR_Z ± fade)."""
    z0, z1 = EAR_Z[0] - EAR_FADE, EAR_Z[1] + EAR_FADE
    edges = np.arange(z0, z1 + .0025, .0025)
    ax = np.abs(co[:, 0])
    table = []
    for lo in edges[:-1]:
        band = (co[:, 2] >= lo - .002) & (co[:, 2] < lo + .0045)
        front = band & (co[:, 1] >= SKULL_FRONT[0]) & (co[:, 1] < SKULL_FRONT[1])
        back = band & (co[:, 1] >= SKULL_BACK[0]) & (co[:, 1] < SKULL_BACK[1])
        table.append((lo + .00125, ax[front].max() if front.any() else np.nan, ax[back].max() if back.any() else np.nan))
    table = np.array(table)
    for column in (1, 2):
        good = ~np.isnan(table[:, column])
        table[:, column] = np.interp(table[:, 0], table[good, 0], table[good, column])
    return table


def out_of_skull(co):
    """How far (x) each vertex stands out of the skull's side line (negative inside)."""
    table = skull_side(co)
    front = np.interp(co[:, 2], table[:, 0], table[:, 1])
    back = np.interp(co[:, 2], table[:, 0], table[:, 2])
    t = np.clip((co[:, 1] - np.mean(SKULL_FRONT)) / (np.mean(SKULL_BACK) - np.mean(SKULL_FRONT)), 0, 1)
    return np.abs(co[:, 0]) - (front + (back - front) * t)


def ear_weights(co):
    """0..1 per vertex (both ears)."""
    out = smoothstep(out_of_skull(co), *OUT)
    box = (smoothstep(co[:, 2], EAR_Z[0] - EAR_FADE, EAR_Z[0]) * (1 - smoothstep(co[:, 2], EAR_Z[1], EAR_Z[1] + EAR_FADE))
           * smoothstep(co[:, 1], EAR_Y[0] - EAR_FADE, EAR_Y[0]) * (1 - smoothstep(co[:, 1], EAR_Y[1], EAR_Y[1] + EAR_FADE)))
    return out * box


def _connected_fill(obj, w, co):
    """The ear weight spread over the ear's own mesh: a vertex joined (by edges) to a full-weight vertex and
    inside the box keeps at least half (the ear's back, which lies close to the skull, is still ear)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.verts.ensure_lookup_table()
    # Vertices split at UV seams: joined by position.
    key = np.round(co / 1e-6).astype(np.int64)
    _, group = np.unique(key, axis=0, return_inverse=True)
    group = group.ravel()
    box = ear_weights_box(co)
    out = w.copy()
    for _ in range(3):
        grown = out.copy()
        for e in bm.edges:
            a, b = e.verts[0].index, e.verts[1].index
            grown[a] = max(grown[a], .5 * out[b] * box[a])
            grown[b] = max(grown[b], .5 * out[a] * box[b])
        merged = np.zeros(group.max() + 1)
        np.maximum.at(merged, group, grown)
        out = merged[group]
    bm.free()
    return out


def ear_weights_box(co):
    return ((co[:, 2] > EAR_Z[0]) & (co[:, 2] < EAR_Z[1]) & (co[:, 1] > EAR_Y[0]) & (co[:, 1] < EAR_Y[1])
            & (np.abs(co[:, 0]) > .036)).astype(float)


def mesh_ear_weights(obj):
    co, _ = _world(obj)
    return _connected_fill(obj, ear_weights(co), co), co


def add_ear_key(obj):
    """The shape key ear_pointed (after the other keys; relative to Basis). Returns the eyes.json "ears"."""
    w, co = mesh_ear_weights(obj)
    _, m = _world(obj)
    side = np.sign(co[:, 0])
    local = co * np.array((1, 1, 1))
    local[:, 0] = np.abs(local[:, 0])
    d = np.linalg.norm(local - POINT_ANCHOR, axis=1)
    reach = np.exp(-(d / POINT_RADIUS) ** 2 * 2.2)
    rise = smoothstep(co[:, 2], *POINT_Z)
    root = smoothstep(out_of_skull(co), *POINT_ROOT)
    k = w * reach * rise * root
    move = k[:, None] * POINT_TIP[None]
    move[:, 0] *= side
    # back to the object's own axes
    inv = np.linalg.inv(m[:3, :3])
    move_local = move @ inv.T
    if obj.data.shape_keys is None:
        obj.shape_key_add(name='Basis', from_mix=False)
    basis = np.array([v.co[:] for v in obj.data.shape_keys.key_blocks['Basis'].data])
    block = obj.shape_key_add(name='ear_pointed', from_mix=False)
    block.value = 0.0
    block.data.foreach_set('co', (basis + move_local).ravel())
    size = np.linalg.norm(move, axis=1)
    print(f'Shape key ear_pointed on {obj.name}: {int((w > .5).sum())} ear vertices, largest move '
          f'{size.max() * 1000:.2f} mm, moved {int((size > 1e-5).sum())} vertices')
    return {'shape_key': 'ear_pointed', 'types': {'human': 0.0, 'pointed': 1.0},
            'note': 'ear type: the shape key ear_pointed (0 human, 1 pointed); v2_ears.py'}


# --- The paint ----------------------------------------------------------------------------------------------

def _arc_distance(p, centre, radii, arc):
    """Distance (model units, roughly) from points p (y, z) to an elliptic arc, with the ends rounded."""
    a0, a1 = np.radians(arc[0]), np.radians(arc[1])
    angles = np.linspace(a0, a1, 160)
    pts = centre[None] + np.stack((np.cos(angles) * radii[0], np.sin(angles) * radii[1]), -1)
    best = np.full(len(p), np.inf)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        ab = b - a
        t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        best = np.minimum(best, np.linalg.norm(p - (a + t[:, None] * ab), axis=1))
    # thinner toward the ends (a brush stroke)
    return best


def _taper(p, centre, radii, arc):
    """1 in the middle of the arc, falling toward its ends (a stroke's taper)."""
    q = (p - centre[None]) / radii[None]
    angle = np.degrees(np.arctan2(q[:, 1], q[:, 0]))
    lo, hi = min(arc), max(arc)
    mid, half = (lo + hi) / 2, (hi - lo) / 2
    u = np.clip(np.abs(angle - mid) / half, 0, 1.2)
    return 1 - smoothstep(u, .7, 1.05)


# A drawn ear picture instead of the lines (`paint_ears(..., picture=EarPicture(path))`): the picture is the left
# ear seen from the side (the face toward the left, up up), the ear light skin on dark hair. Its ear box
# PIC_BOX (columns, rows: the front edge, the back edge, the top, the lobe's foot) is laid onto the ear's
# side-view box PIC_EAR (y front, y back, z top, z foot; the source head, before any move) and projected along x
# onto both ears (the right ear's mirror image is the same in y, z). The picture's own skin (PIC_SKIN, the median
# of its lightest texels) is tinted onto the face's skin; its hair (the dark texels joined to the picture's edge)
# becomes skin.
PIC_BOX = (40, 248, 89, 370)
PIC_EAR = (.0212, .0433, .9417, .8985)
PIC_LIGHT = .6               # red above this: the ear's skin (the hair is darker)
PIC_OUTWARD = (-.15, .15)     # the picture shows where the surface looks out of the head by this


class EarPicture:
    def __init__(self, path, box=PIC_BOX, ear=PIC_EAR):
        import bpy
        img = bpy.data.images.load(path, check_existing=False)
        w, h = img.size
        px = np.empty(w * h * 4, np.float32)
        img.pixels.foreach_get(px)
        bpy.data.images.remove(img)
        self.rgb = px.reshape(h, w, 4)[::-1, :, :3].copy()    # row 0 at the top, as the picture is drawn
        light = self.rgb[..., 0] > PIC_LIGHT
        hair = np.zeros(light.shape, bool)
        hair[0] = hair[-1] = True
        hair[:, 0] = hair[:, -1] = True
        hair &= ~light
        while True:
            g = hair.copy()
            g[1:] |= hair[:-1]; g[:-1] |= hair[1:]; g[:, 1:] |= hair[:, :-1]; g[:, :-1] |= hair[:, 1:]
            g &= ~light
            if (g == hair).all():
                break
            hair = g
        self.ear = ~hair
        bright = self.rgb[self.ear & light]
        self.skin = np.median(bright[bright.sum(1) > np.percentile(bright.sum(1), 50)], 0)
        self.rgb[hair] = self.skin          # no hair colour bleeds in at the ear's edge
        self.box, self.ear_box = box, ear

    def sample(self, yz):
        """Colour (tinted onto skin 1.0) and ear mask (0..1) at side-view points yz."""
        c0, c1, r0, r1 = self.box
        y0, y1, z0, z1 = self.ear_box
        col = c0 + (yz[:, 0] - y0) / (y1 - y0) * (c1 - c0)
        row = r0 + (yz[:, 1] - z0) / (z1 - z0) * (r1 - r0)
        h, w = self.ear.shape
        col = np.clip(col, 0, w - 1.001); row = np.clip(row, 0, h - 1.001)
        ci, ri = col.astype(int), row.astype(int)
        fc, fr = (col - ci)[:, None], (row - ri)[:, None]

        def bil(a):
            a = a.reshape(h, w, -1)
            return (a[ri, ci] * (1 - fc) * (1 - fr) + a[ri, ci + 1] * fc * (1 - fr)
                    + a[ri + 1, ci] * (1 - fc) * fr + a[ri + 1, ci + 1] * fc * fr)
        return bil(self.rgb) / self.skin[None], bil(self.ear.astype(np.float32))[:, 0]


def ear_texel_colour(p3, n3, skin, original, w, picture=None):
    """The repainted colour of ear texels: p3 / n3 their positions / normals (model space), original their old
    colour, w their ear weight. Returns the new colour."""
    yz = np.stack((p3[:, 1], p3[:, 2]), -1)
    if picture is not None:
        # the picture where the ear looks out of the head (+x on the left), the skin elsewhere
        out = smoothstep(n3[:, 0] * np.sign(p3[:, 0]), *PIC_OUTWARD)
        tint, inside = picture.sample(yz)
        colour = np.clip(tint * skin[None], 0, 1)
        k = (out * inside)[:, None]
        colour = skin[None] * (1 - k) + colour * k
        blend = smoothstep(w, .05, .6)[:, None]
        return original * (1 - blend) + colour * blend
    facing = np.sign(p3[:, 0])[:, None] * FACING[None] * np.array((1, 0, 0))[None] + FACING[None] * np.array((0, 1, 1))[None]
    outward = smoothstep(np.sum(n3 * facing, axis=1), *OUTWARD)
    helix_radii = EAR_RADII * HELIX_SCALE
    d1 = _arc_distance(yz, EAR_CENTRE, helix_radii, HELIX_ARC)
    width1 = LINE_WIDTH * (.45 + .55 * _taper(yz, EAR_CENTRE, helix_radii, HELIX_ARC))
    line1 = 1 - smoothstep(d1, width1, width1 + LINE_SOFT)
    d2 = _arc_distance(yz, CONCHA_CENTRE, CONCHA_RADII, CONCHA_ARC)
    width2 = LINE_WIDTH * .8 * (.4 + .6 * _taper(yz, CONCHA_CENTRE, CONCHA_RADII, CONCHA_ARC))
    line2 = 1 - smoothstep(d2, width2, width2 + LINE_SOFT)
    line = np.maximum(line1, line2) * outward * LINE_STRENGTH
    q = (yz - EAR_CENTRE[None]) / helix_radii[None]
    inside = (1 - smoothstep(np.linalg.norm(q, axis=1), .75, 1.0)) * outward * HOLLOW
    colour = np.repeat(skin[None], len(p3), 0)
    colour = colour * (1 - inside[:, None]) + (skin * .5 + LINE_COLOR * .5)[None] * inside[:, None]
    colour = colour * (1 - line[:, None]) + LINE_COLOR[None] * line[:, None]
    blend = smoothstep(w, .05, .6)[:, None]
    return original * (1 - blend) + colour * blend


def _triangles(obj, co):
    """Per loop triangle: the vertex indices, their UVs (texel space later) and the vertex normals."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    uv = mesh.uv_layers.active.data
    tris = []
    for t in mesh.loop_triangles:
        tris.append((tuple(t.vertices), tuple(uv[i].uv[:] for i in t.loops), t.material_index, t.normal[:]))
    return tris


def paint_ears(obj, image=None, picture=None):
    """Repaints the ears on the face's base texture (materials[0]'s image, or `image`), in place: the drawn lines,
    or `picture` (an EarPicture) in their place."""
    w, co = mesh_ear_weights(obj)
    _, m = _world(obj)
    normals = np.array([v.normal[:] for v in obj.data.vertices]) @ m[:3, :3].T
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    if image is None:
        material = obj.data.materials[0]
        image = next(n for n in material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image).image
    width, height = image.size
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    tris = [t for t in _triangles(obj, co) if t[2] == 0]

    covered = np.zeros((height, width), bool)       # every triangle of the base texture
    ear_w = np.zeros((height, width), np.float32)   # the ear weight of the ear texels (0 elsewhere)
    ear_p = np.zeros((height, width, 3), np.float32)
    ear_n = np.zeros((height, width, 3), np.float32)
    ear_mask = np.zeros((height, width), bool)
    near_skin = []
    around = np.zeros((height, width), np.float32)   # how near the ear the other texels round it lie (0..1)
    for verts, uvs, _, face_normal in tris:
        uv = np.array(uvs) * (width, height)
        lo = np.floor(uv.min(0) - .5).astype(int)
        hi = np.ceil(uv.max(0) + .5).astype(int)
        lo = np.clip(lo, 0, (width - 1, height - 1))
        hi = np.clip(hi, 0, (width - 1, height - 1))
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        px = np.stack((xs.ravel() + .5, ys.ravel() + .5), -1)
        a, b, c = uv
        v0, v1 = b - a, c - a
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        d = px - a
        l1 = (d[:, 0] * v1[1] - v1[0] * d[:, 1]) / den
        l2 = (v0[0] * d[:, 1] - d[:, 0] * v0[1]) / den
        l0 = 1 - l1 - l2
        eps = -.02
        inside = (l0 >= eps) & (l1 >= eps) & (l2 >= eps)
        if not inside.any():
            continue
        tx, ty = xs.ravel()[inside], ys.ravel()[inside]
        covered[ty, tx] = True
        wv = w[list(verts)]
        vy = co[list(verts)]
        q = (np.stack((vy[:, 1], vy[:, 2]), -1) - AROUND_CENTRE[None]) / AROUND_RADII[None]
        near_ear = (1 - smoothstep(np.linalg.norm(q, axis=1), .8, 1.0)) * (np.abs(vy[:, 0]) > AROUND_X)
        if near_ear.max() > 0:
            bary0 = np.clip(np.stack((l0[inside], l1[inside], l2[inside]), -1), 0, None)
            bary0 /= bary0.sum(1, keepdims=True)
            around[ty, tx] = np.maximum(around[ty, tx], bary0 @ near_ear)
        if wv.max() <= 0:
            if np.any(ear_weights_box(co[list(verts)]) > 0) or np.all(np.abs(co[list(verts), 1] - EAR_CENTRE[0]) < .03):
                # skin round the ear, for the skin colour
                if (np.abs(co[list(verts), 2] - EAR_CENTRE[1]) < .03).all():
                    near_skin.append(pixels[ty, tx, :3])
            continue
        bary = np.stack((l0[inside], l1[inside], l2[inside]), -1)
        bary = np.clip(bary, 0, None)
        bary /= bary.sum(1, keepdims=True)
        tw = bary @ wv
        tp = bary @ co[list(verts)]
        # the face's own normal (the vertex normals blur the thin ear's front and back together)
        tn = np.repeat((m[:3, :3] @ np.array(face_normal))[None], len(tw), 0)
        keep = tw >= ear_w[ty, tx]
        ear_w[ty[keep], tx[keep]] = tw[keep]
        ear_p[ty[keep], tx[keep]] = tp[keep]
        ear_n[ty[keep], tx[keep]] = tn[keep]
        ear_mask[ty, tx] = True
    near = np.concatenate(near_skin) if near_skin else pixels[covered][:, :3]
    skin = np.median(near, 0)
    # skin-like texels only (the dark smears round the ear left out)
    good = np.linalg.norm(near - skin, axis=1) < .08
    skin = np.median(near[good], 0)
    # the smears round the ear
    ay, ax = np.nonzero((around > 0) & ~(ear_mask & (ear_w > .6)))
    dark = smoothstep(np.linalg.norm(pixels[ay, ax, :3] - skin[None], axis=1), *OFF_SKIN) * around[ay, ax]
    pixels[ay, ax, :3] = pixels[ay, ax, :3] * (1 - dark[:, None]) + skin[None] * dark[:, None]
    ty, tx = np.nonzero(ear_mask)
    n = ear_n[ty, tx]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    pixels[ty, tx, :3] = ear_texel_colour(ear_p[ty, tx], n, skin, pixels[ty, tx, :3], ear_w[ty, tx], picture)
    # The gutter round the islands painted here (texels no triangle covers, sampled by filtering): the
    # nearest painted colour, a few texels out.
    full = ear_mask | (around > 0)
    region = full.copy()
    for _ in range(4):
        grown = region.copy()
        grown[1:] |= region[:-1]; grown[:-1] |= region[1:]
        grown[:, 1:] |= region[:, :-1]; grown[:, :-1] |= region[:, 1:]
        new = grown & ~region & ~covered
        if not new.any():
            break
        src = pixels[..., :3].copy()
        acc = np.zeros_like(src); cnt = np.zeros(src.shape[:2])
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            shifted = np.roll(region, (dy, dx), (0, 1))
            col = np.roll(src, (dy, dx), (0, 1))
            acc[shifted] += col[shifted]; cnt[shifted] += 1
        fill = new & (cnt > 0)
        pixels[fill, :3] = acc[fill] / cnt[fill][:, None]
        region |= fill
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    print(f'{obj.name}: ears repainted on {image.name}, {int(ear_mask.sum())} texels, skin {np.round(skin, 3)}')
    return image
