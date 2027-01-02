"""Draw the strap of the top round the neck anew, on the clothes of the tall humans in HALTERS. Called by split_tall_armor.py.

The strap is one even ribbon in the model, but its paint lies beside it: doubled, frayed, with skin on the ribbon and black on the
skin. The ribbon is painted from edge to edge here, and what lies beside it is skin again.
"""
import numpy as np

from remove_tall_straps import filled, is_skin, places, spread

# upper, lower: the edges of the ribbon in the model from the top to the knot (x, y, z), for the left and the right side.
# knot: behind this depth there is the bow, and no skin is drawn.
# join: below the first height there is only the paint of the top, above the second only the new one; skin: the same for what is drawn
# beside the strap. patches: skin on the top itself is made cloth, up to its edge above the second height and ever less far below. cloth, rim: the colours.
HALTERS = {"long-0004": {"join": (.7530, .7600), "skin": (.7590, .7650), "patches": (.7420, .7620), "knot": -.0440, "cloth": (47, 42, 44), "rim": (21, 17, 19), "sides": [
    {"upper": [(.0405, .7340, .0650), (.0419, .7387, .0602), (.0434, .7435, .0547), (.0449, .7486, .0482), (.0463, .7568, .0371), (.0466, .7616, .0309), (.0448, .7679, .0264), (.0430, .7733, .0226), (.0407, .7799, .0181), (.0379, .7879, .0124), (.0358, .7936, .0073),
        (.0340, .7986, .0025), (.0323, .8039, -.0033), (.0309, .8081, -.0077), (.0298, .8113, -.0118), (.0289, .8144, -.0155), (.0282, .8174, -.0197), (.0273, .8206, -.0239),
        (.0260, .8247, -.0312), (.0237, .8281, -.0373), (.0202, .8301, -.0411), (.0145, .8309, -.0442)],
     "lower": [(.0745, .7340, .0295), (.0680, .7437, .0295), (.0624, .7513, .0284), (.0559, .7606, .0256), (.0530, .7666, .0222), (.0495, .7761, .0164), (.0467, .7838, .0109), (.0445, .7895, .0066), (.0422, .7945, .0019), (.0399, .8009, -.0053),
        (.0377, .8063, -.0119), (.0365, .8086, -.0150), (.0347, .8119, -.0202), (.0327, .8152, -.0257), (.0299, .8184, -.0329), (.0259, .8218, -.0402), (.0231, .8228, -.0436), (.0166, .8239, -.0474)]},
    {"upper": [(-.0407, .7340, .0650), (-.0423, .7398, .0594), (-.0438, .7442, .0539), (-.0454, .7488, .0476), (-.0466, .7549, .0394), (-.0470, .7612, .0310), (-.0458, .7655, .0280), (-.0445, .7699, .0248), (-.0428, .7744, .0219), (-.0411, .7799, .0180), (-.0393, .7849, .0145),
        (-.0370, .7914, .0092), (-.0354, .7956, .0054), (-.0336, .8006, .0004), (-.0325, .8041, -.0035), (-.0308, .8094, -.0095), (-.0293, .8145, -.0158), (-.0281, .8184, -.0209),
        (-.0271, .8219, -.0264), (-.0259, .8251, -.0317), (-.0236, .8284, -.0377), (-.0198, .8301, -.0415), (-.0157, .8308, -.0439)],
     "lower": [(-.0747, .7340, .0295), (-.0717, .7388, .0295), (-.0651, .7481, .0290), (-.0605, .7548, .0275), (-.0554, .7614, .0253), (-.0495, .7773, .0155), (-.0472, .7830, .0116), (-.0445, .7901, .0059), (-.0421, .7955, .0009), (-.0395, .8026, -.0072),
        (-.0373, .8075, -.0136), (-.0352, .8114, -.0193), (-.0334, .8146, -.0247), (-.0318, .8169, -.0288), (-.0301, .8186, -.0333), (-.0265, .8217, -.0399), (-.0226, .8232, -.0441), (-.0187, .8237, -.0466)]}]}}
