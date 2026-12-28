"""The boar's skeleton and clips for build_enemy.py (limbs by enemy_ik.py).

A heavy quadruped standing square, mouth open, tusks out to both sides. Tripo left the fore hooves 2.5 cm
above the hind ones; the build tips the model by BOAR_PITCH, and this skeleton with it, onto all four.
"""
import math

from mathutils import Matrix, Vector

from enemy_ik import solve, track

BOAR_PITCH = .054
BOAR_BONES = {
    'Root': ((0, .05, 0), (0, .05, .15), None, None),
    'Hips': ((0, .28, .33), (0, .12, .33), 'Root', .12),
    'Spine': ((0, .12, .33), (0, -.01, .36), 'Hips', .13),
    'Chest': ((0, -.01, .36), (0, -.17, .38), 'Spine', .14),
    'Neck': ((0, -.17, .38), (0, -.27, .37), 'Chest', .10),
    'Head': ((0, -.27, .37), (0, -.47, .26), 'Neck', .06),
    'Jaw': ((0, -.32, .235), (0, -.39, .175), 'Head', .015),
    'Tail': ((0, .37, .335), (0, .435, .28), 'Hips', .015),
    'Tail1': ((0, .435, .28), (0, .455, .20), 'Tail', .015),
    'Tail2': ((0, .455, .20), (0, .48, .10), 'Tail1', .02),
}
for side, x in (('Left', 1), ('Right', -1)):
    BOAR_BONES.update({
        side + 'Shoulder': ((x * .07, -.09, .42), (x * .13, -.10, .35), 'Chest', .05),
        side + 'Arm': ((x * .13, -.10, .35), (x * .155, -.065, .215), side + 'Shoulder', .05),
        side + 'ForeArm': ((x * .155, -.065, .215), (x * .165, -.125, .105), side + 'Arm', .03),
        side + 'Hand': ((x * .165, -.125, .105), (x * .175, -.165, .035), side + 'ForeArm', .025),
        side + 'UpLeg': ((x * .09, .27, .30), (x * .115, .215, .165), 'Hips', .055),
        side + 'Leg': ((x * .115, .215, .165), (x * .12, .335, .115), side + 'UpLeg', .03),
        side + 'Foot': ((x * .12, .335, .115), (x * .125, .29, .02), side + 'Leg', .025),
    })

_tip = Matrix.Rotation(BOAR_PITCH, 3, 'X')
BOAR_BONES = {name: (tuple(_tip @ Vector(head)), tuple(_tip @ Vector(tail)), parent, radius)
              for name, (head, tail, parent, radius) in BOAR_BONES.items()}

FORE = ('LeftHand', 'RightHand')
HIND = ('LeftFoot', 'RightFoot')


def stand(**bones):
    """All four hooves planted; keyword feet (LeftHand=..., RightFoot=...) override."""
    pose = {'foot.' + foot: bones.pop(foot, (0, 0, 0, 0)) for foot in FORE + HIND}
    pose.update(bones)
    return pose


def tucked(fore, hind, lift=.05):
    """Off the ground: fore and hind hooves this far back (-: forward)."""
    return {**{f: (0, fore, lift, .6) for f in FORE}, **{f: (0, hind, lift, .5) for f in HIND}}


REST = stand()


def step(phase, stride, lift, duty):
    """One hoof of a gait in place: on the ground it slides back, then swings forward."""
    phase %= 1
    if phase < duty:
        return (0, stride * (phase / duty - .5), 0, 0)
    t = (phase - duty) / (1 - duty)
    swing = t * t * (3 - 2 * t)
    return (0, stride * (.5 - swing), lift * math.sin(math.pi * t), .9 * math.sin(math.pi * min(t * 1.15, 1)))


def gait(phase, beats, stride, lift, duty):
    return {'foot.' + foot: step(phase + beat, stride, lift, duty) for foot, beat in beats.items()}


