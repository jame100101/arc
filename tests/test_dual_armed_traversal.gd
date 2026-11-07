extends SceneTree
## Original traversal regression with removed 2H configurations replaced by true dual swords and onehand axe. Both swords checked; original thresholds retained.
## Actual field_run authority, native controller/physics, synthetic held actions.
## Explicit fixtures: equipment APIs, isolated collision course, starting teleport.
const Evidence=preload("res://tests/dual_equipment_evidence.gd")
var source_all:Array=[]
var dual_stats:Dictionary={}
var dual_start_attack:=0
var dual_start_hits:=0
const CONFIGS := [["unarmed","",false,false],["sword1h","sword",false,false],["dual_swords","sword",true,false],["axe1h","axe",false,false],["spear","spear",false,false],["shield","sword",false,true]]
const ACTIONS := ["move_forward","sprint","crouch","jump","roll","melee_attack","aim"]
const CASES := ["crouch","jump","slide","roll","vault","climb"]
const ARMS := ["upperarm_l","lowerarm_l","hand_l","upperarm_r","lowerarm_r","hand_r"]
const LEGS := ["pelvis","thigh_l","calf_l","foot_l","thigh_r","calf_r","foot_r"]
var mission: Node3D
var pc: PlayerController
var model: CharacterAnimator
var combat: Node
var baseline := {}
var rows: Array = []
var recording := false
var checks := 0
var failures := 0
var source_arms: Array = []
var source_legs: Array = []
var source_body: Array = []
var protected_body_samples := 0
var max_body_layer_error := 0.0
var max_arm_error := 0.0
var max_leg_error := 0.0
var protected_samples := 0
var hidden_samples := 0
var attachment_failures := 0
var samples := 0
var stow_frames := 0
var stow_attachment_error := 0.0
var stow_references := {}
var min_stowed_weapon_y := INF
var minimum_mesh_clearance := INF
var off_previous_mode := ""
var previous_off_tip := Vector3.ZERO
var off_exit_tip_step := 0.0
var off_transfer_tip_step := 0.0
var previous_carry_mode := ""
var previous_tip_local := Vector3.ZERO
var stow_exit_tip_step := 0.0
var transfer_tip_step := 0.0
var label: Label
var camera: Camera3D
var is_video := false
var active_title := ""
var video_frame := 0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, title: String, detail := "") -> void:
 checks += 1
 if not ok: failures += 1
 print(("PASS|" if ok else "FAIL|")+title+"|"+detail)
func release_all() -> void:
 for action in ACTIONS: Input.action_release(action)
func block(parent: Node3D, pos: Vector3, size: Vector3) -> void:
 var body:=StaticBody3D.new();parent.add_child(body);body.position=pos
 var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();shape.shape.size=size;body.add_child(shape)
 var mesh:=MeshInstance3D.new();mesh.mesh=BoxMesh.new();mesh.mesh.size=size;body.add_child(mesh)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color("314c59");mesh.material_override=mat
func setup() -> void:
 Engine.physics_ticks_per_second=60
 root.size=Vector2i(1280,720)
 mission=load("res://scenes/field_run.tscn").instantiate();root.add_child(mission);current_scene=mission
 pc=mission.player;model=pc.get_node("Model");combat=mission.melee
 block(mission,Vector3(1000,-0.25,-10),Vector3(50,0.5,70))
 block(mission,Vector3(1010,0.45,-6.15),Vector3(5,0.9,0.3))
 block(mission,Vector3(1020,0.75,-7.5),Vector3(5,1.5,3))
 for target in combat.targets:combat.pickup_from(target)
 model.pose_mod.modification_processed.connect(_capture_body_source)
 model.melee_body.modification_processed.connect(_capture_body_final)
 model.push_hand_pose.modification_processed.connect(_capture_source)
 model.melee_pose.modification_processed.connect(_capture_final)
 await tick(15)
func bone(name:String) -> Transform3D:
 return model.skeleton.get_bone_global_pose(model.skeleton.find_bone(name))
