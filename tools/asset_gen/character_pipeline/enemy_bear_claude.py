"""The bear: the skeleton, the mesh clean-up and the clips of --id bear_claude for build_enemy.py.

Made from assets/characters/tripo/enemy/bear.

The bear stands on four paws and rears up on its hind legs to strike. A fore paw is either planted on the ground or
swung about its shoulder; a pose says which in 'arm.<Side>': (free, angle, out, reach, wrist)
    free   0 planted (at 'plant.<Side>', an offset from its rest place) .. 1 swung
    angle  of the arm in the bear's side plane, degrees: 0 hangs down, 90 points ahead, 180 straight up
    out    degrees away from the middle
    reach  of the arm's full length
    wrist  degrees the paw bends forward from the line of the arm
The angles do not depend on how far the body is reared, so a swing between two keys is an arc.
"""
import math

import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from enemy_boar import gait
from enemy_ik import euler, solve, track

BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .28, .46), (0, .13, .51), 'Root', .15),
    'Spine': ((0, .13, .51), (0, -.02, .55), 'Hips', .17),
    'Chest': ((0, -.02, .55), (0, -.17, .54), 'Spine', .17),
    'Neck': ((0, -.17, .54), (0, -.29, .47), 'Chest', .11),
    'Head': ((0, -.29, .47), (0, -.46, .40), 'Neck', .08),
    'Jaw': ((0, -.35, .34), (0, -.42, .285), 'Head', .015),
    'Tail': ((0, .41, .39), (0, .46, .34), 'Hips', .03),
}
for side, x in (('Left', 1), ('Right', -1)):
    BONES.update({
        side + 'Shoulder': ((x * .07, -.07, .60), (x * .15, -.11, .50), 'Chest', .06),
        side + 'Arm': ((x * .15, -.11, .50), (x * .185, -.06, .28), side + 'Shoulder', .075),
        side + 'ForeArm': ((x * .185, -.06, .28), (x * .175, -.145, .09), side + 'Arm', .05),
        side + 'Hand': ((x * .175, -.145, .09), (x * .175, -.26, .02), side + 'ForeArm', .04),
        side + 'UpLeg': ((x * .11, .27, .42), (x * .15, .20, .235), 'Hips', .09),
        side + 'Leg': ((x * .15, .20, .235), (x * .17, .305, .105), side + 'UpLeg', .05),
        side + 'Foot': ((x * .17, .305, .105), (x * .175, .20, .02), side + 'Leg', .04),
    })

SIDES = (('Left', 1), ('Right', -1))
ARM_LENGTH = sum((Vector(BONES[b][1]) - Vector(BONES[b][0])).length for b in ('LeftArm', 'LeftForeArm'))


# --- Mesh -------------------------------------------------------------------------------------

