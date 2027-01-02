"""Split the armours of the tall humans from the heads they were made with, in one mesh with them.

Usage: python split_tall_armor.py [folder ...]      (default: all of ARMORS, COLLARS and NECKS)

Reads assets/characters/tripo/armor/<folder>/model.glb, which is never changed, and writes armor.glb beside it: the same
mesh, in the same place and with the same atlas, without the head, the neck and what is left of their skin in the collar.
scripts/character_edit/orc_body.gd puts the head of the body itself in there.

Clothes of NECKS have no collar to hide the edge in: their bare neck is brought to the girth of the body's, for the two to
meet in one skin. From these lower.glb is written too: what is worn below the waist, for the man, whose trunk and arms are bare.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
FOLDER = os.path.join(ROOT, "assets/characters/tripo/armor")
ARMORS = ["long_0001", "long_0002"]
# Clothes that leave skin bare, which is not to be taken for the head: everything above the upper edge of the collar goes (its
# height at depth 0, and its fall per metre forward), and the neck inside it down to y, within this radius round this depth.
COLLARS = {"long_0003": {"rim": (.8350, .13), "neck": (.8285, .0375, -.0095), "finest": .0005}}
# Clothes with a bare neck. middle: of the model, sideways. Above `top` all is head, and above `rim` (at the back
# and at the front, clear of the shadow of the chin) all that is not black within `radius` round the middle of the neck (its depth). girth: what the neck is widened to up from the second height of `foot`, from nothing at the first;
# own: what it measures there by itself, every 20 degrees from the front to the back.
# strap: its upper edge at the side of the neck, as a height, the fall per metre forward and the depth where it is that high.
# arms: the height from which there are arms, the distance from the middle of the line between them and the trunk there, its
# fall per metre up, and before which depth there is only loose cloth, at y = .47 and less so much per metre up. waist: above the first height skin is no longer
# worn on the lower half, above the second nothing is. man: the slices of the man's trunk that have to fit in the sash, and
# the heights from which it is widened for that. stains: between these heights the colour of the hands came off on the trousers.
# bow: behind these depths, by height, there is nothing but the bow in the neck, with skin painted on its edges.
# bands: of gold round the wrists, for mark_tall_skin.py: their lower and upper edge, their fall per metre outwards and forward,
# and the height of those round the ankles.
NECKS = {"long-0004": {"middle": .0025, "top": .8345, "rim": (.826, .819), "foot": (.790, .818), "neck": -.022, "radius": .036, "strap": (.8285, .6, -.030), "girth": .0312,
    "own": [.0255, .025, .025, .024, .024, .0245, .0255, .026, .0255, .026], "finest": .0005,
    "arms": (.365, .1475, .2725, .040, .10), "waist": (.565, .600), "man": ((.560, .570, .580, .590), (.50, .555)), "stains": (.27, .47),
    "bow": ((.755, .780, .800, .820, .835), (-.0725, -.0685, -.0592, -.0575, -.0575)), "bands": (.4765, .5195, .0, -.05, .060)}}
MAN = os.path.join(ROOT, "assets/characters/tripo/base/long_male/model.glb")
# Where the collar is: above this height, and within this of the middle. The pauldrons and their straps lie outside.
LOW, WIDE = .82, .075
# The rim of the collar falls towards the front: above this height at depth 0, less so much per metre forward, all is head.
RIM, FALL = .861, .42
# Dark red lines of the jaw are looked for this near the middle and above this height, clear of the straps.
JAW_WIDE, JAW_LOW = .075, .845
FINEST = .0015  # the edge along the painted skin is cut with triangles of this size
SPOTS = np.array([[a, b, 6 - a - b] for a in range(7) for b in range(7 - a)]) / 6.


def read(path):
    data = open(path, "rb").read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def view(doc, blob, index):
    at = doc["bufferViews"][index]
    start = at.get("byteOffset", 0)
    return blob[start:start + at["byteLength"]]


def accessor(doc, blob, index):
    at = doc["accessors"][index]
    kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[at["componentType"]]
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[at["type"]]
    assert doc["bufferViews"][at["bufferView"]].get("byteStride") in (None, wide * np.dtype(kind).itemsize)
    return np.frombuffer(view(doc, blob, at["bufferView"]), kind, at["count"] * wide, at.get("byteOffset", 0)).reshape(-1, wide)


def is_head(corners, paint, collar=None):
    """Which of SPOTS on a triangle, rows of position, normal and uv, are head and not armour."""
    at = SPOTS @ corners
    x, y, z = np.abs(at[:, 0]), at[:, 1], at[:, 2]
    high, wide = paint.shape[:2]
    c = paint[(at[:, 7] * high).astype(int) % high, (at[:, 6] * wide).astype(int) % wide] / 255.
    r, g, b = c.T
    skin = (r > .60) & (r - g > .10) & (r - b > .22 * r)
    if collar and "waist" in collar: return collar["cut"](at, c)
    if collar:
        (rim, fall), (low, radius, depth) = collar["rim"], collar["neck"]
        return (y > rim - fall * z) | (r > .5) & (y > low) & (np.hypot(x, z - depth) < radius)
    line = (x < JAW_WIDE) & (y > JAW_LOW) & (r > .30) & (r > 1.35 * g)
    return (y > LOW) & (x < WIDE) & ((y > RIM - FALL * z) | skin | line)


def above_neck(clothes):
    """What of clothes of NECKS is head, for is_head()."""
    def cut(at, c):
        on_neck = (np.hypot(at[:, 0], at[:, 2] - clothes["neck"]) < clothes["radius"]) | (at[:, 2] > 0)  # the chin too
        rim = np.interp(at[:, 2], (-.040, -.010), clothes["rim"])
        high, fall, depth = clothes["strap"]
        over = (at[:, 1] > high - fall * (at[:, 2] - depth)) & (at[:, 2] > depth - .020)
        if "halter" in clothes:  # the strap stays whole, and so much of the skin above it that the painted collar of the head is covered
            from redraw_tall_halter import on_halter
            near = np.nonzero((over | (at[:, 1] > rim)) & on_neck)[0]
            strap = np.zeros(len(at), bool)
            strap[near] = on_halter(at[near, :3], clothes["halter"], .0060)
            on_neck &= ~strap
        return (at[:, 1] > clothes["top"]) | over & on_neck | (at[:, 1] > rim) & on_neck & (c[:, 0] > .35)
    return cut


def on_arm(clothes, x, y, z):
    low, out, fall, front, less = clothes["arms"]
    return (y > low) & (np.abs(x) > out - fall * (y - low)) & (z < front - less * (y - .47))


def without_ridges(rows, faces, clothes):
    """Evens out the seams that stand up on the bare skin down the outside of the arms, over the shoulders and down the sides of
    the waist. The bust, the back and all that is worn stay as they are."""
    ids, weld = np.unique((rows[:, :3] * 20000).round().astype(int), axis=0, return_inverse=True)
    weld = weld.ravel()
    at = np.zeros((len(ids), 3))
    at[weld] = rows[:, :3]
    x, y, z = np.abs(at[:, 0]), at[:, 1], at[:, 2]
    arm = on_arm(clothes, x, y, z) * (x > .078) * ((z < .006) | (y < .600)) * smooth(.535, .550, y) * (1 - smooth(.700, .720, y))
    shoulder = smooth(.700, .720, y) * smooth(.078, .088, x) * (z < .004)
    side = smooth(.600, .606, y) * (1 - smooth(.638, .644, y)) * smooth(.040, .050, x) * ~on_arm(clothes, x, y, z)
    share = np.maximum(np.maximum(arm, shoulder), side)[:, None]
    three = weld[faces]
    ends = np.vstack([three[:, [0, 1]], three[:, [1, 2]], three[:, [2, 0]]])
    ends = np.unique(np.sort(ends, 1), axis=0)
    count = np.maximum(np.bincount(ends.ravel(), minlength=len(ids)), 1)[:, None]
    def middle(of):
        return np.stack([np.bincount(ends[:, 0], of[ends[:, 1], k], len(ids)) + np.bincount(ends[:, 1], of[ends[:, 0], k], len(ids)) for k in range(3)], 1) / count
    before = at.copy()
    for _ in range(14):
        for step in (.55, -.57):  # in and out again, which keeps the girth
            at += (middle(at) - at) * step * share
    print("  the seams on the skin moved by up to %.4f" % np.linalg.norm(at - before, axis=1).max())
    across = np.cross(at[three[:, 1]] - at[three[:, 0]], at[three[:, 2]] - at[three[:, 0]])
    normal = np.stack([sum(np.bincount(three[:, k], across[:, c], len(ids)) for k in range(3)) for c in range(3)], 1)
    normal /= np.maximum(np.linalg.norm(normal, axis=1), 1e-12)[:, None]
    for _ in range(3): normal += (middle(normal) - normal) * .5
    out = rows.copy()
    out[:, :3] += (at - before)[weld]
    out[:, 3:6] += (normal[weld] - out[:, 3:6]) * share[weld]
    return out


def above_waist(clothes):
    """And what of them the man does not wear."""
    def cut(at, c):
        y = at[:, 1]
        return on_arm(clothes, *at[:, :3].T) | (y > clothes["waist"][1]) | (y > clothes["waist"][0]) & (c[:, 0] > .40)
    return cut


def smooth(low, high, v):
    t = ((v - low) / (high - low)).clip(0, 1)
    return t * t * (3 - 2 * t)


def widened(rows, depth, more, grown):
    """The rows moved away from an upright axis at this depth, by `more` (every so many degrees from -180 to 180) times `grown`."""
    out = rows.copy()
    x, z = rows[:, 0], rows[:, 2] - depth
    far = np.maximum(np.hypot(x, z), 1e-6)
    by = np.interp(np.degrees(np.arctan2(x, z)), np.linspace(-180, 180, len(more)), more) * grown / far
    out[:, 0] += x * by
    out[:, 2] += z * by
    return out


def rounded(rows, clothes):
    """The light on the edge of the neck is that on the round neck of the body."""
    out = rows[:, [0, 2]] - [0, clothes["neck"]]
    far = np.hypot(*out.T)
    share = smooth(clothes["rim"][1] - .009, clothes["rim"][1], rows[:, 1]) * (far < clothes["girth"] + .002)
    round_it = np.stack([out[:, 0], far * 0, out[:, 1]], 1) / np.maximum(far, 1e-6)[:, None]
    rows[:, 3:6] += (round_it - rows[:, 3:6]) * share[:, None]


def girth(points, faces, height, depth, steps, worn=lambda at: True):
    """How far a model reaches from the axis at a height, every so many degrees from -180 to 180."""
    three = points[faces]
    a, b = np.vstack([three[:, [k, (k + 1) % 3]] for k in range(3)]).transpose(1, 0, 2)
    across = (a[:, 1] < height) != (b[:, 1] < height)
    a, b = a[across], b[across]
    at = a + (b - a) * ((height - a[:, 1]) / (b[:, 1] - a[:, 1]))[:, None]
    at = at[worn(at)]
    turn = np.degrees(np.arctan2(at[:, 0], at[:, 2] - depth))
    far = np.hypot(at[:, 0], at[:, 2] - depth)
    wide = 360 / (steps - 1)
    return np.array([far[np.abs((turn - to + 180) % 360 - 180) < wide * .75].max() for to in np.linspace(-180, 180, steps)])


def for_man(rows, faces, clothes):
    """The sash widened to lie on the trunk of the man."""
    doc, blob = read(MAN)
    shape = doc["meshes"][0]["primitives"][0]
    man = accessor(doc, blob, shape["attributes"]["POSITION"]).astype(float)
    man_faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
    heights, (foot, full) = clothes["man"]
    trunk = lambda at: np.abs(at[:, 0]) < .105
    his = np.max([girth(man, man_faces, y, 0, 25, trunk) for y in heights], 0)
    own = np.min([girth(rows[:, :3], faces, y, 0, 25, trunk) for y in heights[:2]], 0)
    more = np.maximum(his + .005 - own, 0)
    more = (np.roll(more[:-1], 1) + more[:-1] * 2 + np.roll(more[:-1], -1)) / 4
    print("  the sash is widened by up to %.4f" % more.max())
    return widened(rows, 0, np.append(more, more[0]), smooth(foot, full, rows[:, 1]))


def split(rows, faces, paint, collar=None):
    kept, cut = [], []
    finest = (collar or {}).get("finest", FINEST)
    for face in faces:
        corners = rows[face]
        if corners[:, 1].max() < (collar or {}).get("low", LOW) or not collar and np.abs(corners[:, 0]).min() > WIDE:
            kept.append(face)
            continue
        todo, whole, parts = [corners], True, []
        while todo:
            three = todo.pop()
            head = is_head(three, paint, collar)
            edges = np.linalg.norm(three[:, :3] - np.roll(three[:, :3], -1, 0), axis=1)
            if head.all() or edges.max() < finest and head.mean() > .5:
                whole = False
            elif not head.any() or edges.max() < finest:
                parts.append(three)
            else:  # halved across its longest edge
                k = edges.argmax()
                a, b, c = three[k], three[(k + 1) % 3], three[(k + 2) % 3]
                todo += [np.array([a, (a + b) / 2, c]), np.array([(a + b) / 2, b, c])]
        if whole: kept.append(face)
        else: cut += parts
    return np.array(kept), np.array(cut).reshape(-1, 8)


def washed(paint, rows, faces, clothes):
    """The atlas without the stains of the hands on the white trousers."""
    from mark_tall_skin import SIZE, places  # which needs this file itself
    at = np.repeat(np.repeat(places(rows[:, 6:8], rows[:, :3], faces), paint.shape[0] // SIZE, 0), paint.shape[1] // SIZE, 1)
    x, y, z = np.moveaxis(np.nan_to_num(at, nan=-9.), 2, 0)
    low, high = clothes["stains"]
    r, b = paint[..., 0], paint[..., 2]
    stained = (y > low) & (y < high) & ~on_arm(clothes, x, y, z) & (r > 150)
    share = (((r - b) - 8) / 12).clip(0, 1) * ((r - 150) / 40).clip(0, 1) * stained
    white = paint.max(2, keepdims=True) * np.array([.975, .95, .965])
    clean = paint + (white - paint) * share[..., None]
    bow = (y > clothes["bow"][0][0]) & (y < clothes["top"]) & (z < np.interp(y, *clothes["bow"])) & (np.abs(x) < .055)
    clean[bow & (r > 75)] = (46, 38, 40)
    return clean


def jpeg(paint):
    data = io.BytesIO()
    Image.fromarray(paint.round().clip(0, 255).astype(np.uint8)).save(data, "JPEG", quality=95, subsampling=0)
    return data.getvalue()


def write(path, doc, blob, shape, every, atlas=None):
    """A plain file of the one mesh, with the pictures as they were, or another atlas. every: the corners of its triangles."""
    doc = json.loads(json.dumps(doc))
    every, indices = np.unique(every.astype("<f4"), axis=0, return_inverse=True)
    normal = every[:, 3:6]
    normal /= np.maximum(np.linalg.norm(normal, axis=1), 1e-9)[:, None]
    out, views = b"", []
    def add(data, target=None):
        nonlocal out
        views.append({"buffer": 0, "byteOffset": len(out), "byteLength": len(data), **({"target": target} if target else {})})
        out += data + b"\0" * (-len(data) % 4)
        return len(views) - 1
    accessors = []
    for columns, kind in ((slice(0, 3), "VEC3"), (slice(3, 6), "VEC3"), (slice(6, 8), "VEC2")):
        part = every[:, columns]
        accessors.append({"bufferView": add(part.tobytes(), 34962), "componentType": 5126, "count": len(part), "type": kind,
            "min": part.min(0).tolist(), "max": part.max(0).tolist()})
    accessors.append({"bufferView": add(indices.ravel().astype("<u4").tobytes(), 34963), "componentType": 5125, "count": indices.size, "type": "SCALAR"})
    pictures = [view(doc, blob, image["bufferView"]) for image in doc["images"]]
    if atlas: pictures[0] = atlas
    for image, picture in zip(doc["images"], pictures): image["bufferView"] = add(picture)
    doc["meshes"] = [{"name": "armor", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": shape["material"]}]}]
    doc.update(accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(out)}])
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as file:
        file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(out), b"BIN\0") + out)


def main(names):
    for name in names:
        doc, blob = read(os.path.join(FOLDER, name, "model.glb"))
        shape = doc["meshes"][0]["primitives"][0]
        rows = np.hstack([accessor(doc, blob, shape["attributes"][key]) for key in ("POSITION", "NORMAL", "TEXCOORD_0")]).astype(float)
        faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
        paint = np.asarray(Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")).astype(float)
        cuts, atlas = {"armor.glb": (rows, COLLARS.get(name))}, None
        if name in NECKS:
            clothes = NECKS[name]
            rows[:, 0] -= clothes["middle"]
            from patch_tall_trousers import STRAPPED, patched  # which needs this file itself
            from redraw_tall_halter import HALTERS, redrawn, ribbons
            paint = washed(paint, rows, faces, clothes)
            if name in STRAPPED: rows, faces, paint = patched(rows, faces, paint, clothes, STRAPPED[name])
            if name in HALTERS: paint = redrawn(rows, faces, paint, HALTERS[name])
            atlas = jpeg(paint)
            from loosen_tall_trousers import LOOSE, loosened
            if name in LOOSE: rows = loosened(rows, faces, LOOSE[name])
            more = clothes["girth"] - np.array(clothes["own"])
            more = np.append(more[::-1], more[1:])
            widen = lambda points: widened(points, clothes["neck"], more, smooth(*clothes["foot"], points[:, 1]))
            whole = widen(without_ridges(rows, faces, clothes))
            if name in HALTERS: clothes = {**clothes, "halter": list(ribbons(HALTERS[name], widen))}
            rounded(whole, clothes)
            cuts = {"armor.glb": (whole, {**clothes, "cut": above_neck(clothes)}),
                "lower.glb": (for_man(rows, faces, clothes), {**clothes, "cut": above_waist(clothes), "low": clothes["arms"][0]})}
        for file, (source, collar) in cuts.items():
            kept, cut = split(source, faces, paint, collar)
            every = np.vstack([source[kept.ravel()], cut])
            path = os.path.join(FOLDER, name, file)
            write(path, doc, blob, shape, every, atlas)
            print("%s/%s: %d of %d faces whole, %d along the cut, %d KB, top %.3f" % (name, file, len(kept), len(faces), len(cut) // 3, os.path.getsize(path) // 1024, every[:, 1].max()))
        import remove_tall_straps  # which imports from here
        if name in remove_tall_straps.STRAPS: remove_tall_straps.main([name])


if __name__ == "__main__":
    main(sys.argv[1:] or ARMORS + list(COLLARS) + list(NECKS))
