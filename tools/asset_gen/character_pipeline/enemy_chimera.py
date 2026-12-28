"""The chimera: the skeleton, the mesh clean-up and the clips of --id chimera for build_enemy.py.

Made from assets/characters/tripo/enemy/chimera.

A lion on four paws with a goat's neck and head growing out of its shoulders, two bat wings and a snake for a tail. The
source stands a little askew: its middle runs along x = MID and the lion and the goat look to their left; every pose
turns them to the front (AHEAD). The fore paws are planted or swung as the bear's are ('arm.<Side>', enemy_bear_claude.py).
    'wing.<Side>': (raise, sweep, fold)   radians: the whole wing up, back, and its fan drawn in behind it
    'snake': (azimuth, elevation) in degrees of each of the snake's bones from the rump on, then the head's pitch and
             yaw in radians. Azimuth 0 points behind the lion, 90 to its left, 180 ahead. Not carried along by the body.
"""
import math

import bmesh
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

from enemy_bear_claude import cut, grow
from enemy_boar import gait
from enemy_ik import euler, solve, track

MID = .045
BONES = {
    'Root': ((MID, 0, 0), (MID, 0, .15), None, None),
    'Hips': ((MID, .19, .25), (MID, .05, .245), 'Root', .075),
    'Spine': ((MID, .05, .245), (.04, -.06, .245), 'Hips', .075),
    'Chest': ((.04, -.06, .245), (.05, -.19, .26), 'Spine', .085),
    'Neck': ((.05, -.19, .26), (.13, -.29, .28), 'Chest', .08),
    'Head': ((.13, -.29, .28), (.225, -.41, .265), 'Neck', .06),
    'Jaw': ((.17, -.33, .225), (.21, -.385, .195), 'Head', .008),
    'GoatNeck': ((.03, -.07, .33), (.02, -.13, .43), 'Chest', .045),
    'GoatHead': ((.02, -.13, .43), (.06, -.235, .425), 'GoatNeck', .04),
    'GoatJaw': ((.045, -.19, .415), (.065, -.24, .40), 'GoatHead', .0),
    'LeftShoulder': ((.09, -.12, .31), (.125, -.165, .245), 'Chest', .035),
    'LeftArm': ((.125, -.165, .245), (.125, -.115, .165), 'LeftShoulder', .04),
    'LeftForeArm': ((.125, -.115, .165), (.135, -.15, .055), 'LeftArm', .028),
    'LeftHand': ((.135, -.15, .055), (.15, -.205, .012), 'LeftForeArm', .022),
    'RightShoulder': ((.0, -.11, .31), (-.03, -.15, .245), 'Chest', .035),
    'RightArm': ((-.03, -.15, .245), (-.045, -.10, .165), 'RightShoulder', .04),
    'RightForeArm': ((-.045, -.10, .165), (-.045, -.165, .055), 'RightArm', .028),
    'RightHand': ((-.045, -.165, .055), (-.055, -.23, .012), 'RightForeArm', .022),
    'LeftUpLeg': ((.10, .18, .24), (.125, .14, .155), 'Hips', .05),
    'LeftLeg': ((.125, .14, .155), (.128, .25, .095), 'LeftUpLeg', .025),
    'LeftFoot': ((.128, .25, .095), (.15, .205, .015), 'LeftLeg', .02),
    'RightUpLeg': ((-.01, .15, .24), (-.035, .10, .15), 'Hips', .05),
    'RightLeg': ((-.035, .10, .15), (-.043, .19, .09), 'RightUpLeg', .025),
    'RightFoot': ((-.043, .19, .09), (-.065, .115, .015), 'RightLeg', .02),
    'LeftWing': ((.085, -.05, .355), (.145, .045, .42), 'Chest', .025),
    'LeftWingArm': ((.145, .045, .42), (.185, 0, .585), 'LeftWing', .025),
    'LeftWingFan': ((.185, 0, .585), (.32, .13, .50), 'LeftWingArm', .05),
    'LeftWingTip': ((.32, .13, .50), (.46, .25, .38), 'LeftWingFan', .06),
    'RightWing': ((-.015, -.07, .345), (-.19, -.06, .41), 'Chest', .025),
    'RightWingArm': ((-.19, -.06, .41), (-.13, -.11, .585), 'RightWing', .025),
    'RightWingFan': ((-.13, -.11, .585), (-.28, -.19, .50), 'RightWingArm', .05),
    'RightWingTip': ((-.28, -.19, .50), (-.46, -.29, .38), 'RightWingFan', .06),
    'Snake': ((.042, .20, .275), (.055, .275, .23), 'Hips', .03),
    'Snake1': ((.055, .275, .23), (.105, .345, .168), 'Snake', .03),
    'Snake2': ((.105, .345, .168), (.19, .395, .158), 'Snake1', .03),
    'Snake3': ((.19, .395, .158), (.265, .41, .205), 'Snake2', .03),
    'Snake4': ((.265, .41, .205), (.285, .388, .265), 'Snake3', .03),
    'Snake5': ((.285, .388, .265), (.272, .335, .298), 'Snake4', .03),
    'SnakeHead': ((.272, .335, .298), (.245, .21, .292), 'Snake5', .028),
    'SnakeJaw': ((.262, .275, .27), (.248, .222, .232), 'SnakeHead', .006),
}
SIDES = (('Left', 1), ('Right', -1))
SNAKE = ['Snake'] + [f'Snake{i}' for i in range(1, 6)] + ['SnakeHead']

