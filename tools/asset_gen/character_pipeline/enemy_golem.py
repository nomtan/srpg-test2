"""The golem: the skeleton and the clips of --id golem for build_enemy.py.

Made from assets/characters/tripo/enemy/golem.

A stone giant on two short legs with long arms. The feet are placed ('foot.<bone>', enemy_ik.py), the arms are swung:
'arm.<Side>': (angle, out, reach, wrist)
    angle  of the line from shoulder to wrist in the side plane, degrees: 0 hangs down, 90 points ahead, 180 straight up
    out    degrees away from the middle
    reach  of the arm's full length; what is missing goes into the elbow
    wrist  degrees the hand bends forward from the line of the forearm
The angles do not depend on how the body leans, so a swing between two keys is an arc.
'fist.<Side>': (0 the open hand of the source .. 1 clenched,)
"""
import math

from mathutils import Vector

from enemy_boar import gait
from enemy_ik import euler, solve, track

BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .03, .44), (0, .02, .53), 'Root', .07),
    'Spine': ((0, .02, .53), (0, .01, .62), 'Hips', .08),
    'Chest': ((0, .01, .62), (0, 0, .84), 'Spine', .15),
    'Neck': ((0, 0, .84), (0, -.05, .88), 'Chest', .03),
    'Head': ((0, -.05, .88), (0, -.10, .98), 'Neck', .045),
}
for side, x in (('Left', 1), ('Right', -1)):
    BONES.update({
        side + 'Shoulder': ((x * .13, .03, .82), (x * .245, .025, .80), 'Chest', .055),
        side + 'Arm': ((x * .245, .025, .80), (x * .275, .035, .615), side + 'Shoulder', .055),
        side + 'ForeArm': ((x * .275, .035, .615), (x * .355, -.025, .445), side + 'Arm', .06),
        side + 'Hand': ((x * .355, -.025, .445), (x * .375, -.03, .365), side + 'ForeArm', .035),
        side + 'Fingers': ((x * .375, -.03, .365), (x * .355, -.03, .30), side + 'Hand', .02),
        side + 'Tips': ((x * .355, -.03, .30), (x * .30, -.03, .26), side + 'Fingers', .02),
        side + 'Thumb': ((x * .305, -.055, .43), (x * .255, -.09, .33), side + 'Hand', .018),
        side + 'UpLeg': ((x * .10, .03, .44), (x * .135, -.01, .295), 'Hips', .06),
        side + 'Leg': ((x * .135, -.01, .295), (x * .165, .03, .09), side + 'UpLeg', .06),
        side + 'Foot': ((x * .165, .03, .09), (x * .20, -.11, .02), side + 'Leg', .03),
    })

# What turns as one piece with its bone: the skull (its back is close to the hump) and the feet down to the heels.
RIGID = [('Head', {'path': [(0, -.10, .90), (0, -.085, .95)], 'radius': .082})] + [
    (side + 'Foot', {'path': [(x * .165, .075, .015), (x * .175, .0, .015), (x * .215, -.11, .015)], 'radius': .07}) for side, x in (('Left', 1), ('Right', -1))]


def smoothing(p):
    """Over which distance the weights are evened out: wide round the armpits, where a raised arm would pull the rocks
    into webs, narrow at the fingers."""
    near = 1 - min(max((math.dist((abs(p[0]), p[1], p[2]), (.20, .01, .74)) - .12) / .08, 0), 1)
    return .012 + .035 * near


SIDES = (('Left', 1), ('Right', -1))
ARM_LENGTH = sum((Vector(BONES[b][1]) - Vector(BONES[b][0])).length for b in ('LeftArm', 'LeftForeArm'))


def rest_arm():
    line = Vector(BONES['LeftHand'][0]) - Vector(BONES['LeftArm'][0])
    return (math.degrees(math.atan2(-line.y, -line.z)), math.degrees(math.asin(line.x / line.length)), line.length / ARM_LENGTH, 0)


REST_ARM = rest_arm()
NEUTRAL = {'arm.Left': REST_ARM, 'arm.Right': REST_ARM}


