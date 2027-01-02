"""Take the strap off the white trousers of the clothes of the tall humans, with the pouch and the black cloth that hang on it,
and carry the trousers on over them. Called by split_tall_armor.py, for the clothes in STRAPPED.

The legs are unrolled round their axis. Inside the outlines there the folds and the lines above and below run out into each other,
and the cloth lies as far out as round about. The black cloth is taken away up to where it joins the strap.
"""
import numpy as np
from PIL import Image, ImageDraw

from remove_tall_straps import ROWS, TURNS, filled, places, sampled
from split_tall_armor import on_arm

# axis: of the left leg, by height: how far to the side, and the depth. heights: what is unrolled. over: outlines of what goes, for
# the left and the right leg, in degrees from the front round the outside, and heights. hanging: the tip of the black cloth, and the height it goes up to;
# where that joins the strap: degrees and heights. inside: heights and outlines of the brown between the legs. before: at this depth loose cloth hangs in front of the legs.
STRAPPED = {"long-0004": {"heights": (.250, .425), "axis": ((.24, .40), (.0855, .062), (-.017, -.003)), "before": .049,
    "over": {1: [[(26, .3885), (74, .3885), (80, .391), (96, .397), (110, .412), (126, .412), (134, .3885), (190, .3885), (192, .340), (26, .340)],
                 [(97, .345), (130, .345), (127, .324), (117, .300), (121, .266), (112, .266), (103, .305)],
                 [(126, .345), (133, .312), (157, .312), (170, .292), (222, .279), (208, .325), (194, .370), (190, .380)]],
             -1: [[(20, .3885), (69, .3885), (150, .3885), (150, .363), (114, .358), (112, .334), (20, .334)],
                  [(80, .340), (100, .340), (97, .318), (84, .324)],
                  [(23, .414), (35, .414), (35, .404), (23, .404)], [(2, .270), (16, .2765), (40, .278), (48, .285), (48, .340), (20, .340), (20, .300)],
                  [(83, .406), (97, .406), (97, .380), (83, .380)]]},
    "inside": ((.166, .436), {1: [(238, .436), (284, .436), (284, .250), (277, .210), (274, .192), (283, .184), (283, .176), (266, .169), (256, .169), (234, .176), (234, .184),
            (254, .196), (262, .250), (260, .290), (260, .400), (252, .411), (238, .424)],
        -1: [(262, .436), (302, .436), (300, .426), (289, .408), (289, .258), (277, .250), (277, .206), (285, .186), (285, .176), (268, .169), (256, .169), (238, .176), (238, .182),
            (257, .193), (264, .220), (266, .280), (262, .330), (258, .400)]}),
    "hanging": ((.1515, .258, -.056), .340), "joint": ((94, 132), (.295, .350))}}


def without_hanging(rows, faces, tip, top):
    """The faces without the piece of cloth that ends at this tip, as far as it hangs free."""
    _, weld = np.unique((rows[:, :3] * 20000).round().astype(int), axis=0, return_inverse=True)
    weld = weld.ravel()
    three = rows[faces][:, :, :3]
    near = np.nonzero((three[:, :, 1].max(1) < top) & (three[:, :, 1].min(1) > .18) & (three[:, :, 0].min(1) > .05))[0]
    corners, piece = weld[faces[near]], np.arange(weld.max() + 1)
    while True:
        least, new = piece[corners].min(1), piece.copy()
        for k in range(3): np.minimum.at(new, corners[:, k], least)
        new = new[new]
        if (new == piece).all(): break
        piece = new
    gone = near[piece[corners[:, 0]] == piece[weld[np.linalg.norm(rows[:, :3] - tip, axis=1).argmin()]]]
    size = three[gone].reshape(-1, 3)
    assert 0 < len(gone) < 1000 and size[:, 1].min() > tip[1] - .02, "not the black cloth alone"
    return np.delete(faces, gone, 0), len(gone)


