extends SceneTree
## Replacement for the retired physical back-draw ownership fixture.
## Actual modifier execution and actual wrist-axis perturbation are retained.
## The new item is hidden until received; an already received item stays hand-owned.
const Evidence=preload("res://tests/dual_equipment_evidence.gd")
class PerturbedPose extends MeleePoseModifier:
 var perturb_left:=false
 func _pose_grip(sk:Skeleton3D,side:String,grip:Vector3,wb:Basis)->void:
  super._pose_grip(sk,side,grip,wb)
  if perturb_left and side=="l":
   var hand:=sk.find_bone("hand_l")
   _set_global_basis(sk,hand,sk.get_bone_global_pose(hand).basis*Basis(Vector3.UP,0.02))
var model:CharacterAnimator
var pose:PerturbedPose
var observed:Array=[]
var passed:=0
var failed:=0
func _initialize():run.call_deferred()
func check(ok:bool,label:String,detail:=""):
 if ok:passed+=1
 else:failed+=1
 print(("PASS|" if ok else "FAIL|")+label+"|"+detail)
func sample(action:String="idle",dual:bool=true,kind:String="sword",enabled:bool=true):
 model.skeleton.reset_bone_poses()
 model.anim_player.play("roll" if action=="roll" else "idle")
 model.anim_player.seek(0.37,true)
 model.anim_state=action
 pose.set_combat_state(kind,false,false,"idle",0.0,enabled,enabled,0,false,0.0,dual,"r",-1)
 model.skeleton.advance(1.0/60.0)
 await process_frame
func hand(side:String)->Dictionary:
 var visual:Node3D=pose.weapon if side=="r" else pose.off_weapon
 return Evidence.hand_state(model.skeleton,observed,visual,side)
func both_owned_visible()->bool:
 var state:Dictionary=pose._dual_pose.acquisition_state()
 return state.hands.has("r") and state.hands.has("l") and state.hands.r.owner=="hand" and state.hands.l.owner=="hand" and hand("r").displayed and hand("l").displayed
func actual_grips_safe()->bool:
 return Evidence.hand_safe(hand("r")) and Evidence.hand_safe(hand("l"))
func wait_received()->bool:
 for frame in 240:
  if both_owned_visible():return true
  await sample()
 return false
func wait_ready()->bool:
 for frame in 240:
  if pose.is_dual_combat_ready():return both_owned_visible() and actual_grips_safe()
  await sample()
 return false
func run():
 model=CharacterAnimator.new();root.add_child(model);model.set_process(false)
 model.anim_tree.active=false
 model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.melee_pose.free()
 pose=PerturbedPose.new();pose.name="EquipmentOwnershipFaultFixture";pose.animator=model
 model.melee_pose=pose;model.skeleton.add_child(pose)
 pose.modification_processed.connect(func():observed=Evidence.globals(model.skeleton))
 await process_frame
 await sample()
 check(not hand("r").displayed and not hand("l").displayed and not pose.is_dual_combat_ready(),"Fresh new inventory items remain hidden while actual empty hands prepare")
 check(await wait_received(),"Both new items receive hand ownership within 240 actual modifier updates")
 check(not pose.is_dual_combat_ready() and actual_grips_safe(),"First actual closed aligned grip display precedes final combat readiness")
 pose.perturb_left=true
 await sample()
 var disturbed:Dictionary=pose._dual_pose.acquisition_state()
 var prior_weapon:Transform3D=pose.off_weapon.transform
 check(disturbed.hands.l.axis_error_rad>0.001 and not disturbed.hands.l.grasp_aligned and not pose.is_dual_combat_ready(),"Actual .02-rad output wrist fault vetoes acquisition completion",str(disturbed.hands.l))
 pose.perturb_left=false
 await sample()
 var restored:Dictionary=pose._dual_pose.acquisition_state()
 check(restored.evaluation_time_s>disturbed.evaluation_time_s and both_owned_visible(),"Transient receive-alignment loss never rewinds equipment time or revokes visible hand ownership")
 check(pose.off_weapon.transform.origin.distance_to(prior_weapon.origin)<0.075 and actual_grips_safe(),"Restored output wrist keeps continuous actual attached weapon contact")
 pose.perturb_left=true
 var monotonic:=true;var owned:=true;var never_ready:=true
 var previous_time:float=restored.evaluation_time_s
 var final_times:Array=[]
 for frame in 100:
  await sample()
  var state:Dictionary=pose._dual_pose.acquisition_state()
  monotonic=monotonic and float(state.evaluation_time_s)>=previous_time
  previous_time=state.evaluation_time_s
  owned=owned and both_owned_visible() and actual_grips_safe()
  never_ready=never_ready and not pose.is_dual_combat_ready()
  if frame>=80:final_times.append(previous_time)
 check(monotonic and owned,"Persistent receive-alignment fault cannot hide or revoke acquired visible items")
 var settled_clock:bool=not final_times.is_empty() and final_times.all(func(t):return absf(float(t)-previous_time)<0.0000001)
 check(never_ready and settled_clock,"Completed equipment preparation stays unready while actual intended alignment fails")
 pose.perturb_left=false
 await sample()
 check(pose.is_dual_combat_ready() and both_owned_visible() and actual_grips_safe(),"Restoring actual final alignment grants genuine readiness")
 await sample("roll")
 check(both_owned_visible() and actual_grips_safe() and not pose.is_dual_combat_ready(),"Original roll retains acquired visible hand ownership and blocks combat readiness")
 check(await wait_ready(),"Native return from roll regains actual grip readiness within 240 updates")
 # Public equipment change, not an unused private reset method.
 await sample("idle",false)
 await sample()
 check(hand("r").displayed and not hand("l").displayed and not pose.is_dual_combat_ready(),"Public singlehand-to-dual selection retains the existing right sword and makes only the new item pending")
 pose.perturb_left=true
 var pending_safe:=true
 for frame in 100:
  await sample()
  pending_safe=pending_safe and hand("r").displayed and not hand("l").displayed and not pose.is_dual_combat_ready()
 check(pending_safe,"Unconfirmed actual new-item grasp cannot expose the pending left item or enable combat")
 pose.perturb_left=false
 check(await wait_ready(),"Confirmed new-item receive exposes actual closed grips and restores readiness within 240 updates")
 await sample("idle",false,"",false)
 check(not pose.dual_wield and not pose.is_dual_combat_ready() and (not is_instance_valid(pose.weapon) or not pose.weapon.is_visible_in_tree()) and not pose.off_weapon.is_visible_in_tree(),"Public equipment removal leaves no visible stale dual item or readiness")
 print("DUAL_EQUIPMENT_OWNERSHIP|passed=%d|failed=%d"%[passed,failed])
 quit(1 if failed else 0)