def body(lean=0., twist=0., tilt=0., gaze=0., side=0., back=0., up=0., **more):
    """lean: degrees the trunk bends forward, twist: degrees the shoulders turn to its left, tilt: degrees it leans over to
    its left. The head keeps looking ahead, but for gaze degrees up. side, back, up: metres the hips move.
    Left, Right: arms. LeftFist, RightFist. LeftFoot, RightFoot: (x, y, z, pitch) from the foot's rest place."""
    bend, turn, roll = math.radians(lean), math.radians(twist), math.radians(tilt)
    nod = math.radians(lean + gaze)
    pose = {'loc': (side, back, up), 'Hips': (.40 * bend, .4 * roll, .20 * turn), 'Spine': (.32 * bend, .3 * roll, .35 * turn),
            'Chest': (.28 * bend, .3 * roll, .45 * turn), 'Neck': (-.45 * nod, -.3 * roll, -.45 * turn),
            'Head': (-.45 * nod, -.4 * roll, -.40 * turn)}
    for name, _ in SIDES:
        pose['arm.' + name] = more.pop(name, REST_ARM)
        pose['fist.' + name] = (more.pop(name + 'Fist', 0),)
        pose['foot.' + name + 'Foot'] = more.pop(name + 'Foot', (0, 0, 0, 0))
    pose.update(more)
    return pose


def resolve(pose):
    """Puts the wrists where the arms' angles take them, then solves the limbs."""
    out = {k: v for k, v in pose.items() if not k.startswith(('arm.', 'fist.'))}
    turns, heads = {}, {}
    for bone in ('Hips', 'Spine', 'Chest'):
        head, _, parent, _ = BONES[bone]
        base = turns.get(parent, euler((0, 0, 0)))
        turns[bone] = base @ euler(out.get(bone, (0, 0, 0)))
        heads[bone] = Vector(head) + Vector(out['loc']) if bone == 'Hips' else \
            heads[parent] + base @ (Vector(head) - Vector(BONES[parent][0]))
    lean = math.degrees(sum(out.get(b, (0, 0, 0))[0] for b in ('Hips', 'Spine', 'Chest')))
    wrists = {}
    for side, x in SIDES:
        angle, splay, reach, wrist = pose['arm.' + side]
        # The boulder of the shoulder takes part of the swing, so the armpit is not torn open.
        own = min(max(math.radians(angle - REST_ARM[0] + lean) * .45, -.5), 1.2)
        rise = min(max(math.radians(splay - REST_ARM[1]) * .45, -.15), .5)
        blade = (-own, -x * rise, 0)
        out[side + 'Shoulder'] = blade
        socket = heads['Chest'] + turns['Chest'] @ (Vector(BONES[side + 'Shoulder'][0]) - Vector(BONES['Chest'][0]) + euler(blade) @ (
            Vector(BONES[side + 'Arm'][0]) - Vector(BONES[side + 'Shoulder'][0])))
        a, s = math.radians(angle), math.radians(splay)
        line = Vector((x * math.sin(s), -math.sin(a) * math.cos(s), -math.cos(a) * math.cos(s)))
        out['foot.' + side + 'Hand'] = (*(socket + line * reach * ARM_LENGTH - Vector(BONES[side + 'Hand'][0])), 0)
        wrists[side + 'Hand'] = (-math.radians(wrist), 0, 0)
        fist = pose['fist.' + side][0]
        wrists[side + 'Fingers'] = (0, x * 1.15 * fist, 0)
        wrists[side + 'Tips'] = (0, x * 1.25 * fist, 0)
        wrists[side + 'Thumb'] = (.7 * fist, -x * .75 * fist, 0)
    # The hands ride on the forearms.
    return solve(BONES, out) | wrists


def keys(*entries):
    return lambda frame, frames: track(list(entries), frame, NEUTRAL)


def add(pose, bone, turn):
    pose[bone] = tuple(a + b for a, b in zip(pose.get(bone, (0, 0, 0)), turn))


