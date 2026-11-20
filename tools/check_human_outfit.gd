extends SceneTree
var fails=[]
func check(v:bool,s:String):
 if not v:fails.append(s)
func _initialize():run.call_deferred()
func run():
 var source=load('res://assets/characters/ubc_male/ubc_male.scn').instantiate()
 var body:MeshInstance3D=source.find_child('SuperHero_Male',true,false)
 var sk:Skeleton3D=body.get_parent()
 var pants=load('res://assets/characters/human_outfit/fitted-trousers.res')
 var a=pants.surface_get_arrays(0);var names={};var maxerr=0.0
 for i in a[0].size():
  var total=0.0
  for j in 4:
   var w=a[Mesh.ARRAY_WEIGHTS][i*4+j];total+=w
   if w>.00001:
    var bind=a[Mesh.ARRAY_BONES][i*4+j]
    var n=str(body.skin.get_bind_name(bind))
    if n=='':n=str(sk.get_bone_name(body.skin.get_bind_bone(bind)))
    names[n]=true
    check(not ('Arm' in n or 'Hand' in n or 'Finger' in n or 'Thumb' in n),'arm weight '+n)
  maxerr=max(maxerr,abs(total-1.0))
 check(maxerr<.0001,'normalization')
 var oldmesh=body.mesh;var oldmat=body.get_active_material(0)
 var r=preload('res://scripts/player/human_outfit.gd').setup(sk)
 check(r.mesh.skin==body.skin,'same Skin');check(r.mesh.skeleton==body.skeleton,'same skeleton path')
 check(body.get_active_material(0)!=oldmat,'material isolated')
 check(oldmesh.get_surface_count()==1,'source mesh intact')
 var cat=preload('res://scripts/player/appearance_catalog.gd')
 for id in ['human','endoskeleton','human','endoskeleton']:
  check(cat.choose(id),'selection '+id);check(cat.active_id()==id,'active '+id)
 check(not cat.choose('invalid'),'reject invalid')
 print('HUMAN_CHECK ',JSON.stringify({'fails':fails,'pants_vertices':a[0].size(),'bone_palette':names.keys(),'max_weight_error':maxerr}))
 source.free();quit(0 if fails.is_empty() else 1)
