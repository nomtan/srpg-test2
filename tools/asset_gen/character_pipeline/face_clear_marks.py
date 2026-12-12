"""Clear dark paint marks from a face base's texture (2026-12-13: human_male_001, after face_lines.py).

The Tripo paint carried dark marks that read as dirt on the toon face: a dark streak under the nose (stretched by
face_lines.py's NOSE_DROP) and a dark band/line under the jaw toward the ears (the old jaw contour's shadow, left
on the neck when the jaw was raised). Inside each region below (head-local glTF coordinates: Y up, +Z forward,
height 1.0) every texel darker than the skin tone is lifted to it, faded at the region edges. The mouth line,
the ears and the eye patch are untouched. Texels in the UV gutters next to the islands get the same treatment so
mipmaps do not pull the dark back in.

Usage: python face_clear_marks.py <face model.glb> <out dir>
  human_male_001: ... <git human_male_001/model.glb before this edit> assets/characters/v2/face/human_male_001
Writes <out dir>/model.glb (base colour image replaced) and <out dir>/model_<face>_basecolor.jpg (same image).
"""
import sys, io, json, struct
from pathlib import Path
import numpy as np
from PIL import Image

GUTTER = 12            # texels of UV gutter to treat beyond the islands


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weight(P):
    """0..1 per texel: how fully the texel is cleared."""
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    # under the nose: front, narrow, above the mouth line (y ~0.885)
    nose = smooth(0.8885, 0.8915, y) * (1 - smooth(0.912, 0.918, y)) * smooth(0.018, 0.026, z) \
        * (1 - smooth(0.018, 0.024, np.abs(x)))
    # under the jaw, back to the ears: below the jaw line, behind the chin
    # the jaw rises toward the angle under the ear (face_lines.py JAW_B ~0.886): the top rises with it, behind
    top = 0.889 + 0.006 * (1 - smooth(-0.012, 0.010, z))
    jaw = (1 - smooth(top - 0.005, top, y)) * (1 - smooth(0.018, 0.026, z))
    return np.nan_to_num(np.maximum(nose, jaw))


def read_glb(path):
    d = Path(path).read_bytes()
    jl = struct.unpack('<I', d[12:16])[0]
    j = json.loads(d[20:20 + jl])
    b0 = 20 + jl + 8
    bl = struct.unpack('<I', d[20 + jl:24 + jl])[0]
    return j, bytearray(d[b0:b0 + bl])


def write_glb(path, j, binbuf):
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    binbuf = bytes(binbuf) + b'\0' * (-len(binbuf) % 4)
    total = 12 + 8 + len(js) + 8 + len(binbuf)
    out = struct.pack('<III', 0x46546C67, 2, total) + struct.pack('<I', len(js)) + b'JSON' + js \
        + struct.pack('<I', len(binbuf)) + b'BIN\0' + binbuf
    Path(path).write_bytes(out)


def accessor(j, buf, i):
    a = j['accessors'][i]
    bv = j['bufferViews'][a['bufferView']]
    n = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}[a['componentType']]
    arr = np.frombuffer(bytes(buf), dt, a['count'] * n, bv.get('byteOffset', 0) + a.get('byteOffset', 0))
    return arr.reshape(-1, n) if n > 1 else arr


def texel_positions(uv, idx, pos, W, H):
    P = np.full((H, W, 3), np.nan, np.float32)
    for t in idx:
        a, b, c = uv[t] * [W, H]
        x0, x1 = int(max(0, np.floor(min(a[0], b[0], c[0])))), int(min(W - 1, np.ceil(max(a[0], b[0], c[0]))))
        y0, y1 = int(max(0, np.floor(min(a[1], b[1], c[1])))), int(min(H - 1, np.ceil(max(a[1], b[1], c[1]))))
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
        w0 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / den
        w1 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / den
        w2 = 1 - w0 - w1
        ins = (w0 >= -1e-3) & (w1 >= -1e-3) & (w2 >= -1e-3)
        q = w0[..., None] * pos[t[0]] + w1[..., None] * pos[t[1]] + w2[..., None] * pos[t[2]]
        P[y0:y1 + 1, x0:x1 + 1][ins] = q[ins]
    # grow into the gutters: each empty texel takes a covered neighbour's position
    for _ in range(GUTTER):
        empty = np.isnan(P[..., 0])
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            src = np.roll(P, (dy, dx), (0, 1))
            take = empty & ~np.isnan(src[..., 0])
            P[take] = src[take]
            empty &= ~take
    return P


def main():
    src, outdir = sys.argv[1], Path(sys.argv[2])
    j, buf = read_glb(src)
    mat_tex = j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']
    image_i = j['textures'][mat_tex]['source']
    bvi = j['images'][image_i]['bufferView']
    bv = j['bufferViews'][bvi]
    off, ln = bv.get('byteOffset', 0), bv['byteLength']
    img = np.array(Image.open(io.BytesIO(bytes(buf[off:off + ln]))).convert('RGB')).astype(np.float32)
    H, W = img.shape[:2]

    P = np.full((H, W, 3), np.nan, np.float32)
    for prim in j['meshes'][0]['primitives']:
        if prim.get('material') != 0:
            continue
        uv = accessor(j, buf, prim['attributes']['TEXCOORD_0']).astype(np.float64)
        idx = accessor(j, buf, prim['indices']).reshape(-1, 3)
        pos = accessor(j, buf, prim['attributes']['POSITION']).astype(np.float64)
        Pp = texel_positions(uv, idx, pos, W, H)
        fill = np.isnan(P[..., 0]) & ~np.isnan(Pp[..., 0])
        P[fill] = Pp[fill]

    w = weight(P)
    lum = img @ [.3, .59, .11]
    skin_sel = (w == 0) & ~np.isnan(P[..., 1]) & (P[..., 1] > 0.86) & (P[..., 1] < 0.95) & (lum > 200)
    skin = np.median(img[skin_sel], 0)
    print('skin', skin, 'texels cleared (w>0):', int((w > 0).sum()))
    target = np.maximum(img, skin)          # only darker-than-skin channels move
    out = img + w[..., None] * (target - img)
    out_img = Image.fromarray(np.clip(out + .5, 0, 255).astype(np.uint8))

    jpg = io.BytesIO()
    out_img.save(jpg, 'JPEG', quality=95)
    data = jpg.getvalue()
    pad = (ln - len(data)) % 4               # keeps every later bufferView's alignment
    delta = len(data) + pad - ln
    new = buf[:off] + data + b'\0' * pad + buf[off + ln:]
    bv['byteLength'] = len(data)
    for other in j['bufferViews']:
        if other is not bv and other.get('byteOffset', 0) > off:
            other['byteOffset'] = other['byteOffset'] + delta
    j['buffers'][0]['byteLength'] = len(new)
    outdir.mkdir(parents=True, exist_ok=True)
    write_glb(outdir / 'model.glb', j, new)
    name = j['images'][image_i].get('name', 'basecolor')
    (outdir / f'model_{name}.jpg').write_bytes(data)
    print('wrote', outdir / 'model.glb')


if __name__ == '__main__':
    main()
