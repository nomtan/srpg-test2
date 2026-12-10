"""Hair part v2 (colour route), step 2: cut the hair out of the placed source by its texture colour.

Usage: blender -b <place .blend> -P cut_hair_by_color.py -- <out prefix> [out_d 0.0008] [deep 0.002] [front_y 0.005] [min_piece 40]
       [min_z 0.86] [ear_low 0.893] [keep_piece 0] [far_skin 0] [skin_v 0.45] [pink_h 0]
(hair_001: out_d 0.0008, deep 1.0 = nothing deleted for depth). Long hair (hair_009-013, past the shoulders):
min_z 0 (the chin cut would take the locks below it), ear_low 0 (no cut under the ear: side locks hang there),
keep_piece 300 (a ponytail or bun that is its own piece stays), far_skin 0.004 and skin_v 0.8 (their light, reddish
highlights pass for skin; their skin is near white, v 0.99 / s 0.15-0.2, the highlights v ~0.6 / s ~0.4: skin needs
v > skin_v, and a skin-coloured face above z 0.885 more than far_skin outside the face base is hair, except round
the ears; only crown faces nearer the scalp are repainted). With min_z under 0.86 a grey face (s < 0.2, the shirt)
is never hair, and nothing below z 0.86 is pushed (under the face base's neck its nearest point is the cut ring).
pink_h (hair_001: 0.035): a texel redder than hue pink_h (or past 0.95) with s > 0.25 is hair, never skin: the
light pink highlights on hair_001's crown tufts (h 0.01-0.03, s ~0.35) passed for skin (s < 0.42) and the tufts went
or were repainted dark, while Tripo's shaded skin round the ears and neck is oranger (h 0.05-0.07) and stays skin.
For a Tripo model whose hair, skin and neck are
painted apart (hair_001's regeneration): a face is skin / hair / dark by 5 texture samples.
- Warp first: Tripo's face is up to ~4 mm off the face base (forehead, cheeks), so each front skin point's move
  onto the base surface is spread to the vertices near it (inverse distance of the WARP_K nearest, full within
  WARP_NEAR, gone by WARP_FAR): bangs lying on Tripo's forehead lie on the base's.
- Hair: dark faces join where half their neighbours are hair; only above min_z; the largest piece. Hair under the
  ear beside the jaw goes (EAR_LOW); with a small deep, front faces wholly inside the face go too.
- Behind front_y the hair is pushed out of the face base to out_d; in front of it nothing is pushed or cut: a strand
  sunk into the face stays hidden behind the skin as on Tripo's own head. Pushing it crushed the strand (a black
  diamond by the eye) and cutting by distance took whole bangs away.
- The crown: Tripo paints the scalp inside the whorl in skin colour; skin faces above CROWN_Z stay hair and their
  texels are repainted in the hair's shadow tone (the image is packed into the .blend). The face area is below
  FACE_TOP: the crown above it is pushed like the back.
Writes <out prefix>.blend with Hair_001. The geometric route (fit_hair.py, scalp_mask.py) was for the first
hair_001, whose colours did not separate.
"""
import bpy, sys, bmesh, colorsys, numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
argv=sys.argv[sys.argv.index("--")+1:]; out=argv[0]; OUT_D=float(argv[1]) if len(argv)>1 else 0.0008; DEEP=float(argv[2]) if len(argv)>2 else 0.002; FRONT_Y=float(argv[3]) if len(argv)>3 else 0.005; MIN_PIECE=int(argv[4]) if len(argv)>4 else 40; MIN_Z=float(argv[5]) if len(argv)>5 else 0.86; EAR_LOW=float(argv[6]) if len(argv)>6 else 0.893; KEEP_PIECE=int(argv[7]) if len(argv)>7 else 0; PUSH_MIN_Z=0.86 if MIN_Z<0.86 else -9.0; FAR_SKIN=float(argv[8]) if len(argv)>8 else 0.0; SKIN_V=float(argv[9]) if len(argv)>9 else 0.45; PINK_H=float(argv[10]) if len(argv)>10 else 0.0; WARP_K=8; WARP_NEAR=0.008; WARP_FAR=0.025; CROWN_Z=0.975; FACE_TOP=0.965
src=bpy.data.objects["Src"]; base=[o for o in bpy.data.objects if o.name.startswith("Head_base")][0]
dg=bpy.context.evaluated_depsgraph_get(); bvh=BVHTree.FromObject(base,dg); bw=base.matrix_world; bwi=bw.inverted()
img=[i for i in bpy.data.images if i.size[0]>1000 and i.users and i.name not in [n.image.name for m in base.data.materials for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image]][0]
W,H=img.size; px=np.array(img.pixels[:]).reshape(H,W,4); print("tex",W,H)
bm=bmesh.new(); bm.from_mesh(src.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-6)
bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table(); uvl=bm.loops.layers.uv.active
def classify(f):
    uvs=[l[uvl].uv.copy() for l in f.loops]; c=sum(uvs,Vector((0,0)))/len(uvs); v_={"skin":0,"hair":0,"dark":0}
    for u in [c]+[(c+u)/2 for u in uvs]:
        r,g,b=px[min(H-1,int(u.y%1*H)),min(W-1,int(u.x%1*W)),:3]; h,s,v=colorsys.rgb_to_hsv(r,g,b)
        pink=PINK_H>0 and (h<PINK_H or h>0.95) and s>0.25
        v_["dark" if v<0.12 or (MIN_Z<0.86 and s<0.2) else ("skin" if not pink and ((s<0.42 and v>SKIN_V) or (h>0.048 and h<0.2 and v>SKIN_V)) else "hair")]+=1
    return max(v_,key=v_.get)