POINTS = 240  # along the ribbon
ROUND = 7  # so many of them are evened out
CELL = .0003  # of the skin laid out flat along it
# How far the cloth goes beyond the edge of the ribbon, and how far in under it, at the upper and at the lower edge. The upper side is seen
# from across the chest. The lower one is of uneven height and has few texels, on which no line stays straight: the cloth ends before it.
WALL = (.0007, -.0003)
BESIDE = (.0075, .0035)  # the skin above and below it as far as this is drawn anew in any case, and the black on it
REACH = .0150  # up to here
WALLS = (.0025, .0015)
NARROW = .0040  # so far from the edge of the top its paint is left as it is at the lower end
DEEP = .0075  # what lies further off the ribbon, in or out, is something else


def along(line):
    """A line in as many points as any other, evenly spread and without the corners of the model."""
    line = np.array(line)
    way = np.append(0, np.linalg.norm(np.diff(line, axis=0), axis=1).cumsum())
    way /= way[-1]
    even = np.linspace(0, 1, POINTS)
    line = np.stack([np.interp(even, way, line[:, k]) for k in range(3)], 1)
    steps = np.arange(-3 * ROUND, 3 * ROUND + 1)
    weights = np.exp(-.5 * (steps / ROUND) ** 2)
    ends = [2 * line[0] - line[3 * ROUND:0:-1], line, 2 * line[-1] - line[-2:-3 * ROUND - 2:-1]]  # straight on beyond its ends
    line = np.vstack(ends)
    return np.stack([np.convolve(line[:, k], weights / weights.sum(), "valid") for k in range(3)], 1)


def ribbons(halter, moved=lambda points: points):
    """The middle, half the width and the way across of each side's ribbon. moved: what became of points of the model."""
    for side in halter["sides"]:
        upper, lower = (moved(along(side[key])) for key in ("upper", "lower"))
        # Straight across from each point of the middle line, not from one end of a pair to the other.
        middle = (upper + lower) / 2
        ahead = np.gradient(middle, axis=0)
        ahead /= np.linalg.norm(ahead, axis=1)[:, None]
        across = upper - lower
        across -= (across * ahead).sum(1)[:, None] * ahead
        half = np.linalg.norm(across, axis=1) / 2
        yield middle, half, across / (2 * half[:, None]), ahead


def laid_out(at, ribbon):
    """Where places lie on a ribbon: how far along (in points), how far from its middle line, half its width there, whether they are near, and how far inside it."""
    middle, half, across, ahead = ribbon
    far = lambda points: ((at - points) ** 2).sum(-1)
    some = np.arange(0, POINTS, 8)
    nearest = some[np.argmin([far(middle[k]) for k in some], 0)]
    around = [(nearest + k).clip(0, POINTS - 1) for k in range(-7, 8)]
    nearest = np.choose(np.argmin([far(middle[k]) for k in around], 0), around)
    step = np.linalg.norm(np.diff(middle, axis=0), axis=1).mean()
    beyond = ((at - middle[nearest]) * ahead[nearest]).sum(1) / step
    t = (nearest + beyond.clip(-.5, .5)).clip(0, POINTS - 1.001)
    out = np.cross(ahead, across)
    out *= np.sign((out * (middle - [0, 0, -.03]))[:, [0, 2]].sum(1))[:, None]  # away from the neck
    first, share = t.astype(int), (t % 1)[:, None]
    between = lambda line: line[first] * (1 - share) + line[first + 1] * share
    half = between(half[:, None])[:, 0]
    off = at - between(middle)
    aside, inside = (off * between(across)).sum(1), -(off * between(out)).sum(1)
    near = (inside < DEEP) & (-inside < np.maximum(DEEP, half * 1.2)) & (np.abs(beyond) < 1.5)
    return t, aside, half, near, inside


def beside(at, ribbon):
    """Whether places are anywhere near a ribbon, which is quickly told."""
    low, high = ribbon[0].min(0) - .022, ribbon[0].max(0) + .022
    return ((at[:, :3] > low) & (at[:, :3] < high)).all(1)


