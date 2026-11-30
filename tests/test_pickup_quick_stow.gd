extends "res://tests/test_contact_pickup.gd"
## Actual-E regression for explicit quick stow and retained-shield cancellation.
var watching:=false
var saw_visible_before_release:=false
var saw_hidden_after_release:=false
var early_transfer:=false
var leaked_visible:=false
var lift_hidden:=false
var max_cancel_shield_gap:=0.0
var retained_shield_relation:=Transform3D.IDENTITY
func place(kind:String):
 for candidate in combat.targets:
  if candidate.weapon==kind:target=candidate
 var pos:Vector3=player.global_position+sk.global_basis*Vector3(0,0,0.65);pos.y=0
 target.body.global_position=pos;target.point=pos+Vector3.UP*0.35
 await ticks(5)
func observe():
 if not watching:
  if combat.off_hand=="shield" and motion.mode=="" and is_instance_valid(model.melee_pose.shield_visual):
   # SkeletonModifier poses are only final inside its processed signal.
   # Reading the reverted source skeleton between frames gives a false anchor.
   retained_shield_relation=sk.get_bone_global_pose(sk.find_bone("hand_l")).affine_inverse()*model.melee_pose.shield_visual.transform
  return
 var gear:Node3D=model.melee_pose.weapon
 if motion.mode=="reach":
  if motion.hold_progress<=0.18:saw_visible_before_release=saw_visible_before_release or gear.visible
  else:
   saw_hidden_after_release=saw_hidden_after_release or not gear.visible
   leaked_visible=leaked_visible or gear.visible
  early_transfer=early_transfer or target.taken or combat._find("sword")>=0
 if motion.mode=="lift":lift_hidden=lift_hidden or not gear.visible
 if motion.mode=="cancel":
  var hand:=sk.get_bone_global_pose(sk.find_bone("hand_l"))
  max_cancel_shield_gap=maxf(max_cancel_shield_gap,(hand*retained_shield_relation).origin.distance_to(model.melee_pose.shield_visual.transform.origin))
func run():
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;player=mission.player;model=player.get_node("Model");motion=model.pickup_motion;sk=model.skeleton
 motion.modification_processed.connect(observe)
 await ticks(20);await prepare("spear")
 press(KEY_E,true);await ticks(150);press(KEY_E,false);await ticks(25)
 check(combat.main_hand=="spear","actual E seeds original spear")
 await place("shield");press(KEY_E,true);await ticks(150);press(KEY_E,false);await ticks(25)
 check(combat.off_hand=="shield","actual E seeds independent shield")
 await place("sword")
 watching=true;press(KEY_E,true);await ticks(5);press(KEY_E,false);await ticks(36)
 press(KEY_W,true);await ticks(4);press(KEY_W,false);await ticks(30)
 check(saw_visible_before_release,"old spear remains visibly held before release")
 check(saw_hidden_after_release and not leaked_visible,"old spear quick-stows at release without visible floating transit")
 check(not early_transfer and not target.taken,"cancelled reach never acquires new sword")
 check(combat.main_hand=="spear" and combat.off_hand=="shield" and combat.items.size()==2,"cancel preserves both original equipment items")
 check(not motion.is_busy() and model.melee_pose.weapon.visible,"cancel return restores old main weapon visibility")
 check(model.melee_pose.shield_visual.visible,"retained shield stays visible")
 check(max_cancel_shield_gap<0.00001,"retained shield remains on actual palm throughout cancellation")
 watching=false;await place("sword");await ticks(25);watching=true
 press(KEY_E,true);await ticks(150);press(KEY_E,false);await ticks(30)
 check(target.taken and combat.main_hand=="sword","re-press performs real sword pickup after cancellation")
 check(combat._find("spear")>=0 and combat.off_hand=="shield","successful swap preserves old spear and independent shield")
 check(not lift_hidden and model.melee_pose.weapon.visible and not motion.is_busy(),"new weapon is visible through lift and settled carry")
 print("QUICK_STOW_METRIC|cancel_shield_gap_m=",max_cancel_shield_gap)
 print("RESULT|PICKUP_QUICK_STOW|passed=",checks-failures,"|failed=",failures)
 clear_input();quit(0 if failures==0 else 1)
