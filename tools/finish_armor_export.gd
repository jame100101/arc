extends SceneTree
func _initialize(): run.call_deferred()
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func xf(t:Transform3D)->Array:return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func gather(node:Node3D,t:Transform3D,bone:int,label:String,result:Array):
 t=t*node.transform
 if node is MeshInstance3D and node.mesh:
  var v:Array=[]
  for p in node.mesh.get_faces():v.append(vec(t*p))
  result.append({"label":label,"bone":bone,"vertices":v,"mesh_name":str(node.name),"part_child_index":node.get_index()})
 for child in node.get_children():
  if child is Node3D:gather(child,t,bone,label,result)
func run():
 var model:=CharacterAnimator.new();root.add_child(model);model.set_process(false);model.anim_tree.active=false
 var armor:Array=[];var rest:Array=[]
 for i in model.skeleton.get_bone_count():rest.append(xf(model.skeleton.get_bone_global_rest(i)))
 for slot in ArmorCatalog.SLOTS:
  var parts:=ArmorVisual.slot_parts(slot)
  for bone in parts:
   var i:=model.skeleton.find_bone(bone);gather(parts[bone],model.skeleton.get_bone_global_rest(i).affine_inverse(),i,slot+":"+bone,armor);parts[bone].free()
 var out:="/tmp/finish_armor.json"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 var f:=FileAccess.open(out,FileAccess.WRITE);f.store_string(JSON.stringify({"armor":armor,"rest":rest}));f.close();print("ARMOR_EXPORT|",out);quit()