# Which way each head looks in the source: radians to its left. Its nods and its jaw turn about its own cross axis.
LOOKS = {'Neck': .62, 'Head': .62, 'Jaw': .62, 'GoatNeck': .45, 'GoatHead': .45, 'GoatJaw': .45, 'SnakeJaw': -.2}
AHEAD = {'Neck': -.27, 'Head': -.30, 'GoatNeck': -.15, 'GoatHead': -.25}

# --- Mesh -------------------------------------------------------------------------------------

# The goat's muzzle in its own frame: x to its left, y ahead, z up. Its mouth runs from HINGE to LIPS (y, z).
MUZZLE = Vector((.02, -.13, .43))
MUZZLE_TURN = Matrix.Rotation(.38, 3, 'Z')
HINGE, LIPS = (.064, -.012), (.126, -.0255)


def muzzle(co):
    p = MUZZLE_TURN.transposed() @ (Vector(co) - MUZZLE)
    return Vector((p.x, -p.y, p.z))


def under_lip(p):
    """How far a point of the muzzle lies below the line of the mouth."""
    return HINGE[1] + (p.y - HINGE[0]) * (LIPS[1] - HINGE[1]) / (LIPS[0] - HINGE[0]) - p.z


def clean(mesh):
    """Takes off what Tripo left behind the goat: two loose bars in the air and the hand on a wire growing out of the
    back of its neck, closed again where it grew. Then opens the goat's mouth, which the source has only painted on."""
    bm = bmesh.new()
    bm.from_mesh(mesh.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    assert all(e.is_manifold for e in bm.edges), 'expected a closed mesh'
    main = grow(bm, (MID, .1, .32), lambda co: True)
    bars = [v for v in bm.verts if v not in main]
    assert 80 < len(bars) < 140 and all(.05 < v.co.y < .15 and v.co.z > .35 for v in bars), f'loose bars: {len(bars)} vertices'
    bmesh.ops.delete(bm, geom=bars, context='VERTS')
    hand = grow(bm, (.055, .11, .39), lambda co: co.y > -.004 and co.z > .345 and co.x < .085)
    assert 60 < len(hand) < 600, f'hand behind the goat: {len(hand)} vertices'
    cut(bm, hand)
    main = grow(bm, (MID, .1, .32), lambda co: True)
    crumbs = [v for v in bm.verts if v not in main]
    bmesh.ops.delete(bm, geom=crumbs, context='VERTS')
    assert not any(e.is_boundary for e in bm.edges), 'left a hole'
    print('Took off the bars', len(bars), 'and the hand', len(hand), '+', len(crumbs), 'vertices')
    open_mouth(bm, next(n.image for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE'))
    bm.to_mesh(mesh.data)
    bm.free()


def dark_red(image, spots):
    """Of these places in the texture the one nearest to the colour of a throat."""
    w, h = image.size
    pixels = np.array(image.pixels[:]).reshape(h, w, 4)
    return min(spots, key=lambda uv: np.linalg.norm(pixels[min(int(uv.y * h), h - 1), min(int(uv.x * w), w - 1), :3] - (.30, .08, .08)))


def open_mouth(bm, paint):
    """Slits the muzzle along the mouth and lines both sides with the dark red of the lion's throat. Marks the lower jaw."""
    lower = bm.verts.layers.int.new('goat_jaw')
    uv = bm.loops.layers.uv.active
    red = dark_red(paint, [loop[uv].uv.copy() for v in bm.verts if (v.co - Vector((.205, -.365, .225))).length < .045 for loop in v.link_loops])
    near = [f for f in bm.faces if (p := muzzle(f.calc_center_median())).y > HINGE[0] and p.y < .14 and -.075 < p.x < .04 and abs(under_lip(p)) < .02]
    geom = set(near) | {e for f in near for e in f.edges} | {v for f in near for v in f.verts}
    at = MUZZLE + MUZZLE_TURN @ Vector((0, -HINGE[0], HINGE[1]))
    normal = MUZZLE_TURN @ Vector((0, (LIPS[1] - HINGE[1]), LIPS[0] - HINGE[0])).normalized()
    crossed = [g for g in bmesh.ops.bisect_plane(bm, geom=list(geom), dist=1e-6, plane_co=at, plane_no=normal)['geom_cut'] if isinstance(g, bmesh.types.BMEdge)]
    # The plane also nicks tufts of hair: the mouth is the longest line of it.
    slit = max(lines(crossed), key=len)
    bmesh.ops.split_edges(bm, edges=slit)
    sides = {True: [], False: []}
    for edge in bm.edges:
        if edge.is_boundary:
            sides[under_lip(muzzle(edge.link_faces[0].calc_center_median())) > 0].append(edge)
    print('Mouth:', len(slit), 'edges slit,', {k: len(v) for k, v in sides.items()})
    for below, edges in sides.items():
        links = {}
        for edge in edges:
            for vert in edge.verts:
                links.setdefault(vert, []).append(edge)
        ends = [v for v, e in links.items() if len(e) == 1]
        assert len(ends) == 2 and all(len(e) <= 2 for e in links.values()), f'the mouth is not one line: {len(ends)} ends'
        chain, used = [ends[0]], set()
        while (step := next((e for e in links[chain[-1]] if e not in used), None)) is not None:
            used.add(step)
            chain.append(step.other_vert(chain[-1]))
        roof = bm.faces.new(chain)
        roof.normal_update()
        # Seen from inside the mouth.
        if (roof.normal.z > 0) != below:
            roof.normal_flip()
        for face in bmesh.ops.triangulate(bm, faces=[roof])['faces']:
            for loop in face.loops:
                loop[uv].uv = red
    chin = min((v for v in bm.verts if under_lip(muzzle(v.co)) > .003), key=lambda v: (muzzle(v.co) - Vector((-.005, .115, -.03))).length_squared)
    jaw = grow(bm, chin.co, lambda co: under_lip(p := muzzle(co)) > -1e-5 and p.y > HINGE[0] - .002 and p.y < .14 and (
        p.z > -.034 or p.z > -.08 and -.045 < p.x < .015 and p.y > .072))  # the chin, and the beard down to the lion's mane
    # The lips lie on each other: the upper one is what has no neighbour below the line.
    jaw = [v for v in jaw if any(under_lip(muzzle(e.other_vert(v).co)) > 1e-4 for e in v.link_edges)]
    for vert in jaw:
        vert[lower] = 1
    assert 60 < len(jaw) < 400, f'lower jaw: {len(jaw)} vertices'
    print('Lower jaw:', len(jaw), 'vertices')


def lines(edges):
    """The edges sorted into the lines they form."""
    left, found = set(edges), []
    while left:
        line, stack = [], [left.pop()]
        while stack:
            line.append(edge := stack.pop())
            joined = {e for v in edge.verts for e in v.link_edges} & left
            left -= joined
            stack += joined
        found.append(line)
    return found


def segment_distance(p, a, b):
    a, b = np.array(a), np.array(b)
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - (a + t[:, None] * (b - a)), axis=1)


def ramp(value, low, high):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def weights(mesh, co, names, w):
    """After the weights by distance: the goat's jaw is exactly what lies under the slit, and the snake
    leaves the wing that hangs beside it alone."""
    coils = [names.index(b) for b in SNAKE + ['SnakeJaw']]
    away = np.min([segment_distance(co, *BONES[b][:2]) for b in SNAKE + ['SnakeJaw']], axis=0)
    w[:, coils] *= 1 - ramp(away, .05, .062)[:, None]
    # That wing's inner claw hangs between the snake and the thigh.
    claw = (co[:, 0] > .14) & (co[:, 1] > 0) & (co[:, 1] < .205) & (co[:, 2] > .31)
    w[np.ix_(claw, [not n.startswith('LeftWing') for n in names])] = 0
    w[claw, names.index('LeftWingFan')] += 1e-3
    w /= w.sum(1, keepdims=True)
    jaw, head = names.index('GoatJaw'), names.index('GoatHead')
    marks = np.zeros(len(co), dtype=np.int32)
    mesh.data.attributes['goat_jaw'].data.foreach_get('value', marks)
    w[:, head] += w[:, jaw]
    w[:, jaw] = 0
    snout = np.array([muzzle(p) for p in co])
    # The tips of the beard lie in the lion's mane and stay there.
    share = np.where(marks == 1, ramp(snout[:, 1], HINGE[0], HINGE[0] + .022) * ramp(snout[:, 2], -.066, -.042), 0)[:, None]
    row = np.zeros(len(names))
    row[jaw] = 1
    return w * (1 - share) + row * share


def smoothing(p):
    """Over which distance the weights are evened out: wide in the mane, or it is torn into planks between the shoulders and
    the head; narrow in the goat above it."""
    near = 1 - min(max((math.dist(p, (.07, -.23, .25)) - .10) / .08, 0), 1)
    return .02 + .04 * near * (1 - min(max((p[2] - .34) / .04, 0), 1))


# The horns, close to the wings' claws, stay with the skull.
RIGID = [('GoatHead', {'path': [(0, -.19, .50), (-.05, -.19, .545), (-.112, -.165, .575)], 'radius': .026}),
         ('GoatHead', {'path': [(.04, -.185, .50), (.035, -.13, .545), (.03, -.065, .58)], 'radius': .026})]

# --- Eyelids ----------------------------------------------------------------------------------

# The eyes are only painted on. (head: 1 lion, 2 goat, 3 snake; middle; direction (x, y) it looks in; half width, half height, tilt
# (degrees, up toward the right as seen from in front)) of each, measured on the built model.
EYES = [(1, (.1949, -.3761, .2915), (.92, -.35), .0084, .0047, 25),
        (1, (.1603, -.4057, .2903), (.14, -.97), .0080, .0049, -20),
        (3, (.2315, .2335, .2991), (.90, -.50), .0084, .0062, 0),
        (3, (.1747, .2497, .3037), (-1, -.10), .0138, .0072, 5),
        (2, (.0190, -.1990, .4596), (.96, -.27), .0100, .0067, 22),
        (2, (-.0291, -.2304, .4579), (-.53, -.85), .0102, .0068, -15)]
# Between the heads' coordinates in the second UV set, and where everything else lies.
LID_STEP, NO_LID = 40, (0, 20)


def eyelids(mesh):
    """Records in a second UV set where a point lies on an eye: LID_STEP x head + across, up, both -1 to 1 within the eye.
    enemy_dissolve.gdshader draws the lids there."""
    data = mesh.data
    layer = data.uv_layers.new(name='Eyelids', do_init=False)
    for loop in layer.data:
        loop.uv = NO_LID
    tree = BVHTree.FromPolygons([v.co for v in data.vertices], [p.vertices for p in data.polygons])
    for head, middle, way, wide, high, tilt in EYES:
        out = Vector((*way, 0)).normalized()
        right, tip = Vector((-out.y, out.x, 0)), math.radians(tilt)
        across, up = right * math.cos(tip) + Vector((0, 0, math.sin(tip))), Vector((0, 0, math.cos(tip))) - right * math.sin(tip)
        found = set()
        for i in range(-15, 16):
            for j in range(-15, 16):
                start = Vector(middle) + across * wide * i / 12 + up * high * j / 12 + out * .03
                face = tree.ray_cast(start, -out, .06)[2]
                if face is not None:
                    found.add(face)
        assert found, f'no face at the eye {middle}'
        for face in found:
            for loop in data.polygons[face].loop_indices:
                off = data.vertices[data.loops[loop].vertex_index].co - Vector(middle)
                layer.data[loop].uv = (LID_STEP * head + off.dot(across) / wide, off.dot(up) / high)
    print('Eyelids:', sum(l.uv[1] != NO_LID[1] for l in layer.data) // 3, 'faces')


# --- Poses ------------------------------------------------------------------------------------


def length(*bones):
    return sum((Vector(BONES[b][1]) - Vector(BONES[b][0])).length for b in bones)


ARM_LENGTH = {s: length(s + 'Arm', s + 'ForeArm') for s, _ in SIDES}


def rest_arm(side, x):
    line = Vector(BONES[side + 'Hand'][0]) - Vector(BONES[side + 'Arm'][0])
    return (0, math.degrees(math.atan2(-line.y, -line.z)), math.degrees(math.asin(x * line.x / line.length)), line.length / ARM_LENGTH[side], 0)


def rest_snake():
    out, before = [], 0
    for bone in SNAKE:
        d = Vector(BONES[bone][1]) - Vector(BONES[bone][0])
        azimuth = math.degrees(math.atan2(d.x, d.y))
        azimuth += 360 * round((before - azimuth) / 360)
        before = azimuth
        out += [azimuth, math.degrees(math.asin(d.z / d.length))]
    return (*out, 0, 0)


REST_ARM = {side: rest_arm(side, x) for side, x in SIDES}
REST_SNAKE = rest_snake()
NEUTRAL = {'arm.' + s: REST_ARM[s] for s, _ in SIDES} | {'snake': REST_SNAKE}


def snake(*bones, pitch=0., yaw=0.):
    return (*(v for bone in bones for v in bone), pitch, yaw)


def body(rear=0., twist=0., gaze=None, jaw=0., back=0., up=0., goat=(0, 0, 0), wings=(0, 0, 0), snake=REST_SNAKE, hiss=0., **more):
    """rear, twist, gaze, jaw, back, up: as the bear's. goat: (degrees its muzzle is lifted, degrees its neck leans
    ahead, radians its mouth is open). wings: both, unless LeftWing / RightWing is given. hiss: radians the snake's
    mouth, open at rest, opens further."""
    gaze = rear * .12 if gaze is None else gaze
    lift, turn, nod = math.radians(rear), math.radians(twist), math.radians(rear - gaze)
    chin, lean, bleat = math.radians(goat[0]), math.radians(goat[1]), goat[2]
    pose = {'loc': (0, back, up), 'Hips': (-.66 * lift, 0, .25 * turn), 'Spine': (-.20 * lift, 0, .35 * turn),
            'Chest': (-.14 * lift, 0, .40 * turn), 'Neck': (.55 * nod, 0, -.45 * turn), 'Head': (.45 * nod, 0, -.35 * turn),
            'Jaw': (-jaw, 0, 0), 'GoatNeck': (.45 * lift + lean, 0, -.4 * turn), 'GoatHead': (.35 * lift - lean - chin, 0, -.3 * turn),
            'GoatJaw': (bleat, 0, 0), 'SnakeJaw': (hiss, 0, 0), 'snake': snake}
    for side, _ in SIDES:
        pose['arm.' + side] = more.pop(side, REST_ARM[side])
        pose['plant.' + side] = more.pop(side + 'Plant', (0, 0, 0))
        pose['foot.' + side + 'Foot'] = more.pop(side + 'Foot', (0, 0, 0, 0))
        pose['wing.' + side] = more.pop(side + 'Wing', wings)
    pose.update(more)
    return pose


def swung(angle, out=8, reach=.95, wrist=0):
    return (1, angle, out, reach, wrist)


def snake_turns(shape, hips):
    """The turns of the snake's bones that lay it along shape, whatever the hips do; the roll its head needs to come out
    upright is spread along it."""
    ways = []
    for azimuth, elevation in zip(shape[0:14:2], shape[1:14:2]):
        a, e = math.radians(azimuth), math.radians(elevation)
        ways.append(Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e))))
    rests = [(Vector(BONES[b][1]) - Vector(BONES[b][0])).normalized() for b in SNAKE]
    head = euler((shape[14], 0, shape[15]))

    def lay(roll):
        turns = []
        for index, (rest, way) in enumerate(zip(rests[:-1], ways[:-1])):
            before = turns[-1] if turns else Quaternion()
            turns.append(Quaternion(way, roll / (len(SNAKE) - 1)) @ (before @ rest).rotation_difference(way) @ before)
        return turns

    # Carried along unrolled, the last bone is off by this much about the head's own line; the rolls add up along it.
    off = head @ ((lay(0)[-1] @ rests[-1]).rotation_difference(head @ rests[-1]) @ lay(0)[-1]).inverted()
    roll = 2 * math.atan2(Vector((off.x, off.y, off.z)).dot(head @ rests[-1]), off.w)
    turns = lay((roll + math.pi) % (2 * math.pi) - math.pi)
    turns.append(head)
    before, out = hips, {}
    for bone, turn in zip(SNAKE, turns):
        out[bone] = before.inverted() @ turn
        before = turn
    return out


