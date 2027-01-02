"""Take the straps off the bare skin of the clothes of the tall humans: round the thighs and the upper arms, across the back of
the waist, and the lacing that hangs there from the top to the trousers.

Usage: python remove_tall_straps.py [folder ...]      (default: all of STRAPS)

Changes assets/characters/tripo/armor/<folder>/armor.glb, which split_tall_armor.py makes from model.glb and then passes on
to here. The straps are painted, on ridges of a millimetre: the skin above and below them is carried on over them, its paint and its
shape. The lacing stands off the back, and is laid down on it first. Run mark_tall_skin.py afterwards, for the new skin to take the colour of the head's.
"""
import io
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

from split_tall_armor import FOLDER, accessor, read, smooth, view, write

# limbs: the heights between which the strap is, two points of the axis (x, y, z) of the left limb, and how far from the middle
# of the body it lies, as heights and distances: beyond them if `outside`. There what is within
# `reach` of the axis and faces away from it is the limb, the rest the trunk beside it, which ends at `clear`. behind: the upper height behind the axis. upright: how much rather its shades are carried on along the height than round it.
# ridge: nothing of the strap stands out further.
# back: the heights of the straps across it, and how far to the sides they reach. lacing: its half width, its lowest and highest
# point, and where beside it the back is free of it. ends: the half width, the place beside it that is free, the heights and the
# sag of the lines at each (per square metre from the middle), on the trousers and on the band of the top.
STRAPS = {"long_0003": {
    "limbs": [
        {"heights": (.3755, .4145), "axis": ((.063, .285, -.006), (.066, .400, .002)), "outside": False, "edge": ((.3, .5), (.1265, .1265)), "upright": 4., "behind": .4145, "ridge": .02},
        {"heights": (.6655, .7285), "behind": .7240, "reach": .037, "clear": ((.712, .722), (.0773, .0755)), "axis": ((.106, .636, -.029), (.094, .762, -.020)), "outside": True,
            "edge": ((.685, .692), (.066, .0695)), "upright": 1.5, "ridge": .012}],
    "back": {"heights": (.6065, .6365), "side": .0605, "depth": .020},
    "lacing": {"heights": (.5935, .6575), "beside": .0185, "back": .6560,
        "ends": [(.0105, .0120, (.5935, .6065), (0., 0.)), (.0159, .0255, (.6365, .6556), (0., 1.7))]}}}
ROWS = .0003  # the height of a row of the unrolled skin
TURNS = 540  # its columns, all the way round
BLEND = .0015  # so far from its edges the new skin of a limb goes over in the old
GUTTER = 16  # texels round the islands of the atlas


def places(uvs, rows, faces, size):
    """The texels of some faces and one round them: their row, their column, and their place on the body and normal."""
    found = []
    for face in faces:
        a, b, c = uvs[face] * size - .5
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
        out = np.maximum(np.maximum(-second, -third), second + third - 1)[inside].clip(0)
        at = weights / weights.sum(1, keepdims=True) @ rows[face][:, :6]
        found.append(np.column_stack([v[inside] % size, u[inside] % size, at, out]))
    found = np.vstack(found)
    found = found[np.argsort(found[:, 8], kind="stable")]  # a texel of two faces goes by the one it lies in
    _, first = np.unique(found[:, 0].astype(int) * size + found[:, 1].astype(int), return_index=True)
    found = found[first]
    return found[:, 0].astype(int), found[:, 1].astype(int), found[:, 2:8]


def is_skin(c):
    """Clean skin, without the lines on it and the half shades along them."""
    r, g, b = c.T / 255.
    return (r > .80) & (g > .52) & (r - g > .06) & (r - b > .08) & (r - g < .36)


def filled(total, count, upright):
    """An unrolled picture, with what is unknown of it drawn in between what is known, `upright` times more along the height."""
    known = count > 0
    picture = np.where(known[..., None], total / np.maximum(count, 1)[..., None], 0.)
    first = np.zeros_like(picture)
    rows = np.arange(len(picture))
    for k in range(picture.shape[1]):  # to begin with, straight from above to below
        on = known[:, k]
        if on.any():
            for channel in range(picture.shape[2]): first[:, k, channel] = np.interp(rows, rows[on], picture[on, k, channel])
    empty = ~known.any(0)
    if empty.any(): first[:, empty] = first[:, ~empty].mean((0, 1))
    picture = np.where(known[..., None], picture, first)
    # Worked on as a list of the unknown places, in turns like the squares of a chessboard, which takes few rounds.
    high, wide = known.shape
    flat = picture.astype(np.float32).reshape(high * wide, -1)
    i, j = np.nonzero(~known)
    for_turn = []
    for turn in (0, 1):
        on = (i + j) % 2 == turn
        a, b = i[on], j[on]
        for_turn.append((a * wide + b, np.maximum(a - 1, 0) * wide + b, np.minimum(a + 1, high - 1) * wide + b, a * wide + (b - 1) % wide, a * wide + (b + 1) % wide))
    for _ in range(120):
        for at, above, below, left, right in for_turn:
            new = ((flat[above] + flat[below]) * upright + flat[left] + flat[right]) / (2 * upright + 2)
            flat[at] += 1.85 * (new - flat[at])
    return flat.reshape(picture.shape).astype(float)


