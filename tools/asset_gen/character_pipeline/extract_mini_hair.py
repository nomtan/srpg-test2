"""Cut the hair out of a Tripo mini character whose hair, head and body are one connected mesh.

Usage: python extract_mini_hair.py <model.glb> <hair.glb>

Faces are only selected, and those on the hairline are cut along a smooth contour:
no vertex moves and no surface is added. The hair keeps the coordinates of the whole character (feet at y 0), so its placement in mini_editor.gd is a fit from the source head to the base head.
A face is hair by the colour of its texels. Highlights on the strands are as pale as skin, but they are
islands: only pale faces joined to the body through other pale faces are removed.
Where the hair is as pale as the skin, a source with "creases" is parted along the folds between strands and skin instead;
with a "saturation" as well, the pale faces joined to the skin are parted from the hair beforehand.
The limits in SOURCES were measured on each source, found by the name of its folder; add an entry for another one.
"""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

# Face, ears and throat of the body shared by the later sources, for hair that parts them from each other.
BARE = [((-.04, .66, .1), (.04, .75, .2)), ((.135, .73, -.025), (.16, .77, 0)), ((-.16, .73, -.025), (-.135, .77, 0)),
        ((-.05, .6, .02), (.05, .68, .12))]
# Measured per source, by the name of its folder. Boxes are (low, high) corners.
SOURCES = {
    "mini-ponytail": {
        "saturation": .5, "hue": .035,
        "chest": .60,  # no strand reaches below this
        # The shaded neck is as saturated as hair: below this y, within this radius of x 0 and this z, nothing is hair.
        "neck": (.662, .075, .015),
        # Skin on both sides, as |x|, y, z: the shaded underside of the jaw behind the side locks, the inside of the ears.
        "sided": [((-.001, .60, -.004), (.10, .70, .043)), ((.10, .69, -.003), (.132, .757, .036))],
        # The brow joined to the fringe on the right side. A strand of the fringe hangs just in front of its end.
        "skin": [((-.092, .779, .12), (-.076, .7905, .155)), ((-.076, .779, .12), (-.0575, .7905, .17))],
        # Shaded skin of the right temple beside the side lock. Only faces turned outwards: the lock turns inwards.
        "outwards": [((-.112, .73, .09), (-.098, .803, .133))],
        "hairline": (0, .775, .04),  # between these y and behind this z the cut is smoothed
        "lines": [((-.125, .715, .08), (-.09, .825, .142))],  # the cut is smoothed here too
        "rim": (((-.125, .745, .09), (-.09, .794, .133)), -.1055),  # the inner rim of the right lock ends at this x
    },
    # The skin is paler than the hair even in shadow, so colour alone finds all but the end of the right brow.
    "mini-wolf2": {
        "saturation": .55, "hue": .04,
        "chest": .50,
        # The brow runs obliquely, just behind the strands of the fringe.
        "skin": [((-.082, .785, .11), (-.07, .812, .1265)), ((-.07, .785, .11), (-.0515, .812, .1295)),
                 ((-.0515, .785, .11), (-.04, .812, .1322))],
        "hairline": (.665, .775, .04),  # lower down, smoothing would shorten the strands lying on the shoulders
    },
    # The shaved sides and nape are hair too: as red as the shaded skin of the neck and ears, but darker.
    "mini-2block3": {
        "saturation": .5, "hue": .02, "shaved": (.05, .75),
        "chest": .60,
        # The outer end of the right lashes, joined to the inside of the side lock.
        "skin": [((-.1048, .753, .07), (-.085, .7645, .0895))],
        # An end of the fringe is painted as pale as the forehead just behind it. Unlike the forehead, its faces
        # are turned away from the front or lie before this z.
        "strand": (((-.012, .75, .124), (.04, .805, .15)), .132),
        "hairline": (0, .775, .04),
    },
    "mini-mitsuami": {
        "saturation": .55, "hue": .02,
        "chest": .48,  # the braid hangs down to the chest
        "neck": (.665, .055, 0),
        # The shaded neck parts the face from the body, so the face is named too.
        # Then the right side of the neck, and the rim of the left ear against the lock behind it.
        "skin": [((-.04, .66, .1), (.04, .75, .2)), ((-.06, .66, -.0145), (0, .72, .045)),
                 ((.1065, .7165, -.003), (.128, .7235, .012)), ((.1295, .7217, -.017), (.142, .733, -.003)),
                 ((.138, .735, -.031), (.1495, .752, -.02)), ((.148, .741, -.0295), (.155, .752, -.02)),
                 ((.145, .755, -.028), (.1585, .7835, -.008)), ((.145, .783, -.0235), (.153, .792, -.008)),
                 ((.133, .783, -.018), (.152, .792, .005))],
        # The back of the right ear. Only faces turned to the back: the lock behind it faces the ear.
        "backwards": [((-.158, .745, -.0365), (-.124, .79, -.02)), ((-.135, .72, -.03), (-.10, .74, 0))],
        # The underside of the jaw. Only faces turned down and back: the hair of the nape there turns to the front.
        "jaw": [((-.10, .66, -.015), (.05, .73, .045)), ((.05, .70, -.015), (.104, .73, .045))],
        # The shoulder and the strap of the shirt, in the shade of the braid lying on them.
        "upwards": [((.085, .60, 0), (.125, .6165, .0405)), ((.085, .6165, 0), (.125, .637, .03)),
                    ((.085, .60, -.05), (.125, .647, .001)),
                    ((.05, .635, 0), (.0635, .652, .017)), ((.05, .635, .016), (.0585, .652, .027))],
        # The tie of the braid is as dark as the shirt just behind it.
        "strand": (((.054, .578, .06), (.082, .598, .12)), .082),
        "hairline": (.665, .775, .04),
        "lines": [((.03, .60, -.06), (.13, .66, .07))],
    },
    # The hairline is painted across the faces of the forehead and the temples.
    "mini-allback2": {
        "saturation": .55, "hue": .045,
        "chest": .60,
        "skin": [((-.06, .66, .1), (.06, .80, .2))],
        "hairline": (0, .775, .04),
        "painted": [((-.16, .71, .015), (.16, .88, .20))],  # faces that the edge of the paint crosses are split here
        "lines": [((-.16, .71, .015), (.16, .88, .20))],
    },
    # The hair is as pale as the blushing cheeks and the shaded neck, but every strand meets the skin in a sharp fold.
    # These boxes hold faces known to be hair or skin; the rest follow whichever they join without a fold.
    # A tuft rooted in the lobe of the right ear goes with the ear: without it, its cut end would show.
    "mini-semilong": {
        "creases": {
            "skin": [((-1, 0, -1), (1, .62, 1)), ((-.045, .62, -.02), (.045, .655, .05)),  # body, neck
                     ((-.06, .66, .1), (.06, .74, .155)),  # face, then the forehead behind the fringe
                     ((-.02, .76, .13), (.05, .84, .1565)), ((.05, .81, .125), (.075, .85, .146))],
            "hair": [((-1, .86, -1), (1, 2, 1)), ((-1, .70, -1), (1, 2, -.07)),  # crown, back
                     ((-1, .64, -1), (-.165, 2, 1)), ((.165, .64, -1), (1, 2, 1)),  # sides
                     ((-.04, .748, .16), (.04, 2, 1)), ((-.045, .742, .1505), (-.022, .762, .2)),  # fringe and its tip
                     ((-.15, .60, .01), (-.09, .665, .1)), ((.09, .60, .01), (.15, .665, .1)),  # side locks
                     ((-.12, .655, -.2), (.12, .70, -.075)), ((-.06, .638, -.07), (.06, .656, -.033))],  # nape
        },
        "hairline": (0, 0, 0),  # the folds are the outline
    },
    # The shade under the hair is as red as the shaded neck, but the folds are as sharp as those of the semilong hair.
    "mini-shortbob": {
        "creases": {
            "skin": [((-1, 0, -1), (1, .62, 1)), ((-.045, .62, -.02), (.045, .655, .05)),  # body, neck
                     ((-.085, .69, .09), (.085, .775, .16)), ((-.06, .665, .05), (.06, .70, .13)),  # face, jaw
                     ((.046, .82, .126), (.072, .856, .1385)),  # the forehead in the left gap of the fringe
                     ((.14, .735, -.012), (.17, .782, .016)), ((-.17, .735, -.012), (-.14, .782, .016)),  # ears
                     ((-.1695, .743, -.0182), (-.163, .768, -.012))],  # rear rim of the right ear
            "hair": [((-1, .89, -1), (1, 2, 1)), ((-1, .70, -1), (1, 2, -.07)),  # crown, back
                     ((-1, .64, .04), (-.135, 2, 1)), ((.135, .64, .04), (1, 2, 1)),  # side locks
                     ((-1, .64, -1), (-.12, 2, -.04)), ((.12, .64, -1), (1, 2, -.04)),  # behind the ears
                     ((-.18, .73, -.04), (-.165, .80, -.019)), ((-.18, .7785, -.02), (-.166, .80, -.005)),  # around that rim
                     ((-.12, .655, -.2), (.12, .70, -.06))],  # nape
        },
        "hairline": (0, 0, 0),
    },
    # Skin and scarf are told by colour where they are lit; folds settle the red shade along the hairline and the neck.
    "mini-short": {
        "saturation": .55, "hue": .04,
        "creases": {
            "skin": [((-1, 0, -1), (1, .595, 1)), ((-.045, .595, -.03), (.045, .655, .06)),  # body, neck
                     ((-.06, .66, .09), (.06, .70, .2)), ((-.05, .655, .02), (.05, .69, .1))],  # chin, jaw
            "hair": [((-1, .87, -1), (1, 2, 1)), ((-1, .69, -1), (1, 2, -.06)),  # crown, back
                     ((-1, .79, -1), (-.15, 2, 1)), ((.15, .79, -1), (1, 2, 1)),  # sides
                     ((-.07, .70, .156), (.07, 2, 1)),  # fringe
                     ((-1, .67, .042), (-.121, 2, .1)), ((.121, .67, .042), (1, 2, .1)),  # side locks
                     ((-1, .69, .1), (-.106, 2, 1)), ((.106, .69, .1), (1, 2, 1)),
                     ((-.12, .595, -.2), (.12, .69, -.032)),  # nape, then the locks behind the ears
                     ((-.13, .595, -.06), (-.058, .70, -.002)), ((.058, .595, -.06), (.13, .70, -.002))],
        },
        "hairline": (0, 0, 0),
    },
    # Even the shaded skin is less saturated than the hair. Only the tips of the side locks are painted like the cheek.
    "mini-mash2": {
        "saturation": .6, "hue": .03,
        "chest": .62,
        # The left brow, joined to the fringe just in front of it.
        "skin": [((.0355, .79, .12), (.045, .7975, .1435)), ((.045, .79, .12), (.06, .801, .1395)),
                 ((.06, .79, .11), (.0715, .803, .1365)), ((.0715, .795, .11), (.084, .805, .1285)),
                 ((.084, .795, .105), (.0985, .806, .121))],
        "jaw": [((-.10, .712, -.02), (-.08, .72, -.005)), ((.09, .712, -.018), (.102, .722, -.01))],
        "tips": (((.10, .725, .045), (.132, .7555, .077)), .1775),
        "hairline": (0, 0, 0),
    },
    # Told by colour too. Only the shade behind the lobes of the ears and beside the side locks is as dark as hair.
    "mini-center2": {
        "saturation": .6, "hue": .03,
        "chest": .62,
        "sided": [((.094, .684, -.0055), (.135, .6905, .02))],  # the underside of the lobes
        # The back of the lobes. Only faces turned down and back: the strands of the nape in front of it face forwards.
        "jaw": [((-.14, .684, -.0185), (-.083, .694, .02)), ((-.14, .694, -.03), (-.083, .712, .02)),
                ((.083, .684, -.0185), (.14, .694, .02)), ((.083, .694, -.03), (.14, .712, .02))],
        # The back of the ears, which would show through the rim of the ears of the base.
        "backwards": [((-.149, .704, -.034), (-.10, .7605, -.015)), ((.10, .704, -.034), (.149, .7605, -.015))],
        # The temples, flat against the inside of the side locks.
        "outwards": [((-.1168, .73, .045), (-.11, .80, .095)), ((.11, .73, .045), (.1168, .80, .095))],
        "hairline": (0, 0, 0),
    },
    # Told by colour too. Only the back of the ears is as dark as hair; the strand behind them faces forwards.
    "mini-muzosaparma": {
        "saturation": .6, "hue": .03,
        "chest": .6,
        "backwards": [((-.145, .675, -.034), (-.108, .757, -.015)), ((.108, .675, -.034), (.145, .757, -.015))],
        "hairline": (0, 0, 0),
    },
    # The sources below share one body and one palette: colour alone finds nearly all of the hair.
    # The outline of the fringe and of the temples is painted across large faces, which would leave it jagged.
    "mini-veryshort": {
        "saturation": .6, "hue": .03, "chest": .6,
        # Strands of the fringe painted as pale as the forehead behind them: a highlight on the left, a tip on the right.
        "hair": [((.047, .8505, .133), (.068, .885, .2)), ((.052, .838, .1315), (.068, .8505, .2)),
                 ((-.0745, .8385, .1245), (-.0665, .862, .2)), ((-.0665, .845, .1255), (-.06, .862, .2))],
        # The shade of the side locks, painted on the temples.
        "outwards": [((.112, .74, .046), (.1187, .785, .064)), ((-.1187, .74, .046), (-.112, .785, .064))],
        "painted": [((-.16, .74, .02), (.16, .92, .20))],
        "lines": [((-.16, .74, .02), (.16, .92, .20))],
        "even": (.0045, [((-.11, .81, .09), (.11, .89, .175)),  # fringe, then the temples
                         ((-.145, .74, .02), (-.09, .86, .13)), ((.09, .74, .02), (.145, .86, .13))]),
        "fine": (6, 5, .0046),
        "hairline": (0, 0, 0),
    },
    "mini-asymmetry": {"saturation": .6, "hue": .03, "chest": .6, "hairline": (0, 0, 0)},
    "mini-harfup": {"saturation": .6, "hue": .03, "chest": .5, "hairline": (0, 0, 0)},
    "mini-73part": {"saturation": .6, "hue": .03, "chest": .6, "hairline": (0, 0, 0)},
    # The outline of the fringe is painted across large faces here too.
    "mini-twinodango": {
        "saturation": .57, "hue": .005, "chest": .6,
        # The left end of the fringe is painted as pale as the forehead, which runs obliquely just behind it.
        "hair": [((.088, .789, .0905), (.093, .813, .125)), ((.093, .789, .0868), (.0975, .813, .125)),
                 ((.0975, .787, .082), (.1015, .813, .12)), ((.1015, .785, .077), (.106, .813, .11)),
                 # The strand over the left eye: its tip, then its side, as pale as the forehead well behind it.
                 ((.042, .772, .119), (.054, .792, .14)), ((.034, .78, .1245), (.054, .84, .15)),
                 ((.027, .78, .1262), (.054, .84, .15)), ((.012, .80, .13), (.06, .88, .2))],
        "painted": [((-.14, .72, .03), (.14, .92, .20))],
        "lines": [((-.14, .72, .03), (.14, .92, .20))],
        "even": (.0045, [((-.14, .74, .03), (.14, .89, .20))]),
        "fine": (6, 5, .0046),
        "hairline": (0, 0, 0),
    },
    # The hairline is painted across the faces of the forehead and the temples, as on the allback hair.
    "mini-topknot": {
        "saturation": .56, "hue": .005, "chest": .6,
        "hairline": (0, 0, 0),
        "painted": [((-.16, .71, .015), (.16, .88, .20))],
        "lines": [((-.16, .71, .015), (.16, .88, .20))],
    },
    # The ends of the braids are painted across large faces of the forehead. Finer splits than usual follow their outline.
    "mini-cornrows": {
        "saturation": .55, "hue": .03, "chest": .5,
        "hairline": (0, 0, 0),
        "painted": [((-.18, .71, .015), (.18, .93, .20))],
        "lines": [((-.18, .71, .015), (.18, .93, .20))],
        "fine": (4, 12, .006),
        # The shaded skin under the ears, which would show through the jaw of the base.
        "jaw": [((-.105, .69, -.01), (-.05, .735, .03)), ((.05, .69, -.01), (.105, .735, .03))],
        "skin": [((.10, .70, .005), (.12, .72, .03))],
        "strand": (((-.2, .803, -.01), (.2, .875, .058)), -1),  # the pale scalp between the braids of the temples
    },
    "mini-mohawk": {
        "saturation": .6, "hue": .03, "chest": .6,
        "shade": (.5, .3, 1.1, [((-.3, .76, -.3), (.3, 1.1, .3))]),  # highlights as pale as the shaded neck
        # The head is lower than in the others, and so are the ears.
        "skin": BARE[:1] + BARE[3:] + [((.13, .69, -.04), (.16, .725, 0)), ((-.16, .69, -.04), (-.13, .725, 0))],
        "hairline": (0, 0, 0),
    },
    "orc_warrior_0001": {  # the mohawk of the orc, for the mohawk of the broad human
        "saturation": 0, "dark": .47, "chest": .72, "hairline": (0, 2, 9),
    },
    "mini-odango": {
        "saturation": .6, "hue": .03, "chest": .6,
        "shade": (.53, .55, .82, [((.04, .65, -.2), (.14, .76, -.004))]),  # behind the left ear
        "hairline": (0, 0, 0),
    },
    "mini-twintails": {
        "saturation": .58, "hue": .03, "chest": .5,
        "shade": (.46, .55, .85, [((-.2, .5, -.25), (.2, .72, -.05))]),
        # The forehead between the strands of the fringe, where their shadow is painted as dark as hair.
        "skin": BARE + [((.019, .80, .150), (.0365, .855, .1585)), ((.019, .855, .150), (.0335, .8715, .157))],
        "hairline": (0, 0, 0),
    },
    # The lashes, the hollow of the ears and the nape are as dark as hair, but every strand meets them in a sharp fold.
    "mini-longhair": {
        "saturation": .55, "hue": .005,
        "creases": {
            "skin": [((-1, 0, -1), (1, .35, 1)), ((-.045, .60, -.02), (.045, .66, .05)),  # body, neck
                     ((-.04, .60, 0), (.04, .68, .12)), ((-.052, .655, -.012), (.052, .715, .03)),
                     ((-.06, .665, .09), (.06, .74, .2)), ((-.09, .69, .08), (.09, .76, .126)),  # face
                     ((-.105, .775, .07), (-.09, .80, .0955)),  # outer end of the right lashes
                     ((.135, .725, -.027), (.158, .785, -.012)), ((-.158, .725, -.027), (-.135, .785, -.012))],  # ears
            "hair": [((-1, .89, -1), (1, 2, 1)), ((-1, .35, -1), (1, 2, -.068)), ((-1, .64, -1), (1, 2, -.05)),  # crown, back
                     ((-1, .35, -1), (-.165, 2, 1)), ((.165, .35, -1), (1, 2, 1)),  # sides
                     ((-1, .66, .03), (-.135, 2, 1)), ((.135, .66, .03), (1, 2, 1)),
                     ((-1, .66, -1), (-.12, 2, -.033)), ((.12, .66, -1), (1, 2, -.033)),  # behind the ears, then above
                     ((-1, .7945, -1), (-.12, 2, -.01)), ((.12, .7945, -1), (1, 2, -.01)),
                     ((-.045, .76, .152), (.045, 2, 1)),  # fringe
                     ((-.135, .70, .09), (-.106, .77, 1)), ((-.135, .77, .09), (-.1125, .80, 1)),  # right side lock
                     ((-.115, .70, .102), (-.094, .73, 1)),
                     ((.1135, .70, .055), (1, .85, 1)),  # left side lock
                     ((-.135, .56, .0745), (-.085, .66, 1)), ((.085, .56, .0745), (.135, .66, 1)),  # ends on the shoulders
                     ((-.09, .56, .09), (-.06, .64, 1)), ((.06, .56, .09), (.09, .64, 1))],
            "bright": [((-.045, .76, .1525), (.045, .80, 1)), ((.0185, .755, .1445), (.035, .775, 1)),  # tip of the fringe
                       ((-.0945, .708, .1095), (-.086, .7155, .116))],  # tip of the right side lock
            # The hair around the rims of the ears and under the lobes faces forwards, the back of the ears does not.
            "forwards": [((-.17, .745, -.04), (-.145, .80, -.0226)), ((.145, .745, -.04), (.17, .80, -.0226)),
                         ((-.16, .64, -.045), (-.105, .75, -.008)), ((.105, .64, -.045), (.16, .75, -.008))],
        },
        # The inner outline of the left side lock is painted across large faces of the temple.
        "painted": [((.10, .72, .055), (.125, .83, .0995))],
        "even": (.003, [((.10, .72, .055), (.125, .83, .0995))]),
        "fine": (6, 20, .0031),
        "lines": [((.10, .72, .055), (.125, .83, .0995)),
                  ((-.135, .60, -.05), (-.045, .76, .01)), ((.045, .60, -.05), (.135, .76, .01))],  # sides of the nape
        "hairline": (0, 0, 0),
    },
    # The jaw, the neck and the back of the ears are as dark as the long hair behind them, but the hair faces forwards there.
    "mini-himecut": {
        "saturation": .55, "hue": .03,
        "shade": (.46, .55, .95, [((-.25, .35, -.25), (.25, .72, -.035)), ((-.25, .6, -.25), (.25, .77, -.025))]),
        "creases": {
            "skin": [((-1, 0, -1), (1, .35, 1)), ((-.085, .35, -.04), (.085, .62, .05)),  # body
                     ((-.055, .35, .03), (.055, .655, 1)),
                     ((.10, .35, -.01), (1, .61, .03)), ((-1, .35, -.01), (-.10, .61, .03)),  # arms
                     ((-.035, .655, 0), (.035, .70, .12)), ((-.09, .70, .03), (.09, .725, .05)),  # neck, jaw
                     ((-.04, .66, .1), (.04, .75, .2)), ((-.09, .70, .08), (.09, .743, .12)),  # face
                     ((.13, .74, -.005), (.16, .785, .02)), ((-.16, .74, -.005), (-.13, .785, .02))],  # ears
            "hair": [((-1, .89, -1), (1, 2, 1)), ((-1, .35, -1), (1, 2, -.07)), ((-1, .70, -1), (1, 2, -.045)),  # crown, back
                     ((-1, .35, -1), (-.17, 2, -.05)), ((.17, .35, -1), (1, 2, -.05)),  # sides
                     ((-.05, .82, .15), (.05, 2, 1)),  # fringe
                     ((-.14, .60, .06), (-.10, .70, 1)), ((.10, .60, .06), (.14, .70, 1))],  # side locks
            "bright": [((-.0945, .7135, .107), (-.087, .728, .1115)), ((-.1035, .7215, .0995), (-.0935, .745, .1075)),
                       ((-.106, .728, .1), (-.1, .745, .1045))],  # tip of the right side lock
            "coloured": [((-.2, .785, .018), (.2, 1, 1)), ((-.2, .745, .048), (.2, 1, 1))],  # fringe and side locks
            # The inside of the long hair: on both sides of the neck, behind it, above the shoulders, behind the ears.
            "forwards": [((-.12, .672, -.04), (-.028, .75, .0175)), ((.028, .672, -.04), (.12, .75, .0175)),
                         ((-.03, .668, -.06), (.03, .70, -.005)),
                         ((-.14, .62, -.06), (-.04, .672, -.0075)), ((.04, .62, -.06), (.14, .672, -.0075)),
                         ((-.17, .67, -.06), (-.12, .80, -.0075)), ((.12, .67, -.06), (.17, .80, -.0075))],
        },
        "hairline": (0, 0, 0),
    },
    "mini-sotohane": {
        "saturation": .57, "hue": .005, "chest": .6,
        "shade": (.48, .55, .84, [((-.25, .6, -.25), (.25, .72, -.04)), ((-.25, .6, -.05), (-.06, .70, .03)),
                                  ((.06, .6, -.05), (.25, .70, .03))]),
        "strand": (((.103, .8175, .115), (.116, .834, .127)), -1),  # skin-coloured flecks on the left side lock
        # Chips of the forehead by the end of the right brow, behind the strands of the fringe.
        "skin": [((-.1005, .8155, .12), (-.088, .8215, .135)), ((-.1055, .798, .105), (-.10, .8055, .1135)),
                 ((.07, .810, .125), (.0985, .8195, .142))],  # the left brow, joined to the side lock
        "hair": [((.107, .7575, .0855), (.1084, .7603, .0885))],  # a notch in the outline of that lock
        # The inner outline of the left side lock is painted across large faces of the cheek and the temple,
        # and so is a short stretch of the right one, by the end of the brow.
        "painted": [((.07, .71, .05), (.15, .84, .17)), ((-.112, .795, .10), (-.095, .815, .13))],
        "lines": [((.07, .71, .05), (.15, .84, .17))],
        "even": (.003, [((.07, .71, .05), (.15, .84, .17))]),
        "fine": (6, 20, .0031),
        "hairline": (0, 0, 0),
    },
    # The neck and the braids part the face from the body.
    "mini-osage": {
        "saturation": .6, "hue": .03, "chest": .45,
        "skin": BARE,
        "hairline": (0, 0, 0),
    },
    # Darker than the skin everywhere, even where it is as pale.
    "mini-dread": {
        "saturation": .6, "hue": .03, "chest": .55,
        "shade": (.3, .36, .66, [((-.2, .58, -.2), (.2, .70, .01))]),
        # The throat, then the shaded underside of the lobes of the ears.
        "skin": [((-.06, .6, 0), (.06, .70, .12)), ((.09, .69, .008), (.17, .722, .06)), ((-.17, .685, .014), (-.07, .725, .06)),
                 # The shaded temples above the ears, then the pockets between the ears and the head.
                 ((-.1235, .77, .031), (-.116, .815, .05)), ((.116, .77, .031), (.1235, .815, .05)),
                 ((-.132, .735, .009), (-.10, .775, .032)), ((.10, .735, .009), (.132, .775, .032)),
                 ((-.08, .684, -.006), (-.045, .725, .02))],  # chips left along the right side of the neck
        "hair": [((-.126, .763, .012), (-.12, .771, .019))],  # the hair behind the top of the right ear
        # The top and the back of the ears are as dark as the hair behind them.
        "upwards": [((-.149, .752, .009), (-.116, .782, .046)), ((.116, .752, .009), (.149, .782, .046))],
        "backwards": [((-.149, .70, .004), (-.10, .765, .03)), ((.134, .70, .004), (.149, .765, .03)),
                      ((.10, .70, .007), (.135, .765, .03))],
        "hairline": (0, 0, 0),
    },
    # Grey hair: the skin is more saturated and the armour darker, so that colour alone finds it, even the locks on the shoulders.
    # The hairline is painted across the faces of the forehead and the temples, as on the other allback hair.
    "mini-allback3": {
        "saturation": .2, "grey": .35, "chest": .59,
        "painted": [((-.16, .71, .015), (.16, .90, .20))],
        "lines": [((-.16, .71, .015), (.16, .90, .20))],
        "hairline": (0, 0, 0),
    },
    # Grey too. The tips of the side locks are painted across large faces of the cheeks.
    "mini-short2": {
        "saturation": .2, "grey": .35, "chest": .62,
        # The right brow, joined to the strands of the fringe just in front of it.
        "skin": [((-.095, .76, .10), (-.075, .80, .1235)), ((-.075, .76, .11), (-.06, .78, .123)),
                 ((-.06, .76, .11), (-.045, .78, .127)),
                 ((-.045, .76, .11), (-.032, .775, .1315))],
        # The side of the strand over the right eye, in a shade as red as skin but well in front of the forehead.
        "hair": [((-.08, .752, .1265), (-.066, .80, .16)), ((-.066, .752, .1295), (-.052, .825, .16))],
        "painted": [((-.14, .69, .03), (.14, .90, .20))],
        "lines": [((-.14, .69, .03), (.14, .90, .20))],
        "even": (.0045, [((-.10, .755, .10), (-.03, .84, .17))]),
        "fine": (6, 5, .0046),
        "hairline": (0, 0, 0),
    },
    # The tall women: the hair is greyer than any skin, and brighter than the top under the strands on the chest.
    "long-0001": {
        "saturation": .17, "grey": .42,
        "chest": .43,
        "skin": [((.015, .862, .094), (.071, .8785, .13))],  # the left brow, as grey as the lock that its end touches
        "hairline": (0, 0, 0),
    },
    "long-0002": {
        "saturation": .27, "grey": .42,
        "chest": .43,
        "hairline": (0, 0, 0),
    },
    # Brown hair: darker than any skin, and warmer than the navy top. The skin left along its edge is darkened for the dyes.
    "long-0003": {
        "saturation": 0, "brown": (.62, .02), "darken": .66,
        "chest": .44,
        # The shoulders and the back between the tips of the strands.
        "skin": [((.110, .572, .058), (.135, .607, .073)), ((-.137, .572, .058), (-.111, .607, .073)),
                 ((.026, .532, -.147), (.038, .562, -.136)), ((-.039, .532, -.147), (-.026, .562, -.136))],
        "painted": [((-.10, .84, .025), (.10, .95, .20))],
        "lines": [((-.10, .84, .025), (.10, .95, .20))],
        "hairline": (0, 0, 0),
    },
    "long-0004": {
        "saturation": 0, "brown": (.62, .02), "darken": .66,
        "chest": .41,
        "skin": [((-.078, .743, -.066), (-.048, .779, -.058))],  # the nape beside the loose strands
        "painted": [((-.10, .88, .025), (.10, .96, .20))],
        "lines": [((-.10, .88, .025), (.10, .96, .20))],
        "hairline": (0, 0, 0),
    },
    # Greyer than the skin, as those before.
    "long-0005": {
        "saturation": .236, "grey": .42,
        "chest": .43,
        # The forehead, which the brows part from the face, then the sides of the neck.
        "skin": [((-.05, .84, .08), (.05, .90, .20)), ((-.078, .855, .07), (.078, .882, .20)),
                 ((-.060, .655, .038), (-.049, .705, .076)), ((.048, .67, .038), (.053, .704, .063))],
        "hair": [((-.105, .604, .090), (-.084, .624, .125)), ((.084, .604, .090), (.105, .624, .125))],  # the navy ties of the braids
        "painted": [((-.10, .84, .025), (.10, .95, .20))],
        "lines": [((-.10, .84, .025), (.10, .95, .20))],
        "hairline": (0, 0, 0),
    },
    "long-0006": {
        "saturation": .17, "grey": .42,
        "chest": .49,
        # The right ear, closed in by the strands, then the ends of the brows.
        "skin": [((-.114, .835, -.032), (-.098, .862, -.012)), ((.043, .848, .075), (.075, .865, .105)),
                 ((-.075, .848, .075), (-.043, .872, .112))],
        "hairline": (0, 0, 0),
    },
    "long-0007": {
        "saturation": 0, "brown": (.62, .02), "darken": .66,
        "chest": .43,
        "skin": [((-.060, .845, .080), (-.010, .888, .1085))],  # the right brow, under the lock
        "painted": [((-.06, .84, .025), (.10, .95, .20))],
        "lines": [((-.06, .84, .025), (.10, .95, .20))],
        "hairline": (0, 0, 0),
    },
    # A fair man, whose hair is hardly apart from his skin.
    "long-0008": {
        "saturation": 0, "tan": (.074, .88),
        "shade": [(.28, .15, .66, [((-.20, .53, -.20), (.20, .70, .20)), ((-.08, .70, -.20), (.08, .83, .02))]),
                  (.36, .15, .78, [((.094, .588, .05), (.121, .665, .092))])],  # a strand on the left of the chest
        "chest": .53,
        "sided": [((0, .655, .04), (.06, .669, .0715))],  # the lines of the collarbones
        # The line of the left shoulder, then the tip of the right ear, which the strands close in.
        "skin": [((.108, .670, 0), (.14, .692, .0265)), ((-.14, .85, -.10), (-.11, .91, -.03))],
        "hair": [((-.08, .570, .1105), (-.064, .586, .12))],  # the tip of the right lock
        "clean": {"high": (0, .925), "saturation": (.25, 1), "hue": (.073, 1), "lit": .6, "skin": .94},
        "hairline": (0, 0, 0),
    },
    "long-0009": {
        "saturation": 0, "brown": (.62, .02),
        "chest": .60,
        # The brows, just behind the fringe.
        "sided": [((.012, .845, .07), (.022, .872, .1045)), ((.022, .845, .07), (.035, .872, .1025)), ((.035, .845, .07), (.045, .872, .093)),
                  ((.045, .845, .07), (.055, .872, .09)), ((.055, .845, .07), (.065, .872, .081)),
                  # The dark edge of the ears, and the folds below them.
                  ((.108, .872, -.066), (.14, .888, -.034)), ((.05, .784, -.0088), (.0675, .828, .012)), ((.067, .818, -.0075), (.078, .828, 0))],
        # The strand behind each ear, mostly painted as skin.
        "hair": [((.08, .825, -.11), (.15, .866, -.059)), ((.08, .825, -.06), (.15, .858, -.0535)),
                 ((-.15, .825, -.11), (-.08, .866, -.059)), ((-.15, .825, -.06), (-.08, .858, -.0535))],
        "clean": {"high": (0, .52), "warmth": (-1, .14), "skin": .6},
        "hairline": (0, 0, 0),
    },
    # The red hair of an armour, assets/characters/tripo/armor/long_0003, which goes to hair/long-0010.
    "long_0003": {
        "saturation": .52, "hue": -1,
        "chest": .835,
        "neck": (.858, .0245, -.01),
        # The ear rings, and the strand behind them that is painted as skin.
        "sided": [((.02, .83, -.0135), (.075, .882, .0115)), ((.02, .83, -.0135), (.075, .864, .03))],
        # The tips, mostly painted as the skin behind them.
        "clean": {"saturation": (.52, 1), "hue": (-.5, .02), "lit": .3, "skin": .93},
        "painted": [((-.12, .83, -.12), (.12, 1, .12))],
        "lines": [((-.12, .83, -.12), (.12, 1, .12))],
        "hairline": (0, 0, 0),
    },
}
SMOOTHING = 8
SPLITS = 3
# A source may set its own as "fine": (splits, smoothing, reach). Its cut also fills notches, in skin faces with no edge over the reach.
# Splits that follow the paint leave small faces next to large ones, which smooth into a jagged line. "even": (longest edge, boxes)
# splits all the faces in its boxes down to one size instead.
FOLD = 12  # degrees of a concave fold that weaken the bond between two faces by a factor of e
SPREADING = 6000
ATLAS = 2048