def resolve(pose):
    """Puts the paws where the arms' angles take them, solves the limbs, lays out the wings, the necks and the snake."""
    out = {k: v for k, v in pose.items() if not k.startswith(('arm.', 'plant.', 'wing.', 'curl.')) and k != 'snake'}
    for bone, look in LOOKS.items():
        x, y, z = out.get(bone, (0, 0, 0))
        frame = euler((0, 0, look))
        out[bone] = euler((0, 0, z + AHEAD.get(bone, 0))) @ frame @ euler((x, y, 0)) @ frame.inverted()
    reared = -math.degrees(sum(out.get(b, (0, 0, 0))[0] for b in ('Hips', 'Spine', 'Chest')))
    turns, heads = {}, {}
    for bone in ('Hips', 'Spine', 'Chest'):
        head, _, parent, _ = BONES[bone]
        base = turns.get(parent, Quaternion())
        turns[bone] = base @ euler(out.get(bone, (0, 0, 0)))
        heads[bone] = Vector(head) + Vector(out['loc']) if bone == 'Hips' else \
            heads[parent] + base @ (Vector(head) - Vector(BONES[parent][0]))
    for side, x in SIDES:
        free, angle, splay, reach, wrist = pose.get('arm.' + side, REST_ARM[side])
        # The shoulder blade takes part of the swing, so the armpit is not torn open.
        own = min(max(math.radians(angle - REST_ARM[side][1] - reared) * .30, -.35), .75) * free
        out[side + 'Shoulder'] = (-own, x * .25 * max(own, 0), 0)
        blade = euler(out[side + 'Shoulder'])
        socket = heads['Chest'] + turns['Chest'] @ (Vector(BONES[side + 'Shoulder'][0]) - Vector(BONES['Chest'][0])
                                                    + blade @ (Vector(BONES[side + 'Arm'][0]) - Vector(BONES[side + 'Shoulder'][0])))
        a, s = math.radians(angle), math.radians(splay)
        line = Vector((x * math.sin(s), -math.sin(a) * math.cos(s), -math.cos(a) * math.cos(s)))
        plant = Vector(pose.get('plant.' + side, (0, 0, 0)))
        paw = plant.lerp(socket + line * reach * ARM_LENGTH[side] - Vector(BONES[side + 'Hand'][0]), free)
        out['foot.' + side + 'Hand'] = (*paw, free * math.radians(wrist + REST_ARM[side][1] - angle) + pose.get('curl.' + side, (0,))[0])
        raised, sweep, fold = pose.get('wing.' + side, (0, 0, 0))
        out[side + 'Wing'] = (0, -x * .6 * raised, x * .6 * sweep)
        out[side + 'WingArm'] = (0, -x * .4 * raised, x * .4 * sweep)
        out[side + 'WingFan'] = (0, 0, x * .55 * fold)
        out[side + 'WingTip'] = (0, 0, x * .45 * fold)
    out.update(snake_turns(pose.get('snake', REST_SNAKE), turns['Hips']))
    return solve(BONES, out)


