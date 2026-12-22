"""Prepares the open field's natural textures.

    python tools/bake_nature_textures.py <folder with the Poly Haven source maps>

Sources (all CC0, https://polyhaven.com): marble_cliff_01 (2k), rock_face_03, pine_bark,
bark_willow_02, sakura_bark, tree_bark_03 (1k), each as <name>_diff.jpg, _nor_gl.jpg, _ao.jpg.
Writes assets/terrain/nature/:
  rock_*_color.jpg   graded stone color, ambient occlusion baked in, broad blotches evened out
  rock_*_normal.jpg  OpenGL tangent normals
  water_waves.png    RG = surface slope of a wind sea (0.5 = flat), B = height, A = fine foam
  water_foam.png     R = foam lace, G = broad patches, B = bubbles, A = caustic net
and assets/environment/vegetation/textures/bark_{a,b,c,d}_{color,normal}.jpg.
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_toon_nature_textures import blur, fbm, perlin, unit, voronoi

ROOT = Path(__file__).resolve().parent.parent
NATURE = ROOT / "assets/terrain/nature"
BARK = ROOT / "assets/environment/vegetation/textures"
IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://%s"

[params]

compress/mode=%d
compress/high_quality=%s
compress/normal_map=2
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=false
process/premult_alpha=false
detect_3d/compress_to=0
"""


def save(path, data, compressed=True, fine=False):
    image = Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8))
    image.save(path, **({"quality": 93, "subsampling": 0} if path.suffix == ".jpg" else {}))
    target = Path(str(path) + ".import")
    if not target.exists():
        rel = path.relative_to(ROOT).as_posix()
        target.write_text(IMPORT % (rel, 2 if compressed else 0, "true" if fine else "false"), encoding="utf-8")


def load(folder, name, kind, size):
    return np.asarray(Image.open(folder / f"{name}_{kind}.jpg").convert("RGB").resize((size, size), Image.LANCZOS), np.float32) / 255


def wide_blur(a, sigma):
    """Wrapping gaussian blur in frequency space, cheap at any width."""
    n = a.shape[0]
    f = np.fft.fftfreq(n)
    g = np.exp(-2 * (np.pi * sigma) ** 2 * (f[:, None] ** 2 + f[None, :] ** 2))
    return np.fft.ifft2(np.fft.fft2(a) * g).real


def grade(folder, name, size, target, saturation, contrast, even, joints=0.55):
    color = load(folder, name, "diff", size)
    ao = load(folder, name, "ao", size)[..., :1]
    luma = color @ np.array([0.30, 0.59, 0.11], np.float32)
    low = wide_blur(luma, size * even)
    color = color / np.maximum(low, 0.05)[..., None] * luma.mean()
    luma = color @ np.array([0.30, 0.59, 0.11], np.float32)
    color = luma[..., None] + (color - luma[..., None]) * saturation
    color = color / color.mean((0, 1)) * np.array(target)
    color = np.array(target) + (color - np.array(target)) * contrast
    return color * (1 - joints + joints * ao)


def waves(size=512):
    """One moment of a wind-driven sea, tileable: a power spectrum with random phases."""
    rng = np.random.default_rng(5)
    k = np.fft.fftfreq(size) * size
    kx, ky = np.meshgrid(k, k)
    length = np.hypot(kx, ky)
    length[0, 0] = 1
    wind = np.abs(kx * 0.86 + ky * 0.5) / length
    power = np.exp(-(3.0 / length) ** 2) / length ** 3.4 * (0.25 + wind ** 2) * np.exp(-(length / 110) ** 2)
    spectrum = np.sqrt(power) * (rng.normal(size=(size, size)) + 1j * rng.normal(size=(size, size)))
    spectrum[0, 0] = 0
    height = np.fft.ifft2(spectrum).real
    dx = np.fft.ifft2(np.fft.fft2(height) * 1j * kx).real
    dy = np.fft.ifft2(np.fft.fft2(height) * 1j * ky).real
    scale = 0.5 / np.percentile(np.hypot(dx, dy), 99.7)
    return np.stack([0.5 + dx * scale, 0.5 + dy * scale, unit(height), unit(fbm(size, 24, 24, rng, 3))], -1)


def foam(size=1024):
    rng = np.random.default_rng(31)

    def net(n, warp, power):
        f1, f2, *_ = voronoi(size, n, n, rng, warp=warp)
        return np.clip(1 - unit(blur(f2 - f1, 1.5), 0.1, 97), 0, 1) ** power

    # Sea foam: bubbles gathered on films of several sizes, with torn holes between.
    lace = net(9, 0.75, 2.0) * 0.5 + net(21, 0.6, 1.6) * 0.32 + net(47, 0.4, 1.3) * 0.18
    grain = unit(fbm(size, 40, 40, rng, 3))
    lace = unit(lace * (0.65 + 0.5 * grain) + 0.18 * unit(fbm(size, 7, 7, rng, 4)))
    patches = unit(fbm(size, 4, 4, rng, 5, 0.55))
    f1, *_ = voronoi(size, 60, 60, rng, warp=0.3)
    bubbles = 1 - np.clip(f1 * 1.5, 0, 1)
    caustic = unit(net(8, 0.9, 5.0) + 0.6 * net(13, 0.9, 4.0), 1, 99.5)
    return np.stack([lace, patches, bubbles, blur(caustic, 1.2)], -1)


def main():
    source = Path(sys.argv[1])
    NATURE.mkdir(parents=True, exist_ok=True)
    save(NATURE / "rock_cliff_color.jpg", grade(source, "marble_cliff_01", 2048, (0.53, 0.52, 0.50), 0.28, 0.72, 0.08, 0.30), fine=True)
    save(NATURE / "rock_cliff_normal.jpg", load(source, "marble_cliff_01", "nor_gl", 2048), fine=True)
    save(NATURE / "rock_detail_color.jpg", grade(source, "rock_face_03", 1024, (0.51, 0.50, 0.485), 0.35, 0.95, 0.12, 0.35), fine=True)
    save(NATURE / "rock_detail_normal.jpg", load(source, "rock_face_03", "nor_gl", 1024), fine=True)
    save(NATURE / "water_waves.png", waves(), compressed=False)
    save(NATURE / "water_foam.png", foam(), compressed=False)
    barks = {"a": ("pine_bark", (0.44, 0.35, 0.28), 0.9), "b": ("bark_willow_02", (0.45, 0.40, 0.35), 0.9),
             "c": ("sakura_bark", (0.44, 0.37, 0.33), 0.9), "d": ("tree_bark_03", (0.50, 0.48, 0.42), 0.45)}
    for key, (name, target, saturation) in barks.items():
        save(BARK / f"bark_{key}_color.jpg", grade(source, name, 1024, target, saturation, 1.15, 0.15), fine=True)
        save(BARK / f"bark_{key}_normal.jpg", load(source, name, "nor_gl", 1024), fine=True)


if __name__ == "__main__":
    main()
