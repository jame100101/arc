extends SceneTree
const Target = preload("res://scripts/game/melee_target.gd")
class ContactFixture extends Node3D:
 var player := Node3D.new()
 var impacts := 0
 func impact(_point:Vector3,_color:Color) -> void:impacts+=1
var passed:=0
var failed:=0
func check(ok:bool,label:String) -> void:
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func _initialize() -> void:run.call_deferred()
func run() -> void:
 var combat:=ContactFixture.new();root.add_child(combat);combat.add_child(combat.player)
 var target:=Target.new();target.combat=combat;combat.add_child(target);target.set_physics_process(false)
 target.anim_player.speed_scale=0.0
 check(target.character.scene_file_path=="res://assets/characters/ubc_male/ubc_male.scn","Exact controlled-player character scene")
 check(target.skeleton.get_bone_count()==65 and target._bone_shapes.size()==10,"Complete skeleton and body/head/limb hit volumes")
 var spine:int=target.skeleton.find_bone("spine_03")
 var foot:int=target.skeleton.find_bone("foot_l")
 target.reset_target()
 var rest:Quaternion=target.skeleton.get_bone_pose_rotation(spine)
 var foot_rest:Transform3D=target.skeleton.get_bone_global_pose(foot)
 var origin:Transform3D=target.transform
 var id:=0
 for hz in [30,60,120]:
  for direction in [Vector3.FORWARD,Vector3.BACK,Vector3.RIGHT]:
   target.reset_target();combat.player.position=-direction*2;id+=1
   check(target.receive_hit(140,id,target.to_global(Vector3(.25,1.3,.1))),"Accepted contact %d Hz %s"%[hz,direction])
   check(rest.angle_to(target.skeleton.get_bone_pose_rotation(spine))>.03,"Immediate articulated spine flinch")
   var pose:Quaternion=target.skeleton.get_bone_pose_rotation(spine)
   var hp:int=target.health;var impacts:int=combat.impacts
   check(not target.receive_hit(140,id,Vector3.ZERO) and target.health==hp and impacts==combat.impacts and pose.is_equal_approx(target.skeleton.get_bone_pose_rotation(spine)),"Duplicate attack does not damage or restart reaction")
   var planted:=true;var aligned:=true
   for tick in hz:
    target._physics_process(1.0/hz)
    planted=planted and target.transform.is_equal_approx(origin) and target.skeleton.get_bone_global_pose(foot).is_equal_approx(foot_rest)
    var skel_to_body:Transform3D=target.global_transform.affine_inverse()*target.skeleton.global_transform
    for entry in target._bone_shapes:
     var a:Vector3=skel_to_body*target.skeleton.get_bone_global_pose(entry.from).origin
     var b:Vector3=skel_to_body*target.skeleton.get_bone_global_pose(entry.to).origin
     var center:Vector3=(a+b)*.5+(b-a).normalized()*entry.extra*.5
     aligned=aligned and entry.node.position.distance_to(center)<.00001
   check(planted and aligned,"Root and feet planted; all colliders follow animated joints")
   check(rest.is_equal_approx(target.skeleton.get_bone_pose_rotation(spine)),"Reaction settles exactly to idle")
 target.reset_target();id+=1;target.receive_hit(700,id,target.to_global(Vector3(0,1.7,0)))
 check(target.health==0 and target.collision_layer==0 and target._hit_region=="head","Head reaction and depleted target disables collision")
 check(not target.receive_hit(1,id+1,Vector3.ZERO),"Depleted target cannot take more hits")
 for i in 241:target._physics_process(1.0/60)
 check(target.health==target.max_health and target.collision_layer==8 and target.respawn_time==0,"Four-second automatic reset restores target")
 target.receive_hit(140,id+2,Vector3.ZERO);target.reset_target()
 check(rest.is_equal_approx(target.skeleton.get_bone_pose_rotation(spine)) and target._recoil_elapsed==target.RECOIL_DURATION,"Manual reset clears active skeletal response")
 check(not target.receive_hit(0,id+3,Vector3.ZERO),"Zero damage rejected")
 combat.queue_free();await process_frame
 print("RESULT|HUMANOID_TARGET|passed=%d|failed=%d"%[passed,failed]);quit(1 if failed else 0)