def beside(paint, drawn, rows, faces, width=24):
    """Draws the cloth on over the unused texels beside it, or the strap would show along its seams in the smaller mipmaps."""
    size = len(paint)
    used = Image.new("1", (size, size))
    for corners in rows[faces][:, :, 6:8] % 1. * size: ImageDraw.Draw(used).polygon([tuple(at) for at in corners], fill=1, outline=1)
    free = ~np.asarray(used) & ~drawn
    edge = np.argwhere(drawn)
    for _ in range(width):
        beside_it = np.vstack([edge + by for by in ((0, 1), (0, -1), (1, 0), (-1, 0))]) % size
        colours = np.tile(paint[edge[:, 0], edge[:, 1]], (4, 1))
        on = free[beside_it[:, 0], beside_it[:, 1]]
        texels, which = np.unique(beside_it[on] @ [size, 1], return_inverse=True)
        edge = np.stack([texels // size, texels % size], 1)
        count = np.bincount(which.ravel(), minlength=len(texels))
        for k in range(3): paint[edge[:, 0], edge[:, 1], k] = np.bincount(which.ravel(), colours[on, k], len(texels)) / count
        free[edge[:, 0], edge[:, 1]] = False


def inside_cleaned(rows, faces, paint, clothes, straps, drawn):
    """Draws the cloth on from the front and the back over the brown down the inside of the legs."""
    (low, high), outlines = straps["inside"]
    three = rows[faces]
    near = (three[:, :, 1].max(1) > low) & (three[:, :, 1].min(1) < high) & (np.abs(three[:, :, 0]).min(1) < .09)
    v, u, at = places(rows[:, 6:8], rows, faces[near], len(paint))
    size = int(np.ceil((high - low) / ROWS)) + 1
    for side in (1, -1):
        outline = Image.new("L", (TURNS, size))
        ImageDraw.Draw(outline).polygon([(a / 360 * TURNS, (h - low) / ROWS) for a, h in outlines[side]], fill=1)
        axis = [np.interp(at[:, 1], straps["axis"][0], of) for of in straps["axis"][1:]]
        row, turn = (at[:, 1] - low) / ROWS, np.degrees(np.arctan2(at[:, 0] * side - axis[0], at[:, 2] - axis[1])) % 360 / 360 * TURNS
        there = (at[:, 0] * side > 0) & (row >= 0) & (row <= size - 1) & (at[:, 2] < straps["before"]) & ~on_arm(clothes, *at[:, :3].T)
        where = (row.round().astype(int).clip(0, size - 1), turn.round().astype(int) % TURNS)
        over = there & (np.asarray(outline)[where] > 0)
        cloth = there & ~over & (paint[v, u].min(1) > 165)  # without the lines
        total, count = np.zeros((size, TURNS, 3)), np.zeros((size, TURNS))
        np.add.at(total, (where[0][cloth], where[1][cloth]), paint[v, u][cloth])
        np.add.at(count, (where[0][cloth], where[1][cloth]), 1)
        paint[v[over], u[over]] = sampled(filled(total, count, .05), row[over], turn[over])
        drawn[v[over], u[over]] = True


def patched(rows, faces, paint, clothes, straps):
    """The rows (position, normal, uv), the faces and the paint without them."""
    rows, paint = rows.copy(), paint.copy()
    faces, gone = without_hanging(rows, faces, *straps["hanging"])
    low, high = straps["heights"]
    y = rows[faces][:, :, 1]
    v, u, at = places(rows[:, 6:8], rows, faces[(y.max(1) > low) & (y.min(1) < high)], len(paint))
    size = int(np.ceil((high - low) / ROWS)) + 1
    drawn = np.zeros(paint.shape[:2], bool)
    for side in (1, -1):
        outline = Image.new("L", (TURNS, size))
        for line in straps["over"][side]: ImageDraw.Draw(outline).polygon([(a / 360 * TURNS, (h - low) / ROWS) for a, h in line], fill=1)
        outline = np.asarray(outline) > 0

        def unrolled(at):
            axis = [np.interp(at[:, 1], straps["axis"][0], of) for of in straps["axis"][1:]]
            x, z = at[:, 0] * side - axis[0], at[:, 2] - axis[1]
            row, turn = (at[:, 1] - low) / ROWS, np.degrees(np.arctan2(x, z)) % 360 / 360 * TURNS
            there = (at[:, 0] * side > 0) & (row >= 0) & (row <= size - 1) & ~on_arm(clothes, *at[:, :3].T)
            there &= (at[:, 2] < straps["before"]) | (np.abs(at[:, 0]) < .100) & (at[:, 2] < .060)
            over = there & outline[row.round().astype(int).clip(0, size - 1), turn.round().astype(int) % TURNS]
            return x, z, np.hypot(x, z), row, turn, there, over

        x, z, far, row, turn, there, over = unrolled(at)
        c = paint[v, u]
        cloth = there & ~over & (np.abs(c[:, 0] - c[:, 2]) < 24)
        out_by = at[:, 3:6] * [side, 1, 1]
        values = np.column_stack([c, far, out_by])
        total, count = np.zeros((size, TURNS, 7)), np.zeros((size, TURNS))
        where = (row[cloth].round().astype(int), turn[cloth].round().astype(int) % TURNS)
        np.add.at(total, where, values[cloth])
        np.add.at(count, where, 1)
        picture = filled(total, count, 8.)
        folds = filled(total[:, :, :3], count, 400.)  # nearly straight down, for them to stay folds
        paint[v[over], u[over]] = sampled(folds, row[over], turn[over])
        drawn[v[over], u[over]] = True

        x, z, far, row, turn, there, over = unrolled(rows)
        shape = sampled(picture, row, turn)[:, 3:]
        if side > 0:
            (start, end), (foot, top) = straps["joint"]
            angle = turn / TURNS * 360
            over |= there & (angle > start) & (angle < end) & (rows[:, 1] > foot) & (rows[:, 1] < top) & (far > shape[:, 0] + .002)
        by = shape[over, 0] / far[over] - 1
        rows[over, 0] += x[over] * by * side
        rows[over, 2] += z[over] * by
        rows[over, 3:6] = shape[over, 1:] * [side, 1, 1]
        # The underside of the strap now lies in the cloth, inside out, where its outline would show as black spots.
        corners = rows[faces][:, :, :3]
        outward = (np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]) * rows[faces][:, :, 3:6].mean(1)).sum(1)
        under = over[faces].all(1) & (outward < 0)
        faces = faces[~under]
        print("  the %s leg: %d points moved by up to %.4f, %d faces inside out less" % ("left" if side > 0 else "right", over.sum(), np.abs(by * far[over]).max(), under.sum()))
    inside_cleaned(rows, faces, paint, clothes, straps, drawn)
    beside(paint, drawn, rows, faces)
    print("  the cloth on the strap: %d faces less" % gone)
    return rows, faces, paint
