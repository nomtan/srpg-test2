"""Bakes scripts/character_edit/mini_drawn_eyes.png: the outlines of the eight drawn eye shapes (目の形 8 to 15).

Every eye is traced as contours in the eye's own coordinates, as in mini.gdshader: x from the nose (-1) to the temple
(+1), y up, both in half-widths. The shader squeezes y to open and shut the lids, and paints the iris itself.

Channels: R distance to the ink of the lid and lower line, G distance to the white of the eye (both signed, .5 on the
edge, brighter inside), B shade of the lid on the white, A how strongly the skin is darkened by folds and bags.

    python3 tools/bake_mini_drawn_eyes.py [--preview out.png]
"""
import sys
from pathlib import Path

import cv2
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "scripts/character_edit/mini_drawn_eyes.png"
CELL = (384, 312)            # one eye; the atlas is 4 x 2
LEFT, RIGHT = -1.35, 1.35    # what a cell shows. Keep in step with DRAWN_* in mini.gdshader
LOW, HIGH = -1.0, 1.2
FINE = 1600                  # width the contours are filled at
REACH = 0.16                 # distance that takes a channel from the edge to 0 or 1
TALL = 1.15                  # the default face opens the lids to .84: traced heights are made up for it

# over, under: upper and lower edge of the lid's ink, nose to temple. wing: from the tip down to where the ink ends.
# white: on from the end of `under`, down the temple side and back along the bottom to the nose.
# line: lower lid, temple to nose, and its width. spikes, ticks: small lashes from root to point, with the root's width.
# faint: folds and bags, with width and strength.
EYES = [
    {   # 01 ツリ目三白眼
        "over": [(-1.08, -.29), (-.9, -.02), (-.7, .15), (-.4, .28), (0, .40), (.4, .46), (.8, .49), (1.08, .50)],
        "under": [(-1.08, -.29), (-.9, -.14), (-.7, -.05), (-.4, .1), (0, .21), (.35, .245), (.73, .265)],
        "wing": [(1.08, .50), (.95, .25), (.8, -.02), (.62, -.28), (.46, -.42)],
        "white": [(.73, .265), (.68, 0), (.57, -.25), (.42, -.42), (.2, -.54), (0, -.59), (-.3, -.60), (-.65, -.56), (-.9, -.42), (-.97, -.3), (-.95, -.17)],
        "line": ([(.68, -.06), (.59, -.26), (.42, -.43), (.2, -.555), (0, -.605), (-.3, -.62), (-.68, -.575)], .055),
        "spikes": [((-.78, .08), (-1.09, -.06), .07)],
        "ticks": [((.44, -.42), (.60, -.49), .05), ((.33, -.49), (.42, -.58), .045)],
        "faint": [([(-1.08, .17), (-.8, .34), (-.4, .47), (.15, .56)], .045, .55)],
    },
    {   # 02 キレ目
        "over": [(-1.15, -.31), (-1, -.09), (-.8, .1), (-.4, .26), (0, .36), (.4, .44), (.8, .475), (1.06, .43)],
        "under": [(-1.15, -.31), (-1, -.17), (-.8, -.07), (-.4, .1), (0, .18), (.35, .21), (.70, .245)],
        "wing": [(1.06, .43), (.93, .24), (.8, -.02), (.65, -.28), (.45, -.47)],
        "white": [(.70, .245), (.65, 0), (.55, -.25), (.42, -.42), (.2, -.55), (0, -.60), (-.35, -.61), (-.75, -.55), (-1.0, -.42), (-1.03, -.3), (-.97, -.17)],
        "line": ([(.67, -.04), (.58, -.26), (.43, -.44), (.2, -.57), (0, -.62), (-.35, -.63), (-.8, -.56)], .075),
        "spikes": [((-.84, .05), (-1.15, -.13), .07)],
        "ticks": [],
        "faint": [([(-.75, .31), (-.3, .43), (.25, .51)], .04, .5), ([(.86, -.06), (.72, -.32), (.5, -.55), (.2, -.70), (-.1, -.735), (-.45, -.69)], .13, .5),
            ([(-1.17, -.60), (-.9, -.67), (-.68, -.73)], .06, .4)],
    },
    {   # 03 四白眼
        "over": [(-1.1, -.2), (-1, .04), (-.85, .3), (-.5, .53), (-.1, .66), (.15, .68), (.4, .65), (.75, .49), (1.1, .38)],
        "under": [(-1.1, -.2), (-.9, 0), (-.7, .2), (-.4, .37), (0, .465), (.35, .41), (.76, .22)],
        "wing": [(1.1, .38), (.98, .2), (.8, -.08), (.62, -.36)],
        "white": [(.76, .22), (.71, 0), (.64, -.2), (.5, -.48), (.3, -.65), (0, -.73), (-.35, -.73), (-.75, -.65), (-.97, -.48), (-1.04, -.25), (-1, -.1)],
        "line": ([(.73, 0), (.66, -.21), (.51, -.5), (.3, -.67), (0, -.75), (-.35, -.75), (-.8, -.65)], .06),
        "spikes": [((-.88, .2), (-1.08, .03), .07)],
        "ticks": [((.38, -.60), (.55, -.63), .06)],
        "faint": [([(-1.02, .36), (-.8, .55), (-.5, .67), (.05, .765)], .045, .5)],
    },
    {   # 04 切れ長クール目
        "over": [(-1.13, -.24), (-.95, .0), (-.75, .17), (-.4, .28), (0, .33), (.5, .355), (.9, .32), (1.14, .31)],
        "under": [(-1.13, -.24), (-1, -.13), (-.8, -.05), (-.4, .1), (0, .16), (.35, .165), (.76, .17)],
        "wing": [(1.14, .31), (1, .2), (.85, 0), (.7, -.2), (.5, -.33)],
        "white": [(.76, .17), (.7, 0), (.6, -.18), (.48, -.3), (.25, -.46), (0, -.51), (-.4, -.51), (-.75, -.49), (-.95, -.42), (-1.02, -.3), (-.95, -.14)],
        "line": ([(.71, -.02), (.61, -.2), (.48, -.32), (.25, -.48), (0, -.53), (-.4, -.525), (-.82, -.49)], .055),
        "spikes": [((-.82, .09), (-1.09, -.03), .07)],
        "ticks": [((.44, -.34), (.57, -.46), .055), ((.27, -.46), (.37, -.55), .05)],
        "faint": [([(-1.05, .22), (-.85, .35), (-.5, .45), (.15, .5)], .04, .55)],
    },
    {   # 05 ジト目
        "over": [(-1.04, .31), (-.9, .355), (-.3, .365), (.4, .385), (.8, .37), (1.03, .30)],
        "under": [(-1.04, .17), (-.6, .17), (0, .175), (.5, .17), (.82, .17)],
        "wing": [(1.03, .30), (.95, .17), (.87, .08), (.80, -.12)],
        "white": [(.82, .17), (.8, 0), (.74, -.2), (.6, -.42), (.35, -.57), (0, -.64), (-.3, -.63), (-.6, -.54), (-.8, -.42), (-.92, -.2), (-.94, .17)],
        "line": ([(.83, .12), (.815, -.02), (.75, -.21), (.6, -.44), (.35, -.59), (0, -.66), (-.3, -.65), (-.6, -.56), (-.8, -.45)], .055),
        "notch": (-.92, .245),
        "spikes": [], "ticks": [],
        "faint": [([(-1.02, .46), (-.8, .53), (-.4, .56), (-.03, .545)], .045, .55), ([(-1, .75), (-.9, .88), (-.68, .96)], .07, .28)],
    },
    {   # 06 死んだ魚の目
        "over": [(-1.02, .345), (-.7, .43), (-.1, .45), (.5, .435), (.8, .38), (.92, .31), (1.0, .21)],
        "under": [(-1.03, .21), (-.7, .235), (0, .24), (.4, .225), (.73, .2)],
        "wing": [(1.0, .21), (.9, .12), (.78, -.12), (.63, -.30)],
        "white": [(.73, .2), (.72, 0), (.66, -.2), (.5, -.4), (.3, -.52), (0, -.55), (-.4, -.54), (-.7, -.5), (-.88, -.35), (-.94, -.1), (-.93, .22)],
        "line": ([(.40, -.535), (.2, -.56), (0, -.575), (-.4, -.565), (-.72, -.515)], .055),
        "notch": (-.90, .285),
        "spikes": [], "ticks": [],
        "faint": [([(-1.02, .52), (-.8, .62), (-.4, .66), (.05, .63)], .045, .5), ([(.33, -.60), (-.1, -.65), (-.55, -.61)], .075, .5)],
    },
    {   # 07 眠たげタレジト目
        "over": [(-.98, .24), (-.75, .33), (-.4, .355), (0, .33), (.4, .26), (.8, .16), (1.03, .05)],
        "under": [(-1.0, .08), (-.85, .1), (-.6, .12), (-.2, .11), (.3, .07), (.5, .04), (.74, -.02)],
        "wing": [(1.03, .05), (.9, -.04), (.8, -.17), (.66, -.30)],
        "white": [(.74, -.02), (.7, -.15), (.6, -.32), (.4, -.45), (.1, -.50), (-.2, -.47), (-.6, -.41), (-.85, -.32), (-.94, -.15), (-.92, .09)],
        "line": ([(.73, -.12), (.61, -.33), (.4, -.47), (.1, -.52), (-.2, -.49), (-.65, -.41)], .045),
        "notch": (-.84, .185),
        "spikes": [], "ticks": [],
        "faint": [([(-.94, .44), (-.6, .51), (.05, .49)], .045, .55), ([(-.96, .7), (-.8, .83), (-.48, .9)], .07, .28), ([(.72, -.36), (.4, -.56), (.1, -.62), (-.32, -.57)], .05, .35)],
    },
    {   # 08 見下しツリ半目
        "over": [(-1.09, -.13), (-.95, .05), (-.7, .25), (-.3, .37), (.1, .42), (.6, .43), (.95, .43), (1.16, .49)],
        "under": [(-1.09, -.13), (-.9, -.02), (-.7, .04), (-.4, .14), (0, .2), (.3, .225), (.72, .22)],
        "wing": [(1.16, .49), (1.02, .3), (.85, .07), (.7, -.12), (.57, -.25)],
        "white": [(.72, .22), (.68, 0), (.58, -.2), (.4, -.36), (.15, -.46), (-.1, -.48), (-.5, -.45), (-.8, -.37), (-.96, -.25), (-.97, -.08)],
        "line": ([(.69, -.02), (.59, -.21), (.41, -.375), (.15, -.48), (-.1, -.50), (-.5, -.47), (-.72, -.42)], .05),
        "spikes": [((-.8, .18), (-1.06, .08), .07)],
        "ticks": [((.41, -.36), (.53, -.42), .05)],
        "faint": [([(-1.02, .24), (-.7, .42), (-.3, .5), (.12, .545)], .045, .55), ([(-1.04, .54), (-.85, .75), (-.48, .87)], .07, .28)],
    },
]