func error(a:Transform3D,b:Transform3D) -> float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
func _capture_body_source() -> void:
 source_body.clear()
 for i in model.skeleton.get_bone_count():source_body.append(model.skeleton.get_bone_global_pose(i))
func _capture_body_final() -> void:
 if not recording:return
 var protected:=pc.state!=PlayerController.State.GROUND or model.anim_state in ["slide","slide_exit","roll","vault","mantle","jump","air"] or maxf(model.hand_w[0],model.hand_w[1])>0.001
 if not protected or source_body.size()!=model.skeleton.get_bone_count():return
 protected_body_samples+=1
 for i in source_body.size():max_body_layer_error=maxf(max_body_layer_error,error(source_body[i],model.skeleton.get_bone_global_pose(i)))
func _capture_source() -> void:
 if model.melee_pose.dual_wield:source_all=Evidence.globals(model.skeleton)
 source_arms.clear();source_legs.clear()
 for name in ARMS:source_arms.append(bone(name))
 for name in LEGS:source_legs.append(bone(name))
func _capture_final() -> void:
 if not recording:return
 samples+=1
 var pose:Node=model.melee_pose
 if pose.dual_wield:capture_dual_design()
 if is_instance_valid(pose.weapon):
  var mode:String=pose.get_debug_state().get("carry_mode","")
  var tip_local:Vector3=pose.weapon.get_node("Tip").global_position-pc.global_position
  var step:=tip_local.distance_to(previous_tip_local)
  if previous_carry_mode=="stowed" and mode!="stowed":stow_exit_tip_step=maxf(stow_exit_tip_step,step)
  if previous_carry_mode!="" and ((mode=="hand" or previous_carry_mode=="hand") or (mode=="combat" and pose._transition<1.0 and pose._carry_previous!="combat")):
   if step>transfer_tip_step and step>0.35:
    print("TRANSFER_SPIKE|",combat.main_hand,"/",combat.two_handed,"|",previous_carry_mode,"->",mode,"|state=",pc.get_state_name(),"|anim=",model.anim_state,"|carry_t=",pose._carry_t,"|transition=",pose._transition,"|step=",step,"|floor_shift=",pose.carry_floor_correction,"|on_floor=",pc.is_on_floor(),"|pc=",pc.global_position,"|hand=",bone("hand_r").origin,"|tip=",tip_local,"|previous_tip=",previous_tip_local)
   transfer_tip_step=maxf(transfer_tip_step,step)
  previous_carry_mode=mode;previous_tip_local=tip_local
 if source_legs.size()==LEGS.size():
  for i in LEGS.size():max_leg_error=maxf(max_leg_error,error(source_legs[i],bone(LEGS[i])))
 var protected:=pc.state!=PlayerController.State.GROUND or model.anim_state in ["slide","slide_exit","roll","vault","mantle","jump","air"] or maxf(model.hand_w[0],model.hand_w[1])>0.001
 if protected and source_arms.size()==ARMS.size():
  protected_samples+=1
  for i in ARMS.size():max_arm_error=maxf(max_arm_error,error(source_arms[i],bone(ARMS[i])))
 if is_instance_valid(pose.off_weapon) and pose.dual_wield:
  var off_tip:Vector3=pose.off_weapon.get_node("Tip").global_position-pc.global_position
  var off_mode:String=pose.carry_mode
  var off_step:=off_tip.distance_to(previous_off_tip)
  if off_previous_mode=="stowed" and off_mode!="stowed":off_exit_tip_step=maxf(off_exit_tip_step,off_step)
  if off_previous_mode!="" and ((off_mode=="hand" or off_previous_mode=="hand") or (off_mode=="combat" and pose._transition<1.0 and pose._carry_previous!="combat")):off_transfer_tip_step=maxf(off_transfer_tip_step,off_step)
  off_previous_mode=off_mode;previous_off_tip=off_tip
 for visual in [pose.weapon,pose.off_weapon if pose.dual_wield else null,pose.shield_visual if combat.off_hand=="shield" else null]:
  if not is_instance_valid(visual):continue
  if not visual.is_visible_in_tree():hidden_samples+=1
  var physically_displayed:bool=visual.is_visible_in_tree() and Evidence.material_alpha(visual).maximum>0.0
  if pose.carry_mode!="combat" and pc.state in [PlayerController.State.GROUND,PlayerController.State.ROLL,PlayerController.State.SLIDE] and (not pose.dual_wield or physically_displayed):
   if pose.dual_wield:dual_stats.plane_samples+=1
   var normal:=pc.get_floor_normal() if pc.is_on_floor() else Vector3.UP
   for child in visual.find_children("*","MeshInstance3D",true,false):
    var mesh:=child as MeshInstance3D
    for corner in 8:minimum_mesh_clearance=minf(minimum_mesh_clearance,(mesh.global_transform*mesh.get_aabb().get_endpoint(corner)-pc.global_position).dot(normal))
  if pose.carry_mode=="stowed" and float(pose._carry_t)>=1.0:
   stow_frames+=1
   if visual==pose.weapon:
    for marker in ["Base","Tip"]:min_stowed_weapon_y=minf(min_stowed_weapon_y,visual.get_node(marker).global_position.y)
   var spine:=bone("spine_03")
   var attachment:Transform3D=spine.affine_inverse()*visual.transform
   var correction:Vector3=pose.carry_floor_correction if visual==pose.weapon else (pose.carry_off_floor_correction if visual==pose.off_weapon else pose.carry_shield_floor_correction)
   attachment.origin-=spine.basis.inverse()*model.skeleton.global_basis.inverse()*correction
   var key:int=visual.get_instance_id()
   if stow_references.has(key):stow_attachment_error=maxf(stow_attachment_error,error(stow_references[key],attachment))
   else:stow_references[key]=attachment
  var nearest:=INF
  for name in ["spine_03","hand_l","hand_r"]:nearest=minf(nearest,visual.global_position.distance_to(model.skeleton.global_transform*bone(name).origin))
  if not visual.global_transform.is_finite() or nearest>1.2 or absf(visual.transform.basis.determinant()-1.0)>0.01:attachment_failures+=1
