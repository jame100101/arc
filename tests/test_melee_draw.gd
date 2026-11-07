extends SceneTree
## Regression for the real carry origin and staged support-hand acquisition.
## This is not a triangle-clearance test; run the mesh exporter separately.
var checks:=0
var failures:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 checks+=1
 if not ok:failures+=1
 print(("PASS|" if ok else "FAIL|")+label)
func run():
 var world:=Node3D.new();root.add_child(world)
 var pc:=PlayerController.new();pc.process_mode=Node.PROCESS_MODE_DISABLED;pc.input_enabled=false;pc.collision_layer=0
 var shape:=CollisionShape3D.new();shape.name="CollisionShape3D";shape.shape=CylinderShape3D.new();pc.add_child(shape);world.add_child(pc)
 var floor_body:=StaticBody3D.new();floor_body.collision_layer=1
 var floor_shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(20,0.1,20);floor_shape.shape=box;floor_shape.position.y=-0.05;floor_body.add_child(floor_shape);world.add_child(floor_body)
 await physics_frame
 for kind in ["sword","axe"]:
  var model:=CharacterAnimator.new();world.add_child(model);model.set_process(false);model.anim_tree.active=false
  model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
  model._pc=pc
  await process_frame
  for i in 60:
   model.skeleton.reset_bone_poses();model.anim_player.play("idle");model.anim_player.seek(i/60.0,true)
   model.melee_pose.set_combat_state(kind,true,false,"idle",0,false,true)
   model.skeleton.advance(1.0/60.0);await process_frame
  check(model.melee_pose.carry_mode=="hand" and model.melee_pose._carry_t==1.0,kind+" starts from settled real carry")
  model._pc=null
  var origin:=Transform3D.IDENTITY
  var max_origin_drift:=0.0
  var max_right_error:=0.0
  var max_acquired_error:=0.0
  var saw_open_support:=false
  var max_tip_step:=0.0
  var previous_tip:=Vector3.ZERO
  for i in 45:
   model.skeleton.reset_bone_poses();model.anim_player.play("idle");model.anim_player.seek((i+60)/60.0,true)
   model.melee_pose.set_combat_state(kind,true,false,"idle",0,true,true)
   model.skeleton.advance(1.0/60.0);await process_frame
   var pose:=model.melee_pose
   if i==0:origin=pose._draw_left_local
   max_origin_drift=maxf(max_origin_drift,origin.origin.distance_to(pose._draw_left_local.origin))
   max_right_error=maxf(max_right_error,pose.grip_error_right)
   if pose._support_grip_weight<0.2 and pose.grip_error_left>0.05:saw_open_support=true
   if pose._support_grip_weight>=0.999:max_acquired_error=maxf(max_acquired_error,pose.grip_error_left)
   var tip:=pose.get_weapon_tip_world()
   if i>0:max_tip_step=maxf(max_tip_step,tip.distance_to(previous_tip))
   previous_tip=tip
  check(max_origin_drift<0.000001,kind+" captured carry origin does not follow the combat animation")
  check(saw_open_support,kind+" support hand reaches before claiming grip contact")
  check(max_right_error<0.003,kind+" leading hand stays attached through draw")
  check(max_acquired_error<0.003,kind+" acquired support hand reaches the rigid marker")
  check(max_tip_step<0.40,kind+" weapon return has no transfer teleport")
  check(model.melee_pose._carry_previous=="combat" and model.melee_pose._support_grip_weight==1.0,kind+" draw completes normally")
  model.queue_free();await process_frame
 print("MELEE_DRAW|checks=",checks,"|failures=",failures)
 quit(1 if failures else 0)
