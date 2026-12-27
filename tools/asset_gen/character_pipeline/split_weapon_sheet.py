"""Split the Tripo weapon sheets, three weapons in one mesh, into the mini body's weapons.

Usage: python split_weapon_sheet.py [weapon ...]      (default: all of WEAPONS)

Reads assets/characters/tripo/weapon/kingdom/model-<n>.glb, which are never changed, and writes <weapon>.glb beside
them, each with an atlas of its own, at the size the mini body (1 m tall) carries it.

A weapon lies in the frame of the hand that holds it (mini_combat.gd): the palm at the origin, +Y to the tip, +X the
way the edge looks. The shield: +Y up, +Z its face, its flat back at z 0. The bow: in bow units (SwordCombat.BOW_SCALE),
+Y the upper limb, +X the string, which is left out: BowShotFx draws a live one.
The gauntlets are both in one mesh, put on the arms of the mini base at rest; mini.gdshader poses them like a sleeve.
"""
import os
import sys

import numpy as np

import extract_mini_headgear as kit

FOLDER = os.path.join(kit.ROOT, "assets/characters/tripo/weapon/kingdom")
kit.SIZE = 2048

# sheet; rows: the heights of the weapon on its sheet; grip: where along it (sheet x) the palm goes.
# slim: from where to where the handle is wrapped, and how much thinner it is made, for the mini's small fists to close on it.
# tip: from the palm to the tip; length: the whole of it, foot of which is below the palm. mini_arsenal.gd's TIPS, STAFF_FOOT
# and SHIELD_FOOT, and the TIP and FOOT of mini_axe.gd and mini_spear_prop.gd, are these.
# stretch: a plain length of the shaft, from the foot up at the size of "drawn", that is lengthened to make up "length":
# neither the shaft gets thicker nor the head larger.
WEAPONS = {
    "sword": {"sheet": 1, "rows": (.75, 1.1), "grip": -.231, "tip": .6075, "straight": True},
    "shield": {"sheet": 1, "rows": (.27, .75), "height": .5531, "grip_height": .3167},
    "greatsword": {"sheet": 1, "rows": (-.1, .27), "grip": -.245, "tip": .9281, "straight": True, "slim": (-.372, -.218, .72)},
    "spear": {"sheet": 2, "rows": (.70, 1.1), "length": 1.38, "foot": .46, "drawn": 1.20, "stretch": (.21, .72)},
    "gauntlets": {"sheet": 2, "rows": (.30, .70)},
    "axe": {"sheet": 2, "rows": (-.1, .30), "grip": -.186, "tip": 1.06},
    "dagger": {"sheet": 3, "rows": (.75, 1.1), "grip": -.144, "tip": .4309, "straight": True},
    "bow": {"sheet": 3, "rows": (.35, .75), "length": .98},
    "staff": {"sheet": 3, "rows": (-.1, .35), "length": 1.0875, "foot": .5625, "drawn": .87, "stretch": (.12, .53)},
}
# The string of the bow on its sheet: its height, half its thickness and half its length.
STRING = (.4347, .0052, .335)

# The gauntlets on the sheet: the hand is bent back at the wrist by BEND degrees about (x, z) WRIST.
WRIST = (.015, .008)
BEND = 20.
# On the mini's arm, distances from the shoulder along it: the rim of the cuff, the wrist and the size of the fist.
CUFF, WRIST_AT, HAND = .105, .198, .84
# The middle of the mini's arm off that line, towards the back of the hand and the thumb, at distances along it.
MIDDLE = np.array([(.10, .004, -.018), (.15, .006, -.015), (.19, .010, -.004), (.23, .008, .008), (.31, .006, .010)])


def turned(verts, across, up):
    """The vertices with +X and +Y along these axes of the sheet."""
    frame = np.array([across, up, np.cross(across, up)], float)
    return [verts[0] @ frame.T, verts[1] @ frame.T, verts[2]]


def blade(verts, spec):
    pos = verts[0]
    low, high = pos[:, 0].min(), pos[:, 0].max()
    if "length" in spec:
        scale = spec.get("drawn", spec["length"]) / (high - low)
        grip = low + spec["foot"] / scale
    else:
        grip = spec["grip"]
        scale = spec["tip"] / (high - grip)
    near = pos[np.abs(pos[:, 0] - grip) < .03]
    axis = (near[:, 1:].min(0) + near[:, 1:].max(0)) / 2
    pos = pos - [grip, axis[0], axis[1]]
    normal = verts[1]
    if "slim" in spec:
        start, end, thin = spec["slim"]
        ease = np.clip(np.minimum(pos[:, 0] + grip - start, end - pos[:, 0] - grip) / .012, 0, 1)
        pos[:, 1:] *= (1 - (1 - thin) * ease)[:, None]
    if spec.get("straight"):  # drawn a little aslant
        tip = pos[pos[:, 0].argmax()]
        angle = -np.arctan2(tip[1], tip[0])
        spin = np.array([[np.cos(angle), -np.sin(angle), 0], [np.sin(angle), np.cos(angle), 0], [0, 0, 1]])
        pos, normal = pos @ spin.T, normal @ spin.T
    pos = pos * scale
    if "stretch" in spec:
        start, end = spec["stretch"]
        along = pos[:, 0] - pos[:, 0].min()
        more = spec["length"] - spec["drawn"]
        pos[:, 0] = along + np.clip((along - start) / (end - start), 0, 1) * more - spec["foot"]
    return turned([pos, normal, verts[2]], (0, -1, 0), (1, 0, 0))