def keys(*entries):
    return lambda frame, frames: track(list(entries), frame, NEUTRAL)


def add(pose, bone, turn):
    pose[bone] = tuple(a + b for a, b in zip(pose.get(bone, (0, 0, 0)), turn))


def sway(pose, p, size=1.):
    """The snake never still: a wave running along it."""
    shape = list(pose.get('snake', REST_SNAKE))
    for index in range(1, 6):
        shape[index * 2] += size * 5 * math.sin(p - index * .8)
        shape[index * 2 + 1] += size * 4 * math.sin(p - index * .8 - 1.2)
    pose['snake'] = tuple(shape)
    return pose


REST = body()
COIL = body(rear=-3, back=.025, up=-.04, gaze=4, jaw=.12, goat=(-8, -6, 0), wings=(-.10, .15, .2))

# Reared behind the blows the snake lifts out of the way of the legs.
LIFTED = snake((10, 5), (25, 20), (50, 35), (80, 50), (130, 50), (180, 20), (185, -5), yaw=.2)


def claw(side):
    """attack / attack_left: half up and turned away, the paw drawn out to its own side at the height of the head; then the
    shoulders whip round and it rakes through all that stands before that side, slanting down across to the other. The
    other paw comes down first and carries the weight."""
    x, other = (1, 'Left') if side == 'Right' else (-1, 'Right')
    brace = other + 'Plant'
    drawn, spread = side + 'Wing', other + 'Wing'
    up = body(rear=27, twist=-24 * x, gaze=3, jaw=-.05, back=.015, goat=(4, -8, 0), snake=LIFTED,
              **{side: swung(118, 58, .90, -10), other: swung(40, 10, .82, 30), drawn: (.35, .45, .1), spread: (.25, 0, 0)})
    hang = body(rear=31, twist=-33 * x, gaze=4, jaw=-.14, back=.02, up=.004, goat=(6, -10, .1), snake=LIFTED,
                **{side: swung(128, 66, .88, -16), other: swung(46, 10, .80, 34), drawn: (.42, .55, .1), spread: (.30, -.05, 0)})
    through = body(rear=18, twist=-2 * x, gaze=2, jaw=-.14, back=-.02, up=-.005, goat=(0, 4, .1), snake=LIFTED,
                   **{side: swung(84, 30, 1, 0), brace: (.01 * x, -.03, 0), drawn: (.15, .25, 0), spread: (.10, .1, 0)})
    raked = body(rear=9, twist=26 * x, gaze=0, jaw=-.05, back=-.045, up=-.025, goat=(-6, 10, 0),
                 **{side: swung(40, -36, .99, 14), brace: (.01 * x, -.03, 0), drawn: (-.05, -.05, 0), spread: (-.10, .25, .1)})
    follow = body(rear=8, twist=31 * x, gaze=0, jaw=0, back=-.045, up=-.025, goat=(-6, 10, 0),
                  **{side: swung(28, -44, .93, 20), brace: (.01 * x, -.03, 0), drawn: (-.08, -.05, 0), spread: (-.12, .25, .1)})
    settle = body(rear=-2, twist=10 * x, jaw=.05, back=-.03, up=-.022, goat=(-4, 6, 0),
                  **{side + 'Plant': (.035 * x, -.06, 0), brace: (.01 * x, -.03, 0), drawn: (-.08, 0, 0), spread: (-.08, .1, .05)})
    return keys((0, REST), (6, COIL), (14, up, 'out'), (18, hang), (21, through, 'in'), (24, raked, 'line'), (27, follow, 'out'),
                (34, settle), (44, REST))


