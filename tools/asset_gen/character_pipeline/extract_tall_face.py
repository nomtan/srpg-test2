"""Lift the eyes, the brows and the mouth off the front views the long hair of the tall humans was made from.

Usage: python extract_tall_face.py

Reads assets/characters/tripo/hair/long-000N/reference_front.jpg and writes eyes_, brows_ and mouth_000N.png to
assets/characters/tripo/base/long_female/face, for TALL_EYES, TALL_BROWS and TALL_MOUTHS in orc_body.gd.
What is darker than the skin is kept as ink over nothing, so that it lies on a skin of any colour; only the inside of the
eyes and of the brows is solid. The outlines are traced on the left half of each drawing, in quarters of its pixels from
"origin", and mirrored about "axis". The hair that hangs over the ends of the brows in the second one is left out.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "characters", "tripo")
SCALE = 4
# The windows, in pixels of the drawing from the axis and from the top of "origin": left, top, width, height.
EYES, BROWS, MOUTH = (-160, 40, 320, 80), (-160, 10, 320, 60), (-70, 215, 140, 65)
SOURCES = {
    "0001": {
        "origin": (694, 470), "axis": 168.0,
        "inside": [(150, 297), (200, 288), (260, 284), (330, 282), (400, 292), (440, 318), (462, 352), (454, 390), (430, 414), (380, 423), (320, 424), (265, 416), (215, 388), (180, 348)],
        "eye": [(108, 262), (128, 212), (230, 206), (350, 212), (440, 244), (500, 300), (512, 360), (500, 412), (440, 432), (330, 438), (210, 420), (128, 384), (128, 330)],
        "tip": [(70, 253), (110, 257), (160, 250), (160, 312), (128, 302), (100, 281)],
        "brow": [(114, 101), (165, 98), (225, 100), (330, 117), (420, 141), (497, 168), (522, 196), (546, 230), (470, 214), (370, 183), (270, 149), (190, 120)],
    },
    "0002": {
        "origin": (694, 510), "axis": 169.5,
        "inside": [(174, 303), (230, 296), (300, 293), (380, 296), (430, 314), (465, 350), (486, 404), (462, 420), (420, 426), (350, 434), (290, 428), (235, 400), (198, 358)],
        "eye": [(150, 264), (236, 254), (262, 226), (300, 214), (370, 218), (440, 246), (512, 300), (520, 352), (512, 404), (450, 432), (340, 446), (240, 446), (168, 412), (172, 372), (150, 330)],
        "tip": [(66, 253), (116, 264), (190, 259), (300, 262), (300, 284), (212, 298), (172, 312), (118, 286)],
        "brow": [(272, 114), (330, 108), (430, 123), (490, 152), (522, 184), (549, 221), (470, 203), (370, 168), (272, 134)],
        # The end of the brow under the hair, drawn anew: its outline, and the fill inside it.
        "tail": ([(110, 106), (190, 107), (276, 113), (284, 138), (230, 125), (170, 113)], [(214, 114), (276, 119), (284, 133), (250, 126)]),
    },
}


def mask(size, shape, soft=0.):
    image = Image.new("L", size)
    ImageDraw.Draw(image).polygon(shape, fill=255)
    return np.asarray(image.filter(ImageFilter.GaussianBlur(soft)) if soft else image) / 255.


def over(below, paint, alpha):
    """Paint laid over what is there, both as colour and alpha."""
    total = alpha + below[..., 3] * (1 - alpha)
    mixed = paint * alpha[..., None] + below[..., :3] * (below[..., 3] * (1 - alpha))[..., None]
    return np.dstack((mixed / np.maximum(total, 1e-6)[..., None], total))


def ink(rgb, skin):
    """A colour as the thinnest coat over the skin that gives it."""
    alpha = np.clip(((skin - rgb) / skin).max(2), 0, 1)
    alpha = np.where(alpha < .03, 0, alpha)
    return np.clip(skin + (rgb - skin) / np.maximum(alpha, .03)[..., None], 0, 1), alpha


def save(path, layer, window, axis):
    left, top, width, height = window
    x = round((axis + left) * SCALE)
    cut = np.pad(layer, ((0, 0), (200, 200), (0, 0)))[top * SCALE:(top + height) * SCALE, x + 200:x + 200 + width * SCALE]
    # Averaged with its alpha, and the colour of the ink spread under the clear pixels round it, for the mipmaps.
    solid = np.dstack((cut[..., :3] * cut[..., 3:], cut[..., 3]))
    solid = solid.reshape(height * 2, 2, width * 2, 2, 4).mean((1, 3))
    alpha = solid[..., 3]
    mean = solid[..., :3].sum((0, 1)) / alpha.sum()
    rgb = np.where(alpha[..., None] > .004, solid[..., :3] / np.maximum(alpha, .004)[..., None], mean)
    Image.fromarray((np.dstack((rgb, alpha)) * 255 + .5).clip(0, 255).astype(np.uint8)).save(path)


def main():
    target = os.path.join(ROOT, "base", "long_female", "face")
    os.makedirs(target, exist_ok=True)
    for name, s in SOURCES.items():
        x, y = s["origin"]
        image = Image.open(os.path.join(ROOT, "hair", "long-" + name, "reference_front.jpg")).convert("RGB").crop((x, y, x + 340, y + 290))
        size = (340 * SCALE, 290 * SCALE)
        rgb = np.asarray(image.resize(size, Image.Resampling.BICUBIC)) / 255.
        flip = lambda shape: [(2 * s["axis"] * SCALE - px, py) for px, py in shape]
        both = lambda key, soft=0.: np.maximum(mask(size, s[key], soft), mask(size, flip(s[key]), soft))
        middle = round(s["axis"] * SCALE)
        skin = np.median(rgb[40:200, middle - 60:middle + 60].reshape(-1, 3), 0)
        coat, alpha = ink(rgb, skin)
        empty = np.zeros(rgb.shape[:2] + (4,))

        # Below the lid, the blush and the edge of the cheek are not of the eye.
        faint = np.where(np.arange(size[1])[:, None] > 300, np.clip((alpha - .12) / .2, 0, 1), 1)
        eyes = over(empty, coat, alpha * faint * both("eye", 9))
        dark = np.clip((.62 - rgb.max(2)) / .30, 0, 1)  # the corner runs out over the hair
        eyes = over(eyes, np.minimum(rgb, .34), dark * both("tip", 1))
        eyes = over(eyes, rgb, both("inside", 2))
        save(os.path.join(target, "eyes_%s.png" % name), eyes, EYES, s["axis"])

        whole = Image.fromarray((both("brow") * 255).astype(np.uint8))
        inner = np.asarray(whole.filter(ImageFilter.MinFilter(9)).filter(ImageFilter.GaussianBlur(1.5))) / 255.
        brows = over(over(empty, coat, alpha * both("brow", 1.5)), rgb, inner)
        if "tail" in s:
            line, fill = s["tail"]
            within = both("brow") > .5
            tone = rgb.max(2)
            for shape, paint in ((line, np.median(rgb[within & (tone < .35)], 0)), (fill, np.median(rgb[within & (tone > .6)], 0))):
                brows = over(brows, np.broadcast_to(paint, rgb.shape), np.maximum(mask(size, shape, 1.5), mask(size, flip(shape), 1.5)))
        save(os.path.join(target, "brows_%s.png" % name), brows, BROWS, s["axis"])

        below = np.median(rgb[(MOUTH[1] + 2) * SCALE:(MOUTH[1] + 8) * SCALE, middle - 200:middle + 200].reshape(-1, 3), 0)
        coat, alpha = ink(rgb, below)
        oval = Image.new("L", size)
        ImageDraw.Draw(oval).ellipse((middle - 240, 875, middle + 240, 1105), fill=255)
        save(os.path.join(target, "mouth_%s.png" % name), over(empty, coat, alpha * np.asarray(oval.filter(ImageFilter.GaussianBlur(8))) / 255.), MOUTH, s["axis"])


if __name__ == "__main__":
    main()
