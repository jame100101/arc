extends "res://tools/record_dual_sword_inputs.gd"
## Exact original input-history regression for one continuously visible sword
## while X equipment preparation is interrupted by the original V roll.
## This inherits the existing actual-input checks and adds eight focused checks.
var basis_rows:Array=[]
var prior_basis:Dictionary={}
var basis_focused_passed:=0
var basis_focused_failed:=0
var basis_reported:=false
func _initialize():
 screenshots=false
 compact=true
 combat_only=true
 super._initialize()
func after_arms():
 super.after_arms()
 if not sample_enabled or segment!="pending_equip_roll_interruption":return
 var pose=model.melee_pose
 var right:Transform3D=pose.weapon.transform
 var palm:Transform3D=pose._pose_from_source_hand(model.skeleton,"r")
 var source_hand:Transform3D=arm_before[model.skeleton.find_bone("hand_r")]
 var row:Dictionary={"frame":Engine.get_process_frames(),"mode":pose._dual_pose._mode,"anim_state":model.anim_state,"ready":pose.is_dual_combat_ready(),"right_visible":pose.weapon.is_visible_in_tree(),"left_visible":pose.off_weapon.is_visible_in_tree(),"palm_error_m":palm.origin.distance_to(right.origin),"axis_error_rad":stable_rotation_error(palm.basis,right.basis),"nonarm_error":latest_nonarm_error,"attack_id":mission.melee.attack_id,"hits":mission.melee.hit_count,"right":evidence_serializer.plain(right),"source_hand":evidence_serializer.plain(source_hand)}
 if not prior_basis.is_empty() and row.right_visible and prior_basis.visible:
  row.rotation_deg=rad_to_deg(stable_rotation_error(prior_basis.basis,right.basis))
  row.source_rotation_deg=rad_to_deg(stable_rotation_error(prior_basis.source,source_hand.basis))
 prior_basis={"basis":right.basis,"source":source_hand.basis,"visible":row.right_visible}
 basis_rows.append(row)
func focused(ok:bool,title:String):
 if ok:basis_focused_passed+=1
 else:basis_focused_failed+=1
 super.check(ok,"Pending basis: "+title)
func check(ok:bool,title:String):
 super.check(ok,title)
 if title!="ordinary dual combat never starts before actual grip acquisition" or basis_reported:return
 basis_reported=true
 var peak:=0.0;var grip:=0.0;var axis:=0.0;var body:=0.0;var mixed:=0;var roll:=0;var hidden_left:=true;var ready_in_roll:=false
 for r in basis_rows:
  peak=maxf(peak,float(r.get("rotation_deg",0.0)))
  if r.right_visible:
   grip=maxf(grip,r.palm_error_m);axis=maxf(axis,r.axis_error_rad)
  body=maxf(body,r.nonarm_error)
  if r.anim_state=="roll":
   roll+=1
   if r.right_visible and not r.left_visible:mixed+=1
   hidden_left=hidden_left and not r.left_visible
   ready_in_roll=ready_in_roll or r.ready
 focused(basis_rows.size()>=60,"captures at least 60 actual final-pose updates")
 focused(roll>=20,"original physical roll actually runs")
 focused(mixed>=20,"existing right remains visible while left is still pending")
 focused(peak<=25.0+0.0001,"displayed right orientation never exceeds unchanged 25 degree inspection budget")
 focused(grip<0.003 and axis<0.001,"displayed sword remains on the actual palm and axis")
 focused(body<0.00001,"all original non-arm body matrices remain exact")
 focused(hidden_left and not ready_in_roll,"pending left never appears or authorizes combat during roll")
 focused(not basis_rows.is_empty() and basis_rows.back().ready,"equipment preparation completes with real public readiness")
 var f:=FileAccess.open(out+"/pending-roll-basis.json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"passed":basis_focused_passed,"failed":basis_focused_failed,"max_rotation_deg":peak,"max_palm_error_m":grip,"max_axis_error_rad":axis,"max_nonarm_error":body,"helper_sha256":FileAccess.get_sha256("res://scripts/player/melee_dual_sword_pose.gd"),"rows":basis_rows},"  "));f.close()
 print("PENDING_BASIS_RESULT|passed=%d|failed=%d|peak_deg=%.9f"%[basis_focused_passed,basis_focused_failed,peak])