def sampled(picture, row, turn):
    row = row.clip(0, len(picture) - 1.001)
    i, j = np.floor(row).astype(int), np.floor(turn).astype(int)
    a, b = (row - i)[:, None], (turn - j)[:, None]
    at = lambda m, n: picture[m, n % TURNS]
    return (at(i, j) * (1 - b) + at(i, j + 1) * b) * (1 - a) + (at(i + 1, j) * (1 - b) + at(i + 1, j + 1) * b) * a


def crisp(colours, known):
    """The edge of the painted shadow as sharp as it is round about, where it was drawn in between."""
    green = known[:, 1]
    middle = (np.percentile(green, 5) + np.percentile(green, 90)) / 2
    light, shade = known[green > middle].mean(0), known[green <= middle].mean(0)
    if light[1] - shade[1] < 20: return colours
    dark = ((colours - light) @ (shade - light) / ((shade - light) @ (shade - light))).clip(0, 1)
    return colours + (smooth(.36, .64, dark) - dark)[:, None] * (shade - light)


def carry_on(paint, v, u, at, axis, heights, there, over, upright, top=None):
    """Draw the skin `there` on over the texels `over`, unrolled round an axis (x and z by height). Gives its shape there:
    the distance from the axis and the normal, by place. top: the upper height at each
    texel, to go over in the old skin there."""
    low, high = heights[0] - .010, heights[1] + .010
    def unrolled(x, y, z): return (y - low) / ROWS, (np.degrees(np.arctan2(x, z)) % 360) / 360 * TURNS
    x, z = at[:, 0] - axis[0], at[:, 2] - axis[1]
    row, turn = unrolled(x, at[:, 1], z)
    size = int(np.ceil((high - low) / ROWS)) + 1
    known = there & ~over & (at[:, 1] > low) & (at[:, 1] < high) & is_skin(paint[v, u])
    values = np.column_stack([paint[v, u], np.hypot(x, z), at[:, 3:6]])
    total, count = np.zeros((size, TURNS, 7)), np.zeros((size, TURNS))
    where = (row[known].round().astype(int).clip(0, size - 1), turn[known].round().astype(int) % TURNS)
    np.add.at(total, where, values[known])
    np.add.at(count, where, 1)
    picture = filled(total, count, upright)
    new, old = crisp(sampled(picture, row[over], turn[over])[:, :3], values[known, :3]), values[over, :3]
    if top is not None:
        inside = np.minimum(at[over, 1] - heights[0], top[over] - at[over, 1])
        new += (old - new) * ((1 - inside / BLEND).clip(0, 1) * is_skin(old))[:, None]
    paint[v[over], u[over]] = new
    return lambda x, y, z: sampled(picture, *unrolled(x, y, z))[:, 3:]


