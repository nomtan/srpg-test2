"""Bake hair_mask.png for horse 0001: white where the texture shows mane, forelock, tail or chest hair.

The model is one welded mesh and its mane is painted almost the same grey as the neck, so neither
parts nor colour separate them. The strands are outlined by hand in orthographic views instead,
and each texel takes the vote of the views that can see it. Hidden texels copy the nearest seen one.

    python tools/bake_horse_hair.py        (needs numpy and Pillow)
"""
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

FOLDER = Path(__file__).resolve().parent.parent / "assets/characters/tripo/horse/0001"
SIZE = 1024      # mask resolution
VIEW = 1000      # pixels per view
SPAN = 1.0       # source units per view
CENTER_X = 0.044 # as in preview_horse.gd; outlines use the centred x

# Outlines in source units. Side views are (z, y), the front is (x, y), the top is (x, z).
LEFT = [
    [(.362,.895),(.345,.893),(.33,.889),(.29,.869),(.25,.84),(.218,.80),(.20,.775),(.18,.76),(.198,.753),
     (.176,.738),(.17,.72),(.155,.705),(.148,.69),(.155,.665),(.165,.65),(.168,.575),(.187,.612),(.198,.628),
     (.194,.608),(.207,.628),(.221,.645),(.24,.682),(.249,.646),(.256,.68),(.273,.735),(.282,.698),(.286,.74),
     (.30,.792),(.302,.765),(.308,.76),(.313,.79),(.321,.83),(.326,.85),(.336,.866),(.348,.878)],
    [(.346,.80),(.336,.78),(.328,.735),(.322,.70),(.320,.675),(.326,.645),(.331,.615),(.341,.638),(.345,.66),
     (.351,.655),(.360,.634),(.359,.655),(.351,.69),(.350,.73),(.349,.765),(.352,.795)],
    [(.388,.888),(.402,.892),(.42,.884),(.445,.862),(.468,.849),(.44,.852),(.450,.835),(.458,.81),(.456,.787),
     (.448,.785),(.424,.760),(.432,.785),(.437,.812),(.431,.830),(.424,.834),(.420,.822),(.408,.806),(.389,.784),(.392,.81),
     (.405,.84),(.396,.852),(.394,.866),(.384,.876)],
]
RIGHT = [
    [(.378,.896),(.355,.894),(.335,.889),(.288,.866),(.247,.838),(.225,.81),(.207,.782),(.180,.758),(.198,.753),
     (.176,.738),(.20,.741),(.225,.727),(.236,.705),(.244,.69),(.241,.665),(.235,.65),(.220,.643),(.249,.609),
     (.252,.633),(.266,.609),(.269,.64),(.271,.665),(.28,.65),(.299,.633),(.291,.66),(.286,.70),(.284,.73),
     (.291,.745),(.30,.72),(.313,.692),(.312,.73),(.313,.765),(.319,.729),(.326,.75),(.331,.775),(.334,.755),
     (.334,.72),(.327,.67),(.332,.65),(.345,.63),(.366,.598),(.353,.65),(.346,.68),(.343,.70),(.360,.72),
     (.361,.80),(.36,.82),(.352,.84),(.350,.87),(.36,.88)],
    [(.392,.888),(.402,.892),(.42,.880),(.442,.860),(.465,.849),(.432,.851),(.445,.838),(.455,.815),(.457,.80),
     (.450,.783),(.445,.80),(.435,.815),(.42,.83),(.405,.838),(.40,.82),(.391,.788),(.396,.82),(.40,.84),
     (.397,.86),(.39,.872)],
]
FRONT = [
    [(-.01,.885),(.008,.897),(.057,.892),(.067,.865),(.08,.848),(.11,.827),(.081,.832),(.092,.815),(.102,.784),
     (.080,.806),(.066,.82),(.056,.828),(.061,.80),(.063,.768),(.045,.784),(.031,.798),(.02,.82),(.010,.845),
     (-.002,.83),(-.02,.81),(-.026,.784),(-.030,.81),(-.028,.822),(-.04,.81),(-.055,.785),(-.046,.815),
     (-.035,.84),(-.02,.855),(-.01,.87)],
    # The locks hanging on both sides of the throat.
    [(-.045,.80),(-.043,.76),(-.048,.72),(-.056,.68),(-.057,.65),(-.054,.615),(-.067,.655),(-.071,.635),(-.075,.655),
     (-.083,.636),(-.095,.69),(-.09,.74),(-.065,.79),(-.055,.83)],
    [(.073,.80),(.068,.76),(.066,.72),(.060,.70),(.060,.67),(.070,.64),(.074,.634),(.078,.66),(.086,.69),(.086,.74),
     (.080,.79)],
]
TOP = [
    [(-.045,.147),(.045,.147),(.062,.17),(.062,.30),(.034,.33),(.030,.36),(.036,.385),(.05,.393),(.08,.395),
     (.10,.388),(.105,.405),(.077,.412),(.062,.43),(.056,.45),(.04,.452),(.028,.462),(.017,.452),(.007,.424),
     (-.001,.422),(-.028,.454),(-.035,.436),(-.021,.411),(-.036,.40),(-.058,.39),(-.035,.392),(-.012,.383),
     (-.004,.365),(-.008,.35),(-.045,.32),(-.052,.20)],
]