def clean(mesh):
    """Takes off the two sheets Tripo added: the one hanging from the tail to the ground behind the rump, and the
    scrap lying under the right fore paw. Both are closed again where they were attached."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    # The importer splits vertices along UV seams; UVs live on the corners, so nothing is lost.
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    assert all(e.is_manifold for e in bm.edges), 'expected a closed mesh'

    # Below this height the sheet touches nothing: it hangs by a neck 5 cm wide under the tail.
    sheet = grow(bm, (0, .45, .05), lambda co: co.z < .318)
    assert 400 < len(sheet) < 700 and all(v.co.y > .39 for v in sheet), f'rear sheet: {len(sheet)} vertices'
    cut(bm, sheet)

    # The scrap is what lies flat on the ground where the left paw, mirrored, has nothing.
    skin = BVHTree.FromBMesh(bm)
    mirror = Matrix.Diagonal((-1, 1, 1))
    underfoot = [v for v in bm.verts if v.co.x < 0 and v.co.y < .08 and v.co.z < .035]
    away = {v: skin.find_nearest(mirror @ v.co) for v in underfoot}
    # The splinters that stay along the edge of the paw (behind the claws) are laid onto its skin instead.
    for vert, (spot, _, _, distance) in away.items():
        if .003 < distance <= .009 and vert.co.y > -.215:
            vert.co = mirror @ spot
    scrap = [v for v, hit in away.items() if hit[3] > .009]
    assert 80 < len(scrap) < 400, f'scrap under the paw: {len(scrap)} vertices'
    cut(bm, scrap)
    # Crumbs of it the cut set loose.
    main = grow(bm, (0, 0, .7), lambda co: True)
    crumbs = [v for v in bm.verts if v not in main]
    bmesh.ops.delete(bm, geom=crumbs, context='VERTS')
    print('Took off the rear sheet', len(sheet), 'and the scrap', len(scrap), '+', len(crumbs), 'vertices')
    assert not any(e.is_boundary for e in bm.edges), 'left a hole'
    bm.to_mesh(mesh.data)
    bm.free()


def grow(bm, seed, inside):
    """The vertices joined to the one nearest seed without leaving inside(co)."""
    start = min(bm.verts, key=lambda v: (v.co - Vector(seed)).length_squared)
    found, stack = {start}, [start]
    while stack:
        vert = stack.pop()
        for edge in vert.link_edges:
            other = edge.other_vert(vert)
            if other not in found and inside(other.co):
                found.add(other)
                stack.append(other)
    return found


def cut(bm, verts):
    """Deletes verts and closes the holes that leaves, painted like the skin at their rim."""
    bmesh.ops.delete(bm, geom=list(verts), context='VERTS')
    uv = bm.loops.layers.uv.active
    # Where the rim touches itself there is no simple hole to fill: eat such corners away first.
    while pinched := [v for v in bm.verts if not v.link_faces or sum(e.is_boundary for e in v.link_edges) > 2]:
        bmesh.ops.delete(bm, geom=pinched, context='VERTS')
    rim = [e for e in bm.edges if e.is_boundary]
    skin = rim[0].link_loops[0][uv].uv.copy()
    faces = bmesh.ops.holes_fill(bm, edges=rim, sides=0)['faces']
    faces = bmesh.ops.triangulate(bm, faces=faces)['faces']
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    for face in faces:
        for loop in face.loops:
            loop[uv].uv = skin


# --- Poses ------------------------------------------------------------------------------------

def rest_arm():
    """The planted arm in the terms of 'arm.<Side>'."""
    line = Vector(BONES['LeftHand'][0]) - Vector(BONES['LeftArm'][0])
    angle = math.degrees(math.atan2(-line.y, -line.z))
    return (0, angle, math.degrees(math.asin(line.x / line.length)), line.length / ARM_LENGTH, 0)


REST_ARM = rest_arm()
NEUTRAL = {'arm.Left': REST_ARM, 'arm.Right': REST_ARM}


def body(rear=0., twist=0., gaze=None, jaw=0., back=0., up=0., **more):
    """rear: degrees the trunk is raised (90 upright), twist: degrees the shoulders turn to its left. gaze: degrees the
    muzzle is lifted from where it points at rest (by itself it keeps looking ahead). jaw: closed by this much, opened
    below 0 (at rest it hangs open). back, up: metres the hips move."""
    gaze = rear * .12 if gaze is None else gaze
    lift, turn, nod = math.radians(rear), math.radians(twist), math.radians(rear - gaze)
    pose = {'loc': (0, back, up), 'Hips': (-.66 * lift, 0, .25 * turn), 'Spine': (-.20 * lift, 0, .35 * turn),
            'Chest': (-.14 * lift, 0, .40 * turn), 'Neck': (.55 * nod, 0, -.45 * turn), 'Head': (.45 * nod, 0, -.35 * turn),
            'Jaw': (-jaw, 0, 0)}
    for side, _ in SIDES:
        pose['arm.' + side] = more.pop(side, REST_ARM)
        pose['plant.' + side] = more.pop(side + 'Plant', (0, 0, 0))
        pose['foot.' + side + 'Foot'] = more.pop(side + 'Foot', (0, 0, 0, 0))
    pose.update(more)
    return pose


def swung(angle, out=8, reach=.95, wrist=0):
    return (1, angle, out, reach, wrist)


def resolve(pose):
    """Puts the paws where the arms' angles take them, then solves the limbs."""
    out = {k: v for k, v in pose.items() if not k.startswith(('arm.', 'plant.'))}
    reared = -math.degrees(sum(out.get(b, (0, 0, 0))[0] for b in ('Hips', 'Spine', 'Chest')))
    turns, heads = {}, {}
    for bone in ('Hips', 'Spine', 'Chest'):
        head, _, parent, _ = BONES[bone]
        base = turns.get(parent, euler((0, 0, 0)))
        turns[bone] = base @ euler(out.get(bone, (0, 0, 0)))
        heads[bone] = Vector(head) + Vector(out['loc']) if bone == 'Hips' else \
            heads[parent] + base @ (Vector(head) - Vector(BONES[parent][0]))
    for side, x in SIDES:
        free, angle, splay, reach, wrist = pose.get('arm.' + side, REST_ARM)
        # The shoulder blade takes part of the swing, so the armpit is not torn open.
        own = min(max(math.radians(angle - REST_ARM[1] - reared) * .30, -.35), .75) * free
        blade = euler((-own, x * .25 * max(own, 0), 0))
        out[side + 'Shoulder'] = (-own, x * .25 * max(own, 0), 0)
        socket = heads['Chest'] + turns['Chest'] @ (Vector(BONES[side + 'Shoulder'][0]) - Vector(BONES['Chest'][0])
                                                    + blade @ (Vector(BONES[side + 'Arm'][0]) - Vector(BONES[side + 'Shoulder'][0])))
        a, s = math.radians(angle), math.radians(splay)
        line = Vector((x * math.sin(s), -math.sin(a) * math.cos(s), -math.cos(a) * math.cos(s)))
        rest = Vector(BONES[side + 'Hand'][0])
        plant = Vector(pose.get('plant.' + side, (0, 0, 0)))
        paw = plant.lerp(socket + line * reach * ARM_LENGTH - rest, free)
        out['foot.' + side + 'Hand'] = (*paw, free * math.radians(wrist + REST_ARM[1] - angle))
    return solve(BONES, out)


