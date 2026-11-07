extends SceneTree
const Evidence=preload("res://tests/dual_equipment_evidence.gd")
var protected_source:Array=[]
var protected_capture:=false
var protected_stats:Dictionary={}
var native_slide_armed:=false
var native_slide_mission:Node3D
var native_slide_pc:PlayerController
var model: CharacterAnimator
var passed := 0
var failed := 0
func _initialize(): run.call_deferred()
func check(ok:bool, label:String):
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + label)
func sample(index:int, phase:String, p:float, chained:bool=false):
 model.anim_state="idle"
 model.skeleton.reset_bone_poses()
 model.anim_player.play("idle")
 model.anim_player.seek(0.37, true)
 model.melee_pose.set_combat_state("sword", false, false, phase, p, true, true, index, chained, .4, true, "r" if index % 2 == 0 else "l", (index+3)%4)
 model.skeleton.advance(1.0/60.0)
 await process_frame
func run():
 model = CharacterAnimator.new()
 root.add_child(model)
 model.set_process(false)
 model.anim_tree.active = false
 model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.push_hand_pose.modification_processed.connect(capture_protected_source)
 model.melee_pose.modification_processed.connect(capture_protected_final)
 await process_frame
 model.melee_pose.set_combat_state("sword", true, false, "idle", 0, true)
 check(not model.melee_pose.two_handed, "Old two-handed request cannot restore shared hilt")
 await sample(0,"idle",0)
 var pose = model.melee_pose
 check(is_instance_valid(pose.weapon) and is_instance_valid(pose.off_weapon) and pose.weapon != pose.off_weapon, "Two distinct rigid sword nodes")
 check(not pose.off_weapon.is_visible_in_tree(), "New offhand item stays hidden while its empty hand prepares")
 check(not pose.is_dual_combat_ready(), "Fresh dual equipment requires actual hand acquisition")
 # The static attack-pose grid starts only after the same public readiness
 # contract used by gameplay. Acquisition is tested separately at every frame.
 for frame in 120:
  if pose.is_dual_combat_ready():break
  await sample(0,"idle",0)
 check(pose.is_dual_combat_ready() and both_actual_hands_safe(), "Dual hands visibly acquire both actual closed grips within the bounded setup interval")
 var maximum_error := 0.0
 var minimum_determinant := 1.0
 var minimum_grip_spacing := INF
 var paths := []
 for index in 4:
  var path := []
  for phase in ["windup","attack","recovery"]:
   for i in 21:
    await sample(index,phase,i/20.0)
    for side in ["r","l"]:
     var visual:Node3D=pose.weapon if side=="r" else pose.off_weapon
     var actual:=Evidence.palm_frame(model.skeleton,model._final_pose,side)
     maximum_error=maxf(maximum_error,actual.origin.distance_to(visual.transform.origin))
    minimum_grip_spacing=minf(minimum_grip_spacing,pose.grip_center_right.distance_to(pose.grip_center_left))
    minimum_determinant=minf(minimum_determinant,minf(pose.weapon.basis.determinant(),pose.off_weapon.basis.determinant()))
    if phase == "attack": path.append(pose.get_weapon_tip_world())
    check(pose.get_weapon_tip_world().is_equal_approx(pose.get_weapon_tip_world("r" if index%2==0 else "l")),"Active-side endpoint %d %s %.2f"%[index,phase,i/20.0])
  paths.append(path)
 check(maximum_error<0.003,"Both actual palm grip errors < 3mm: %.6f"%maximum_error)
 check(minimum_determinant>0.999,"Mirrored sword frames remain proper rotations: %.6f"%minimum_determinant)
 check(minimum_grip_spacing>0.14,"Separate hands never share a hilt: %.3fm"%minimum_grip_spacing)
 check(pose.get_clearance_segments_world().size()==2,"Both blades in clearance API")
 for i in 4:
  var span:float=(paths[i][0] as Vector3).distance_to(paths[i][-1])
  check(span>.5,"Distinct authored dual swing %d span %.3fm"%[i,span])
 # The public native modifier route may move dual arms/fingers to own blades.
 # Original non-arm roll/slide/jump motion remains exact; no dead stow helper.
 for route in [["roll","roll"],["jump","jump_air"],["slide","slide_loop"]]:
  var clip:String=route[0]
  var source_clip:String=route[1]
  if clip=="slide":
   await prepare_native_slide()
   pose=model.melee_pose
  else:
   for frame in 240:
    await sample(0,"idle",0)
    if pose.is_dual_combat_ready():break
  var prepared:bool=pose.is_dual_combat_ready() and model.anim_player.has_animation(source_clip) and (clip!="slide" or model.anim_player.has_animation("slide_start"))
  check(prepared,clip+" real source clip exists and actual acquired dual hands are ready within 240 updates")
  protected_stats={"frames":0,"non_arm_error":0.0,"safe":prepared,"ready_blocked":true,"maximum_tip_step":0.0,"maximum_hilt_step":0.0,"handoff_tip_step":0.0,"transfer_tip_step":0.0,"hand_relative_error":0.0,"absolute_flags":[],"previous":{}}
  # Seed the real pre-entry output so the first protected handoff is included.
  var acquisition:Dictionary=pose._dual_pose.acquisition_state()
  for side in ["r","l"]:
   var visual:Node3D=pose.weapon if side=="r" else pose.off_weapon
   protected_stats.previous[side]=Evidence.motion_sample(model.skeleton,model._final_pose,protected_source,visual,side,model.global_position,str(acquisition.get("mode","")),str(acquisition.get("hands",{}).get(side,{}).get("owner","")),pose.carry_mode)
  protected_capture=prepared and clip!="slide"
  if prepared and clip=="slide":
   await run_native_slide()
  elif prepared:
   for frame in 45:
    model.anim_state=clip
    model.skeleton.reset_bone_poses();model.anim_player.play(source_clip);model.anim_player.seek(float(frame)/60.0,true)
    pose.set_combat_state("sword",false,false,"idle",0.0,false,true,0,false,0.0,true,"r",-1)
    model.skeleton.advance(1.0/60.0);await process_frame
  protected_capture=false
  check(protected_stats.frames==45 and protected_stats.non_arm_error<1e-7,clip+" native dual route preserves every original non-arm bone")
  check(protected_stats.safe,clip+" every displayed sword stays at its actual closed aligned own grip")
  check(prepared and protected_stats.ready_blocked and protected_stats.handoff_tip_step<0.20 and protected_stats.transfer_tip_step<0.40 and protected_stats.hand_relative_error<0.00001,clip+" protected authority stays unready; actual handoffs are bounded and weapon coupling stays exact")
  var motion_report:Dictionary=protected_stats.duplicate(true);motion_report.erase("previous")
  print("PROTECTED_MOTION_AUDIT|",clip,"|",JSON.stringify(motion_report))
 print("DUAL_SWORD_POSE|passed=",passed,"|failed=",failed)
 quit(1 if failed else 0)

