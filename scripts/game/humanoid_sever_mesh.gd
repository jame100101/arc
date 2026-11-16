class_name HumanoidSeverMesh
extends RefCounted
## White mannequin separation. Every original triangle is kept on exactly
## one side; only the selected connected limb subtree becomes a fragment.
## No blood, substituted primitive limb, or whole-character disappearing trick.

static func _descendants(sk: Skeleton3D,root_bone: int) -> Array[int]:
 var result: Array[int]=[root_bone]
 var cursor:=0
 while cursor<result.size():
  for child in sk.get_bone_children(result[cursor]):result.append(child)
  cursor+=1
 return result

static func _posed(sk: Skeleton3D,skin: Skin,arrays: Array,index: int) -> Dictionary:
 var vertex:Vector3=arrays[Mesh.ARRAY_VERTEX][index]
 var normal:Vector3=arrays[Mesh.ARRAY_NORMAL][index]
 var count:int=arrays[Mesh.ARRAY_BONES].size()/arrays[Mesh.ARRAY_VERTEX].size()
 var position:=Vector3.ZERO;var direction:=Vector3.ZERO
 for j in count:
  var weight:float=arrays[Mesh.ARRAY_WEIGHTS][index*count+j]
  if weight<=0.0:continue
  var bind:int=arrays[Mesh.ARRAY_BONES][index*count+j]
  var bone:=skin.get_bind_bone(bind)
  if skin.get_bind_name(bind)!=&"":bone=sk.find_bone(skin.get_bind_name(bind))
  var xf:=sk.get_bone_global_pose(bone)*skin.get_bind_pose(bind)
  position+=(xf*vertex)*weight;direction+=(xf.basis*normal)*weight
 return {"position":position,"normal":direction.normalized()}

static func _selected_weight(sk: Skeleton3D,skin: Skin,arrays: Array,index: int,removed: Array[int]) -> float:
 var count:int=arrays[Mesh.ARRAY_BONES].size()/arrays[Mesh.ARRAY_VERTEX].size()
 var result:=0.0
 for j in count:
  var bind:int=arrays[Mesh.ARRAY_BONES][index*count+j]
  var bone:=skin.get_bind_bone(bind)
  if skin.get_bind_name(bind)!=&"":bone=sk.find_bone(skin.get_bind_name(bind))
  if removed.has(bone):result+=float(arrays[Mesh.ARRAY_WEIGHTS][index*count+j])
 return result

static func _key(v: Vector3) -> String:
 return "%d,%d,%d"%[roundi(v.x*100000),roundi(v.y*100000),roundi(v.z*100000)]

