"""Hair part v2: the face contour shape keys on the hair, so it follows the face base's face_length / face_width /
jaw_angle keys (character_assembler_v2.gd sets the same weights on the hair).

Usage: blender -b <cut .blend> -P hair_contour_keys.py -- <out .blend> [k 8]
Each hair vertex moves by the inverse-distance-squared mean of the key's move at its K nearest face-base vertices
(at the Basis), so a strand moves with the scalp under it.
"""
import bpy, sys
from mathutils import Vector
from mathutils.kdtree import KDTree
argv=sys.argv[sys.argv.index("--")+1:]; out=argv[0]; K=int(argv[1]) if len(argv)>1 else 8
KEYS=["face_length_pos","face_length_neg","face_width_pos","face_width_neg","jaw_angle_pos","jaw_angle_neg"]
hair=bpy.data.objects["Hair_001"]; base=[o for o in bpy.data.objects if o.name.startswith("Head_base")][0]
kb=base.data.shape_keys.key_blocks; bw=base.matrix_world; b3=bw.to_3x3()
basis=[bw@kb["Basis"].data[i].co for i in range(len(kb["Basis"].data))]
kd=KDTree(len(basis)); [kd.insert(c,i) for i,c in enumerate(basis)]; kd.balance()
hw=hair.matrix_world; hwi=hw.inverted(); h3i=hwi.to_3x3()
if hair.data.shape_keys is None: hair.shape_key_add(name="Basis")
near=[]
for v in hair.data.vertices:
    p=hw@v.co; ns=kd.find_n(p,K); ws=[1.0/(d*d+1e-6) for _,_,d in ns]; t=sum(ws)
    near.append([(i,w/t) for (_,i,_),w in zip(ns,ws)])
for key in KEYS:
    blk=kb[key]; delta=[b3@(blk.data[i].co-kb["Basis"].data[i].co) for i in range(len(basis))]
    sk=hair.shape_key_add(name=key, from_mix=False); mx=0.0
    for v,nb in zip(hair.data.vertices,near):
        d=sum((delta[i]*w for i,w in nb),Vector()); sk.data[v.index].co=v.co+h3i@d; mx=max(mx,d.length)
    print("key",key,"max move %.4f"%mx)
bpy.ops.wm.save_as_mainfile(filepath=out)
