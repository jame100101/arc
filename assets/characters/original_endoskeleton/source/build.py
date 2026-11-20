import bpy, math, json
from mathutils import Vector
from pathlib import Path
ROOT=Path(__file__).resolve().parent
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
d=json.load(open(ROOT/'ubc-rig-contract.json'))
B={b['name']:Vector((b['global_origin'][0],-b['global_origin'][2],b['global_origin'][1])) for b in d['bones']}
def mat(name,col,metal,rough):
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*col,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough;return m
steel=mat('Brushed titanium',(.38,.44,.48),.85,.28);dark=mat('Recessed graphite',(.035,.045,.05),.65,.4);bright=mat('Machined edges',(.66,.71,.72),.9,.23);eye=mat('Optical emitter',(.8,.035,.012),.4,.2)
parts=[]
def finish(o,name,m,bone):
 o.name=name;o.data.materials.append(m);o['target_bone']=bone;parts.append(o)
 for p in o.data.polygons:p.use_smooth=True
 return o
def ball(name,p,r,scale=(1,1,1),m=steel,bone='Head'):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,radius=r,location=p);o=bpy.context.object;o.scale=scale;return finish(o,name,m,bone)
def tube(name,a,b,r,m=steel,bone='spine_03'):
 a,b=Vector(a),Vector(b);v=b-a
 bpy.ops.mesh.primitive_cylinder_add(vertices=16,radius=r,depth=v.length,location=(a+b)/2);o=bpy.context.object;o.rotation_euler=v.to_track_quat('Z','Y').to_euler();return finish(o,name,m,bone)
def curve(name,points,r,m=steel,bone='spine_03'):
 if name=='Rib arc':
  pts=[Vector(p) for p in points];centers=[]
  for j in range(len(pts)-1):
   p0,p1,p2,p3=pts[max(0,j-1)],pts[j],pts[j+1],pts[min(len(pts)-1,j+2)]
   for k in range(8):
    t=k/8;centers.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t*t*t))
  centers.append(pts[-1]);verts=[]
  for i,c in enumerate(centers):
   tangent=(centers[min(i+1,len(centers)-1)]-centers[max(0,i-1)]).normalized();vertical=Vector((0,0,1));vertical=(vertical-tangent*vertical.dot(tangent)).normalized();radial=tangent.cross(vertical).normalized()
   for a,b in [(-.005,-.012),(.005,-.012),(.005,.012),(-.005,.012)]:verts.append(c+radial*a+vertical*b)
  faces=[]
  for i in range(len(centers)-1):
   for k in range(4):faces.append((i*4+k,i*4+(k+1)%4,(i+1)*4+(k+1)%4,(i+1)*4+k))
  faces.extend([(3,2,1,0),tuple(range((len(centers)-1)*4,len(centers)*4))])
  return solid(name,verts,faces,m,bone)
 c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.resolution_u=8;c.bevel_depth=r;c.bevel_resolution=2;s=c.splines.new('BEZIER');s.bezier_points.add(len(points)-1)
 for p,co in zip(s.bezier_points,points):p.co=co;p.handle_left_type='AUTO';p.handle_right_type='AUTO'
 o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o);o.data.materials.append(m);o['target_bone']=bone;parts.append(o);return o
# Angular original cranial shell, recessed orbital bays and articulated jaw.
def solid(name,vertices,faces,m=steel,bone='Head'):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vertices,[],faces);mesh.update();o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);finish(o,name,m,bone)
 bevel=o.modifiers.new('Machined micro bevel','BEVEL');bevel.width=.002;bevel.segments=2
 o.modifiers.new('Weighted plate normals','WEIGHTED_NORMAL')
 return o