def smooth(points, per=14):
    """A centripetal Catmull-Rom curve through the points."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for a, b, c, d in zip(p, p[1:], p[2:], p[3:]):
        t0 = 0.0
        t1 = t0 + np.linalg.norm(b - a) ** .5
        t2 = t1 + np.linalg.norm(c - b) ** .5
        t3 = t2 + np.linalg.norm(d - c) ** .5
        t = np.linspace(t1, t2, per, endpoint=False)[:, None]
        a1 = (t1 - t) / (t1 - t0) * a + (t - t0) / (t1 - t0) * b
        a2 = (t2 - t) / (t2 - t1) * b + (t - t1) / (t2 - t1) * c
        a3 = (t3 - t) / (t3 - t2) * c + (t - t2) / (t3 - t2) * d
        b1 = (t2 - t) / (t2 - t0) * a1 + (t - t0) / (t2 - t0) * a2
        b2 = (t3 - t) / (t3 - t1) * a2 + (t - t1) / (t3 - t1) * a3
        out.append((t2 - t) / (t2 - t1) * b1 + (t - t1) / (t2 - t1) * b2)
    return np.vstack(out + [p[-2][None]])


SCALE = FINE / (RIGHT - LEFT)
SIZE = (FINE, round((HIGH - LOW) * SCALE))


def fill(mask, points):
    p = (np.asarray(points, float) * (1, TALL) - (LEFT, 0)) * (1, -1) + (0, HIGH)
    cv2.fillPoly(mask, [np.round(p * SCALE * 16).astype(np.int32)], 255, cv2.LINE_8, 4)


def band(points, width, start=0.0, end=0.0):
    """Outline of a curve that is `width` wide in the middle and thins to `start` and `end` times that."""
    p = smooth(points)
    run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    run /= run[-1]
    side = np.gradient(p, axis=0)
    side = np.c_[-side[:, 1], side[:, 0]] / np.linalg.norm(side, axis=1)[:, None]
    fat = width * .5 * np.minimum(1, np.minimum(start + run * 5, end + (1 - run) * 3))[:, None]
    return np.vstack([p + side * fat, (p - side * fat)[::-1]])


def distance(mask):
    inside = cv2.distanceTransform(mask, cv2.DIST_L2, 5) - cv2.distanceTransform(255 - mask, cv2.DIST_L2, 5)
    return np.clip(.5 + inside / SCALE / REACH * .5, 0, 1).astype(np.float32)


def bake(eye):
    blank = lambda: np.zeros((SIZE[1], SIZE[0]), np.uint8)
    over, under, wing, white = (smooth(eye[key]) for key in ("over", "under", "wing", "white"))
    ink = blank()
    # The inner edge of the wing is the temple side of the white, down to the height at which the wing ends.
    inner = white[white[:, 1] >= wing[-1][1]]
    inner = inner[:np.argmax(np.diff(inner[:, 0], append=-9) < -.3) + 1] if len(inner) else inner
    notch = [eye["notch"]] if "notch" in eye else []
    fill(ink, np.vstack([over, wing[1:], inner[::-1], under[::-1]] + ([np.array(notch)] if notch else [])))
    line, width = eye["line"]
    fill(ink, band(line, width, .2, .1))
    for root, point, width in eye["spikes"] + eye["ticks"]:
        root, point = np.array(root), np.array(point)
        side = np.array([-(point - root)[1], (point - root)[0]]) / np.linalg.norm(point - root) * width * .5
        fill(ink, [root + side, point, root - side])
    sclera = blank()
    fill(sclera, np.vstack([under[under[:, 0] > white[-1][0]], white[1:]]))
    shade = blank()
    low = under - (0, .215)
    fill(shade, np.vstack([under + (0, .1), low[::-1]]))
    faint = np.zeros((SIZE[1], SIZE[0]), np.float32)
    for points, width, strength in eye["faint"]:
        one = blank()
        fill(one, band(points, width, .1, .0))
        soft = cv2.GaussianBlur(one, (0, 0), width * SCALE * .16)
        faint = np.maximum(faint, soft.astype(np.float32) / 255 * strength)
    layers = [distance(ink), distance(sclera), shade.astype(np.float32) / 255, faint]
    return np.dstack([cv2.resize(layer, CELL, interpolation=cv2.INTER_AREA) for layer in layers])


def main():
    cells = [bake(eye) for eye in EYES]
    atlas = np.vstack([np.hstack(cells[:4]), np.hstack(cells[4:])])
    rgba = np.round(atlas * 255).astype(np.uint8)
    cv2.imwrite(str(OUT), cv2.cvtColor(rgba, cv2.COLOR_RGBA2BGRA))
    # The curves that expressions and lashes measure the lids by: height = a + b*x + c*x*x.
    for name, key, low, high in (("DRAWN_TOP", "under", -.95, .8), ("DRAWN_BOTTOM", "white", -.8, .62)):
        print(name)
        for eye in EYES:
            p = smooth(eye[key])
            if key == "white":
                p = p[p[:, 1] < min(p[:, 1]) + .4]
            p = p[(p[:, 0] > low) & (p[:, 0] < high)]
            c, b, a = np.polyfit(p[:, 0], p[:, 1] * TALL, 2)
            print("\tvec3(%.2f,%.2f,%.2f)," % (a, b, c))
    if "--preview" in sys.argv:
        ink, white, shade, faint = (atlas[..., i:i + 1] for i in range(4))
        cut = lambda x: np.clip((x - .5) * 20 + .5, 0, 1)
        out = np.full(atlas.shape[:2] + (3,), (255, 218, 180), float)
        out = out * (1 - faint * .6)
        out = out * (1 - cut(white)) + cut(white) * (np.array((252, 252, 252)) - shade * 45)
        out = out * (1 - cut(ink)) + cut(ink) * np.array((67, 30, 25))
        cv2.imwrite(sys.argv[sys.argv.index("--preview") + 1], out[..., ::-1].astype(np.uint8))


if __name__ == "__main__":
    main()