def read_glb(path):
    data = path.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + length])
    body = data[28 + length:]

    def accessor(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(body, kind, a["count"] * width, start).reshape(-1, width)

    part = doc["meshes"][0]["primitives"][0]
    points = accessor(part["attributes"]["POSITION"]).astype(float)
    points[:, 0] -= CENTER_X
    return points, accessor(part["attributes"]["TEXCOORD_0"]).astype(float), accessor(part["indices"]).reshape(-1, 3).astype(int)


def raster(corners, size):
    """Yield (triangle, rows, columns, weights) for every triangle with pixel corners (n, 3, 2)."""
    for n, (a, b, c) in enumerate(corners):
        area = (b[0]-a[0])*(c[1]-a[1]) - (b[1]-a[1])*(c[0]-a[0])
        if abs(area) < 1e-9:
            continue
        x0, y0 = np.maximum(np.floor(np.minimum(np.minimum(a, b), c)).astype(int), 0)
        x1, y1 = np.minimum(np.ceil(np.maximum(np.maximum(a, b), c)).astype(int), size - 1)
        if x1 < x0 or y1 < y0:
            continue
        y, x = np.mgrid[y0:y1+1, x0:x1+1]
        u = ((c[0]-b[0])*(y-b[1]) - (c[1]-b[1])*(x-b[0])) / area
        v = ((a[0]-c[0])*(y-c[1]) - (a[1]-c[1])*(x-c[0])) / area
        w = 1 - u - v
        inside = (u >= -1e-6) & (v >= -1e-6) & (w >= -1e-6)
        if inside.any():
            yield n, y[inside], x[inside], np.stack([u[inside], v[inside], w[inside]], 1)


def despeckle(mask, limit):
    """Flip islands of fewer than limit texels that lie inside the other kind. -1 marks unused texels.

    An island on the border of its chart may go on in another chart, so only tiny ones flip there."""
    seen = mask < 0
    flips = []
    for start in zip(*np.nonzero(~seen)):
        if seen[start]:
            continue
        kind, island, edge, border = mask[start], [start], False, False
        seen[start] = True
        for y, x in island:  # grows while it is walked
            for q in ((y+1, x), (y-1, x), (y, x+1), (y, x-1)):
                if not (0 <= q[0] < SIZE and 0 <= q[1] < SIZE) or mask[q] < 0:
                    border = True
                    continue
                if mask[q] != kind:
                    edge = True
                elif not seen[q]:
                    seen[q] = True
                    island.append(q)
        if edge and len(island) < (limit // 10 if border else limit):
            flips += island
    for q in flips:
        mask[q] = 1 - mask[q]


def main():
    points, uv, faces = read_glb(FOLDER / "model.glb")
    paint = Image.open(next(FOLDER.glob("*basecolor.jpg"))).convert("RGB").resize((SIZE, SIZE), Image.BOX)
    luma = np.asarray(paint) / 255. @ np.array([.299, .587, .114])
    corners = points[faces]
    normals = np.cross(corners[:, 1]-corners[:, 0], corners[:, 2]-corners[:, 0])
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-12)

    where = np.zeros((SIZE, SIZE, 3))
    face = np.full((SIZE, SIZE), -1)
    for n, y, x, w in raster(uv[faces] * SIZE - .5, SIZE):
        where[y, x] = w @ corners[n]
        face[y, x] = n
    used = face >= 0
    p, normal = where[used], normals[face[used]]

    vote, weight = np.zeros(len(p)), np.zeros(len(p))
    views = [  # outlines, across axis, up axis, depth axis, viewing side, valid texels
        (LEFT, 2, 1, 0, 1, np.ones(len(p), bool)),
        (RIGHT, 2, 1, 0, -1, np.ones(len(p), bool)),
        (FRONT, 0, 1, 2, 1, ((p[:, 2] > .38) & (p[:, 1] > .76)) |
         ((p[:, 2] > .25) & (p[:, 1] > .60) & (p[:, 1] < .78) & (np.abs(p[:, 0]) < .08))),
        (TOP, 0, 2, 1, 1, np.ones(len(p), bool)),
    ]
    centre = np.array([0, .6, .2])
    for outlines, across, up, deep, side, valid in views:
        def project(q):
            return (q[..., [across, up]] - centre[[across, up]]) / SPAN * VIEW + VIEW / 2
        depth = np.full((VIEW, VIEW), -9.)
        for n, y, x, w in raster(project(corners), VIEW):
            np.maximum.at(depth, (y, x), side * (w @ corners[n][:, deep]))
        shape = Image.new("L", (VIEW, VIEW))
        for outline in outlines:
            ImageDraw.Draw(shape).polygon([tuple(q) for q in (np.array(outline) - centre[[across, up]]) / SPAN * VIEW + VIEW / 2], fill=1)
        shape = np.asarray(shape)
        x, y = np.clip(np.rint(project(p)).astype(int), 0, VIEW - 1).T
        facing = side * normal[:, deep]
        if up == 2:  # from above only the outlined crest and forelock are clear; elsewhere leave it to the others
            valid = shape[y, x] > 0
        seen = valid & (facing > .15) & (side * p[:, deep] > depth[y, x] - .004)
        vote[seen] += facing[seen]**2 * shape[y, x][seen]
        weight[seen] += facing[seen]**2

    hair = np.where(weight > 0, vote / np.maximum(weight, 1e-9), 0) > .5
    region = (p[:, 1] > .57) & (p[:, 2] > .13)
    known = np.flatnonzero(region & (weight > 0))
    known = known[::max(1, len(known) // 12000)]
    hidden = np.flatnonzero(region & (weight == 0))
    for part in np.array_split(hidden, max(1, len(hidden) // 1000)):
        gap = ((p[part, None].astype("f4") - p[known][None].astype("f4"))**2).sum(2)
        # Skin hidden behind a lock is nearest to the lock, but paler.
        hair[part] = hair[known[gap.argmin(1)]] & (luma[used][part] < .30)
    hair &= region
    # The throat is hidden under the jaw in every view, and no strand reaches it.
    hair &= ~((p[:, 0] > -.035) & (p[:, 0] < .055) & (p[:, 1] < .76) & (p[:, 2] > .26))

    shade = luma[used]
    # The front of the right lock turns away from the side view, but is darker than the neck.
    hair |= region & (p[:, 0] < -.045) & (p[:, 0] > -.08) & (p[:, 2] > .325) & (p[:, 1] > .63) & (p[:, 1] < .76) & (shade < .30)
    # The ears, and the brown leather of the bridle, saddle and bag.
    hair &= ~(((p[:, 0] < -.012) | (p[:, 0] > .055)) & (p[:, 1] > .862) & (p[:, 2] > .345) & (p[:, 2] < .40))
    soft = np.asarray(paint.filter(ImageFilter.GaussianBlur(1.5)))[used] / 255.
    hair &= ~((soft[:, 0] - soft[:, 2] > .15 * soft.max(1)) & (soft.max(1) > .15))

    patch = np.full((SIZE, SIZE), -1)
    patch[used] = np.where(region, hair, -1)
    despeckle(patch, 200)
    hair = patch[used] == 1

    # The tail hangs clear of the rump; only its root and the hind legs come near, and those are pale.
    rump = np.interp(p[:, 1], [.0, .30, .36, .45, .53, .555, .62, .65], [-.40, -.335, -.30, -.31, -.305, -.287, -.255, -.25])
    hair |= (p[:, 2] < rump) & (p[:, 1] > .10) & (shade < .40)
    hair |= (p[:, 2] < -.30) & (p[:, 1] > .10) & (p[:, 1] < .36) & (p[:, 0] > -.035) & (p[:, 0] < .1) & (shade < .30)
    # The long hair on the chest runs from the breast strap down between the forelegs.
    hair |= (p[:, 2] > .285) & (p[:, 1] < .485) & (p[:, 1] > .10) & (np.abs(p[:, 0]) < .1) & (shade < .33)

    mask = np.zeros((SIZE, SIZE))
    mask[used] = hair
    tone = np.percentile(np.asarray(paint)[used][hair], [50, 90], axis=0)
    print("hair texels %.1f%%, median and 90th percentile sRGB: %s" % (100 * hair.mean(), tone.tolist()))
    # Bleed past the chart edges so filtering does not pull in the background.
    filled = used.copy()
    for _ in range(6):
        total, count = np.zeros_like(mask), np.zeros_like(mask)
        for axis, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
            near = np.roll(filled, step, axis)
            total += np.roll(mask, step, axis) * near
            count += near
        grow = ~filled & (count > 0)
        mask[grow] = total[grow] / count[grow]
        filled |= grow
    Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(.6)).save(FOLDER / "hair_mask.png")


main()