def plate(name,poly,depth,m=steel,bone='Head'):
 # x/z polygon, front face y, extruded rearward.
 n=len(poly);vertices=[tuple(p) for p in poly]+[(x,y+depth,z) for x,y,z in poly]
 faces=[tuple(range(n-1,-1,-1)),tuple(range(n,2*n))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
 return solid(name,vertices,faces,m,bone)
# Faceted cranium loft, widening at temples then narrowing over the crown.
rings=[(1.69,.057,.044),(1.745,.081,.067),(1.80,.074,.063),(1.835,.051,.046),(1.845,.025,.025)]
v=[]
for z,rx,ry in rings:
 for i in range(12):
  a=2*math.pi*i/12;v.append((rx*math.cos(a),.013+ry*math.sin(a),z))
f=[]
for j in range(len(rings)-1):
 for i in range(12):f.append((j*12+i,j*12+(i+1)%12,(j+1)*12+(i+1)%12,(j+1)*12+i))
f.append(tuple(range(48,60)));solid('Cranial plates',v,f)
for side in [-1,1]:
 def P(x,y,z):return (side*x,y,z)
 plate('Brow armour',[P(.008,-.079,1.763),P(.073,-.058,1.776),P(.080,-.063,1.749),P(.049,-.09,1.746),P(.014,-.091,1.748)],.014,bright)
 plate('Orbital recess',[P(.014,-.076,1.744),P(.066,-.062,1.748),P(.061,-.077,1.718),P(.024,-.084,1.712)],.010,dark)
 # Small recessed lens: not a large exposed eyeball or circular goggles.
 ball('Optical lens',P(.038,-.086,1.731),.007,(1,.5,.8),eye)
 plate('Cheek plate',[P(.065,-.068,1.724),P(.079,-.039,1.716),P(.067,-.045,1.682),P(.035,-.083,1.677),P(.028,-.088,1.69)],.014,steel)
 tube('Mandible hinge',P(.061,.009,1.68),P(.061,-.010,1.68),.012,dark,'Head')
 curve('Jaw arm',[P(.061,.009,1.68),P(.052,-.052,1.643),P(.025,-.080,1.635)],.009,steel,'Head')
 plate('Temporal inset',[P(.079,-.005,1.725),P(.080,.028,1.733),P(.069,.041,1.686),P(.065,.002,1.681)],.006,dark)
plate('Nasal wedge',[(-.009,-.084,1.746),(.009,-.084,1.746),(.014,-.095,1.692),(0,-.105,1.682),(-.014,-.095,1.692)],.015,steel)
plate('Upper maxilla',[(-.033,-.082,1.689),(.033,-.082,1.689),(.031,-.089,1.669),(-.031,-.089,1.669)],.018,steel)
plate('Chin',[(-.027,-.081,1.65),(.027,-.081,1.65),(.031,-.078,1.631),(-.031,-.078,1.631)],.025,bright)
for x in [-.025,-.015,-.005,.005,.015,.025]:
 plate('Dental insert',[(x-.0035,-.092,1.669),(x+.0035,-.092,1.669),(x+.0035,-.092,1.658),(x-.0035,-.092,1.658)],.005,bright)
tube('Cervical stem',(0,.035,1.52),(0,.018,1.66),.015,dark,'neck_01')
# Segmented neck/spine with separate vertebrae, not a box abdomen.
for i,z in enumerate([1.025,1.07,1.115,1.16,1.205,1.25,1.295,1.34,1.385,1.43,1.475,1.52,1.56]):
 bone='pelvis' if z<1.07 else 'spine_01' if z<1.18 else 'spine_02' if z<1.29 else 'spine_03' if z<1.5 else 'neck_01'
 tube('Vertebra',(0,.035,z-.012),(0,.035,z+.012),.029 if z<1.5 else .023,steel,bone)
 ball('Spinal bearing',(0,.035,z+.015),.017,m=dark,bone=bone)
# Curved open ribcage and clavicles around original chest pivots.
for i in range(5):
 z=1.28+i*.042;w=.125+(i<3)*.02
 for s in [-1,1]:curve('Rib arc',[(0,.045,z+.025),(s*w*.78,.055,z+.018),(s*w,-.008,z),(s*w*.72,-.085,z-.018),(s*.018,-.09,z-.022)],.008,steel)
curve('Sternum',[(0,-.09,1.26),(0,-.10,1.36),(0,-.08,1.47)],.016,bright)
for s in [-1,1]:
 curve('Clavicle',[(s*.018,-.045,1.49),(s*.10,-.025,1.51),(s*.18,.015,1.49)],.018,steel,'clavicle_l' if s>0 else 'clavicle_r')
 curve('Iliac frame',[(0,.026,.99),(s*.11,.05,1.01),(s*.14,-.01,.98),(s*.10,-.06,.925),(0,-.045,.91)],.023,steel,'pelvis')
# Cast bone-like plates rather than solid box armour.
plate('Sternal keel',[(-.024,-.103,1.47),(.024,-.103,1.47),(.020,-.111,1.31),(0,-.10,1.26),(-.020,-.111,1.31)],.012,steel,'spine_03')
for sign in [-1,1]:
 plate('Ilium casting',[(sign*.03,-.055,1.02),(sign*.12,-.035,1.05),(sign*.15,-.015,.99),(sign*.10,-.06,.93),(sign*.04,-.075,.95)],.045,steel,'pelvis')
# Limbs: paired rods, sleeves, discrete joints. Exact existing bone pivots.
for side in ['l','r']:
 for endpoint,radius in [('hand_',.024),('foot_',.035)]:ball('Terminal socket',B[endpoint+side],radius,m=dark,bone=endpoint+side)
 for an,bn,r in [('upperarm_','lowerarm_',.022),('lowerarm_','hand_',.018),('thigh_','calf_',.031),('calf_','foot_',.024)]:
  a,b=B[an+side],B[bn+side];axis=(b-a).normalized();off=axis.cross(Vector((0,1,0))).normalized()*r*1.25
  for sign in [-1,1]:
   aa=a.lerp(b,.04)+off*sign;bb=b.lerp(a,.04)+off*sign
   tube('Paired actuator',aa,bb,r*.46,bright,an+side)
   tube('Actuator sleeve',aa,aa.lerp(bb,.55),r*.7,steel,an+side)
  ball('Joint core',a,r*1.45,m=dark,bone=an+side)
  tube('Joint axle',a+Vector((0,-r*1.6,0)),a+Vector((0,r*1.6,0)),r*1.05,bright,an+side)
 for finger in ['thumb','index','middle','ring','pinky']:
  for i in [1,2,3]:
   a_name=f'{finger}_{i:02d}_{side}';b_name=f'{finger}_{i+1:02d}_{side}' if i<3 else f'{finger}_04_leaf_{side}'
   a,b=B[a_name],B[b_name];tube('Digit',a,b,.007,bright,a_name);ball('Knuckle',a,.009,m=dark,bone=a_name)
  tube('Metacarpal',B['hand_'+side],B[finger+'_01_'+side],.007,steel,'hand_'+side)
 f=B['foot_'+side]
 for xx in [-.035,0,.035]:
  curve('Foot rail',[(f.x+xx,f.y+.02,.07),(f.x+xx,f.y-.08,.045),(f.x+xx,f.y-.17,.035)],.013,steel,'foot_'+side)
# Inspection-only rest model, no replacement of production assets.
s=bpy.context.scene;s.render.engine='BLENDER_WORKBENCH';s.render.resolution_x=1100;s.render.resolution_y=1100;s.render.resolution_percentage=100
s.display.shading.light='STUDIO';s.display.shading.studiolight_rotate_z=0.35;s.display.shading.color_type='MATERIAL';s.display.shading.show_shadows=True;s.display.shading.show_cavity=True;s.display.shading.cavity_type='BOTH';s.display.shading.background_type='WORLD';s.world.color=(.055,.065,.075)
camd=bpy.data.cameras.new('Inspection');cam=bpy.data.objects.new('Inspection',camd);bpy.context.collection.objects.link(cam);s.camera=cam;camd.type='ORTHO';camd.ortho_scale=2.3
center=Vector((0,0,.96))
for name,pos in [('front',(0,-4,1.15)),('threequarter',(2.7,-4,1.6)),('back',(0,4,1.15))]:
 cam.location=pos;cam.rotation_euler=(center-cam.location).to_track_quat('-Z','Y').to_euler();s.render.filepath=str(ROOT/(name+'.png'));bpy.ops.render.render(write_still=True)
# Save editable original candidate and metadata only in isolated research dir.
bpy.ops.wm.save_as_mainfile(filepath=str(ROOT/'original-endoskeleton-study.blend'))
(ROOT/'receipt.json').write_text(json.dumps({'source':'original procedural geometry','bone_contract':'UBC 65 existing rest','components':len(parts),'production_integrated':False,'limitations':['T-pose rest silhouette only','No skinning or live animation yet','Rigid grouping and telescoping pistons still need motion validation']},indent=2))
