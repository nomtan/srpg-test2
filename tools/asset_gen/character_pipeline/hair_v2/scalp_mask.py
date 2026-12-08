"""Hair part v2, step 3: the scalp mask. Paints, in the face base's UV (shared by the male and female face
bases), where the hair covers the scalp: a face-base texel is scalp when the hair lies over it (a ray along
its normal meets the hair within RAY) and either faces the sides / back (normal y > SIDE_NY: sideburns,
nape) or Tripo's own head is painted in hair colour there (nearest point; the front).
Also on the sides / back, skin under the eaves (a ray tilted up from the normal, EAVES_TILT, meets the hair
within eaves: the strand tips at the temples, the back hair over the nape) whose gaps would show skin; the
side / back paint then reaches hairline past the covered texels. The forehead under the bangs stays skin
(Tripo paints it skin). The face base's ear (the ear_pointed vertices grown ear_rings edge rings) is left out.
Specks are dropped, the gutters padded and the edge softened (two 3x3 box passes). hair_001:
  scalp_mask.py -- model.fbx <out> 1024 "" 0.005 3 0.015

Usage: blender -b <fit .blend> -P scalp_mask.py -- <tripo model.fbx> <out dir> [res 1024] [preview prefix] [hairline 0.008] [ear rings 3] [eaves 0.02]
Writes <out dir>/scalp_mask.png (R = scalp) and prints SCALP_COLOR r g b (median Tripo scalp colour).
"""
import bpy, sys, math, colorsys, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
argv=sys.argv[sys.argv.index("--")+1:]
src, outdir = argv[0], argv[1]; RES=int(argv[2]) if len(argv)>2 else 1024; preview=argv[3] if len(argv)>3 else ""
S=0.219; T_EAR=Vector((0,0.0,0.43)); B_EAR=Vector((0,0.036,0.918)); RAY=0.03; NEAR=0.008; EXTEND=0.003; SIDE_NY=-0.45; HAIRLINE=float(argv[4]) if len(argv)>4 else 0.008; EAR_RINGS=int(argv[5]) if len(argv)>5 else 3; EAVES=float(argv[6]) if len(argv)>6 else 0.02; EAVES_TILT=(0.5,1.0)
base=[o for o in bpy.data.objects if o.name.startswith("Head_base")][0]; hair=bpy.data.objects["Hair_001"]
dg=bpy.context.evaluated_depsgraph_get()
bw=base.matrix_world
hair_bvh=BVHTree.FromObject(hair, dg)  # hair has identity world matrix
bpy.ops.import_scene.fbx(filepath=src)
tri=[o for o in bpy.data.objects if o.type=="MESH" and o not in (base,hair) and len(o.data.vertices)>100][0]
M=Matrix.Translation(B_EAR)@Matrix.Scale(S,4)@Matrix.Translation(-T_EAR)@Matrix.Rotation(-math.pi/2,4,'Z')
tri.data.transform(M@tri.matrix_world); tri.matrix_world=Matrix.Identity(4)
tme=tri.data; tme.calc_loop_triangles()
tri_bvh=BVHTree.FromObject(tri, bpy.context.evaluated_depsgraph_get())
timg=[i for i in bpy.data.images if i.size[0]>1000 and i.name!=base.data.materials[0].name][0]
TW,TH=timg.size; tpx=np.array(timg.pixels[:]).reshape(TH,TW,4)
tuv=tme.uv_layers.active.data
def tripo_color(p):
    loc,n,fi,d=tri_bvh.find_nearest(p)
    if loc is None or d>NEAR: return None
    poly=tme.polygons[fi]; vs=[tme.vertices[i].co for i in poly.vertices]; ls=list(poly.loop_indices)
    # barycentric on the (triangle) face
    a,b,c=vs[0],vs[1],vs[2]; v0,v1,v2=b-a,c-a,loc-a
    d00,d01,d11,d20,d21=v0.dot(v0),v0.dot(v1),v1.dot(v1),v2.dot(v0),v2.dot(v1); den=d00*d11-d01*d01 or 1e-12
    w1=(d11*d20-d01*d21)/den; w2=(d00*d21-d01*d20)/den; w0=1-w1-w2
    uv=tuv[ls[0]].uv*w0+tuv[ls[1]].uv*w1+tuv[ls[2]].uv*w2
    return tpx[min(TH-1,max(0,int(uv.y%1*TH))),min(TW-1,max(0,int(uv.x%1*TW))),:3]
# the face base's ear (ear_pointed moves it)
kb=base.data.shape_keys.key_blocks
ear={i for i in range(len(kb["Basis"].data)) if (kb["ear_pointed"].data[i].co-kb["Basis"].data[i].co).length>1e-4}
bme=base.data; bme.calc_loop_triangles(); buv=bme.uv_layers.active.data
# the whole ear: the moved verts grown EAR_RINGS edge rings (concha, lobe); the hairline never paints it
adj={}
for e in bme.edges:
    a_,b_=e.vertices; adj.setdefault(a_,[]).append(b_); adj.setdefault(b_,[]).append(a_)
ear_all=set(ear); ring=set(ear)
for _ in range(EAR_RINGS):
    ring={j for i in ring for j in adj.get(i,()) if j not in ear_all}; ear_all|=ring
