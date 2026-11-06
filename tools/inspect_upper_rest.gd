extends SceneTree
func _initialize(): run.call_deferred()
func run():
 var scene=load("res://assets/characters/ubc_male/ubc_male.scn").instantiate()
 root.add_child(scene)
 scene.print_tree_pretty()
 var sk=scene.find_child("*Skeleton*",true,false) as Skeleton3D
 if sk==null:
  for node in scene.find_children("*","Skeleton3D",true,false): sk=node
 for i in sk.get_bone_count():
  if true:
   print("BONE|",i,"|",sk.get_bone_name(i),"|",sk.get_bone_global_rest(i))
 for node in scene.find_children("*","MeshInstance3D",true,false):
  print("MESH|",node.name,"|",node.transform,"|",node.get_aabb())
  var mesh=node.mesh
  for s in mesh.get_surface_count():
   var a=mesh.surface_get_arrays(s)
   var v=a[Mesh.ARRAY_VERTEX]
   var regions={}
   for p in v:
    var reg="head_"+str(int((p.y-1.62)*100/3)) if p.y>1.62 else ("hand_l_"+str(int((p.x-.55)*100/3)) if p.x>.55 else "other")
    if not regions.has(reg): regions[reg]=AABB(p,Vector3.ZERO)
    else: regions[reg]=regions[reg].expand(p)
   print("BOUNDS|",regions)
 var library=load("res://assets/animations/ual_clips.res") as AnimationLibrary
 print("ANIMS|",library.get_animation_list())
 quit()
