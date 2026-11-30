extends SceneTree
## Focused real-scene E-input pickup checks. Fixture placement is deliberate;
## no call to preview_pickup/acquire/pickup_from substitutes for player input.
const OUT := "res://verification/spear-pickup"
const LIMBS := [["upperarm_r","lowerarm_r"],["lowerarm_r","hand_r"],["upperarm_l","lowerarm_l"],["lowerarm_l","hand_l"],["thigh_r","calf_r"],["calf_r","foot_r"],["thigh_l","calf_l"],["calf_l","foot_l"]]
var mission: Node3D
var combat: Node3D
var player: PlayerController
var model: CharacterAnimator
var motion: WeaponPickupMotion
var sk: Skeleton3D
var target: Dictionary = {}
var checks := 0
var failures := 0
var rows: Array[Dictionary] = []
var check_rows: Array[Dictionary] = []
var source_lengths: Array[float] = []
var source_feet: Array[Vector3] = []
var sample: Dictionary = {}
var measuring := false
var commit_count := 0
var frame := 0
var start_position := Vector3.ZERO
var fixture_pose := Transform3D.IDENTITY

func _initialize() -> void: run.call_deferred()
func check(ok: bool,label: String) -> void:
 checks += 1
 if not ok: failures += 1
 check_rows.append({"pass":ok,"label":label})
 print(("PASS|" if ok else "FAIL|")+label)
func ticks(n: int) -> void:
 for i in n:
  await physics_frame
  await process_frame
  frame += 1
func frames(n: int) -> void:
 for i in n: await process_frame
func press(code: Key,down: bool) -> void:
 var event := InputEventKey.new()
 event.physical_keycode=code;event.keycode=code;event.pressed=down
 Input.parse_input_event(event)
func mouse(down: bool) -> void:
 var event := InputEventMouseButton.new()
 event.button_index=MOUSE_BUTTON_LEFT;event.pressed=down
 Input.parse_input_event(event)
func clear_input() -> void:
 for code in [KEY_E,KEY_W,KEY_A,KEY_D,KEY_S,KEY_TAB,KEY_ESCAPE]: press(code,false)
 mouse(false)
 for action in ["interact","move_forward","move_back","move_left","move_right","melee_attack","aim"]:Input.action_release(action)
func source_pose() -> void:
 if not measuring:return
 source_lengths.clear();source_feet.clear()
 for pair in LIMBS:
  source_lengths.append(sk.get_bone_global_pose(sk.find_bone(pair[0])).origin.distance_to(sk.get_bone_global_pose(sk.find_bone(pair[1])).origin))
 for side in ["r","l"]:source_feet.append(sk.get_bone_global_pose(sk.find_bone("foot_"+side)).origin)
func final_pose() -> void:
 if not measuring or sample.is_empty() or source_lengths.size()!=LIMBS.size():return
 for i in LIMBS.size():
  var pair: Array=LIMBS[i]
  var length := sk.get_bone_global_pose(sk.find_bone(pair[0])).origin.distance_to(sk.get_bone_global_pose(sk.find_bone(pair[1])).origin)
  sample.max_limb_length_delta_m=maxf(sample.max_limb_length_delta_m,absf(length-source_lengths[i]))
 for i in 2:
  var side: String=["r","l"][i]
  var foot := sk.get_bone_global_pose(sk.find_bone("foot_"+side)).origin
  sample.max_foot_delta_m=maxf(sample.max_foot_delta_m,foot.distance_to(source_feet[i]))
 sample.max_root_drift_m=maxf(sample.max_root_drift_m,player.global_position.distance_to(start_position))
 if motion.mode=="reach":
  sample.saw_reach=true
  sample.max_hold=maxf(sample.max_hold,motion.hold_progress)
  if motion.hold_progress>=0.98:sample.final_reach_gap_m=minf(sample.final_reach_gap_m,motion.contact_error)
  if combat._find(target.weapon)>=0 or target.taken:sample.early_inventory=true
  var visual: Node3D=target.body.get_child(0).get_child(0)
  sample.ground_drift_m=maxf(sample.ground_drift_m,visual.global_position.distance_to(fixture_pose.origin))
 if motion.mode=="lift":
  sample.saw_lift=true
  sample.max_lift_gap_m=maxf(sample.max_lift_gap_m,motion.contact_error)
 if motion.is_busy() and combat.phase!="idle":sample.attack_while_busy=true
func committed(id: String) -> void:
 if not measuring or id!=target.get("id",""):return
 commit_count+=1
 sample.commit_frame=frame
 sample.commit_gap_m=motion.contact_error
 sample.commit_hold=motion.hold_progress
 sample.committed_with_contact=motion.mode=="lift" and motion.contact_error<0.035
