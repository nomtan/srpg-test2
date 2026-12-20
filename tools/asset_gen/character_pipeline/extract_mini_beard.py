"""Extract the connected beard from Tripo 0001 in mini head rest coordinates."""
import io
from pathlib import Path

import numpy as np
from PIL import Image

from extract_mini_hair import accessor, adjacency, components, read_glb, write_glb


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
    The moustache, the sideburns, the cheek line and the hanging strands stay as Tripo made them.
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


def main():
    folder = Path(__file__).resolve().parents[3] / "assets/characters/tripo/beard/0001"
    doc, blob = read_glb(folder / "model.glb")
    primitive = doc["meshes"][0]["primitives"][0]
    points, uv = (accessor(doc, blob, primitive["attributes"][key])
                           for key in ("POSITION", "TEXCOORD_0"))
    faces = accessor(doc, blob, primitive["indices"]).reshape(-1, 3)
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")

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
    points = seat_chin(points, beard, folder.parents[1] / "base")
    normals = smooth_normals(points, beard)
    atlas = io.BytesIO()
    image.thumbnail((1024, 1024), Image.Resampling.LANCZOS)
    image.save(atlas, "JPEG", quality=90)
    write_glb(folder / "beard.glb", points, normals, uv, beard, atlas.getvalue())


if __name__ == "__main__":
    main()