static func detach(sk: Skeleton3D,region: String,parent: Node3D,impulse: Vector3) -> Dictionary:
 var cut:=sk.find_bone(region)
 if cut<0:return {}
 var removed:=_descendants(sk,cut)
 var source_meshes: Array[MeshInstance3D]=[]
 for node in sk.find_children("*","MeshInstance3D",true,false):
  if node.skin!=null and node.visible:source_meshes.append(node)
 var segments: Array=[];var seam_edges: Array=[]
 var source_triangles:=0;var detached_triangles:=0;var retained_triangles:=0
 var center:=Vector3.ZERO;var center_count:=0
 for original in source_meshes:
  var surfaces: Array=[]
  for surface in original.mesh.get_surface_count():
   var arrays:=original.mesh.surface_get_arrays(surface)
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
   var kept:=PackedInt32Array();var detached:=PackedInt32Array();var edges: Dictionary={}
   var posed: Dictionary={};var selected: Dictionary={}
   for vertex in arrays[Mesh.ARRAY_VERTEX].size():
    selected[vertex]=_selected_weight(sk,original.skin,arrays,vertex,removed)
   for t in range(0,indices.size(),3):
    var tri:=[indices[t],indices[t+1],indices[t+2]]
    var pick:bool=float(selected[tri[0]])+float(selected[tri[1]])+float(selected[tri[2]])>=1.5
    source_triangles+=1
    if pick:detached_triangles+=1;detached.append_array(PackedInt32Array(tri))
    else:retained_triangles+=1;kept.append_array(PackedInt32Array(tri))
    for e in 3:
     var a:int=tri[e];var b:int=tri[(e+1)%3]
     var ka:=_key(arrays[Mesh.ARRAY_VERTEX][a]);var kb:=_key(arrays[Mesh.ARRAY_VERTEX][b])
     var edge_key:=ka+"|"+kb if ka<kb else kb+"|"+ka
     if not edges.has(edge_key):edges[edge_key]={"a":a,"b":b,"selected":false,"kept":false}
     if pick:edges[edge_key].selected=true
     else:edges[edge_key].kept=true
   for vertex in detached:
    if not posed.has(vertex):
     posed[vertex]=_posed(sk,original.skin,arrays,vertex);center+=posed[vertex].position;center_count+=1
   for edge in edges.values():
    if edge.selected and edge.kept:
     for vertex in [edge.a,edge.b]:
      if not posed.has(vertex):posed[vertex]=_posed(sk,original.skin,arrays,vertex)
     seam_edges.append([posed[edge.a].position,posed[edge.b].position])
   surfaces.append({"arrays":arrays,"kept":kept,"detached":detached,"posed":posed,"material":original.mesh.surface_get_material(surface)})
  segments.append({"original":original,"surfaces":surfaces})
 if center_count==0:return {}
 center/=float(center_count)
 var fragment:=RigidBody3D.new();fragment.name="Detached_"+region;fragment.mass=3.0 if region.contains("arm") else 7.0
 fragment.collision_layer=16;fragment.collision_mask=3;fragment.linear_damp=0.5;fragment.angular_damp=0.8
 fragment.continuous_cd=true
 parent.add_child(fragment);fragment.global_transform=sk.global_transform*Transform3D(Basis.IDENTITY,center)
 var created: Array[Node]=[];var hidden: Array[MeshInstance3D]=[]
 for segment in segments:
  var original:MeshInstance3D=segment.original
  var has_detached:=false
  for surface in segment.surfaces:has_detached=has_detached or not surface.detached.is_empty()
  if not has_detached:continue
  var retained_mesh:=ArrayMesh.new();var fragment_mesh:=ArrayMesh.new()
  for surface in segment.surfaces:
   if not surface.kept.is_empty():
    var arrays:Array=surface.arrays.duplicate();arrays[Mesh.ARRAY_INDEX]=surface.kept
    retained_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    retained_mesh.surface_set_material(retained_mesh.get_surface_count()-1,surface.material)
   if not surface.detached.is_empty():
    var verts:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array();var mapped: Dictionary={}
    for old_index in surface.detached:
     if not mapped.has(old_index):
      mapped[old_index]=verts.size();verts.append(surface.posed[old_index].position-center);normals.append(surface.posed[old_index].normal)
      if surface.arrays[Mesh.ARRAY_TEX_UV]!=null:uv.append(surface.arrays[Mesh.ARRAY_TEX_UV][old_index])
     indices.append(mapped[old_index])
    var arrays: Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=verts;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_INDEX]=indices
    if not uv.is_empty():arrays[Mesh.ARRAY_TEX_UV]=uv
    fragment_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);fragment_mesh.surface_set_material(fragment_mesh.get_surface_count()-1,surface.material)
  if retained_mesh.get_surface_count()>0:
   var replacement:=MeshInstance3D.new();replacement.name="Remaining_"+original.name;replacement.mesh=retained_mesh;replacement.skin=original.skin;replacement.skeleton=original.skeleton
   original.get_parent().add_child(replacement);replacement.transform=original.transform;created.append(replacement)
  var piece:=MeshInstance3D.new();piece.mesh=fragment_mesh;fragment.add_child(piece)
  original.visible=false;hidden.append(original)
 var cap_count:=_add_caps(sk,cut,seam_edges,center,fragment,created)
 # A detached arm/leg has compound capsules matching its actual posed pieces.
 var segment_ends:={"upperarm_l":"lowerarm_l","lowerarm_l":"hand_l","upperarm_r":"lowerarm_r","lowerarm_r":"hand_r","thigh_l":"calf_l","calf_l":"foot_l","thigh_r":"calf_r","calf_r":"foot_r"}
 for name in segment_ends:
  var bone:=sk.find_bone(name)
  if not removed.has(bone):continue
  var a:=sk.get_bone_global_pose(bone).origin;var b:=sk.get_bone_global_pose(sk.find_bone(segment_ends[name])).origin
  var shape:=CapsuleShape3D.new();shape.radius=0.065 if name.contains("arm") else 0.09;shape.height=maxf(shape.radius*2.0,a.distance_to(b))
  var collision:=CollisionShape3D.new();collision.shape=shape;fragment.add_child(collision)
  collision.transform=Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*0.5-center)
 fragment.apply_impulse(impulse*0.35+Vector3.UP*0.3)
 return {"fragment":fragment,"created":created,"hidden":hidden,"removed_bones":removed,"source_triangles":source_triangles,"retained_triangles":retained_triangles,"detached_triangles":detached_triangles,"cap_triangles":cap_count}

static func _add_caps(sk: Skeleton3D,cut: int,edges: Array,center: Vector3,fragment: RigidBody3D,created: Array[Node]) -> int:
 if edges.is_empty():return 0
 var cap_center:=Vector3.ZERO
 for edge in edges:cap_center+=(edge[0]+edge[1])*0.5
 cap_center/=float(edges.size())
 var parent_bone:=sk.get_bone_parent(cut)
 var parent_inverse:=sk.get_bone_global_pose(parent_bone).affine_inverse()
 var material:=StandardMaterial3D.new();material.albedo_color=Color(0.39,0.45,0.46);material.roughness=0.95;material.cull_mode=BaseMaterial3D.CULL_DISABLED
 for retained in [true,false]:
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(material)
  for edge in edges:
   for point in [cap_center,edge[0],edge[1]]:st.add_vertex(parent_inverse*point if retained else point-center)
  st.generate_normals()
  var mi:=MeshInstance3D.new();mi.name="WhiteCutCap";mi.mesh=st.commit()
  if retained:
   var attach:=BoneAttachment3D.new();attach.name="Stump_"+sk.get_bone_name(cut);attach.bone_name=sk.get_bone_name(parent_bone);sk.add_child(attach);attach.add_child(mi);created.append(attach)
  else:fragment.add_child(mi)
 return edges.size()*2

static func restore(state: Dictionary) -> void:
 for original in state.get("hidden",[]):
  if is_instance_valid(original):original.visible=true
 for node in state.get("created",[]):
  if is_instance_valid(node):node.queue_free()
 var fragment=state.get("fragment")
 if is_instance_valid(fragment):fragment.queue_free()
