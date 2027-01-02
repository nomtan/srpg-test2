"""Lift the eyes, the brows and the mouth off the front views the long hair of the tall humans was made from.

Usage: python extract_tall_face.py [number ...]      (default: all of SOURCES)

Reads assets/characters/tripo/hair/long-000N/reference_front.jpg and writes eyes_, brows_ and mouth_000N.png to
assets/characters/tripo/base/long_female/face, for TALL_EYES, TALL_BROWS and TALL_MOUTHS in orc_body.gd.
What is darker than the skin is kept as ink over nothing, so that it lies on a skin of any colour; only the inside of the
eyes and of the brows is solid. The outlines are traced on the left half of each drawing, in quarters of its pixels from
"origin", and mirrored about "axis". The hair that hangs over the ends of the brows in the second one is left out.
The third has no such drawing: "model" is its model.glb, drawn from the front as it is painted, without light, at "scale"
pixels to the metre with the height "eyes" at 90. Only its eyes are taken.
The fourth is the drawing of the armour long_0003, "zoom" times as large here as in its file. Only its eyes are taken.

eyes_000N_parts.png has the same eyes taken apart, for the sliders and the colour of the iris, in four rows as large as eyes_000N.png:
the lids with an opening between them; the white without the iris, its alpha the opening; the whole iris, also what the lid hides of
it; and how far along a lash a place is, from the lid (black) to the tip. "iris" is its middle and radius in pixels of the drawing,
x from the axis, "lid" the under side of the upper lid, "soft" how far its shadow falls in pixels of the picture,
and "crease" the line under the crease of the lid, whose ink is no lash: both in eighths of them, from the window.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "assets", "characters", "tripo")
SCALE = 4
# The windows, in pixels of the drawing from the axis and from the top of "origin": left, top, width, height.
EYES, BROWS, MOUTH = (-160, 40, 320, 80), (-160, 10, 320, 60), (-70, 215, 140, 65)
SOURCES = {
    "0001": {
        "iris": (86.5, 82.75, 20.75),
        "lid": [(245, 272), (340, 264), (430, 262), (520, 262), (600, 272), (680, 295), (760, 340), (850, 440)],
        "crease": [(290, 150), (400, 150), (700, 220), (940, 345)],
        "origin": (694, 470), "axis": 168.0,
        "inside": [(150, 297), (200, 288), (260, 284), (330, 282), (400, 292), (440, 318), (462, 352), (454, 390), (430, 414), (380, 423), (320, 424), (265, 416), (215, 388), (180, 348)],
        "eye": [(108, 262), (128, 212), (230, 206), (350, 212), (440, 244), (500, 300), (512, 360), (500, 412), (440, 432), (330, 438), (210, 420), (128, 384), (128, 330)],
        "tip": [(70, 253), (110, 257), (160, 250), (160, 312), (128, 302), (100, 281)],
        "brow": [(114, 101), (165, 98), (225, 100), (330, 117), (420, 141), (497, 168), (522, 196), (546, 230), (470, 214), (370, 183), (270, 149), (190, 120)],
    },
    "0002": {
        "iris": (84.55, 84.5, 21.25),
        "lid": [(272, 290), (380, 275), (470, 270), (580, 272), (680, 292), (775, 342), (890, 430)],
        "crease": [(380, 152), (700, 212), (940, 330)],
        "origin": (694, 510), "axis": 169.5,
        "inside": [(174, 303), (230, 296), (300, 293), (380, 296), (430, 314), (465, 350), (486, 404), (462, 420), (420, 426), (350, 434), (290, 428), (235, 400), (198, 358)],
        "eye": [(150, 264), (236, 254), (262, 226), (300, 214), (370, 218), (440, 246), (512, 300), (520, 352), (512, 404), (450, 432), (340, 446), (240, 446), (168, 412), (172, 372), (150, 330)],
        "tip": [(66, 253), (116, 264), (190, 259), (300, 262), (300, 284), (212, 298), (172, 312), (118, 286)],
        "brow": [(272, 114), (330, 108), (430, 123), (490, 152), (522, 184), (549, 221), (470, 203), (370, 168), (272, 134)],
        # The end of the brow under the hair, drawn anew: its outline, and the fill inside it.
        "tail": ([(110, 106), (190, 107), (276, 113), (284, 138), (230, 125), (170, 113)], [(214, 114), (276, 119), (284, 133), (250, 126)]),
    },
    "0003": {
        "iris": (92.6, 82.9, 21.75),
        "soft": 12, "lid": [(120, 298), (300, 300), (380, 302), (480, 309), (580, 320), (660, 340), (740, 377), (790, 412)],
        "crease": [(0, 215), (600, 215), (760, 250), (960, 400)],
        "model": True, "scale": 2500, "eyes": .820, "axis": 170.0,
        "inside": [(106, 318), (160, 308), (240, 304), (330, 310), (390, 328), (430, 354), (436, 376), (428, 400), (405, 414), (360, 420), (300, 424), (240, 420), (195, 410), (160, 388), (130, 356)],
        "eye": [(40, 262), (110, 232), (200, 226), (300, 232), (380, 242), (440, 262), (500, 290), (510, 350), (505, 410), (430, 440), (300, 450), (190, 436), (110, 380), (70, 330), (40, 300)],
    },
    "0004": {
        "iris": (84.05, 89.05, 26.3),
        "lid": [(265, 430), (300, 365), (360, 318), (430, 294), (500, 277), (560, 271), (650, 280), (740, 312), (800, 355), (880, 440)],
        "crease": [(560, 120), (650, 150), (860, 225)],
        "folder": "long-0010", "drawing": "reference_front.png", "zoom": 1.1, "origin": (187.45, 285.), "axis": 170.0,
        "window": (-160, 30, 320, 100), "ink": (.13, .055, .06),  # all its lines are of one colour
        "inside": [(175, 337), (187, 308), (224, 282), (261, 264), (349, 257), (407, 263), (444, 293), (470, 337), (476, 385), (459, 422), (415, 453), (349, 468), (283, 458), (231, 431), (196, 386)],
        "eye": [(107, 290), (125, 235), (143, 211), (187, 202), (220, 187), (261, 161), (378, 160), (466, 191), (514, 260), (521, 293), (517, 359), (492, 389), (488, 447), (422, 484), (290, 500), (231, 491), (187, 455), (154, 389), (114, 323)],
        "tip": [(96, 273), (140, 224), (193, 197), (275, 197), (378, 197), (455, 233), (516, 308), (514, 365), (473, 326), (415, 268), (349, 260), (261, 268), (209, 297), (180, 363), (151, 348)],
    },
}


def front(path, size, scale, axis, top):
    """The front of a model of one mesh, as its picture paints it. scale: pixels to the metre, axis: x = 0, top: the height of the first row."""
    with open(path, "rb") as file:
        data = file.read()
    length = struct.unpack("<I", data[12:16])[0]
    gltf, binary = json.loads(data[20:20 + length]), data[28 + length:]

    def read(index):
        accessor = gltf["accessors"][index]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[accessor["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[accessor["type"]]
        start = gltf["bufferViews"][accessor["bufferView"]].get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return np.frombuffer(binary, kind, accessor["count"] * wide, start).reshape(-1, wide)

    mesh = gltf["meshes"][0]["primitives"][0]
    points, uvs = read(mesh["attributes"]["POSITION"]), read(mesh["attributes"]["TEXCOORD_0"])
    view = gltf["bufferViews"][gltf["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    paint = np.asarray(Image.open(io.BytesIO(binary[start:start + view["byteLength"]])).convert("RGB")) / 255.
    width, height = size
    rgb, depth = np.zeros((height, width, 3)), np.full((height, width), -np.inf)
    for corner in read(mesh["indices"]).reshape(-1, 3):
        at = points[corner]
        x, y = at[:, 0] * scale + axis - .5, (top - at[:, 1]) * scale - .5
        left, right = max(0, int(np.ceil(x.min()))), min(width - 1, int(x.max()))
        upper, lower = max(0, int(np.ceil(y.min()))), min(height - 1, int(y.max()))
        area = (x[1] - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (y[1] - y[0])
        if left > right or upper > lower or abs(area) < 1e-9:
            continue
        px, py = np.meshgrid(np.arange(left, right + 1), np.arange(upper, lower + 1))
        b = ((px - x[0]) * (y[2] - y[0]) - (x[2] - x[0]) * (py - y[0])) / area
        c = ((x[1] - x[0]) * (py - y[0]) - (px - x[0]) * (y[1] - y[0])) / area
        part = np.stack((1 - b - c, b, c), -1)
        z = part @ at[:, 2]
        window = np.s_[upper:lower + 1, left:right + 1]
        seen = (part.min(-1) >= -1e-6) & (z > depth[window])
        if not seen.any():
            continue
        # Between the four nearest pixels of the picture.
        uv = part[seen] @ uvs[corner] * (paint.shape[1], paint.shape[0]) - .5
        low = np.floor(uv).astype(int)
        u, v = (uv - low).T[..., None]
        pick = lambda i, k: paint[np.clip(low[:, 1] + k, 0, paint.shape[0] - 1), np.clip(low[:, 0] + i, 0, paint.shape[1] - 1)]
        rgb[window][seen] = (pick(0, 0) * (1 - u) + pick(1, 0) * u) * (1 - v) + (pick(0, 1) * (1 - u) + pick(1, 1) * u) * v
        depth[window][seen] = z[seen]
    return rgb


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


def grown(held, by):
    """A mask made larger by pixels all round, or smaller by less than none."""
    if by < 0:
        return ~grown(~held, -by)
    reach = int(np.ceil(by))
    wide = np.pad(held, reach)
    result = np.zeros_like(held)
    height, width = held.shape
    for j in range(-reach, reach + 1):
        for i in range(-reach, reach + 1):
            if np.hypot(i, j) <= by:
                result |= wide[reach + j:reach + j + height, reach + i:reach + i + width]
    return result


def along(mask, start):
    """How many pixels away from "start" each place of a mask is, by steps within the mask; 0 outside of it."""
    height, width = mask.shape
    far = np.where(start, 0., 1e3)
    for _ in range(60):
        near = np.pad(far, 1, constant_values=1e3)
        steps = [near[1 + j:height + 1 + j, 1 + i:width + 1 + i] + np.hypot(i, j) for j in (-1, 0, 1) for i in (-1, 0, 1)]
        far = np.where(mask, np.min(steps, 0), far)
    return np.where(mask & (far < 1e3), far, 0)


def spread(paint, known):
    """What is unknown between two known pixels of a row goes over from one to the other; empty rows take the nearest one's."""
    result = paint.copy()
    rows = np.flatnonzero(known.any(1))
    columns = np.arange(paint.shape[1])
    for y in rows:
        for k in range(3):
            result[y, :, k] = np.interp(columns, np.flatnonzero(known[y]), paint[y, known[y], k])
    for y in np.setdiff1d(np.arange(len(paint)), rows):
        result[y] = result[rows[np.abs(rows - y).argmin()]]
    return result