REST = body()

# attack: the right fist drawn back beside the ribs with the shoulders turned away, then driven straight ahead on a step
# of the left foot.
PUNCH_BACK = body(lean=2, twist=-34, back=.045, up=-.035, side=-.02, Right=(12, 24, .62, 0), RightFist=1, Left=(68, 6, .74, 0), LeftFist=.8,
                  LeftFoot=(0, -.03, .035, .15))
PUNCH_HANG = body(lean=0, twist=-42, back=.055, up=-.04, side=-.025, Right=(4, 27, .60, 0), RightFist=1, Left=(74, 5, .78, 0), LeftFist=.8,
                  LeftFoot=(0, -.06, .05, .1))
PUNCH_OUT = body(lean=17, twist=42, back=-.10, up=-.055, Right=(86, -8, .99, 0), RightFist=1, Left=(-6, 28, .72, 0), LeftFist=1,
                 LeftFoot=(0, -.13, 0, 0), RightFoot=(0, 0, 0, 0))
PUNCH_HELD = body(lean=15, twist=38, back=-.09, up=-.05, Right=(83, -7, .96, 0), RightFist=1, Left=(-4, 28, .72, 0), LeftFist=1,
                  LeftFoot=(0, -.13, 0, 0), RightFoot=(0, 0, 0, 0))

# attack_shockwave: the right fist hauled up behind the head, the whole body bent back under it; then it bends over
# the spot, looking down at it, and drives the fist straight down from beside its face.
SQUAT = body(lean=16, twist=-8, back=.02, up=-.06, Right=(20, 20, .85, 0), RightFist=1, Left=(20, 18, .85, 0), LeftFist=.6)
QUAKE_UP = body(lean=-12, twist=-26, back=.035, up=-.01, Right=(172, 20, .90, 0), RightFist=1, Left=(66, 20, .84, 0), LeftFist=.6)
QUAKE_HANG = body(lean=-20, twist=-34, back=.045, up=0, gaze=4, Right=(194, 20, .84, 0), RightFist=1, Left=(80, 20, .86, 0), LeftFist=.6,
                  LeftFoot=(0, -.04, .06, .1))
QUAKE_THROUGH = body(lean=34, twist=-14, back=0, up=-.05, gaze=-30, Right=(22, 12, .50, -20), RightFist=1, Left=(20, 30, .84, 0), LeftFist=1,
                     LeftFoot=(.01, -.09, .02, .05))
QUAKE_DOWN = body(lean=60, twist=24, back=.0, up=-.118, gaze=-62, Right=(3, -2, .995, 0), RightFist=1, Left=(-28, 34, .80, 0), LeftFist=1,
                  LeftFoot=(.01, -.10, 0, 0), RightFoot=(-.01, .06, 0, 0))
QUAKE_HELD = body(lean=57, twist=22, back=.0, up=-.137, gaze=-56, Right=(3, -2, .97, 0), RightFist=1, Left=(-18, 32, .82, 0), LeftFist=1,
                  LeftFoot=(.01, -.10, 0, 0), RightFoot=(-.01, .06, 0, 0))


# attack_stomp: a knee drawn up to the chest and the foot driven down, the arms held low at the sides; the right one three times, each
# from higher.
def raised(foot, high):
    """foot: 'Left' / 'Right' in the air, the weight over the other one."""
    x = 1 if foot == 'Left' else -1
    other = 'Right' if foot == 'Left' else 'Left'
    return body(lean=-6 - 8 * high, tilt=-x * (9 + 4 * high), side=-x * .085, back=.02, up=-.012,
                **{foot: (-4 - 8 * high, 30, .86, 0), other: (24 + 8 * high, 32, .86, 0), 'LeftFist': 1, 'RightFist': 1,
                   foot + 'Foot': (x * .01, -.11 - .03 * high, .17 + .06 * high, -.15), other + 'Foot': (0, 0, 0, 0)})