def keys(*entries):
    return lambda frame, frames: track(list(entries), frame, NEUTRAL)


REST = body()
# Sunk onto its haunches, about to throw itself up.
COIL = body(rear=-3, back=.035, up=-.055, gaze=4, jaw=.12)

# attack: half up, the right paw drawn back over the head with the shoulder behind it, the left one held off the
# ground; then it falls across and forward onto the paw.
CLAW_UP = body(rear=40, twist=-24, gaze=2, jaw=-.10, back=.01, up=.01, Right=swung(176, 16, .84, -12), Left=swung(52, 12, .74, 32))
CLAW_HANG = body(rear=45, twist=-30, gaze=3, jaw=-.16, back=.02, up=.018, Right=swung(192, 15, .80, -20), Left=swung(58, 12, .72, 36))
CLAW_THROUGH = body(rear=19, twist=8, gaze=-2, jaw=-.12, back=-.03, up=-.01, Right=swung(84, 0, .99, 10), Left=swung(26, 14, .84, 20))
CLAW_DOWN = body(rear=-3, twist=22, gaze=-5, jaw=.05, back=-.065, up=-.045, RightPlant=(.075, -.11, 0), LeftPlant=(.02, 0, 0))
CLAW_SETTLE = body(rear=-1, twist=15, gaze=0, jaw=0, back=-.045, up=-.02, RightPlant=(.075, -.11, 0), LeftPlant=(.02, 0, 0))

# attack_slam: upright on its hind legs, both paws high; it hangs there, then comes down with all its weight.
TOWER = body(rear=66, gaze=8, jaw=-.12, back=-.035, up=.05, Right=swung(172, 15, .92, -8), Left=swung(172, 15, .92, -8))
TOWER_HANG = body(rear=73, gaze=14, jaw=-.22, back=-.02, up=.055, Right=swung(192, 14, .88, -18), Left=swung(192, 14, .88, -18))
SLAM_THROUGH = body(rear=36, gaze=-2, jaw=-.15, back=-.05, up=.01, Right=swung(96, 5, .99, 8), Left=swung(96, 5, .99, 8))
SLAM_DOWN = body(rear=-7, gaze=-10, jaw=.08, back=-.10, up=-.065, RightPlant=(.03, -.15, 0), LeftPlant=(-.03, -.15, 0))
SLAM_SETTLE = body(rear=-2, gaze=-3, jaw=0, back=-.07, up=-.025, RightPlant=(.03, -.15, 0), LeftPlant=(-.03, -.15, 0))

# attack_double: up as for the slam; the right paw cuts down while the left stays high, then the left one follows and
# takes the body down with it.
FIRST_THROUGH = body(rear=61, twist=2, gaze=4, jaw=-.15, back=-.04, up=.04, Right=swung(104, 4, .99, 6), Left=swung(186, 16, .86, -14))
FIRST_DOWN = body(rear=52, twist=25, gaze=0, jaw=-.10, back=-.05, up=.015, Right=swung(28, -6, .97, 24), Left=swung(192, 18, .84, -18))
FIRST_HOLD = body(rear=54, twist=30, gaze=2, jaw=-.18, back=-.045, up=.02, Right=swung(20, -5, .93, 30), Left=swung(200, 18, .82, -22))
SECOND_THROUGH = body(rear=28, twist=-4, gaze=-2, jaw=-.15, back=-.06, up=0, Right=swung(16, 8, .92, 18), Left=swung(90, 2, .99, 8))
SECOND_DOWN = body(rear=-5, twist=-20, gaze=-8, jaw=.08, back=-.09, up=-.06, LeftPlant=(-.075, -.14, 0), RightPlant=(-.01, -.02, 0))
SECOND_SETTLE = body(rear=-1, twist=-13, gaze=-2, jaw=0, back=-.06, up=-.025, LeftPlant=(-.075, -.14, 0), RightPlant=(-.01, -.02, 0))