func prepare(kind: String,z:=0.65,x:=0.0) -> void:
 measuring=false;clear_input()
 var controls: Node=mission.get_node("FieldControls")
 if controls.menu_open:controls.set_menu_open(false)
 mission.cancel_interaction()
 combat.reset_for_run()
 player.teleport(Vector3(-2,0.04,12),PI)
 for item in combat.targets:
  item.body.global_position=Vector3(100,0,100)
  item.point=item.body.global_position+Vector3.UP*0.35
  if item.weapon==kind:target=item
 await ticks(45)
 var pos: Vector3=player.global_position+sk.global_basis*Vector3(x,0,z)
 pos.y=0.0
 target.body.global_position=pos;target.point=pos+Vector3.UP*0.35
 await ticks(3)
 fixture_pose=target.body.get_child(0).get_child(0).global_transform
 start_position=player.global_position;commit_count=0
 sample={"kind":kind,"forward_m":z,"lateral_m":x,"saw_reach":false,"saw_lift":false,"early_inventory":false,"attack_while_busy":false,"max_hold":0.0,"final_reach_gap_m":999.0,"commit_gap_m":999.0,"commit_frame":-1,"commit_hold":0.0,"committed_with_contact":false,"max_limb_length_delta_m":0.0,"max_foot_delta_m":0.0,"max_root_drift_m":0.0,"ground_drift_m":0.0,"max_lift_gap_m":0.0}
 measuring=true
func pickup_case(kind: String,z: float,x: float) -> void:
 await prepare(kind,z,x)
 var label := "%s z=%.2f x=%+.2f"%[kind,z,x]
 var reachable: bool=combat.can_reach_pickup(target)
 sample.reach_allowed=reachable
 check(mission._nearest_target().get("id","")==target.id,label+" real interaction selects the fixture")
 press(KEY_E,true)
 await ticks(50)
 check(combat._find(kind)<0 and not target.taken and target.visual.visible,label+" stays on floor before contact")
 await ticks(100)
 press(KEY_E,false);await ticks(25)
 if reachable:
  check(sample.saw_reach and sample.saw_lift and target.taken and combat._find(kind)>=0,label+" actual E reaches, grips, lifts and owns item")
  check(commit_count==1 and sample.committed_with_contact and sample.commit_hold>=0.98,label+" one ownership transfer occurs only at contact")
 else:
  check(not sample.saw_reach and not sample.saw_lift and not target.taken and combat._find(kind)<0,label+" unsupported placement is rejected before bending")
  check(commit_count==0 and mission._hold==0.0 and target.visual.visible,label+" rejected placement has no hold or ownership transfer")
 check(not sample.early_inventory and sample.ground_drift_m<0.00001,label+" no early inventory or ground-item motion")
 check(sample.max_limb_length_delta_m<0.00002,label+" limb lengths preserved")
 check(sample.max_root_drift_m<0.003,label+" controller does not teleport")
 check(sample.max_foot_delta_m<0.002,label+" planted feet stay in place")
 check(sample.max_lift_gap_m<0.035,label+" hand stays on grip during lift")
 check(not motion.is_busy() and not sample.attack_while_busy,label+" settles without combat")
 sample.label=label
 sample.outcome="acquired" if target.taken else ("rejected" if not reachable else "stalled")
 rows.append(sample.duplicate(true))
 print("METRIC|"+JSON.stringify(sample))
func capture_tap(label: String) -> void:
 var directory := OS.get_environment("ARC_TRAIN_MELEE_FRAMES")
 if directory.is_empty(): return
 RenderingServer.force_draw()
 await process_frame
 RenderingServer.force_draw()
 var image := root.get_texture().get_image()
 check(image != null and not image.is_empty() and image.save_png(directory.path_join(label + ".png")) == OK, "real frame " + label)

func tap_pickup() -> void:
 await capture_tap("before_tap")
 press(KEY_E,true);await ticks(5);press(KEY_E,false);await ticks(14)
 check(not target.taken and combat.items.is_empty() and motion.mode=="reach", "Tap release preserves visible reach without early ownership")
 await capture_tap("reach")
 await ticks(135)
 check(target.taken and combat._find("spear")>=0 and commit_count==1 and not motion.is_busy(),
	"An actual short tap acquires exactly once at contact and settles")
 await capture_tap("after_contact")

