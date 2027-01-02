"""Wide trousers that were made flat: as wide as they should be from the front, but close to the legs from the side.
Gives them the same width from the side. Called by split_tall_armor.py, for the clothes in LOOSE."""
import numpy as np

# heights: from below the hem up to the seat. front, back: the depth the legs are to reach there, at both ends only blended in
# over `ends`. loose: below this height the legs, the arms and the hanging cloth are separate pieces. clear: how far the cloth hangs before the legs.
LOOSE = {"long-0004": {"heights": (.150, .160, .175, .195, .225, .260, .300, .340, .380, .420, .470),
    "front": (.006, .014, .030, .042, .049, .050, .049, .049, .050, .053, .057),
    "back": (-.058, -.062, -.072, -.082, -.088, -.087, -.083, -.079, -.076, -.075, -.076),
    "ends": ((.145, .165), (.450, .485)), "loose": .50, "clear": .006}}
STEP = .002


def smooth(low, high, v):
    t = ((v - low) / (high - low)).clip(0, 1)
    return t * t * (3 - 2 * t)


def pieces(rows, faces, top):
    """For each row the number of its piece of what lies below a height, the largest piece first; -1 above."""
    _, weld = np.unique((rows[:, :3] * 20000).round().astype(int), axis=0, return_inverse=True)
    weld = weld.ravel()
    corners = weld[faces[rows[faces][:, :, 1].max(1) < top]]
    piece = np.arange(weld.max() + 1)
    while True:
        new = piece.copy()
        for k in range(3): np.minimum.at(new, corners[:, k], piece[corners].min(1))
        new = new[new]
        if (new == piece).all(): break
        piece = new
    ids, count = np.unique(piece[corners[:, 0]], return_counts=True)
    number = np.full(len(piece), -1)
    number[ids[np.argsort(-count)]] = np.arange(len(ids))
    return number[piece[weld]]


def even(values, width):
    far = np.arange(-3 * width, 3 * width + 1)
    weights = np.exp(-.5 * (far / width) ** 2)
    return np.convolve(np.pad(values, 3 * width, "edge"), weights / weights.sum(), "valid")


def loosened(rows, faces, loose):
    """The rows (position, normal, uv) with the legs as deep as they are to be."""
    out = rows.copy()
    piece = pieces(rows, faces, loose["loose"])
    legs = piece == 0
    levels = np.arange(loose["heights"][0] - .02, loose["loose"], STEP)
    x, y, z = rows[:, :3].T
    three = rows[faces[legs[faces].all(1)]][:, :, :3]
    spots = np.vstack([three.reshape(-1, 3), (three + np.roll(three, 1, 1)).reshape(-1, 3) / 2, three.mean(1)])
    reach = []  # of each leg as it is: to the back and to the front, by height
    for side in (1, -1):
        own = spots[spots[:, 0] * side > .01]
        near = [own[np.abs(own[:, 1] - level) < .004, 2] for level in levels]
        reach.append([even(np.array([part.min() for part in near]), 2), even(np.array([part.max() for part in near]), 2)])
    (foot, hem), (seat, top) = loose["ends"]

    def moved(x, y, z):
        left = smooth(-.012, .012, x)
        back, front = [np.interp(y, levels, reach[0][k]) * left + np.interp(y, levels, reach[1][k]) * (1 - left) for k in (0, 1)]
        new_back, new_front = [np.interp(y, levels, even(np.interp(levels, loose["heights"], loose[key]), 4)) for key in ("back", "front")]
        share = smooth(foot, hem, y) * (1 - smooth(seat, top, y))
        return z + (new_back + (z - back) * (new_front - new_back) / (front - back) - z) * share

    out[legs, 2] = moved(x[legs], y[legs], z[legs])
    tiny = 1e-4
    slope = [(moved(x[legs] + a, y[legs] + b, z[legs] + c) - moved(x[legs] - a, y[legs] - b, z[legs] - c)) / (2 * tiny) for a, b, c in np.eye(3) * tiny]
    normal = rows[legs, 3:6]
    deep = normal[:, 2] / slope[2]
    normal = np.stack([normal[:, 0] - deep * slope[0], normal[:, 1] - deep * slope[1], deep], 1)
    out[legs, 3:6] = normal / np.maximum(np.linalg.norm(normal, axis=1), 1e-9)[:, None]
    print("  the legs are up to %.4f deeper" % np.abs(out[legs, 2] - z[legs]).max())

    # What hangs before the legs gives way to them, each height of it as a whole.
    spots = out[faces[legs[faces].all(1)]][:, :, :3]
    spots = np.vstack([spots.reshape(-1, 3), spots.mean(1)])
    for number in range(1, piece.max() + 1):
        cloth = piece == number
        if cloth.sum() < 50 or z[cloth].min() < .03: continue  # an arm
        need = np.zeros(len(levels))
        for at in out[cloth, :3]:
            before = spots[(np.abs(spots[:, 0] - at[0]) < .006) & (np.abs(spots[:, 1] - at[1]) < .006), 2]
            k = int(np.clip(round((at[1] - levels[0]) / STEP), 0, len(levels) - 1))
            if len(before): need[k] = max(need[k], before.max() + loose["clear"] - at[2])
        wide = 10
        need = np.array([need[max(k - wide, 0):k + wide + 1].max() for k in range(len(need))])
        give = even(need, wide // 2)
        out[cloth, 2] += np.interp(y[cloth], levels, give) * (1 - smooth(seat, loose["loose"] - .002, y[cloth]))
        print("  the hanging cloth %d gives way by up to %.4f" % (number, np.abs(out[cloth, 2] - z[cloth]).max()))
    return out
