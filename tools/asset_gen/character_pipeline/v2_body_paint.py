"""Character v2: the 001 base bodies' top repainted to the 002 bodies' clothes (2026-12-12).

The 001 Tripo bodies wear a black T-shirt (painted on their texture; its short sleeves and hem are shallow
geometry) over black shorts. The 002 bodies wear only the shorts (male) or the shorts and a sports bra
(female), so the 001 shirt is painted over here, on the body's own texture, in place:

  - every shirt texel (dark, above SHORTS_TOP, within TORSO_REACH of the midline, below the neck cut), grown by
    OUTLINE_GROW texels so the shirt's drawn outlines (the V-neck, the sleeve hems) go too, is painted in the
    skin colour measured round the shirt, shaded a little by its normal (the paint has no shirt shading to keep);
  - below SHORTS_TOP the shirt's hem stays black and reads as the shorts' waistband (the shirt hem is a few mm
    of geometry over the shorts' top);
  - the female gets a sports bra (BRA) in the shirt's black: a band from under the bust over the bust, a
    scooped neckline, straight straps over the shoulders.

Each texel's 3D position and normal come from the mesh's triangles in UV space (the rest pose, Blender axes:
faces -Y, left +X, up +Z, height 1.0). The source files are never touched: the image is changed in memory and
written with the body's glb (export_glb(..., image_format='JPEG')).
"""
import bpy
import numpy as np
from mathutils.kdtree import KDTree

# The shorts' top: 1.5 cm above the shirt's hem (z .585 on both bodies), so the hem's lip is the waistband.
SHORTS_TOP = .60
# The shirt: texels darker than DARK (mean of RGB) within TORSO_REACH of the midline (the hands stay) and below
# NECK_TOP (the body is cut at .855).
DARK = .3
TORSO_REACH = .2
NECK_TOP = .86
OUTLINE_GROW = 6
# The shirt's edge lines left on the bare skin round it (the sleeve hems on the upper arms, the collar round the
# neck: pale or dark lines in other UV islands than the shirt's, so the growth above misses them): texels within
# EDGE_REACH (3D) of the shirt's edge whose colour is off the skin by OFF_SKIN (start, full) go to the skin.
EDGE_REACH = .01
OFF_SKIN = (.03, .08)
# The skin's shading: only the undersides (below the chest, under the shoulders) darken, by up to SHADE as the
# normal turns down; the rest keeps the measured skin, the arms' and neck's tone.
SHADE = .1
# The sports bra (female), in rest-pose units (the female's armpit: z .745 at |x| .085, the torso's centre
# y -.005). bottom: the band's lower edge (under the bust, z .707). The top edge: in front of the straps the
# neckline, from front[0] at the middle up over the cups to front[1] (from |x| cup[0] to cup[1]); outside the
# straps the armhole, by the angle round the torso (0 front, 90 the side, 180 the back, about `centre_y`): from
# front[1] at armhole[0] down to `side` under the arm by armhole[1] (clear of the armpit, so the arm stays bare),
# then up to `back` from back_turn[0] to back_turn[1]. strap: |x| (inner, outer) of the straps, up to the neck cut.
# reach: the band's |x| limit (a safety margin; the torso is at most |x| .08 below the armpit).
BRA = {'bottom': .695, 'front': (.738, .776), 'cup': (.012, .05), 'centre_y': -.005,
       'armhole': (50.0, 88.0), 'side': .728, 'back_turn': (95.0, 130.0), 'back': .748,
       'strap': (.044, .066), 'reach': .1}
EDGE = .0006


def smoothstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bra_top(p):
    """The bra's top edge (z) above each position (n, 3)."""
    x, y = np.abs(p[:, 0]), p[:, 1]
    low, high = BRA['front']
    neckline = low + (high - low) * smoothstep(x, *BRA['cup'])
    angle = np.degrees(np.arctan2(x, BRA['centre_y'] - y))
    armhole = high + (BRA['side'] - high) * smoothstep(angle, *BRA['armhole'])         + (BRA['back'] - BRA['side']) * smoothstep(angle, *BRA['back_turn'])
    return np.where((x < BRA['strap'][1]) & (y < BRA['centre_y']), neckline, armhole)


