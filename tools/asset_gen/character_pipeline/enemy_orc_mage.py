"""The orc mage (warlock): the skeleton, the skin's rules and the clips of --id orc_mage for build_enemy.py.

Made from assets/characters/tripo/enemy/orc_mage (model.glb, and staff_model.glb for the skull staff in his right hand).

A stocky biped with a big head: booted legs under a robe, a cloak down his back, short arms, the right fist closed round the staff, the left
palm open under a fire (drawn by monster_edit/orc_mage_fx.gd). He faces -Y, his right side is -X. pose() says how
far the wrists are from their rest places, which way the staff points and where the feet stand; resolve() turns that
into turns of the bones and lets the robe follow.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.kdtree import KDTree

from enemy_boar import gait
from enemy_ik import euler, solve, track
from enemy_side_paint import ball, ink_off

FACES, STAFF_FACES = 32000, 14000

BONES = {
    'Root': ((0, 0, 0), (0, 0, .15), None, None),
    'Hips': ((0, .01, .30), (0, .01, .38), 'Root', .1),
    'Spine': ((0, .01, .38), (0, .01, .46), 'Hips', .1),
    'Chest': ((0, .01, .46), (0, .01, .57), 'Spine', .1),
    'Neck': ((0, .01, .57), (0, .01, .63), 'Chest', .05),
    'Head': ((0, .01, .63), (0, .01, .97), 'Neck', .2),
    'FrontCloth': ((0, -.11, .34), (0, -.11, .12), 'Hips', 0),
    'BackCloth': ((0, .07, .34), (0, .08, .17), 'Hips', 0),
    # The cloak down his back: its upper half, then its hem in the middle and at both sides.
    'Cape': ((0, .11, .56), (0, .14, .38), 'Chest', 0),
    'CapeHem': ((0, .14, .38), (0, .19, .14), 'Cape', 0),
}
SIDES = (('Left', 1), ('Right', -1))
for side, x in SIDES:
    BONES.update({
        side + 'Shoulder': ((x * .07, .02, .56), (x * .165, .03, .545), 'Chest', .05),
        side + 'Arm': ((x * .165, .03, .545), (x * .207, .03, .475), side + 'Shoulder', .05),
        side + 'ForeArm': ((x * .207, .03, .475), (x * .25, -.105, .475), side + 'Arm', .05),
        side + 'Hand': ((x * .25, -.105, .475), (x * .30, -.20, .49), side + 'ForeArm', .05),
        side + 'UpLeg': ((x * .115, .02, .30), (x * .125, .005, .18), 'Hips', .05),
        side + 'Leg': ((x * .125, .005, .18), (x * .13, .03, .065), side + 'UpLeg', .05),
        side + 'Foot': ((x * .13, .03, .065), (x * .14, -.07, .02), side + 'Leg', .04),
        side + 'Skirt': ((x * .13, 0, .34), (x * .17, 0, .17), 'Hips', 0),
        side + 'Cape': ((x * .20, .09, .38), (x * .27, .12, .15), 'Cape', 0),
    })

# --- The staff --------------------------------------------------------------------------------

# How it stands in the fist: its head leans a little out to his right, the skull looks ahead.
STAFF_AXIS = Vector((-.105, 0, 1)).normalized()
STAFF_SCALE = 1.08
STAFF_GRIP = .446
FIST = (-.297, -.165, .487)
STAFF = {'id': 'orc_staff', 'bone': 'RightHand', 'source': 'assets/characters/tripo/enemy/orc_mage/staff_model.glb',
         'grip': STAFF_GRIP, 'scale': STAFF_SCALE, 'origin': FIST,
         'axes': ((STAFF_AXIS.z, 0, -STAFF_AXIS.x), tuple(STAFF_AXIS), (0, -1, 0))}


def lighten(mesh, faces):
    """Fewer faces; the vertices Tripo doubles along the seams of the texture are joined first, or the seams would open."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bm.to_mesh(mesh.data)
    bm.free()
    if mesh.data.has_custom_normals:
        bpy.context.view_layer.objects.active = mesh
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    before = len(mesh.data.polygons)
    modifier = mesh.modifiers.new('Lighten', 'DECIMATE')
    modifier.ratio = faces / before
    data = bpy.data.meshes.new_from_object(mesh.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    mesh.modifiers.clear()
    mesh.data = data
    data.name = mesh.name
    print('Lightened', before, '->', len(data.polygons), 'faces')


def clean(mesh):
    lighten(mesh, FACES)
    # The source looks along +X; its middle is that of its hands, not of its body.
    mesh.data.transform(Matrix.Translation((.027, 0, 0)) @ Matrix.Rotation(-math.pi / 2, 4, 'Z'))
    ink_off(mesh, _body_paint)
    eyelids(mesh)


# His eyes (x, z) and what is painted dark on the skulls: (x, z, radius, furthest y). All on the front.
EYES, EYE = ((.077, .778), (-.074, .777)), .0223
HOLLOWS = [(-.015, .528, .0125, -.07), (.017, .528, .0125, -.07), (.001, .515, .007, -.07),
           (-.019, .350, .0145, -.12), (.018, .350, .0145, -.12), (0, .332, .008, -.12),
           (-.121, .583, .011, -.06), (-.147, .580, .009, -.06), (-.135, .570, .006, -.06),
           (.126, .583, .011, -.06), (.147, .580, .009, -.06), (.138, .570, .006, -.06)]
STAFF_HOLLOWS = [(-.055, .838, .019, 0), (.0033, .838, .019, 0), (-.025, .818, .010, 0)]


# The lids: half the width of an eye as the shader has it (it paints 1.2 times as far), and where everything else lies.
LID, NO_LID = .0265, (0, 20)


def eyelids(mesh):
    """Records in a second UV set where a point lies on an eye, as enemy_chimera.py eyelids does; both eyes are one head's."""
    data = mesh.data
    layer = data.uv_layers.new(name='Eyelids', do_init=False)
    count = 0
    for loop in layer.data:
        loop.uv = NO_LID
    for face in data.polygons:
        at = [data.vertices[i].co for i in face.vertices]
        if face.center.y > -.05 or face.normal.y > .2:
            continue
        for x, z in EYES:
            if min(math.hypot(p.x - x, p.z - z) for p in at) < LID * 1.5:
                count += 1
                for loop, p in zip(face.loop_indices, at):
                    layer.data[loop].uv = (40 + (p.x - x) / LID, (p.z - z) / LID)
    print('Eyelids:', count, 'faces')


def _hollows(p, n, hollows):
    return np.any([(np.hypot(p[:, 0] - x, p[:, 2] - z) < radius) & (p[:, 1] < far) & (n[:, 1] < .2) for x, z, radius, far in hollows], axis=0)


def _body_paint(p, n):
    """Kept dark: the soles, the inside of the robe, the rims of the eyes and the skulls' hollows."""
    z = p[:, 2]
    from_eye = np.min([np.hypot(p[:, 0] - x, z - up) for x, up in EYES], axis=0)
    face = (p[:, 1] < -.05) & (n[:, 1] < .2)
    return {'keep': (z < .012) | ((n[:, 2] < -.6) & (z < .40)) | face & (from_eye < .030) | _hollows(p, n, HOLLOWS),
            'force': face & (from_eye >= .030) & (from_eye < .058),
            'bone': ball(p, (0, -.09, .53), .055) | ball(p, (0, -.15, .345), .058) | np.any([ball(p, (x * .135, -.08, .58), .042) | ball(p, (x * .062, -.14, .72), .022) for x in (-1, 1)], axis=0),
            'dark': np.where(z < .16, .24, .15)}


def _staff_paint(p, n):
    return {'keep': _hollows(p, n, STAFF_HOLLOWS), 'force': (p[:, 2] > .52) & (p[:, 2] < .545),
            'bone': (np.abs(p[:, 0] + .026) < .066) & (p[:, 2] > .76) & (p[:, 2] < .93)}


def prepare_staff(mesh):
    """Stands the staff upright on the origin, the skull looking along -Y; the source leans as the drawing does."""
    lighten(mesh, STAFF_FACES)
    mesh.data.transform(Matrix.Rotation(-math.pi / 2, 4, 'Z'))
    co = np.array([v.co[:] for v in mesh.data.vertices])
    rows = [co[(co[:, 2] > z) & (co[:, 2] < z + .04)] for z in (.10, .14, .18, .22, .26, .30, .34)]
    middle = np.array([(r.min(0) + r.max(0)) / 2 for r in rows])
    centre = middle.mean(0)
    axis = np.linalg.svd(middle - centre)[2][0]
    axis = Vector(axis if axis[2] > 0 else -axis)
    mesh.data.transform(axis.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4() @ Matrix.Translation(-Vector(centre)))
    low = min(v.co.z for v in mesh.data.vertices)
    mesh.data.transform(Matrix.Translation((0, 0, -low)))
    _patch_shaft(mesh)
    ink_off(mesh, _staff_paint, side=.70)
    print('Staff: leaned', round(math.degrees(axis.angle(Vector((0, 0, 1)))), 1), 'degrees, height', round(max(v.co.z for v in mesh.data.vertices), 3))


def _patch_shaft(mesh):
    """What the drawing's fist and cloak left on the shaft: bumps are pressed back into it, red spots take the brown of the
    wood beside them."""
    pressed = 0
    for v in mesh.data.vertices:
        far = math.hypot(v.co.x, v.co.y)
        if .10 < v.co.z < .50 and far > .024:
            v.co.x, v.co.y = v.co.x * .022 / far, v.co.y * .022 / far
            pressed += 1
        elif .50 <= v.co.z < .57 and abs(v.co.x) < .03 and abs(v.co.y) > .024:
            v.co.y = math.copysign(.022, v.co.y)
            pressed += 1
    image = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE').image
    w, h = image.size
    px = np.array(image.pixels[:]).reshape(h, w, -1)[..., :3]
    uv = mesh.data.uv_layers.active.data
    brown, spots = None, []
    for face in mesh.data.polygons:
        if not .08 < face.center.z < .36:
            continue
        at = np.mean([uv[i].uv[:] for i in face.loop_indices], axis=0)
        r, g, b = px[min(int(at[1] * h), h - 1), min(int(at[0] * w), w - 1)]
        if r - g > .13 and b >= g or r > .25 and r - g < .03:
            spots.append(face)
        elif brown is None and .3 < r < .45 and g > b and r - g < .1:
            brown = at
    for face in spots:
        for i in face.loop_indices:
            uv[i].uv = brown
    print('Staff: pressed', pressed, 'vertices, patched', len(spots), 'faces')


# --- Skin -------------------------------------------------------------------------------------

def step(a, b, value):
    t = np.clip((value - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def weights(mesh, co, names, _):
    """By place: nearness to the bones would hang the chin on the chest and the flasks on the arms."""
    index = {name: k for k, name in enumerate(names)}
    x, y, z = co.T
    out_x = np.abs(x)
    w = np.zeros((len(co), len(names)))

    def put(name, share):
        w[:, index[name]] += share

    def over(rows, shares):
        """rows take these shares instead of what they have."""
        w[rows] = 0
        for name, share in shares.items():
            w[rows, index[name]] = (share if np.ndim(share) else np.full(len(co), share))[rows]

    spine, chest = step(.35, .41, z), step(.43, .49, z)
    put('Hips', 1 - spine)
    put('Spine', spine * (1 - chest))
    put('Chest', chest)
    # The robe below the belt, by quarters.
    hang = 1 - step(.19, .33, z)
    middle = 1 - step(.05, .11, out_x)
    left = step(-.03, .03, x)
    low = z < .33
    over(low, {'Hips': 1 - hang, 'FrontCloth': hang * middle * (y < 0), 'BackCloth': hang * middle * (y >= 0),
               'LeftSkirt': hang * (1 - middle) * left, 'RightSkirt': hang * (1 - middle) * (1 - left)})
    # The cloak: behind him, and beside the robe below the arms.
    cloak = (z < .575) & (y > np.interp(z, (.15, .40, .575), (.095, .085, .105))) | (z < .415) & ((out_x > .20) & (y > .01) | (out_x > .25))
    top, hem = step(.47, .575, z), 1 - step(.27, .42, z)
    aside = step(.07, .19, out_x)
    over(cloak, {'Chest': top, 'Cape': (1 - top) * (1 - hem), 'CapeHem': hem * (1 - aside), 'LeftCape': hem * aside * left, 'RightCape': hem * aside * (1 - left)})
    fixed = np.zeros(len(co), bool)
    leg = ((np.hypot((out_x - .13) / .075, (y - .025) / .072) < 1) & (z < .20)) | ((np.hypot((out_x - .135) / .095, y / .125) < 1) & (z < .10))
    for side, sign in SIDES:
        own = sign * x > 0
        foot = 1 - step(.055, .095, z)
        knee = step(.15, .20, z)
        over(own & leg, {side + 'Foot': foot, side + 'Leg': (1 - foot) * (1 - knee), side + 'UpLeg': (1 - foot) * knee})
        # The plates on the shoulders and the sleeves.
        pad = own & (out_x > .11) & (z > .535) & (z < .73)
        share = step(.10, .15, out_x)
        over(pad, {'Chest': 1 - share, side + 'Shoulder': share})
        # Along the arm: past the elbow, past the wrist.
        elbow, wrist = (np.array(BONES[side + b][0]) for b in ('ForeArm', 'Hand'))
        tip = np.array(BONES[side + 'Hand'][1])
        across = (wrist - elbow) / np.linalg.norm(wrist - elbow) + np.array((sign * .5, 0, -.5))
        across /= np.linalg.norm(across)
        bent = step(-.02, .025, (co - elbow) @ across)
        on_hand = step(-.006, .018, (co - wrist) @ ((tip - elbow) / np.linalg.norm(tip - elbow)))
        arm = own & (z > .405) & (z < .60) & ((out_x > .178) & (y < .078) & (z < .545) | (out_x > .20) & (y < -.10))
        root = step(.168, .20, out_x)
        over(arm, {side + 'Shoulder': (1 - root), side + 'Arm': root * (1 - bent), side + 'ForeArm': root * bent * (1 - on_hand), side + 'Hand': root * bent * on_hand})
        fixed |= arm & (on_hand > .99)
    # The head with its hood, down to the chin and to the hood's lower edge; the spikes of the plates stand beside it.
    head = step(.605, .655, np.where(y < -.09, z + .025, z))
    inside = (out_x < .197) | (z > .725)
    share = np.where(inside, head, 0)
    w *= (1 - share)[:, None]
    put('Head', share)
    fixed |= share > .999
    # Evened out, so that nothing tears; hard things keep theirs.
    kd = KDTree(len(co))
    for i, p in enumerate(co):
        kd.insert(p, i)
    kd.balance()
    near = [[j for _, j, _ in kd.find_range(p, .015)] for p in co]
    hard = w.copy()
    for _ in range(3):
        w = np.array([w[n].mean(0) for n in near])
        w[fixed] = hard[fixed]
    print('Skin: head', int((share > .99).sum()), 'legs', int(leg.sum()), 'fixed', int(fixed.sum()))
    return w


# --- Poses ------------------------------------------------------------------------------------

UPRIGHT = (-.105, 0, 1)
STILL = ((0, 0, 0, 0), (0, 0, 0, 0))


def aim(direction, roll=0.):
    """The turn of the fist that points the staff that way; roll: degrees about its own length."""
    d = Vector(direction).normalized()
    return Quaternion(d, math.radians(roll)) @ STAFF_AXIS.rotation_difference(d)


def pose(right=(0, 0, 0), staff=UPRIGHT, roll=0., left=(0, 0, 0), palm=(0, 0, 0), feet=STILL, lean=0., twist=0., tilt=0., gaze=0., look=0., side=0.,
         back=0., up=0., shrug=(0., 0.), flare=0.):
    """right, left: how far the wrists are from where they rest beside the chest (x, y, z). staff: which way its head points.
    palm: turn of the left hand (x, y, z). feet: left and right (x, y, z, pitch) from where they stand. lean, twist, tilt:
    degrees the trunk bends forward, its shoulders turn to his left, it leans to his left; the head keeps looking ahead
    but for gaze degrees up and look degrees to his left. side, back, up: how far the hips move. shrug: how far the left and
    right shoulder lift. flare: how far the robe flies out."""
    bend, turn, roll_ = math.radians(lean), math.radians(twist), math.radians(tilt)
    nod, away = math.radians(lean * .8 + gaze), math.radians(twist * .85 - look)
    return {'loc': (side, back, up), 'Hips': (.25 * bend, .35 * roll_, .2 * turn), 'Spine': (.4 * bend, .35 * roll_, .4 * turn),
            'Chest': (.35 * bend, .3 * roll_, .4 * turn), 'Neck': (-.4 * nod, -.35 * roll_, -.4 * away), 'Head': (-.6 * nod, -.45 * roll_, -.6 * away),
            'at.Right': tuple(right), 'at.Left': tuple(left), 'grip.RightHand': aim(staff, roll), 'palm': tuple(palm),
            'foot.LeftFoot': feet[0], 'foot.RightFoot': feet[1], 'shrug': tuple(shrug), 'flare': (flare,)}


def resolve(p):
    out = {k: v for k, v in p.items() if k not in ('at.Right', 'at.Left', 'palm', 'shrug', 'flare')}
    lift = dict(zip(('Left', 'Right'), p['shrug']))
    for side, x in SIDES:
        own = Vector(p['at.' + side])
        # The plate goes some of the way with the arm.
        out[side + 'Shoulder'] = (0, -x * (lift[side] + max(own.z, 0) * 1.6), -x * own.y * 1.2)
        out['hand.' + side + 'Hand'] = tuple(Vector(BONES[side + 'Hand'][0]) + own)
    trunk = euler(p['Hips']) @ euler(p['Spine']) @ euler(p['Chest'])
    out['grip.LeftHand'] = trunk @ euler(p['palm'])
    out = solve(BONES, out)
    out = {k: v for k, v in out.items() if '.' not in k}
    # The robe: back to hanging as the hips lean, pushed by the legs, flying out.
    hips, flare = p['Hips'], p['flare'][0]
    hx = p['loc'][1]
    ahead = {side: -(p[f'foot.{side}Foot'][1] - hx) for side, _ in SIDES}
    out['FrontCloth'] = (-hips[0] - max(ahead['Left'], ahead['Right'], 0) * 2.2 - .5 * flare, 0, 0)
    out['BackCloth'] = (-hips[0] - min(ahead['Left'], ahead['Right'], 0) * 2.2 + .6 * flare, 0, 0)
    # The cloak hangs straight when he bends, but not into his back.
    bent = sum(p[b][0] for b in ('Hips', 'Spine', 'Chest'))
    out['Cape'] = (max(-.55 * bent, -.05) + .25 * flare, 0, -.3 * p['Chest'][2])
    out['CapeHem'] = (max(-.35 * bent, -.03) + .5 * flare, 0, 0)
    for side, x in SIDES:
        out[side + 'Skirt'] = (-.6 * hips[0] - ahead[side] * 1.8, -x * .4 * flare, 0)
        out[side + 'Cape'] = (.5 * flare, -x * .35 * flare, 0)
    return out


def mixed(a, b, t):
    return track([(0, a), (1, b, 'line')], t)


# How he holds the staff between blows, by the ending of the clips made for it: upright; carried on the right shoulder; its
# head leaning ahead. Each is what pose() is given besides what the clip itself does.
STANCES = {
    '': {},
    '_shoulder': {'right': (-.01, .045, .075), 'staff': (-.02, .86, .50), 'lean': -2, 'twist': -8, 'look': 2, 'shrug': (0, .12)},
    '_tilt': {'right': (-.005, -.03, .02), 'staff': (-.20, -.36, 1), 'lean': 5, 'twist': 5, 'gaze': -2, 'left': (0, .015, .01)},
}


def held(stance, **own):
    """pose() in the stance, with what the clip adds to it."""
    made = dict(stance)
    for key, value in own.items():
        have = made.get(key)
        made[key] = value if have is None or key == 'staff' else tuple(a + b for a, b in zip(have, value)) if isinstance(value, tuple) else have + value
    return pose(**made)


def idle(stance, frame, frames):
    """He breathes heavily; the palm under the fire rises and sinks."""
    p = 2 * math.pi * frame / frames
    w, late = math.sin(p), math.sin(p - .9)
    return held(stance, lean=1.2 * w, up=-.004 * (1 - math.cos(p)), gaze=-1.2 * w, look=3 * math.sin(p + .5), tilt=.8 * late, left=(0, 0, .014 * late),
                palm=(.05 * late, 0, 0), right=(0, 0, .004 * w), shrug=(.03 * w, .03 * w), flare=.05 * late + .05)


def walk(stance, frame, frames):
    """A waddle, the staff set down with the left foot."""
    phase = frame / frames
    p = 2 * math.pi * phase
    steps = gait(phase, {'LeftFoot': 0, 'RightFoot': .5}, .17, .045, .60)
    sway, ahead = math.sin(p), math.cos(p)
    feet = tuple((x, y, z, pitch * .5) for x, y, z, pitch in (steps['foot.LeftFoot'], steps['foot.RightFoot']))
    carried = 'staff' in stance and stance['staff'][1] > 0
    lean = Vector(stance.get('staff', UPRIGHT))
    # Carried, the staff only nods on the shoulder.
    arm = {'right': (0, 0, .006 * math.cos(2 * p)), 'staff': tuple(lean + Vector((0, 0, .03 * math.cos(2 * p))))} if carried else \
        {'right': (0, -.012 * ahead, .030 + .022 * ahead), 'staff': tuple(lean + Vector((0, -.08 - .08 * ahead, 0)))}
    return held(stance, feet=feet, lean=5, side=.022 * sway, tilt=5 * sway, twist=6 * ahead * (.5 if carried else 1), up=-.010 + .007 * math.cos(2 * p + math.pi), **arm,
                left=(0, .010 * ahead, .010 * math.sin(2 * p)), flare=.10 + .05 * math.sin(2 * p))


# attack: the staff swung back over the right shoulder, then brought down ahead, skull first.
SWING_BACK = pose(right=(.03, .05, .10), staff=(-.35, .55, .85), lean=-9, twist=-26, back=.03, left=(-.02, -.05, .02), shrug=(0, .1), feet=((0, -.03, .02, .1), (0, 0, 0, 0)))
SWING_HANG = pose(right=(.03, .07, .12), staff=(-.35, .80, .65), lean=-13, twist=-34, back=.04, left=(-.02, -.07, .03), shrug=(0, .15),
                  feet=((0, -.06, .035, .1), (0, 0, 0, 0)), flare=.1)
SWING_OVER = pose(right=(.07, -.05, .08), staff=(-.10, -.75, .70), lean=8, twist=8, back=-.03, left=(.02, .02, 0), feet=((0, -.10, .01, 0), (0, 0, 0, 0)), flare=.2)
SWING_DOWN = pose(right=(.10, -.07, -.03), staff=(.14, -.92, -.26), lean=22, twist=30, back=-.065, up=-.03, gaze=-4, left=(.03, .06, .01),
                  feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.35)
SWING_HELD = pose(right=(.10, -.07, -.025), staff=(.14, -.92, -.22), lean=20, twist=28, back=-.06, up=-.03, gaze=-4, left=(.03, .05, .01),
                  feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.05)

# attack_fire: the fire swells in the palm drawn back beside him, then is pushed out ahead.
FIRE_GATHER = pose(left=(.01, .06, .03), palm=(0, 0, .3), right=(0, -.02, .02), staff=(-.22, -.10, 1), lean=4, twist=20, back=.025, up=-.015, feet=((0, .0, 0, 0), (0, 0, 0, 0)))
FIRE_FULL = pose(left=(.01, .085, .06), palm=(-.1, 0, .35), right=(0, -.03, .03), staff=(-.22, -.14, 1), lean=-6, twist=30, back=.04, up=-.005, gaze=3, feet=((0, -.03, .02, .1), (0, 0, 0, 0)))
FIRE_THROW = pose(left=(-.07, -.09, .05), palm=(1.05, 0, -.3), right=(-.01, .04, .03), staff=(-.35, .15, 1), lean=16, twist=-32, back=-.055, up=-.02, feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.3)
FIRE_HELD = pose(left=(-.07, -.08, .05), palm=(1.0, 0, -.3), right=(-.01, .035, .03), staff=(-.33, .13, 1), lean=14, twist=-29, back=-.05, up=-.02, feet=((0, -.11, 0, 0), (0, .01, 0, 0)), flare=.05)

# attack_curse: the staff heaved up and its foot rammed into the ground; the dead answer all round.
CURSE_UP = pose(right=(.02, -.02, .12), staff=(-.14, -.05, 1), left=(.0, .02, .12), palm=(-.2, 0, 0), lean=-10, gaze=6, up=.004, back=.015, shrug=(.25, .3), flare=.1)
CURSE_HANG = pose(right=(.02, -.02, .13), staff=(-.14, .0, 1), left=(.0, .02, .135), palm=(-.25, 0, 0), lean=-13, gaze=9, up=.005, back=.02, shrug=(.3, .35), flare=.15)
CURSE_DOWN = pose(right=(.02, -.02, .035), staff=(-.13, -.06, 1), left=(.01, .03, -.03), palm=(.2, 0, 0), lean=14, gaze=-6, up=-.04, feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.55)
CURSE_HELD = pose(right=(.02, -.02, .032), staff=(-.13, -.06, 1), left=(.01, .02, .05), palm=(-.1, 0, 0), lean=11, gaze=-2, up=-.035, feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.3)

# attack_skill: folds up over the fire, then throws the staff and the palm up.
GATHER = pose(right=(.06, -.04, .055), staff=(.10, -.18, 1), left=(-.06, -.03, .01), palm=(.1, 0, .3), lean=20, gaze=-12, up=-.045, back=.015)
BURST = pose(right=(.01, -.02, .135), staff=(-.20, .04, 1), left=(.02, .0, .125), palm=(-.3, 0, -.2), lean=-15, gaze=14, up=.004, back=.01, shrug=(.35, .4), feet=((.015, 0, 0, 0), (-.015, 0, 0, 0)), flare=.5)
SKILL_BURST = 24


def shaken(p, frame, power):
    shake = math.sin(frame * 2.2) * power
    p = dict(p)
    p['Head'] = tuple(a + b for a, b in zip(p['Head'], (.03 * shake, 0, .012 * shake)))
    p['Chest'] = tuple(a + b for a, b in zip(p['Chest'], (.012 * shake, 0, .01 * shake)))
    return p


def attack_skill(stance, frame, frames):
    p = track([(0, held(stance)), (12, GATHER, 'out'), (20, GATHER), (SKILL_BURST + 1, BURST, 'out'), (48, BURST), (frames, held(stance))], frame)
    return shaken(p, frame, max(min((frame - 10) / 5, (21 - frame) / 2, 1) * .5, min((frame - 23) / 3, (50 - frame) / 8, 1), 0))


def attack_curse(stance, frame, frames):
    p = track([(0, held(stance)), (13, CURSE_UP, 'out'), (20, CURSE_HANG), (23, CURSE_DOWN, 'in'), (29, CURSE_HELD, 'out'), (54, CURSE_HELD), (frames, held(stance))], frame)
    return shaken(p, frame, max(min((frame - 24) / 3, (56 - frame) / 8, 1), 0) * .7)


# Behind the staff held across him.
GUARD = pose(right=(.12, -.085, .02), staff=(.50, -.55, .80), left=(-.07, -.03, .04), palm=(.5, 0, .3), lean=10, gaze=-4, up=-.035, back=.03,
             feet=((0, -.03, 0, 0), (0, .03, 0, 0)))


def guard(stance, frame, frames):
    p = dict(track([(0, held(stance)), (8, GUARD, 'out'), (frames, GUARD)], frame))
    p['Spine'] = (p['Spine'][0] + .010 * math.sin(frame * .4) * min(frame / 8, 1), *p['Spine'][1:])
    return p


HIT = pose(right=(-.01, .02, .05), staff=(-.35, .22, 1), left=(.02, .03, .07), lean=-14, twist=14, back=.045, up=-.01, gaze=10, feet=((0, 0, 0, 0), (0, .03, 0, 0)), flare=.3)

# death: reels, the legs give, he sits down hard and topples onto his back.
REEL = pose(right=(0, .0, .06), staff=(-.30, .15, 1), left=(.02, .02, .09), lean=-12, twist=6, back=.03, gaze=14, flare=.15)
SAG = pose(right=(0, -.01, .07), staff=(-.25, -.12, 1), left=(.0, .0, -.04), palm=(.3, 0, 0), lean=14, twist=-4, back=.03, up=-.05, gaze=-14)
DROP = pose(right=(0, -.02, .05), staff=(-.35, -.20, 1), left=(.02, .0, -.06), palm=(.4, 0, 0), lean=4, back=.06, up=-.10, gaze=-16, feet=((.02, -.05, 0, 0), (-.02, -.05, 0, 0)), flare=.4)
LAID = pose(right=(-.02, .03, .05), staff=(-.95, .02, .22), left=(.03, .05, .03), palm=(-.3, 0, -.3), lean=-4, twist=4, back=.0, up=0, gaze=4,
            feet=((.03, 0, .03, -.25), (-.03, 0, .02, -.15)), flare=-.3)
FALL_FROM, FALL_TO = 34, 50


def death(stance, frame, frames):
    """The last part turns the whole body about its heels; build_enemy keeps it on the ground."""
    p = track([(0, held(stance)), (9, REEL, 'out'), (17, REEL), (29, SAG), (FALL_FROM, DROP, 'in'), (FALL_TO, LAID, 'in'), (frames, LAID)], frame)
    out = resolve(p)
    t = min(max((frame - FALL_FROM) / (FALL_TO - FALL_FROM), 0), 1)
    bounce = .07 * math.sin(math.pi * min(max((frame - FALL_TO) / 8, 0), 1))
    # Root: a pivot on the ground. What the hips have moved goes with them (build_enemy apply_pose 'hips').
    out['hips'], out['loc'] = out['loc'], (0, -.12 * t, 0)
    out['Root'] = (-(1.50 * t * t - bounce), 0, 0)
    return out


def keys(*entries):
    """Poses at frames; None is the stance."""
    return lambda stance, frame, frames: track([(f, held(stance) if at is None else at, *ease) for f, at, *ease in entries], frame)


# (name, frames at 30 a second, loops, pose), each for every stance as <name><its ending>. The blows' frames are what
# monster_edit/orc_mage_fx.gd goes by.
CLIPS = [(name + ending, frames, loops, lambda f, n, at=pose_at, stance=stance: resolve(at(stance, f, n))) for ending, stance in STANCES.items() for name, frames, loops, pose_at in [
    ('idle', 78, True, idle),
    ('walk', 32, True, walk),
    ('attack', 42, False, keys((0, None), (9, SWING_BACK, 'out'), (14, SWING_HANG), (17, SWING_OVER, 'in'), (20, SWING_DOWN, 'line'), (23, SWING_HELD, 'out'),
                               (28, SWING_HELD), (42, None))),
    ('attack_fire', 54, False, keys((0, None), (10, FIRE_GATHER, 'out'), (22, FIRE_FULL), (27, FIRE_THROW, 'in'), (31, FIRE_HELD, 'out'), (38, FIRE_HELD), (54, None))),
    ('attack_curse', 76, False, attack_curse),
    ('attack_skill', 68, False, attack_skill),
    ('guard', 30, False, guard),
    ('hit', 18, False, keys((0, None), (4, HIT, 'out'), (18, None))),
]] + [('death' + ending, 76, False, lambda f, n, stance=stance: death(stance, f, n)) for ending, stance in STANCES.items()]