# attack_skill: gathers itself low with the head tucked in, then stands up to its full height, spreads its arms and roars.
GATHER = body(rear=-6, back=.045, up=-.085, gaze=-22, jaw=.22)
ROAR = body(rear=74, gaze=36, jaw=-.40, back=-.02, up=.055, Right=swung(74, 58, .90, -28), Left=swung(74, 58, .90, -28))
ROAR_DRAW = body(rear=62, gaze=-14, jaw=.15, back=-.03, up=.035, Right=swung(84, 10, .66, 26), Left=swung(84, 10, .66, 26))
TOUCH_DOWN = body(rear=-3, gaze=-4, jaw=0, back=-.02, up=-.035)


def attack_skill(frame, frames):
    pose = track([(0, REST), (11, GATHER), (21, ROAR_DRAW, 'out'), (26, ROAR, 'out'), (46, ROAR), (58, TOUCH_DOWN, 'in'),
                  (frames, REST)], frame, NEUTRAL)
    if 24 <= frame <= 48:
        # The roar shakes it.
        power = min((frame - 24) / 4, (48 - frame) / 6, 1)
        shake = math.sin(frame * 2.1) * power
        add(pose, 'Head', (.035 * shake, 0, .05 * math.sin(frame * .55) * power))
        add(pose, 'Chest', (.012 * shake, 0, 0))
        add(pose, 'Jaw', (.05 * shake, 0, 0))
    return pose


def add(pose, bone, turn):
    pose[bone] = tuple(a + b for a, b in zip(pose.get(bone, (0, 0, 0)), turn))


def idle(frame, frames):
    """Slow heavy breath; the head swings low from side to side."""
    p = 2 * math.pi * frame / frames
    w = math.sin(p)
    return body(up=-.005 * (1 - math.cos(p)), Spine=(-.014 * w, 0, 0), Chest=(.018 * w, 0, .012 * math.sin(p + .8)),
                Neck=(.03 * w, 0, .045 * math.sin(p + .8)), Head=(-.02 * w, .02 * w, .05 * math.sin(p + .4)),
                Jaw=(-.06 * (1 - math.cos(2 * p)), 0, 0), Tail=(0, 0, .12 * math.sin(2 * p)))


def paws(steps):
    """Fore paws of a gait, from 'foot.' to 'plant.', with the bend of the lifted paw kept apart."""
    return {'foot.' + s + 'Foot': steps['foot.' + s + 'Foot'] for s, _ in SIDES}, \
        {s: steps['foot.' + s + 'Hand'] for s, _ in SIDES}


def walk(frame, frames):
    """The rolling amble of a bear: both legs of a side nearly together, the weight swaying over the other side."""
    phase = frame / frames
    p = 2 * math.pi * phase
    hind, fore = paws(gait(phase, {'LeftFoot': 0, 'LeftHand': .82, 'RightFoot': .5, 'RightHand': .32}, .20, .05, .62))
    w = math.sin(p)
    pose = body(gaze=-4, Hips=(0, .045 * w, .05 * w), Spine=(0, 0, -.03 * w), Chest=(0, -.05 * math.sin(p - .9), -.05 * w),
                Neck=(.05 + .03 * math.cos(2 * p), 0, -.05 * w), Head=(.03 * math.cos(2 * p + .7), .03 * w, 0),
                Tail=(0, 0, .12 * w), Jaw=(-.10, 0, 0))
    pose['loc'] = (.012 * w, 0, -.016 + .007 * math.cos(2 * p))
    return pose | hind | {'plant.' + s: v[:3] for s, v in fore.items()} | {'curl.' + s: v[3] for s, v in fore.items()}


