"""Hair part v2, step 1: fit a Tripo head-with-hair onto the face base and cut out the hair.

Usage: blender -b --factory-startup -P fit_hair.py -- <tripo model.fbx> <face base model.glb> <out prefix> [ear_rings 4] [ear_near 0.003] [open_steps 1]
Writes <out prefix>.blend (face base + Hair_001). Parameters at the top are per hair (hair_001 values, open_steps 2):
  S, T_EAR: ear-anchored scale and the Tripo ear centre after the -90 deg Z turn; B_EAR: the face base ear centre.
  NAPE_Z: the lowest hair height on the Tripo source.
  Hair = outside the face base and not skin, or (face core: clear hair colour) within 10 mm inside it;
  Tripo's ear = its skin by the ear grown over its outline, faces within ear_near of the face base's ear
  (the vertices ear_pointed moves) and dark skin-hugging outline within 12 mm of it, the shadow under the lobe.
  Cleanup of the cut edge: enclosed removed islands up to HOLE_MAX faces refilled, spikes (faces with one kept
  neighbour) dropped, an opening of open_steps rings, the boundary verts smoothed BOUNDARY_SMOOTH times and
  pushed out of the face base. See docs/character/character-creator-design-v1.md 8.3.
"""
import bpy, sys, bmesh, math, colorsys, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
argv=sys.argv[sys.argv.index("--")+1:]
src, base_path, out = argv[0], argv[1], argv[2]
EAR_RINGS=int(argv[3]) if len(argv)>3 else 4
HOLE_MAX=40; BOUNDARY_SMOOTH=3
OPEN_STEPS=int(argv[5]) if len(argv)>5 else 1
S=0.219; T_EAR=Vector((0,0.0,0.43)); B_EAR=Vector((0,0.036,0.918)); NAPE_Z=0.34; OUT_D=0.0015
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=base_path)
for o in list(bpy.data.objects):
    if o.type=="MESH" and len(o.data.vertices)<100: bpy.data.objects.remove(o)
base=[o for o in bpy.data.objects if o.type=="MESH"][0]
deps=bpy.context.evaluated_depsgraph_get()
bvh=BVHTree.FromObject(base, deps)  # world space? FromObject uses object space
bmw=base.matrix_world.copy(); bmw_inv=bmw.inverted()
bpy.ops.import_scene.fbx(filepath=src)
h=[o for o in bpy.data.objects if o.type=="MESH" and o is not base and len(o.data.vertices)>100][0]
h.name="Hair_001"
# rotate -90 about Z (face +X -> -Y), then ear-anchored scale
R=Matrix.Rotation(-math.pi/2,4,'Z')
M=Matrix.Translation(B_EAR)@Matrix.Scale(S,4)@Matrix.Translation(-T_EAR)@R
h.data.transform(M@h.matrix_world); h.matrix_world=Matrix.Identity(4)
img=[i for i in bpy.data.images if i.size[0]>1000 and 'hair' in i.name.lower()] or [i for i in bpy.data.images if i.size[0]>1000]
img=img[0]; W,H=img.size; px=np.array(img.pixels[:]).reshape(H,W,4)
bm=bmesh.new(); bm.from_mesh(h.data); uv=bm.loops.layers.uv.active
def signed(p):
    q=bmw_inv@p; loc,n,i,d=bvh.find_nearest(q)
    if loc is None: return 1
    return d if (q-loc).dot(n)>0 else -d
vd={v.index:signed(v.co) for v in bm.verts}
nape=S*(NAPE_Z-T_EAR.z)+B_EAR.z
hair=set(); facez=set(); skinf=set(); earf=set(); eardark=set()
for f in bm.faces:
    u=sum(l[uv].uv.x for l in f.loops)/3; v=sum(l[uv].uv.y for l in f.loops)/3
    r,g,b,_=px[min(H-1,int(v%1*H)),min(W-1,int(u%1*W))]
    hh,s,val=colorsys.rgb_to_hsv(r,g,b)
    skin = s<0.32 and val>0.62
    out_ = min(vd[v.index] for v in f.verts) > OUT_D
    c=f.calc_center_median()
    face_zone = c.y < -0.012 and c.z < 0.945
    ear_zone = abs(c.x) > 0.040 and -0.010 < c.y < 0.075 and 0.888 < c.z < 0.948
    strict = s>0.38 and val<0.7 and hh<=0.1
    near_ok = min(vd[v.index] for v in f.verts) > -0.006
    face_core = abs(c.x) < 0.042 and c.y < -0.012 and c.z < 0.935
    deep_ok = min(vd[v.index] for v in f.verts) > -0.010
    near_hair = (strict if face_core else not skin) and deep_ok
    if c.z>nape and ((out_ and not skin and not face_zone) or near_hair): hair.add(f.index)
    if skin: skinf.add(f.index)
    # under the ear lobe: Tripo's dark shadow line on the skin (no hair there)
    if val<0.3 and abs(c.x)>0.025 and 0.0<c.y<0.045 and c.z<0.91 and max(vd[v.index] for v in f.verts)<0.005: skinf.add(f.index)
    if ear_zone and skin: earf.add(f.index)
    if ear_zone and val<0.3: eardark.add(f.index)
    if face_zone and not strict: facez.add(f.index)
