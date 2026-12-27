"""Bakes scripts/character_edit/mini_shoulder_cloth.png: the border of the cloth on the pauldrons of armour 0012.

The source painted that cloth only on the front half of each pauldron. This lifts its border off there and straightens
it, 14 to 98 degrees round the shoulder across and 34 mm above to 18 mm below its lower edge down, the left shoulder
first. shoulder_drape() in mini.gdshader lays it on over the back: keep the numbers in step.

    python tools/bake_mini_shoulder_cloth.py [out.png]
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT/"assets/characters/tripo/armor/0012"
OUT = ROOT/"scripts/character_edit/mini_shoulder_cloth.png"


def ss(a, b, x):
    t = np.clip((x-a)/(b-a), 0, 1)
    return t*t*(3-2*t)


def load():
    data = (SOURCE/"model.glb").read_bytes()
    size = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20+size])
    blob = data[28+size:]

    def read(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        kind = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        start = view.get("byteOffset", 0)+a.get("byteOffset", 0)
        step = view.get("byteStride", 0) or wide*np.dtype(kind).itemsize
        raw = np.lib.stride_tricks.as_strided(np.frombuffer(blob, np.uint8)[start:], (a["count"], wide*np.dtype(kind).itemsize), (step, 1))
        return np.frombuffer(raw.tobytes(), kind).reshape(-1, wide)

    part = doc["meshes"][0]["primitives"][0]
    points = read(part["attributes"]["POSITION"]).astype(np.float32)
    faces = read(part["indices"]).reshape(-1, 3)
    # As cut() in mini_robe.gd places it.
    points[:, 2] -= .055
    points[:, 2] -= .018*ss(.13, .28, abs(points[:, 0]))
    return points, faces, read(part["attributes"]["TEXCOORD_0"])[faces]


co, T, U = load()
img = np.asarray(Image.open(next(SOURCE.glob("*_basecolor.jpg"))).convert("RGB")).astype(np.float32)
H, W = img.shape[:2]


# The paint seen from outside, by angle round the axis of the shoulder and height.
def cyl(side,ths,ys):  # ys: (rows,cols)
    P=co*[side,1,1];out=np.zeros(ys.shape+(3,),np.float32);dep=np.full(ys.shape,-1.)
    A=P[T]; ok=(A[:,:,0].max(1)>.09)&(A[:,:,1].max(1)>.58)&(A[:,:,1].min(1)<.68)
    for t in np.where(ok)[0]:
        p=A[t];e1=p[1]-p[0];e2=p[2]-p[0]
        th=np.degrees(np.arctan2(p[:,2]+.005,p[:,0]-.125))
        if th.max()-th.min()>150: continue
        cs=np.where((ths>=th.min()-1)&(ths<=th.max()+1))[0]
        if not len(cs): continue
        a=np.radians(ths[cs]);D=np.stack([np.cos(a),0*a,np.sin(a)],1)
        h=np.cross(D,e2);det=h@e1;det=np.where(abs(det)<1e-12,1e-12,det)
        O=np.stack([np.full((len(ys),len(cs)),.125),ys[:,cs],np.full((len(ys),len(cs)),-.005)],-1)
        s=O-p[0];u=(s*h).sum(-1)/det;q=np.cross(s,e1);v=(q*D).sum(-1)/det;d=(q@e2)/det
        m=(u>=-1e-3)&(v>=-1e-3)&(u+v<=1.002)&(d>dep[:,cs])&(d>0)&(d<.11)
        if not m.any(): continue
        uvt=(1-u-v)[...,None]*U[t,0]+u[...,None]*U[t,1]+v[...,None]*U[t,2]
        c=img[np.clip((uvt[...,1]*H).astype(int),0,H-1),np.clip((uvt[...,0]*W).astype(int),0,W-1)]
        r,k=np.where(m);out[r,cs[k]]=c[r,k];dep[r,cs[k]]=d[r,k]
    return out


strips = []
for side in (1, -1):
    # The lower edge of the gold, as a smooth curve.
    t = np.arange(4, 106, 2.)
    ys = np.repeat(np.linspace(.66, .58, 641)[:, None], len(t), 1)
    o = cyl(side, t, ys)
    gold = (o[..., 0]-o[..., 2] > 45) & (ys > .597)
    edge = np.array([ys[np.where(gold[:, k])[0].max(), k] for k in range(len(t))])
    curve = np.polyfit(t-14, edge, 4)
    for _ in range(3):
        keep = abs(np.polyval(curve, t-14)-edge) < .0012
        curve = np.polyfit((t-14)[keep], edge[keep], 4)
    ths = np.linspace(14, 98, 420)
    strips.append(cyl(side, ths, np.polyval(curve, ths-14)[None, :]+np.linspace(.034, -.018, 260)[:, None]))
Image.fromarray(np.concatenate(strips, 1).clip(0, 255).astype(np.uint8)).save(sys.argv[1] if len(sys.argv) > 1 else OUT)
