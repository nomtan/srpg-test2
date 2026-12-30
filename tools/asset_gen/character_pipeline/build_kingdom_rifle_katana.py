"""Build the kingdom's rifle and katana from their design, without Tripo.

Usage: python build_kingdom_rifle_katana.py

Reads reference/kingdom_rifle_katana.png, a drawing square from the side, and writes rifle.glb, katana.glb (drawn),
katana_scabbard.glb (empty) and katana_sheathed.glb into assets/characters/tripo/weapon/kingdom. Every part is a solid
of its own, measured on the drawing in its pixels (x right, y down, z out of it), and is painted by the drawing itself,
from both sides. What the drawing does not show (muzzle, lenses, the flat of the guard) has paint of its own.

A weapon lies in the frame of the hand that holds it, as those of split_weapon_sheet.py: the palm at the origin, +Y to
the tip or the muzzle, +X the way the edge or the trigger looks.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import extract_mini_headgear as kit

HERE = os.path.dirname(os.path.abspath(__file__))
DESIGN = os.path.join(HERE, "reference/kingdom_rifle_katana.png")
FOLDER = os.path.join(kit.ROOT, "assets/characters/tripo/weapon/kingdom")
WIDTH = 2048  # of the atlases
STRIP = 256  # under the drawing: the paint of what it does not show
INK = 7  # the outline taken off the edge of the drawing (a filter's size)
INSET = 3.2  # a part takes its paint this far inside its edges, or a third of the way in
CREASE = np.cos(np.radians(42))

# The palm on the drawing, and the size of a pixel. mini_arsenal.gd's TIPS for the katana is this.
# The rifle is 1 long, as the body is tall.
RIFLE = {"palm": (1052, 282), "size": 1. / 1243}
KATANA = {"palm": (1000, 473.5), "size": .00098}


class Paint:
    """The atlas: a piece of the drawing without its paper and outline, the strip below it."""

    def __init__(self, box, holes):
        self.box = box
        sheet = Image.open(DESIGN).convert("RGB")
        flat = sheet.copy()
        for seed in [(5, 5)] + holes: ImageDraw.floodfill(flat, seed, (255, 0, 255), thresh=70)
        solid = ~(np.asarray(flat) == (255, 0, 255)).all(2)
        self.solid = solid
        core = np.asarray(Image.fromarray(solid.astype(np.uint8) * 255).filter(ImageFilter.MinFilter(INK))) > 0
        x0, y0, x1, y1 = box
        image = (np.asarray(sheet, float) / 255)[y0:y1, x0:x1].copy()
        core = core[y0:y1, x0:x1]
        known = kit.bleed(image, core, 24)
        image[~known] = image[core].mean(0)
        self.zoom = WIDTH / (x1 - x0)
        self.high = round((y1 - y0) * self.zoom)
        big = Image.fromarray((image * 255).astype(np.uint8)).resize((WIDTH, self.high), Image.LANCZOS)
        self.image = np.zeros((self.high + STRIP, WIDTH, 3))
        self.image[:self.high] = np.asarray(big.filter(ImageFilter.UnsharpMask(1.6, 60, 2)), float) / 255
        self.image[self.high:] = (.08, .08, .09)

    def uv(self, x, y):
        return np.stack([(x - self.box[0]) * self.zoom / WIDTH,
                         np.minimum((y - self.box[1]) * self.zoom, self.high - 2) / len(self.image)], -1)

    def swatch(self, at, u, v):
        """u, v from -1 to 1 over one of the squares of the strip."""
        half = STRIP / 2
        return np.stack([((at + .5) * STRIP + u * (half - 5)) / WIDTH, (self.high + half + v * (half - 5)) / len(self.image)], -1)

    def put(self, at, draw):
        g = np.linspace(-1, 1, STRIP) * (STRIP / 2) / (STRIP / 2 - 5)
        u, v = np.meshgrid(g, g)
        self.image[self.high:, at * STRIP:(at + 1) * STRIP] = draw(u, v)

    def edges(self, xs, low, high):
        """The upper and the lower edge of the drawing at these columns, looked for between two heights."""
        found = []
        for x in xs:
            rows = np.flatnonzero(self.solid[low:high, int(x)]) + low
            found.append((rows.min(), rows.max() + 1))
        return np.array(found, float)


def lens(u, v):
    r = np.hypot(u, v)[..., None]
    glass = np.array([.10, .20, .38]) + np.array([.25, .40, .45]) * np.exp(-((u + .35) ** 2 + (v + .4) ** 2) / .12)[..., None]
    return np.where(r > .86, np.array([.16, .13, .09]), glass)


def guard_face(u, v):
    """The flat of the guard: a raised rim, a sunk field with scrolls, the seat of the handle."""
    r, a = np.hypot(u, v), np.arctan2(v, u)
    gold, dark = np.array([.80, .62, .32]), np.array([.36, .24, .10])
    reach = lobes(a)
    tone = .42 + .10 * np.sin(u * 150) * np.sin(v * 150)
    for i in range(12):  # scrolls, every other one turned round
        turn = (i + .5) * np.pi / 6
        x, y = u - .635 * np.cos(turn) * lobes(turn), v - .635 * np.sin(turn) * lobes(turn)
        far = np.hypot(x, y)
        line = np.abs((far / .066 + (-1) ** i * (np.arctan2(y, x) - turn) / (2 * np.pi)) % 1 - .5)
        tone = np.where((far < .15) & (line < .24), .95, tone)
    q = r / reach
    tone = np.where(q > .82, .98, tone)
    tone = np.where(np.abs(q - .82) < .025, .12, tone)
    seat = np.hypot(u / .36, v / .46)
    tone = np.where(seat < 1.15, .9, tone)
    tone = np.where(np.abs(seat - 1.15) < .06, .12, tone)
    tone = tone + .10 * np.clip(-v - u * .3, -1, 1)
    return dark + (gold - dark) * np.clip(tone, 0, 1.15)[..., None]


def lobes(a):
    """The outline of the guard: four lobes, notched between them."""
    off = np.abs((a + np.pi / 4) % (np.pi / 2) - np.pi / 4)
    return 1 - .13 * np.exp(-((off - np.pi / 4) / .16) ** 2)


class Solid:
    def __init__(self, paint):
        self.paint, self.tris, self.uvs = paint, [], []

    def add(self, points, faces, uv):
        """A closed part (faces outward or all inward)."""
        tri = points[faces]
        if np.einsum("ij,ij->i", tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum() < 0: faces = faces[:, ::-1]
        self.tris.append(points[faces])
        self.uvs.append(uv[faces])

    def rings(self, rings, uv=None, closed=False):
        """A skin over rings of as many points each, its ends filled."""
        n, k = rings.shape[:2]
        points = rings.reshape(-1, 3)
        faces = []
        for i in range(n if closed else n - 1):
            a, b = i * k + np.arange(k), i * k + (np.arange(k) + 1) % k
            c, d = a - i * k + (i + 1) % n * k, b - i * k + (i + 1) % n * k
            faces += [np.stack([a, b, d], 1), np.stack([a, d, c], 1)]
        if not closed:
            points = np.concatenate([points, rings[[0, -1]].mean(1)])
            a, b = np.arange(k), (np.arange(k) + 1) % k
            faces += [np.stack([b, a, np.full(k, n * k)], 1), np.stack([a, b, np.full(k, n * k + 1)], 1) + [(n - 1) * k, (n - 1) * k, 0]]
        if uv is None: uv = self.paint.uv(points[:, 0], points[:, 1])
        self.add(points, np.concatenate(faces), uv)

    def body(self, pairs, wide=None, square=2., section=None, smooth=0, closed=False, sides=20):
        """Along pairs of points (ax, ay, bx, by) or stations (x, top, bottom): a cross section from a to b, wide to
        either side (a value or one a pair; round when none), from an ellipse (square 2) to a box (8), or as section
        gives it: (from -1 at a to 1 at b, share of the width)."""
        pairs = np.array(pairs, float)
        if pairs.shape[1] == 3: pairs = pairs[:, [0, 1, 0, 2]]
        wide = np.hypot(*(pairs[:, 2:] - pairs[:, :2]).T) / 2 if wide is None else np.broadcast_to(np.array(wide, float), len(pairs))
        if smooth:
            table = np.column_stack([pairs, wide])
            table = spline(table, smooth, closed)
            pairs, wide = table[:, :4], table[:, 4]
        if section is None:
            a = np.linspace(0, np.pi, sides // 2 + 1)
            t = -np.sign(np.cos(a)) * np.abs(np.cos(a)) ** (2 / square)
            out = np.abs(np.sin(a)) ** (2 / square)
            out[[0, -1]] = 0
        else: t, out = np.array(section, float).T
        inner = np.arange(len(t) - 2, 0, -1)
        t, out = np.concatenate([t, t[inner]]), np.concatenate([out, -out[inner]])
        mid, half = (pairs[:, :2] + pairs[:, 2:]) / 2, (pairs[:, 2:] - pairs[:, :2]) / 2
        flat = mid[:, None] + half[:, None] * t[None, :, None]
        reach = np.maximum(np.hypot(*half.T), 1e-6)
        inner = mid[:, None] + half[:, None] * (t[None] * (1 - np.minimum(INSET / reach, .33))[:, None])[..., None]
        uv = self.paint.uv(*np.concatenate([inner.reshape(-1, 2), mid[[0, -1]]]).T) if not closed else self.paint.uv(*inner.reshape(-1, 2).T)
        self.rings(np.concatenate([flat, (wide[:, None] * out[None])[..., None]], 2), uv, closed)

    def disc(self, x, y, steps, tall=1.):
        """A boss on both sides: circles (radius, z) out of the middle of the weapon."""
        a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
        steps = np.array(steps, float)
        steps = np.concatenate([steps[::-1] * [1, -1], steps])
        ring = np.stack([np.cos(a), np.sin(a) * tall], 1)
        self.rings(np.concatenate([[x, y] + ring[None] * steps[:, :1, None], np.broadcast_to(steps[:, 1:, None], (len(steps), 20, 1))], 2))

    def plug(self, x, y, r, swatch, deep=1.):
        """A round end facing along the weapon, in a paint of the strip."""
        a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
        ring = np.stack([np.zeros(20), np.cos(a), np.sin(a)], 1)
        rings = np.stack([[x - deep / 2, y, 0] + ring * r, [x + deep / 2, y, 0] + ring * r])
        uv = self.paint.swatch(swatch, np.concatenate([np.cos(a), np.cos(a), [0, 0]]), np.concatenate([np.sin(a), np.sin(a), [0, 0]]))
        self.rings(rings, uv)

    def moved(self, change):
        self.tris = [change(t.reshape(-1, 3)).reshape(-1, 3, 3) for t in self.tris]
        return self

    def save(self, name, spec):
        tri = np.concatenate(self.tris)
        uv = np.concatenate(self.uvs)
        px, py = spec["palm"]
        pos = np.stack([tri[..., 1] - py, px - tri[..., 0], tri[..., 2]], -1) * spec["size"]
        cross = np.cross(pos[:, 1] - pos[:, 0], pos[:, 2] - pos[:, 0])
        keep = np.linalg.norm(cross, axis=1) > 1e-10
        pos, uv, cross = pos[keep], uv[keep], cross[keep]
        part = np.concatenate([np.full(len(t), i) for i, t in enumerate(self.tris)])[keep]
        normals = creased(pos, cross, part)
        table = np.concatenate([pos, normals, uv], 2).reshape(-1, 8)
        _, first, index = np.unique(np.round(table, 6), axis=0, return_index=True, return_inverse=True)
        table = table[first]
        path = os.path.join(FOLDER, name + ".glb")
        kit.save(path, [table[:, :3], table[:, 3:6], table[:, 6:]], index.reshape(-1, 3), np.ones((len(table), 3)), self.paint.image)
        print("%s: %d faces, %d KB, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (name, len(pos), os.path.getsize(path) // 1024,
              *np.stack([table[:, :3].min(0), table[:, :3].max(0)], 1).ravel()))


def creased(pos, cross, part):
    """Normals at the corners, smooth but over the sharp edges."""
    unit = cross / np.linalg.norm(cross, axis=1)[:, None]
    key = np.column_stack([np.repeat(part, 3), np.round(pos.reshape(-1, 3) * 1e6)]).astype(np.int64)
    spot = np.unique(key, axis=0, return_inverse=True)[1].ravel()
    order = np.argsort(spot, kind="stable")
    out = np.empty((len(spot), 3))
    for group in np.split(order, np.flatnonzero(np.diff(spot[order])) + 1):
        f = group // 3
        out[group] = ((unit[f] @ unit[f].T > CREASE)[..., None] * cross[f][None]).sum(1)
    return (out / np.maximum(np.linalg.norm(out, axis=1), 1e-12)[:, None]).reshape(-1, 3, 3)


def spline(table, steps, closed=False):
    """Catmull-Rom through the rows."""
    n = len(table)
    rows = []
    for i in range(n if closed else n - 1):
        at = [(i + d) % n if closed else min(max(i + d, 0), n - 1) for d in (-1, 0, 1, 2)]
        a, b, c, d = table[at]
        for t in np.arange(steps) / steps:
            rows.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - 3 * c + d - a) * t ** 3))
    if not closed: rows.append(table[-1])
    return np.array(rows)


def rounded(x0, x1, top, bottom, wide, bevel=1.5):
    """The stations and widths of a band with its corners taken off."""
    return [(x0, top + bevel, bottom - bevel), (x0 + bevel, top, bottom), (x1 - bevel, top, bottom), (x1, top + bevel, bottom - bevel)], \
        [wide - bevel, wide, wide, wide - bevel]


def rifle():
    paint = Paint((40, 90, 1304, 390), [(940, 285), (962, 285), (1199, 361), (830, 270), (830, 149), (600, 221), (810, 167)])
    paint.put(1, lens)
    s = Solid(paint)
    # Barrel, front sight, ramrod.
    s.body([(237, 175, 197), (239, 172.5, 199.5), (815, 172.5, 199.5)], sides=28)
    s.plug(237, 186, 7.5, 0)
    s.body([(246, 167, 176), (249, 158, 176), (262, 157, 176), (270, 167, 176), (284, 170, 176), (293, 173, 177)], 3, 5)
    s.body([(248, 204, 215), (250, 202, 217), (254, 202, 217), (256, 204.5, 214.5), (275, 204.5, 214.5)])
    # The stock under the barrel, the bands with their gems, the lugs of the bayonet.
    s.body([(269, 192, 216), (271, 190, 218.5), (628, 189, 219), (650, 188, 224), (812, 187, 224)], [13, 15, 15, 15, 15], 2.8)
    for x0, x1, low in ((297, 315, 222), (415, 432, 221), (628, 650, 269)):
        band, wide = rounded(x0, x1, 170.5, low, 17.5)
        s.body(band, wide, 3.2, sides=28)
    for x in (307.5, 424.5):
        s.body([(x - 8.5, 218, 235), (x - 5, 218, 241), (x, 218, 243), (x + 5, 218, 241), (x + 8.5, 218, 235)], 6.5, 6)
        s.disc(x, 231, [(3.4, 6.5), (3, 8), (1.4, 9)])
    for x in (306, 639.5): s.disc(x, 203.5, [(5.4, 16), (5, 18.4), (3.4, 20), (1.4, 20.6)], 1.5)
    # The bayonet, its groove, its fitting and the wood behind it.
    s.body([(52, 226, 227), (60, 225.4, 232), (80, 225, 243), (100, 224.6, 250), (120, 224.4, 254.5), (145, 224, 257.4), (200, 223.6, 258.6),
            (590, 223, 259), (600, 223, 262), (607, 224, 264), (613, 225, 259), (628, 226, 257)],
           [.4, 1.6, 2.8, 3.6, 4, 4.2, 4.2, 4.2, 4.2, 4.2, 4.2, 4.2], section=[(-1, 0), (-.96, .7), (-.6, 1), (-.45, .62), (0, .62), (.14, 1), (1, 0)])
    s.body([(583, 222.6, 226), (600, 222.6, 231), (612, 222.6, 243), (622, 222.6, 256), (630, 222.6, 258)], [5, 6, 8, 9, 10], 3)
    s.body([(648, 223, 257.5), (762, 223, 257.5)], 13, 2.8)
    band, wide = rounded(757.5, 768.5, 222.5, 258.5, 14.5, 1.)
    s.body(band, wide, 2.8)
    # The axe: from the side of the hole to the cutting edge.
    s.body([(822, 226, 769, 226), (825, 240, 770, 241), (812, 249, 768, 253), (804, 256, 757, 270), (800.5, 266, 748, 277), (801, 276, 758, 288),
            (806, 284, 773, 298), (815, 288.5, 791, 304.5), (828, 290, 811, 308), (838, 289, 828, 312), (845.5, 287, 842, 317), (852.5, 296, 852, 321.5),
            (859, 312, 860, 325.5), (864, 326.5, 864.6, 327.5)], [7, 7, 7, 6.6, 6.2, 6, 6, 6, 6, 6, 5.6, 4.5, 2.6, .4],
           section=[(-1, 0), (-.97, .8), (-.9, 1), (.36, 1), (.5, .62), (1, 0)], smooth=3)
    s.disc(781.5, 237.5, [(4, 6), (3.6, 9), (1.6, 10)])
    # The scope: tube, lenses, turrets, rings, rail and the ring that holds it to the barrel.
    y = 131
    s.body([(x, y - r, y + r) for x, r in ((679, 19), (681, 21.4), (697, 21.4), (698, 20.6), (719, 20.6), (740, 16), (760, 12.6), (884, 12.4), (889, 15),
            (895, 16), (896, 17.4), (902, 17.4), (904, 15.4), (914, 17), (941, 17), (942, 18), (951, 18), (955, 14.5))], sides=28)
    s.plug(679, y, 17.5, 1)
    s.plug(955, y, 12.5, 1)
    s.body([(805, 121, 142), (809, 117.5, 147), (834, 117.5, 147), (838, 121, 142)], [12, 15, 15, 12], 4)
    s.body([(809, 109, 832.5, 109), (809, 104, 832.5, 104), (811, 101.5, 830.5, 101.5)])
    s.body([(811, 119, 831.5, 119), (811, 108, 831.5, 108)])
    s.disc(823, 132, [(12.4, 14), (12.4, 18), (10.6, 19.6), (8, 18.8)])
    for x0, x1 in ((772, 789), (855.5, 873)):
        band, wide = rounded(x0, x1, 116, 146, 15, 1.)
        s.body(band, wide, 2.4)
        band, wide = rounded(x0, x1, 138, 164.5, 8, 1.)
        s.body(band, wide, 6)
        s.disc(x0 + 8.8, 158.5, [(4, 7), (3.6, 9.6), (1.6, 10.4)])
    band, wide = rounded(759, 884, 155, 164.3, 6.5)
    s.body(band, wide, 6)
    s.body([(763, 162, 174), (803, 162, 174)], 9, 6)
    band, wide = rounded(765, 812, 170.4, 201, 15.6, 1.)
    s.body(band, wide, 2.2)
    # Rear sight, side lever and the boss on the frame.
    s.body([(688, 172, 177), (693, 166, 177), (735, 165.5, 177), (749, 168, 177)], 5.5, 6)
    s.body([(727, 165, 170), (735, 162, 172), (739, 158.5, 172), (747, 160, 171)], 4, 6)
    s.body([(758.5, 202, 205), (761, 199, 208), (780, 199, 208)], [15, 16.8, 16.8], 7)
    s.body([(775, 200, 206), (778, 196.5, 209), (815, 196.5, 209)], [16, 18.4, 18.4], 7)
    s.disc(824, 202, [(14.3, 18), (14.3, 22), (12.6, 23.4), (9, 22.6), (5, 23.2), (3, 24.6)])
    # The frame round its window.
    s.body([(811, 176, 222), (815, 168.5, 224), (822, 166, 230), (826, 165.5, 250), (831, 165, 259), (838, 164.6, 262), (842, 164.4, 262)],
           [17, 19, 20, 20, 20, 20, 20], 5)
    s.body([(841, 164.4, 176), (902, 164, 176), (910, 160.5, 176), (929, 160, 176)], [15, 15, 15, 15], 4)
    s.body([(841, 246, 262), (929, 246, 263)], 20, 5)
    s.body([(921, 161, 262.5), (928, 159, 263), (941, 158, 264), (943, 178, 264), (948, 193, 264), (960, 204, 265), (980, 212.4, 266), (1000, 219.6, 256),
            (1012, 225, 245)], [20, 20, 20, 20, 20, 19.6, 18.4, 17, 13], 5)
    s.body([(925, 156.5, 162), (927, 155, 163), (931, 155, 163), (933, 156.5, 162)], [5, 6, 6, 5], 3)
    s.body([(919, 178, 244), (927, 180, 242), (934, 188, 234)], sides=28)
    drum(s)
    s.body([(939, 225, 231), (943, 220.5, 234), (954, 220.5, 233), (965, 217.5, 236.5), (971, 220, 234), (974, 225, 230)], 21.6, 8)
    for x, y, r, z in ((837, 253, 3, 19), (916, 259, 5, 19), (975.5, 255, 3, 18)): s.disc(x, y, [(r, z), (r * .9, z + 2.4), (r * .4, z + 3)])
    # Hammer, trigger, its guard with the finger lever.
    s.body([(989, 173, 989, 176), (980, 171, 981, 179), (974, 174, 975, 185), (968, 179, 968, 194), (960, 182, 962, 200), (953, 179, 953, 199),
            (947, 174, 946, 190), (942, 175, 942, 182)], [3, 4.5, 4.5, 4.5, 5, 5, 5, 5], 4, smooth=2)
    s.body([(962, 196, 210), (975, 200, 213), (985, 206, 216), (991, 213, 217)], 5, 4)
    s.body([(938, 262, 960, 262), (946.5, 271, 955, 271), (950, 281, 956, 282), (947.5, 290, 951.5, 292), (943, 294, 946, 297)], 3.6, 3, smooth=2)
    s.body([(861, 262, 861, 257), (872, 268, 873, 258), (894, 268, 900, 258), (903, 273, 917, 268), (906.5, 281, 915, 277), (909.5, 291, 917, 289),
            (918, 301, 924.5, 296), (932, 306.5, 935.5, 300.6), (948, 307, 948, 301), (960, 304.5, 958, 298.5), (973, 297.5, 966, 291),
            (976, 287, 969, 281), (981, 279, 968, 272), (992, 274, 962, 264)], 5.5, 3, smooth=2)
    s.body([(957, 305, 960, 298), (966, 307, 972, 299), (970, 313, 976.5, 309), (970.5, 321, 978, 319), (969, 326, 976, 326)], [4.5, 4.5, 4.5, 4.5, 3], 2.6, smooth=2)
    # The butt, and the grip in front of it.
    s.body([(984, 213.6, 984, 266), (1010, 223, 1010, 275), (1040, 235.6, 1040, 286), (1060, 238.6, 1060, 295), (1078, 233.4, 1080, 302), (1093, 222, 1096, 307),
            (1104, 220.6, 1110, 310), (1140, 223, 1140, 323), (1180, 226.6, 1180, 339), (1220, 230.4, 1216, 353.6), (1268, 234, 1258, 369.6),
            (1282, 235.6, 1272, 375.6), (1289, 239, 1279, 377), (1292.6, 248, 1283, 366), (1293, 258, 1284, 350)],
           [17, 16.4, 15, 15, 16, 17.4, 18, 19, 20, 21, 22, 22, 20.6, 17, 13], 2.5, smooth=2, sides=24)
    s.body([(1000, 273, 1046, 248), (1020, 280.6, 1070, 262), (1034, 291, 1086, 283), (1043.6, 305, 1096.6, 302), (1049, 320, 1102, 312),
            (1051, 328, 1100.6, 319), (1058, 332.4, 1092, 325)], [14, 15.4, 15, 15, 16, 16, 12], 2.4, smooth=2)
    ring = np.linspace(0, 2 * np.pi, 16, endpoint=False)
    s.body(np.stack([1198.4 + 7.6 * np.cos(ring), 358.6 + 11.6 * np.sin(ring), 1198.8 + 3.6 * np.cos(ring), 360 + 5 * np.sin(ring)], 1), 2.6, closed=True, sides=8)
    s.save("rifle", RIFLE)


def drum(s):
    """The revolver's cylinder: six flutes, as the drawing has them, from its middle to the front."""
    a = np.linspace(0, 2 * np.pi, 96, endpoint=False)
    off = np.abs((a + np.pi / 6) % (np.pi / 3) - np.pi / 6)
    rings = []
    for x, r, deep in ((846, 11, 0), (847, 30, .7), (850, 34.4, 1), (885, 35, 1), (893, 35, .8), (898, 35, .4), (900, 35, 0), (916, 35, 0), (919, 33.6, 0), (920, 12, 0)):
        cut = 6.4 * deep * np.sqrt(np.clip(1 - (off / (.21 * max(deep, .3))) ** 2, 0, 1))
        r = np.full(96, float(r)) - cut
        rings.append(np.stack([np.full(96, float(x)), 211 + r * np.sin(a), r * np.cos(a)], 1))
    s.rings(np.array(rings))
    s.body([(838, 204, 218), (850, 204, 218)])