def parts(path, s, window):
    """Takes the eyes saved at "path" apart. See the top of this file."""
    picture = np.asarray(Image.open(path)) / 255.
    height, width = picture.shape[:2]
    rows = np.zeros((4, height, width, 4))
    half = width // 2
    for side in (0, 1):
        # The eye on the left of the drawing, or the other one mirrored.
        eye = (picture if side == 0 else picture[:, ::-1])[:, :half]
        rgb, alpha = eye[..., :3], eye[..., 3]
        y, x = np.mgrid[:height, :half] + .5
        outline = [((px / SCALE - s["axis"] - window[0]) * 2 * SCALE, (py / SCALE - window[1]) * 2 * SCALE) for px, py in s["inside"]]
        opening = Image.new("L", (half * SCALE, height * SCALE))
        ImageDraw.Draw(opening).polygon(outline, fill=255)
        opening = np.asarray(opening.resize((half, height), Image.Resampling.BOX).filter(ImageFilter.GaussianBlur(.6))) / 255.
        tone = rgb @ (.3, .55, .15)
        middle = np.array([(-s["iris"][0] - window[0]) * 2, (s["iris"][1] - window[1]) * 2])
        radius = s["iris"][2] * 2
        # Its edge in the drawing, looked for along the free lower half.
        angles = np.radians(np.arange(20, 161, 4))
        best = None
        for dx in np.arange(-4, 4.1, .5):
            for dy in np.arange(-3, 3.1, .5):
                for dr in np.arange(-3, 3.1, .5):
                    ring = lambda r: tone[np.clip((middle[1] + dy + np.sin(angles) * r).astype(int), 0, height - 1), np.clip((middle[0] + dx + np.cos(angles) * r).astype(int), 0, half - 1)]
                    step = -.01 * (abs(dx) + abs(dy) + abs(dr)) + np.median(ring(radius + dr + 2) - ring(radius + dr - 2)) + ring(radius + dr + 2).mean() - ring(radius + dr - 2).mean()
                    if best is None or step > best[0]:
                        best = (step, dx, dy, dr)
        middle, radius = middle + best[1:3], radius + best[3]
        print("  iris %s: middle %.2f, %.2f, radius %.2f" % ("left" if side == 0 else "right", -(middle[0] / 2 + window[0]), middle[1] / 2 + window[1], radius / 2))
        away = np.hypot(x - middle[0], y - middle[1]) / radius
        # The ink of the upper lid that reaches into the outline belongs to the lid.
        edge = np.interp(x[0], *(np.array(s["lid"]) / 4.).T, left=height, right=height)
        opening = np.asarray(Image.fromarray((opening * np.clip(y - edge + .5, 0, 1) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.5))) / 255.
        white = (opening > .97) & (away > 1.10) & (tone > .55)
        sclera = spread(rgb, white)
        smooth = np.asarray(Image.fromarray((sclera * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4))) / 255.
        known = np.asarray(Image.fromarray(white.astype(np.uint8) * 255).filter(ImageFilter.GaussianBlur(1))) / 255.
        sclera = np.where(white[..., None], sclera * known[..., None] + smooth * (1 - known[..., None]), smooth)
        sclera = np.where(((opening > .5) & (away > 1.10) & (tone > .55))[..., None], rgb, sclera)
        # Where the lid hides the iris: its rim from below, and the first row in sight upwards.
        iris = rgb.copy()
        first = np.where(edge < height - 8, edge + s.get("soft", 3), 0).astype(int)
        seen = y > first
        for column in np.flatnonzero(first):
            iris[:first[column], column] = rgb[first[column], column]
        below = np.clip((2 * middle[1] - y).astype(int), 0, height - 1)
        rim = np.clip((away - .87) / .05, 0, 1) * (~seen) * (y < middle[1])
        iris = iris * (1 - rim[..., None]) + rgb[below, x.astype(int)] * rim[..., None]
        disc = np.clip((1 - away) * radius + .5, 0, 1)
        # The lashes: dark ink that is neither the broad line of the lid nor the thin one along the opening.
        dark = (tone < .36) & (alpha > .45) & (opening < .5)
        body = grown(grown(dark, -2.9), 2.9) & dark | grown(opening > .5, 5)
        line = np.array(s["crease"]) / 4.
        crease = (x > line[0, 0]) & (y < np.interp(x, line[:, 0], line[:, 1]))
        lash = dark & ~body & ~crease
        far = along(lash, body)
        # Not the specks of ink, and with the soft edge round what is left.
        longest = far.copy()
        for _ in range(60):
            near = np.pad(longest, 1)
            longest = np.where(lash, np.max([near[1 + j:height + 1 + j, 1 + i:half + 1 + i] for j in (-1, 0, 1) for i in (-1, 0, 1)], 0), 0)
        far = along(grown(longest >= 5, 3) & ~body & ~crease, body)
        tips = np.clip(far / max(np.percentile(far, 99.9), 4.), 0, 1)
        tips = np.asarray(Image.fromarray((tips * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.5))) / 255.
        layers = (np.dstack((rgb, alpha * (1 - opening))), np.dstack((sclera, alpha * opening)), np.dstack((iris, disc)), np.dstack((tips, tips, tips, np.ones_like(tips))))
        for row, layer in zip(rows, layers):
            row[:, :half] = layer if side == 0 else row[:, :half]
            if side == 1:
                row[:, half:] = layer[:, ::-1]
    Image.fromarray((rows.reshape(-1, width, 4) * 255 + .5).clip(0, 255).astype(np.uint8)).save(path.replace(".png", "_parts.png"))


