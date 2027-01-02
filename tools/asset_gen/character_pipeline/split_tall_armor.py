"""Split the armours of 長身-male from the heads they were made with, in one mesh with them.

Usage: python split_tall_armor.py [folder ...]      (default: all of ARMORS)

Reads assets/characters/tripo/armor/<folder>/model.glb, which is never changed, and writes armor.glb beside it: the same
mesh, in the same place and with the same atlas, without the head, the neck and what is left of their skin in the collar.
scripts/character_edit/orc_body.gd puts the head of the body itself in there.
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


def is_head(corners, paint):
    """Which of SPOTS on a triangle, rows of position, normal and uv, are head and not armour."""
    at = SPOTS @ corners
    x, y, z = np.abs(at[:, 0]), at[:, 1], at[:, 2]
    high, wide = paint.shape[:2]
    c = paint[(at[:, 7] * high).astype(int) % high, (at[:, 6] * wide).astype(int) % wide] / 255.
    r, g, b = c.T
    skin = (r > .60) & (r - g > .10) & (r - b > .22 * r)
    line = (x < JAW_WIDE) & (y > JAW_LOW) & (r > .30) & (r > 1.35 * g)
    return (y > LOW) & (x < WIDE) & ((y > RIM - FALL * z) | skin | line)


def split(rows, faces, paint):
    kept, cut = [], []
    for face in faces:
        corners = rows[face]
        if corners[:, 1].max() < LOW or np.abs(corners[:, 0]).min() > WIDE:
            kept.append(face)
            continue
        todo, whole, parts = [corners], True, []
        while todo:
            three = todo.pop()
            head = is_head(three, paint)
            edges = np.linalg.norm(three[:, :3] - np.roll(three[:, :3], -1, 0), axis=1)
            if head.all() or edges.max() < FINEST and head.mean() > .5:
                whole = False
            elif not head.any() or edges.max() < FINEST:
                parts.append(three)
            else:  # halved across its longest edge
                k = edges.argmax()
                a, b, c = three[k], three[(k + 1) % 3], three[(k + 2) % 3]
                todo += [np.array([a, (a + b) / 2, c]), np.array([(a + b) / 2, b, c])]
        if whole: kept.append(face)
        else: cut += parts
    return np.array(kept), np.array(cut).reshape(-1, 8)


def main(names):
    for name in names:
        doc, blob = read(os.path.join(FOLDER, name, "model.glb"))
        shape = doc["meshes"][0]["primitives"][0]
        rows = np.hstack([accessor(doc, blob, shape["attributes"][key]) for key in ("POSITION", "NORMAL", "TEXCOORD_0")]).astype(float)
        faces = accessor(doc, blob, shape["indices"]).reshape(-1, 3).astype(int)
        paint = np.asarray(Image.open(io.BytesIO(view(doc, blob, doc["images"][0]["bufferView"]))).convert("RGB")).astype(float)
        kept, cut = split(rows, faces, paint)
        every = np.vstack([rows[kept.ravel()], cut]).astype("<f4")
        every, indices = np.unique(every, axis=0, return_inverse=True)
        normal = every[:, 3:6]
        normal /= np.maximum(np.linalg.norm(normal, axis=1), 1e-9)[:, None]
        # A plain file of the one mesh, with the pictures as they were.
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
        for image in doc["images"]: image["bufferView"] = add(view(doc, blob, image["bufferView"]))
        doc["meshes"] = [{"name": "armor", "primitives": [{"attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": shape["material"]}]}]
        doc.update(accessors=accessors, bufferViews=views, buffers=[{"byteLength": len(out)}])
        text = json.dumps(doc, separators=(",", ":")).encode()
        text += b" " * (-len(text) % 4)
        path = os.path.join(FOLDER, name, "armor.glb")
        with open(path, "wb") as file:
            file.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(out)) + struct.pack("<I4s", len(text), b"JSON") + text + struct.pack("<I4s", len(out), b"BIN\0") + out)
        print("%s: %d of %d faces whole, %d along the cut, %d KB, top %.3f" % (name, len(kept), len(faces), len(cut) // 3, os.path.getsize(path) // 1024, every[:, 1].max()))


if __name__ == "__main__":
    main(sys.argv[1:] or ARMORS)
