"""The goblin's sword techniques for build_enemy.py: a two-cut sweep, a three-thrust combo and a skill pose.

The wrist and the blade are placed (enemy_ik.py) instead of turning the arm bone by bone, and the feet stay where
they are put. The goblin faces -Y with the sword in its right hand (-X).
"""
import math

from mathutils import Quaternion, Vector

from enemy_ik import ease_wrist, solve, track, turn_between

# The build brings clips keyed this finely back to their own pace (build_enemy.py, FINE).
FINE_FPS = 120

# At rest: butt to tip, and the side the cutting edge bulges to.
BLADE = Vector((-.22, -.49, .39))
EDGE = Vector((0, -.62, -.78))
WRIST = (-.28, -.04, .39)
REST = {'hand.RightHand': WRIST, 'grip.RightHand': Quaternion()}


def grip(blade, edge):
    return turn_between(BLADE, EDGE, Vector(blade), Vector(edge))


def level(degrees, tilt=0.0, back=False):
    """The blade held out flat, 0 straight ahead, + to its right; the edge leads a cut to its left (back: to its right)."""
    a = math.radians(degrees)
    blade = Vector((-math.sin(a), -math.cos(a), tilt))
    edge = Vector((0, 0, 1)).cross(blade)
    return grip(blade, -edge if back else edge)


def pose(wrist, hold, left=(0, 0, 0, 0), right=(0, 0, 0, 0), **bones):
    return {'hand.RightHand': wrist, 'grip.RightHand': hold, 'foot.LeftFoot': left, 'foot.RightFoot': right, **bones}


STAND = pose(WRIST, Quaternion())

# attack_sweep: wound up to its right, a flat cut across to the left with a step in, the blade turned over, and a
# second cut back across.
SWEEP_WIND = pose((-.34, .07, .50), level(125, .3), loc=(-.03, .03, -.035), Hips=(0, 0, -.22), Spine=(.02, 0, -.2), Chest=(.02, 0, -.35),
                  Head=(0, 0, .6), LeftArm=(-.2, 0, -.35))
SWEEP_CUT = pose((-.20, -.21, .50), level(20, -.28), left=(0, -.09, 0, 0), loc=(.01, -.07, -.05), Hips=(0, 0, 0), Spine=(.08, 0, 0), Chest=(.12, 0, .05),
                 Head=(-.1, 0, -.05), LeftArm=(.1, 0, .15))
SWEEP_THROUGH = pose((.01, -.15, .50), level(-95, -.05), left=(0, -.09, 0, 0), right=(0, 0, .0, .1), loc=(.03, -.08, -.045), Hips=(0, 0, .2), Spine=(.08, 0, .2),
                     Chest=(.10, 0, .3), Head=(-.05, 0, -.5), LeftArm=(.3, 0, .5))
SWEEP_TURN = pose((.02, -.14, .56), grip((.85, -.35, .35), (.3, .2, -1)), left=(0, -.09, 0, 0), loc=(.03, -.075, -.055), Hips=(0, 0, .24), Spine=(.06, 0, .22),
                  Chest=(.08, 0, .34), Head=(-.05, 0, -.55), LeftArm=(.3, 0, .55))
BACK_WIND = pose((.02, -.14, .54), level(-110, 0, True), left=(0, -.09, 0, 0), loc=(.035, -.07, -.06), Hips=(0, 0, .26), Spine=(.06, 0, .24),
                 Chest=(.08, 0, .36), Head=(-.05, 0, -.6), LeftArm=(.3, 0, .55))
BACK_CUT = pose((-.17, -.22, .50), level(0, -.28, True), left=(0, -.09, 0, 0), right=(0, -.16, 0, 0), loc=(0, -.14, -.05), Hips=(0, 0, 0), Spine=(.08, 0, 0),
                Chest=(.12, 0, 0), Head=(-.1, 0, 0), LeftArm=(-.05, 0, .1))
BACK_THROUGH = pose((-.36, -.03, .53), level(115, .28, True), left=(0, -.09, 0, 0), right=(0, -.16, 0, 0), loc=(-.03, -.15, -.04), Hips=(0, 0, -.2), Spine=(.04, 0, -.2),
                    Chest=(.04, 0, -.32), Head=(-.05, 0, .5), LeftArm=(-.2, 0, -.35))

# Seconds, blow for blow those of the mini body's double slash (mini_sword.gd, CUT + BACKHAND).
SWEEP = [(0, STAND), (.07, SWEEP_WIND), (.115, SWEEP_CUT, 'in'), (.15, SWEEP_THROUGH, 'line'), (.18, SWEEP_THROUGH), (.21, SWEEP_TURN),
         (.235, BACK_WIND), (.30, BACK_CUT, 'in'), (.34, BACK_THROUGH, 'line'), (.47, BACK_THROUGH), (.76, STAND)]


# attack_thrust: two quick jabs off the back arm, then drawn right back and a full lunge.
def draw(x=0., depth=0., right=(0, 0, 0, 0), left=(0, 0, 0, 0)):
    return pose((-.27, .11, .50 + x), level(0, .08), left=left, right=right, loc=(-.01, .03 - depth, -.03), Hips=(0, 0, -.12), Spine=(.02, 0, -.12),
                Chest=(.04, 0, -.28), Head=(0, 0, .45), LeftArm=(-.15, 0, -.3))