def stamped(foot, hard):
    x = 1 if foot == 'Left' else -1
    other = 'Right' if foot == 'Left' else 'Left'
    return body(lean=22 + 8 * hard, tilt=x * 5, side=x * .035, back=-.02, up=-.075 - .03 * hard, gaze=-6,
                **{foot: (22, 30, .84, 0), other: (6, 34, .84, 0), 'LeftFist': 1, 'RightFist': 1,
                   foot + 'Foot': (x * .02, -.05, 0, 0), other + 'Foot': (0, 0, 0, 0)})


# attack_skill: folds up over its crossed fists, then throws its chest and arms open.
GATHER = body(lean=34, up=-.10, back=.03, gaze=-26, Right=(52, -12, .72, 0), RightFist=1, Left=(44, -10, .74, 0), LeftFist=1)
BURST = body(lean=-20, up=.004, back=.01, gaze=26, Right=(62, 62, .84, 0), RightFist=1, Left=(62, 62, .84, 0), LeftFist=1,
             LeftFoot=(.02, 0, 0, 0), RightFoot=(-.02, 0, 0, 0))
SKILL_BURST = 24


def attack_skill(frame, frames):
    pose = track([(0, REST), (12, GATHER, 'out'), (19, GATHER), (SKILL_BURST + 1, BURST, 'out'), (46, BURST), (frames, REST)], frame, NEUTRAL)
    # Shaking with it, while it gathers and while it is out.
    power = max(min((frame - 10) / 5, (21 - frame) / 2, 1) * .5, min((frame - 23) / 3, (48 - frame) / 8, 1), 0)
    shake = math.sin(frame * 2.2) * power
    add(pose, 'Head', (.03 * shake, 0, 0))
    add(pose, 'Chest', (.014 * shake, 0, .01 * shake))
    return pose


def idle(frame, frames):
    """Slow breath of a thing that weighs tons; the arms hang and sway a little behind the body."""
    p = 2 * math.pi * frame / frames
    w = math.sin(p)
    late = math.sin(p - .8)
    angle, out, reach, _ = REST_ARM
    return body(lean=1.2 * w, up=-.006 * (1 - math.cos(p)), twist=1.5 * math.sin(p + .6), gaze=-1.5 * w,
                Left=(angle + 2.5 * late, out + 1.5 * w, reach, 0), Right=(angle + 2 * late, out + 1.5 * w, reach, 0),
                LeftFist=.12 + .1 * w, RightFist=.12 + .1 * w)


def walk(frame, frames):
    """A ponderous march: the weight rolls over each planted foot, the arms swing against the legs."""
    phase = frame / frames
    p = 2 * math.pi * phase
    # The left foot is in the middle of its swing at phase .81, the right one at .31.
    steps = gait(phase, {'LeftFoot': 0, 'RightFoot': .5}, .19, .06, .62)
    sway = math.sin(p)  # over the left foot while it stands (phase .31)
    ahead = math.cos(p)  # the left foot in front
    for foot, (x, y, z, pitch) in steps.items():
        steps[foot] = (x, y, z, pitch * .35)
    angle, out, reach, _ = REST_ARM
    return body(lean=7, side=.035 * sway, tilt=3.5 * sway, twist=9 * ahead, gaze=-2, up=-.022 + .010 * math.cos(2 * p + math.pi),
                Left=(angle + 4 - 24 * ahead, out + 2, reach * (.97 - .03 * ahead), 0),
                Right=(angle + 4 + 24 * ahead, out + 2, reach * (.97 + .03 * ahead), 0),
                LeftFist=.45, RightFist=.45) | steps


# Behind both forearms, the head drawn in.
GUARD = body(lean=10, up=-.06, back=.03, gaze=-10, Right=(98, -4, .66, 0), RightFist=1, Left=(90, -4, .70, 0), LeftFist=1,
             LeftFoot=(0, -.04, 0, 0), RightFoot=(0, .04, 0, 0))


def guard(frame, frames):
    pose = track([(0, REST), (8, GUARD, 'out'), (frames, GUARD)], frame, NEUTRAL)
    add(pose, 'Spine', (.010 * math.sin(frame * .4) * min(frame / 8, 1), 0, 0))
    return pose