func both_actual_hands_safe()->bool:
 for side in ["r","l"]:
  var visual:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
  var state:=Evidence.hand_state(model.skeleton,model._final_pose,visual,side)
  if not state.displayed or state.alpha.minimum<0.99999 or not Evidence.hand_safe(state):return false
 return true
func capture_protected_source():
 protected_source=Evidence.globals(model.skeleton)
func capture_protected_final():
 if native_slide_armed:
  if protected_stats.frames>=45:return
  if model.anim_state!="slide" and protected_stats.frames==0:
   # Keep the immediately preceding real output, not an idle-to-loop seek.
   var acquisition:Dictionary=model.melee_pose._dual_pose.acquisition_state()
   for side in ["r","l"]:
    var visual:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
    protected_stats.previous[side]=Evidence.motion_sample(model.skeleton,Evidence.globals(model.skeleton),protected_source,visual,side,model.global_position,str(acquisition.get("mode","")),str(acquisition.get("hands",{}).get(side,{}).get("owner","")),model.melee_pose.carry_mode)
   return
  protected_capture=true
 if not protected_capture:return
 var poses:=Evidence.globals(model.skeleton)
 protected_stats.frames+=1
 for bone in poses.size():
  if not Evidence.arm_bone(str(model.skeleton.get_bone_name(bone))):
   protected_stats.non_arm_error=maxf(protected_stats.non_arm_error,Evidence.transform_error(protected_source[bone],poses[bone]))
 protected_stats.ready_blocked=protected_stats.ready_blocked and not model.melee_pose.is_dual_combat_ready()
 for side in ["r","l"]:
  var visual:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
  var state:=Evidence.hand_state(model.skeleton,poses,visual,side)
  protected_stats.safe=protected_stats.safe and state.displayed and Evidence.hand_safe(state)
  var acquisition:Dictionary=model.melee_pose._dual_pose.acquisition_state()
  var current:=Evidence.motion_sample(model.skeleton,poses,protected_source,visual,side,model.global_position,str(acquisition.get("mode","")),str(acquisition.get("hands",{}).get(side,{}).get("owner","")),model.melee_pose.carry_mode)
  if protected_stats.previous.has(side):
   var delta:=Evidence.motion_delta(protected_stats.previous[side],current)
   protected_stats.maximum_tip_step=maxf(protected_stats.maximum_tip_step,delta.tip_root_step)
   protected_stats.maximum_hilt_step=maxf(protected_stats.maximum_hilt_step,delta.hilt_root_step)
   protected_stats.hand_relative_error=maxf(protected_stats.hand_relative_error,delta.hand_relative_error)
   if delta.mode_handoff:protected_stats.handoff_tip_step=maxf(protected_stats.handoff_tip_step,delta.tip_root_step)
   if delta.transfer_window:protected_stats.transfer_tip_step=maxf(protected_stats.transfer_tip_step,delta.tip_root_step)
   if delta.hilt_root_step>=0.20 or delta.tip_root_step>=0.40:
    delta["frame"]=protected_stats.frames;delta["side"]=side
    protected_stats.absolute_flags.append(delta)
  protected_stats.previous[side]=current