def idle(frame, frames):
    """Heavy breath through the open mouth; the head sways and the tail flicks."""
    p = 2 * math.pi * frame / frames
    w = math.sin(p)
    return stand(loc=(0, 0, -.004 * (1 - math.cos(p))), Spine=(.012 * w, 0, 0), Chest=(-.02 * w, 0, 0),
                 Neck=(.03 * w, 0, .03 * math.sin(p + 1)), Head=(-.02 * w, 0, .04 * math.sin(p + 1)),
                 Jaw=(-.08 + .08 * math.sin(2 * p), 0, 0),
                 Tail=(.04 * w, 0, .15 * math.sin(2 * p)), Tail1=(0, 0, .2 * math.sin(2 * p - .7)), Tail2=(0, 0, .25 * math.sin(2 * p - 1.4)))


def walk(frame, frames):
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    pose = gait(phase, {'LeftFoot': 0, 'LeftHand': .75, 'RightFoot': .5, 'RightHand': .25}, .15, .045, .64)
    pose.update({'loc': (0, 0, -.014 + .005 * math.cos(2 * p)), 'Hips': (0, .03 * w, .03 * w), 'Chest': (0, -.03 * w, -.03 * w),
                 'Neck': (.05 + .04 * math.cos(2 * p), 0, -.02 * w), 'Head': (.03 * math.cos(2 * p + .6), 0, 0), 'Jaw': (-.1, 0, 0),
                 'Tail': (.05, 0, .15 * w), 'Tail1': (0, 0, .2 * math.sin(p - .7)), 'Tail2': (0, 0, .2 * math.sin(p - 1.4))})
    return pose


def gallop(phase, drive=1.0):
    """Hind hooves then fore hooves; the back folds as they gather and stretches as they reach."""
    p = 2 * math.pi * phase
    pose = gait(phase, {'LeftFoot': .06, 'RightFoot': -.06, 'LeftHand': .56, 'RightHand': .44}, .30 * drive, .07 * drive, .42)
    w = math.sin(p)
    pose.update({'loc': (0, 0, -.02 + .028 * drive * math.sin(p + 2.4)), 'Hips': (.07 * drive * w, 0, 0), 'Spine': (-.05 * drive * w, 0, 0),
                 'Chest': (-.05 * drive * w, 0, 0), 'Neck': (.16 - .06 * w, 0, 0), 'Head': (.1 + .05 * w, 0, 0), 'Jaw': (-.12, 0, 0),
                 'Tail': (.8 + .1 * w, 0, 0), 'Tail1': (.4 + .15 * math.sin(p - .7), 0, 0), 'Tail2': (.2 * math.sin(p - 1.4), 0, 0)})
    return pose


def run(frame, frames):
    return gallop(frame / frames)


def mix(a, b, t):
    return track([(0, a), (1, b, 'line')], t)


def hops_back(frame, start, frames, far, hops, high=0.):
    """Bounding backward from far ahead to its own place, facing front throughout; high: how much higher it leaps."""
    t = min(max((frame - start) / frames, 0), 1)
    whole = min(int(t * hops), hops - 1)
    part = t * hops - whole
    air = math.sin(math.pi * part)
    done = (whole + part * part * (3 - 2 * part)) / hops
    # Fore hooves push off first and land last.
    reach = .07 * math.sin(2 * math.pi * part)
    pose = {'foot.' + f: (0, reach, (.06 + high) * air, .5 * air) for f in FORE}
    pose.update({'foot.' + f: (0, -reach, (.05 + high) * air, .4 * air) for f in HIND})
    pose.update({'travel': (0, -far * (1 - done), 0), 'loc': (0, 0, (.055 + high) * air - .025 * (1 - air) * math.sin(math.pi * t)),
                 'Hips': (-.10 * air, 0, 0), 'Neck': (-.04 * air, 0, 0), 'Jaw': (-.1, 0, 0), 'Tail': (.25 * air, 0, 0)})
    return pose


LANDED = stand(loc=(0, .035, -.05), Hips=(-.03, 0, 0), Neck=(.08, 0, 0), Head=(.06, 0, 0), Jaw=(-.1, 0, 0), Tail=(.15, 0, 0))