def lay_down(rows, faces, lacing):
    """The lacing pushed in to the back beside it, with its normals."""
    (low, high), beside = lacing["heights"], lacing["beside"]
    points = rows[:, :3]
    heights = np.arange(low - .004, high + .004, .0005)
    depth, normal = [], []
    three, turned = points[faces], rows[faces][:, :, 3:6]
    for side in (-beside, beside):
        line, slope = np.full(len(heights), np.nan), np.full((len(heights), 3), np.nan)
        for face, leaning in zip(three, turned):
            if face[:, 2].max() > .01 or (face[:, 0] - side).min() > 0 or (face[:, 0] - side).max() < 0: continue
            a, b, c = face[:, :2]
            area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if area > -1e-12: continue  # seen from behind only
            second = ((side - a[0]) * (c[1] - a[1]) - (heights - a[1]) * (c[0] - a[0])) / area
            third = ((b[0] - a[0]) * (heights - a[1]) - (b[1] - a[1]) * (side - a[0])) / area
            on = (second >= 0) & (third >= 0) & (second + third <= 1)
            z = face[0, 2] + second * (face[1, 2] - face[0, 2]) + third * (face[2, 2] - face[0, 2])
            on &= ~(line <= z)
            line[on] = z[on]
            slope[on] = (np.stack([1 - second - third, second, third], 1) @ leaning)[on]
        good = ~np.isnan(line)
        depth.append(np.interp(heights, heights[good], line[good]))
        slope = np.stack([np.interp(heights, heights[good], slope[good, k]) for k in range(3)], 1)
        wide = np.exp(-((heights[:, None] - heights) / .005) ** 2)  # no dark edges where the clothes end
        slope = wide @ slope
        slope[:, 1] *= .3
        normal.append(slope / np.linalg.norm(slope, axis=1, keepdims=True))
    x, y, z = points.T
    way = ((x + beside) / (2 * beside)).clip(0, 1)
    flat = np.interp(y, heights, depth[0]) * (1 - way) + np.interp(y, heights, depth[1]) * way
    push = (np.abs(x) < beside) & (y > low) & (y < lacing["back"]) & (z < flat + .0025) & (z < .01)
    out = rows.copy()
    out[push, 2] = flat[push]
    for k in range(3):
        out[push, 3 + k] = (np.interp(y, heights, normal[0][:, k]) * (1 - way) + np.interp(y, heights, normal[1][:, k]) * way)[push]
    print("  the lacing: %d points pushed in by up to %.4f" % (push.sum(), (flat - z)[push].max() if push.any() else 0))
    return out


def over_lacing(paint, v, u, at, lacing):
    """The trousers and the band of the top drawn on over the ends of the lacing, from side to side along their lines."""
    x, z = at[:, 0], at[:, 2]
    for half, beside, (start, end), sag in lacing["ends"]:
        y = at[:, 1] - np.interp(at[:, 1], (start, end), sag) * x * x
        heights = np.arange(start - .001, end + .001, .00025)
        lines = []
        for side in (-beside, beside):
            on = (z < .01) & (np.abs(x - side) < .0009) & (y > start - .002) & (y < end + .002)
            weights = np.exp(-((heights[:, None] - y[on]) / .00022) ** 2) + 1e-12
            lines.append(weights @ paint[v[on], u[on]] / weights.sum(1, keepdims=True))
        on = (z < .01) & (np.abs(x) < half) & (y > start) & (y <= end)
        way = ((x[on] + half) / (2 * half))[:, None]
        mixed = [np.stack([np.interp(y[on], heights, line[:, k]) for k in range(3)], 1) for line in lines]
        paint[v[on], u[on]] = mixed[0] * (1 - way) + mixed[1] * way


def spread(paint, before, uvs, faces):
    """What was painted anew drawn out over the empty atlas round it, whose old colours would show along the seams from afar."""
    size = len(paint)
    used = Image.new("1", (size, size))
    draw = ImageDraw.Draw(used)
    for corners in uvs[faces] * size - .5: draw.polygon([tuple(corner) for corner in corners], fill=1, outline=1)
    done = np.array(used)
    changed = (paint != before).any(2)
    done |= changed
    v, u = np.nonzero(changed)
    for _ in range(GUTTER):
        fresh = []
        for down, right in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            a, b = (v + down) % size, (u + right) % size
            free = ~done[a, b]
            a, b = a[free], b[free]
            paint[a, b] = paint[v[free], u[free]]
            done[a, b] = True
            fresh.append((a, b))
        v, u = (np.concatenate(part) for part in zip(*fresh))


def unfolded(rows, faces, moved):
    """The faces without those that lie folded back, or have no width, in what has been made flat: the others cover the place."""
    a, b, c = rows[faces][:, :, :3].transpose(1, 0, 2)
    facing = np.cross(b - a, c - a)
    wide = np.linalg.norm(facing, axis=1)
    right = (facing * rows[faces][:, :, 3:6].mean(1)).sum(1) > 0
    gone = moved[faces].all(1) & (~right | (wide < 1e-10))
    print("  %d faces folded back" % gone.sum())
    return faces[~gone]


