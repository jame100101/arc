extends RefCounted
## Read-only test observations of actual bones, visible meshes and material alpha.
## No runtime control, pose replacement, private acquisition flags or stub output.
static func arm_bone(name:String)->bool:
 for prefix in ["clavicle_","upperarm_","lowerarm_","hand_","thumb_","index_","middle_","ring_","pinky_"]:
  if name.begins_with(prefix):return true
 return false
static func globals(sk:Skeleton3D)->Array:
 var result:=[]
 for i in sk.get_bone_count():result.append(sk.get_bone_global_pose(i))
 return result
static func transform_error(a:Transform3D,b:Transform3D)->float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
static func rotation_error(a:Basis,b:Basis)->float:
 # Same reviewed stable metric as state152. The .001-rad tolerance is unchanged.
 var q:=a.orthonormalized().get_rotation_quaternion().normalized().inverse()*b.orthonormalized().get_rotation_quaternion().normalized()
 return 2.0*atan2(Vector3(q.x,q.y,q.z).length(),absf(q.w))
static func palm_frame(sk:Skeleton3D,poses:Array,side:String)->Transform3D:
 var a:=sk.get_bone_rest(sk.find_bone("index_01_"+side)).origin
 var b:=sk.get_bone_rest(sk.find_bone("pinky_01_"+side)).origin
 var across:=(a-b).normalized()
 var along:=((a+b)*0.5).slide(across).normalized()
 var sign_side:=-1.0 if side=="l" else 1.0
 var out:=along.cross(across).normalized()*sign_side
 across*=sign_side
 var hand:Transform3D=poses[sk.find_bone("hand_"+side)]
 var frame:=hand.basis*Basis(out,along,across)
 var basis:=Basis(frame.y,-frame.z,-frame.x).orthonormalized() if side=="l" else Basis(frame.y,frame.z,frame.x).orthonormalized()
 return Transform3D(basis,hand*(along*0.087-out*0.025))
static func fingers_error(sk:Skeleton3D,poses:Array,side:String)->float:
 var maximum:=0.0
 for finger in ["thumb","index","middle","ring","pinky"]:
  for joint in 3:
   var bone:=sk.find_bone(finger+"_%02d_"%(joint+1)+side)
   var parent:=sk.get_bone_parent(bone)
   var local:Basis=(poses[parent] as Transform3D).basis.inverse()*(poses[bone] as Transform3D).basis
   var angle:float=([0.36,0.64,0.64] if finger=="thumb" else [1.02,1.30,0.92])[joint]
   var expected:=sk.get_bone_rest(bone).basis*Basis(Vector3.RIGHT,angle)
   maximum=maxf(maximum,rotation_error(expected,local))
 return maximum
static func material_alpha(weapon:Node3D)->Dictionary:
 var minimum:=1.0;var maximum:=0.0;var count:=0
 if not is_instance_valid(weapon):return {"minimum":0.0,"maximum":0.0,"surfaces":0}
 for child in weapon.find_children("*","MeshInstance3D",true,false):
  var mesh:=child as MeshInstance3D
  if mesh.mesh==null:continue
  for surface in mesh.mesh.get_surface_count():
   var material:=mesh.get_active_material(surface)
   var alpha:float=material.albedo_color.a if material is BaseMaterial3D else 1.0
   minimum=minf(minimum,alpha);maximum=maxf(maximum,alpha);count+=1
 return {"minimum":minimum,"maximum":maximum,"surfaces":count}
static func hand_state(sk:Skeleton3D,poses:Array,weapon:Node3D,side:String)->Dictionary:
 var alpha:=material_alpha(weapon)
 var displayed:bool=is_instance_valid(weapon) and weapon.is_visible_in_tree() and alpha.maximum>0.0
 var actual:=palm_frame(sk,poses,side)
 return {"displayed":displayed,"alpha":alpha,"actual":actual,"palm_error":actual.origin.distance_to(weapon.transform.origin) if displayed else 0.0,"axis_error":rotation_error(actual.basis,weapon.basis) if displayed else 0.0,"finger_error":fingers_error(sk,poses,side) if displayed else 0.0,"finite":weapon.transform.is_finite() if displayed else true,"determinant":weapon.basis.determinant() if displayed else 1.0}
static func hand_safe(state:Dictionary)->bool:
 return not state.displayed or (state.palm_error<0.003 and state.axis_error<0.001 and state.finger_error<0.001 and state.finite and state.determinant>0.999)
static func motion_sample(sk:Skeleton3D,poses:Array,source_poses:Array,weapon:Node3D,side:String,root_world:Vector3,mode:String,owner:String,carry_mode:String)->Dictionary:
 var hand:Transform3D=poses[sk.find_bone("hand_"+side)]
 return {"mode":mode,"owner":owner,"carry_mode":carry_mode,"hilt_world":weapon.global_position,"tip_world":weapon.get_node("Tip").global_position,"root_world":root_world,"hand_relative":hand.affine_inverse()*weapon.transform,"source_chest":sk.global_transform*(source_poses[sk.find_bone("spine_03")] as Transform3D),"source_shoulder":sk.global_transform*(source_poses[sk.find_bone("upperarm_"+side)] as Transform3D)}
static func motion_delta(previous:Dictionary,current:Dictionary)->Dictionary:
 var chest_transport:Transform3D=current.source_chest*(previous.source_chest as Transform3D).affine_inverse()
 var shoulder_transport:Transform3D=current.source_shoulder*(previous.source_shoulder as Transform3D).affine_inverse()
 var transfer_modes:=["equip","held_return","climb_display"]
 return {"hilt_root_step":(current.hilt_world-current.root_world).distance_to(previous.hilt_world-previous.root_world),"tip_root_step":(current.tip_world-current.root_world).distance_to(previous.tip_world-previous.root_world),"hilt_world_step":current.hilt_world.distance_to(previous.hilt_world),"tip_world_step":current.tip_world.distance_to(previous.tip_world),"hand_relative_error":transform_error(previous.hand_relative,current.hand_relative),"tip_chest_transport_residual":current.tip_world.distance_to(chest_transport*previous.tip_world),"tip_shoulder_transport_residual":current.tip_world.distance_to(shoulder_transport*previous.tip_world),"mode_handoff":current.mode!=previous.mode or current.owner!=previous.owner or current.carry_mode!=previous.carry_mode,"transfer_window":current.mode in transfer_modes or previous.mode in transfer_modes,"previous_mode":previous.mode,"mode":current.mode,"previous_owner":previous.owner,"owner":current.owner}
