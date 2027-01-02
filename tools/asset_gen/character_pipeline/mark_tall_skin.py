"""Mark the bare skin on the clothes of the tall humans, for the colour of the body that wears them.

Usage: python mark_tall_skin.py [folder ...]      (default: all of BARE and NECKS)

Reads assets/characters/tripo/armor/<folder>/armor.glb, which is not changed, and writes skin.png beside it: on the same
atlas, white where skin is painted, with the lines and the shadows on it, black on all that is worn.
scripts/character_edit/orc_body.gdshader dyes the skin there as that of the head.
"""
import io
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

from split_tall_armor import FOLDER, NECKS, accessor, on_arm, read, view

SIZE = 2048
BARE = {"long_0003": .33}  # below this height nothing is bare: the boots have lights as warm as skin
# The linen on the back, whose shadows are as warm as skin, is told from it by where it lies. Behind this depth, as x and y
# along the middle of its black outlines: the cloth, and the bare back in its neckline.
LINEN = {"long_0003": (-.015,
    [(.0714, .815), (.0714, .798), (.0687, .748), (.0725, .720), (.0755, .700), (.0755, .655), (-.070, .655), (-.069, .721), (-.067, .758), (-.0663, .802), (-.0663, .815)],
    [(.0590, .840), (.0590, .804), (.0496, .7785), (.0340, .751), (.0164, .7345), (.002, .7225), (-.0106, .7185), (-.021, .7215), (-.0412, .738),
     (-.0542, .7595), (-.062, .788), (-.061, .802), (-.061, .840)])}


def places(uvs, points, faces):
    """The place on the body of each texel of the atlas and one round it, NaN where there is none."""
    at = np.full((SIZE, SIZE, 3), np.nan)
    for face in faces:
        a, b, c = uvs[face] * SIZE - .5
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        start = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1
        end = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2
        u, v = np.meshgrid(np.arange(start[0], end[0]), np.arange(start[1], end[1]))
        second = ((u - a[0]) * (c[1] - a[1]) - (v - a[1]) * (c[0] - a[0])) / area
        third = ((b[0] - a[0]) * (v - a[1]) - (b[1] - a[1]) * (u - a[0])) / area
        margin = 1.5 * max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / abs(area)
        inside = (second >= -margin) & (third >= -margin) & (second + third <= 1 + margin)
        weights = np.stack([1 - second - third, second, third], -1)[inside].clip(0, 1)
        at[v[inside] % SIZE, u[inside] % SIZE] = weights / weights.sum(1, keepdims=True) @ points[face]
    return at


def within(at, outline):
    """Whether the places lie in an outline, seen from behind."""
    fine = 10000
    image = Image.new("L", (fine // 4, fine))
    ImageDraw.Draw(image).polygon([((x + .125) * fine, y * fine) for x, y in outline], fill=255)
    x, y = (np.nan_to_num(at[..., k]) for k in (0, 1))
    return np.asarray(image)[(y * fine).astype(int).clip(0, fine - 1), ((x + .125) * fine).astype(int).clip(0, fine // 4 - 1)] > 0


def mark(paint, at, low, linen):
    r, g, b = np.moveaxis(paint / 255., 2, 0)
    there = np.nan_to_num(at[..., 1]) > low
    depth, cloth, back = linen
    behind = np.nan_to_num(at[..., 2], nan=9.) < depth
    back = behind & within(at, back)
    cloth = behind & within(at, cloth) & ~back & ~((r > .75) & (r - g > .15))  # an arm may hang before it
    # Brighter than the leather, and redder than metal. The deepest shadows of the skin are pinker than either.
    skin = (r > .70) & (r - g > .105) | (r > .90) & (r - g > .085) | (r > .60) & (r - g > .17) & (b > .62 * g + .05) & (g > .36)
    skin |= back & (r > .62) & (r - g > .07)
    image = Image.fromarray((skin & there & ~cloth).astype(np.uint8) * 255).filter(ImageFilter.MedianFilter(3))  # no specks
    # Over the half shades along the lines, which would stay pale on dark skin.
    near = np.asarray(image) > 0
    wide = np.asarray(image.filter(ImageFilter.MaxFilter(9))) > 0
    image = Image.fromarray((near | wide & (r - g > .06) & ~cloth).astype(np.uint8) * 255)
    return image.filter(ImageFilter.GaussianBlur(.8))


def finished(skin, warm):
    """No specks, and out over the half shades along the lines, which would stay pale on dark skin."""
    image = Image.fromarray(skin.astype(np.uint8) * 255).filter(ImageFilter.MedianFilter(3))
    near = np.asarray(image) > 0
    wide = np.asarray(image.filter(ImageFilter.MaxFilter(9))) > 0
    return Image.fromarray((near | wide & warm).astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(.8))


def mark_bare(paint, at, clothes):
    """The skin of clothes of NECKS, which are black, white and gold: told from those by its colour, and by where it lies."""
    r, g, b = np.moveaxis(paint / 255., 2, 0)
    x, y, z = np.moveaxis(np.nan_to_num(at, nan=-9.), 2, 0)
    arm = on_arm(clothes, x, y, z)
    warm = (r - b > .07) & (r - g > .04) & (r > .42)
    # The bands round the wrists lie square to the forearm: between these heights, less their fall outwards and forward.
    along = y + clothes["bands"][2] * (np.abs(x) - .155) + clothes["bands"][3] * z
    band = arm & (along > clothes["bands"][0]) & (along < clothes["bands"][1])
    gold = (r - b) / np.maximum(r, .01) > .48
    body = (arm | (y > clothes["waist"][0])) & warm & ~band & ~(arm & gold & (y < .54))
    feet = (y < clothes["bands"][4]) & (r > .70) & (r - b > .10)  # the boots are brown
    there = body | (y < clothes["bands"][4]) & (r > .5)
    half = (y > clothes["waist"][0]) & (r - b > .035) & (r > .28)  # the edges of the cloth
    return finished(body | feet, warm & there | half)


def main(names):
    for name in names:
        doc, blob = read(os.path.join(FOLDER, name, "armor.glb"))
        shape = doc["meshes"][0]["primitives"][0]
        points, uvs = (accessor(doc, blob, shape["attributes"][key]).astype(float) for key in ("POSITION", "TEXCOORD_0"))
        faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
        paint = Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")
        paint = np.asarray(paint.resize((SIZE, SIZE), Image.BOX)).astype(float)
        at = places(uvs, points, faces)
        mask = mark_bare(paint, at, NECKS[name]) if name in NECKS else mark(paint, at, BARE[name], LINEN[name])
        mask.save(os.path.join(FOLDER, name, "skin.png"), optimize=True)
        sure = np.asarray(mask) > 250
        print("%s: %.2f%% of the atlas, the skin mostly %s" % (name, sure.mean() * 100, np.median(paint[sure], 0) / 255))


if __name__ == "__main__":
    main(sys.argv[1:] or list(BARE) + list(NECKS))