def leap_home(frame, frames, start, pose, air, far, high):
    """From pose at start one leap back to its own place, air frames long, and the landing taken up in the legs."""
    def leap(at):
        return hops_back(at, start + 1, air, far, 1, high)
    end = start + 1 + air
    if frame < start + 3:
        return track([(start, pose), (start + 3, leap(start + 3), 'line')], frame)
    if frame <= end:
        return leap(frame)
    return track([(end, leap(end)), (end + 3, LANDED, 'out'), (frames, REST)], frame)


# attack, the light one: a dip back onto the haunches, one bound forward behind the snout, a shove, and back.
STEP_REACH = .42
STEP_DIP = stand(loc=(0, .055, -.045), Hips=(-.04, 0, 0), Neck=(.12, 0, 0), Head=(.12, 0, 0), Jaw=(-.2, 0, 0), Tail=(.2, 0, 0))
STEP_BOUND = dict(stand(**tucked(-.10, .12, .045)), travel=(0, -STEP_REACH * .6, 0), loc=(0, 0, .035), Hips=(-.10, 0, 0),
                  Neck=(.10, 0, 0), Head=(.05, 0, 0), Jaw=(-.2, 0, 0), Tail=(.6, 0, 0))
STEP_SHOVE = dict(stand(LeftFoot=(0, .07, 0, .25), RightFoot=(0, .10, .01, .3)), travel=(0, -STEP_REACH, 0), loc=(0, -.05, -.03),
                  Hips=(.04, 0, 0), Neck=(-.12, 0, .08), Head=(-.22, 0, .10), Jaw=(-.05, 0, 0), Tail=(.35, 0, .3))


def attack_step(frame, frames):
    if frame > 13:
        back = hops_back(frame, 14, 9, STEP_REACH, 1)
        return track([(13, STEP_SHOVE), (15, back, 'line')], frame) if frame < 15 else \
            track([(23, back), (frames, REST)], frame) if frame > 23 else back
    return track([(0, REST), (5, STEP_DIP, 'out'), (8, STEP_BOUND, 'in'), (10, STEP_SHOVE, 'out'), (13, STEP_SHOVE)], frame)


# attack_headbutt: drawn back with the head tucked under, a short rush, then the brow driven in and the tusks
# ripped upward.
BUTT_REACH = .95
BUTT_DRAW = stand(loc=(0, .095, -.075), Hips=(-.07, 0, 0), Chest=(.02, 0, 0), Neck=(.28, 0, 0), Head=(.34, 0, 0), Jaw=(-.25, 0, 0),
                  Tail=(.3, 0, 0), RightHand=(0, .03, 0, 0))
BUTT_RAM = dict(stand(LeftFoot=(0, .08, 0, .3), RightFoot=(0, .12, .01, .35), LeftHand=(0, -.05, 0, 0), RightHand=(0, -.02, 0, 0)),
                travel=(0, -BUTT_REACH, 0), loc=(0, -.07, -.045), Hips=(.08, 0, 0), Chest=(.05, 0, 0), Neck=(.34, 0, 0),
                Head=(.42, 0, 0), Jaw=(-.28, 0, 0), Tail=(.5, 0, 0))
BUTT_RIP = dict(stand(LeftFoot=(0, .05, 0, .1), RightFoot=(0, .09, 0, .2), LeftHand=(0, -.03, .035, .3), RightHand=(0, 0, .02, .2)),
                travel=(0, -BUTT_REACH, 0), loc=(0, -.05, .0), Hips=(-.14, 0, 0), Chest=(-.06, 0, 0), Neck=(-.34, 0, .06),
                Head=(-.42, 0, .10), Jaw=(.02, 0, 0), Tail=(.2, 0, .3))


def rush(frame, start, end, reach, strides, ram):
    """Galloping from its place to reach, gathering speed; the head already levelled as in ram."""
    t = (frame - start) / (end - start)
    pose = gallop(t * strides + .5, min(.7 + t, 1.25))
    pose['travel'] = (0, -reach * (t ** 1.7), 0)
    for key in ('Neck', 'Head', 'Jaw'):
        pose[key] = tuple(p * .85 for p in ram[key])
    return pose


