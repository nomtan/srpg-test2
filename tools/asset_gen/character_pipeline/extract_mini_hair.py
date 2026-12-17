"""Cut the hair out of a Tripo mini character whose hair, head and body are one connected mesh.

Usage: python extract_mini_hair.py <model.glb> <hair.glb>

Faces are only selected, and those on the hairline at the nape, ears and right temple are cut along a smooth contour:
no vertex moves and no surface is added. The hair keeps the coordinates of the whole character (feet at y 0), so its placement in mini_editor.gd is a fit from the source head to the base head.
A face is hair by the colour of its texels. Highlights on the strands are as pale as skin, but they are
islands: only pale faces joined to the body through other pale faces are removed.
The region limits below were measured on mini-ponytail; check them for another source.
"""
import io
import json
import struct
import sys

import numpy as np
from PIL import Image

NECK_TOP = .662  # the shaded neck is as saturated as hair: below this, near the axis, nothing is hair
NECK_RADIUS = .075
NECK_Z = .015
# Reddish shaded skin behind the side locks: the underside of the jaw, and the inside of the ears.
JAW = ((-.001, .60, -.004), (.10, .70, .043))  # |x|, y, z
EAR = ((.10, .69, -.003), (.132, .757, .036))
# On the right side only: the brow joined to the fringe, and shaded skin of the temple beside the side lock.
BROW_END = ((-.092, .779, .12), (-.076, .7905, .155))  # a strand of the fringe hangs just in front
BROW = ((-.076, .779, .12), (-.0575, .7905, .17))
TEMPLE = ((-.112, .73, .09), (-.098, .803, .133))  # only faces turned outwards: the lock turns inwards
TEMPLE_LINE = ((-.125, .715, .08), (-.09, .825, .142))  # the cut is smoothed here too
LOCK_RIM = ((-.125, .745, .09), (-.09, .794, .133))  # the inner rim of that lock ends at this x
LOCK_RIM_X = -.1055
HAIRLINE = (.775, .04)  # below this y and behind this z the cut is smoothed
SMOOTHING = 8
CHEST = .60  # no strand reaches below this
ATLAS = 2048


def read_glb(path):
    data = open(path, "rb").read()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def accessor(doc, blob, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    kind = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(blob, kind, a["count"] * width, start).reshape(-1, width)


def hair_share(uv, image):
    """Share of the texels sampled on each face that have the colour of hair."""
    steps = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) + 1 / 3
    at = np.einsum("sk,nkd->nsd", steps / steps.sum(1, keepdims=True), uv) % 1.
    h, w = image.shape[:2]
    rgb = image[(at[..., 1] * h).astype(int) % h, (at[..., 0] * w).astype(int) % w] / 255.
    high, low = rgb.max(2), rgb.min(2)
    chroma = np.maximum(high - low, 1e-5)
    hue = (rgb[..., 1] - rgb[..., 2]) / chroma / 6.
    return ((chroma / np.maximum(high, 1e-5) > .5) & (hue > .035) & (high > .2)).mean(1)


def components(mask, neighbours):
    label = np.full(len(mask), -1)
    count = 0
    for seed in np.flatnonzero(mask):
        if label[seed] >= 0:
            continue
        label[seed] = count
        stack = [seed]
        while stack:
            for other in neighbours[stack.pop()]:
                if mask[other] and label[other] < 0:
                    label[other] = count
                    stack.append(other)
        count += 1
    return label, count


def adjacency(points, faces):
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    edges = {}
    for i, face in enumerate(weld.ravel()[faces]):
        for a, b in zip(face, np.roll(face, -1)):
            edges.setdefault((min(a, b), max(a, b)), []).append(i)
    neighbours = [[] for _ in faces]
    for shared in edges.values():
        for i in shared:
            neighbours[i] += [j for j in shared if j != i]
    return neighbours


def select(points, faces, share):
    neighbours = adjacency(points, faces)
    centre = points[faces].mean(1)
    neck = (centre[:, 1] < NECK_TOP) & (np.hypot(centre[:, 0], centre[:, 2] - NECK_Z) < NECK_RADIUS)
    body = neck | (centre[:, 1] < CHEST)
    sided = np.column_stack((np.abs(centre[:, 0]), centre[:, 1:]))
    for at, (low, high) in ((sided, JAW), (sided, EAR), (centre, BROW_END), (centre, BROW)):
        body |= ((at > low) & (at < high)).all(1)
    a, b, c = points[faces].transpose(1, 0, 2)
    outwards = np.cross(b - a, c - a)[:, 0] < 0
    body |= ((centre > TEMPLE[0]) & (centre < TEMPLE[1])).all(1) & outwards
    pale = (share < .5) | body
    label, _ = components(pale, neighbours)
    hair = ~np.isin(label, np.unique(label[body]))
    # Even out the cut: a face follows its neighbours when they all disagree with it.
    for _ in range(3):
        votes = np.array([hair[n].mean() if n else 0. for n in neighbours])
        hair = np.where(votes > .6, True, np.where(votes < .4, False, hair)) & ~body
    label, count = components(hair, neighbours)
    sizes = np.bincount(label[hair], minlength=count)
    print("pieces", sorted(sizes.tolist(), reverse=True)[:8])
    return label == sizes.argmax()


