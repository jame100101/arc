extends SceneTree
const Upper = preload("res://scripts/game/armor_upper_visual.gd")
func _initialize():
 var source=load("res://assets/characters/ubc_male/ubc_male.scn").instantiate()
 var sk=source.get_node("Armature/Skeleton3D")
 for slot in ["helmet","glove_l","glove_r"]:
  var parts=Upper.parts(slot)
  var all:AABB
  var initialized=false
  var triangles=0
  var meshes=0
  for bone in parts:
   assert(sk.find_bone(bone)>=0)
   assert(parts[bone].get_parent()==null)
   for node in parts[bone].find_children("*","MeshInstance3D",true,false):
    var box=node.transform*node.get_aabb()
    all=all.merge(box) if initialized else box
    initialized=true
    meshes+=1
    for s in node.mesh.get_surface_count(): triangles+=node.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX].size()/3
   parts[bone].free()
  print("PART|",slot,"|bones=",parts.keys(),"|bounds=",all,"|meshes=",meshes,"|vertices/3=",triangles)
 source.free()
 quit()