def attack_headbutt(frame, frames):
    if frame <= 13:
        return track([(0, REST), (9, BUTT_DRAW, 'out'), (13, dict(BUTT_DRAW, loc=(0, .105, -.08)))], frame)
    if frame < 22:
        run_pose = rush(frame, 13, 23, BUTT_REACH, 1.5, BUTT_RAM)
        return mix(BUTT_DRAW, run_pose, min((frame - 13) / 3, 1))
    if frame <= 30:
        return track([(21, rush(21, 13, 23, BUTT_REACH, 1.5, BUTT_RAM)), (23, BUTT_RAM, 'line'), (24, BUTT_RAM), (27, BUTT_RIP, 'out'), (30, BUTT_RIP)], frame)
    return leap_home(frame, frames, 30, BUTT_RIP, 11, BUTT_REACH, .06)


# attack_charge: glaring, it scrapes the ground twice and coils back on its haunches, then hurtles the length of the
# field and throws its whole flank and shoulder into the target.
CHARGE_REACH = 2.2
CHARGE_SET = stand(loc=(0, .045, -.035), Neck=(.16, 0, 0), Head=(.18, 0, 0), Jaw=(-.05, 0, 0), Tail=(.25, 0, 0))
CHARGE_LIFT = dict(CHARGE_SET, **{'foot.RightHand': (0, -.07, .06, .2)}, Chest=(0, .04, 0), Head=(.22, 0, .05))
CHARGE_SCRAPE = dict(CHARGE_SET, **{'foot.RightHand': (0, .09, .0, .5)}, Chest=(.02, .02, 0), Neck=(.2, 0, 0), Head=(.24, 0, -.04))
CHARGE_COIL = stand(loc=(0, .135, -.115), Hips=(-.10, 0, 0), Chest=(.05, 0, 0), Neck=(.28, 0, 0), Head=(.26, 0, 0), Jaw=(-.28, 0, 0), Tail=(.6, 0, 0))
CHARGE_RAM = dict(Neck=(.24, 0, 0), Head=(.22, 0, 0), Jaw=(-.28, 0, 0))
# The body turned to its right, so the left shoulder leads.
CHARGE_SLAM = dict(stand(LeftFoot=(.05, .10, .035, .4), RightFoot=(.03, .04, .04, .4), LeftHand=(-.03, -.07, 0, 0), RightHand=(-.03, .03, .03, .3)),
                   travel=(0, -CHARGE_REACH, 0), loc=(0, -.05, -.005), Hips=(-.05, -.10, -.42), Spine=(0, -.05, -.10), Chest=(0, -.08, -.08),
                   Neck=(.05, 0, .25), Head=(-.10, 0, .20), Jaw=(-.05, 0, 0), Tail=(.7, 0, .4))
CHARGE_BRACE = dict(stand(LeftHand=(0, -.05, 0, 0), RightHand=(0, -.03, 0, 0)), travel=(0, -CHARGE_REACH, 0), loc=(0, .02, -.05),
                    Hips=(.02, 0, -.10), Neck=(.10, 0, .05), Head=(.05, 0, .05), Jaw=(-.05, 0, 0), Tail=(.2, 0, .1))


def attack_charge(frame, frames):
    if frame <= 40:
        return track([(0, REST), (7, CHARGE_LIFT), (11, CHARGE_SCRAPE, 'in'), (16, CHARGE_LIFT), (20, CHARGE_SCRAPE, 'in'),
                      (25, CHARGE_SET), (34, CHARGE_COIL, 'out'), (40, dict(CHARGE_COIL, loc=(0, .148, -.122)))], frame)
    if frame < 57:
        return mix(CHARGE_COIL, rush(frame, 40, 58, CHARGE_REACH, 3, CHARGE_RAM), min((frame - 40) / 3, 1))
    if frame <= 70:
        return track([(56, rush(56, 40, 58, CHARGE_REACH, 3, CHARGE_RAM)), (58, CHARGE_SLAM, 'line'), (62, CHARGE_SLAM), (70, CHARGE_BRACE)], frame)
    return leap_home(frame, frames, 70, CHARGE_BRACE, 15, CHARGE_REACH, .16)