def trim(points, normals, uv, faces, keep):
    """Keep the chosen faces, following the smoothed outline of the choice along the hairline."""
    count = len(points)
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    corners = weld.ravel()[faces]
    size = corners.max() + 1
    field = np.bincount(corners.ravel(), np.repeat(keep, 3).astype(float), size) / np.bincount(corners.ravel(), minlength=size)
    pairs = np.unique(np.sort(np.vstack([corners[:, [i, (i + 1) % 3]] for i in range(3)]), 1), axis=0)
    a, b = np.vstack((pairs, pairs[:, ::-1])).T
    for _ in range(SMOOTHING):
        field = .5 * field + .5 * np.bincount(a, field[b], size) / np.bincount(a, minlength=size)
    value = field[weld.ravel()] - .5
    rim = ((points > LOCK_RIM[0]) & (points < LOCK_RIM[1])).all(1)
    value[rim] = np.minimum(value[rim], (LOCK_RIM_X - points[rim, 0]) * 100)
    line = ((points[faces][..., 1] < HAIRLINE[0]) & (points[faces][..., 2] < HAIRLINE[1])).all(1)
    line |= ((points[faces] > TEMPLE_LINE[0]) & (points[faces] < TEMPLE_LINE[1])).all((1, 2))
    data = [np.hstack((points, normals, uv)).astype(float)]
    made = {}
    out = [tuple(f) for f in faces[keep & ~line]]
    for face in faces[line & (value[faces] > 0).any(1)]:
        ring = []
        for i, j in zip(face, np.roll(face, -1)):
            if value[i] > 0:
                ring.append(i)
            if (value[i] > 0) != (value[j] > 0):
                edge = (min(i, j), max(i, j))
                if edge not in made:
                    t = value[edge[0]] / (value[edge[0]] - value[edge[1]])
                    made[edge] = count + len(data) - 1
                    data.append(data[0][edge[0]] * (1 - t) + data[0][edge[1]] * t)
                ring.append(made[edge])
        out += [(ring[0], ring[k], ring[k + 1]) for k in range(1, len(ring) - 1)]
    data = np.vstack(data)
    out = np.array(out)
    # Small loose flakes may be left next to the line.
    label, number = components(np.ones(len(out), bool), adjacency(data[:, :3], out))
    return data[:, :3], data[:, 3:6], data[:, 6:], out[label == np.bincount(label, minlength=number).argmax()]


def write_glb(path, points, normals, uv, faces, jpeg):
    used, index = np.unique(faces, return_inverse=True)
    arrays = [points[used].astype("<f4"), normals[used].astype("<f4"), uv[used].astype("<f4"), index.ravel().astype("<u4")]
    blob = b""
    views = []
    for chunk in [a.tobytes() for a in arrays] + [jpeg]:
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(chunk)})
        blob += chunk + b"\0" * (-len(chunk) % 4)
    accessors = [{"bufferView": i, "componentType": 5125 if i == 3 else 5126, "count": len(a),
                  "type": ["VEC3", "VEC3", "VEC2", "SCALAR"][i]} for i, a in enumerate(arrays)]
    accessors[0].update(min=arrays[0].min(0).tolist(), max=arrays[0].max(0).tolist())
    doc = {
        "asset": {"version": "2.0", "generator": "extract_mini_hair.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "hair", "mesh": 0}],
        "meshes": [{"name": "hair", "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{"name": "hair", "pbrMetallicRoughness": {
            "baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": .9}}],
        "textures": [{"source": 0}],
        "images": [{"name": "basecolor", "mimeType": "image/jpeg", "bufferView": 4}],
        "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
    }
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        out.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def main(source, target):
    doc, blob = read_glb(source)
    primitive = doc["meshes"][0]["primitives"][0]
    points, normals, uv = (accessor(doc, blob, primitive["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
    faces = accessor(doc, blob, primitive["indices"]).reshape(-1, 3).astype(int)
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")
    keep = select(points, faces, hair_share(uv[faces], np.asarray(image)))
    jpeg = io.BytesIO()
    image.resize((ATLAS, ATLAS), Image.Resampling.LANCZOS).save(jpeg, "JPEG", quality=90)
    points, normals, uv, hair = trim(points, normals, uv, faces, keep)
    write_glb(target, points, normals, uv, hair, jpeg.getvalue())
    print("faces", len(hair), "of", len(faces))


if __name__ == "__main__":
    main(*sys.argv[1:3])
