extends SceneTree
# Derived exclusively from the licensed existing UBC mesh. No rig/animation rewrite.
const OUT='res://assets/characters/human_outfit/'
const LOW=.12
const HIGH=1.04
var source_arrays:Array
func _initialize():run.call_deferred()
func vertex(i:int)->Dictionary:
 var weights={}
 for k in 4:
  var w:float=source_arrays[Mesh.ARRAY_WEIGHTS][i*4+k]
  if w>0:weights[int(source_arrays[Mesh.ARRAY_BONES][i*4+k])]=w
 return {'p':source_arrays[0][i],'n':source_arrays[1][i],'uv':source_arrays[4][i],'w':weights}
func blend(a:Dictionary,b:Dictionary,t:float)->Dictionary:
 var w={}
 for bone in a.w:w[bone]=a.w[bone]*(1-t)
 for bone in b.w:w[bone]=w.get(bone,0.0)+b.w[bone]*t
 return {'p':a.p.lerp(b.p,t),'n':a.n.lerp(b.n,t).normalized(),'uv':a.uv.lerp(b.uv,t),'w':w}
func clip(poly:Array,y:float,above:bool)->Array:
 var out=[]
 for i in poly.size():
  var a=poly[i];var b=poly[(i+1)%poly.size()]
  var ai=a.p.y>=y if above else a.p.y<=y
  var bi=b.p.y>=y if above else b.p.y<=y
  if ai:out.append(a)
  if ai!=bi:out.append(blend(a,b,(y-a.p.y)/(b.p.y-a.p.y)))
 return out
func add_vertex(st:SurfaceTool,v:Dictionary,inflate:float):
 var keys=v.w.keys();keys.sort_custom(func(a,b):return v.w[a]>v.w[b])
 var bones=PackedInt32Array([0,0,0,0]);var weights=PackedFloat32Array([0,0,0,0]);var total:=0.0
 for i in mini(4,keys.size()):bones[i]=keys[i];weights[i]=v.w[keys[i]];total+=weights[i]
 for i in 4:weights[i]/=maxf(total,.00001)
 st.set_bones(bones);st.set_weights(weights);st.set_normal(v.n);st.set_uv(v.uv);st.add_vertex(v.p+v.n*inflate)
func polygon(st:SurfaceTool,poly:Array,inflate:float):
 for i in range(1,poly.size()-1):
  for v in [poly[0],poly[i],poly[i+1]]:add_vertex(st,v,inflate)
func part(lo:float,hi:float,inflate:float)->ArrayMesh:
 var st=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var idx=source_arrays[Mesh.ARRAY_INDEX]
 for i in range(0,idx.size(),3):
  var poly=[vertex(idx[i]),vertex(idx[i+1]),vertex(idx[i+2])]
  poly=clip(clip(poly,lo,true),hi,false);polygon(st,poly,inflate)
  if inflate>0:
   for k in poly.size():
    var a=poly[k];var b=poly[(k+1)%poly.size()]
    if (absf(a.p.y-lo)<.000001 and absf(b.p.y-lo)<.000001) or (absf(a.p.y-hi)<.000001 and absf(b.p.y-hi)<.000001):
     # Stitch shell boundary to exact source skin boundary, retaining weights.
     for pair in [[a,0.0],[b,0.0],[b,inflate],[a,0.0],[b,inflate],[a,inflate]]:add_vertex(st,pair[0],pair[1])
 st.index();return st.commit()
func run():
 var model=load('res://assets/characters/ubc_male/ubc_male.scn').instantiate()
 var body:MeshInstance3D=model.find_child('SuperHero_Male',true,false)
 source_arrays=body.mesh.surface_get_arrays(0)
 var skin=part(HIGH,10,0);var feet=part(-10,LOW,0);skin.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,feet.surface_get_arrays(0))
 var pants=part(LOW,HIGH,.004)
 ResourceSaver.save(skin,OUT+'human-exposed.res');ResourceSaver.save(pants,OUT+'fitted-trousers.res')
 print('HUMAN_BUILD ',JSON.stringify({'source_vertices':source_arrays[0].size(),'source_triangles':source_arrays[12].size()/3,'skin_vertices':skin.surface_get_arrays(0)[0].size()+skin.surface_get_arrays(1)[0].size(),'pants_vertices':pants.surface_get_arrays(0)[0].size(),'waist':HIGH,'ankle':LOW,'shell_offset':.004,'weights':'clipped/interpolated source, normalized strongest4','under_pants_body':'removed by same planes; original source unchanged'}))
 model.free();quit()