cls={f.index:classify(f) for f in bm.faces}
# warp: Tripo's face is up to ~4 mm off the face base (forehead, cheeks). Its front skin points each move onto
# the base surface; every vertex moves by the inverse-distance mean of its WARP_K nearest skin moves, in full
# within WARP_NEAR of the skin and fading out by WARP_FAR, so bangs lying on Tripo's forehead lie on the base's.
from mathutils.kdtree import KDTree
skin_v={v.index for f in bm.faces if cls[f.index]=="skin" for v in f.verts}
samples=[]
for i in skin_v:
    co=bm.verts[i].co
    if co.y<0.0 and co.z>0.87:
        q=bwi@co; loc,n,i_,d=bvh.find_nearest(q)
        if loc is not None: samples.append((co.copy(), bw@loc-co))
kd=KDTree(len(samples)); [kd.insert(c,i) for i,(c,_) in enumerate(samples)]; kd.balance()
moved=0
for v in bm.verts:
    near=kd.find_n(v.co,WARP_K)
    d0=near[0][2]
    w=1.0 if d0<WARP_NEAR else max(0.0,1.0-(d0-WARP_NEAR)/(WARP_FAR-WARP_NEAR))
    if w<=0: continue
    ws=[1.0/(d+1e-4) for _,_,d in near]; disp=sum((samples[i][1]*wi for (_,i,_),wi in zip(near,ws)),Vector())/sum(ws)
    v.co+=disp*w; moved+=1
print("warp samples",len(samples),"verts moved",moved)
zmin=MIN_Z  # under the chin: shirt / neck never hair (short hair; long hair passes a lower min_z)
hair={i for i,k in cls.items() if k=="hair" and bm.faces[i].calc_center_median().z>zmin}
# the crown: Tripo paints the scalp inside the whorl in skin colour; above CROWN_Z it stays hair (repainted below)
crown={i for i,k in cls.items() if k=="skin" and bm.faces[i].calc_center_median().z>CROWN_Z}
if FAR_SKIN>0:
    def _sd(f):
        q=bwi@f.calc_center_median(); loc,n,i_,d=bvh.find_nearest(q)
        return (q-loc).dot(n) if loc is not None else 1.0
    def _ear(c): return abs(c.x)>0.05 and 0.885<c.z<0.95 and -0.01<c.y<0.065
    far={i for i,k in cls.items() if k=="skin" and bm.faces[i].calc_center_median().z>0.885 and not _ear(bm.faces[i].calc_center_median()) and _sd(bm.faces[i])>FAR_SKIN}
    crown-=far; hair|=far; print("far skin faces (highlights) kept as hair",len(far))
hair|=crown; print("crown skin faces kept",len(crown))
# dark faces mostly surrounded by hair (strand shading lines) join; repeat twice
for _ in range(2):
    add=set()
    for i,k in cls.items():
        if k!="dark" or i in hair: continue
        nb=[g.index for e in bm.faces[i].edges for g in e.link_faces if g.index!=i]
        if nb and sum(n in hair for n in nb)/len(nb)>=0.5: add.add(i)
    hair|=add
# enclosed skin specks (<=6 faces) inside hair join
seen=set()
for i in list(cls):
    if i in hair or i in seen: continue
    st=[i]; seen.add(i); comp=[]; border_ok=True
    while st and len(comp)<=6:
        a=st.pop(); comp.append(a)
        for e in bm.faces[a].edges:
            for g in e.link_faces:
                if g.index not in hair and g.index not in seen: seen.add(g.index); st.append(g.index)
    if len(comp)<=6 and not st: hair|=set(comp)
# largest component
seen=set(); comps=[]
for i in hair:
    if i in seen: continue
    st=[i]; seen.add(i); c=[]
    while st:
        a=st.pop(); c.append(a)
        for e in bm.faces[a].edges:
            for g in e.link_faces:
                if g.index in hair and g.index not in seen: seen.add(g.index); st.append(g.index)
    comps.append(c)