# attack_bite: back onto the haunches with the head drawn in, one bound forward behind the open jaws, and they snap shut
# on what is there; a wrench of the head, then a hop back to its place.
BITE_REACH = .46
BITE_COIL = body(rear=-4, back=.055, up=-.06, gaze=8, jaw=-.05, goat=(-10, -14, 0), wings=(.15, .35, .3))


def ahead(way, **more):
    return dict(body(**more), travel=(0, -BITE_REACH * way, 0))


def tucked(fore, hind, lift):
    return {**{s + 'Plant': (0, fore, lift) for s, _ in SIDES}, **{s + 'Foot': (0, hind, lift, .5) for s, _ in SIDES}}


BITE_LEAP = ahead(.6, rear=11, gaze=8, jaw=-.38, up=.05, goat=(0, -10, 0), wings=(.55, -.05, 0), **tucked(-.06, .08, .06))
BITE_GAPE = ahead(1, rear=2, gaze=12, jaw=-.45, back=-.05, up=-.015, goat=(4, 0, .1), wings=(-.05, .1, 0),
                  LeftFoot=(0, .05, 0, .2), RightFoot=(0, .08, .01, .3))
BITE_SNAP = ahead(1, rear=-5, gaze=-12, jaw=.50, back=-.075, up=-.045, goat=(-6, 14, 0), wings=(-.25, .15, .1),
                  LeftFoot=(0, .05, 0, .2), RightFoot=(0, .08, .01, .3))
