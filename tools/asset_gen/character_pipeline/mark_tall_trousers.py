"""Mark the trousers of the armours of 長身, for the bare thighs of 長身-female.

Usage: python mark_tall_trousers.py [folder ...]      (default: all of ARMORS)

Reads assets/characters/tripo/armor/<folder>/armor.glb, which is not changed, and writes trousers.png beside it: on the
same atlas, white where the cloth of the trousers is between the knees and the crotch, black on the plates, the straps at the
knees and the hanging cloth. scripts/character_edit/orc_body.gdshader paints the skin, the shorts and the stockings there.
"""
import io
import os
import sys

import numpy as np
from PIL import Image

from split_tall_armor import ARMORS, FOLDER, accessor, read, view

SIZE = 2048
LOW, HIGH = .225, .47    # metres of the source, a little more than the shader paints
LEG = (.060, .002, .068, .078)  # the middle (x, z) and the half axes of a thigh at the crotch: outside is the back of a plate
KNEE = (.072, -.006)    # the middle at the knee
CELL, ROUND = .001, 3   # each point goes by what is painted this many cells round it, on all islands of the atlas
STRAP = (.335, .425)    # the straps round the thighs go with the trousers, those at the knees stay
BROWN = {"long_0001": .30, "long_0002": .40}  # how bright the brown cloth gets; the steel is brighter


def blurred(grid):
    for axis in range(3):
        for _ in range(2):
            total = np.cumsum(grid, axis, dtype=np.float64)
            grid = np.roll(total, -ROUND, axis) - np.roll(total, ROUND + 1, axis)
            ends = [slice(None)] * 3
            for end in (slice(0, ROUND + 1), slice(-ROUND, None)):
                ends[axis] = end
                grid[tuple(ends)] = 0
    return grid


def places(points, uvs, faces):
    """The place on the body of each texel of the atlas, NaN where there is none."""
    at = np.full((SIZE, SIZE, 3), np.nan)
    for face in faces:
        y = points[face, 1]
        if y.max() < LOW or y.min() > HIGH: continue
        a, b, c = uvs[face] * SIZE - .5
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        low = np.floor(np.minimum(np.minimum(a, b), c)).astype(int)
        high = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 1
        u, v = np.meshgrid(np.arange(low[0], high[0]), np.arange(low[1], high[1]))
        second = ((u - a[0]) * (c[1] - a[1]) - (v - a[1]) * (c[0] - a[0])) / area
        third = ((b[0] - a[0]) * (v - a[1]) - (b[1] - a[1]) * (u - a[0])) / area
        inside = (second >= -.01) & (third >= -.01) & (second + third <= 1.01)
        weights = np.stack([1 - second - third, second, third], -1)[inside]
        at[v[inside] % SIZE, u[inside] % SIZE] = weights @ points[face]
    return at


def mark(points, uvs, faces, paint, brown):
    at = places(points, uvs, faces)
    there = ~np.isnan(at[..., 0])
    p, (r, g, b) = at[there], (paint[there] / 255.).T
    bright = .3 * r + .55 * g + .15 * b
    leather = (r - g > .085) & (r > 1.45 * g)
    strap = leather & (p[:, 1] > STRAP[0]) & (p[:, 1] < STRAP[1])
    black = (bright < .28) & ~leather  # the lines and the folds
    cloth = ~leather & (bright > .12) & ((b - r > .10) & (b > 1.5 * r) | (r - b > .03) & (r > 1.12 * b) & (bright < brown))
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    down = np.clip((.42 - y) / .135, 0, 1)
    leg = np.hypot((x - LEG[0] - (KNEE[0] - LEG[0]) * down) / LEG[2], (z - LEG[1] - (KNEE[1] - LEG[1]) * down) / LEG[3]) < 1
    # A black line is shared between what lies on either side of it; within the cloth it is a fold.
    cloth |= strap & leg
    sure = np.where(black & ~cloth & leg, .05, 1.)
    cells = np.round((p - points.min(0)) / CELL).astype(int) + 4 * ROUND
    size = cells.max(0) + 4 * ROUND + 1
    flat = np.ravel_multi_index(cells.T, size)
    every = np.bincount(flat, sure, size.prod()).reshape(size).astype(np.float32)
    marked = np.bincount(flat, sure * ((cloth | black) & leg), size.prod()).reshape(size).astype(np.float32)
    share = blurred(marked).ravel()[flat] / np.maximum(blurred(every).ravel()[flat], 1e-3)
    mask = np.zeros((SIZE, SIZE))
    mask[there] = np.clip(share, 0, 1) * 255 * leg * (y > LOW) * (y < HIGH)
    # The edges of the islands run on into the gaps of the atlas.
    known = there.copy()
    for _ in range(8):
        total, count = np.zeros_like(mask), np.zeros_like(mask)
        for step in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            beside = np.roll(known, step, (0, 1))
            total += np.roll(mask, step, (0, 1)) * beside
            count += beside
        fill = ~known & (count > 0)
        mask[fill] = total[fill] / count[fill]
        known |= fill
    return Image.fromarray(mask.astype(np.uint8))


def main(names):
    for name in names:
        doc, blob = read(os.path.join(FOLDER, name, "armor.glb"))
        shape = doc["meshes"][0]["primitives"][0]
        points, uvs = (accessor(doc, blob, shape["attributes"][key]).astype(float) for key in ("POSITION", "TEXCOORD_0"))
        faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
        paint = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
        mask = mark(points, uvs, faces, np.asarray(paint.resize((SIZE, SIZE), Image.BOX)), BROWN[name])
        mask.save(os.path.join(FOLDER, name, "trousers.png"), optimize=True)
        print("%s: %.2f%% of the atlas" % (name, np.asarray(mask).mean() / 2.55))


if __name__ == "__main__":
    main(sys.argv[1:] or ARMORS)
