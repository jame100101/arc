extends Node3D
## Source-asset forest stage; gameplay readiness belongs to the mission adapter.
const BASE := "res://assets/maps/pine_forest/"
const NEAR_ENTER := 18.0
const NEAR_EXIT := 22.0
const FAR_LIMIT := 105.0
# This single non-colliding sapling intersects the default crouched shoulder view.
# Keep the source row, species, scale and orientation; move it just off the view
# lane and preserve its vertical offset above the same authored terrain.
const ENTRY_SAPLING_SOURCE := Vector3(22.230301, 0.318787, 41.907093)
const ENTRY_SAPLING_CLEARANCE := Vector3(1.129699, -0.227825, 0.0)
# On the M1 supply turn, this one tilted fir's lowest facing branch crosses the lens.
# Keep the original placement, trunk, collisions, materials and far silhouette.
const SUPPLY_FIR_ORIGIN := Vector3(16.156351, -0.175902, 35.406116)
const SUPPLY_FIR_BRANCH_LIFT := 1.35
const NEEDLE_SHADER := preload("res://scripts/maps/pine_fir_near_needle.gdshader")
var _needle_materials: Array[ShaderMaterial] = []
var _needle_clearance := 0.0
var _needle_rig: CameraRig
var _needle_actor: PlayerController
var camera: Camera3D
var placements: Array[Transform3D] = []
var source_kinds: Array[String] = []
var near_flags: Array[bool] = []
var near_batch: MultiMeshInstance3D
var far_batch: MultiMeshInstance3D
var near_count := 0
var far_count := 0
var collision_tree_count := 0
var _clock := 0.0
var tree_batches:Array[Dictionary]=[]
func _ready() -> void:
 _build_ground()
 _add_tree_species("pine")
 _add_tree_species("fir")
 var water=(load(BASE+"river_water.glb") as PackedScene).instantiate()
 water.name="OriginalRiverSurface";add_child(water)
 var cover=preload("res://scripts/maps/pine_source_scatter.gd").new()
 cover.name="OriginalGroundcover";add_child(cover)
 cover.add_library(BASE+"major_groundcover.glb")
 cover.add_layout(BASE+"groundcover_layout.dat",{},28.0,false)
 update_lods(Vector3(21,2,39))
func _add_tree_species(species:String)->void:
 var scene=(load(BASE+species+"_near.glb") as PackedScene).instantiate()
 var source:MeshInstance3D=scene.find_children("*","MeshInstance3D",true,false)[0]
 var tree_mesh=source.mesh
 for i in tree_mesh.get_surface_count():
  var m=tree_mesh.surface_get_material(i)
  if m is StandardMaterial3D:
   m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
   if m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
    m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;m.alpha_scissor_threshold=.30
    m.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
 var shapes=_trunk_shapes(tree_mesh)
 var rows=JSON.parse_string(FileAccess.get_file_as_string(BASE+species+"_placements.json"))
 var batch={"near":_batch(tree_mesh,species+"Near",rows.size()),"far":_batch(_far_mesh(species),species+"Far",rows.size()),"transforms":[],"flags":[],"branch_row":-1,"branch_draw":null}
 for row in rows:
  var t=_source_transform(row.matrix,float(row.height_factor))
  if species=="pine" and row.object=="pine_sapling_small_b" and t.origin.is_equal_approx(ENTRY_SAPLING_SOURCE):
   t.origin+=ENTRY_SAPLING_CLEARANCE
  batch.transforms.append(t);batch.flags.append(false)
  if species=="pine":placements.append(t);source_kinds.append(row.object)
  if species=="fir" and row.object=="fir_sapling_medium_a" and t.origin.is_equal_approx(SUPPLY_FIR_ORIGIN) and tree_mesh.get_surface_count()==9:
   var local_draw:=MeshInstance3D.new()
   local_draw.name="SupplyFirNear"
   local_draw.mesh=_supply_fir_mesh(tree_mesh)
   local_draw.transform=t
   local_draw.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
   local_draw.hide()
   add_child(local_draw)
   batch.branch_row=batch.transforms.size()-1
   batch.branch_draw=local_draw
  if not "small" in row.object:
   var body=StaticBody3D.new();body.name="SourceTrunk"+species+str(batch.transforms.size());body.collision_layer=1;body.collision_mask=0;body.transform=t;add_child(body)
   for shape in shapes:
    var collision=CollisionShape3D.new();collision.shape=shape;body.add_child(collision)
   collision_tree_count+=1
 if species=="fir":
  for i in tree_mesh.get_surface_count():
   var original := tree_mesh.surface_get_material(i) as StandardMaterial3D
   if original==null or original.albedo_texture==null:continue
   var name_key := original.resource_name
   if not (name_key.begins_with("tip_bake_") or name_key.begins_with("main_bake_")):continue
   var m := ShaderMaterial.new()
   m.shader=NEEDLE_SHADER
   m.set_shader_parameter("needle_atlas",original.albedo_texture)
   m.set_shader_parameter("tint",original.albedo_color)
   m.set_shader_parameter("roughness_value",original.roughness)
   tree_mesh.surface_set_material(i,m)
   if batch.branch_draw!=null:batch.branch_draw.set_surface_override_material(i,m)
   _needle_materials.append(m)
 tree_batches.append(batch)
 scene.free()