def read_glb(path):
    data = open(path, "rb").read()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + size]), data[28 + size:]


def accessor(doc, blob, index):
    a = doc["accessors"][index]
    view = doc["bufferViews"][a["bufferView"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    kind = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(blob, kind, a["count"] * width, start).reshape(-1, width)


def hair_share(uv, image, limits, centre):
    """Share of the texels sampled on each face, whose centre is given too, that have the colour of hair."""
    reddest, brightest = limits.get("shaved", (0, 1))  # a hue below the first is hair only when darker than the second
    steps = np.array([(i, j, 6 - i - j) for i in range(7) for j in range(7 - i)]) + 1 / 3
    at = np.einsum("sk,nkd->nsd", steps / steps.sum(1, keepdims=True), uv) % 1.
    h, w = image.shape[:2]
    rgb = image[(at[..., 1] * h).astype(int) % h, (at[..., 0] * w).astype(int) % w] / 255.
    high, low = rgb.max(2), rgb.min(2)
    chroma = np.maximum(high - low, 1e-5)
    hue = (rgb[..., 1] - rgb[..., 2]) / chroma / 6.
    if "dark" in limits:
        coloured = high < limits["dark"]  # dark hair on a bright skin of any colour
    elif "brown" in limits:
        # Dark hair next to dark clothes, which are bluer: the brightest it gets, and by how much its red is over its blue.
        brightest, warmth = limits["brown"]
        coloured = (high < brightest) & (rgb[..., 0] - rgb[..., 2] > warmth)
    elif "tan" in limits:
        # Fair hair: yellower than the shaded skin, and darker than the lit one.
        yellowest, brightest = limits["tan"]
        coloured = (hue > yellowest) & (high < brightest)
    elif "grey" in limits:
        # Grey hair is less saturated than the skin instead, and brighter than grey clothes.
        coloured = (chroma / np.maximum(high, 1e-5) < limits["saturation"]) & (high > limits["grey"])
    else:
        coloured = (chroma / np.maximum(high, 1e-5) > limits["saturation"]) & (hue > limits["hue"]) & (high > .2)
        coloured &= (hue > reddest) | (high < brightest)
    if "shade" in limits:
        # In these boxes, hair in the shade is as red and pale as skin, but darker than skin and lighter than clothes.
        # There may be a list of these.
        shades = limits["shade"]
        for least, darkest, lightest, boxes in shades if isinstance(shades, list) else [shades]:
            shaded = (chroma / np.maximum(high, 1e-5) > least) & (high > darkest) & (high < lightest)
            coloured |= shaded & inside(centre, boxes)[:, None]
    return coloured.mean(1)


def components(mask, neighbours):
    label = np.full(len(mask), -1)
    count = 0
    for seed in np.flatnonzero(mask):
        if label[seed] >= 0:
            continue
        label[seed] = count
        stack = [seed]
        while stack:
            for other in neighbours[stack.pop()]:
                if mask[other] and label[other] < 0:
                    label[other] = count
                    stack.append(other)
        count += 1
    return label, count


def adjacency(points, faces):
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    edges = {}
    for i, face in enumerate(weld.ravel()[faces]):
        for a, b in zip(face, np.roll(face, -1)):
            edges.setdefault((min(a, b), max(a, b)), []).append(i)
    neighbours = [[] for _ in faces]
    for shared in edges.values():
        for i in shared:
            neighbours[i] += [j for j in shared if j != i]
    return neighbours


def split(points, normals, uv, faces, image, limits):
    """Split the faces half covered by painted hair, at the middle of their edges, so that a cut can follow the paint."""
    for _ in range(limits.get("fine", (SPLITS,))[0] if "painted" in limits else 0):
        share = hair_share(uv[faces], image, limits, points[faces].mean(1))
        mixed = (share > .02) & (share < .98) & inside(points[faces].mean(1), limits["painted"])
        if "even" in limits:
            longest, boxes = limits["even"]
            at = points[faces]
            mixed |= inside(at.mean(1), boxes)
            mixed &= np.linalg.norm(at - np.roll(at, 1, axis=1), axis=2).max(1) > longest
        _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
        weld = weld.ravel()
        # Edges are named by position, so that faces on both sides of a seam are split alike.
        edge = lambda i, j: (min(weld[i], weld[j]), max(weld[i], weld[j]))
        marked = {edge(i, j) for face in faces[mixed] for i, j in zip(face, np.roll(face, -1))}
        data = np.hstack((points, normals, uv)).astype(float)
        made, added, out = {}, [], []

        def middle(i, j):
            key = (min(i, j), max(i, j))
            if key not in made:
                made[key] = len(data) + len(added)
                added.append((data[i] + data[j]) / 2)
            return made[key]

        for face in faces.tolist():
            cut = [edge(face[k], face[(k + 1) % 3]) in marked for k in range(3)]
            first = cut.index(False) if sum(cut) == 2 else cut.index(True) if any(cut) else 0
            a, b, c = face[first:] + face[:first]
            if sum(cut) == 3:
                ab, bc, ca = middle(a, b), middle(b, c), middle(c, a)
                out += [(a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)]
            elif sum(cut) == 2:
                bc, ca = middle(b, c), middle(c, a)
                out += [(a, b, bc), (a, bc, ca), (ca, bc, c)]
            elif sum(cut) == 1:
                ab = middle(a, b)
                out += [(a, ab, c), (ab, b, c)]
            else:
                out.append((a, b, c))
        data = np.vstack([data] + added)
        points, normals, uv, faces = data[:, :3], data[:, 3:6], data[:, 6:], np.array(out)
    return points, normals, uv, faces


def inside(at, boxes):
    return np.any([((at > low) & (at < high)).all(-1) for low, high in boxes] or [np.zeros(at.shape[:-1], bool)], axis=0)


def select(points, faces, share, limits):
    neighbours = adjacency(points, faces)
    centre = points[faces].mean(1)
    top, radius, depth = limits.get("neck", (0, 0, 0))
    body = (centre[:, 1] < top) & (np.hypot(centre[:, 0], centre[:, 2] - depth) < radius)
    body |= centre[:, 1] < limits["chest"]
    body |= inside(np.column_stack((np.abs(centre[:, 0]), centre[:, 1:])), limits.get("sided", []))
    body |= inside(centre, limits.get("skin", []))
    a, b, c = points[faces].transpose(1, 0, 2)
    normal = np.cross(b - a, c - a)
    body |= inside(centre, limits.get("outwards", [])) & (normal[:, 0] * centre[:, 0] > 0)
    body |= inside(centre, limits.get("upwards", [])) & (normal[:, 1] > 0)
    body |= inside(centre, limits.get("jaw", [])) & (normal[:, 1:] < 0).all(1)
    body |= inside(centre, limits.get("backwards", [])) & (normal[:, 2] < -.45 * np.linalg.norm(normal, axis=1))
    strand = np.zeros(len(faces), bool)
    if "strand" in limits:
        box, depth = limits["strand"]
        strand = inside(centre, [box]) & ((normal[:, 2] < 0) | (centre[:, 2] > depth))
    strand |= inside(centre, limits.get("hair", []))
    if "tips" in limits:
        # Unlike the cheek, the tips of the side locks stand out from the face, or are turned towards it or down.
        # The box is on both sides, as |x|, y, z.
        box, reach = limits["tips"]
        out = np.abs(centre[:, 0])
        steep = normal / np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
        strand |= inside(np.column_stack((out, centre[:, 1:])), [box]) & (
            (out + centre[:, 2] > reach) | (steep[:, 0] * centre[:, 0] < 0) | (steep[:, 1] < -.6))
    pale = ((share < .5) & ~strand) | body
    label, _ = components(pale, neighbours)
    hair = ~np.isin(label, np.unique(label[body]))
    # Even out the cut: a face follows its neighbours when they all disagree with it.
    for _ in range(3):
        votes = np.array([hair[n].mean() if n else 0. for n in neighbours])
        hair = np.where(votes > .6, True, np.where(votes < .4, False, hair)) & ~body | strand
    label, count = components(hair, neighbours)
    sizes = np.bincount(label[hair], minlength=count)
    print("pieces", sorted(sizes.tolist(), reverse=True)[:8])
    return label == sizes.argmax()


def part(points, faces, seeds, pale=None):
    """Part hair from skin along concave folds: spread the seeds over the faces, hardly passing across a fold.

    Faces in pale, if given, are seeds of the skin too where they are joined to its boxes.
    The "bright" boxes hold strands painted as pale as the skin, the "forwards" ones do where the faces are turned to the front.
    In the "coloured" boxes, every face that is not pale is a seed of the hair."""
    neighbours = adjacency(points, faces)
    centre = points[faces].mean(1)
    a, b, c = points[faces].transpose(1, 0, 2)
    normal = np.cross(b - a, c - a)
    normal /= np.maximum(np.linalg.norm(normal, axis=1, keepdims=True), 1e-12)
    here = np.repeat(np.arange(len(faces)), [len(n) for n in neighbours])
    there = np.concatenate(neighbours).astype(int)
    angle = np.degrees(np.arccos(np.clip((normal[here] * normal[there]).sum(1), -1, 1)))
    concave = ((centre[there] - centre[here]) * (normal[here] - normal[there])).sum(1) > 0
    bond = np.exp(-angle / np.where(concave, FOLD, 90))
    bright = inside(centre, seeds.get("bright", []))
    bright |= inside(centre, seeds.get("forwards", [])) & (normal[:, 2] > .2)
    skin = inside(centre, seeds["skin"]) & ~bright
    if pale is not None:
        label, _ = components(pale & ~bright | skin, neighbours)
        skin = np.isin(label, np.unique(label[skin]))
    hair = inside(centre, seeds["hair"]) & ~skin | bright
    if pale is not None:
        hair |= inside(centre, seeds.get("coloured", [])) & ~pale & ~skin
    value = np.where(hair, 1., np.where(skin, 0., .5))
    total = np.maximum(np.bincount(here, bond, len(faces)), 1e-9)
    for _ in range(SPREADING):
        value = np.where(hair | skin, value, np.bincount(here, bond * value[there], len(faces)) / total)
    label, count = components(value > .5, neighbours)
    sizes = np.bincount(label[label >= 0], minlength=count)
    print("pieces", sorted(sizes.tolist(), reverse=True)[:8])
    return label == sizes.argmax()


def trim(points, normals, uv, faces, keep, limits):
    """Keep the chosen faces, following the smoothed outline of the choice along the hairline."""
    count = len(points)
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    corners = weld.ravel()[faces]
    size = corners.max() + 1
    field = np.bincount(corners.ravel(), np.repeat(keep, 3).astype(float), size) / np.bincount(corners.ravel(), minlength=size)
    pairs = np.unique(np.sort(np.vstack([corners[:, [i, (i + 1) % 3]] for i in range(3)]), 1), axis=0)
    a, b = np.vstack((pairs, pairs[:, ::-1])).T
    for _ in range(limits.get("fine", (0, SMOOTHING))[1]):
        field = .5 * field + .5 * np.bincount(a, field[b], size) / np.bincount(a, minlength=size)
    value = field[weld.ravel()] - .5
    if "rim" in limits:
        box, end = limits["rim"]
        rim = inside(points, [box])
        value[rim] = np.minimum(value[rim], (end - points[rim, 0]) * 100)
    low, high, depth = limits["hairline"]
    line = ((points[faces][..., 1] > low) & (points[faces][..., 1] < high) & (points[faces][..., 2] < depth)).all(1)
    for box in limits.get("lines", []):
        line |= inside(points[faces], [box]).all(1)
    if "painted" in limits:
        # Next to split faces, smoothing would leave chips of the large faces of the skin.
        reach = limits.get("fine", (0, 0, 0))[2]
        at = points[faces]
        line &= keep | (np.linalg.norm(at - np.roll(at, 1, axis=1), axis=2).max(1) < reach)
    data = [np.hstack((points, normals, uv)).astype(float)]
    made = {}
    out = [tuple(f) for f in faces[keep & ~line]]
    for face in faces[line & (value[faces] > 0).any(1)]:
        ring = []
        for i, j in zip(face, np.roll(face, -1)):
            if value[i] > 0:
                ring.append(i)
            if (value[i] > 0) != (value[j] > 0):
                edge = (min(i, j), max(i, j))
                if edge not in made:
                    t = value[edge[0]] / (value[edge[0]] - value[edge[1]])
                    made[edge] = count + len(data) - 1
                    data.append(data[0][edge[0]] * (1 - t) + data[0][edge[1]] * t)
                ring.append(made[edge])
        out += [(ring[0], ring[k], ring[k + 1]) for k in range(1, len(ring) - 1)]
    data = np.vstack(data)
    out = np.array(out)
    # Small loose flakes may be left next to the line.
    label, number = components(np.ones(len(out), bool), adjacency(data[:, :3], out))
    return data[:, :3], data[:, 3:6], data[:, 6:], out[label == np.bincount(label, minlength=number).argmax()]


def repaint(uv, points, faces, image, clean):
    """Paint the texels on these faces that are not in the colours of hair like the hair nearest along the surface.

    Tripo leaves tips of strands in the colour of the skin or the background behind them. "clean" has the (least, most) "high",
    "saturation", "hue" and "warmth" (red over blue) of the hair; the hue counts only for texels brighter than "lit".
    Anything brighter than "skin" is surely not hair.
    The atlas around the faces is filled with their colours too, for no skin to bleed in over the seams."""
    rgb = np.asarray(image).astype(np.float32) / 255
    size = np.array([rgb.shape[1], rgb.shape[0]])
    high, low = rgb.max(2), rgb.min(2)
    chroma = np.maximum(high - low, 1e-5)
    measures = {"high": high, "saturation": chroma / np.maximum(high, 1e-5),
                "hue": (rgb[..., 1] - rgb[..., 2]) / chroma / 6, "warmth": rgb[..., 0] - rgb[..., 2]}
    bad = np.zeros(high.shape, bool)
    for name in measures.keys() & clean.keys():
        least, most = clean[name]
        off = (measures[name] < least) | (measures[name] > most)
        bad |= off & (high > clean.get("lit", 0)) if name == "hue" else off

    def spread(mask):  # by a texel around
        out = mask.copy()
        out[1:] |= mask[:-1]; out[:-1] |= mask[1:]; out[:, 1:] |= mask[:, :-1]; out[:, :-1] |= mask[:, 1:]
        return out

    # Leave out specks that are not as bright as skin, then take in the blend and the outline around each stain.
    for _ in range(3):
        bad = ~spread(~bad)
    bad |= high > clean["skin"]
    for _ in range(12):
        bad = spread(bad)
    # Rasterize the faces: for each texel its face and its weights there.
    _, weld = np.unique(points.round(5), axis=0, return_inverse=True)
    corners = weld.ravel()[faces]
    count = corners.max() + 1
    texels = []
    for index, face in enumerate(uv[faces]):
        p = (face - np.floor(face.min(0))) * size - .5
        lowest, highest = np.floor(p.min(0)).astype(int) - 1, np.ceil(p.max(0)).astype(int) + 2
        x, y = np.meshgrid(np.arange(lowest[0], highest[0]), np.arange(lowest[1], highest[1]))
        u, v = p[1] - p[0], p[2] - p[0]
        area = u[0] * v[1] - u[1] * v[0]
        if abs(area) < 1e-9:
            continue
        dx, dy = x - p[0, 0], y - p[0, 1]
        b, c = (dx * v[1] - dy * v[0]) / area, (dy * u[0] - dx * u[1]) / area
        margin = 1.5 * max(np.linalg.norm(u), np.linalg.norm(v), np.linalg.norm(u - v)) / abs(area)  # and a texel around it
        at = (b >= -margin) & (c >= -margin) & (b + c <= 1 + margin)
        b, c = b[at].clip(0, 1), c[at].clip(0, 1)
        weights = np.stack((np.maximum(1 - b - c, 0), b, c), 1)
        texels.append((y[at] % size[1], x[at] % size[0], np.full(at.sum(), index), weights / weights.sum(1, keepdims=True)))
    y, x, index, weights = (np.concatenate(t) for t in zip(*texels))
    # The colour of the clean hair at each vertex, spread from there over the vertices that have none.
    good = ~bad[y, x]
    share = weights * good[:, None]
    total = np.bincount(corners[index].ravel(), share.ravel(), count)
    area = np.bincount(corners[index].ravel(), weights.ravel(), count)
    colour = np.stack([np.bincount(corners[index].ravel(), (share * rgb[y, x, k][:, None]).ravel(), count) for k in range(3)], 1)
    known = total > .5 * area
    colour = np.where(known[:, None], colour / np.maximum(total, 1e-9)[:, None], 0)
    pairs = np.unique(np.sort(np.vstack([corners[:, [i, (i + 1) % 3]] for i in range(3)]), 1), axis=0)
    a, b = np.vstack((pairs, pairs[:, ::-1])).T
    filled = known.astype(float)
    for _ in range(400):
        sums = np.bincount(a, filled[b], count)
        mean = np.stack([np.bincount(a, colour[b, k] * filled[b], count) for k in range(3)], 1) / np.maximum(sums, 1e-9)[:, None]
        new = ~known & (sums > 0)
        colour[new], filled[new] = mean[new], 1
    print("stained texels", int((~good).sum()), "of", len(good), "vertices", int((~known).sum()), "of", count)
    painted = (colour[corners[index]] * weights[..., None]).sum(1)
    out, cover = rgb.copy(), np.zeros(high.shape, bool)
    out[y[~good], x[~good]] = painted[~good]
    cover[y, x] = True
    # Fill the rest from ever coarser averages of the faces.
    levels = [(out * cover[..., None], cover.astype(np.float32))]
    while min(levels[-1][1].shape) > 1:
        value, weight = levels[-1]
        half = lambda m: m.reshape(m.shape[0] // 2, 2, m.shape[1] // 2, 2, *m.shape[2:]).sum((1, 3))
        value, weight = half(value), half(weight)
        over = np.maximum(weight, 1)
        levels.append((value / over[..., None], weight / over))
    fill = levels[-1][0] / np.maximum(levels[-1][1], 1e-9)[..., None]
    for value, weight in levels[-2::-1]:
        fill = fill.repeat(2, 0).repeat(2, 1) * (1 - weight[..., None]) + value
    return Image.fromarray((fill * 255).round().clip(0, 255).astype(np.uint8))


def write_glb(path, points, normals, uv, faces, jpeg):
    used, index = np.unique(faces, return_inverse=True)
    arrays = [points[used].astype("<f4"), normals[used].astype("<f4"), uv[used].astype("<f4"), index.ravel().astype("<u4")]
    blob = b""
    views = []
    for chunk in [a.tobytes() for a in arrays] + [jpeg]:
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(chunk)})
        blob += chunk + b"\0" * (-len(chunk) % 4)
    accessors = [{"bufferView": i, "componentType": 5125 if i == 3 else 5126, "count": len(a),
                  "type": ["VEC3", "VEC3", "VEC2", "SCALAR"][i]} for i, a in enumerate(arrays)]
    accessors[0].update(min=arrays[0].min(0).tolist(), max=arrays[0].max(0).tolist())
    doc = {
        "asset": {"version": "2.0", "generator": "extract_mini_hair.py"},
        "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"name": "hair", "mesh": 0}],
        "meshes": [{"name": "hair", "primitives": [{
            "attributes": {"POSITION": 0, "NORMAL": 1, "TEXCOORD_0": 2}, "indices": 3, "material": 0}]}],
        "materials": [{"name": "hair", "pbrMetallicRoughness": {
            "baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": .9}}],
        "textures": [{"source": 0}],
        "images": [{"name": "basecolor", "mimeType": "image/jpeg", "bufferView": 4}],
        "accessors": accessors, "bufferViews": views, "buffers": [{"byteLength": len(blob)}],
    }
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as out:
        out.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        out.write(struct.pack("<II", len(text), 0x4E4F534A) + text)
        out.write(struct.pack("<II", len(blob), 0x004E4942) + blob)


def main(source, target):
    limits = SOURCES[os.path.basename(os.path.dirname(os.path.abspath(source)))]
    doc, blob = read_glb(source)
    primitive = doc["meshes"][0]["primitives"][0]
    points, normals, uv = (accessor(doc, blob, primitive["attributes"][k]) for k in ("POSITION", "NORMAL", "TEXCOORD_0"))
    faces = accessor(doc, blob, primitive["indices"]).reshape(-1, 3).astype(int)
    view = doc["bufferViews"][doc["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    image = Image.open(io.BytesIO(blob[start:start + view["byteLength"]])).convert("RGB")
    total = len(faces)
    points, normals, uv, faces = split(points, normals, uv, faces, np.asarray(image), limits)
    share = hair_share(uv[faces], np.asarray(image), limits, points[faces].mean(1)) if "saturation" in limits else None
    if "creases" in limits:
        pale = share < .5 if "saturation" in limits else None
        keep = part(points, faces, limits["creases"], pale)
    else:
        keep = select(points, faces, share, limits)
    darken = limits.get("darken", limits.get("dark"))
    if darken:
        # The skin painted along the hairline would shine through a dye: it is made as dark as the strands mostly are.
        rgb = np.asarray(image).astype(float)
        high = np.maximum(rgb.max(2, keepdims=True), 1) / 255
        skin = np.clip((high - darken * .8) / (darken * .2), 0, 1)
        image = Image.fromarray((rgb * (1 - skin + skin * darken * .55 / high)).astype(np.uint8))
    points, normals, uv, hair = trim(points, normals, uv, faces, keep, limits)
    if "clean" in limits:
        image = repaint(uv, points, hair, image, limits["clean"])
    jpeg = io.BytesIO()
    image.resize((ATLAS, ATLAS), Image.Resampling.LANCZOS).save(jpeg, "JPEG", quality=90)
    write_glb(target, points, normals, uv, hair, jpeg.getvalue())
    print("faces", len(hair), "of", total)


if __name__ == "__main__":
    main(*sys.argv[1:3])