func tick(n:int) -> void:
 for i in n:
  await physics_frame
  await process_frame
  if recording:rows.append({"p":pc.global_position,"state":pc.get_state_name(),"crouch":pc.is_crouched,"speed":pc.get_horizontal_speed()})
  if is_video and camera:
   camera.global_position=pc.global_position+Vector3(2.4,1.8,3.0);camera.look_at(pc.global_position+Vector3(0,0.9,0))
   label.text=active_title+"\n"+pc.get_state_name()+"  |  "+model.anim_state+"  |  original traversal + visible equipment"
   video_frame+=1
func equip_fixture(config:Array) -> void:
 release_all();combat.cancel_combat();combat.stow_weapon("main");combat.stow_weapon("off")
 if config[1]!="":combat.equip_weapon(config[1])
 if config[2]:combat.toggle_grip()
 if config[3]:combat.equip_weapon("shield")
func scenario(config:Array,action:String) -> Dictionary:
 equip_fixture(config)
 var x:=1010.0 if action=="vault" else (1020.0 if action=="climb" else 1000.0)
 pc.teleport(Vector3(x,0.03,-5.0 if action=="climb" else -3.0 if action=="vault" else 4.0),0.0)
 pc.get_node("CameraRig").yaw=0.0;mission.get_node("FieldVitals").reset_for_run()
 active_title=config[0].to_upper()+" / "+action.to_upper()+" | FIXTURE: equip + teleport; controller-driven action"
 await tick(40)
 if config[2]:
  for frame in 240:
   if model.melee_pose.is_dual_combat_ready() and combat._can_act():break
   await tick(1)
  check(model.melee_pose.is_dual_combat_ready() and combat._can_act(),config[0]+"/"+action+" starts with real acquired dual equipment")
 dual_stats={"samples":0,"displayed_samples":0,"safe":true,"hidden_safe":true,"hidden_authorized":true,"support_seen":false,"non_arm_error":0.0,"maximum_tip_step":0.0,"maximum_hilt_step":0.0,"maximum_alpha_step":0.0,"handoff_tip_step":0.0,"transfer_tip_step":0.0,"hand_relative_error":0.0,"absolute_flags":[],"plane_samples":0,"previous":{}}
 dual_start_attack=combat.attack_id;dual_start_hits=combat.hit_count
 rows=[];max_arm_error=0;max_leg_error=0;stow_frames=0;previous_carry_mode="";stow_exit_tip_step=0;transfer_tip_step=0;minimum_mesh_clearance=INF;min_stowed_weapon_y=INF;stow_attachment_error=0;stow_references={};protected_samples=0;hidden_samples=0;attachment_failures=0;samples=0
 off_previous_mode="";previous_off_tip=Vector3.ZERO;off_exit_tip_step=0.0;off_transfer_tip_step=0.0
 max_body_layer_error=0.0;protected_body_samples=0
 recording=true
 var attack_before:int=combat.attack_id
 Input.action_press("move_forward")
 match action:
  "crouch":
   Input.action_press("crouch");await tick(45);Input.action_release("crouch");Input.action_press("sprint");await tick(45)
  "jump":
   await tick(15);Input.action_press("jump");await tick(24);Input.action_release("jump");Input.action_press("melee_attack");await tick(65)
  "slide":
   Input.action_press("sprint");await tick(42);Input.action_press("crouch");await tick(6);Input.action_press("melee_attack");await tick(39);Input.action_release("crouch");await tick(40)
  "roll":
   await tick(18);Input.action_press("roll");await tick(2);Input.action_release("roll");await tick(4);Input.action_press("melee_attack");await tick(66)
  "vault":
   await tick(38);Input.action_press("jump");await tick(6);Input.action_release("jump");Input.action_press("melee_attack");await tick(95)
  "climb":
   await tick(24);Input.action_press("jump");await tick(6);Input.action_release("jump");Input.action_press("melee_attack");await tick(95)
 release_all();await tick(35);recording=false
 var motion_report:Dictionary=dual_stats.duplicate(true);motion_report.erase("previous")
 if config[2]:print("DUAL_TRAVERSAL_MOTION_AUDIT|",config[0]+"/"+action,"|",JSON.stringify(motion_report))
 return {"dual":motion_report,"body_layer_error":max_body_layer_error,"body_protected":protected_body_samples,"rows":rows.duplicate(),"arm_error":max_arm_error,"leg_error":max_leg_error,"stow_frames":stow_frames,"stow_error":stow_attachment_error,"min_stowed_weapon_y":min_stowed_weapon_y,"stow_exit_tip_step":maxf(stow_exit_tip_step,off_exit_tip_step),"transfer_tip_step":maxf(transfer_tip_step,off_transfer_tip_step),"minimum_mesh_clearance":minimum_mesh_clearance,"protected":protected_samples,"hidden":hidden_samples,"attachment_failures":attachment_failures,"samples":samples,"attacks":combat.attack_id-attack_before}