comps.sort(key=len,reverse=True); print("comps",[len(c) for c in comps[:8]])
keep=set(comps[0])|{i for c in comps[1:] if KEEP_PIECE and len(c)>=KEEP_PIECE for i in c}
# repaint the kept crown faces' texels in the hair's shadow tone (the median of the darker half of the hair)
uvl=bm.loops.layers.uv.active
hs=[]
for i in list(keep)[::7]:
    if cls[i]!="hair": continue
    uvs=[l[uvl].uv for l in bm.faces[i].loops]; c=sum(uvs,Vector((0,0)))/len(uvs)
    hs.append(px[min(H-1,int(c.y%1*H)),min(W-1,int(c.x%1*W)),:3])
hs=np.array(hs); lum=hs.max(1); scalp_rgb=np.median(hs[lum<np.median(lum)],0); print("scalp colour",scalp_rgb.round(3))
painted=0
for i in crown & keep:
    uvs=[(l[uvl].uv.x*W, l[uvl].uv.y*H) for l in bm.faces[i].loops]
    for t in range(1,len(uvs)-1):
        (ax,ay),(bx,by),(cx,cy)=uvs[0],uvs[t],uvs[t+1]
        x0,x1=int(max(0,min(ax,bx,cx)-2)),int(min(W-1,max(ax,bx,cx)+2)); y0,y1=int(max(0,min(ay,by,cy)-2)),int(min(H-1,max(ay,by,cy)+2))
        if x1<x0 or y1<y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1)+0.5,np.arange(y0,y1+1)+0.5)
        den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
        if abs(den)<1e-9: continue
        w0=((by-cy)*(X-cx)+(cx-bx)*(Y-cy))/den; w1=((cy-ay)*(X-cx)+(ax-cx)*(Y-cy))/den; w2=1-w0-w1
        m=(w0>-0.15)&(w1>-0.15)&(w2>-0.15)   # a little past the edges (texture filtering)
        px[y0:y1+1,x0:x1+1,:3][m]=scalp_rgb; painted+=int(m.sum())
img.pixels.foreach_set(px.astype(np.float32).ravel()); img.pack(); print("crown texels repainted",painted)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if f.index not in keep],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# in front of the ear (y < FRONT_Y) a strand sunk deeper than DEEP into the face base is cut where it goes in:
# pushing it out would crush it flat onto the face (its dark inner side then shows). Then the largest piece.
def sdist(co):
    q=bwi@co; loc,n,i_,d=bvh.find_nearest(q)
    return (q-loc).dot(n) if loc is not None else 1.0
vsd={v.index:sdist(v.co) for v in bm.verts}
def drop(f):
    c=f.calc_center_median(); m=min(vsd[v.index] for v in f.verts)
    if c.y<FRONT_Y and c.z<FACE_TOP and max(vsd[v.index] for v in f.verts)<-DEEP: return True  # wholly inside the face (hidden tips)
    if c.z<EAR_LOW and abs(c.x)>0.025 and -0.02<c.y<0.045: return True  # under the ear, beside the jaw
    return False
deep=[f for f in bm.faces if drop(f)]
print("deep front faces cut",len(deep))
bmesh.ops.delete(bm,geom=deep,context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bm.faces.ensure_lookup_table()
seen=set(); comps=[]
for f in bm.faces:
    if f.index in seen: continue
    st=[f]; seen.add(f.index); c=[]
    while st:
        a_=st.pop(); c.append(a_)
        for e in a_.edges:
            for g in e.link_faces:
                if g.index not in seen: seen.add(g.index); st.append(g)
    comps.append(c)
comps.sort(key=len,reverse=True); print("pieces after cut",[len(c) for c in comps[:6]])
bmesh.ops.delete(bm,geom=[f for c in comps[1:] if len(c)<MIN_PIECE for f in c],context='FACES')
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
# signed distance to the face base; push inside verts out to OUT_D
inside=0; depths=[]
for v in bm.verts:
    q=bwi@v.co; loc,n,i_,d=bvh.find_nearest(q)
    if loc is None: continue
    sd=(q-loc).dot(n); depths.append(sd)
    # in front of the ear nothing is pushed: a strand sunk into the face stays hidden behind its skin, as on
    # Tripo's own head (pushing crushes it and shows its dark inner side)
    if sd<OUT_D and v.co.z>PUSH_MIN_Z and (v.co.y>=FRONT_Y or v.co.z>=FACE_TOP): v.co=bw@(loc+n*OUT_D); inside+=1
d=np.array(depths); print("verts",len(bm.verts),"pushed",inside,"sd pct 5/25/50",np.percentile(d,[5,25,50]))
bm.to_mesh(src.data); src.data.update(); src.name="Hair_001"
bpy.ops.wm.save_as_mainfile(filepath=out+".blend")
print("faces",len(src.data.polygons))
