"""Bake the shaved hair growth region into each v2 face's UVs.

Run with Blender -b -P tools/asset_gen/character_pipeline/build_buzz_scalp.py.
Writes scalp_mask.png and scalp_undercoat.png; the face geometry and UVs stay unchanged.
"""
from pathlib import Path
import bpy
import numpy as np

ROOT = Path(__file__).resolve().parents[3]
RES = 2048


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


for folder in sorted((ROOT / 'assets/characters/v2/face').iterdir()):
    if not (folder / 'model.glb').exists():
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(folder / 'model.glb'))
    obj = max((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: len(o.data.vertices))
    mesh = obj.data
    mesh.calc_loop_triangles()
    co = np.array([tuple(obj.matrix_world @ v.co) for v in mesh.vertices])
    uv = mesh.uv_layers.active.data
    mask = np.zeros((RES, RES), np.float32)
    undercoat = np.zeros_like(mask)
    for tri in mesh.loop_triangles:
        if tri.material_index != 0:
            continue
        uvs = np.array([(uv[i].uv.x * RES, (1 - uv[i].uv.y) * RES) for i in tri.loops])
        x0, y0 = np.maximum(np.floor(uvs.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(uvs.max(0)).astype(int) + 1, RES - 1)
        if x1 < x0 or y1 < y0:
            continue
        (ax, ay), (bx, by), (cx, cy) = uvs
        den = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy)
        if abs(den) < 1e-8:
            continue
        x, y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
        w0 = ((by - cy) * (x - cx) + (cx - bx) * (y - cy)) / den
        w1 = ((cy - ay) * (x - cx) + (ax - cx) * (y - cy)) / den
        w2 = 1 - w0 - w1
        p = w0[..., None] * co[tri.vertices[0]] + w1[..., None] * co[tri.vertices[1]] + w2[..., None] * co[tri.vertices[2]]
        angle = np.arctan2(np.abs(p[..., 0]), -(p[..., 1] - .02))
        # Keep the forehead high, but take the temple down to the sideburn and
        # continue behind the ear into the nape rather than leaving a bare band.
        line = .958 - .045 * smooth(.35, 1.45, angle) - .014 * smooth(1.6, 2.85, angle)
        line -= .0015 * np.exp(-(p[..., 0] / .009) ** 2) * (1 - smooth(.2, .7, angle))
        # A continuous arch above each ear, sampled per texel instead of deleting
        # whole triangles (which leaves angular notches around the ear root).
        ear_arch = .903 + .034 * np.sqrt(np.maximum(0, 1 - ((p[..., 1] - .031) / .024) ** 2))
        side = smooth(.030, .045, np.abs(p[..., 0]))
        line = np.maximum(line, line + np.maximum(ear_arch - line, 0) * side)
        value = smooth(-.0006, .0006, p[..., 2] - line)
        inside = (w0 >= -.006) & (w1 >= -.006) & (w2 >= -.006)
        tile = mask[y0:y1 + 1, x0:x1 + 1]
        np.maximum(tile, np.where(inside, value, 0), out=tile)
        # Hair parts have their own bangs and hairline. Keep their underpaint
        # behind the forehead, including when the bangs are moved or made smaller.
        coat = value * smooth(.0, .008, p[..., 1])
        tile = undercoat[y0:y1 + 1, x0:x1 + 1]
        np.maximum(tile, np.where(inside, coat, 0), out=tile)
    # Pad UV seams by two texels; no face/ear region has a value to pad outwards.
    for name, layer in [('scalp_mask', mask), ('scalp_undercoat', undercoat)]:
        for _ in range(2):
            pad = np.pad(layer, 1)
            layer = np.maximum.reduce([pad[dy:dy+RES, dx:dx+RES] for dy in range(3) for dx in range(3)])
        rgba = np.ones((RES, RES, 4), np.float32)
        rgba[..., :3] = layer[::-1, :, None]
        image = bpy.data.images.new(name, width=RES, height=RES, alpha=True)
        image.pixels.foreach_set(rgba.ravel())
        image.filepath_raw = str(folder / (name + '.png'))
        image.file_format = 'PNG'
        image.save()
        print('SCALP', folder.name, name, 'texels', int((layer > .5).sum()))