def without_straps(rows, faces, paint, straps):
    """The rows (position, normal, uv), the faces and the paint without them."""
    first, before = rows, paint
    rows, paint = lay_down(rows, faces, straps["lacing"]), paint.copy()
    faces = unfolded(rows, faces, (rows[:, :3] != first[:, :3]).any(1))
    def texels(low, high):
        y = rows[faces][:, :, 1]
        return places(rows[:, 6:8], rows, faces[(y.max(1) > low - .012) & (y.min(1) < high + .012)], len(paint))
    for limb in straps["limbs"]:
        low, high = limb["heights"]
        v, u, at = texels(low, high)
        bottom, top = np.array(limb["axis"])
        def on_limb(at, side):
            way = (at[:, 1] - bottom[1]) / (top[1] - bottom[1])
            axis = (bottom[0] + (top[0] - bottom[0]) * way) * side, bottom[2] + (top[2] - bottom[2]) * way
            edge, x = np.interp(at[:, 1], *limb["edge"]), at[:, 0] * side
            if not limb["outside"]: return axis, (x > 0) & (x < edge)
            aside, before = at[:, 0] - axis[0], at[:, 2] - axis[1]
            away = aside * at[:, 3] + before * at[:, 5] > 0
            inner = (x > .060) & (at[:, 3] * side < -.35)  # of the arm, in the gap between it and the trunk
            return axis, ((x > edge) | inner) & ((np.hypot(aside, before) < limb["reach"]) | (x > np.interp(at[:, 1], *limb["clear"]))) & (away | (x > bottom[0] - .022))
        within = lambda at, axis: (at[:, 1] > low) & (at[:, 1] < np.where(at[:, 2] < axis[1], limb["behind"], high))
        def painted(on, side):
            axis, there = on_limb(at, side)
            return carry_on(on, v, u, at, axis, (low, high), there, there & within(at, axis), limb["upright"],
                np.where(at[:, 2] < axis[1], limb["behind"], high))
        for side in (1, -1):
            shape = painted(paint.copy(), side)
            axis, there = on_limb(rows, side)
            x, z = rows[:, 0] - axis[0], rows[:, 2] - axis[1]
            far, new = np.hypot(x, z), shape(x, rows[:, 1], z)
            there &= within(rows, axis) & (np.abs(new[:, 0] - far) < limb["ridge"])
            rows[there, 0] += (x * (new[:, 0] / far - 1))[there]
            rows[there, 2] += (z * (new[:, 0] / far - 1))[there]
            rows[there, 3:6] = new[there, 1:]
            print("  a limb: %d points moved by up to %.4f" % (there.sum(), np.abs(new[:, 0] - far)[there].max()))
        faces = unfolded(rows, faces, (rows[:, :3] != first[:, :3]).any(1))
        v, u, at = texels(low, high)  # which lie elsewhere now
        for side in (1, -1): painted(paint, side)
    back, lacing = straps["back"], straps["lacing"]
    low, high = back["heights"]
    v, u, at = texels(*lacing["heights"])
    over_lacing(paint, v, u, at, lacing)
    there = np.abs(at[:, 0]) < .0705
    over = there & (at[:, 1] > low) & (at[:, 1] < high) & (at[:, 2] < back["depth"]) & (np.abs(at[:, 0]) < back["side"])
    carry_on(paint, v, u, at, (0., back["depth"]), (low, high), there, over, 2.)
    spread(paint, before, rows[:, 6:8], faces)
    return rows, faces, paint


def main(names):
    for name in names:
        path = os.path.join(FOLDER, name, "armor.glb")
        doc, blob = read(path)
        shape = doc["meshes"][0]["primitives"][0]
        rows = np.hstack([accessor(doc, blob, shape["attributes"][key]) for key in ("POSITION", "NORMAL", "TEXCOORD_0")]).astype(float)
        faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
        image = doc["images"][0]
        paint = np.asarray(Image.open(io.BytesIO(view(doc, blob, image["bufferView"]))).convert("RGB")).astype(float)
        rows, faces, paint = without_straps(rows, faces, paint, STRAPS[name])
        file = io.BytesIO()
        Image.fromarray(paint.round().clip(0, 255).astype(np.uint8)).save(file, "JPEG", quality=93, subsampling=0)
        blob = blob + b"\0" * (-len(blob) % 4)
        doc["bufferViews"].append({"buffer": 0, "byteOffset": len(blob), "byteLength": file.tell()})
        image.update(bufferView=len(doc["bufferViews"]) - 1, mimeType="image/jpeg")
        write(path, doc, blob + file.getvalue(), shape, rows[faces.ravel()])
        print("%s: without its straps, %d KB" % (name, os.path.getsize(path) // 1024))


if __name__ == "__main__":
    main(sys.argv[1:] or list(STRAPS))