def hilt(paint):
    """Handle, guard and collar."""
    s = Solid(paint)
    s.body([(875, 460, 502), (876, 458.5, 503.5), (914, 458, 503)], [6.5, 8, 8], 3.4)
    # The guard is drawn turned to the viewer: here a disc across the blade, tilted as the handle is.
    a = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    edge = np.stack([np.cos(a) * 50, np.sin(a) * 58], 1) * lobes(a)[:, None]
    lean = .035
    rings, uv = [], []
    for x, size in ((-4.6, .0), (-4.6, .8), (-5.6, .84), (-5.6, .95), (-3.6, 1.), (3.6, 1.), (5.6, .95), (5.6, .84), (4.6, .8), (4.6, .0)):
        z, y = (edge * max(size, .02)).T
        rings.append(np.stack([919 + x - y * lean, 479 + y, z], 1))
        uv.append(paint.swatch(0, z / 50, y / 58) if size < .97 else paint.swatch(0, z / 50 * .9, y / 58 * .9))
    rings = np.array(rings)
    s.rings(rings, np.concatenate(uv + [paint.swatch(0, np.zeros(2), np.zeros(2))]))
    for x0, x1 in ((910, 914.6), (923.4, 928)): s.body([(x0, 453, 505), (x1, 453, 505)], 19, 2.3)
    band, wide = rounded(926, 954, 451, 503, 18, 1.)
    s.body(band, wide, 2.4)
    s.body([(952, 453, 501), (1010, 448.4, 497), (1090, 441, 489), (1174, 432.6, 480)], [16, 15.4, 15.4, 16], 2.4)
    s.body([(1166, 433, 1170, 480), (1168, 430.6, 1172, 481.4), (1177, 430, 1181, 480.6), (1200, 427.6, 1202, 477), (1209, 432, 1210, 473), (1215, 443, 1215, 463)],
           [16, 17.6, 17.6, 17, 14, 7], 2.5, sides=24)
    s.body([(1159, 451, 1160, 461), (1162, 448, 1163, 464), (1187, 445.4, 1188, 463), (1191, 449, 1191, 460)], [16, 18.6, 19, 17], 4)
    return s