BITE_WRENCH = dict(BITE_SNAP, Neck=(.10, 0, .24), Head=(.02, .28, .16))
BITE_WRENCH_BACK = dict(BITE_SNAP, Neck=(-.02, 0, -.20), Head=(-.10, -.25, -.12))
BITE_CROUCH = ahead(1, rear=-2, back=-.02, up=-.05, jaw=.2, wings=(.1, .1, .1))
BITE_HOP = ahead(.45, rear=7, up=.045, jaw=.05, goat=(0, 4, 0), wings=(.45, -.05, 0), **tucked(.03, -.03, .05))
BITE_LAND = body(rear=-3, back=.02, up=-.04, jaw=.05, goat=(-6, 6, 0), wings=(-.15, .15, .1))

# attack_roar: the lion digs in and lowers its head, the goat's neck draws back with the chin tucked in, then it is
# flung up with the mouth wide and shakes for as long as it screams.
DIG_IN = dict(LeftPlant=(.02, -.025, 0), RightPlant=(-.02, -.025, 0))
SHOUT_DRAW = body(rear=-3, back=.03, up=-.045, gaze=-14, jaw=.35, goat=(-34, -22, 0), wings=(-.25, .35, .35), **DIG_IN)
SHOUT = body(rear=6, back=-.01, up=-.015, gaze=-12, jaw=.30, goat=(34, 16, .75), wings=(.55, -.10, -.05), **DIG_IN)

