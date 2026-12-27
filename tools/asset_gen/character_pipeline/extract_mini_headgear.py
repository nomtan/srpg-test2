"""Cut the headgear out of Tripo mini characters whose headgear, head and body are one connected mesh.

Usage: python extract_mini_headgear.py [name ...]      (default: all of HEADS)

Reads assets/characters/tripo/armor-head/<name>/model.glb, which is never changed, and writes head.glb beside it,
scaled and placed on the head of the mini base (feet at y 0, 1 m tall), with an atlas of its own.

A helmet is cut through the blue collar under it. The hood 0001 keeps the cloth around the neck: it is parted from
the armour below, and from the face inside, along the folds of the mesh and the borders of the paint.
The red vertex colour is 0 on skin left under a visor, which takes the skin colour of the wearer.
"""
import heapq
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../.."))
FOLDER = os.path.join(ROOT, "assets/characters/tripo/armor-head")
SIZE = 3072  # keeps the resolution of the sources
GUTTER = 6

# Measured on each source. fit: scale, then height and depth added after it.
# neck: height of the cut at z 0, between the rim of the helmet and the gorget, and its rise towards the front.
HEADS = {
    "0001": {"fit": (1.02, .005, .0), "hood": True},
    "0002": {"fit": (1.15, -.038, -.023), "neck": (.613, -.30)},
    "0003": {"fit": (1.15, -.040, -.046), "neck": (.616, -.30)},
    "0004": {"fit": (1.15, -.066, -.032), "neck": (.639, -.27)},
    "0005": {"fit": (1.15, -.043, -.041), "neck": (.623, -.30)},
    "0006": {"fit": (1.15, -.030, -.045), "neck": (.604, -.30)},
}
# Lower edge of the cloth around the neck of 0001: |x|, height at the front, height at the back.
CLOTH = np.array([(0, .570, .565), (.04, .572, .568), (.07, .586, .578), (.10, .606, .597), (.13, .617, .616), (.165, .624, .631), (.3, .66, .66)])