func interruptions() -> void:
 await prepare("spear")
 await tap_pickup()
 check(target.has("weapon") and target.has("body"),"Successful tap preserves the shared target dictionary")
 rows.append(sample.duplicate(true))
 await prepare("axe")
 press(KEY_E,true);await ticks(40);press(KEY_E,false);await ticks(1);press(KEY_E,true)
 await ticks(170);press(KEY_E,false);await ticks(20)
 check(target.taken and combat._find("axe")>=0 and commit_count==1,"Immediate re-press during return completes once")
 rows.append(sample.duplicate(true))
 for bad in [[1.05,0.0,"out of reach"],[-0.65,0.0,"facing away"],[0.65,0.60,"lateral reach exceeded"]]:
  await prepare("sword",bad[0],bad[1]);press(KEY_E,true);await ticks(100);press(KEY_E,false);await ticks(20)
  check(not target.taken and combat.items.is_empty() and not sample.saw_reach and not motion.is_busy(),str(bad[2])+" rejects pickup")
  rows.append(sample.duplicate(true))
 await prepare("spear");press(KEY_E,true);await ticks(40)
 press(KEY_W,true);await ticks(4);press(KEY_W,false);press(KEY_E,false);await ticks(25)
 check(not target.taken and combat.items.is_empty() and not motion.is_busy(),"Movement interrupts reach without transfer or stuck pose")
 rows.append(sample.duplicate(true))
 await prepare("spear");press(KEY_E,true);await ticks(40)
 press(KEY_TAB,true);await frames(3);press(KEY_TAB,false);await frames(8)
 check(paused and mission.get_node("FieldControls").menu_open,"Actual Tab opens inventory during reach")
 check(not target.taken and combat.items.is_empty() and mission._hold==0.0 and motion.mode=="cancel","Menu cancels interaction before ownership changes")
 press(KEY_TAB,true);await frames(3);press(KEY_TAB,false);await ticks(100)
 check(not paused and not target.taken and mission._require_interact_release,"Holding E across menu close cannot resume pickup")
 press(KEY_E,false);await ticks(4);press(KEY_E,true);await ticks(145);press(KEY_E,false);await ticks(25)
 check(target.taken and combat._find("spear")>=0 and commit_count==1,"Fresh E after menu close starts and completes pickup")
 rows.append(sample.duplicate(true))
 await prepare("axe");press(KEY_E,true);await ticks(82);press(KEY_E,false)
 check(target.taken and motion.mode=="lift" and commit_count==1,"Lift interruption fixture has acquired only after contact")
 press(KEY_TAB,true);await frames(3);press(KEY_TAB,false);await frames(6)
 check(paused and target.taken and combat._find("axe")>=0,"Menu during lift keeps exactly the acquired inventory item")
 press(KEY_TAB,true);await frames(3);press(KEY_TAB,false);await ticks(80)
 check(not paused and not motion.is_busy() and combat.items.size()==1 and commit_count==1,"Closing menu finishes lift without duplication or stuck pose")
 rows.append(sample.duplicate(true))
 await prepare("spear");press(KEY_E,true);await ticks(82);press(KEY_E,false)
 check(target.taken and motion.mode=="lift","Movement-after-contact fixture enters lift")
 var lift_start := player.global_position
 press(KEY_W,true);await ticks(18);press(KEY_W,false);await ticks(80)
 check(player.global_position.distance_to(lift_start)>0.05,"Movement during lift is not secretly disabled")
 check(target.taken and combat.items.size()==1 and commit_count==1 and not motion.is_busy(),"Movement after contact preserves ownership and finishes lift")
 rows.append(sample.duplicate(true))
 await prepare("sword");press(KEY_E,true);await ticks(135);press(KEY_E,false);await ticks(25)
 check(target.taken,"Combat interruption fixture acquires a weapon through E")
 # Keep the sword, then put an unowned spear at the same physical fixture.
 measuring=false
 for item in combat.targets:
  if item.weapon=="spear":target=item
 target.body.global_position=fixture_pose.origin-Vector3.UP*0.085
 target.point=target.body.global_position+Vector3.UP*0.35
 await ticks(5)
 var attack_before: int=combat.attack_id
 press(KEY_E,true);await ticks(35)
 check(motion.mode=="reach","Attack-during-reach fixture is actually reaching")
 mouse(true);await ticks(6);mouse(false);await ticks(45)
 check(combat.attack_id==attack_before and combat.phase=="idle","Actual attack input cannot attack during reach")
 check(motion.mode=="lift","Attack-after-E-release fixture is actually lifting")
 press(KEY_E,false);mouse(true);await ticks(10);mouse(false)
 check(combat.attack_id==attack_before and combat.phase=="idle","Actual attack input cannot attack during lift after E release")
 await ticks(65)
 check(not motion.is_busy() and combat.attack_id==attack_before,"Pickup lift finishes without buffering suppressed attack")
 mouse(true);await ticks(3);mouse(false);await ticks(3)
 check(combat.attack_id==attack_before+1,"Fresh attack after pickup works normally")
