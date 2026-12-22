"""Bakes the tileable data textures of the open field's cel-shaded water and cliffs.

    python tools/bake_toon_nature_textures.py [water_cells] [water_flow] [rock_facets]

Writes assets/terrain/toon/: every channel is a smooth field the shaders cut hard cel edges
out of, so shapes stay crisp up close and melt away through the mipmaps far off.
  water_cells.png  R, G = two rounded cell nets (1 on a border), B = soft noise, A = bubbles
  water_flow.png   R = fine falling fibres, G = broad strands, B = foam clumps (V = the flow)
  rock_facets.png  RG = chiselled facet normal, B = painted tone, A = ink cracks < 0.5 < lit edges
"""
import sys
from multiprocessing import Process
from pathlib import Path
import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets/terrain/toon"
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/terrain/toon/%s"

[params]

compress/mode=0
compress/high_quality=false
compress/normal_map=2
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=false
process/premult_alpha=false
detect_3d/compress_to=0
"""


def perlin(size, fx, fy, rng):
    """Tileable gradient noise with fx x fy cells, about -0.7..0.7."""
    angle = rng.random((fy, fx)) * 2 * np.pi
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    x, y = x * fx, y * fy
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    u, v = x - ix, y - iy

    def corner(dx, dy):
        a = angle[(iy + dy) % fy, (ix + dx) % fx]
        return np.cos(a) * (u - dx) + np.sin(a) * (v - dy)

    s = u * u * u * (u * (u * 6 - 15) + 10)
    t = v * v * v * (v * (v * 6 - 15) + 10)
    top = corner(0, 0) * (1 - s) + corner(1, 0) * s
    low = corner(0, 1) * (1 - s) + corner(1, 1) * s
    return top * (1 - t) + low * t


def fbm(size, fx, fy, rng, octaves=3, gain=0.5):
    total = np.zeros((size, size), np.float32)
    for o in range(octaves):
        total += perlin(size, fx << o, fy << o, rng) * gain ** o
    return total


def unit(a, lo=0.5, hi=99.5):
    a0, a1 = np.percentile(a, [lo, hi])
    return np.clip((a - a0) / (a1 - a0), 0, 1)


def voronoi(size, nx, ny, rng, warp=0.0, jitter=0.85):
    """Tileable jittered cells: nearest and second distances (in cells), nearest cell id and
    the offset from its point."""
    pts = 0.5 + (rng.random((ny, nx, 2)) - 0.5) * jitter
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    x = x * nx + warp * perlin(size, nx, ny, rng) * 1.6
    y = y * ny + warp * perlin(size, nx, ny, rng) * 1.6
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1 = np.full((size, size), 9.0, np.float32)
    f2 = f1.copy()
    cell = np.zeros((size, size), int)
    ox, oy = np.zeros_like(f1), np.zeros_like(f1)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            cx, cy = (ix + dx) % nx, (iy + dy) % ny
            rx = x - (ix + dx + pts[cy, cx, 0])
            ry = y - (iy + dy + pts[cy, cx, 1])
            d = np.hypot(rx, ry)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            f1 = np.where(near, d, f1)
            cell = np.where(near, cy * nx + cx, cell)
            ox, oy = np.where(near, rx, ox), np.where(near, ry, oy)
    return f1, f2, cell, ox, oy


def blur(a, sigma):
    """Wrapping gaussian blur."""
    r = int(np.ceil(sigma * 3))
    kernel = np.exp(-np.arange(-r, r + 1) ** 2 / (2 * sigma ** 2))
    kernel = (kernel / kernel.sum()).astype(np.float32)
    a = np.asarray(a, np.float32)
    for axis in (0, 1):
        a = sum(w * np.roll(a, i - r, axis) for i, w in enumerate(kernel))
    return a


def save(name, *channels):
    data = np.stack([np.clip(c, 0, 1) * 255 + 0.5 for c in channels], -1).astype(np.uint8)
    Image.fromarray(data, {3: "RGB", 4: "RGBA"}[len(channels)]).save(OUT / name)
    target = OUT / (name + ".import")
    if not target.exists():
        target.write_text(IMPORT % name, encoding="utf-8")


def water_cells(size=1024):
    rng = np.random.default_rng(11)
    nets = []
    for n in (9, 8):
        f1, f2, *_ = voronoi(size, n, n, rng, warp=0.55)
        # The blur rounds the corners where borders meet, so the net reads as brushed loops.
        nets.append(1 - unit(blur(np.minimum(f2 - f1, 0.75), 5.0), 0.1, 99))
    soft = unit(fbm(size, 5, 5, rng, 3))
    f1, _, cell, *_ = voronoi(size, 26, 26, rng, warp=0.25, jitter=0.7)
    radius = rng.random(26 * 26)[cell] * 0.35 + 0.35
    save("water_cells.png", nets[0], nets[1], soft, 1 - np.clip(blur(f1 / radius, 0.8) * 0.5, 0, 1))


def water_flow(size=1024):
    rng = np.random.default_rng(23)
    fibre = unit(perlin(size, 34, 2, rng) + 0.55 * perlin(size, 71, 5, rng) + 0.25 * perlin(size, 13, 3, rng))
    strand = unit(perlin(size, 9, 1, rng) + 0.5 * perlin(size, 19, 2, rng))
    f1, f2, *_ = voronoi(size, 14, 10, rng, warp=0.5)
    save("water_flow.png", fibre, strand, unit(blur(0.9 - f1, 3) + 0.35 * fbm(size, 10, 7, rng, 2)))


def stones(size, nx, ny, planes, rng, warp, steep):
    """Cells of cut stone: each the lower hull of `planes` random planes, so its faces are
    flat and meet in straight ridges. Heights in cells, and the distance to the border."""
    f1, f2, cell, ox, oy = voronoi(size, nx, ny, rng, warp=warp, jitter=0.9)
    n = nx * ny
    height = np.full((size, size), 9.0, np.float32)
    for k in range(planes):
        angle = (k + rng.random(n) * 0.9) * 2 * np.pi / planes
        slope = rng.uniform(0.35, 1.0, n) * steep
        offset = rng.uniform(0.10, 0.42, n) * steep
        plane = offset[cell] - (np.cos(angle) * slope)[cell] * ox - (np.sin(angle) * slope)[cell] * oy
        height = np.minimum(height, plane)
    # A gently tipped front face caps the hull.
    tip = rng.normal(0, 0.10, (2, n))
    height = np.minimum(height, 0.10 * steep + tip[0][cell] * ox + tip[1][cell] * oy)
    return height + (rng.random(n)[cell] - 0.5) * 0.25 * steep, f2 - f1


def rock_facets(size=1024):
    rng = np.random.default_rng(7)
    # Tall slabs, then the blocks they are split into (only in places).
    slabs, slab_edge = stones(size, 5, 3, 7, rng, 0.12, 0.9)
    blocks, block_edge = stones(size, 11, 9, 5, rng, 0.10, 0.55)
    share = unit(blur(unit(fbm(size, 4, 4, rng, 2)), 6))
    split = np.clip((share - 0.42) * 4, 0, 1)
    height = blur(slabs * 0.2 + blocks * 0.09 * split, 1.0)
    k = size / 2 * 0.95
    gx = blur((np.roll(height, -1, 1) - np.roll(height, 1, 1)) * k, 1.0)
    gy = blur((np.roll(height, -1, 0) - np.roll(height, 1, 0)) * k, 1.0)
    limit = np.maximum(1.0, np.hypot(gx, gy) / 1.5)
    gx, gy = gx / limit, gy / limit
    nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1)
    normal_x, normal_y = -gx * nz, -gy * nz
    # Painted tone: faces turned up and left are light, with a dry-brush grain.
    grain = unit(perlin(size, 9, 40, rng) + 0.6 * perlin(size, 24, 90, rng))
    tone = unit(-normal_y * 0.8 - normal_x * 0.4 + 0.10 * grain + 0.25 * share, 1, 99)
    # Worn light edges along the ridges, ink in the joints; both taper like brush strokes.
    stroke = unit(fbm(size, 9, 9, rng, 2))
    ridge = height - blur(height, 5)
    light = np.clip(ridge * 170 - 0.30, 0, 1) * np.clip(stroke * 1.8 - 0.35, 0, 1)
    joint = np.clip(1.15 - slab_edge / (0.015 + 0.06 * stroke), 0, 1) * np.clip(stroke * 2.4 - 0.45, 0, 1)
    joint = np.maximum(joint, np.clip(1.1 - block_edge / (0.02 + 0.05 * stroke), 0, 1) * split * 0.7 * (stroke > 0.35))
    line = blur(0.5 + 0.5 * light * (1 - joint) - 0.5 * joint, 0.8)
    save("rock_facets.png", normal_x * 0.5 + 0.5, normal_y * 0.5 + 0.5, tone, line)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    bakes = {"water_cells": water_cells, "water_flow": water_flow, "rock_facets": rock_facets}
    jobs = [Process(target=bakes[name]) for name in sys.argv[1:] or bakes]
    for job in jobs:
        job.start()
    for job in jobs:
        job.join()
    sys.exit(any(job.exitcode for job in jobs))