def run(frame, frames):
    """A gallop that bounds: gathered under the belly, then stretched out."""
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    hind, fore = paws(gait(phase, {'LeftFoot': .07, 'RightFoot': -.07, 'LeftHand': .57, 'RightHand': .43}, .34, .085, .42))
    pose = body(Hips=(.11 * w, 0, 0), Spine=(-.09 * w, 0, 0), Chest=(-.09 * w, 0, 0), Neck=(.10 + .05 * w, 0, 0),
                Head=(.02 + .05 * w, 0, 0), Jaw=(.05, 0, 0), Tail=(.3 + .1 * w, 0, 0))
    pose['loc'] = (0, 0, -.02 + .035 * math.sin(p + 2.4))
    return pose | hind | {'plant.' + s: v[:3] for s, v in fore.items()} | {'curl.' + s: v[3] for s, v in fore.items()}


def with_curl(pose):
    """resolve(), with a paw lifted in a gait bent at the wrist."""
    curl = {s: pose.pop('curl.' + s, 0) for s, _ in SIDES}
    if any(curl.values()):
        flat = resolve(dict(pose))
        for side, x in SIDES:
            if curl[side]:
                flat[side + 'Hand'] = flat[side + 'Hand'] @ euler((curl[side], 0, 0))
        return flat
    return resolve(pose)


# Half up behind its crossed forearms, the head drawn in.
GUARD = body(rear=42, gaze=-14, jaw=.2, back=.01, up=-.035, Right=swung(78, -12, .66, 28), Left=swung(68, -10, .72, 28))


def guard(frame, frames):
    pose = track([(0, REST), (8, GUARD, 'out'), (frames, GUARD)], frame, NEUTRAL)
    add(pose, 'Spine', (.012 * math.sin(frame * .4) * min(frame / 8, 1), 0, 0))
    return pose


HIT = body(rear=9, twist=-16, gaze=26, jaw=-.12, back=.06, up=-.01, Right=(.55, 40, 14, .85, 30), Neck=(-.10, .12, .12))
# Falling: a last cry half up, then the forelegs give, the belly comes down and the chin after it.
CRY = body(rear=26, gaze=42, jaw=-.25, back=.02, up=0, Right=swung(38, 10, .84, 30), Left=swung(30, 10, .86, 30))
KNEEL = body(rear=-9, twist=6, gaze=-12, jaw=.1, back=-.01, up=-.10, LeftPlant=(.03, -.05, 0), RightPlant=(-.03, -.07, 0))
LIE = body(rear=-4, twist=5, gaze=-9, jaw=.18, back=-.03, up=-.245, LeftPlant=(.075, -.17, -.035), RightPlant=(-.075, -.20, -.035),
           LeftFoot=(.07, -.05, -.035, -.25), RightFoot=(-.07, -.05, -.035, -.25), Tail=(-.2, 0, .1))
LIE_BOUNCE = dict(LIE, loc=(0, -.03, -.225))

# (name, frames at 30 a second, loops, pose). The strikes' frames are what monster_edit/bear_claude_fx.gd cuts by.
CLIPS = [(name, frames, loops, lambda f, n, at=pose_at: with_curl(at(f, n))) for name, frames, loops, pose_at in [
    ('idle', 72, True, idle),
    ('walk', 36, True, walk),
    ('run', 18, True, run),
    ('attack', 42, False, keys((0, REST), (6, COIL), (14, CLAW_UP, 'out'), (18, CLAW_HANG), (21, CLAW_THROUGH, 'in'), (23, CLAW_DOWN, 'line'),
                               (27, CLAW_SETTLE, 'out'), (31, CLAW_SETTLE), (42, REST))),
    ('attack_slam', 54, False, keys((0, REST), (8, COIL), (19, TOWER, 'out'), (25, TOWER_HANG), (28, SLAM_THROUGH, 'in'), (30, SLAM_DOWN, 'line'),
                                    (35, SLAM_SETTLE, 'out'), (41, SLAM_SETTLE), (54, REST))),
    ('attack_double', 64, False, keys((0, REST), (8, COIL), (19, TOWER, 'out'), (23, TOWER_HANG), (26, FIRST_THROUGH, 'in'), (28, FIRST_DOWN, 'line'),
                                      (33, FIRST_HOLD, 'out'), (37, SECOND_THROUGH, 'in'), (39, SECOND_DOWN, 'line'),
                                      (44, SECOND_SETTLE, 'out'), (50, SECOND_SETTLE), (64, REST))),
    ('attack_skill', 70, False, attack_skill),
    ('guard', 30, False, guard),
    ('hit', 18, False, keys((0, REST), (4, HIT, 'out'), (18, REST))),
    ('death', 78, False, keys((0, REST), (10, CRY, 'out'), (20, CRY), (34, KNEEL, 'in'), (42, KNEEL), (54, LIE, 'in'), (57, LIE_BOUNCE, 'out'),
                              (61, LIE, 'in'), (78, LIE))),
]]