def load(path):
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    doc, blob = json.loads(data[20:20 + n]), data[28 + n:]

    def read(i):
        a = doc["accessors"][i]
        start = doc["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        return np.frombuffer(blob, kind, a["count"] * k, start).reshape(-1, k)
    prim = doc["meshes"][0]["primitives"][0]
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    image = blob[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
    at = prim["attributes"]
    paint = np.asarray(Image.open(io.BytesIO(image)).convert("RGB"), np.float32) / 255.
    return [read(at[k]).astype(float) for k in ("POSITION", "NORMAL", "TEXCOORD_0")], read(prim["indices"]).reshape(-1, 3).astype(int), paint


def save(path, verts, faces, marks, image):
    pos, nor, uv = verts
    out = io.BytesIO()
    Image.fromarray((np.clip(image, 0, 1) * 255 + .5).astype(np.uint8)).save(out, "JPEG", quality=93, subsampling=0)
    parts = [pos.astype("<f4"), nor.astype("<f4"), uv.astype("<f4"), marks.astype("<f4"), faces.astype("<u4")]
    views, blob = [], b""
    for part in [p.tobytes() for p in parts] + [out.getvalue()]:
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(part)})
        blob += part + b"\0" * (-len(part) % 4)
    acc = [{"bufferView": i, "componentType": 5126, "count": len(pos), "type": t} for i, t in enumerate(["VEC3", "VEC3", "VEC2", "VEC3"])]
    acc[0].update(min=pos.astype("<f4").min(0).tolist(), max=pos.astype("<f4").max(0).tolist())
    acc.append({"bufferView": 4, "componentType": 5125, "count": int(faces.size), "type": "SCALAR"})
    doc = {"asset": {"version": "2.0", "generator": "extract_mini_headgear.py"}, "scene": 0, "scenes": [{"nodes": [0]}],
           "nodes": [{"mesh": 0, "name": "headgear"}],
           "meshes": [{"primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2, "COLOR_0": 3}, "indices": 4, "material": 0}]}],
           "materials": [{"pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": .9}, "doubleSided": True}],
           "textures": [{"source": 0, "sampler": 0}], "samplers": [{"magFilter": 9729, "minFilter": 9987}],
           "images": [{"bufferView": 5, "mimeType": "image/jpeg", "name": "basecolor"}],
           "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc).encode()
    text += b" " * (-len(text) % 4)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(text) + len(blob), len(text), b"JSON") + text
                + struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def clip(verts, faces, keep):
    """Cuts the faces along keep = 0, a value per vertex, and leaves the positive side."""
    whole = (keep[faces] >= 0).all(1)
    crossing = faces[~whole & (keep[faces] >= 0).any(1)]
    made, new, cache = [], [], {}

    def cut(a, b):
        key = (min(a, b), max(a, b))
        if key not in cache:
            t = keep[key[0]] / (keep[key[0]] - keep[key[1]])
            cache[key] = len(verts[0]) + len(new)
            new.append([v[key[0]] + (v[key[1]] - v[key[0]]) * t for v in verts])
        return cache[key]
    for f in crossing:
        poly = []
        for i in range(3):
            a, b = f[i], f[(i + 1) % 3]
            if keep[a] >= 0: poly.append(a)
            if (keep[a] >= 0) != (keep[b] >= 0): poly.append(cut(a, b))
        made += [[poly[0], poly[i], poly[i + 1]] for i in range(1, len(poly) - 1)]
    if new: verts = [np.concatenate([v, np.array([n[k] for n in new])]) for k, v in enumerate(verts)]
    return verts, np.concatenate([faces[whole], np.array(made, int).reshape(-1, 3)])


def compact(verts, faces):
    used, index = np.unique(faces, return_inverse=True)
    return [v[used] for v in verts], index.reshape(-1, 3)


def labels(faces, count):
    """The connected part of each face."""
    lab = np.arange(count)
    while True:
        low = lab[faces].min(1)
        new = lab.copy()
        for k in range(3): np.minimum.at(new, faces[:, k], low)
        new = new[new]
        if (new == lab).all(): return lab[faces[:, 0]]
        lab = new


def sample(image, uv):
    h, w = image.shape[:2]
    x, y = uv[:, 0] * w - .5, uv[:, 1] * h - .5
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = (x - x0)[:, None], (y - y0)[:, None]
    at = lambda i, j: image[np.clip(j, 0, h - 1), np.clip(i, 0, w - 1)]
    return (at(x0, y0) * (1 - fx) + at(x0 + 1, y0) * fx) * (1 - fy) + (at(x0, y0 + 1) * (1 - fx) + at(x0 + 1, y0 + 1) * fx) * fy


def pack(verts, faces):
    """Moves the islands of the source atlas into one of SIZE."""
    part = labels(faces, len(verts[0]))
    uv = verts[2].copy()
    ids, index = np.unique(part, return_inverse=True)
    owner = np.zeros(len(uv), int)
    owner[faces.ravel()] = np.repeat(index.ravel(), 3)
    low = np.full((len(ids), 2), 9.)
    high = np.full((len(ids), 2), -9.)
    np.minimum.at(low, owner, uv)
    np.maximum.at(high, owner, uv)
    size = high - low
    order = np.argsort(-size[:, 1])
    lo, hi = 100., 20000.
    for _ in range(30):
        zoom = (lo + hi) / 2
        x = y = GUTTER
        shelf = 0
        spots = np.zeros_like(low)
        fits = True
        for i in order:
            w, h = size[i] * zoom
            if x + w + GUTTER > SIZE: x, y, shelf = GUTTER, y + shelf + GUTTER, 0
            fits &= x + w + GUTTER <= SIZE and y + h + GUTTER <= SIZE
            spots[i] = x, y
            x += w + GUTTER
            shelf = max(shelf, h)
        if fits: lo, result = zoom, spots
        else: hi = zoom
    print("  %d islands at %.2f of the source's resolution" % (len(ids), lo / 4096))
    return ((uv - low[owner]) * lo + result[owner]) / SIZE


def raster(uv, faces, values):
    """Interpolates the values of the vertices over the texels, a little past the edges of the islands."""
    out = np.zeros((SIZE, SIZE, values.shape[1]), np.float32)
    best = np.full((SIZE, SIZE), -1e9, np.float32)
    for f in faces:
        a, b, c = uv[f] * SIZE - .5
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c)).astype(int) - 1
        x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c)).astype(int) + 2
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, SIZE), min(y1, SIZE)
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(area) < 1e-9: continue
        gx, gy = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        v = ((gx - a[0]) * (c[1] - a[1]) - (gy - a[1]) * (c[0] - a[0])) / area
        w = ((b[0] - a[0]) * (gy - a[1]) - (b[1] - a[1]) * (gx - a[0])) / area
        u = 1 - v - w
        # Texels off the triangle, in texels.
        far = np.minimum(np.minimum(u * abs(area) / np.hypot(*(c - b)), v * abs(area) / np.hypot(*(a - c))), w * abs(area) / np.hypot(*(b - a)))
        win = best[y0:y1, x0:x1]
        hit = (far > -1.5) & (np.minimum(far, 0) > win)
        win[hit] = np.minimum(far, 0)[hit]
        out[y0:y1, x0:x1][hit] = u[hit][:, None] * values[f[0]] + v[hit][:, None] * values[f[1]] + w[hit][:, None] * values[f[2]]
    return out, best > -1e8


