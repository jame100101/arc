extends "res://tests/test_dual_sword_final_qa_export.gd"
## Prior-frame lane transport must follow the current shoulder at every link.
## Full original native 60-Hz fixture; this adds assertions, never alters poses.
var previous_lanes:Dictionary={}
var previous_weapons:Dictionary={}
var previous_clip:=""
var handoff_checks:=0
var handoff_failures:=0
var maximum_transport_error:=0.0
var evidence:Array=[]
func lane_frame()->Basis:
 var sk:Skeleton3D=model.skeleton
 var across:Vector3=model._final_pose[sk.find_bone("upperarm_l")].origin-model._final_pose[sk.find_bone("upperarm_r")].origin
 across.y=0.0;across=across.normalized()
 return Basis.IDENTITY if clip.begins_with("crouch") else Basis(across,Vector3.UP,across.cross(Vector3.UP).normalized())
func capture_update(phase:String,p:float,combo:int,enabled:bool,stage:String):
 await super.capture_update(phase,p,combo,enabled,stage)
 var sk:Skeleton3D=model.skeleton
 var frame:=lane_frame()
 if clip!=previous_clip:previous_lanes.clear();previous_weapons.clear()
 for side in ["r","l"]:
  var visual:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
  var shoulder:Vector3=model._final_pose[sk.find_bone("upperarm_"+side)].origin
  if phase=="windup" and p==0.0 and combo>0 and previous_lanes.has(side):
   var expected:Transform3D=previous_lanes[side]
   expected.origin=shoulder+frame*expected.origin;expected.basis=frame*expected.basis
   var error:=expected.origin.distance_to(visual.transform.origin)
   var basis_error:=maxf(expected.basis.x.distance_to(visual.basis.x),maxf(expected.basis.y.distance_to(visual.basis.y),expected.basis.z.distance_to(visual.basis.z)))
   var held_error:=visual.transform.origin.distance_to((previous_weapons[side] as Transform3D).origin)
   maximum_transport_error=maxf(maximum_transport_error,maxf(error,basis_error))
   handoff_checks+=1
   if error>0.00001 or basis_error>0.00001:handoff_failures+=1
   evidence.append({"clip":clip,"combo":combo,"side":side,"position_error_m":error,"basis_axis_error":basis_error,"actual_hilt_step_m":held_error,"expected_transport_step_m":expected.origin.distance_to((previous_weapons[side] as Transform3D).origin)})
  var local:=visual.transform
  local.origin=frame.inverse()*(local.origin-shoulder);local.basis=frame.inverse()*local.basis
  previous_lanes[side]=local;previous_weapons[side]=visual.transform
 previous_clip=clip
func run():
 await super.run()
 print("HANDOFF_TRANSPORT_EVIDENCE|",JSON.stringify(evidence))
 print("RESULT|DUAL_HANDOFF_TRANSPORT|checks=",handoff_checks,"|failed=",handoff_failures,"|maximum_error=",maximum_transport_error)
 quit(1 if handoff_failures>0 or handoff_checks!=36 else 0)
