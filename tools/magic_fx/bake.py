"""Bakes the textures of the staff's spells into assets/fx/magic (scripts/magic/magic_fx*.gd use them).

    python3 tools/magic_fx/bake.py [--work DIR] [--only gas,splash,noise,ground,rock,emblems]

gas     blast / flame / puff: 3D gas simulations (fluid.c, needs gcc) as 8 x 8 flipbooks.
        R light on the smoke, G heat, B soft light, A opacity.
splash  a water crown thrown up by some 78,000 ballistic droplets, 8 x 6. R sheen, G thickness, A opacity.
noise   tiling 512 px. R fbm, G ridged fbm, B cells, A cell edges.
ground  R cracks, G magic circle, B the circle's halo, A crack halo.
rock    tiling height-derived normal (RG), albedo (B) and cavity (A).
emblems 4 x 4 signs of the support spells as distance fields (0.5 at the edge). R the shape, G what is engraved in it.
Needs numpy, scipy, opencv and cairocffi. Everything is made here: no third-party artwork.
"""
import argparse, math, os, subprocess
import cv2
import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "fx", "magic")
GRID, CELL = 144, 256
rng = np.random.default_rng(7)


def save(name, rgba):
    data = (np.clip(rgba, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(os.path.join(OUT, name + ".png"), cv2.cvtColor(data, cv2.COLOR_RGBA2BGRA))


def sheet(frames, columns):
    rows = [np.hstack(frames[i:i + columns]) for i in range(0, len(frames), columns)]
    return np.vstack(rows)


def gas(work):
    binary = os.path.join(work, "fluid")
    subprocess.run(["gcc", "-O3", "-march=native", "-ffast-math", "-fopenmp", os.path.join(HERE, "fluid.c"), "-o", binary, "-lm"], check=True)
    for kind, size in (("blast", 256), ("flame", 256), ("puff", 192)):
        raw = os.path.join(work, kind + ".raw")
        if not os.path.exists(raw):
            subprocess.run([binary, kind, str(GRID), str(CELL), raw], check=True)
        take = np.fromfile(raw, np.float32).reshape(-1, CELL, CELL, 4)
        if kind == "flame":
            # The last frames melt into the ones before the first, so the fire burns on without a seam.
            over = len(take) - 64
            for i in range(over):
                k = (i + 1) / (over + 1)
                take[64 + i] = take[64 + i] * (1 - k) + take[i] * k
            take = take[over:]
        frames = []
        for frame in take[:64]:
            frame = cv2.GaussianBlur(frame, (0, 0), 0.8)
            if size != CELL:
                frame = cv2.resize(frame, (size, size), interpolation=cv2.INTER_AREA)
            # Heat spans a wide range: its square root keeps the embers. 3.24 is the hottest the shader decodes.
            frame[..., 1] = np.sqrt(np.clip(frame[..., 1], 0, None)) / 1.8
            frames.append(frame)
        save(kind, sheet(frames, 8))


def splash():
    """A crown of strands and a jet in the middle, seen a little from above."""
    size, frames, scale = 256, 48, 2
    px = size * scale
    strands, each = 300, 260
    angle = np.sort(rng.uniform(0, 2 * math.pi, strands))
    # Strands crowd into the crown's points.
    angle += 0.075 * np.sin(angle * 13) + 0.05 * np.sin(angle * 5 + 1)
    points = 0.5 + 0.5 * np.cos(angle * 13 + 0.6 * np.sin(angle * 2))
    jet = rng.random(strands) < 0.16
    lean = np.where(jet, np.abs(rng.normal(0, 0.09, strands)), 0.56 + 0.1 * np.sin(angle * 3) + rng.normal(0, 0.05, strands))
    speed = np.where(jet, rng.uniform(0.85, 1.5, strands), 0.78 + 0.32 * points + rng.normal(0, 0.05, strands))
    along = np.sort(rng.random((strands, each)), axis=1)
    v = speed[:, None] * (0.35 + 0.65 * along)
    direction = np.stack([np.sin(lean) * np.cos(angle), np.cos(lean), np.sin(lean) * np.sin(angle)], -1)
    # A strand sways as one; only its last droplets leave it.
    wander = np.cumsum(rng.normal(0, 0.0035, (strands, each, 3)), axis=1) + rng.normal(0, 0.012, (strands, each, 3)) * along[..., None] ** 3
    velocity = (direction[:, None, :] * v[..., None] + wander).reshape(-1, 3)
    mass = rng.gamma(0.7, 1.0, strands * each) * np.repeat(rng.gamma(1.5, 0.7, strands), each)
    loose = rng.normal(0, 0.035, velocity.shape) * along.reshape(-1, 1)
    out = []
    for f in range(frames):
        t = (f + 1.5) / frames * 1.25
        p = velocity * t * 1.7 + loose * t * t
        p[:, 1] -= 0.5 * 2.5 * t * t
        # The camera looks down 25 degrees.
        x, y = p[:, 0], p[:, 1] * 0.906 - p[:, 2] * 0.42
        u = ((x * 0.74 + 1) * 0.5 * px).astype(int)
        w = ((0.84 - y * 0.62) * px).astype(int)
        ok = (p[:, 1] > -0.02) & (u > 2) & (u < px - 3) & (w > 2) & (w < px - 3)
        field = np.bincount(w[ok] * px + u[ok], mass[ok], px * px).reshape(px, px).astype(np.float32)
        thin = 1.0 / (1.0 + 2.0 * t)
        fine = cv2.GaussianBlur(field, (0, 0), 1.7) * 3.2 * thin ** 0.5
        broad = cv2.GaussianBlur(field, (0, 0), 6 + 4 * t) * 2.4 * thin ** 2
        thick = fine + broad
        depth = np.log1p(thick * 2.2)
        gx, gy = cv2.Sobel(depth, cv2.CV_32F, 1, 0, scale=0.5), cv2.Sobel(depth, cv2.CV_32F, 0, 1, scale=0.5)
        n = np.stack([-gx, -gy, np.full_like(gx, 0.6)], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        sheen = np.clip(n @ (np.array([-0.42, -0.6, 0.68], np.float32)), 0, 1) ** 14
        foam = np.clip(depth / 2.6, 0, 1)
        alpha = np.clip(1 - np.exp(-thick * 1.1), 0, 1) ** 1.25
        fade = np.clip(np.minimum(np.arange(px) + 0.5, px - np.arange(px) - 0.5) / px / 0.05, 0, 1)
        frame = np.stack([sheen, foam, foam, alpha * fade[:, None] * fade[None, :]], -1).astype(np.float32)
        out.append(cv2.resize(frame, (size, size), interpolation=cv2.INTER_AREA))
    save("splash", sheet(out, 8))


def lattice(size, cells, seed):
    """Tiling value noise."""
    grid = np.random.default_rng(seed).random((cells, cells))
    t = np.arange(size) / size * cells
    i = t.astype(int)
    f = t - i
    f = f * f * f * (f * (f * 6 - 15) + 10)
    a, b = grid[i][:, i], grid[i][:, (i + 1) % cells]
    c, d = grid[(i + 1) % cells][:, i], grid[(i + 1) % cells][:, (i + 1) % cells]
    fx, fy = f[None, :], f[:, None]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(size, cells, octaves, seed, ridged=False):
    total, gain, weight = np.zeros((size, size)), 0.5, 0
    for o in range(octaves):
        n = lattice(size, cells * 2 ** o, seed + o)
        total += gain * (1 - np.abs(n * 2 - 1) if ridged else n)
        weight += gain
        gain *= 0.52
    total /= weight
    return (total - total.min()) / (total.max() - total.min())


def warp(image, amount, seed):
    """Bends a tiling image by tiling noise: value noise alone shows its lattice as straight lines."""
    size = len(image)
    v, u = np.mgrid[0:size, 0:size].astype(np.float32)
    du = (fbm(size, 4, 4, seed) - 0.5).astype(np.float32) * amount * size
    dv = (fbm(size, 4, 4, seed + 50) - 0.5).astype(np.float32) * amount * size
    return cv2.remap(image.astype(np.float32), (u + du) % size, (v + dv) % size, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)


def cells(size, count, seed):
    points = np.random.default_rng(seed).random((count, 2))
    tiled = np.concatenate([points + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    v, u = np.mgrid[0:size, 0:size] / size
    distance, _ = cKDTree(tiled).query(np.stack([u, v], -1).reshape(-1, 2), k=2)
    distance = distance.reshape(size, size, 2) * math.sqrt(count)
    return distance[..., 0], distance[..., 1] - distance[..., 0]


def noise():
    near, edge = cells(512, 60, 5)
    _, small = cells(512, 260, 9)
    save("noise", np.stack([warp(fbm(512, 5, 6, 1), 0.22, 100), warp(fbm(512, 4, 6, 20, True) ** 1.5, 0.34, 200), np.clip(near, 0, 1),
        np.clip(np.minimum(edge * 1.3, 0.45 + small * 0.9), 0, 1)], -1))


def rock():
    size = 512
    _, slab = cells(size, 26, 3)
    height = 0.55 * fbm(size, 4, 7, 40) + 0.3 * fbm(size, 5, 6, 60, True) + 0.25 * np.clip(slab * 3, 0, 1)
    wrap = np.pad(height, 1, mode="wrap")
    gx, gy = (wrap[1:-1, 2:] - wrap[1:-1, :-2]) * 14, (wrap[2:, 1:-1] - wrap[:-2, 1:-1]) * 14
    inverse = 1 / np.sqrt(gx * gx + gy * gy + 1)
    soft = cv2.GaussianBlur(np.pad(height, 32, mode="wrap"), (0, 0), 9)[32:-32, 32:-32]
    save("rock", np.stack([-gx * inverse * 0.5 + 0.5, gy * inverse * 0.5 + 0.5, 0.35 * fbm(size, 6, 6, 80) + 0.65 * height / height.max(),
        np.clip(0.5 + (height - soft) * 4, 0, 1)], -1))


def ground():
    import cairocffi as cairo
    size = 1024

    def canvas():
        surface = cairo.ImageSurface(cairo.FORMAT_A8, size, size)
        context = cairo.Context(surface)
        context.translate(size / 2, size / 2)
        context.scale(size / 2, size / 2)
        context.set_line_cap(cairo.LINE_CAP_ROUND)
        context.set_line_join(cairo.LINE_JOIN_MITER)
        return surface, context

    def read(surface):
        surface.flush()
        return np.frombuffer(surface.get_data(), np.uint8).reshape(size, surface.get_stride())[:, :size].astype(np.float32) / 255

    # Cracks: jagged main breaks that fork on their way out, and short ones bridging them.
    surface, c = canvas()

    def crack(x, y, heading, length, width, depth):
        steps = max(int(length / 0.055), 2)
        for i in range(steps):
            k = i / steps
            turn = heading + rng.normal(0, 0.42)
            nx, ny = x + math.cos(turn) * length / steps, y + math.sin(turn) * length / steps
            c.set_line_width(max(width * (1 - k) ** 0.8, 0.0022))
            c.move_to(x, y)
            c.line_to(nx, ny)
            c.stroke()
            if depth > 0 and rng.random() < 0.36:
                crack(nx, ny, heading + rng.choice([-1, 1]) * rng.uniform(0.45, 1.1), length * (1 - k) * rng.uniform(0.35, 0.65), width * (1 - k) * 0.6, depth - 1)
            x, y = nx, ny

    for i in range(11):
        crack(0, 0, 2 * math.pi * (i + rng.uniform(-0.3, 0.3)) / 11, rng.uniform(0.62, 0.95), 0.034, 3)
    for ring in (0.2, 0.36, 0.55):
        for i in range(9):
            a = rng.uniform(0, 2 * math.pi)
            crack(math.cos(a) * ring, math.sin(a) * ring, a + math.pi / 2, rng.uniform(0.1, 0.24), 0.009, 1)
    cracks = read(surface)

    # The circle: rings, a graduated band, twelve invented glyphs, two crossed hexagrams and petals.
    surface, c = canvas()

    def circle(r, w):
        c.set_line_width(w)
        c.new_sub_path()
        c.arc(0, 0, r, 0, 2 * math.pi)
        c.stroke()

    for r, w in ((0.955, 0.012), (0.925, 0.004), (0.775, 0.004), (0.75, 0.01), (0.44, 0.007), (0.415, 0.003), (0.2, 0.005)):
        circle(r, w)
    for i in range(144):
        a = 2 * math.pi * i / 144
        long = 0.03 if i % 12 == 0 else 0.016 if i % 4 == 0 else 0.008
        c.set_line_width(0.0035)
        c.move_to(math.cos(a) * 0.92, math.sin(a) * 0.92)
        c.line_to(math.cos(a) * (0.92 - long), math.sin(a) * (0.92 - long))
        c.stroke()
    for turn in (0, math.pi / 6):
        for half in (0, math.pi / 3):
            c.set_line_width(0.006 if turn == 0 else 0.0032)
            for i in range(3):
                a = turn + half + 2 * math.pi * i / 3
                (c.move_to if i == 0 else c.line_to)(math.cos(a) * 0.748, math.sin(a) * 0.748)
            c.close_path()
            c.stroke()
    for i in range(6):
        a = 2 * math.pi * i / 6 + math.pi / 6
        c.set_line_width(0.004)
        c.new_sub_path()
        c.arc(math.cos(a) * 0.595, math.sin(a) * 0.595, 0.075, 0, 2 * math.pi)
        c.stroke()
        c.new_sub_path()
        c.arc(math.cos(a) * 0.595, math.sin(a) * 0.595, 0.018, 0, 2 * math.pi)
        c.fill()
    for i in range(8):
        a = 2 * math.pi * i / 8
        c.save()
        c.rotate(a)
        c.set_line_width(0.004)
        c.move_to(0.2, 0)
        c.curve_to(0.27, 0.075, 0.33, 0.06, 0.41, 0)
        c.curve_to(0.33, -0.06, 0.27, -0.075, 0.2, 0)
        c.stroke()
        c.restore()
    for i in range(24):
        c.save()
        c.rotate(2 * math.pi * (i + 0.5) / 24)
        c.translate(0.843, 0)
        c.rotate(math.pi / 2)
        c.scale(0.036, 0.046)
        c.set_line_width(0.15)
        # A stave with strokes chosen by lot: a script of its own.
        c.move_to(0, -1)
        c.line_to(0, 1)
        for _ in range(3):
            x, y = rng.choice([-0.8, 0.8]), rng.choice([-0.8, -0.3, 0.3, 0.8])
            c.move_to(0, rng.choice([-0.6, 0, 0.6]))
            c.line_to(x, y)
            if rng.random() < 0.5:
                c.line_to(x, y + rng.choice([-0.5, 0.5]))
        c.stroke()
        c.restore()
    sigil = read(surface)

    def halo(image, parts):
        total = sum(w * cv2.GaussianBlur(image, (0, 0), s) for s, w in parts)
        return total / total.max()

    save("ground", np.stack([cracks, sigil, halo(sigil, ((4, 1), (14, 1.6))), halo(cracks, ((6, 1), (22, 1.2)))], -1))


# In the order of the Emblem enum in scripts/magic/magic_support.gd.
EMBLEMS = ["shield", "note", "notes", "clef", "sword", "chevron", "hourglass", "eye",
           "wing", "skull", "gem", "bracket", "drop", "flame", "leaf", "star"]


def emblems():
    """Each sign is a function of (shape, engraving), two cairo contexts over -1..1 (y down) kept within 0.74."""
    import cairocffi as cairo
    from scipy.ndimage import distance_transform_edt
    size, spread = 512, 0.24

    def poly(c, points, close=True):
        c.move_to(*points[0])
        for x, y in points[1:]:
            c.line_to(x, y)
        if close:
            c.close_path()

    def line(c, points, width, close=False):
        poly(c, points, close)
        c.set_line_width(width)
        c.stroke()

    def oval(c, x, y, rx, ry, turned=0.0):
        c.save()
        c.translate(x, y)
        c.rotate(turned)
        c.scale(rx, ry)
        c.new_sub_path()
        c.arc(0, 0, 1, 0, 2 * math.pi)
        c.restore()

    def heater(c, k=1.0):
        c.move_to(0, -0.74 * k)
        c.curve_to(0.2 * k, -0.62 * k, 0.42 * k, -0.58 * k, 0.6 * k, -0.6 * k)
        c.curve_to(0.64 * k, -0.05 * k, 0.46 * k, 0.46 * k, 0, 0.74 * k)
        c.curve_to(-0.46 * k, 0.46 * k, -0.64 * k, -0.05 * k, -0.6 * k, -0.6 * k)
        c.curve_to(-0.42 * k, -0.58 * k, -0.2 * k, -0.62 * k, 0, -0.74 * k)
        c.close_path()

    def shield(c, e):
        heater(c)
        c.fill()
        heater(e, 0.8)
        e.set_line_width(0.035)
        e.stroke()
        poly(e, [(0, -0.42), (0.09, -0.1), (0.34, -0.04), (0.09, 0.03), (0, 0.44), (-0.09, 0.03), (-0.34, -0.04), (-0.09, -0.1)])
        e.fill()

    def note(c, e):
        oval(c, -0.16, 0.48, 0.27, 0.19, -0.42)
        c.fill()
        line(c, [(0.075, 0.42), (0.075, -0.7)], 0.075)
        c.move_to(0.05, -0.72)
        c.curve_to(0.12, -0.36, 0.56, -0.32, 0.36, 0.14)
        c.curve_to(0.42, -0.14, 0.2, -0.24, 0.05, -0.3)
        c.close_path()
        c.fill()

    def notes(c, e):
        for x, y in ((-0.44, 0.5), (0.3, 0.38)):
            oval(c, x, y, 0.23, 0.165, -0.42)
            c.fill()
        line(c, [(-0.245, 0.46), (-0.245, -0.44)], 0.07)
        line(c, [(0.495, 0.34), (0.495, -0.56)], 0.07)
        poly(c, [(-0.28, -0.5), (0.53, -0.62), (0.53, -0.4), (-0.28, -0.28)])
        c.fill()
        poly(c, [(-0.28, -0.2), (0.53, -0.32), (0.53, -0.22), (-0.28, -0.1)])
        c.fill()

    def clef(c, e):
        # One stroke: from the curl in the middle out, up into the loop and down through it to the hook.
        points = [(0.02, 0.17), (-0.13, 0.12), (-0.1, -0.06), (0.1, -0.08), (0.3, 0.1), (0.2, 0.36), (-0.05, 0.4), (-0.33, 0.26), (-0.34, -0.02),
                  (-0.12, -0.26), (0.1, -0.46), (0.14, -0.66), (0.05, -0.73), (-0.06, -0.55), (-0.02, -0.25), (0.06, 0.2), (0.11, 0.55), (0.02, 0.7), (-0.13, 0.67), (-0.14, 0.58)]
        widths = [3, 4, 5, 7, 10, 9, 8, 11, 11, 9, 8, 8, 5, 6, 7, 6, 6, 6, 7, 9]
        fine = []
        for i in range(len(points) - 1):
            a, b, d, f = (np.array(points[min(max(j, 0), len(points) - 1)]) for j in (i - 1, i, i + 1, i + 2))
            for t in np.linspace(0, 1, 40, endpoint=False):
                at = 0.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - f) * t * t + (3 * b - a - 3 * d + f) * t ** 3)
                fine.append((at[0], at[1], widths[i] + (widths[i + 1] - widths[i]) * t))
        for x, y, w in fine:
            oval(c, x, y, w * 0.0052, w * 0.0052)
            c.fill()
        oval(c, -0.12, 0.6, 0.075, 0.075)
        c.fill()

    def sword(c, e):
        poly(c, [(0, -0.74), (0.085, -0.56), (0.07, 0.28), (-0.07, 0.28), (-0.085, -0.56)])
        c.fill()
        poly(c, [(-0.34, 0.2), (-0.1, 0.27), (0.1, 0.27), (0.34, 0.2), (0.3, 0.34), (0.08, 0.38), (-0.08, 0.38), (-0.3, 0.34)])
        c.fill()
        line(c, [(0, 0.34), (0, 0.62)], 0.09)
        oval(c, 0, 0.66, 0.085, 0.085)
        c.fill()
        line(e, [(0, -0.5), (0, 0.2)], 0.03)
        oval(e, 0, 0.31, 0.04, 0.04)
        e.fill()

    def chevron(c, e):
        for up in (-0.36, 0.14):
            poly(c, [(0, up - 0.26), (0.58, up + 0.24), (0.58, up + 0.46), (0, up + 0.03), (-0.58, up + 0.46), (-0.58, up + 0.24)])
            c.fill()

    def hourglass(c, e):
        for side in (-1, 1):
            poly(c, [(-0.5, side * 0.72), (0.5, side * 0.72), (0.5, side * 0.58), (-0.5, side * 0.58)])
            c.fill()
            c.move_to(-0.4, side * 0.6)
            c.curve_to(-0.4, side * 0.24, -0.05, side * 0.16, -0.05, 0)
            c.line_to(0.05, 0)
            c.curve_to(0.05, side * 0.16, 0.4, side * 0.24, 0.4, side * 0.6)
            c.close_path()
            c.fill()
            line(c, [(side * 0.46, -0.62), (side * 0.46, 0.62)], 0.055)
        poly(e, [(-0.25, -0.27), (0.25, -0.27), (0.03, -0.06), (0.012, 0.3), (0.3, 0.52), (-0.3, 0.52), (-0.012, 0.3), (-0.03, -0.06)])
        e.fill()

    def eye(c, e):
        c.move_to(-0.74, 0.02)
        c.curve_to(-0.4, -0.5, 0.4, -0.5, 0.74, 0.02)
        c.curve_to(0.4, 0.46, -0.4, 0.46, -0.74, 0.02)
        c.close_path()
        c.fill()
        oval(e, 0, 0, 0.27, 0.27)
        e.set_line_width(0.07)
        e.stroke()
        poly(e, [(0, -0.2), (0.06, 0), (0, 0.2), (-0.06, 0)])
        e.fill()

    def wing(c, e):
        # Three rows of feathers fanning back from the shoulder at the lower left.
        for row, (count, far, wide) in enumerate(((6, 1.3, 0.095), (5, 0.92, 0.085), (4, 0.56, 0.075))):
            for i in range(count):
                k = i / (count - 1)
                angle = -1.36 + 1.3 * k + 0.04 * row
                reach = far * (1.0 - 0.42 * k ** 1.3)
                c.save()
                c.translate(-0.56 + 0.05 * k, 0.5 - 0.12 * k)
                c.rotate(angle)
                c.move_to(0, -wide * 0.5)
                c.curve_to(reach * 0.5, -wide * 1.5, reach * 0.9, -wide * 1.1, reach, 0.05)
                c.curve_to(reach * 0.8, wide * 1.0, reach * 0.4, wide * 0.9, 0, wide * 0.5)
                c.close_path()
                c.fill()
                c.restore()
                e.save()
                e.translate(-0.56 + 0.05 * k, 0.5 - 0.12 * k)
                e.rotate(angle)
                line(e, [(reach * 0.42, 0.075), (reach * 0.93, 0.062)], 0.022)
                e.restore()

    def skull(c, e):
        oval(c, 0, -0.17, 0.56, 0.5)
        c.fill()
        poly(c, [(-0.33, 0.1), (0.33, 0.1), (0.29, 0.58), (0.14, 0.66), (-0.14, 0.66), (-0.29, 0.58)])
        c.fill()
        for side in (-1, 1):
            oval(e, side * 0.235, -0.06, 0.165, 0.15, side * 0.35)
            e.fill()
            line(e, [(side * 0.09, 0.42), (side * 0.085, 0.64)], 0.032)
        poly(e, [(0, 0.12), (0.075, 0.27), (-0.075, 0.27)])
        e.fill()

    def gem(c, e):
        poly(c, [(0, -0.74), (0.34, -0.3), (0.34, 0.26), (0, 0.74), (-0.34, 0.26), (-0.34, -0.3)])
        c.fill()
        line(e, [(0, -0.7), (-0.12, -0.24), (-0.12, 0.24), (0, 0.7), (0.12, 0.24), (0.12, -0.24)], 0.026, True)
        for side in (-1, 1):
            line(e, [(side * 0.33, -0.3), (side * 0.12, -0.24)], 0.026)
            line(e, [(side * 0.33, 0.26), (side * 0.12, 0.24)], 0.026)

    def bracket(c, e):
        for x in (-1, 1):
            for y in (-1, 1):
                poly(c, [(x * 0.72, y * 0.72), (x * 0.26, y * 0.72), (x * 0.36, y * 0.62), (x * 0.62, y * 0.62), (x * 0.62, y * 0.36), (x * 0.72, y * 0.26)])
                c.fill()
        for angle in range(4):
            c.save()
            c.rotate(angle * math.pi / 2)
            poly(c, [(0, -0.2), (0.045, -0.46), (-0.045, -0.46)])
            c.fill()
            c.restore()

    def drop(c, e):
        c.move_to(0, -0.74)
        c.curve_to(0.12, -0.3, 0.46, -0.08, 0.46, 0.26)
        c.curve_to(0.46, 0.9, -0.46, 0.9, -0.46, 0.26)
        c.curve_to(-0.46, -0.08, -0.12, -0.3, 0, -0.74)
        c.fill()
        e.arc(0, 0.26, 0.29, 1.9, 2.9)
        e.set_line_width(0.07)
        e.stroke()

    def flame(c, e):
        def tongue(d, k, down):
            d.save()
            d.translate(0, down)
            d.scale(k, k)
            d.move_to(0.02, -0.74)
            d.curve_to(0.16, -0.4, 0.56, -0.16, 0.5, 0.28)
            d.curve_to(0.46, 0.56, 0.22, 0.72, 0, 0.72)
            d.curve_to(-0.3, 0.72, -0.52, 0.5, -0.5, 0.2)
            d.curve_to(-0.48, 0.0, -0.36, -0.1, -0.34, -0.32)
            d.curve_to(-0.22, -0.24, -0.16, -0.14, -0.14, -0.02)
            d.curve_to(0.02, -0.2, 0.08, -0.46, 0.02, -0.74)
            d.close_path()
            d.restore()
        tongue(c, 1.0, 0)
        c.fill()
        tongue(e, 0.5, 0.3)
        e.fill()

    def leaf(c, e):
        c.move_to(0, -0.74)
        c.curve_to(0.56, -0.36, 0.52, 0.26, 0.03, 0.5)
        c.line_to(0.03, 0.74)
        c.line_to(-0.03, 0.74)
        c.line_to(-0.03, 0.5)
        c.curve_to(-0.52, 0.26, -0.56, -0.36, 0, -0.74)
        c.fill()
        line(e, [(0, -0.52), (0, 0.5)], 0.03)
        for y in (-0.22, 0.04, 0.28):
            for side in (-1, 1):
                line(e, [(0, y), (side * 0.24, y - 0.17)], 0.026)

    def star(c, e):
        points = []
        for i in range(8):
            angle, r = math.pi * i / 4 - math.pi / 2, (0.74 if i % 4 == 0 else 0.5 if i % 2 == 0 else 0.13)
            points.append((math.cos(angle) * r, math.sin(angle) * r))
        poly(c, points)
        c.fill()

    def field(surface):
        image = np.frombuffer(surface.get_data(), np.uint8).reshape(size, surface.get_stride())[:, :size] > 127
        far = (distance_transform_edt(image) - distance_transform_edt(~image)) / (size / 2)
        return cv2.resize(np.clip(far / spread * 0.5 + 0.5, 0, 1).astype(np.float32), (CELL, CELL), interpolation=cv2.INTER_AREA)

    made = []
    for name in EMBLEMS:
        layers = []
        for _ in range(2):
            surface = cairo.ImageSurface(cairo.FORMAT_A8, size, size)
            context = cairo.Context(surface)
            context.translate(size / 2, size / 2)
            context.scale(size / 2, size / 2)
            context.set_source_rgba(1, 1, 1, 1)
            context.set_line_join(cairo.LINE_JOIN_ROUND)
            layers.append((surface, context))
        locals()[name](layers[0][1], layers[1][1])
        shape, engraved = (field(surface) for surface, _ in layers)
        made.append(np.stack([shape, engraved, np.zeros_like(shape), np.ones_like(shape)], -1))
    save("emblems", sheet(made, 4))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--work", default="/tmp/magic_fx")
    parser.add_argument("--only", default="gas,splash,noise,ground,rock,emblems")
    arguments = parser.parse_args()
    os.makedirs(arguments.work, exist_ok=True)
    os.makedirs(OUT, exist_ok=True)
    for step in arguments.only.split(","):
        gas(arguments.work) if step == "gas" else globals()[step]()