print("candidates",len(hair),"/",len(bm.faces))
# closing: dilate 2, erode 2 (fills highlight holes) then keep largest connected component
faces=list(bm.faces)
nbr={f.index:[g.index for e in f.edges for g in e.link_faces if g is not f] for f in faces}
for _ in range(2): hair|={n for i in list(hair) for n in nbr[i] if n not in facez and min(vd[v.index] for v in faces[n].verts)>0}
for _ in range(2): hair={i for i in hair if all(n in hair for n in nbr[i]) or sum(n in hair for n in nbr[i])>=len(nbr[i])-1}
# the Tripo ear: its skin, grown over the dark outline faces touching it (EAR_RINGS rings)
for _ in range(EAR_RINGS): earf|={n for i in list(earf) for n in nbr[i] if n in eardark}
from mathutils.kdtree import KDTree
# the face base's own ear: the vertices its ear_pointed key moves; Tripo's ear lies on it
kb=base.data.shape_keys.key_blocks
bear=[bmw@kb["Basis"].data[i].co for i in range(len(kb["Basis"].data)) if (kb["ear_pointed"].data[i].co-kb["Basis"].data[i].co).length>1e-4]
kd=KDTree(len(bear)); [kd.insert(p,k) for k,p in enumerate(bear)]; kd.balance()
EAR_NEAR=float(argv[4]) if len(argv)>4 else 0.003
earf|={f.index for f in faces if kd.find(f.calc_center_median())[2] < EAR_NEAR}
print("base ear verts",len(bear))
# the dark outline just around it (tragus, rim) lying on the skin
earf|={i for i in eardark if kd.find(faces[i].calc_center_median())[2] < 0.012 and max(vd[v.index] for v in faces[i].verts) < 0.004}
print("ear faces",len(earf))
hair-=skinf; hair-=earf
seen=set(); comps=[]
for i in hair:
    if i in seen: continue
    st=[i]; seen.add(i); comp=[]
    while st:
        k=st.pop(); comp.append(k)
        for n in nbr[k]:
            if n in hair and n not in seen: seen.add(n); st.append(n)
    comps.append(comp)
comps.sort(key=len, reverse=True)
print("components",[len(c) for c in comps[:8]])
keep=set(comps[0])
# --- cleanup (2026-12-09): put back small removed islands enclosed by the hair (holes / slits inside
# strands, with their own UVs), then drop spike faces hanging on one edge
gap_seen=set(); refilled=0
for f in faces:
    i=f.index
    if i in keep or i in gap_seen: continue
    st=[i]; gap_seen.add(i); comp=[]; open_=False
    while st:
        k=st.pop(); comp.append(k)
        if len(comp)>HOLE_MAX: open_=True
        for n in nbr[k]:
            if n in keep: continue
            if n not in gap_seen: gap_seen.add(n); st.append(n)
    if not open_ and not (set(comp)&earf):
        keep|=set(comp); refilled+=len(comp)
spikes=0
for _ in range(3):
    drop={i for i in keep if sum(n in keep for n in nbr[i])<=1}
    keep-=drop; spikes+=len(drop)
# opening: shave the edge OPEN_STEPS faces deep, then grow back inside the kept set (drops shards thinner
# than that, keeps the strands' outline)
before=set(keep)
for _ in range(OPEN_STEPS): keep={i for i in keep if all(n in keep for n in nbr[i])}
for _ in range(OPEN_STEPS): keep|={n for i in list(keep) for n in nbr[i] if n in before}
print("refilled",refilled,"spikes",spikes,"opened",len(before)-len(keep))
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context='FACES')
# smooth the cut edge: boundary verts move toward the mean of their boundary neighbours
bm.verts.ensure_lookup_table()
for _ in range(BOUNDARY_SMOOTH):
    moves={}
    for v in bm.verts:
        be=[e for e in v.link_edges if e.is_boundary]
        if len(be)!=2: continue
        mid=(be[0].other_vert(v).co+be[1].other_vert(v).co)/2
        moves[v]=v.co.lerp(mid,0.5)
    for v,co in moves.items(): v.co=co
# push verts that sit inside / on the base surface just outside it (bangs lying on the forehead)
PUSH=0.0008; pushed=0
for v in bm.verts:
    q=bmw_inv@v.co; loc,n,i,d=bvh.find_nearest(q)
    if loc is None: continue
    sd = d if (q-loc).dot(n)>0 else -d
    if sd<PUSH:
        v.co = bmw@(loc+n.normalized()*PUSH); pushed+=1
print("pushed",pushed)
bm.to_mesh(h.data); bm.free()
print("hair faces",len(h.data.polygons),"verts",len(h.data.vertices))
ws=np.array([v.co for v in h.data.vertices]); print("hair bbox",ws.min(0).round(4),ws.max(0).round(4))
bpy.ops.wm.save_as_mainfile(filepath=out+".blend")