GUARD = stand(loc=(0, .05, -.06), Neck=(.3, 0, 0), Head=(.3, 0, 0), Jaw=(-.28, 0, 0), Tail=(-.1, 0, 0),
              LeftHand=(.02, -.03, 0, 0), RightHand=(-.02, -.03, 0, 0))
HIT = stand(loc=(0, .06, .0), Hips=(-.08, 0, 0), Spine=(-.03, 0, .05), Chest=(-.05, 0, .08), Neck=(-.25, 0, .14), Head=(-.25, 0, .14),
            Jaw=(.12, 0, 0), RightHand=(0, .02, .05, .6), Tail=(.3, 0, -.4), Tail1=(0, 0, -.2))
# Dying: the head thrown up in a squeal, the forelegs give, then it sinks onto its belly and the chin comes to rest.
SQUEAL = stand(loc=(0, .03, 0), Hips=(-.08, 0, 0), Neck=(-.35, 0, 0), Head=(-.35, 0, .06), Jaw=(.15, 0, 0), Tail=(.4, 0, 0))
BUCKLE = stand(loc=(0, 0, -.07), Hips=(.12, 0, 0), Neck=(-.05, 0, .06), Head=(-.05, 0, .10), Jaw=(.05, 0, 0),
               LeftHand=(.01, .06, .0, .9), RightHand=(-.01, .07, .0, .9), LeftFoot=(.01, 0, 0, 0), RightFoot=(-.01, 0, 0, 0))
SINK = stand(loc=(0, -.01, -.14), Hips=(.04, .05, 0), Neck=(.05, 0, .08), Head=(0, 0, .12), Jaw=(-.1, 0, 0),
             LeftHand=(.03, .10, -.045, 1.4), RightHand=(-.03, .11, -.045, 1.4), LeftFoot=(.05, -.06, -.02, -.7), RightFoot=(-.05, -.06, -.02, -.7))
SLUMP = stand(loc=(0, -.01, -.175), Hips=(.02, .07, 0), Neck=(.16, 0, .08), Head=(-.02, .05, .12), Jaw=(-.25, 0, 0), Tail=(-.2, 0, .2),
              LeftHand=(.04, .10, -.06, 1.5), RightHand=(-.04, .11, -.06, 1.5), LeftFoot=(.06, -.09, -.06, -1.1), RightFoot=(-.06, -.09, -.06, -1.1))


def keyed(*keys):
    return lambda frame, frames: track(list(keys), frame)


def guard(frame, frames):
    braced = track([(0, REST), (7, GUARD, 'out'), (frames, GUARD)], frame)
    return dict(braced, Spine=(.012 * math.sin(frame * .4), 0, 0))


# Clips played faster than they are keyed here; monster_fx.gd PACE is the same.
BOAR_PACE = 1.4
BOAR_FAST = ('attack_headbutt', 'attack_charge')
BOAR_CLIPS = [(name, frames, loops, lambda f, n, at=pose_at: solve(BOAR_BONES, at(f, n))) for name, frames, loops, pose_at in [
    ('idle', 54, True, idle),
    ('walk', 30, True, walk),
    ('run', 13, True, run),
    ('attack', 27, False, attack_step),
    ('attack_headbutt', 52, False, attack_headbutt),
    ('attack_charge', 98, False, attack_charge),
    ('guard', 30, False, guard),
    ('hit', 16, False, keyed((0, REST), (3, HIT, 'out'), (16, REST))),
    ('death', 84, False, keyed((0, REST), (9, SQUEAL, 'out'), (20, SQUEAL), (36, BUCKLE, 'in'), (54, SINK), (66, SLUMP, 'in'), (84, SLUMP))),
]]