# attack_poison: the snake uncoils and stands up over the back, draws its head in, then darts out over the lion and
# breathes from side to side. The others duck.
COBRA = snake((8, 15), (15, 50), (25, 78), (60, 82), (140, 72), (178, 35), (180, 0), pitch=.0, yaw=.2)
COBRA_DRAW = snake((6, 10), (12, 35), (18, 65), (30, 88), (120, 82), (175, 55), (180, 15), pitch=-.25, yaw=.2)
SPIT = snake((14, 45), (30, 74), (120, 84), (165, 58), (174, 34), (178, 8), (180, -18), pitch=.32, yaw=.2)
LOW = dict(rear=-4, up=-.04, gaze=-10, jaw=.2, goat=(-12, 22, 0))
POISON_RISE = body(rear=-2, up=-.02, goat=(-4, 10, 0), LeftWing=(.10, -.35, 0), RightWing=(.05, .2, .1), snake=COBRA, hiss=-.3)
POISON_DRAW = body(back=.02, LeftWing=(.10, -.45, 0), RightWing=(.05, .3, .1), snake=COBRA_DRAW, hiss=-.5, **LOW)
POISON_SPIT = body(back=-.01, LeftWing=(-.22, -.35, 0), RightWing=(-.12, .35, .1), snake=SPIT, hiss=.25, **LOW)
SPIT_FROM, SPIT_TO = 25, 54


def attack_poison(frame, frames):
    pose = track([(0, REST), (13, POISON_RISE), (20, POISON_DRAW), (24, POISON_SPIT, 'out'), (SPIT_TO, POISON_SPIT), (62, POISON_RISE),
                  (frames, REST)], frame, NEUTRAL)
    power = min(max(min((frame - 24) / 4, (SPIT_TO + 2 - frame) / 5), 0), 1)
    # From its right to its left and back.
    turn = -26 * math.sin((frame - 24) / (SPIT_TO - 24) * 2 * math.pi) * power
    shape = list(pose['snake'])
    for index, share in ((3, .3), (4, .55), (5, .8), (6, 1)):
        shape[index * 2] -= turn * share
    shape[15] += math.radians(turn)
    shape[14] += .03 * math.sin(frame * 2.3) * power
    pose['snake'] = tuple(shape)
    return pose


def attack_roar(frame, frames):
    pose = track([(0, REST), (13, SHOUT_DRAW), (17, SHOUT_DRAW), (21, SHOUT, 'out'), (47, SHOUT), (64, REST)], frame, NEUTRAL)
    if 19 <= frame <= 49:
        power = min((frame - 19) / 4, (49 - frame) / 6, 1)
        shake = math.sin(frame * 2.1) * power
        add(pose, 'GoatHead', (.05 * shake, 0, .10 * math.sin(frame * .5) * power))
        add(pose, 'GoatNeck', (.02 * shake, 0, 0))
        add(pose, 'GoatJaw', (.07 * shake, 0, 0))
        for side, _ in SIDES:
            add(pose, 'wing.' + side, (.03 * shake, 0, 0))
    return sway(pose, frame * .25, .8 * min(frame / 10, (frames - frame) / 14, 1))


# attack_skill: all of it gathers low, wings folded over it, then rears with the wings thrown wide and the three heads cry.
GATHER = body(rear=-6, back=.03, up=-.065, gaze=-20, jaw=.45, goat=(-30, -10, 0), wings=(-.35, .5, .5))
CRY_DRAW = body(rear=30, gaze=-10, jaw=.3, back=-.01, up=.0, goat=(-20, -14, 0), wings=(.1, .4, .3), snake=COBRA_DRAW, hiss=-.4,
                Right=swung(80, 8, .70, 26), Left=swung(80, 8, .70, 26))
CRY_ALL = body(rear=46, gaze=30, jaw=-.40, back=-.005, up=.015, goat=(26, 4, .75), wings=(.60, -.15, -.1), snake=COBRA, hiss=.2,
               Right=swung(82, 34, .90, -24), Left=swung(82, 34, .90, -24))
TOUCH_DOWN = body(rear=-3, gaze=-4, back=-.01, up=-.03, goat=(-6, 6, 0), wings=(-.15, .1, .1))


def attack_skill(frame, frames):
    pose = track([(0, REST), (11, GATHER), (14, GATHER), (21, CRY_DRAW, 'out'), (26, CRY_ALL, 'out'), (46, CRY_ALL), (58, TOUCH_DOWN, 'in'),
                  (frames, REST)], frame, NEUTRAL)
    if 24 <= frame <= 48:
        power = min((frame - 24) / 4, (48 - frame) / 6, 1)
        shake = math.sin(frame * 2.1) * power
        for bone, size in (('Head', .035), ('GoatHead', .045), ('Jaw', .05), ('GoatJaw', .06), ('Chest', .012), ('SnakeJaw', .05)):
            add(pose, bone, (size * shake, 0, 0))
        add(pose, 'Head', (0, 0, .05 * math.sin(frame * .55) * power))
        for side, _ in SIDES:
            add(pose, 'wing.' + side, (.03 * shake, 0, 0))
    return pose


def idle(frame, frames):
    """The lion breathes, the goat looks about on its own time, the wings settle and the snake winds."""
    p = 2 * math.pi * frame / frames
    w = math.sin(p)
    pose = body(up=-.004 * (1 - math.cos(p)), goat=(2 * math.sin(p + 1), 0, 0), wings=(.06 * math.sin(p - .6), .04 * w, .03 * w),
                Spine=(-.012 * w, 0, 0), Chest=(.015 * w, 0, 0), hiss=-.12 + .12 * math.sin(2 * p))
    add(pose, 'Neck', (.03 * w, 0, .03 * math.sin(p + .8)))
    add(pose, 'Head', (-.02 * w, 0, .04 * math.sin(p + .4)))
    add(pose, 'Jaw', (-.12 - .08 * math.sin(p), 0, 0))
    add(pose, 'GoatNeck', (.02 * w, 0, .06 * math.sin(p + 2)))
    add(pose, 'GoatHead', (0, 0, .12 * math.sin(p + 1.7)))
    return sway(pose, p)


