"""Takes the ink off the sides of a model painted from a front and a back drawing.

Such a texture smears the outlines of the two drawings over everything that faces sideways: black cheeks on skulls,
black edges on books, black bands down a staff. ink_off() finds the thick black there and paints it with the clean
colour nearest to it on the model. Thin lines, and all that faces the front or the back, stay as drawn.
"""
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree

LUM = np.array((.299, .587, .114))


def _tree(points):
    kd = KDTree(len(points))
    for i, p in enumerate(points):
        kd.insert(p, i)
    kd.balance()
    return kd


def _texels(mesh, w, h):
    """Where on the model every texel lies, which way it faces there, and which texels are used at all."""
    data = mesh.data
    data.calc_loop_triangles()
    uv = np.array([d.uv[:] for d in data.uv_layers.active.data])
    co = np.array([v.co[:] for v in data.vertices])
    normal = np.array([v.normal[:] for v in data.vertices])
    place, facing, used = np.zeros((h, w, 3)), np.zeros((h, w, 3)), np.zeros((h, w))
    for tri in data.loop_triangles:
        corners = uv[list(tri.loops)] * (w, h) - .5
        lo = np.maximum(np.floor(corners.min(0)).astype(int) - 1, 0)
        hi = np.minimum(np.ceil(corners.max(0)).astype(int) + 2, (w, h))
        xs, ys = np.meshgrid(np.arange(lo[0], hi[0]), np.arange(lo[1], hi[1]))
        (ax, ay), (bx, by), (cx, cy) = corners
        area = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if xs.size == 0 or abs(area) < 1e-9:
            continue
        b = np.stack([((bx - xs) * (cy - ys) - (cx - xs) * (by - ys)) / area, ((cx - xs) * (ay - ys) - (ax - xs) * (cy - ys)) / area])
        b = np.stack([b[0], b[1], 1 - b[0] - b[1]], -1)
        # Two texels past the edges, for what the sampler blends in at the seams; a texel's own triangle goes first.
        size = np.sqrt(abs(area))
        depth = b.min(-1) * size + 3
        rows = (depth > 1) & (depth > used[ys, xs])
        y, x = ys[rows], xs[rows]
        share = np.clip(b[rows], 0, 1)
        share /= share.sum(1, keepdims=True)
        used[y, x] = depth[rows]
        place[y, x] = share @ co[list(tri.vertices)]
        facing[y, x] = share @ (normal[list(tri.vertices)] * .5 + np.array(tri.normal[:]) * .5)
    facing /= np.maximum(np.linalg.norm(facing, axis=-1, keepdims=True), 1e-9)
    return place, facing, used > 0


def ball(p, at, radius):
    return np.linalg.norm(p - np.array(at), axis=1) < radius