def katana():
    paint = Paint((116, 408, 1226, 662), [(840, 588), (990, 578), (1001, 586)])
    paint.put(0, guard_face)
    drawn = hilt(paint)
    xs = np.r_[132, 137, 144, 154, 168, 182, 196, 215:875:30, 878]
    seen = paint.edges(np.minimum(xs, 872), 415, 512)
    seen[0] = 427, 430
    tall = seen[:, 1] - seen[:, 0]
    drawn.body(np.column_stack([xs, seen]), 5.4 * np.clip(tall / 38, .1, 1), section=[(-1, 0), (-.95, .62), (-.72, .8), (-.6, .5), (-.3, .5), (-.18, 1), (1, 0)])
    drawn.save("katana", KATANA)

    # The scabbard is drawn apart: laid over the blade, its mouth against the guard.
    line = np.r_[330:800:20]
    middle = paint.edges(line, 560, 662).mean(1)
    blade = np.interp(line - 172, xs, seen.mean(1))
    slope, level = np.polyfit(line - 1088., blade - middle, 1)
    print("scabbard turned by %.2f degrees, off the blade by %.1f pixels at most" % (np.degrees(np.arctan(slope)),
          np.abs(slope * (line - 1088.) + level + middle - blade).max()))
    c, d = np.cos(np.arctan(slope)), np.sin(np.arctan(slope))
    # About the mouth, whose middle comes to the middle of the collar.
    pivot, home = np.array([1088, 607.]), np.array([912, 480.5])

    def laid(p):
        x, y = p[:, 0] - pivot[0], p[:, 1] - pivot[1]
        return np.stack([home[0] + c * x - d * y, home[1] + d * x + c * y, p[:, 2]], 1)
    for name in ("katana_scabbard", "katana_sheathed"):
        case = scabbard(paint).moved(laid)
        if name == "katana_sheathed":
            grip = hilt(paint)
            case.tris += grip.tris
            case.uvs += grip.uvs
        case.save(name, KATANA)