def paint_of(verts, faces, paint):
    """The mean colour of each face, and its share of skin."""
    spread = np.random.RandomState(0).dirichlet((1, 1, 1), 24)
    c = sample(paint, np.einsum("kj,fjd->fkd", spread, verts[2][faces]).reshape(-1, 2)).reshape(len(faces), 24, 3)
    return c.mean(1), is_skin(c).mean(1)


def is_skin(c):
    return (c[..., 0] > .55) & (c[..., 0] - c[..., 2] > .20) & (c[..., 0] - c[..., 2] < .55) & (c[..., 0] - c[..., 1] > .10)


def weld(pos):
    return np.unique(np.round(pos / 1e-6).astype(np.int64), axis=0, return_inverse=True)[1].ravel()


def part(verts, faces, colour, seeds):
    """Spreads the seeds (a label per face, -1 for none) over the mesh; they meet at the folds and the borders of the paint."""
    index = weld(verts[0])[faces]
    tri = verts[0][faces]
    middle = tri.mean(1)
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    normal /= np.maximum(np.linalg.norm(normal, axis=1), 1e-12)[:, None]
    sides = {}
    for f, tri in enumerate(index):
        for i in range(3):
            sides.setdefault((min(tri[i], tri[i - 1]), max(tri[i], tri[i - 1])), []).append(f)
    near = [[] for _ in faces]
    for pair in sides.values():
        for a in pair:
            for b in pair:
                if a == b: continue
                way = middle[b] - middle[a]
                hollow = max(0., (normal[a] - normal[b]) @ way / max(np.linalg.norm(way), 1e-9) * -1)
                near[a].append((b, hollow + 2. * np.abs(colour[a] - colour[b]).max()))
    result = np.full(len(faces), -1)
    queue = [(0., int(f), int(seeds[f])) for f in np.nonzero(seeds >= 0)[0]]
    heapq.heapify(queue)
    while queue:
        cost, f, label = heapq.heappop(queue)
        if result[f] >= 0: continue
        result[f] = label
        for g, step in near[f]:
            if result[g] < 0: heapq.heappush(queue, (max(cost, step), g, label))
    return result


def biggest(verts, faces):
    lab = labels(weld(verts[0])[faces], len(verts[0]))
    ids, count = np.unique(lab, return_counts=True)
    return compact(verts, faces[lab == ids[count.argmax()]])


