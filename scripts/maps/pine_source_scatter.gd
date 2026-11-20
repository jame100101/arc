extends Node3D
## Original-author scatter matrices, batched spatially. No randomized replacements.
const BASE := "res://assets/maps/pine_forest/"
var total_instances := 0
var collider_instances := 0
var chunk_count := 0
var mesh_library: Dictionary = {}
func add_library(path: String) -> void:
 var scene=(load(path) as PackedScene).instantiate()
 for mesh_node in scene.find_children("*","MeshInstance3D",true,false):
  var mesh:Mesh=mesh_node.mesh
  for index in mesh.get_surface_count():
   var material=mesh.surface_get_material(index)
   if material is StandardMaterial3D:
    material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
    if material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
     material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
     material.alpha_scissor_threshold=.35
     material.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
  mesh_library[str(mesh_node.name)]=mesh
 scene.free()
func add_layout(path: String, mapping:Dictionary, max_distance:float, solid:bool)->void:
 # Binary packed source matrices keep original double-source precision within float32 engine limits.
 var file=FileAccess.open(path,FileAccess.READ)
 assert(file!=null,"Missing source scatter layout")
 var data=file.get_var(false)
 var groups:Dictionary={}
 for source_name in data:
  var name:String=mapping.get(source_name,source_name)
  assert(mesh_library.has(name),"No authorized source mesh for "+source_name)
  var transforms:PackedFloat32Array=data[source_name]
  for offset in range(0,transforms.size(),12):
   var origin=Vector3(transforms[offset+9],transforms[offset+10],transforms[offset+11])
   var key=name+":"+str(floori(origin.x/12.0))+":"+str(floori(origin.z/12.0))
   if not groups.has(key):groups[key]={"name":name,"transforms":[]}
   var basis=Basis(Vector3(transforms[offset],transforms[offset+1],transforms[offset+2]),Vector3(transforms[offset+3],transforms[offset+4],transforms[offset+5]),Vector3(transforms[offset+6],transforms[offset+7],transforms[offset+8]))
   groups[key].transforms.append(Transform3D(basis,origin))
   total_instances+=1
 var shapes:Dictionary={}
 for key in groups:
  var group:Dictionary=groups[key];var mesh:Mesh=mesh_library[group.name]
  var node=MultiMeshInstance3D.new();node.name="SourceChunk"+str(chunk_count)
  node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
  node.multimesh=MultiMesh.new();node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
  node.multimesh.mesh=mesh;node.multimesh.instance_count=group.transforms.size()
  var center:Vector3=group.transforms[0].origin
  center=Vector3(floorf(center.x/12.0)*12.0+6.0,0,floorf(center.z/12.0)*12.0+6.0)
  node.position=center
  for i in group.transforms.size():
   var transform:Transform3D=group.transforms[i];transform.origin-=center
   node.multimesh.set_instance_transform(i,transform)
  node.visibility_range_end=max_distance;node.visibility_range_end_margin=4
  # Hysteresis only, never stippled transparent fades that obscure legs/camera.
  node.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
  add_child(node);chunk_count+=1
  if solid:
   if not shapes.has(group.name):
    shapes[group.name]=mesh.create_trimesh_shape()
   var body=StaticBody3D.new();body.name="SourceRockCollision"+str(chunk_count)
   body.position=center;body.collision_layer=1;body.collision_mask=0;add_child(body)
   # Shared exact LOD triangle shape, transformed per original instance. No per-rock nodes/hulls.
   var shape:ConcavePolygonShape3D=shapes[group.name]
   for transform in group.transforms:
    var local:Transform3D=transform;local.origin-=center
    PhysicsServer3D.body_add_shape(body.get_rid(),shape.get_rid(),local)
    collider_instances+=1
   # Retain the shared Shape3D Resource while PhysicsServer uses its RID.
   body.set_meta("source_shape",shape)
