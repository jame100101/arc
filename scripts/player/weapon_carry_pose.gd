class_name WeaponCarryPose
extends RefCounted
## Layer on original gait before source-hand weapon transform. Right arm only.
static func apply(sk: Skeleton3D, speed: float) -> void:
 var u:=sk.find_bone('upperarm_r');var l:=sk.find_bone('lowerarm_r');var h:=sk.find_bone('hand_r')
 var moving:=smoothstep(0.1,5.5,speed)
 var shoulder:=sk.get_bone_global_pose(u).origin
 var elbow:=sk.get_bone_global_pose(l).origin
 var wrist:=sk.get_bone_global_pose(h).origin
 var base_upper:=(elbow-shoulder).normalized()
 var upper:=Vector3(-0.36,-0.93,lerpf(0.20,0.38,moving)).normalized().lerp(base_upper,lerpf(0.22,0.32,moving)).normalized()
 _rotate(sk,u,Quaternion(base_upper,upper))
 elbow=sk.get_bone_global_pose(l).origin;wrist=sk.get_bone_global_pose(h).origin
 var forearm:=Vector3(-0.16,lerpf(-0.87,-0.85,moving),lerpf(-0.48,-0.50,moving)).normalized()
 var gait_forearm:=(wrist-elbow).normalized()
 forearm=forearm.lerp(gait_forearm,0.12).normalized()
 _rotate(sk,l,Quaternion(gait_forearm,forearm))
 var a:=sk.get_bone_rest(sk.find_bone('index_01_r')).origin
 var b:=sk.get_bone_rest(sk.find_bone('pinky_01_r')).origin
 var across:=(a-b).normalized()
 var along:=((a+b)*0.5).slide(across).normalized()
 var out:=along.cross(across).normalized()
 var long_axis:=forearm
 var shaft:=Vector3(0,-0.55,0.84).slide(long_axis).normalized()
 var back:=long_axis.cross(shaft).normalized()
 _set_basis(sk,h,Basis(back,long_axis,shaft)*Basis(out,along,across).inverse())
static func _rotate(sk: Skeleton3D,b:int,q:Quaternion)->void:
 _set_basis(sk,b,Basis(q)*sk.get_bone_global_pose(b).basis)
static func _set_basis(sk: Skeleton3D,b:int,basis:Basis)->void:
 var p:=sk.get_bone_parent(b)
 sk.set_bone_pose_rotation(b,(sk.get_bone_global_pose(p).basis.inverse()*basis).orthonormalized().get_rotation_quaternion())
