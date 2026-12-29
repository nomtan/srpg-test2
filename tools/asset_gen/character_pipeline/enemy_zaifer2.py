"""Zaifer in his second form: the skeleton, the skin's rules and the clips of --id zaifer2 for build_enemy.py.

Made from assets/characters/tripo/enemy/devil/0001_zaifer/2nd_model.glb (Tripo's smart mesh: one low mesh, 11,000 faces).

A boss that never moves from its place: a body without legs, standing out of the ground from the waist up (GROUND), a claw for
its right hand and a scythe grown out of its left forearm. It faces -Y, its right side is -X.
"""
import math

import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

from enemy_ik import euler, solve, track

# How high in the source the ground lies: the hips and the root of the tail are under it.
GROUND = .20
SIDES = (('Left', 1), ('Right', -1))
# The points of the claw and of the scythe.
TIPS = {'Left': (.022, -.36, .0), 'Right': (-.158, -.23, .03)}

BONES = {
    'Root': ((0, 0, .20), (0, 0, .28), None, None),
    'Hips': ((0, .0, .20), (0, .0, .30), 'Root', .10),
    'Spine': ((0, .0, .30), (0, -.01, .44), 'Hips', .10),
    'Chest': ((0, -.01, .44), (0, -.04, .70), 'Spine', .16),
    'Head': ((0, -.17, .66), (0, -.45, .68), 'Chest', .06),
    'Jaw': ((0, -.20, .47), (0, -.36, .33), 'Chest', .05),
    'Tail': ((0, .12, .25), (0, .27, .16), 'Hips', .04),
    'Tail1': ((0, .27, .16), (0, .41, .15), 'Tail', .03),
    'Tail2': ((0, .41, .15), (0, .49, .22), 'Tail1', .02),
    'Tail3': ((0, .49, .22), (0, .41, .36), 'Tail2', .01),
}
for side, x in SIDES:
    BONES.update({
        side + 'Shoulder': ((x * .16, -.12, .62), (x * .27, -.16, .57), 'Chest', .08),
        side + 'Arm': ((x * .27, -.16, .57), (x * .345, -.16, .44), side + 'Shoulder', .05),
        side + 'ForeArm': ((x * .345, -.16, .44), (x * .325, -.25, .22), side + 'Arm', .05),
        side + 'Hand': ((x * .325, -.25, .22), TIPS[side], side + 'ForeArm', .02),
    })


# --- Mesh -------------------------------------------------------------------------------------

def welded(mesh, co=None):
    """Which place each vertex is at: the source has every vertex along a seam of the texture twice."""
    co = np.array([v.co[:] for v in mesh.data.vertices]) if co is None else co
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    first = np.array([min(i for _, i, _ in kd.find_range(p, 2e-5)) for p in co])
    return np.unique(first, return_inverse=True)[1].ravel()


def islands(mesh, weld):
    parent = np.arange(weld.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for edge in mesh.data.edges:
        parent[find(weld[edge.vertices[0]])] = find(weld[edge.vertices[1]])
    return np.array([find(a) for a in weld])


def clean(mesh):
    """Drops the three specks that hang in the air beside the arms."""
    weld = welded(mesh)
    island = islands(mesh, weld)
    specks = [i for i in np.unique(island) if len(np.unique(weld[island == i])) < 12]
    assert len(specks) == 3, f'expected 3 specks, found {len(specks)}'
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(np.isin(island, specks))[0]], context='VERTS')
    bm.to_mesh(mesh.data)
    bm.free()


def settle(mesh):
    """Lets it down into the ground; the shift of the skeleton."""
    shift = Vector((0, 0, -GROUND))
    mesh.data.transform(Matrix.Translation(shift))
    return shift


# --- Skin -------------------------------------------------------------------------------------