def jab(height, depth, left):
    return pose((-.15, -.22, height), level(-2, (height - .55) * .9), left=left, loc=(.02, -depth, -.05), Hips=(0, 0, .12), Spine=(.1, 0, .12),
                Chest=(.10, 0, .3), Head=(-.12, 0, -.45), LeftArm=(.2, 0, .35))


JAB_1 = jab(.50, .08, (0, -.06, 0, 0))
JAB_2 = jab(.60, .11, (0, -.06, 0, 0))
COIL = pose((-.25, .13, .47), level(0, .02), left=(0, -.03, 0, 0), loc=(-.02, .05, -.075), Hips=(0, 0, -.2), Spine=(.04, 0, -.2), Chest=(.06, 0, -.4),
            Head=(0, 0, .7), LeftArm=(-.25, 0, -.4))
LUNGE = pose((-.15, -.225, .53), level(-2, .0), left=(0, -.30, 0, 0), right=(0, -.02, .02, .5), loc=(.03, -.17, -.075), Hips=(.1, 0, .2), Spine=(.14, 0, .18),
             Chest=(.12, 0, .34), Head=(-.3, 0, -.62), LeftArm=(.5, 0, .45))
STEP_IN = dict(LUNGE, **{'foot.LeftFoot': (0, -.17, .05, -.2), 'hand.RightHand': (-.22, -.04, .50)}, loc=(.01, -.09, -.06), Chest=(.08, 0, 0), Head=(-.1, 0, 0))
# Its triple thrust (THRUST_KEYS).
THRUST = [(0, STAND), (.09, draw(), 'out'), (.13, JAB_1, 'line'), (.155, JAB_1), (.205, draw(.05, .05, left=(0, -.06, 0, 0))), (.245, JAB_2, 'line'), (.27, JAB_2),
          (.335, COIL), (.36, STEP_IN, 'line'), (.385, LUNGE, 'line'), (.52, LUNGE), (.82, STAND)]


# attack_skill, after the mini body's roar (ROAR_KEYS): curled up low behind sword and shield, then thrown wide open,
# the chest out, the chin up, both arms flung aside, and held there quivering.
CURL = pose((-.10, -.22, .43), level(-50, .4), left=(0, -.03, 0, 0), right=(0, .03, 0, 0), loc=(0, .01, -.09), Hips=(.06, 0, -.05), Spine=(.16, 0, -.04), Chest=(.24, 0, -.1),
            Neck=(.08, 0, 0), Head=(.10, 0, .12), LeftArm=(-.35, 0, -.7), LeftForeArm=(-.2, 0, -.4))
CURL_DEEP = dict(CURL, loc=(0, .015, -.115), Spine=(.2, 0, -.05), Chest=(.3, 0, -.12), Head=(.16, 0, .14))
OPENING = pose((-.27, -.20, .52), grip((-.25, -.85, .5), (0, -.5, -.85)), left=(.01, -.05, .03, 0), right=(-.01, .03, 0, 0), loc=(0, -.01, -.05), Spine=(.04, 0, 0),
               Chest=(.05, 0, 0), LeftArm=(.05, -.3, .1))
ROAR = pose((-.52, -.04, .65), grip((-.78, -.05, .62), (-.5, -.6, -.6)), left=(.04, -.09, 0, 0), right=(-.04, .05, 0, 0), loc=(0, -.03, -.02), Hips=(-.05, 0, .06), Spine=(-.14, 0, .04),
            Chest=(-.22, 0, .08), Neck=(-.14, 0, 0), Head=(-.36, 0, -.06), LeftArm=(.1, -.7, .35), LeftForeArm=(0, -.1, .2), LeftHand=(0, .85, 0))
ROAR_PEAK = dict(ROAR, loc=(0, -.035, -.015), Chest=(-.28, 0, .1), Head=(-.44, 0, -.06), LeftArm=(.1, -.8, .4))


def quiver(start, end, turn, step=.045):
    """ROAR held from start to end, the chest shaking by turn (radians), dying away, the breath let out."""
    steps = math.ceil((end - start) / step)
    keys = []
    for i in range(1, steps + 1):
        way = i / steps
        shake = turn * (1 - way) * (1 if i % 2 else -1)
        x, y, z = ROAR['Chest']
        keys.append((start + (end - start) * way, dict(ROAR, loc=(0, -.03, -.03 - .01 * way), Chest=(x + shake, y, z - shake / 2)), 'line'))
    return keys


SKILL = [(0, STAND), (.14, CURL, 'out'), (.27, CURL_DEEP), (.30, OPENING, 'line'), (.335, ROAR, 'line'), (.40, ROAR_PEAK, 'out'),
         (.52, dict(ROAR, loc=(0, -.03, -.03))), *quiver(.52, 1.0, .03), (1.34, STAND)]


def clip(name, bones, keys):
    """Keys in seconds, as frames of FINE_FPS: the blows are over within one frame of the other clips."""
    keys = [(round(key[0] * FINE_FPS), ease_wrist(bones, key[1], 'RightHand', BLADE), *key[2:]) for key in keys]
    return name, keys[-1][0], False, lambda f, n: solve(bones, track(keys, f, REST))


FINE_CLIPS = ('attack', 'attack_sweep', 'attack_thrust', 'attack_skill')


def goblin_attacks(bones):
    return [clip('attack_sweep', bones, SWEEP), clip('attack_thrust', bones, THRUST), clip('attack_skill', bones, SKILL)]