def scabbard(paint):
    s = Solid(paint)
    # Its edges, over the cord where that hides them.
    xs = np.r_[262:330:8, 340:700:30, 740:800:30, 1022:1066:14]
    seen = paint.edges(xs, 560, 662)
    along = np.r_[262:330:8, 340:1066:24, 1070]
    top, low = np.interp(along, xs, seen[:, 0]), np.interp(along, xs, seen[:, 1])
    fit = [np.polyfit(xs[xs > 700], seen[xs > 700, i], 2) for i in (0, 1)]
    under = along > 740
    top[under], low[under] = np.polyval(fit[0], along[under]), np.polyval(fit[1], along[under])
    edge = lambda x: (np.interp(x, along, top), np.interp(x, along, low))
    rows = [(257, edge(262)[0] + 9, edge(262)[1] - 9), (259, edge(262)[0] + 3, edge(262)[1] - 3)] + list(zip(along, top, low))
    s.body(rows, [9, 14] + [17.] * len(along), 2.3, sides=24)
    band, wide = rounded(708, 731, 599.6, 656, 19.6)
    s.body(band, wide, 2.3, sides=24)
    s.body([(1067, 581, 1071, 635), (1069, 579, 1073, 636), (1083, 578.6, 1086, 635), (1087, 583, 1089, 631)], [18, 19.6, 19.6, 17], 2.3, sides=24)
    # The mouth.
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    mouth = np.stack([np.zeros(20), np.sin(a) * 19, np.cos(a) * 7], 1)
    s.rings(np.stack([mouth + [1086, 607, 0], mouth + [1089.4, 607, 0]]), paint.swatch(1, *np.zeros((2, 42))))
    # The cord: strands round the scabbard, the knots on top, a loop to either side.
    for (a0, b0), (a1, b1), count in (((868, 861), (906, 903), 4), ((927, 928), (957, 968), 4)):
        rows, wide = [], []
        for i in range(count):
            for t, out in ((.03, 0), (.2, 1.6), (.8, 1.6), (.97, 0)):
                w = (i + t) / count
                x, y = a0 + (a1 - a0) * w, b0 + (b1 - b0) * w
                rows.append((x, edge(x)[0] - .8 - out, y, edge(y)[1] + .8 + out))
                wide.append(18 + out)
        s.body(rows, wide, 2.3, sides=24)
    rows, wide = [], []
    for i in range(6):
        for t, out in ((.04, 0), (.25, 2.), (.75, 2.), (.96, 0)):
            x = 873 + (i + t) * 13.2
            rise = 3 * (x - 873) / 79
            rows.append((x, 586 - rise - out, 612 - rise + out))
            wide.append(17.4 + out)
    s.body(rows, wide, 2.6)
    s.body([(874, 583, 874, 589), (862, 581.4, 860, 588), (848, 577, 847, 584.6), (832, 573.6, 832, 581), (820, 576.6, 824.6, 583), (816.4, 587, 822.4, 588),
            (822, 596, 826.6, 592), (836, 599, 837, 595), (856, 598, 856, 594), (875, 596, 875, 591)], 5.5, 3.4, smooth=3)
    s.body([(949, 582, 952, 590), (961, 575.6, 964, 583.6), (974, 567.4, 976, 576.4), (987, 562.4, 988, 570.6), (998, 562, 996, 570), (1005.6, 568, 999.4, 573.6),
            (1006, 578, 999.4, 578), (999, 587, 993, 583.6), (984, 591.6, 982, 587.4), (966, 593, 965, 588.8), (950, 594, 950, 589)], 5.5, 3.4, smooth=3)
    # The ends of the cord, over the front, and the eye it is drawn through.
    s.body([(807.6, 598.6, 812.6, 615), (830, 600, 832, 610.6), (850, 598, 851, 606), (874, 592, 874, 599)], [14, 15.6, 16.6, 17], 3)
    s.body([(948, 589.4, 948, 598), (965, 591, 965, 601), (990, 591.6, 990, 602), (1018, 590, 1018, 603.6)], [17, 16.6, 15.6, 14], 3)
    s.disc(916, 626, [(9.6, 15), (9.6, 18), (8, 20), (4, 21.6)], 1.5)
    return s


if __name__ == "__main__":
    rifle()
    katana()
