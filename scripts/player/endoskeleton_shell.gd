extends Node3D
## Original exposed humanoid mechanical shell. Read-only use of original rig.
## Rigid shell meshes are batched by existing bone; no new animation authority.
var sk:Skeleton3D
var parts:Array[Dictionary]=[]
var hidden_source_count:=0
func setup(skeleton:Skeleton3D) -> void:
 sk=skeleton
 var shell:Node3D=load('res://assets/characters/original_endoskeleton/original-endoskeleton.glb').instantiate()
 add_child(shell)
 for n in shell.find_children('*','MeshInstance3D',true,false):
  # Instance-local satin finish; imported source and rollback remain intact.
  for surface in n.mesh.get_surface_count():
   var source=n.get_active_material(surface)
   if source is StandardMaterial3D:
    var satin:StandardMaterial3D=source.duplicate()
    satin.roughness=maxf(satin.roughness,0.50)
    satin.metallic=minf(satin.metallic,0.75)
    satin.metallic_specular=0.30
    n.set_surface_override_material(surface,satin)
  var bone_name:String=String(n.name).trim_prefix('Shell_')
  var idx:=sk.find_bone(bone_name)
  assert(idx>=0,'Original mechanical shell missing bone '+bone_name)
  if idx<0:continue
  # Imported geometry is baked in the original rest frame, not bone-local.
  var initial:Transform3D=global_transform.affine_inverse()*n.global_transform
  parts.append({'node':n,'bone':idx,'local':sk.get_bone_global_rest(idx).affine_inverse()*initial})
 for n in sk.find_children('*','MeshInstance3D',true,false):
  if n.skin!=null:n.visible=false;hidden_source_count+=1
 sk.skeleton_updated.connect(sync)
 sync()
func sync() -> void:
 # Skeleton signals may arrive while the scene is being detached or freed.
 if not is_inside_tree() or not is_instance_valid(sk) or not sk.is_inside_tree():return
 for p in parts:
  if not is_instance_valid(p.node) or not p.node.is_inside_tree():continue
  p.node.global_transform=sk.global_transform*sk.get_bone_global_pose(p.bone)*p.local