co=[bw@kb["Basis"].data[i].co for i in range(len(bme.vertices))]
nm=[(bw.to_3x3()@bme.vertices[i].normal).normalized() for i in range(len(bme.vertices))]
mask=np.zeros((RES,RES),np.float32); seen=np.zeros((RES,RES),bool); pts={}; allp={}; colors=[]; eaves=0
UP=Vector((0,0,1))
for lt in bme.loop_triangles:
    if lt.material_index!=0 or set(lt.vertices)&ear: continue
    uvs=[buv[l].uv.copy() for l in lt.loops]
    xs=[u.x*RES for u in uvs]; ys=[(1-u.y)*RES for u in uvs]   # row from the top (glTF / Godot UV)
    x0,x1=int(max(0,math.floor(min(xs)))),int(min(RES-1,math.ceil(max(xs)))); y0,y1=int(max(0,math.floor(min(ys)))),int(min(RES-1,math.ceil(max(ys))))
    (ax,ay),(bx,by),(cx,cy)=zip(xs,ys)
    den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
    if abs(den)<1e-9: continue
    for y in range(y0,y1+1):
        for x in range(x0,x1+1):
            if seen[y,x]: continue
            px,py=x+0.5,y+0.5
            w0=((by-cy)*(px-cx)+(cx-bx)*(py-cy))/den; w1=((cy-ay)*(px-cx)+(ax-cx)*(py-cy))/den; w2=1-w0-w1
            if min(w0,w1,w2)<-0.02: continue
            seen[y,x]=True
            i0,i1,i2=lt.vertices
            p=co[i0]*w0+co[i1]*w1+co[i2]*w2; n=(nm[i0]*w0+nm[i1]*w1+nm[i2]*w2).normalized()
            if not (set(lt.vertices)&ear_all): allp[(y,x)]=(p,n)
            hit=hair_bvh.ray_cast(p+n*0.0003,n,RAY)[0]
            if hit is None and n.y > SIDE_NY and not (set(lt.vertices)&ear_all):
                # under the eaves: hair hanging over the skin (strand tips at the temples, the back hair over the
                # nape) is met by a ray tilted up from the normal; the gaps between the tips show this skin
                for k in EAVES_TILT:
                    d=(n+UP*k).normalized()
                    if hair_bvh.ray_cast(p+n*0.0003,d,EAVES)[0] is not None: hit=True; eaves+=1; break
            if hit is None: continue
            pts[(y,x)]=p
            # the sides and back (normal not facing the front): any skin the hair lies over (sideburns, nape)
            if n.y > SIDE_NY:
                mask[y,x]=1
                continue
            c=tripo_color(p)
            if c is None: continue
            h,s,v=colorsys.rgb_to_hsv(*c)
            skin = s<0.32 and v>0.62
            if not skin and v<0.75:
                mask[y,x]=1; colors.append(c)
# drop specks: scalp texels with fewer than 3 scalp neighbours (of 8)
nb=sum(np.roll(np.roll(mask,dy,0),dx,1) for dy in (-1,0,1) for dx in (-1,0,1))-mask
mask[(mask>0)&(nb<3)]=0
# the hairline: on the sides and back the paint reaches HAIRLINE past the hair (sideburns, nape); covered
# texels in the front only EXTEND
on=[pts[k] for k in pts if mask[k]>0]
kd=KDTree(len(on)); [kd.insert(p,i) for i,p in enumerate(on)]; kd.balance()
ext=0
for k,(p,n) in allp.items():
    if mask[k]>0: continue
    reach = HAIRLINE if n.y > SIDE_NY else (EXTEND if k in pts else 0)
    if reach and kd.find(p)[2] < reach: mask[k]=1; ext+=1
def pad_gutters(mask, steps):
    # pad into the UV gutters so filtering (and the softening) does not pull skin in at island edges
    for _ in range(steps):
        m=mask.copy(); pad=np.zeros_like(m)
        for dy,dx in ((1,0),(-1,0),(0,1),(0,-1)): pad=np.maximum(pad,np.roll(np.roll(m,dy,0),dx,1))
        mask=np.where(seen,mask,np.maximum(mask,pad))
    return mask
mask=pad_gutters(mask,3)
# soften the edge: two 3x3 box passes inside the islands
for _ in range(2):
    m=sum(np.roll(np.roll(mask,dy,0),dx,1) for dy in (-1,0,1) for dx in (-1,0,1))/9.0
    mask=np.where(seen,m,mask)
mask=pad_gutters(mask,3)
med=np.median(np.array(colors),0) if colors else np.array([0.2,0.12,0.08])
print("texels",int(seen.sum()),"covered",len(pts),"eaves",eaves,"scalp",int((mask[seen]>0).sum()),"extended",ext)
print("SCALP_COLOR %.4f %.4f %.4f"%tuple(med))
import os; os.makedirs(outdir,exist_ok=True)
img=bpy.data.images.new("scalp_mask",RES,RES,alpha=False)
rgba=np.zeros((RES,RES,4),np.float32); rgba[...,0]=rgba[...,1]=rgba[...,2]=mask; rgba[...,3]=1
img.pixels[:]=rgba[::-1].ravel()   # Blender pixels start at the bottom row
img.filepath_raw=os.path.join(outdir,"scalp_mask.png"); img.file_format='PNG'; img.save()
if preview:
    # paint the face base texture with the mask for a look in Blender
    bimg=[n.image for n in base.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE' and n.image][0]
    W,H=bimg.size; bp=np.array(bimg.pixels[:]).reshape(H,W,4)
    ys=(np.arange(H)*RES//H); xs=(np.arange(W)*RES//W)
    m=mask[ys][:,xs][::-1]
    bp[...,:3]=bp[...,:3]*(1-m[...,None])+med*m[...,None]; bimg.pixels[:]=bp.ravel(); bimg.pack()
    bpy.data.objects.remove(tri)
    bpy.ops.wm.save_as_mainfile(filepath=preview+".blend")