HIT = body(lean=-12, twist=18, back=.05, up=-.02, gaze=14, Right=(34, 34, .84, 0), Left=(-14, 34, .84, 0), RightFist=.3, LeftFist=.3)
# Falling: rears, the knees give, it drops onto them and folds up over them.
REEL = body(lean=-16, twist=6, back=.03, up=-.015, gaze=24, Right=(30, 36, .86, 0), Left=(24, 38, .86, 0))
BUCKLE = body(lean=12, twist=3, back=.02, up=-.10, gaze=0, Right=(10, 24, .92, 0), Left=(8, 24, .92, 0))
KNEEL = body(lean=20, twist=0, back=-.02, up=-.235, gaze=-10, Right=(12, 24, .90, 0), Left=(10, 24, .90, 0),
             LeftFoot=(.01, .15, .112, 1.05), RightFoot=(-.01, .15, .112, 1.05))
SLUMP = body(lean=62, twist=5, tilt=3, back=.03, up=-.26, gaze=-50, Right=(26, 26, .80, 40), Left=(20, 28, .78, 40), RightFist=.2, LeftFist=.2,
             LeftFoot=(.01, .15, .112, 1.05), RightFoot=(-.01, .15, .112, 1.05))
SLUMP_BOUNCE = body(lean=57, twist=5, tilt=3, back=.03, up=-.25, gaze=-42, Right=(26, 26, .82, 30), Left=(20, 28, .80, 30), RightFist=.2, LeftFist=.2,
                    LeftFoot=(.01, .15, .112, 1.05), RightFoot=(-.01, .15, .112, 1.05))

# Clips played faster than they are keyed here; monster_fx.gd PACE is the same.
PACE = 1.4
FAST = ('walk', 'attack', 'attack_shockwave', 'attack_stomp', 'attack_skill')
# (name, frames at 30 a second, loops, pose). The blows' frames are what monster_edit/golem_fx.gd goes by.
CLIPS = [(name, frames, loops, lambda f, n, at=pose_at: resolve(at(f, n))) for name, frames, loops, pose_at in [
    ('idle', 90, True, idle),
    ('walk', 44, True, walk),
    ('attack', 44, False, keys((0, REST), (10, PUNCH_BACK, 'out'), (15, PUNCH_HANG), (19, PUNCH_OUT, 'in'), (23, PUNCH_HELD, 'out'), (28, PUNCH_HELD),
                               (44, REST))),
    ('attack_shockwave', 75, False, keys((0, REST), (9, SQUAT), (21, QUAKE_UP, 'out'), (28, QUAKE_HANG), (30, QUAKE_THROUGH, 'line'),
                                         (31, QUAKE_DOWN, 'line'), (36, QUAKE_HELD, 'out'), (53, QUAKE_HELD), (75, REST))),
    ('attack_stomp', 98, False, keys((0, REST), (8, SQUAT), (20, raised('Right', .5), 'out'), (24, raised('Right', .6)), (26, stamped('Right', 0), 'line'),
                                      (30, stamped('Right', 0)), (40, raised('Right', .7), 'out'), (43, raised('Right', .8)), (45, stamped('Right', .4), 'line'),
                                      (49, stamped('Right', .4)), (61, raised('Right', 1), 'out'), (65, raised('Right', 1.1)), (67, stamped('Right', 1), 'line'),
                                      (80, stamped('Right', .9)), (98, REST))),
    ('attack_skill', 68, False, attack_skill),
    ('guard', 30, False, guard),
    ('hit', 18, False, keys((0, REST), (4, HIT, 'out'), (18, REST))),
    ('death', 84, False, keys((0, REST), (10, REEL, 'out'), (18, REEL), (30, BUCKLE), (40, KNEEL, 'in'), (50, KNEEL), (62, SLUMP, 'in'),
                              (65, SLUMP_BOUNCE, 'out'), (69, SLUMP, 'in'), (84, SLUMP))),
]]