def bra_weight(p):
    """0..1 per position (n, 3): how much of the sports bra covers it."""
    x, z = np.abs(p[:, 0]), p[:, 2]
    w = EDGE
    top = bra_top(p)
    band = smoothstep(z, BRA['bottom'] - w, BRA['bottom'] + w)
    under = 1 - smoothstep(z, top - w, top + w)
    inside = 1 - smoothstep(x, BRA['reach'] - w, BRA['reach'] + w)
    s0, s1 = BRA['strap']
    strap = smoothstep(x, s0 - w, s0 + w) * (1 - smoothstep(x, s1 - w, s1 + w))
    return band * np.maximum(under * inside, strap) * (z < NECK_TOP)


def _texels(obj, width, height):
    """Position and normal per texel of the triangles that reach the upper body (`placed`), and every
    triangle's texels (`covered`)."""
    me = obj.data
    me.calc_loop_triangles()
    co = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get('co', co)
    co = co.reshape(-1, 3)
    nr = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get('normal', nr)
    nr = nr.reshape(-1, 3)
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get('uv', uv)
    uv = uv.reshape(-1, 2)
    nt = len(me.loop_triangles)
    tv = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get('vertices', tv)
    tl = np.empty(nt * 3, np.int64)
    me.loop_triangles.foreach_get('loops', tl)
    tv, tl = tv.reshape(-1, 3), tl.reshape(-1, 3)
    tco = co[tv]
    near = (tco[:, :, 2].max(1) > SHORTS_TOP - .02) & (tco[:, :, 2].min(1) < NECK_TOP) \
        & (np.abs(tco[:, :, 0]).min(1) < TORSO_REACH)
    pos = np.zeros((height, width, 3), np.float32)
    nrm = np.zeros((height, width, 3), np.float32)
    covered = np.zeros((height, width), bool)
    placed = np.zeros((height, width), bool)
    # Every triangle marks its texels covered (the gutter fill must not reach into other islands); only those
    # near the upper body get a position.
    for verts, loops, wanted in zip(tv, tl, near):
        t = uv[loops] * (width, height)
        lo = np.clip(np.floor(t.min(0) - .5).astype(int), 0, (width - 1, height - 1))
        hi = np.clip(np.ceil(t.max(0) + .5).astype(int), 0, (width - 1, height - 1))
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0] + 1), np.arange(lo[1], hi[1] + 1))
        px = np.stack((xs.ravel() + .5, ys.ravel() + .5), -1)
        a, b, c = t
        v0, v1 = b - a, c - a
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-12:
            continue
        d = px - a
        l1 = (d[:, 0] * v1[1] - v1[0] * d[:, 1]) / den
        l2 = (v0[0] * d[:, 1] - d[:, 0] * v0[1]) / den
        l0 = 1 - l1 - l2
        inside = (l0 >= -.02) & (l1 >= -.02) & (l2 >= -.02)
        if not inside.any():
            continue
        tx, ty = xs.ravel()[inside], ys.ravel()[inside]
        covered[ty, tx] = True
        if not wanted:
            continue
        bary = np.clip(np.stack((l0[inside], l1[inside], l2[inside]), -1), 0, None)
        bary /= bary.sum(1, keepdims=True)
        pos[ty, tx] = bary @ co[verts]
        nrm[ty, tx] = bary @ nr[verts]
        placed[ty, tx] = True
    return pos, nrm, covered, placed


def _grow(mask, allowed, steps):
    for _ in range(steps):
        grown = mask.copy()
        grown[1:] |= mask[:-1]; grown[:-1] |= mask[1:]
        grown[:, 1:] |= mask[:, :-1]; grown[:, :-1] |= mask[:, 1:]
        mask = grown & allowed
    return mask


GUTTER = 8


def _fill_gutter(pixels, region, blocked):
    """The texels round the painted islands that no triangle covers (sampled by filtering and mipmaps): the
    nearest painted colour, grown out a texel at a time (as v2_ears.paint_ears). Texels in `blocked` stay."""
    region = region.copy()
    for _ in range(GUTTER):
        src = pixels[..., :3].copy()
        acc = np.zeros_like(src)
        cnt = np.zeros(src.shape[:2])
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            shifted = np.roll(region, (dy, dx), (0, 1))
            acc[shifted] += np.roll(src, (dy, dx), (0, 1))[shifted]
            cnt[shifted] += 1
        fill = (cnt > 0) & ~region & ~blocked
        if not fill.any():
            break
        pixels[fill, :3] = acc[fill] / cnt[fill][:, None]
        region |= fill