func atomic_pickup_failure() -> void:
 await prepare("spear");press(KEY_E,true);await ticks(135);press(KEY_E,false);await ticks(25)
 check(target.taken and combat.main_hand=="spear","Atomic rollback fixture acquires the outgoing spear through actual E")
 measuring=false
 for item in combat.targets:
  if item.weapon=="sword":target=item
 target.body.global_position=fixture_pose.origin-Vector3.UP*0.085
 target.point=target.body.global_position+Vector3.UP*0.35
 # Adversarial bag fixture: one 1x4 gap fits the incoming sword, but there is
 # no 1x6 gap for the outgoing spear. Two inert rectangular records are used
 # only to exercise full-bag failure, not as evidence of ordinary gameplay.
 combat.items.append({"id":"fixture_right_block","kind":"fixture_right_block","name":"TEST BLOCK","span":Vector2i(9,6),"grid":3,"cell":Vector2i(1,0),"equipped":false})
 combat.items.append({"id":"fixture_lower_block","kind":"fixture_lower_block","name":"TEST BLOCK","span":Vector2i(1,2),"grid":3,"cell":Vector2i(0,4),"equipped":false})
 await ticks(5)
 check(combat.can_pickup(target) and combat.can_reach_pickup(target) and combat._free_cell(Vector2i(1,6),"spear")==Vector2i(-1,-1),"Incoming sword fits, but outgoing spear cannot be packed")
 var before := JSON.stringify(combat.items)
 var ground: Transform3D=target.body.get_child(0).get_child(0).global_transform
 var feedbacks: Array[String]=[]
 var capture := func(message:String):feedbacks.append(message)
 combat.feedback.connect(capture)
 press(KEY_E,true);await ticks(82)
 var saw_pack_failure := false
 for message in feedbacks:
  if message.contains("武器背包空间不足"):saw_pack_failure=true
 check(saw_pack_failure and motion.mode=="cancel","Actual contact-time equip failure starts cancellation")
 check(JSON.stringify(combat.items)==before and combat.main_hand=="spear" and combat.off_hand=="","Failed equip atomically preserves inventory and hand authority")
 check(not target.taken and target.visual.visible and combat._find("sword")==-1,"Failed equip neither hides ground sword nor adds an inventory copy")
 check(target.body.get_child(0).get_child(0).global_transform.is_equal_approx(ground),"Failed equip preserves ground weapon transform")
 press(KEY_E,false);await ticks(30)
 check(not motion.is_busy() and combat.pose.kind=="spear" and combat.pose.weapon.visible and JSON.stringify(combat.items)==before,"Rollback finishes normally with original spear still equipped")
 combat.feedback.disconnect(capture)
 check(not combat.can_reach_pickup({"id":"missing_body","weapon":"sword","taken":false}),"Malformed pickup without a body is rejected safely")
func run() -> void:
 Engine.physics_ticks_per_second=60
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 combat=mission.melee;player=mission.player;model=player.get_node("Model");motion=model.pickup_motion;sk=model.skeleton
 model.melee_pose.modification_processed.connect(source_pose)
 motion.modification_processed.connect(final_pose)
 mission.interaction_committed.connect(committed)
 await ticks(20)
 var atomic_only := "--atomic-only" in OS.get_cmdline_user_args()
 var tap_only := "--tap-only" in OS.get_cmdline_user_args()
 if tap_only:
  var directory := OS.get_environment("ARC_TRAIN_MELEE_FRAMES")
  if not directory.is_empty():
   if DisplayServer.get_name()=="headless" or not DirAccess.dir_exists_absolute(directory) or not DirAccess.get_files_at(directory).is_empty():
    quit(2);return
   root.size=Vector2i(1280,720)
   RenderingServer.render_loop_enabled=false
  await prepare("spear")
  await tap_pickup()
 elif not atomic_only:
  for kind in ["sword","axe","spear","shield"]:
   for z in [0.45,0.65,0.80]:
    for x in [-0.25,0.0,0.25]:await pickup_case(kind,z,x)
  await interruptions()
 if not tap_only: await atomic_pickup_failure()
 clear_input();measuring=false
 DirAccess.make_dir_recursive_absolute(OUT)
 var report := {"suite":"contact_timed_pickup","engine":Engine.get_version_info(),"checks":checks,"failures":failures,"scope":"Focused new tests only. Real field_run scene, physical E/Tab/mouse events; fixture positions set directly. Not a render or full retained-suite review.","cases":rows,"assertions":check_rows}
 var file := FileAccess.open(OUT+("/contact_pickup_tap_results.json" if tap_only else ("/contact_pickup_atomic_results.json" if atomic_only else "/contact_pickup_results.json")),FileAccess.WRITE)
 file.store_string(JSON.stringify(report,"  "));file.close()
 print("CONTACT_PICKUP|checks=%d|failures=%d"%[checks,failures])
 quit(1 if failures else 0)