func _process(delta:float)->void:
 if _needle_materials.is_empty() or not is_instance_valid(camera):return
 if not is_instance_valid(_needle_actor):
  _needle_actor=get_parent().get_node_or_null("Player") as PlayerController
 if not is_instance_valid(_needle_rig) or _needle_rig.get_camera()!=camera:
  _needle_rig=camera.get_parent() as CameraRig
 if _needle_actor==null or _needle_rig==null:return
 var pc:=_needle_actor
 var rig:=_needle_rig
 var eye:=camera.global_position
 var torso:=pc.get_global_transform_interpolated().origin+Vector3.UP*1.22
 var enabled:=not rig.is_focusing() and rig.pitch<deg_to_rad(-62.0) and rig._orbit_tuck_time>0.0 \
  and eye.distance_squared_to(torso)<6.25
 var weight:=move_toward(_needle_clearance,1.0 if enabled else 0.0,delta*(10.0 if enabled else 7.0))
 if weight==0.0 and _needle_clearance==0.0:return
 _needle_clearance=weight
 for m in _needle_materials:
  m.set_shader_parameter("lens_world",eye)
  m.set_shader_parameter("torso_world",torso)
  m.set_shader_parameter("clearance_strength",weight)
func _physics_process(delta:float)->void:
 _clock+=delta
 if camera!=null and _clock>=.2:
  _clock=0;update_lods(camera.global_position)
func _build_ground()->void:
 var ground=MeshInstance3D.new();ground.name="OriginalTerrain";ground.mesh=load(BASE+"terrain.res")
 var shader=Shader.new();shader.code="""shader_type spatial;
uniform sampler2D ground_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D trail_texture:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
void fragment(){ALBEDO=mix(texture(ground_texture,UV).rgb,texture(trail_texture,UV).rgb,clamp(COLOR.r,0.0,1.0));ROUGHNESS=0.95;}
"""
 var mat=ShaderMaterial.new();mat.shader=shader;mat.set_shader_parameter("ground_texture",load(BASE+"forest_ground_04.jpg"));mat.set_shader_parameter("trail_texture",load(BASE+"rocky_trail.jpg"));ground.material_override=mat;add_child(ground)
 var body=StaticBody3D.new();body.name="OriginalTerrainCollision";body.collision_layer=257;body.collision_mask=0;var col=CollisionShape3D.new();col.shape=load(BASE+"terrain_collision.res");body.add_child(col);add_child(body)
func _batch(mesh:Mesh,label:String,count:int)->MultiMeshInstance3D:
 var node=MultiMeshInstance3D.new();node.name=label;node.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF;node.multimesh=MultiMesh.new();node.multimesh.transform_format=MultiMesh.TRANSFORM_3D;node.multimesh.mesh=mesh;node.multimesh.instance_count=count;node.multimesh.visible_instance_count=0;add_child(node);return node
func update_lods(eye:Vector3)->void:
 near_count=0;far_count=0
 for batch in tree_batches:
  var near_n:=0;var far_n:=0;var local_n:=0
  for i in batch.transforms.size():
   var t:Transform3D=batch.transforms[i];var distance=Vector2(t.origin.x-eye.x,t.origin.z-eye.z).length()
   var use_near=distance<(NEAR_EXIT if batch.flags[i] else NEAR_ENTER)
   batch.flags[i]=use_near
   if i==batch.branch_row:
    batch.branch_draw.visible=use_near
    if use_near:
     local_n=1
     continue
   if use_near:
    batch.near.multimesh.set_instance_transform(near_n,t);near_n+=1
   elif distance<FAR_LIMIT and _in_view(t):
    batch.far.multimesh.set_instance_transform(far_n,t);far_n+=1
  batch.near.multimesh.visible_instance_count=near_n;batch.far.multimesh.visible_instance_count=far_n
  near_count+=near_n+local_n;far_count+=far_n
