"""Hair part v2: a hair's own fit on the 002 face bases, when its Tripo source is the head the 002 face was
pulled onto (2026-12-11, hair_001 / 髪型1).

The 002 face bases (build_v2_base002.py) take their face from assets/characters/tripo/base/standard_male/002/face.glb,
which is hair_001's source (assets/characters/tripo/hair/001-test/model.glb) split into parts and re-normalised:
    source = FACE_GLB_TO_SOURCE['scale'] * face_glb + FACE_GLB_TO_SOURCE['offset']   (ICP, residual ~0.003 mm)
Each 002 face places face.glb by its normalization.json face_fit (p' = scale * p + offset). So hair_001 can sit on
a 002 face exactly where its Tripo head had it, one uniform scale, instead of the face's skull fit (hair_fit,
scaled per axis to the skull: 0.96 / 1.09 / 0.97 on human_male_002, which stretched the hair front to back).

hair model space (placed on the 001 face base: p = place_scale * (source - source_ear) + target_ear) ->
the 002 face's model space: q = k * p + c. The assembler puts the fit into the hair's binds, which hold the
001 head bone; the face's head bone sits elsewhere, so the fit stored is q - (head_002 - head_001).
Only the male face: human_female_002 keeps its own cranium (from the female body), which pokes through
hair_001's bangs at this fit (the face is smaller, scale 0.849), so it keeps the skull fit.
Writes the hair's normalization.json "face_fits": {face id: {transform_blender, transform_godot, ...}}; the
assembler's hair_fit() takes it before the face's own hair_fit.

    blender -b --factory-startup -P tools/asset_gen/character_pipeline/hair_v2/hair_face_fits.py -- hair_001 human_male_002
(any Python with numpy also runs it: python hair_face_fits.py hair_001 ...)
"""
import hashlib
import json
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[4]
V2 = ROOT / 'assets/characters/v2'
FACE_GLB = 'assets/characters/tripo/base/standard_male/002/face.glb'
# face.glb -> hair_001's source (Blender axes), solved by ICP over every vertex (similarity, rotation identity).
FACE_GLB_TO_SOURCE = {'source': 'assets/characters/tripo/hair/001-test/model.glb', 'scale': 1.0234245,
                      'offset': [-0.0025924, 0.0, 0.0348844]}


def head_bone(glb):
    """The 'head' joint's rest position (Blender axes) from its inverse bind matrix."""
    data = Path(glb).read_bytes()
    n = struct.unpack('<I', data[12:16])[0]
    gltf = json.loads(data[20:20 + n])
    binary = data[20 + n + 8:]
    nodes = gltf['nodes']
    for skin in gltf['skins']:
        for k, joint in enumerate(skin['joints']):
            if nodes[joint].get('name') != 'head':
                continue
            acc = gltf['accessors'][skin['inverseBindMatrices']]
            view = gltf['bufferViews'][acc['bufferView']]
            start = view.get('byteOffset', 0) + acc.get('byteOffset', 0) + k * 64
            m = np.array(struct.unpack('<16f', binary[start:start + 64])).reshape(4, 4).T
            g = np.linalg.inv(m)[:3, 3]
            return np.array([g[0], -g[2], g[1]])
    raise SystemExit(f'no head joint in {glb}')


def main():
    argv = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else sys.argv[1:]
    hair_id, faces = argv[0], argv[1:]
    hair_dir = V2 / 'hair' / hair_id
    path = hair_dir / 'normalization.json'
    hair = json.loads(path.read_text(encoding='utf-8'))
    if hair['source_glb'] != FACE_GLB_TO_SOURCE['source']:
        raise SystemExit(f"{hair_id}'s source is not face.glb's head: {hair['source_glb']}")
    place = hair['scale']
    source_ear, target_ear = np.array(hair['source_ear']), np.array(hair['target_ear'])
    s, t = FACE_GLB_TO_SOURCE['scale'], np.array(FACE_GLB_TO_SOURCE['offset'])
    hair_head = head_bone(hair_dir / 'model.glb')
    fits = {}
    for face_id in faces:
        face_dir = V2 / 'face' / face_id
        norm = json.loads((face_dir / 'normalization.json').read_text(encoding='utf-8'))
        ff = norm['face_fit']
        # p -> source -> face.glb -> the face: q = k * p + c
        k = ff['scale'] / (place * s)
        c = np.array(ff['offset']) + ff['scale'] * (source_ear - target_ear / place - t) / s
        c[0] = 0.0  # symmetric (face_fit's chin / nose sit within 0.5 mm of the midline)
        shift = head_bone(face_dir / 'model.glb') - hair_head
        origin = c - shift
        fits[face_id] = {
            'scale': round(float(k), 6),
            'note': "hair model space -> the face's (its head bone at the hair's): v' = scale * v + origin; godot: "
                    "the same as a transform, put into the hair's skin binds (bind * T), in place of the face's hair_fit",
            'head_shift': [round(float(v), 6) for v in shift],
            'transform_blender': {'origin': [round(float(v), 6) for v in origin],
                                  'columns': [[round(float(k), 6), 0, 0], [0, round(float(k), 6), 0], [0, 0, round(float(k), 6)]]},
            'transform_godot': {'origin': [round(float(origin[0]), 6), round(float(origin[2]), 6), round(float(-origin[1]), 6)],
                                'columns': [[round(float(k), 6), 0, 0], [0, round(float(k), 6), 0], [0, 0, round(float(k), 6)]]},
        }
        print(f'{hair_id} on {face_id}: scale {k:.5f} origin {origin.round(6).tolist()}')
    hair['face_fits'] = {
        'why': "the 002 face bases' face is this hair's Tripo head (face.glb): the hair sits on them as on that head, "
               "uniformly scaled, not stretched by the face's skull fit (hair_fit)",
        'face_glb': FACE_GLB,
        'face_glb_sha256': hashlib.sha256((ROOT / FACE_GLB).read_bytes()).hexdigest(),
        'face_glb_to_source': FACE_GLB_TO_SOURCE,
        'tool': 'tools/asset_gen/character_pipeline/hair_v2/hair_face_fits.py',
        'faces': fits,
    }
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(hair, f, ensure_ascii=False, indent=2)
        f.write('\n')


if __name__ == '__main__':
    main()