def walk(frame, frames):
    """A cat's walk: hind paw, then the fore paw of that side; the shoulders roll, the wings and heads ride along."""
    phase = frame / frames
    p = 2 * math.pi * phase
    w = math.sin(p)
    steps = gait(phase, {'LeftFoot': 0, 'LeftHand': .76, 'RightFoot': .5, 'RightHand': .26}, .15, .04, .62)
    pose = body(gaze=-2, jaw=.15, goat=(2 * math.cos(2 * p + .5), 2 * math.cos(2 * p), 0), hiss=-.2,
                wings=(.05 * math.cos(2 * p - .6), .14, .08), Hips=(0, .04 * w, .05 * w), Spine=(0, 0, -.03 * w),
                Chest=(0, -.05 * math.sin(p - .9), -.05 * w))
    add(pose, 'Neck', (.05 + .03 * math.cos(2 * p), 0, -.04 * w))
    add(pose, 'Head', (.03 * math.cos(2 * p + .7), 0, .02 * w))
    pose['loc'] = (.008 * w, 0, -.014 + .005 * math.cos(2 * p))
    for side, _ in SIDES:
        pose['foot.' + side + 'Foot'] = steps['foot.' + side + 'Foot']
        paw = steps['foot.' + side + 'Hand']
        pose['plant.' + side], pose['curl.' + side] = paw[:3], (paw[3],)
    return sway(pose, p, 1.4)


# Low behind its wings, the heads drawn in.
GUARD = body(rear=-3, back=.035, up=-.055, gaze=-16, jaw=.3, goat=(-18, -16, 0), LeftWing=(-.25, -.75, .15), RightWing=(-.25, -.35, .15), **DIG_IN)


def guard(frame, frames):
    pose = track([(0, REST), (8, GUARD, 'out'), (frames, GUARD)], frame, NEUTRAL)
    add(pose, 'Spine', (.012 * math.sin(frame * .4) * min(frame / 8, 1), 0, 0))
    return pose


HIT = body(rear=9, twist=-14, gaze=24, jaw=-.12, back=.045, up=-.01, goat=(22, -18, .4), wings=(.35, .1, 0), hiss=.1,
           Right=(.55, 40, 14, .85, 30))
# Falling: the three cry out half up, the forelegs give, the belly comes down, then the necks, the wings and the snake.
CRY = body(rear=22, gaze=36, jaw=-.25, back=.01, goat=(34, -10, .6), wings=(.5, 0, 0), snake=LIFTED, hiss=.2,
           Right=swung(38, 10, .84, 30), Left=swung(30, 10, .86, 30))
KNEEL = body(rear=-8, twist=5, gaze=-10, jaw=.1, up=-.065, goat=(-14, 20, .2), wings=(.1, .3, .2), LeftPlant=(.02, -.04, 0), RightPlant=(-.02, -.05, 0))
DEAD_SNAKE = snake((12, -42), (30, -22), (52, -6), (78, 0), (104, 0), (132, 0), (160, 0), pitch=0, yaw=-.15)
LIE = body(rear=-2, twist=4, gaze=-13, jaw=.30, back=-.015, up=-.125, goat=(-26, 42, .25), LeftWing=(-.15, .05, .30), RightWing=(-.10, .45, .4), snake=DEAD_SNAKE, hiss=-.3,
           LeftPlant=(.045, -.11, -.02), RightPlant=(-.045, -.12, -.02), LeftFoot=(.045, -.035, -.02, -.25), RightFoot=(-.045, -.035, -.02, -.25))
LIE_BOUNCE = dict(LIE, loc=(0, -.015, -.112))

# How many times faster than keyed here every clip plays; monster_fx.gd PACE is the same.
PACE = 1.5
# (name, frames at 30 a second, loops, pose). monster_edit/chimera_fx.gd goes by the frames of the attacks.
CLIPS = [(name, frames, loops, lambda f, n, at=pose_at: resolve(at(f, n))) for name, frames, loops, pose_at in [
    ('idle', 72, True, idle),
    ('walk', 34, True, walk),
    ('attack', 44, False, claw('Right')),
    ('attack_left', 44, False, claw('Left')),
    ('attack_bite', 48, False, keys((0, REST), (8, BITE_COIL, 'out'), (10, BITE_COIL), (13, BITE_LEAP, 'in'), (16, BITE_GAPE, 'line'), (18, BITE_SNAP, 'in'),
                                    (21, BITE_WRENCH), (24, BITE_WRENCH_BACK), (27, BITE_SNAP), (31, BITE_CROUCH), (36, BITE_HOP, 'line'),
                                    (41, BITE_LAND, 'line'), (48, REST))),
    ('attack_roar', 64, False, attack_roar),
    ('attack_poison', 76, False, attack_poison),
    ('attack_skill', 70, False, attack_skill),
    ('guard', 30, False, guard),
    ('hit', 18, False, keys((0, REST), (4, HIT, 'out'), (18, REST))),
    ('death', 78, False, keys((0, REST), (10, CRY, 'out'), (20, CRY), (34, KNEEL, 'in'), (42, KNEEL), (54, LIE, 'in'), (57, LIE_BOUNCE, 'out'),
                              (61, LIE, 'in'), (78, LIE))),
]]
FAST = tuple(clip[0] for clip in CLIPS)
