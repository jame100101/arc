extends Node3D
## Original ARC rigid robot shell. Existing 65-bone rig is read, never changed.
## Hidden source mesh remains available to existing grip/clearance calibration.
var sk:Skeleton3D
var parts:Array[Dictionary]=[]
var hidden_source_count:=0
func setup(skeleton:Skeleton3D) -> void:
 sk=skeleton
 for n in sk.find_children('*','MeshInstance3D',true,false):
  if n.skin!=null:n.visible=false;hidden_source_count+=1
 var ivory:=mat('aab6b7',0.6,0.32)
 var dark:=mat('202c32',0.65,0.5)
 var joint:=mat('10191d',0.3,0.7)
 var accent:=mat('d7a65c',0.55,0.4)
 var visor:=mat('59becb',0.6,0.22)
 ball('NeckBearing','Head',0.041,joint)
 link('NeckActuator','neck_01','Head',0.039,0.035,joint,0.0)
 # All static coordinates use the original rig's rest frame (metres).
 box('Pelvis','pelvis',Vector3(0,1.0,0),Vector3(0.25,0.16,0.19),dark)
 box('Abdomen','spine_01',Vector3(0,1.18,0),Vector3(0.19,0.18,0.14),joint)
 box('Chest','spine_03',Vector3(0,1.40,0),Vector3(0.32,0.26,0.18),ivory)
 box('ChestInsert','spine_03',Vector3(0,1.40,0.097),Vector3(0.19,0.12,0.015),dark)
 box('StatusStrip','spine_03',Vector3(0,1.43,0.108),Vector3(0.09,0.012,0.008),accent)
 box('HeadHousing','Head',Vector3(0,1.73,0.005),Vector3(0.19,0.22,0.18),ivory)
 box('Visor','Head',Vector3(0,1.765,0.101),Vector3(0.165,0.052,0.025),dark)
 box('Optics','Head',Vector3(0,1.765,0.116),Vector3(0.12,0.013,0.006),visor)
 for side in ['l','r']:
  link('UpperArm'+side,'upperarm_'+side,'lowerarm_'+side,0.055,0.047,ivory,0.14)
  link('Forearm'+side,'lowerarm_'+side,'hand_'+side,0.050,0.037,ivory,0.15)
  link('Thigh'+side,'thigh_'+side,'calf_'+side,0.085,0.061,ivory,0.10)
  link('Shin'+side,'calf_'+side,'foot_'+side,0.060,0.045,ivory,0.12)
  for item in [['upperarm_',0.061],['lowerarm_',0.044],['hand_',0.028],['thigh_',0.079],['calf_',0.056],['foot_',0.043]]:
   ball(item[0]+side,item[0]+side,item[1],joint)
  link('Palm'+side,'hand_'+side,'middle_01_'+side,0.036,0.031,dark,0.05)
  for finger in ['thumb','index','middle','ring','pinky']:
   for i in [1,2]:link(finger+str(i)+side,finger+'_%02d_'%i+side,finger+'_%02d_'%(i+1)+side,0.009,0.008,ivory,0.08)
   var bone:String=finger+'_03_'+side
   var idx:=sk.find_bone(bone);var prev:=sk.find_bone(finger+'_02_'+side)
   var a:=sk.get_bone_global_rest(idx).origin;var b:=a+(a-sk.get_bone_global_rest(prev).origin)*0.8
   segment('Tip'+finger+side,bone,a,b,0.008,0.006,ivory)
  var f:=sk.get_bone_global_rest(sk.find_bone('foot_'+side)).origin
  box('Boot'+side,'foot_'+side,Vector3(f.x,0.067,0.045),Vector3(0.115,0.12,0.24),dark)
 sk.skeleton_updated.connect(sync)
 sync()
func mat(color:String,metal:float,rough:float) -> StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(color);m.metallic=metal;m.roughness=rough;return m
func attach_mesh(label:String,bone:String,mesh:Mesh,rest:Transform3D,material:Material) -> void:
 var idx:=sk.find_bone(bone)
 assert(idx>=0,'Missing existing bone '+bone)
 var n:=MeshInstance3D.new();n.name=label;n.mesh=mesh;n.material_override=material;add_child(n)
 parts.append({'node':n,'bone':idx,'local':sk.get_bone_global_rest(idx).affine_inverse()*rest})
func box(label:String,bone:String,center:Vector3,size:Vector3,material:Material) -> void:
 var mesh:=BoxMesh.new();mesh.size=size;attach_mesh(label,bone,mesh,Transform3D(Basis.IDENTITY,center),material)
func ball(label:String,bone:String,radius:float,material:Material) -> void:
 var mesh:=SphereMesh.new();mesh.radius=radius;mesh.height=radius*2;mesh.radial_segments=12;mesh.rings=6
 attach_mesh(label,bone,mesh,Transform3D(Basis.IDENTITY,sk.get_bone_global_rest(sk.find_bone(bone)).origin),material)
func segment(label:String,bone:String,a:Vector3,b:Vector3,r1:float,r2:float,material:Material) -> void:
 var y:=(b-a).normalized();var x:=y.cross(Vector3.FORWARD).normalized()
 if x.length_squared()<0.1:x=y.cross(Vector3.RIGHT).normalized()
 var mesh:=CylinderMesh.new();mesh.bottom_radius=r1;mesh.top_radius=r2;mesh.height=a.distance_to(b);mesh.radial_segments=8
 attach_mesh(label,bone,mesh,Transform3D(Basis(x,y,x.cross(y)),(a+b)*0.5),material)
func link(label:String,a_name:String,b_name:String,r1:float,r2:float,material:Material,gap:float) -> void:
 var a:=sk.get_bone_global_rest(sk.find_bone(a_name)).origin;var b:=sk.get_bone_global_rest(sk.find_bone(b_name)).origin
 segment(label,a_name,a.lerp(b,gap),b.lerp(a,gap),r1,r2,material)
func sync() -> void:
 for p in parts:p.node.transform=sk.get_bone_global_pose(p.bone)*p.local