func validate(config:Array,action:String,result:Dictionary) -> void:
 var title:String=config[0]+"/"+action
 if config[1]!="":print("STOW_CLEARANCE|",title,"|min_endpoint_y=",result.min_stowed_weapon_y,"|exit_tip_step=",result.stow_exit_tip_step,"|transfer_tip_step=",result.transfer_tip_step,"|min_mesh_clearance=",result.minimum_mesh_clearance)
 var states:=[];var crouched:=false;var resumed:=false
 for row in result.rows:
  if row.state not in states:states.append(row.state)
  crouched=crouched or row.crouch;resumed=resumed or (not row.crouch and row.speed>4.0)
 var expected:String={"jump":"AIR","slide":"SLIDE","roll":"ROLL","vault":"VAULT","climb":"MANTLE"}.get(action,"GROUND")
 check(expected in states and (action!="crouch" or (crouched and resumed)),title+" controller enters action",str(states))
 check(pc.state==PlayerController.State.GROUND,title+" recovers to ground")
 check(result.leg_error<0.00001,title+" preserves pelvis, legs and feet","error=%.8f"%result.leg_error)
 check(result.attacks==0,title+" no attack on resume")
 if config[2]:
  check(result.dual.samples>0 and result.dual.displayed_samples>0 and result.dual.safe and result.dual.hidden_safe and result.dual.hidden_authorized,title+" dual display follows actual closed grips; only actual support may hide it",str(result.dual))
 else:
  check(result.hidden==0 and result.attachment_failures==0,title+" gear visible and attached","hidden=%d invalid=%d"%[result.hidden,result.attachment_failures])
 if config[1]!="" and action in ["slide","roll","vault","climb"]:
  if config[2]:
   check(result.dual.non_arm_error<0.00001,title+" original non-arm poses survive dual held/display transitions","error=%.8f"%result.dual.non_arm_error)
   check(result.dual.plane_samples>0 and result.minimum_mesh_clearance>=0.025,title+" every actually displayed full sword mesh clears support plane","samples=%d minimum=%.6fm"%[result.dual.plane_samples,result.minimum_mesh_clearance])
   check(result.dual.handoff_tip_step<0.20 and result.dual.transfer_tip_step<0.40 and result.dual.hand_relative_error<0.00001 and result.dual.maximum_alpha_step<=0.25,title+" actual handoffs/transfers and fades stay bounded; visible weapon coupling stays exact",str(result.dual))
  else:
   check(result.stow_frames>0 and result.stow_error<0.0001,title+" back mount follows spine with support-plane correction","frames=%d error=%.8f"%[result.stow_frames,result.stow_error])
   check(result.minimum_mesh_clearance>=0.025,title+" whole stowed meshes clear support plane","minimum=%.6fm"%result.minimum_mesh_clearance)
   check(result.stow_exit_tip_step<0.20 and result.transfer_tip_step<0.40,title+" continuous return from back to hand","exit=%.5fm transfer=%.5fm"%[result.stow_exit_tip_step,result.transfer_tip_step])
 if action!="crouch":
  if config[2]:
   check(result.protected>0 and result.dual.non_arm_error<0.00001 and result.dual.safe,title+" protected dual arms own visible blades while every non-arm pose stays original",str(result.dual))
  else:
   check(result.protected>0 and result.arm_error<0.00001,title+" original special-state arm/contact poses","samples=%d error=%.8f"%[result.protected,result.arm_error])
  check(result.body_protected>0 and result.body_layer_error<0.00001,title+" full-body melee layer leaves every special-state bone unchanged","samples=%d error=%.8f"%[result.body_protected,result.body_layer_error])
 if config[0]=="unarmed":baseline[action]=result.rows
 else:
  var reference:Array=baseline[action];var maximum:=0.0;var same:bool=reference.size()==result.rows.size()
  for i in mini(reference.size(),result.rows.size()):
   maximum=maxf(maximum,reference[i].p.distance_to(result.rows[i].p));same=same and reference[i].state==result.rows[i].state and reference[i].crouch==result.rows[i].crouch
  check(same and maximum<0.002,title+" equals unarmed controller trajectory","max_error=%.8fm"%maximum)
