"""Hair part v2, last step: (decimate), skin to the head bone and export with its shape keys (the contour keys) (texture at most 2048, JPEG 92).

Usage: blender -b <fit / cut .blend> -P finalize_hair.py -- <out dir> <decimate ratio, 1 = keep> 0 [hair id, default hair_001]
(third argument 1 = save a preview .blend instead of exporting; the id names the material, texture and mesh).
"""
import bpy, sys, os, json, hashlib
argv=sys.argv[sys.argv.index("--")+1:]; outdir, ratio, preview = argv[0], float(argv[1]), argv[2]; HID=argv[3] if len(argv)>3 else "hair_001"; HNAME=HID.capitalize()
hair=bpy.data.objects["Hair_001"]; arm=[o for o in bpy.data.objects if o.type=="ARMATURE"][0]
base=[o for o in bpy.data.objects if o.name.startswith("Head_base")][0]
# decimate (collapse, keeps UV seams)
bpy.context.view_layer.objects.active=hair
if ratio<1.0:
    m=hair.modifiers.new("dec","DECIMATE"); m.ratio=ratio; m.use_collapse_triangulate=True
    bpy.ops.object.modifier_apply(modifier="dec")
print("decimated faces",len(hair.data.polygons),"verts",len(hair.data.vertices))
# material / texture naming; the texture at 2048 at most (the highlights blur at 1024)
mat=hair.data.materials[0]; mat.name=HNAME
for n in mat.node_tree.nodes:
    if n.type=="TEX_IMAGE" and n.image:
        img=n.image; img.name=HID+"_basecolor"
        if img.size[0]>2048: img.scale(2048,2048)
# skin: all to head bone
hair.vertex_groups.clear(); g=hair.vertex_groups.new(name="head"); g.add(range(len(hair.data.vertices)),1.0,'REPLACE')
hair.parent=arm; hair.matrix_parent_inverse=arm.matrix_world.inverted()
mod=hair.modifiers.new("Armature","ARMATURE"); mod.object=arm
hair.data.name=HNAME
if preview=="1":
    bpy.ops.wm.save_as_mainfile(filepath=outdir+"/preview_dec.blend"); sys.exit(0)
os.makedirs(outdir,exist_ok=True)
for o in bpy.context.view_layer.objects: o.select_set(o in (hair,arm))
bpy.ops.export_scene.gltf(filepath=outdir+"/model.glb", use_selection=True, export_format='GLB',
    export_image_format='JPEG', export_jpeg_quality=92, export_skins=True, export_animations=False, export_morph=True, export_morph_normal=False, export_yup=True)
print("exported")
