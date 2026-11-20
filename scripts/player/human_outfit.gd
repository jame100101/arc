extends RefCounted
## Minimal appearance module, not a clothing/inventory simulation.
## Prepared meshes share the original Skin and SkeletonPath; all deformation stays in the original rig.
const ROOT='res://assets/characters/human_outfit/'
static func setup(sk:Skeleton3D)->Dictionary:
 var body:MeshInstance3D=sk.find_child('SuperHero_Male',true,false)
 var source_material:StandardMaterial3D=body.get_active_material(0)
 var skin:StandardMaterial3D=source_material.duplicate()
 skin.albedo_color=Color(1.0,.72,.57);skin.roughness=.72;skin.metallic=0;skin.metallic_specular=.28
 body.mesh=load(ROOT+'human-exposed.res')
 for i in body.mesh.get_surface_count():body.set_surface_override_material(i,skin)
 var pants=MeshInstance3D.new();pants.name='FittedTrousers';pants.mesh=load(ROOT+'fitted-trousers.res')
 pants.skin=body.skin;pants.skeleton=body.skeleton;pants.transform=body.transform
 body.get_parent().add_child(pants)
 var cloth=StandardMaterial3D.new();cloth.resource_name='Original fitted navy trousers'
 cloth.albedo_color=Color(.055,.085,.12);cloth.roughness=.94;cloth.metallic_specular=.14
 pants.material_override=cloth
 pants.set_meta('outfit_id','fitted_trousers_01');pants.set_meta('source_skin_shared',true)
 return {'outfit_id':'fitted_trousers_01','mesh':pants,'body':body}