def cut_hood(verts, faces, paint):
    colour, skin = paint_of(verts, faces, paint)
    x, y, z = verts[0][faces].mean(1).T
    front = np.interp(np.abs(x), CLOTH[:, 0], CLOTH[:, 1])
    back = np.interp(np.abs(x), CLOTH[:, 0], CLOTH[:, 2])
    edge = back + (front - back) * np.clip((z + .06) / .12, 0, 1)
    seeds = np.full(len(faces), -1)
    seeds[y > edge + .012] = 0
    seeds[y < edge - .012] = 1
    face = (z > .05) & (y > .64)
    seeds[face & (np.hypot(x / .105, (y - .74) / .09) < 1.15)] = -1
    # The eyes are not of the colour of skin, but well inside it.
    seeds[face & ((skin > .9) | (np.hypot(x / .092, (y - .745) / .07) < 1))] = 2
    blue = colour[:, 2] - colour[:, 0] > .1
    mail = (colour.max(1) - colour.min(1) < .1) & (skin < .02)
    seeds[face & (seeds != 2) & (blue | mail)] = 0
    found = part(verts, faces, colour, seeds)
    print("  hood %d, armour %d, face %d faces" % tuple((found == i).sum() for i in range(3)))
    keep = found == 0
    welded = weld(verts[0])[faces]
    for _ in range(3):  # Teeth: single triangles left standing on the edge round the face.
        edges = np.sort(welded[:, [[0, 1], [1, 2], [2, 0]]], 2)
        kept = edges[keep].reshape(-1, 2)
        pairs, count = np.unique(kept, axis=0, return_counts=True)
        open_edges = set(map(tuple, pairs[count == 1]))
        teeth = [i for i in np.flatnonzero(keep & face) if sum(tuple(e) in open_edges for e in edges[i]) > 1]
        print("  teeth", len(teeth))
        keep[teeth] = False
    # One corner of the coif hangs over the brow: level with those beside it.
    verts[0][np.linalg.norm(verts[0] - [-.0451, .8220, .1464], axis=1) < 5e-4, 1] = .8296
    return biggest(verts, faces[keep])


def cut_helmet(verts, faces, neck):
    x, y, z = verts[0].T
    # The rim behind the neck, and a plume behind the shoulders, may hang lower than the cut.
    keep = np.maximum(y - (neck[0] + neck[1] * z), np.minimum(-.10 - z, y - .57))
    keep = np.maximum(keep, np.min([np.hypot(x, z - .03) - .10, y - .60, .03 - z], 0))
    return biggest(*clip(verts, faces, keep))


def bleed(image, known, rounds):
    """Spreads the known texels outwards."""
    known = known.copy()
    for _ in range(rounds):
        total, count = np.zeros_like(image), np.zeros(known.shape + (1,))
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            total += np.roll(image * known[..., None], d, ax)
            count += np.roll(known, d, ax)[..., None]
        grow = ~known & (count[..., 0] > 0)
        if not grow.any(): break
        image[grow] = (total / np.maximum(count, 1))[grow]
        known |= grow
    return known


def main(names):
    for name in names:
        head = HEADS[name]
        print(name)
        verts, faces, paint = load(os.path.join(FOLDER, name, "model.glb"))
        hood = head.get("hood", False)
        v, f = cut_hood(verts, faces, paint) if hood else cut_helmet(verts, faces, head["neck"])
        marks = np.ones((len(v[0]), 3))
        if not hood:
            chin = (v[0][:, 1] < .66) & (v[0][:, 2] > .03) & (np.abs(v[0][:, 0]) < .1)
            marks[chin & is_skin(sample(paint, v[2])), 0] = 0
        uv = pack(v, f)
        maps, inside = raster(uv, f, np.concatenate([v[0], v[2]], 1))
        image = np.zeros((SIZE, SIZE, 3))
        image[inside] = sample(paint, maps[inside][:, 3:5])
        known = inside
        if hood:  # skin painted past the border of the face
            x, y, z = maps[..., 0], maps[..., 1], maps[..., 2]
            red = (image[..., 0] > 1.3 * image[..., 2]) & (image.max(2) < .6) & (np.hypot(x / .125, (y - .745) / .115) < 1)
            spilt = inside & (is_skin(image) | red) & (z > .04) & (y > .62)
            for _ in range(4): spilt |= inside & (np.roll(spilt, 1, 0) | np.roll(spilt, -1, 0) | np.roll(spilt, 1, 1) | np.roll(spilt, -1, 1))
            known = inside & ~spilt
            known = bleed(image, known, 60)
        known = bleed(image, known, GUTTER)
        image[~known] = image[inside].mean(0)
        scale, up, back = head["fit"]
        pos = v[0] * scale + [0, up, back]
        path = os.path.join(FOLDER, name, "head.glb")
        save(path, [pos, v[1], uv], f, marks, image)
        print("  %d faces, %d KB, y %.3f..%.3f x %.3f..%.3f z %.3f..%.3f" % (len(f), os.path.getsize(path) // 1024,
            *np.stack([pos.min(0), pos.max(0)], 1)[[1, 0, 2]].ravel()))


if __name__ == "__main__":
    main(sys.argv[1:] or list(HEADS))
