import bpy,json
from pathlib import Path
ROOT=Path(__file__).resolve().parent
# Convert and bake the study into one rigid mesh per original target bone.
groups={}
for o in list(bpy.data.objects):
 if not o.get('target_bone'):continue
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
 bpy.ops.object.convert(target='MESH');o=bpy.context.object
 bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
 groups.setdefault(o['target_bone'],[]).append(o)
for name,objs in groups.items():
 bpy.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0];bpy.ops.object.join();bpy.context.object.name='Shell_'+name
bpy.ops.object.select_all(action='DESELECT')
for o in bpy.data.objects:
 if o.name.startswith('Shell_'):o.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(ROOT/'original-endoskeleton.glb'),export_format='GLB',use_selection=True,export_animations=False,export_extras=True)
(ROOT/'export-receipt.json').write_text(json.dumps({'mesh_groups':len(groups),'target_bones':list(groups),'source':'original editable Blender study','no_new_skeleton':True},indent=2))
