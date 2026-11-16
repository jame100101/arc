extends SceneTree
var mission:Node3D
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label)
func ticks(n:int):
 for i in n:await physics_frame;await process_frame
func run():
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 var gun:Node3D=mission.firearm
 await ticks(30);gun.equip();await ticks(40)
 var sk:Skeleton3D=gun.pose.get_skeleton()
 var rig:CameraRig=mission.player.get_node("CameraRig")
 Input.action_press("aim")
 for crouch in [false,true]:
  if crouch:Input.action_press("crouch")
  for pitch in [-0.35,0.0,0.35]:
   rig.pitch=pitch;await ticks(40)
   print("ADS_SAMPLE|",crouch,"|",pitch,"|",gun.pose.debug_state())
   check(gun.pose.right_error<0.01 and gun.pose.left_error<0.01,"Both grips %s/%s"%[crouch,pitch])
   check(gun.pose.eye_line_error<0.018,"Eye line inside 18mm optic aperture %s/%s"%[crouch,pitch])
   check(gun.pose.eye_relief>0.10,"Eye remains behind rear sight %s/%s"%[crouch,pitch])
   check(gun.pose.gaze_error<0.001,"Gaze follows sight axis %s/%s"%[crouch,pitch])
   var head:=sk.find_bone("Head")
   check(gun.pose.head_rest_error<0.001,"Head stays rigid to neck %s/%s"%[crouch,pitch])
 Input.action_release("aim");Input.action_release("crouch");await ticks(40)
 check(gun.pose.aim_blend==0,"Release fully lowers")
 mission.queue_free();await ticks(3);print("RESULT|",passed,"|",failed);quit(1 if failed else 0)