def shield(verts, spec):
    pos = verts[0]
    low, high = pos.min(0), pos.max(0)
    scale = spec["height"] / (high[1] - low[1])
    pos = (pos - [(low[0] + high[0]) / 2, low[1], low[2]]) * scale - [0, spec["grip_height"], 0]
    return [pos, verts[1], verts[2]]


def bow(verts, spec):
    pos = verts[0]
    scale = spec["length"] / np.ptp(pos[:, 0])
    grip = pos[np.abs(pos[:, 0]) < .03]
    middle = (grip.min(0) + grip.max(0)) / 2
    pos = (pos - [(pos[:, 0].min() + pos[:, 0].max()) / 2, middle[1], middle[2]]) * scale
    print("  string %.3f from the grip, its ends %.3f up and down" % ((middle[1] - STRING[0]) * scale, STRING[2] * scale))
    return turned([pos, verts[1], verts[2]], (0, -1, 0), (1, 0, 0))


def without_string(verts, faces):
    pos = verts[0]
    string = (np.abs(pos[:, 1] - STRING[0]) < STRING[1]) & (np.abs(pos[:, 2]) < STRING[1]) & (np.abs(pos[:, 0]) < STRING[2])
    return faces[~string[faces].all(1)]


def gauntlets(verts, faces):
    pos, normal = verts[0].copy(), verts[1].copy()
    right = pos[:, 1] < .5  # the thumb of the lower one is on top: a right hand, seen from its back
    ease = np.clip((.045 - pos[:, 0]) / .06, 0, 1)
    ease = ease * ease * (3 - 2 * ease)
    angle = np.radians(BEND) * ease
    x, z = pos[:, 0] - WRIST[0], pos[:, 2] - WRIST[1]
    c, s = np.cos(angle), np.sin(angle)
    pos[:, 0], pos[:, 2] = c * x + s * z, c * z - s * x
    normal[:, 0], normal[:, 2] = c * normal[:, 0] + s * normal[:, 2], c * normal[:, 2] - s * normal[:, 0]
    out_pos, out_normal = np.empty_like(pos), np.empty_like(normal)
    for mask, side in ((right, -1.), (~right, 1.)):
        p, n = pos[mask], normal[mask]
        row = (p[:, 1].min() + p[:, 1].max()) / 2
        fore = p[:, 0] < 0
        # The mini's forearm is short: the cuff is shortened, never the hand.
        short = (WRIST_AT - CUFF) / -p[:, 0].min()
        print("  cuff at %.2f of its length" % (short / HAND))
        along = WRIST_AT + p[:, 0] * np.where(fore, short, HAND)
        n = n / np.stack([np.where(fore, short, HAND), np.full(len(p), HAND), np.full(len(p), HAND)], 1)
        n /= np.linalg.norm(n, axis=1)[:, None]
        # Middle of the hand's thickness on the sheet once straightened.
        level = np.interp(p[:, 0], [-.10, 0., .06], [-.004, .004, .022])
        back = (p[:, 2] - level) * HAND + np.interp(along, MIDDLE[:, 0], MIDDLE[:, 1])
        thumb = (p[:, 1] - row) * -side * HAND + np.interp(along, MIDDLE[:, 0], MIDDLE[:, 2])
        frame = np.array([(side, -1, 0), (side, 1, 0), (0, 0, np.sqrt(2))]) / np.sqrt(2)
        out_pos[mask] = np.stack([along, back, thumb], 1) @ frame + [side * .111, .60, .012]
        out_normal[mask] = np.stack([n[:, 0], n[:, 2], n[:, 1] * -side], 1) @ frame
    return [out_pos, out_normal, verts[2]]


def main(names):
    for name in names:
        spec = WEAPONS[name]
        print(name)
        verts, faces, paint = kit.load(os.path.join(FOLDER, "model-%d.glb" % spec["sheet"]))
        height = verts[0][faces][:, :, 1].mean(1)
        verts, faces = kit.compact(verts, faces[(height > spec["rows"][0]) & (height < spec["rows"][1])])
        if name == "bow": verts, faces = kit.compact(verts, without_string(verts, faces))
        if name == "shield": placed = shield(verts, spec)
        elif name == "bow": placed = bow(verts, spec)
        elif name == "gauntlets": placed = gauntlets(verts, faces)
        else: placed = blade(verts, spec)
        uv = kit.pack(verts, faces)
        maps, inside = kit.raster(uv, faces, verts[2])
        image = np.zeros((kit.SIZE, kit.SIZE, 3))
        image[inside] = kit.sample(paint, maps[inside])
        known = kit.bleed(image, inside, kit.GUTTER)
        image[~known] = image[inside].mean(0)
        path = os.path.join(FOLDER, name + ".glb")
        kit.save(path, [placed[0], placed[1], uv], faces, np.ones((len(uv), 3)), image)
        print("  %d faces, %d KB, x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (len(faces), os.path.getsize(path) // 1024,
            *np.stack([placed[0].min(0), placed[0].max(0)], 1).ravel()))


if __name__ == "__main__":
    main(sys.argv[1:] or list(WEAPONS))