func test_held_attack(config:Array) -> void:
 equip_fixture(config);pc.teleport(Vector3(1000,0.03,4),0.0);mission.get_node("FieldVitals").reset_for_run();await tick(40)
 var before:int=combat.attack_id
 Input.action_press("jump");await tick(12);Input.action_press("melee_attack");await tick(12);Input.action_release("jump");await tick(90)
 check(combat.attack_id==before and combat.phase=="idle",config[0]+" attack pressed in air does not fire on landing")
 Input.action_release("melee_attack");await tick(3)
 # The original movement and held-input episode is complete. A deliberate
 # fresh edge tests acquired combat, not the separately tested draw buffer.
 if combat.dual_wield:
  for i in 240:
   if model.melee_pose.is_dual_combat_ready():break
   await tick(1)
  check(model.melee_pose.is_dual_combat_ready(),config[0]+" actual dual-hilt acquisition completes before fresh recovery edge")
 Input.action_press("melee_attack");await tick(3)
 check(combat.attack_id==before+1,config[0]+" fresh attack edge after recovery works")
 release_all();combat.cancel_combat();await tick(3)
func run() -> void:
 await setup()
 for config in CONFIGS:
  for action in CASES:
   var result:=await scenario(config,action);validate(config,action,result)
  if config[1]!="":await test_held_attack(config)
 release_all();print("DUAL_ARMED_TRAVERSAL|checks=%d|failures=%d"%[checks,failures]);quit(1 if failures else 0)