def on_halter(at, lines, margin):
    """Whether places are on the strap, or no further beside it than this."""
    found = np.zeros(len(at), bool)
    for ribbon in lines:
        close = np.nonzero(beside(at, ribbon))[0]
        if not len(close): continue
        _, aside, half, near, _ = laid_out(at[close], ribbon)
        found[close] |= near & (np.abs(aside) < half + margin)
    return found


def redrawn(rows, faces, paint, halter):
    """The paint with one strap on each side."""
    before, paint = paint, paint.copy()
    cloth, rim = (np.array(halter[key], float) for key in ("cloth", "rim"))
    y = rows[faces][:, :, 1]
    lowest = min(line[0][1] for side in halter["sides"] for line in side.values())
    all_v, all_u, at = places(rows[:, 6:8], rows, faces[(y.max(1) > lowest - .01) & (y.min(1) < .840)], len(paint))
    for ribbon in ribbons(halter):
        close = beside(at, ribbon)
        v, u, at_it = all_v[close], all_u[close], at[close]
        t, aside, half, near, inside = laid_out(at_it[:, :3], ribbon)
        wall, walls, clean = (np.where(aside > 0, *of) for of in (WALL, WALLS, BESIDE))
        edge = np.maximum(np.abs(aside) - half - wall, inside - walls)  # from its edge outwards
        near &= edge < REACH
        cells = int(np.ceil((half.max() + max(WALL) + REACH) / CELL))
        size = (POINTS, 2 * cells + 1)
        where = t.round().astype(int).clip(0, POINTS - 1), (aside / CELL).round().astype(int).clip(-cells, cells) + cells

        # The skin: what is clean of it beside the strap is carried on up to it.
        dirty = np.zeros(size, bool)
        bad = near & (edge > 0) & (paint[v, u, 0] < 150)
        dirty[where[0][bad], where[1][bad]] = True
        for _ in range(4):  # the half shades round the black
            dirty[1:] |= dirty[:-1].copy(); dirty[:-1] |= dirty[1:].copy()
            dirty[:, 1:] |= dirty[:, :-1].copy(); dirty[:, :-1] |= dirty[:, 1:].copy()
        anew = near & (edge > -.001) & ((edge < clean) | dirty[where])
        known = near & (edge > 0) & ~anew & is_skin(paint[v, u])
        total, count = np.zeros((*size, 3)), np.zeros(size)
        np.add.at(total, (where[0][known], where[1][known]), paint[v[known], u[known]])
        np.add.at(count, (where[0][known], where[1][known]), 1)
        skin = filled(total, count, 1.)
        # Nothing of the top itself: its black goes on below the ribbon.
        pale = ((paint[v, u, 0] - 120) / 40).clip(0, 1)  # a smear on the skin, no cloth: gone further down too
        free = np.maximum(np.interp(at_it[:, 1], halter["skin"], (0, 1)), pale * np.interp(at_it[:, 1], halter["join"], (0, 1)))
        anew &= (free > 0) & (at_it[:, 2] > halter["knot"])
        share = (free[anew] * ((REACH - edge[anew]) / .002).clip(0, 1))[:, None]
        paint[v[anew], u[anew]] += (skin[where][anew] - paint[v[anew], u[anew]]) * share

        # The strap: even cloth, darker to its edges.
        light = ((paint[v, u, 0] - 90) / 30).clip(0, 1)
        free = np.maximum(np.interp(at_it[:, 1], halter["join"], (0, 1)), light * ((.0002 - edge - np.interp(at_it[:, 1], halter["patches"], (NARROW, 0))) / .0004).clip(0, 1))
        on = near & (edge < .0003) & (free > 0)
        inwards = ((half[on] + wall[on] - np.abs(aside[on])) / .0016).clip(0, 1)
        shade = rim + (cloth - rim) * (inwards * inwards * (3 - 2 * inwards))[:, None]
        share = (free[on] * ((.0002 - edge[on]) / .0004).clip(0, 1))[:, None]
        paint[v[on], u[on]] += (shade - paint[v[on], u[on]]) * share
        print("  a strap: %d texels of cloth, %d of skin beside it" % (on.sum(), anew.sum()))
    spread(paint, before, rows[:, 6:8], faces)
    return paint
