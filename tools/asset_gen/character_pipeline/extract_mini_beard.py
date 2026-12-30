"""Extract the beards from the Tripo models in mini head rest coordinates.

Usage: python extract_mini_beard.py [id ...]   (all of them by default)

0001 is a bust with a head of its own size; it has its own cut and fit.
The others are whole characters on nearly the same head as the base: the beard is the painted dark piece
around the upper lip, cut along the edge of the paint, with one fit of the whole beard.
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from extract_mini_hair import accessor, adjacency, components, hair_share, read_glb, split, write_glb

FOLDER = Path(__file__).resolve().parents[3] / "assets/characters/tripo/beard"
# Scale, then offset, of the whole beard from its source head to the base heads.
FITS = {
    "0002": (1., (0., 0., .004)),  # handlebar moustache
    "0003": (1.04, (0., -.028, -.009)),  # full beard
    "0004": (1., (0., 0., 0.)),  # long hermit's beard
}
SIDEBURNS = .014  # how far those of 0001 move forward, to where 0003 has them
DARK = 135  # the brightest channel of the painted hair stays below this, that of the shaded skin above
SPECK = 1e-3  # area of the pale patches closed inside a beard


def jaw_distance(path, centre, rays):
    """First intersection from inside the head, in mini rest coordinates."""
    doc, blob = read_glb(path)
    prim = doc["meshes"][0]["primitives"][0]
    vertices = accessor(doc, blob, prim["attributes"]["POSITION"])
    triangles = vertices[accessor(doc, blob, prim["indices"]).reshape(-1, 3)]
    triangles = triangles[(triangles[:, :, 1].max(1) > .54) &
                          (triangles[:, :, 1].min(1) < .83)]
    # Moller-Trumbore with a shared origin.
    a, b, c = triangles.transpose(1, 0, 2)
    e, f, offset = b - a, c - a, centre - a
    normal = np.cross(e, f)
    numerator = (normal * offset).sum(1)
    distances = []
    for ray in rays:
        det = normal @ -ray
        det[abs(det) < 1e-12] = np.nan
        u = (np.cross(f, offset) @ ray) / det
        v = (np.cross(offset, e) @ ray) / det
        t = numerator / det
        hits = t[(u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0)]
        distances.append(hits.min(initial=np.inf))
    return np.array(distances)


def seat_chin(points, faces, base):
    """Sink the cut edge under the mouth just below the skin of both base heads.

    Only this edge is fitted, and the rings next to it follow with a fading share.
    The moustache, the cheek line and the hanging strands stay as Tripo made them.
    """
    p, index = np.unique(points[faces].reshape(-1, 3).round(6), axis=0, return_inverse=True)
    tri = index.reshape(-1, 3)
    edges = np.stack((tri, tri[:, [1, 2, 0]]), axis=2).reshape(-1, 2)
    edges, counts = np.unique(np.sort(edges, axis=1), axis=0, return_counts=True)
    rim = np.unique(edges[counts == 1])
    x, y, z = p[rim].T
    # The opening of the mouth and the top of the moustache.
    rim = rim[((z > .095) & (y > .67) & (abs(x) < .07))]
    centre = np.array([0., .715, .025])
    rays = p[rim] - centre
    radius = np.linalg.norm(rays, axis=1)
    rays /= radius[:, None]
    skin = np.minimum.reduce([jaw_distance(base / sex / "model.glb", centre, rays)
                              for sex in ("mini_male", "mini_female")])
    if not np.isfinite(skin).all():
        raise ValueError("Unmatched beard boundary")
    # Fade out at the corners of the mouth: a moustache edge is held in place.
    share = np.clip((.704 - p[rim, 1]) / .008, 0., 1.)
    target = rays * (share * np.minimum(0., skin - .0015 - radius))[:, None]
    print("chin edge: %d vertices, moved up to %.4f" % ((share > 0).sum(), np.linalg.norm(target, axis=1).max()))
    src, dst = np.vstack((edges, edges[:, ::-1])).T
    degree = np.bincount(src)[:, None]
    delta = np.zeros_like(p)
    for _ in range(50):
        delta[rim] = target
        total = np.zeros_like(p)
        np.add.at(total, src, delta[dst])
        delta = .94 * total / degree
    delta[rim] = target
    points[faces] = (p + delta)[tri]
    return points


def seat_sideburns(points):
    """Bring the sideburns in front of the ears, below those of the hair: the source wears them further back.

    They move as they are. The shift fades out down the jaw, and before the cheek line reaches the moustache.
    """
    def fade(value, low, high):
        t = np.clip((value - low) / (high - low), 0., 1.)
        return t * t * (3. - 2. * t)

    _, y, z = points.T
    share = fade(y, .672, .742) * (1. - fade(z, .045, .095))
    return points + np.outer(share, [0., 0., SIDEBURNS])


def smooth_normals(points, faces):
    """Vertex normals shared across the UV seams."""
    p, index = np.unique(points[faces].reshape(-1, 3).round(6), axis=0, return_inverse=True)
    tri = index.reshape(-1, 3)
    a, b, c = p[tri].transpose(1, 0, 2)
    normals = np.zeros_like(p)
    for corner in tri.T:
        np.add.at(normals, corner, np.cross(b - a, c - a))
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-8)
    result = np.zeros_like(points)
    result[faces] = normals[tri]
    return result


def load(folder):
    doc, blob = read_glb(folder / "model.glb")
    primitive = doc["meshes"][0]["primitives"][0]
    points, normals, uv = (accessor(doc, blob, primitive["attributes"][key])
                           for key in ("POSITION", "NORMAL", "TEXCOORD_0"))
    faces = accessor(doc, blob, primitive["indices"]).reshape(-1, 3)
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")
    return points, normals, uv, faces, image


def save(folder, points, normals, uv, faces, image):
    atlas = io.BytesIO()
    image.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
    image.save(atlas, "JPEG", quality=90)
    write_glb(folder / "beard.glb", points, normals, uv, faces, atlas.getvalue())


def extract_bust(folder):
    points, _, uv, faces, image = load(folder)

    # Follow the dark paint from the moustache up to the sideburns.
    # A depth envelope behind the jaw excludes the shirt and neck.
    col, row = ((uv[faces].mean(1) % 1) * image.size).astype(int).T
    x, y, z = points[faces].mean(1).T
    back = np.interp(y, [.18, .26, .31, .44, .50, .65], [.115, .054, .001, -.07, -.043, -.04])
    keep = (np.asarray(image)[row, col, 1] < 133) & (z > back) & (y > .18)
    keep &= (y < .53) | ((abs(x) > .205) & (y < .64) & (z < .09))
    keep &= (y > .27) | (abs(x) < .16) | (z > .08)
    labels, _ = components(keep, adjacency(points, faces))
    beard = faces[labels == np.bincount(labels[keep]).argmax()]
    print(len(beard), "triangles")

    # One fit of the whole beard, matching the ears, nose and mouth of the source to the base heads.
    # The base heads are slightly wider: x keeps the sideburns and the cheek line above their skin.
    points = points * [.525, .47, .46] + [0, .48, .023]
    points = seat_sideburns(seat_chin(points, beard, FOLDER.parent / "base"))
    normals = smooth_normals(points, beard)
    save(folder, points, normals, uv, beard, image)


def extract_painted(folder):
    points, normals, uv, faces, image = load(folder)
    # Dark and pale only, in colours that hair_share tells apart.
    dark = np.asarray(image).max(2, keepdims=True) < DARK
    paint = np.where(dark, np.uint8([255, 128, 0]), np.uint8([128, 128, 128]))
    head = [((-.2, .5, -.1), (.2, .83, .25))]
    limits = {"saturation": .5, "hue": .01, "painted": head}
    # Split the faces that the edge of the paint crosses, so that the cut can follow it.
    points, normals, uv, faces = split(points, normals, uv, faces.astype(int), paint, limits)
    centre = points[faces].mean(1)
    keep = (hair_share(uv[faces], paint, limits, centre) > .5) & (centre[:, 1] > .5)
    labels, count = components(keep, adjacency(points, faces))
    # The piece on the upper lip: the shirt, the lashes and the brows are others.
    lip = keep & (abs(centre[:, 0]) < .03) & (abs(centre[:, 1] - .715) < .02) & (centre[:, 2] > .12)
    beard = labels == np.bincount(labels[lip]).argmax()
    # Close the pale specks inside it, such as highlights. The opening of the mouth is far larger.
    rest, count = components(~beard, adjacency(points, faces))
    a, b, c = points[faces].transpose(1, 0, 2)
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    area = np.bincount(rest[~beard], area[~beard], count)
    print("holes, mm2:", (np.sort(area)[::-1][1:9] * 1e6).round(1))
    beard |= (area < SPECK)[rest] & ~beard
    print(folder.name, beard.sum(), "triangles")
    scale, offset = FITS[folder.name]
    save(folder, points * scale + offset, normals, uv, faces[beard], image)


def main(names):
    for name in names or ["0001", *FITS]:
        (extract_bust if name == "0001" else extract_painted)(FOLDER / name)


if __name__ == "__main__":
    main(sys.argv[1:])