func capture_dual_design():
 var pose:Node=model.melee_pose
 var poses:=Evidence.globals(model.skeleton)
 dual_stats.samples+=1
 var support:bool=model.anim_state in ["vault","mantle"] or pc.is_pushing or model.hand_ik_weight>0.01 or model.push_w>0.01
 dual_stats.support_seen=dual_stats.support_seen or support
 if source_all.size()==poses.size():
  for bone_index in poses.size():
   if not Evidence.arm_bone(str(model.skeleton.get_bone_name(bone_index))):
    dual_stats.non_arm_error=maxf(dual_stats.non_arm_error,Evidence.transform_error(source_all[bone_index],poses[bone_index]))
 else:dual_stats.safe=false
 var both_displayed:=true
 for side in ["r","l"]:
  var visual:Node3D=pose.weapon if side=="r" else pose.off_weapon
  var state:=Evidence.hand_state(model.skeleton,poses,visual,side)
  both_displayed=both_displayed and state.displayed
  dual_stats.safe=dual_stats.safe and Evidence.hand_safe(state)
  if state.displayed:dual_stats.displayed_samples+=1
  var acquisition:Dictionary=pose._dual_pose.acquisition_state()
  var current:=Evidence.motion_sample(model.skeleton,poses,source_all,visual,side,pc.global_position,str(acquisition.get("mode","")),str(acquisition.get("hands",{}).get(side,{}).get("owner","")),pose.carry_mode)
  current["displayed"]=state.displayed;current["alpha"]=state.alpha.maximum
  if dual_stats.previous.has(side):
   var old:Dictionary=dual_stats.previous[side]
   if state.displayed and old.displayed:
    var delta:=Evidence.motion_delta(old,current)
    dual_stats.maximum_tip_step=maxf(dual_stats.maximum_tip_step,delta.tip_root_step)
    dual_stats.maximum_hilt_step=maxf(dual_stats.maximum_hilt_step,delta.hilt_root_step)
    dual_stats.hand_relative_error=maxf(dual_stats.hand_relative_error,delta.hand_relative_error)
    if delta.mode_handoff:dual_stats.handoff_tip_step=maxf(dual_stats.handoff_tip_step,delta.tip_root_step)
    if delta.transfer_window:dual_stats.transfer_tip_step=maxf(dual_stats.transfer_tip_step,delta.tip_root_step)
    if delta.hilt_root_step>=0.20 or delta.tip_root_step>=0.40:
     delta["frame"]=dual_stats.samples;delta["side"]=side
     dual_stats.absolute_flags.append(delta)
   # Both items were acquired before this scenario. Any later alpha edge is
   # an authorized support fade/restore, not a new inventory item spawn.
   dual_stats.maximum_alpha_step=maxf(dual_stats.maximum_alpha_step,absf(state.alpha.maximum-float(old.alpha)))
  dual_stats.previous[side]=current
 if not both_displayed:
  dual_stats.hidden_authorized=dual_stats.hidden_authorized and dual_stats.support_seen
  dual_stats.hidden_safe=dual_stats.hidden_safe and not pose.is_dual_combat_ready() and combat.phase=="idle" and combat.attack_id==dual_start_attack and combat.hit_count==dual_start_hits
 if pose.is_dual_combat_ready():dual_stats.safe=dual_stats.safe and both_displayed
