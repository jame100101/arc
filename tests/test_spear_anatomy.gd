extends SceneTree
## Dedicated current SINGLE-HAND spear regression. Final skeleton poses, 60Hz.
## Geometric gates complement, and never replace, rendered full-armor review.
const Anatomy=preload("res://scripts/player/melee_grip_anatomy.gd")
var model:CharacterAnimator
var failures:Array=[]
var results:Dictionary={}
var context:=""
var frame:=0
func _initialize():run.call_deferred()
func run():
 var world:=Node3D.new();root.add_child(world)
 model=CharacterAnimator.new();world.add_child(model);model.set_process(false)
 model.anim_tree.active=false;model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 await process_frame
 for gait in ["idle","walk","jog","sprint","crouch_idle","crouch_walk"]:
  for shield in [false,true]:
   context=gait+("_shield" if shield else "_solo")
   model.melee_pose.inspection_progress=-1.0
   model.melee_pose.set_combat_state("spear",false,shield,"idle",0.0,true)
   for i in 40:await sample(gait,false)
   for i in 60:await sample(gait)
   for cycle in 2:
    for phase in ["windup","attack","recovery"]:
     var count:int={"windup":17,"attack":15,"recovery":25}[phase]
     for i in count:
      model.melee_pose.set_combat_state("spear",false,shield,phase,float(i)/(count-1),true)
      await sample(gait)
   model.melee_pose.set_combat_state("spear",false,shield,"block",0.0,true)
   for i in 40:await sample(gait)
   model.melee_pose.set_combat_state("spear",false,shield,"idle",0.0,true)
   for i in 40:await sample(gait)
 context="inspect_main"
 model.melee_pose.set_combat_state("spear",false,true,"idle",0.0,true)
 for i in 40:await sample("idle",false)
 for i in 145:
  model.melee_pose.inspection_progress=float(i)/144
  await sample("idle")
 model.melee_pose.inspection_progress=-1.0
 context="inspect_shield"
 model.melee_pose.inspection_hand="off"
 for i in 145:
  model.melee_pose.inspection_progress=float(i)/144
  await sample("idle")
 model.melee_pose.inspection_progress=-1.0
 model.melee_pose.inspection_hand="main"
 context="obstruction_guard"
 model.melee_pose.blocked_pose=true
 for i in 70:await sample("idle")
 model.melee_pose.blocked_pose=false
 for i in 70:await sample("idle")
 print("SPEAR_METRICS|",JSON.stringify(results))
 print("RESULT|SPEAR_ANATOMY|samples=",frame,"|failures=",failures.size())
 var out:="res://verification/spear-anatomy/regression.json"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 FileAccess.open(out,FileAccess.WRITE).store_string(JSON.stringify({"samples":frame,"metrics":results,"failures":failures},"  "))
 quit(1 if not failures.is_empty() else 0)
func sample(clip:String,validate:bool=true):
 model.skeleton.reset_bone_poses()
 if model.anim_player.current_animation!=clip:model.anim_player.play(clip)
 model.anim_player.seek(fmod(frame/60.0,model.anim_player.get_animation(clip).length),true)
 model.skeleton.advance(1.0/60.0)
 await process_frame
 frame+=1
 if not validate:return
 var sk:=model.skeleton
 var poses:Array=model._final_pose
 var h:Transform3D=poses[sk.find_bone("hand_r")]
 var e:Transform3D=poses[sk.find_bone("lowerarm_r")]
 var relative:Basis=e.basis.inverse()*h.basis*sk.get_bone_rest(sk.find_bone("hand_r")).basis.inverse()
 var angle:=rad_to_deg(Quaternion.IDENTITY.angle_to(relative.get_rotation_quaternion()))
 var a:=Anatomy.profile(sk,"r")
 var distal:Vector3=(h.basis*a.distal).normalized()
 var flex:=rad_to_deg(acos(clampf((h.origin-e.origin).normalized().dot(distal),-1,1)))
 var thumb_axis:Vector3=(h.basis*a.indexward).normalized()
 var forward:float=thumb_axis.dot(model.melee_pose.weapon.basis.y)
 var grip:float=model.melee_pose.grip_error_right
 var left_angle:=0.0
 if model.melee_pose.has_shield:
  var lh:Transform3D=poses[sk.find_bone("hand_l")]
  var le:Transform3D=poses[sk.find_bone("lowerarm_l")]
  var left_relative:Basis=le.basis.inverse()*lh.basis*sk.get_bone_rest(sk.find_bone("hand_l")).basis.inverse()
  left_angle=rad_to_deg(Quaternion.IDENTITY.angle_to(left_relative.get_rotation_quaternion()))
 var r:Dictionary=results.get(context,{"wrist_max_deg":0.0,"palm_forearm_max_deg":0.0,"grip_max_m":0.0,"thumb_forward_min":1.0})
 r.shield_wrist_max_deg=maxf(r.get("shield_wrist_max_deg",0.0),left_angle)
 r.wrist_max_deg=maxf(r.wrist_max_deg,angle);r.palm_forearm_max_deg=maxf(r.palm_forearm_max_deg,flex)
 r.grip_max_m=maxf(r.grip_max_m,grip);r.thumb_forward_min=minf(r.thumb_forward_min,forward)
 results[context]=r
 if left_angle>60.0 or angle>55.0 or flex>70.0 or grip>0.003 or forward<0.70 or model.melee_pose.two_handed or model.melee_pose.dual_wield:
  var failure={"context":context,"phase":model.melee_pose.phase,"p":model.melee_pose.progress,"frame":frame,"wrist":angle,"shield_wrist":left_angle,"palm":flex,"grip":grip,"thumb":forward}
  if model.melee_pose.has_shield:
   failure.left_hand=str((poses[sk.find_bone("hand_l")] as Transform3D).origin)
   failure.left_elbow=str((poses[sk.find_bone("lowerarm_l")] as Transform3D).origin)
   failure.left_shoulder=str((poses[sk.find_bone("upperarm_l")] as Transform3D).origin)
   failure.shield=str(model.melee_pose.shield_visual.transform)
  failures.append(failure)
  if failures.size()<15:push_error("FAIL|SPEAR|"+JSON.stringify(failure))