# The slide entry must use the real controller and AnimationTree's original
# slide_start, 0.12-second crossfade, and slide_start-to-slide_loop mix.
# Direct idle-to-slide_loop seek teleports the original chest >1m in one tick.
# This fixture changes setup only: all45 observed frames and strict checks stay.
func native_tick(count:int):
 for frame in count:
  await physics_frame
  await process_frame
func prepare_native_slide():
 protected_capture=false
 model.free()
 Engine.physics_ticks_per_second=60
 native_slide_mission=load("res://scenes/field_run.tscn").instantiate()
 root.add_child(native_slide_mission);current_scene=native_slide_mission
 native_slide_pc=native_slide_mission.player
 model=native_slide_pc.get_node("Model")
 model.push_hand_pose.modification_processed.connect(capture_protected_source)
 model.melee_pose.modification_processed.connect(capture_protected_final)
 var ground:=StaticBody3D.new();native_slide_mission.add_child(ground)
 ground.position=Vector3(1000,-0.25,-10)
 var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=Vector3(50,0.5,70);ground.add_child(shape)
 for target in native_slide_mission.melee.targets:native_slide_mission.melee.pickup_from(target)
 native_slide_mission.melee.stow_weapon("main");native_slide_mission.melee.stow_weapon("off")
 native_slide_mission.melee.equip_weapon("sword");native_slide_mission.melee.toggle_grip()
 native_slide_pc.teleport(Vector3(1000,0.03,4),0.0)
 native_slide_pc.get_node("CameraRig").yaw=0.0
 native_slide_mission.get_node("FieldVitals").reset_for_run()
 for frame in 240:
  await native_tick(1)
  if model.melee_pose.is_dual_combat_ready() and native_slide_mission.melee._can_act():break
func run_native_slide():
 native_slide_armed=true
 Input.action_press("move_forward");Input.action_press("sprint")
 await native_tick(42)
 Input.action_press("crouch")
 for frame in 180:
  await native_tick(1)
  if protected_stats.frames>=45:break
 native_slide_armed=false;protected_capture=false
 Input.action_release("crouch");Input.action_release("sprint");Input.action_release("move_forward")
