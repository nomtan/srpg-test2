"""Take the broad dark bands off the bare arms and sides of the tall man.

Usage: python clean_tall_skin.py

Reads assets/characters/tripo/base/long_male/model.glb, which is never changed, and writes skin_atlas.jpg beside it: the same
atlas, with the nearly black bands from the armpits to the fingertips and down the sides of the trunk painted over in the skin
around them. What is around is looked up on the body and not in the atlas, whose seams run along the bands.
scripts/character_edit/orc_body.gd wears it in place of the model's own ("atlas" in SHAPES).
"""
import io
import os

import numpy as np
from PIL import Image, ImageFilter

from mark_tall_skin import SIZE, places
from split_tall_armor import MAN, accessor, read, smooth, view

# The line between arm and trunk, as "gap" of long_male in orc_body.gd.
GAP = np.array([(.355, .128), (.41, .128), (.43, .117), (.50, .121), (.53, .116), (.57, .105), (.60, .100), (.64, .097), (.72, .095), (.80, .085)])
SIDE = (.060, .072)  # the sides of the trunk: from this far out, in full from there
GRAIN = .002  # the colours around are gathered in cells of this size
EDGE = .0030  # and the half shades this near to a band go with it
FINE = .0007  # the paint is worked out for cells of this size
REACH = .020  # no further than this from a band is its new colour looked for
TURN = .020  # a surface that faces the other way counts as this much further off: the other side of a finger


def cells(size, at, *values):
    """The means of places and values over cells of this size, and the cell of each place."""
    x, y, z = (at / size).round().astype(np.int64).T + 4096
    _, to = np.unique((x << 40) + (y << 20) + z, return_inverse=True)
    count = np.bincount(to)[:, None]
    return [np.stack([np.bincount(to, v[:, k]) for k in range(v.shape[1])], 1) / count for v in (at, *values)] + [to]


def close(at, others, reach, size):
    """Which places lie within reach of others, to the cell of this size."""
    low = at.min(0) - reach - 2 * size
    room = np.zeros(((at.max(0) + reach + 2 * size - low) / size).astype(int) + 2, bool)
    start = np.unique(((others - low) / size).round().astype(int), axis=0)
    wide = int(np.ceil(reach / size))
    steps = np.stack(np.meshgrid(*[np.arange(-wide, wide + 1)] * 3), -1).reshape(-1, 3)
    for step in steps[(steps ** 2).sum(1) <= (reach / size) ** 2 + 1e-6]: room[tuple((start + step).T)] = True
    return room[tuple(((at - low) / size).round().astype(int).T)]


def nearest(at, others):
    """The squared distances, in parts that fit in memory."""
    for start in range(0, len(at), 2000):
        part = at[start:start + 2000]
        yield slice(start, start + len(part)), np.maximum((part ** 2).sum(1)[:, None] + (others ** 2).sum(1) - 2 * part @ others.T, 0)


def main():
    doc, blob = read(MAN)
    shape = doc["meshes"][0]["primitives"][0]
    points, normals, uvs = (accessor(doc, blob, shape["attributes"][key]).astype(float) for key in ("POSITION", "NORMAL", "TEXCOORD_0"))
    faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
    whole = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
    paint = np.asarray(whole.resize((SIZE, SIZE), Image.BOX)).astype(float)
    at, facing = places(uvs, points, faces), places(uvs, normals, faces)
    there = ~np.isnan(at[..., 0])
    x, y, z = np.moveaxis(np.nan_to_num(at, nan=-9.), 2, 0)
    x = np.abs(x)
    arm = there & (y > .36) & (y < .80) & (x > np.interp(y, *GAP.T))
    trunk = there & ~arm & (y > .55) & (y < .80) & (x > SIDE[0])
    share = np.where(arm, 1 - smooth(.77, .80, y), smooth(*SIDE, x) * trunk * (1 - smooth(.77, .80, y)))
    r, g, b = np.moveaxis(paint, 2, 0)
    cloth = there & (b > r * .8)  # the shorts
    dark = (arm | trunk) & ~cloth & ((r < 150) | (g < .44 * r))

    where = np.argwhere((arm | trunk) & ~cloth)
    places_, turned, colours = at[tuple(where.T)], facing[tuple(where.T)], paint[tuple(where.T)]
    turned = turned / np.maximum(np.linalg.norm(turned, axis=1), 1e-6)[:, None]
    line = dark[tuple(where.T)]
    near = line | close(places_, places_[line], EDGE, EDGE / 4)
    around = ~near & close(places_, places_[line], REACH, REACH / 4)
    spots, ways, tones, _ = cells(GRAIN, places_[around], turned[around], colours[around])
    known = np.hstack([spots, ways * TURN / 2]).astype(np.float32)
    asked, ways, to = cells(FINE, places_[near], turned[near])
    asked = np.hstack([asked, ways * TURN / 2]).astype(np.float32)
    print("%d cells to paint from %d" % (len(asked), len(known)), flush=True)
    fill = np.zeros((len(asked), 3))
    for part, far in nearest(asked, known):
        far += 1e-6
        weights = 1 / (far * far * np.sqrt(far))
        fill[part] = weights @ tones / weights.sum(1, keepdims=True)
    fill = fill[to]

    clean, mask = paint.copy(), np.zeros((SIZE, SIZE))
    to = tuple(where[near].T)
    clean[to] = fill
    mask[to] = share[to]
    # Out over the margins between the islands too, which show in the mipmaps.
    done = there.copy()
    for _ in range(10):
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            new = np.roll(done, step, axis) & ~done
            clean[new] = np.roll(clean, step, axis)[new]
            mask[new] = np.roll(mask, step, axis)[new]
            done |= new
    image = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.7)).resize(whole.size, Image.BILINEAR)
    over = Image.fromarray(clean.clip(0, 255).round().astype(np.uint8)).resize(whole.size, Image.BICUBIC)
    path = os.path.join(os.path.dirname(MAN), "skin_atlas.jpg")
    Image.composite(over, whole, image).save(path, quality=95, subsampling=0)
    print("%.2f%% of the atlas painted over, from %d cells around; %d KB" % ((mask > 0).mean() * 100, len(spots), os.path.getsize(path) // 1024))


if __name__ == "__main__":
    main()
