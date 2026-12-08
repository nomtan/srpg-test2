"""Hair part v2 (colour route), step 1: place a Tripo head-with-hair on the face base by the ear.

Usage: blender -b -P place_hair.py -- <tripo model.glb> <face base model.glb> <out prefix> <scale> <sx,sy,sz>
p' = scale * (p - source_ear) + target_ear (target_ear: the face base's ear centre). The source must already
face -Y (glTF from Tripo Studio does). hair_001: scale 0.2257 (face base ear width 0.058 / Tripo 0.257),
source ear 0,0.06,0.49. Writes <out prefix>.blend (face base + "Src") and front / side renders of each alone
(<out prefix>_{base,src}_{f,s}.png) to compare the outline.
"""
import bpy, sys, bmesh, colorsys, numpy as np, math
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
argv=sys.argv[sys.argv.index("--")+1:]; src,base_path,out=argv[0],argv[1],argv[2]
SC=float(argv[3]); T=Vector(map(float,argv[4].split(","))); B=Vector((0,0.036,0.918))
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=base_path)
for o in list(bpy.data.objects):
    if o.type=="MESH" and len(o.data.vertices)<100: bpy.data.objects.remove(o)
base=[o for o in bpy.data.objects if o.type=="MESH"][0]
before=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=src)
src_o=[o for o in bpy.data.objects if o not in before and o.type=="MESH"][0]
M=Matrix.Translation(B)@Matrix.Scale(SC,4)@Matrix.Translation(-T)
src_o.data.transform(M@src_o.matrix_world); src_o.matrix_world=Matrix.Identity(4)
src_o.name="Src"
bpy.ops.wm.save_as_mainfile(filepath=out+".blend")
sc=bpy.context.scene; sc.render.resolution_x=sc.render.resolution_y=500
w=bpy.data.worlds.new("w"); sc.world=w; w.use_nodes=True; w.node_tree.nodes["Background"].inputs[0].default_value=(0.25,0.27,0.3,1); w.node_tree.nodes["Background"].inputs[1].default_value=2.5
cam=bpy.data.objects.new("cam",bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera=cam
cam.data.type='ORTHO'; cam.data.ortho_scale=0.2; ctr=Vector((0,0.01,0.925))
for show in ("base","src"):
    base.hide_render = show!="base"; src_o.hide_render = show!="src"
    for name,d in [("f",(0,-1,0)),("s",(1,0,0))]:
        d=Vector(d); cam.location=ctr+d; cam.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=f"{out}_{show}_{name}.png"; bpy.ops.render.render(write_still=True)