def main(names):
    target = os.path.join(ROOT, "base", "long_female", "face")
    os.makedirs(target, exist_ok=True)
    for name in names:
        s = SOURCES[name]
        folder = os.path.join(ROOT, "hair", s.get("folder", "long-" + name))
        size = (340 * SCALE, 290 * SCALE)
        if "model" in s:
            rgb = front(os.path.join(folder, "model.glb"), size, s["scale"] * SCALE, s["axis"] * SCALE, s["eyes"] + 90 / s["scale"])
        else:
            x, y = s["origin"]
            zoom = s.get("zoom", 1)
            image = Image.open(os.path.join(folder, s.get("drawing", "reference_front.jpg"))).convert("RGB")
            rgb = np.asarray(image.resize(size, Image.Resampling.BICUBIC, (x, y, x + 340 / zoom, y + 290 / zoom))) / 255.
        flip = lambda shape: [(2 * s["axis"] * SCALE - px, py) for px, py in shape]
        both = lambda key, soft=0.: np.maximum(mask(size, s[key], soft), mask(size, flip(s[key]), soft))
        middle = round(s["axis"] * SCALE)
        skin = np.median(rgb[40:200, middle - 60:middle + 60].reshape(-1, 3), 0)
        coat, alpha = ink(rgb, skin)
        if "ink" in s:
            way = skin - s["ink"]
            alpha = np.clip((skin - rgb) @ way / (way @ way), 0, 1)
            coat, alpha = np.broadcast_to(np.array(s["ink"]), rgb.shape), np.where(alpha < .06, 0, alpha)
        empty = np.zeros(rgb.shape[:2] + (4,))

        # Below the lid, the blush and the edge of the cheek are not of the eye.
        faint = np.where(np.arange(size[1])[:, None] > 300, np.clip((alpha - .12) / .2, 0, 1), 1)
        eyes = over(empty, coat, alpha * faint * both("eye", 9))
        if "tip" in s:
            dark = np.clip((.62 - rgb.max(2)) / .30, 0, 1)  # the corner runs out over the hair
            eyes = over(eyes, np.minimum(rgb, .34), dark * both("tip", 1))
        eyes = over(eyes, rgb, both("inside", 2))
        save(os.path.join(target, "eyes_%s.png" % name), eyes, s.get("window", EYES), s["axis"])
        parts(os.path.join(target, "eyes_%s.png" % name), s, s.get("window", EYES))
        if "brow" not in s:
            continue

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
    main(sys.argv[1:] or SOURCES)