func _supply_fir_mesh(original:Mesh)->ArrayMesh:
 var result:=ArrayMesh.new()
 for i in original.get_surface_count():
  var arrays:=original.surface_get_arrays(i)
  if i!=1 and i!=8: # Leave trunk and dead branches unchanged.
   var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
   for j in vertices.size():
    var v:=vertices[j]
    var upper:=1.0-smoothstep(7.2,10.0,v.y)
    var sector:=smoothstep(0.45,1.64,v.z)*(1.0-smoothstep(0.85,2.1,absf(v.x+0.52)))
    v.y+=SUPPLY_FIR_BRANCH_LIFT*upper*sector
    vertices[j]=v
   arrays[Mesh.ARRAY_VERTEX]=vertices
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  result.surface_set_material(i,original.surface_get_material(i))
 return result
func _source_transform(m:Array,factor:float)->Transform3D:
 var x=Vector3(m[0][0],m[2][0],-m[1][0]);var y=Vector3(m[0][2],m[2][2],-m[1][2]);var z=-Vector3(m[0][1],m[2][1],-m[1][1]);return Transform3D(Basis(x,y,z).scaled(Vector3.ONE*factor),Vector3(m[0][3],m[2][3],-m[1][3]))
func _trunk_shapes(mesh:Mesh)->Array[ConvexPolygonShape3D]:
 var points=PackedVector3Array()
 for i in mesh.get_surface_count():
  var m=mesh.surface_get_material(i)
  if m!=null and ("pine_trunk" in m.resource_name or "fir_trunk" in m.resource_name):
   points.append_array(mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
 var result:Array[ConvexPolygonShape3D]=[]
 for band in [Vector2(-.3,3.5),Vector2(3.3,8),Vector2(7.8,14),Vector2(13.8,21)]:
  var subset=PackedVector3Array()
  for v in points:
   if v.y>=band.x and v.y<=band.y:subset.append(v)
  if subset.size()>=4:
   var shape=ConvexPolygonShape3D.new();shape.points=subset;result.append(shape)
 assert(not result.is_empty(),"Missing source-derived trunk hulls")
 return result
func _far_mesh(species:String)->ArrayMesh:
 var data=JSON.parse_string(FileAccess.get_file_as_string(BASE+species+"_far.json"));var c=Vector3(data.center[0],data.center[1],data.center[2]);var side=float(data.side);var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in 2:
  var card=data.cards[i];var b=card.bbox;var u=Vector3.RIGHT if i==0 else Vector3.FORWARD;var v=Vector3.UP
  var left=(float(b[0])/1024-.5)*side;var right=(float(b[2])/1024-.5)*side;var top=(.5-float(b[1])/1024)*side;var bottom=(.5-float(b[3])/1024)*side
  var pos=[c+u*left+v*bottom,c+u*right+v*bottom,c+u*right+v*top,c+u*left+v*top];var rect=card.atlas_rect
  var tex=[Vector2(rect[0],rect[1]+rect[3]),Vector2(rect[0]+rect[2],rect[1]+rect[3]),Vector2(rect[0]+rect[2],rect[1]),Vector2(rect[0],rect[1])]
  for index in [0,2,1,0,3,2]:st.set_uv(tex[index]);st.set_normal(Vector3.BACK if i==0 else Vector3.RIGHT);st.add_vertex(pos[index])
 var mesh=st.commit();var mat=StandardMaterial3D.new();mat.albedo_texture=load(BASE+species+"_far.png");mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=.30;mat.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE;mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=1;mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;mesh.surface_set_material(0,mat);return mesh

func _in_view(t:Transform3D)->bool:
 if camera==null:return true
 for x in [-4.0,4.0]:
  for y in [0.0,10.0,21.0]:
   for z in [-4.0,4.0]:
    if camera.is_position_in_frustum(t*Vector3(x,y,z)):return true
 return false

func sample_ground(world_position:Vector3)->Dictionary:
 # Dedicated query bit supplements ordinary player/weapon layer 1, never replaces it.
 var query=PhysicsRayQueryParameters3D.create(world_position+Vector3.UP*60.0,world_position-Vector3.UP*60.0,256)
 return get_world_3d().direct_space_state.intersect_ray(query)
func get_terrain_aabb()->AABB:
 var ground:MeshInstance3D=$OriginalTerrain
 return ground.global_transform*ground.get_aabb()
