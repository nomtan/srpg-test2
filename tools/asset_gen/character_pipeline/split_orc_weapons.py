"""Split the sheet of the orcs' weapons, four upright in one mesh, into the mini body's weapons.

Usage: python split_orc_weapons.py [weapon ...]      (default: all of WEAPONS)

Reads assets/characters/tripo/weapon/orc/models.glb, which is never changed, and writes <weapon>.glb beside it, each with
an atlas of its own. As with split_weapon_sheet.py a weapon lies in the frame of the hand that holds it: the palm at the
origin, +Y to the tip, +X the way the edge looks.
"""
import os
import sys

import numpy as np

import extract_mini_headgear as kit

FOLDER = os.path.join(kit.ROOT, "assets/characters/tripo/weapon/orc")
SHEET = "models.glb"
kit.SIZE = 2048

# columns: where it stands on the sheet (x). foot, tip: how far it reaches below and above the palm; mini_arsenal.gd's
# TIPS and STAFF_FOOT are these (the axe has the foot of mini_axe.gd). thick: its breadth, where its length has the scale 1. grip: the thickness of the
# handle for the fists to close on, from the foot up to "handle" (share of the length), where it runs out into the head.
# balanced: the head is set over the handle, front to back. turned: turns about its length (degrees): the larger bit of
# the axe, and the face of the skull on the staff, to the front (+X). shaft: (share of the length, radius on the sheet) up to
# and within which everything is the handle, as thick as the grip all along. body: the thickness of the club from the grip on,
# the same as far as its end.
WEAPONS = {
    "staff": {"columns": (-1, -.288), "foot": .48, "tip": .66, "thick": .85, "grip": .036, "handle": .46, "turned": 90},
    "sword": {"columns": (-.288, .0215), "foot": .17, "tip": .56, "thick": .88, "grip": .044, "handle": .52, "balanced": True},
    "greatsword": {"columns": (.0215, .229), "foot": .27, "tip": .90, "thick": .84, "grip": .036, "handle": .50, "ease": .22, "body": .105},
    "axe": {"columns": (.229, 1), "foot": .42, "tip": .76, "thick": .88, "grip": .046, "handle": .70, "shaft": (.735, .034), "turned": 180},
}
EASE = .14  # over this share of the length, or the weapon's own "ease", the handle takes on its own thickness


def upright(pos, normal, spec):
    low, high = pos[:, 1].min(), pos[:, 1].max()
    scale = (spec["foot"] + spec["tip"]) / (high - low)
    share = (pos[:, 1] - low) / (high - low)
    # The middle and the thickness of the handle along its length: it is drawn crooked.
    steps = np.linspace(0, 1, 41)
    middle, width = [], []
    wood = np.ones(len(pos), bool)
    if "shaft" in spec: # without the bits hanging down beside it
        # It leans a little: followed from the foot up.
        axis = np.median(pos[share < .1][:, [0, 2]], axis=0)
        path = []
        for at in steps:
            near = pos[np.abs(share - min(at, spec["handle"])) < .045][:, [0, 2]]
            near = near[np.linalg.norm(near - axis, axis=1) < spec["shaft"][1]]
            axis = (near.min(0) + near.max(0)) / 2
            path.append(axis)
        axis = np.stack([np.interp(share, steps, [p[k] for p in path]) for k in (0, 1)], 1)
        wood = np.linalg.norm(pos[:, [0, 2]] - axis, axis=1) < spec["shaft"][1]
    for at in steps:
        near = pos[wood & (np.abs(share - np.clip(at, .05, .95 if "body" in spec else spec["handle"])) < .045)][:, [0, 2]]
        middle.append((near.min(0) + near.max(0)) / 2)
        if spec.get("balanced"):
            head = pos[np.abs(share - at) < .05][:, 2]
            middle[-1][1] = (head.min() + head.max()) / 2
        # Of the club the trunk alone, whatever stands out of it.
        width.append(2 * np.median(np.linalg.norm(near - middle[-1], axis=1)) if "body" in spec else np.ptp(near, axis=0).max())
    middle = np.stack([np.interp(share, steps, [m[k] for m in middle]) for k in (0, 1)], 1)
    width = np.interp(share, steps, width)
    ease = np.clip((spec["handle"] - share) / spec.get("ease", EASE), 0, 1)
    ease = ease * ease * (3 - 2 * ease)
    across = scale * spec["thick"]
    thin = np.minimum(1, spec["grip"] / (width * across))
    factor = across * (1 - ease * (1 - thin))
    if "shaft" in spec: factor = np.where(wood & (share < spec["shaft"][0]), across * thin, across)
    if "body" in spec: factor = (spec["body"] + ease * (spec["grip"] - spec["body"])) / width
    if "shaft" in spec: # the head is set over the handle, front to back
        head = ~wood | (share >= spec["shaft"][0])
        middle[head, 1] = (pos[head, 2].min() + pos[head, 2].max()) / 2
    flat = (pos[:, [0, 2]] - middle) * factor[:, None]
    # The head stands over the top of the handle; the handle itself runs straight through the fists.
    out = np.stack([flat[:, 0], share * (spec["foot"] + spec["tip"]) - spec["foot"], flat[:, 1]], 1)
    normal = normal / np.stack([factor, np.full(len(pos), scale), factor], 1)
    normal /= np.linalg.norm(normal, axis=1)[:, None]
    turn = np.radians(spec.get("turned", 0))
    turn = np.array([[np.cos(turn), 0, np.sin(turn)], [0, 1, 0], [-np.sin(turn), 0, np.cos(turn)]])
    out, normal = out @ turn.T, normal @ turn.T
    return out, normal


def main(names):
    verts, faces, paint = kit.load(os.path.join(FOLDER, SHEET))
    across = verts[0][faces][:, :, 0].mean(1)
    for name in names:
        spec = WEAPONS[name]
        part, tris = kit.compact(verts, faces[(across > spec["columns"][0]) & (across < spec["columns"][1])])
        pos, normal = upright(part[0].astype(float), part[1].astype(float), spec)
        uv = kit.pack(part, tris)
        maps, inside = kit.raster(uv, tris, part[2])
        image = np.zeros((kit.SIZE, kit.SIZE, 3))
        image[inside] = kit.sample(paint, maps[inside])
        known = kit.bleed(image, inside, kit.GUTTER)
        image[~known] = image[inside].mean(0)
        path = os.path.join(FOLDER, name + ".glb")
        kit.save(path, [pos, normal, uv], tris, np.ones((len(uv), 3)), image)
        print("%s: %d faces, %d KB, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (name, len(tris), os.path.getsize(path) // 1024,
            *np.stack([pos.min(0), pos.max(0)], 1).ravel()))


if __name__ == "__main__":
    main(sys.argv[1:] or list(WEAPONS))