def _clean_edges(pixels, pos, shirt, upper, skin, changed):
    inner = shirt.copy()
    inner[1:] &= shirt[:-1]; inner[:-1] &= shirt[1:]
    inner[:, 1:] &= shirt[:, :-1]; inner[:, :-1] &= shirt[:, 1:]
    edge = pos[shirt & ~inner]
    tree = KDTree(len(edge))
    for i, p in enumerate(edge):
        tree.insert(p, i)
    tree.balance()
    off = np.linalg.norm(pixels[..., :3] - skin, axis=-1)
    cy, cx = np.nonzero(upper & ~shirt & (off > OFF_SKIN[0]))
    near = np.array([tree.find(p)[2] < EDGE_REACH for p in pos[cy, cx]], bool)
    cy, cx = cy[near], cx[near]
    w = smoothstep(off[cy, cx], *OFF_SKIN)[:, None]
    pixels[cy, cx, :3] = pixels[cy, cx, :3] * (1 - w) + skin[None] * w
    changed[cy, cx] = True
    print(f'Shirt edge lines cleaned: {len(cy)} texels near {len(edge)} edge texels')


def paint_top(obj, sex):
    """Paints the shirt of a 001 body (obj, materials[0]'s image) over: bare above the shorts, a sports bra
    for the female. In place, on the mesh's rest-pose coordinates (call before skinning moves anything)."""
    material = obj.data.materials[0]
    image = next(n for n in material.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image).image
    width, height = image.size
    pixels = np.empty(width * height * 4, np.float32)
    image.pixels.foreach_get(pixels)
    pixels = pixels.reshape(height, width, 4)
    pos, nrm, covered, placed = _texels(obj, width, height)
    x, z = np.abs(pos[..., 0]), pos[..., 2]
    upper = placed & (z > SHORTS_TOP - .004) & (z < NECK_TOP) & (x < TORSO_REACH)
    lum = pixels[..., :3].mean(-1)
    dark = upper & (lum < DARK)
    shirt = _grow(dark, upper, OUTLINE_GROW)
    # The skin round the shirt: the bare texels of the upper arms and the neck, near the median.
    bare = upper & ~shirt & (lum > .5)
    near = pixels[bare][:, :3]
    skin = np.median(near, 0)
    skin = np.median(near[np.linalg.norm(near - skin, axis=1) < .08], 0)
    cloth = np.median(pixels[dark][:, :3], 0)

    ty, tx = np.nonzero(shirt)
    p, n = pos[ty, tx], nrm[ty, tx]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    colour = skin[None] * (1 - SHADE * np.clip(-n[:, 2], 0, 1))[:, None]
    # Below SHORTS_TOP the shirt stays black (the waistband).
    keep = 1 - smoothstep(p[:, 2], SHORTS_TOP - EDGE, SHORTS_TOP + EDGE)
    old = pixels[ty, tx, :3]
    colour = colour * (1 - keep[:, None]) + old * keep[:, None]
    pixels[ty, tx, :3] = colour
    changed = shirt.copy()
    _clean_edges(pixels, pos, shirt, upper, skin, changed)
    if sex == 'female':
        by, bx = np.nonzero(upper)
        w = bra_weight(pos[by, bx])
        on = w > 0
        by, bx, w = by[on], bx[on], w[on]
        pixels[by, bx, :3] = pixels[by, bx, :3] * (1 - w[:, None]) + cloth[None] * w[:, None]
        changed[by, bx] = True
    _fill_gutter(pixels, changed, covered)
    image.pixels.foreach_set(pixels.ravel())
    image.update()
    # Packed, so the exporter writes the repainted pixels rather than the file on disk.
    image.pack()
    print(f'{obj.name}: shirt painted over on {image.name} ({len(ty)} texels; skin {np.round(skin, 3)}, '
          f'cloth {np.round(cloth, 3)}{", sports bra" if sex == "female" else ""})')