def step(a, b, value):
    t = np.clip((value - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weights(mesh, co, names, w):
    """Bone does not bend: jaws, shoulder plates, forearms and scythe each move in one piece and only the flesh between gives."""
    index = {name: k for k, name in enumerate(names)}
    x, y, z = co.T
    out_x = np.abs(x)
    weld = welded(mesh, co)
    island = islands(mesh, weld)
    scythe = island == island[np.argmin(np.linalg.norm(co - np.array(TIPS['Left']), axis=1))]
    w = np.zeros_like(w)

    def give(name, share):
        """name takes share of what the others had."""
        w[:] = w * (1 - share[:, None])
        w[:, index[name]] += share

    w[:, index['Hips']] = 1
    give('Spine', step(.27, .36, z))
    give('Chest', step(.38, .50, z))
    for name, a, b in (('Tail', .09, .16), ('Tail1', .24, .30), ('Tail2', .38, .44)):
        give(name, step(a, b, y) * (z < .40))
    give('Tail3', step(.18, .26, z) * (y > .40))
    # The jaws. The corner of the mouth is a sheet of sinew that stretches between them.
    mouth = 1 - step(.095, .19, out_x)
    give('Head', step(.55, .66, z + .25 * np.minimum(y + .30, 0)) * step(.17, .27, -y) * (1 - step(.13, .20, out_x)))
    give('Head', step(.26, .33, -y) * step(.50, .56, z) * (out_x < .2) * (1 - step(.10, .16, out_x)))
    # The prongs of the chin hang before the ribs.
    give('Jaw', (1 - step(.40, .54, z)) * step(.17, .25, -y + .35 * np.maximum(.42 - z, 0)) * mouth * np.maximum(step(.255, .30, z), step(.25, .29, -y)))
    for side, sign in SIDES:
        along = sign * x
        plate = step(.185, .235, along) * step(.44, .50, z) * step(.01, .07, -y) * (y > -.32)
        give(side + 'Shoulder', plate)
        # The upper arm comes out from under the plate.
        arm = step(.215, .255, along) * (1 - step(.465, .515, z)) * (y < -.05) * ~scythe
        give(side + 'Arm', arm)
        if side == 'Right':
            low = ~scythe * (along > .10) * (y < np.where(z < .22, -.15, -.07)) * step(.225, .25, along + .9 * np.maximum(.30 - z, 0))
            give('RightForeArm', np.maximum(low * (1 - step(.425, .455, z)), step(.385, .40, along)))
            give('RightHand', (y < -.13) * (1 - step(.205, .235, z)) * (along > .12))
        else:
            low = (y < -.07) * step(.17, .20, along) * (y < -.16)
            give('LeftForeArm', np.maximum.reduce([low * (1 - step(.40, .43, z)), step(.385, .40, along) * 1., scythe * 1.]))
    return w


# --- Poses ------------------------------------------------------------------------------------

def pose(right, left, lean=0., twist=0., tilt=0., nod=0., look=0., jaw=0., up=0., ahead=0., right_pole=(-1, .3, .9), left_pole=(1, .3, .9), curl=0., tail=(0., 0.)):
    """right, left: where the points of the claw and the scythe are (x, y, height over the ground). pole: where the elbow points.
    lean, twist, tilt: degrees the body bends forward, turns to its left, leans to its left; nod, look: the head, down and to its
    left, from where the body takes it. jaw: degrees it closes from the gaping mouth of the source. up, ahead: the whole body
    out of the ground, and forward. curl: degrees the claw closes. tail: how far it is raised and swung to its left."""
    bend, turn, roll = (math.radians(v) for v in (lean, twist, tilt))
    return {'loc': (0, -ahead, up), 'Hips': (.15 * bend, .15 * roll, .20 * turn), 'Spine': (.45 * bend, .4 * roll, .40 * turn), 'Chest': (.40 * bend, .45 * roll, .40 * turn),
            'Head': (math.radians(nod), 0, math.radians(look)), 'Jaw': (-math.radians(jaw), 0, 0),
            'tip.Right': tuple(right), 'tip.Left': tuple(left), 'pole.Right': tuple(right_pole), 'pole.Left': tuple(left_pole), 'curl': (math.radians(curl),),
            'tail': tuple(math.radians(v) for v in tail)}


def resolve(pose_, bones=BONES, tips=TIPS):
    """The turns of all bones of one of pose(), for a skeleton with these bones and points of the claw and the scythe."""
    # The limbs are solved to the points.
    solved = {**bones, **{side + 'Tip': (tips[side], tips[side], side + 'ForeArm', 0) for side, _ in SIDES}}
    out = {k: v for k, v in pose_.items() if '.' not in k and k not in ('curl', 'tail')}
    raised, swung = pose_['tail']
    for k, name in enumerate(('Tail', 'Tail1', 'Tail2', 'Tail3')):
        out[name] = (raised * (.45, .25, .15, .15)[k], 0, swung * (.2, .3, .3, .2)[k])
    turn, place = Quaternion(), Vector(out['loc']) + Vector(bones['Hips'][0])
    for name, parent in (('Hips', None), ('Spine', 'Hips'), ('Chest', 'Spine')):
        if parent:
            place = place + turn @ (Vector(bones[name][0]) - Vector(bones[parent][0]))
        turn = turn @ euler(out[name])
    for side, _ in SIDES:
        root, joint = Vector(bones[side + 'Shoulder'][0]), Vector(bones[side + 'Arm'][0])
        goal = Vector(pose_['tip.' + side]) + Vector((0, 0, GROUND))
        # The plate over the shoulder follows the arm some of the way.
        want = turn.inverted() @ (goal - place) + Vector(bones['Chest'][0]) - joint
        swing = (Vector(tips[side]) - joint).rotation_difference(want)
        out[side + 'Shoulder'] = Quaternion().slerp(swing, min(.28, .45 / max(swing.angle, .01)))
        out[f'foot.{side}Tip'] = (*(goal - Vector(tips[side])), 0)
        out[f'pole.{side}Tip'] = pose_['pole.' + side]
    out = {k: v for k, v in solve(solved, out).items() if '.' not in k and not k.endswith('Tip')}
    out['RightHand'] = (0, -pose_['curl'][0], 0)
    return out


def moved(base, **more):
    """base with some channels moved by so much."""
    out = dict(base)
    for key, by in more.items():
        key = key.replace('__', '.')
        out[key] = tuple(a + b for a, b in zip(out[key], by))
    return out


# Leaning on the claw and the scythe, both set into the ground before it.
REST = pose((-.44, -.47, -.005), (.46, -.53, -.005), lean=4, jaw=20, tail=(34, 0))


def idle(frame, frames, *rig):
    p = 2 * math.pi * frame / frames
    breath, late = math.sin(p), math.sin(p - .8)
    return resolve(moved(REST, loc=(0, 0, .006 * breath), Spine=(-.025 * breath, 0, 0), Chest=(-.03 * breath, .012 * math.sin(p + 1), .02 * math.sin(p + .4)),
                         Head=(.05 * late, 0, .05 * math.sin(p + 2)), Jaw=(.09 * late, 0, 0), tail=(.10 * late, .30 * math.sin(p + .6))), *rig)


# --- Attacks: (seconds, pose[, ease into it]) -------------------------------------------------

def sweep(side):
    """The arm flung wide and out behind, then dragged flat over the ground before that half of the field, to the middle line."""
    sign = -1 if side == 'Right' else 1
    far = .10 if side == 'Left' else 0.

    def at(x, y, height, twist, other, **more):
        near, more['look'] = (sign * x, y, height), sign * more.get('look', 0)
        rest = (-sign * other[0], other[1], other[2])
        pole = {side.lower() + '_pole': (sign * 1., .5, 1.)}
        return pose(*((near, rest) if side == 'Right' else (rest, near)), twist=-sign * twist, tilt=sign * more.pop('tilt', 0), **pole, **more)

    planted = (.45, -.50, -.005)
    wind = at(.80, -.10, .34, -26, planted, lean=-3, tilt=5, look=14, jaw=34, tail=(38, sign * 20))
    hang = at(.80, .02, .40, -34, planted, lean=-6, tilt=7, look=18, jaw=38, tail=(40, sign * 28))
    drop = at(.86 + far * .5, -.26, .06, -20, planted, lean=8, tilt=8, look=12, jaw=10, tail=(36, sign * 10))
    side_ = at(.76 + far * .6, -.54 - far * .4, .015, -4, planted, lean=16, tilt=7, look=8, jaw=10, ahead=.01)
    front = at(.46 + far * .3, -.80 - far, .015, 14, planted, lean=20, tilt=4, look=0, jaw=14, ahead=.025, up=.01)
    middle = at(.04, -.84 - far, .02, 30, planted, lean=21, tilt=1, look=-8, jaw=14, ahead=.03, up=.01, tail=(30, -sign * 22))
    past = at(-.02, -.80 - far, .05, 35, planted, lean=20, look=-8, jaw=16, ahead=.03, up=.01, tail=(30, -sign * 30))
    home = at(.30, -.62, .10, 10, planted, lean=10, jaw=18)
    return [(.50, wind, 'out'), (.72, hang), (.84, drop, 'in'), (.90, side_, 'line'), (.96, front, 'line'), (1.03, middle, 'line'), (1.14, past, 'out'), (1.42, past), (1.78, home), (2.10, None)]


# The beam: reared back, the jaws drawn together over the gathering light, then thrown forward over both planted arms, the mouth
# agape and level.
_right, _left = (-.47, -.44, -.005), (.50, -.50, -.005)
GATHER = pose(_right, _left, lean=-9, nod=-4, jaw=40, up=.012, tail=(46, 0))
GATHER_DEEP = pose(_right, _left, lean=-14, nod=-6, jaw=30, up=.018, tail=(54, 0))
BLAST = pose(_right, _left, lean=20, nod=-22, jaw=-4, up=.035, ahead=.03, tail=(20, 0))
BLAST_END = pose(_right, _left, lean=16, nod=-18, jaw=-3, up=.035, ahead=.01, tail=(26, 0))
SPENT = pose(_right, _left, lean=17, nod=6, jaw=22, up=-.012, tail=(28, 0))


def quiver(a, b, start, end, shake, step_=.05):
    """From a to b, start to end, shaking by shake (radians)."""
    count = round((end - start) / step_)
    keys = []
    for i in range(1, count + 1):
        by = shake * (1 if i % 2 else -1)
        way = track([(0, a), (count, b, 'line')], i)
        keys.append((start + (end - start) * i / count, moved(way, Chest=(by, .4 * by, 0), Head=(-.7 * by, 0, .5 * by), Jaw=(.8 * by, 0, 0)), 'line'))
    return keys


# When the beam leaves the mouth and when it stops (scripts/monster_edit/zaifer2_fx.gd has the same).
FIRE, CEASE = 1.42, 2.90
BEAM = [(.45, GATHER, 'out'), *quiver(GATHER, GATHER_DEEP, .45, 1.30, .008), (1.42, BLAST, 'in'), *quiver(BLAST, BLAST_END, 1.42, 2.92, .014), (3.20, SPENT), (3.45, SPENT), (3.95, None)]

# Claw and scythe crossed before the mouth.
GUARD = pose((.10, -.62, .33), (-.12, -.68, .40), lean=9, nod=8, jaw=42, right_pole=(-1, 0, .1), left_pole=(1, 0, .1), tail=(24, 0))
HIT = pose((-.52, -.42, .10), (.56, -.44, .12), lean=-11, twist=9, tilt=5, nod=-12, look=10, jaw=2, tail=(48, 20))
# Dying it rears up, howling, breaks down over its arms and sinks into the ground it came out of.
HOWL = pose((-.66, -.30, .30), (.70, -.32, .34), lean=-17, nod=-24, jaw=-6, up=.02, tail=(60, 0))
BREAK = pose((-.50, -.58, .01), (.52, -.66, .01), lean=20, twist=5, nod=4, jaw=6, up=-.03, tail=(20, 10))
FALLEN = pose((-.56, -.62, .0), (.52, -.80, .0), lean=44, twist=7, tilt=5, nod=-26, look=6, jaw=26, up=-.075, right_pole=(-1, .3, .5), left_pole=(1, .3, .5), tail=(0, 22))
SETTLED = pose((-.56, -.62, .0), (.52, -.80, .0), lean=47, twist=8, tilt=6, nod=-27, look=7, jaw=30, up=-.095, right_pole=(-1, .3, .5), left_pole=(1, .3, .5), tail=(-6, 24))
DEATH = [(.45, HOWL, 'out'), *quiver(HOWL, HOWL, .45, 1.25, .02), (1.75, BREAK, 'in'), (2.10, moved(BREAK, loc=(0, 0, -.005))), (2.75, FALLEN, 'in'), (3.60, SETTLED, 'out')]


# --- Clips ------------------------------------------------------------------------------------

# All keyed at 60 a second; build_enemy.py (FINE) brings them back to their own pace.
FINE_FPS = 60


def played(keys, *rig):
    """Keys in seconds, from REST; a pose left out is REST."""
    ready = [(0, REST)] + [(round(k[0] * FINE_FPS), REST if k[1] is None else k[1], *k[2:]) for k in keys]
    return ready[-1][0], False, lambda frame, frames: resolve(track(ready, frame), *rig)


def clips(*rig):
    """All clips, for the skeleton rig (bones and tips of resolve())."""
    return [
        ('idle', 4 * FINE_FPS, True, lambda frame, frames: idle(frame, frames, *rig)),
        ('attack', *played(sweep('Right'), *rig)),
        ('attack_left', *played(sweep('Left'), *rig)),
        ('attack_beam', *played(BEAM, *rig)),
        ('guard', *played([(.28, GUARD, 'out'), (1., moved(GUARD, loc=(0, 0, -.004), Chest=(.012, 0, 0)))], *rig)),
        ('hit', *played([(.12, HIT, 'out'), (.62, None)], *rig)),
        ('death', *played(DEATH, *rig)),
    ]


CLIPS = clips()
FAST = [clip[0] for clip in CLIPS]