def ink_off(mesh, rules=None, finish=None, dark=.15, side=.62, thick=.008, full=.72, step=.0022):
    """rules(place, facing) gives, for points (n, 3), any of: 'keep' those that stay as drawn, 'force' those whose ink goes whichever
    way they face, 'bone' those that are bone, and take its colour rather than that of what it sits on, 'dark', 'side' and 'full' their own.
    finish(place, facing, color) paints over the result, for texels (n, 3).
    dark: brightness below which paint is ink. side: a point faces sideways if its normal has less than this along Y.
    thick: ink filling more than `full` of a ball of this radius is a smear, not a line. step: spacing of the samples."""
    node = next(n for n in mesh.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE')
    image = node.image
    w, h = image.size
    px = np.array(image.pixels[:]).reshape(h, w, -1)
    place, facing, used = _texels(mesh, w, h)
    rows = np.nonzero(used.ravel())[0]
    at, way, color = place.reshape(-1, 3)[rows], facing.reshape(-1, 3)[rows], px.reshape(h * w, -1)[rows, :3]
    # One sample per small cube and direction, so that the density is the same all over.
    cube = np.floor(at / step).astype(np.int64) + 2000
    key = ((cube[:, 0] * 4000 + cube[:, 1]) * 4000 + cube[:, 2]) * 4 + (way[:, 1] > 0) * 2 + (way[:, 0] > 0)
    pick = np.unique(key, return_index=True)[1]
    p, n, c = at[pick], way[pick], color[pick]
    lum = c @ LUM
    rule = {'keep': np.zeros(len(p), bool), 'force': np.zeros(len(p), bool), 'bone': np.zeros(len(p), bool), 'dark': np.full(len(p), dark), 'side': np.full(len(p), side), 'full': np.full(len(p), full)}
    rule |= rules(p, n) if rules else {}
    ink = lum < rule['dark']
    may = ((np.abs(n[:, 1]) < np.where(rule['bone'], .85, rule['side'])) | rule['force']) & ~rule['keep']
    everything = _tree(p)
    near = {}
    share = np.zeros(len(p))
    for i in np.nonzero(ink & may)[0]:
        hits = [j for _, j, _ in everything.find_range(p[i], thick)]
        near[i] = hits
        share[i] = ink[hits].mean()
    core = np.zeros(len(p), bool)
    core[(share > np.where(rule['force'], .1, np.where(rule['bone'], .5, rule['full']))) & may] = True
    smear = core.copy()
    for i in np.nonzero(core)[0]:
        smear[near[i]] = True
    smear &= ink & may
    # Its soft rim goes with it.
    rim = smear.copy()
    for i in np.nonzero(smear)[0]:
        rim[[j for _, j, _ in everything.find_range(p[i], .0045)]] = True
    rim &= may & ~smear
    # Clean: no ink within a rim's width.
    close = ink.copy()
    for i in np.nonzero(ink)[0]:
        close[[j for _, j, _ in everything.find_range(p[i], .0045)]] = True
    clean = np.nonzero(~close & (lum > rule['dark'] * 1.15))[0]
    pale = c[clean]
    is_bone = (pale @ LUM > .62) & (pale[:, 0] >= pale[:, 1]) & (pale[:, 0] - pale[:, 2] < .35)
    others, bones = clean[~is_bone], clean[is_bone]
    trees = [(_tree(p[g]), g, own, off) for g, own, off in ((others, 1., 1.), (bones, .45, 1.7)) if len(g)]
    todo = np.nonzero(smear | rim)[0]
    fill = np.zeros((len(todo), 3))
    for k, i in enumerate(todo):
        found = []
        for tree, group, own, off in trees:
            reach = own if rule['bone'][i] else off
            hits = tree.find_n(p[i], 10)
            # Round a corner is further off than straight on.
            found.append(min(((d * (1.6 - .6 * float(n[i] @ n[group[j]])) * reach, [group[q] for _, q, _ in hits]) for _, j, d in hits), key=lambda f: f[0]))
        fill[k] = np.median(c[min(found, key=lambda f: f[0])[1]], axis=0)
    # Evened out a little, but not across from one thing to the next.
    tree = _tree(p[todo])
    groups = [[j for _, j, _ in tree.find_range(q, .008)] for q in p[todo]]
    for _ in range(3):
        fill = np.array([fill[g][np.abs(fill[g] - fill[k]).sum(1) < .30].mean(0) for k, g in enumerate(groups)])
    # Back to the texels: each takes the fill of the samples round it.
    marked = np.isin(np.arange(len(p)), todo)
    order = np.full(len(p), -1)
    order[todo] = np.arange(len(todo))
    out = color.copy()
    dim = color @ LUM
    low = np.nonzero(dim < .6)[0]
    # Texels lie closer than the samples: those of one small cube share their fill.
    cube = np.floor(at[low] / (step * .45)).astype(np.int64) + 4000
    _, first, same = np.unique((cube[:, 0] * 8000 + cube[:, 1]) * 8000 + cube[:, 2], return_index=True, return_inverse=True)
    new = np.full((len(first), 3), -1.)
    for k, i in enumerate(low[first]):
        hits = everything.find_n(at[i], 4)
        mine = [(j, d) for _, j, d in hits if marked[j]]
        if len(mine) >= 2:
            weight = np.array([1 / (d + 3e-4) for _, d in mine])
            new[k] = weight @ fill[[order[j] for j, _ in mine]] / weight.sum()
    new = new[same.ravel()]
    rows_in = (new[:, 0] >= 0) & (dim[low] < .93 * (new @ LUM))
    out[low[rows_in]] = new[rows_in]
    changed = int(rows_in.sum())
    if finish:
        out = finish(at, way, out)
    flat = px.reshape(h * w, -1)
    flat[rows, :3] = out
    import bpy
    made = bpy.data.images.new(image.name + '_clean', w, h, alpha=False)
    made.pixels[:] = flat.ravel()
    made.file_format = 'PNG'
    made.pack()
    node.image = made
    print('Ink off the sides:', len(p), 'samples,', int(ink.sum()), 'ink,', int(smear.sum()), 'smeared,', changed, 'texels painted')
