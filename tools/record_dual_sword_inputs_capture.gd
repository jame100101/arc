extends SceneTree
## Real field_run scene and real input routing. This is scripted input, not human play.
## Fixtures are disclosed on screen: starting teleports, full armor, target reset, review cameras.
## No request_attack calls, phase writes, animation seeks, injected damage, or stat refills.
const GeometryObserver=preload('res://tools/dual_sword_input_observer_capture.gd')
const BONES := ['pelvis','spine_01','spine_03','upperarm_l','lowerarm_l','hand_l','upperarm_r','lowerarm_r','hand_r','thigh_l','calf_l','foot_l','thigh_r','calf_r','foot_r']
const KEYS := [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_CTRL,KEY_SPACE,KEY_V]
var mission:Node3D
var model:Node3D
var label:Label
var detail:Label
var frame_stamp:Label
var review_camera:Camera3D
var out:='res://../dual_swords_finish_20261106/capture_inputs'
var build:='TWO SWORDS | ONE IN EACH HAND'
var review_warning:=''
var serial:=0
var records:Array=[]
var outcomes:Array=[]
var events:Array=[]
var input_log:Array=[]
var checks:Array=[]
var segment:='setup'
var case_frame:=0
var sample_enabled:=false
var body_before:Array=[]
var arm_before:Array=[]
var protected_body_samples:=0
var protected_arm_samples:=0
var protected_body_error:=0.0
var protected_arm_error:=0.0
var protected_nonarm_error:=0.0
var latest_arm_error:=0.0
var latest_nonarm_error:=0.0
var latest_presentation:Dictionary={}
var evidence_serializer:RefCounted=GeometryObserver.new()
var audio_nodes:=0
var failed:=0
var screenshots:=true
var combat_only:=false
var review_only:=false
var compact:=false
var angle:='gameplay'
var traversals_only:=false
var geometry_out:=''
var geometry_observer:RefCounted
func _initialize():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with('--out='):out=arg.trim_prefix('--out=')
  if arg.begins_with('--build='):build=arg.trim_prefix('--build=')
  if arg.begins_with('--review-warning='):review_warning=arg.trim_prefix('--review-warning=')
  if arg=='--no-stills':screenshots=false
  if arg=='--combat-only':combat_only=true
  if arg=='--review-only':review_only=true
  if arg=='--compact':compact=true
  if arg=='--traversals-only':traversals_only=true
  if arg.begins_with('--geometry-out='):geometry_out=arg.trim_prefix('--geometry-out=')
 run.call_deferred()
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func check(ok:bool,title:String):
 if not ok:failed+=1
 checks.append({'passed':ok,'check':title})
 print(('PASS|' if ok else 'FAIL|')+title)
func emit_key(code:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down
 Input.parse_input_event(e);input_log.append({'frame':serial,'type':'key','key':OS.get_keycode_string(code),'down':down,'segment':segment})
func mouse(down:bool,button:=MOUSE_BUTTON_LEFT):
 var e:=InputEventMouseButton.new();e.button_index=button;e.pressed=down
 Input.parse_input_event(e);input_log.append({'frame':serial,'type':'mouse','button':button,'down':down,'segment':segment})
func key(code:Key,hold:=2):
 emit_key(code,true);await tick(hold);emit_key(code,false);await tick(2)
func tap(button:=MOUSE_BUTTON_LEFT):
 mouse(true,button);await tick(2);mouse(false,button);await tick(2)
func release_all():
 for code in KEYS:emit_key(code,false)
 for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:mouse(false,button)
func tick(n:int):
 # Scenario timings use 30-Hz logical units; actual runtime and sampled poses are 60 Hz.
 for i in n*2:
  await process_frame
  if DisplayServer.get_name()!='headless':await RenderingServer.frame_post_draw
  serial+=1
  if sample_enabled:
   sample();case_frame+=1
func is_hand_support()->bool:
 return model.anim_state in ['vault','mantle'] or mission.player.is_pushing or model.hand_ik_weight>0.01 or model.push_w>0.01
func is_protected()->bool:
 return mission.player.state!=PlayerController.State.GROUND or model.anim_state in ['slide','slide_exit','roll','vault','mantle','jump','air'] or is_hand_support() or maxf(model.hand_w[0],model.hand_w[1])>0.001
func is_arm_bone(name:String)->bool:
 for prefix in ['clavicle','upperarm','lowerarm','hand','thumb','index','middle','ring','pinky']:
  if name.begins_with(prefix):return true
 return false
func stable_rotation_error(a:Basis,b:Basis)->float:
 var q:=a.orthonormalized().get_rotation_quaternion().normalized().inverse()*b.orthonormalized().get_rotation_quaternion().normalized()
 return 2.0*atan2(Vector3(q.x,q.y,q.z).length(),absf(q.w))
func closed_finger_error(side:String)->float:
 var error:=0.0
 for finger in ['thumb','index','middle','ring','pinky']:
  for joint in 3:
   var bone:int=model.skeleton.find_bone(finger+'_%02d_'%(joint+1)+side)
   var angle:float=([0.36,0.64,0.64] if finger=='thumb' else [1.02,1.30,0.92])[joint]
   var expected:Quaternion=model.skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle)
   error=maxf(error,stable_rotation_error(Basis(expected),model.skeleton.get_bone_pose(bone).basis))
 return error
func actual_material_state(weapon:Node3D)->Dictionary:
 var minimum:=1.0;var maximum:=0.0;var count:=0
 if not is_instance_valid(weapon):return {'min_alpha':0.0,'max_alpha':0.0,'count':0}
 for child in weapon.find_children('*','MeshInstance3D',true,false):
  if child.material_override is StandardMaterial3D:
   var mat:StandardMaterial3D=child.material_override
   minimum=minf(minimum,mat.albedo_color.a);maximum=maxf(maximum,mat.albedo_color.a);count+=1
 return {'min_alpha':minimum,'max_alpha':maximum,'count':count}
func presentation_state()->Dictionary:
 var pose:Node=mission.melee.pose
 var result:={'hands':{},'support':is_hand_support(),'is_pushing':mission.player.is_pushing,'hand_ik_weight':model.hand_ik_weight,'push_w':model.push_w,'arm_source_error':latest_arm_error,'nonarm_source_error':latest_nonarm_error}
 if mission.melee.dual_wield:result['acquisition']=evidence_serializer.plain(pose._dual_pose.acquisition_state())
 else:result['acquisition']={}
 for side in ['r','l']:
  var weapon:Node3D=pose.weapon if side=='r' else pose.off_weapon
  var visible:bool=is_instance_valid(weapon) and weapon.is_visible_in_tree()
  var materials:=actual_material_state(weapon)
  var actual:Transform3D=pose._pose_from_source_hand(model.skeleton,side)
  result.hands[side]={'visible':visible,'displayed':visible and materials.max_alpha>0.0,'materials':materials,'palm_error_m':actual.origin.distance_to(weapon.transform.origin) if visible else -1.0,'axis_error_rad':stable_rotation_error(actual.basis,weapon.transform.basis) if visible else -1.0,'finger_error_rad':closed_finger_error(side),'instance_id':weapon.get_instance_id() if is_instance_valid(weapon) else 0}
 return result
func verify_presentation(start_index:int,reason:String,allow_support_retraction:bool,require_receive:bool=false,keep_existing_right:bool=false):
 var shown_contact:=true;var ready_opaque:=true;var pending_safe:=true;var receive_closed:=true;var right_kept:=true;var unauthorized_hide:=false
 var support_seen:=false;var faded:=0;var hidden:=0;var edges:=0;var source_support_samples:=0;var source_support_error:=0.0;var nonarm_source_error:=0.0
 var previous:Dictionary={};var first_id:=-1;var first_hits:=-1
 for index in range(start_index,records.size()):
  var row:Dictionary=records[index];var display:Dictionary=row.presentation
  support_seen=support_seen or display.support
  nonarm_source_error=maxf(nonarm_source_error,float(display.nonarm_source_error))
  if first_id<0:first_id=row.attack_id;first_hits=row.hits
  var both:bool=display.hands.r.displayed and display.hands.l.displayed
  var opaque:bool=both and display.hands.r.materials.min_alpha>=0.99999 and display.hands.l.materials.min_alpha>=0.99999
  if not both:hidden+=1
  if both and not opaque:faded+=1
  if row.dual_combat_ready:ready_opaque=ready_opaque and opaque
  if row.dual_wield and not opaque:pending_safe=pending_safe and not row.dual_combat_ready and row.phase=='idle' and row.attack_id==first_id and row.hits==first_hits
  right_kept=right_kept and display.hands.r.displayed
  for side in ['r','l']:
   var hand:Dictionary=display.hands[side]
   if row.dual_wield and hand.displayed:shown_contact=shown_contact and hand.palm_error_m<0.003 and hand.axis_error_rad<0.001
   if not previous.is_empty():
    var old:Dictionary=previous.hands[side]
    if row.dual_wield and hand.displayed and not old.displayed:
     edges+=1;receive_closed=receive_closed and hand.palm_error_m<0.003 and hand.axis_error_rad<0.001 and hand.finger_error_rad<0.001
    if old.displayed and not hand.displayed and not (allow_support_retraction and support_seen):unauthorized_hide=true
  var acquisition:Dictionary=display.acquisition
  if display.support and not both and acquisition.get('mode','')=='climb_display' and row.source_time>=0.249:
   source_support_samples+=1;source_support_error=maxf(source_support_error,display.arm_source_error)
  previous=display
 check(nonarm_source_error<0.00001,reason+' original non-arm body is unchanged through equipment presentation')
 check(shown_contact,reason+' every positively displayed sword follows its actual own palm and axis')
 check(ready_opaque and pending_safe,reason+' hidden or fading equipment cannot authorize early combat or readiness')
 check(receive_closed and (edges>0 if require_receive else true),reason+' actual first display uses a closed prepared own hand')
 check(not unauthorized_hide and (right_kept if keep_existing_right else true),reason+' no unauthorized concealment of existing swords')
 if allow_support_retraction:
  check(support_seen and faded>0 and hidden>0,reason+' actual support visibly retracts equipment display before restoration')
  check(source_support_samples>0 and source_support_error<0.00001,reason+' fully retracted settled support preserves original source arms')
 outcomes.append({'presentation':reason,'allow_support_retraction':allow_support_retraction,'actual_support_seen':support_seen,'faded_frames':faded,'hidden_frames':hidden,'receive_edges':edges,'source_support_samples':source_support_samples,'source_support_error':source_support_error,'nonarm_source_error':nonarm_source_error,'contact_pass':shown_contact,'pending_safe':pending_safe,'ready_opaque':ready_opaque,'receive_closed':receive_closed,'unauthorized_hide':unauthorized_hide,'existing_right_continuous':right_kept})
func pose_error(a:Transform3D,b:Transform3D)->float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
func before_body():
 body_before.clear()
 for i in model.skeleton.get_bone_count():body_before.append(model.skeleton.get_bone_global_pose(i))
func after_body():
 if not sample_enabled or not is_protected():return
 protected_body_samples+=1
 for i in body_before.size():protected_body_error=maxf(protected_body_error,pose_error(body_before[i],model.skeleton.get_bone_global_pose(i)))
func before_arms():
 arm_before.clear()
 for i in model.skeleton.get_bone_count():arm_before.append(model.skeleton.get_bone_global_pose(i))
func after_arms():
 if is_instance_valid(frame_stamp):frame_stamp.text='60 Hz SOURCE POSE %d | source time %.3f s'%[Engine.get_process_frames(),serial/60.0]
 latest_arm_error=0.0;latest_nonarm_error=0.0
 if arm_before.size()==model.skeleton.get_bone_count():
  for i in arm_before.size():
   var error:=pose_error(arm_before[i],model.skeleton.get_bone_global_pose(i))
   if is_arm_bone(str(model.skeleton.get_bone_name(i))):latest_arm_error=maxf(latest_arm_error,error)
   else:latest_nonarm_error=maxf(latest_nonarm_error,error)
 if not sample_enabled:return
 latest_presentation=presentation_state()
 if not is_protected():return
 protected_arm_samples+=1
 protected_arm_error=maxf(protected_arm_error,latest_arm_error)
 protected_nonarm_error=maxf(protected_nonarm_error,latest_nonarm_error)
func sample():
 var m:Node=mission.melee
 var pose:Node=m.pose
 var target:Node=m.training_targets[0]
 var finite:bool=mission.player.global_transform.is_finite()
 var bones:={}
 for i in model.skeleton.get_bone_count():finite=finite and model.skeleton.get_bone_global_pose(i).is_finite()
 for name in BONES:
  var p:Transform3D=model.skeleton.get_bone_global_pose(model.skeleton.find_bone(name))
  bones[name]={'origin':xyz(p.origin),'rotation':xyz(p.basis.get_euler())}
 var gear_visible:=true
 var left_visible:=true
 if is_instance_valid(pose.weapon):
  finite=finite and pose.weapon.global_transform.is_finite()
  gear_visible=pose.weapon.is_visible_in_tree()
 if m.dual_wield:
  left_visible=is_instance_valid(pose.off_weapon) and pose.off_weapon.is_visible_in_tree()
  if is_instance_valid(pose.off_weapon):finite=finite and pose.off_weapon.global_transform.is_finite()
 var row:={'frame':serial,'source_pose_process_frame':Engine.get_process_frames(),'seconds':serial/60.0,'case_frame':case_frame,'segment':segment,'angle':angle,'kind':m.main_hand,'off_hand':m.off_hand,'two_handed':m.two_handed,'dual_wield':m.dual_wield,'attack_hand':m.attack_hand,'phase':m.phase,'progress':m.progress,'attack_id':m.attack_id,'combo_index':m.combo_index,'combo_chained':m.combo_chained,'combo_from_progress':m.combo_from_progress,'buffered':m.get_state().attack_buffered,'hits':m.hit_count,'contact_feedback':m.contact_feedback_count,'target_hp':target.health,'source_clip':pose.source_clip,'source_time':pose.source_time,'body_source':model.melee_body.current_clip,'body_source_time':model.melee_body.sample_time,'grip_r':pose.grip_error_right,'grip_l':pose.grip_error_left,'hitstop_remaining':m._hitstop_remaining,'contact_release_duration':m._contact_release_duration,'contact_release_elapsed':m._contact_release_elapsed,'player_position':xyz(mission.player.global_position),'controller_state':mission.player.get_state_name(),'animation':model.anim_state,'speed':mission.player.get_horizontal_speed(),'crouched':mission.player.is_crouched,'carry_mode':pose.carry_mode,'dual_combat_ready':pose.is_dual_combat_ready(),'gear_visible':gear_visible,'left_visible':left_visible,'finite':finite,'actual_stats':mission.get_player_stats(),'bones':bones,'presentation':latest_presentation.duplicate(true) if not latest_presentation.is_empty() else presentation_state()}
 records.append(row)
 detail.text='%s | ACTION %s %.2f | CARRY %s | %s cut %d | hits %d | target %d | energy %.0f'%[mission.player.get_state_name(),m.phase,m.progress,pose.carry_mode,m.attack_hand.to_upper(),m.combo_index+1,m.hit_count,target.health,mission.get_node('FieldVitals').energy]
 if screenshots and DisplayServer.get_name()!='headless' and (case_frame in [10,24,36,50,64,90,130,180] or (m.phase=='attack' and case_frame%12==0) or (m.phase=='windup' and m.progress>=.48 and m.progress<=.55)):
  root.get_texture().get_image().save_png(out+'/stills/%s_%04d.png'%[segment,case_frame])
func begin_case(name:String):
 segment=name;case_frame=0;sample_enabled=true
 protected_body_samples=0;protected_arm_samples=0;protected_body_error=0.0;protected_arm_error=0.0;protected_nonarm_error=0.0;latest_presentation.clear()
func settle(at:Vector3,yaw:float):
 release_all();mission.player.teleport(at,yaw);mission.player.get_node('CameraRig').snap_to_target(yaw);await tick(8 if compact else 20)
func ready_energy(needed:float):
 for i in 180:
  if mission.get_node('FieldVitals').energy>=needed:break
  await tick(1)
func wait_dual_ready(reason:String)->bool:
 # Observe the real acquisition state for at most 240 actual 60-Hz frames.
 # Never set readiness or shorten/seek the staged equipment preparation to satisfy a fixture.
 var was_sampling:=sample_enabled
 var previous_label:=label.text
 if not was_sampling:begin_case('acquisition_'+reason)
 label.text='EQUIPMENT DISPLAY | PREPARE CLOSED HAND, THEN RESTORE ITEM | '+reason.to_upper()
 var start:=serial
 for i in 120:
  if mission.melee.pose.is_dual_combat_ready():break
  await tick(1)
 var acquired:bool=mission.melee.pose.is_dual_combat_ready()
 check(acquired,reason+' prepares both displayed grips within 240 runtime frames')
 outcomes.append({'acquisition':true,'reason':reason,'start_frame':start,'end_frame':serial,'waited_frames':serial-start,'timeout_frames':240,'ready':acquired,'carry_mode':mission.melee.pose.carry_mode})
 if not was_sampling:sample_enabled=false
 label.text=previous_label
 return acquired
func dual()->bool:
 var was_sampling:=sample_enabled
 if not was_sampling:begin_case('acquisition_dual_selection')
 if not mission.melee.dual_wield:await key(KEY_X)
 check(mission.melee.main_hand=='sword' and mission.melee.dual_wield and not mission.melee.two_handed,'X selects separate dual swords')
 var acquired:bool=await wait_dual_ready('dual_selection')
 if not was_sampling:sample_enabled=false
 return acquired
func combat_case(trial:String,count:int,button:=MOUSE_BUTTON_LEFT,crouch_mode:=''):
 if not await dual():return
 await ready_energy(160.0)
 mission.melee.training_targets[0].reset_target()
 var x:=3.2 if trial=='hit' else 0.4
 if crouch_mode=='walk':await settle(Vector3(.4,.04,10.0),0.0)
 else:await settle(Vector3(x,.04,13.9),PI)
 if not await wait_dual_ready('settled_'+trial+'_'+('stand' if crouch_mode=='' else 'crouch_'+crouch_mode)):return
 if crouch_mode!='':
  emit_key(KEY_CTRL,true)
  if crouch_mode=='walk':emit_key(KEY_W,true)
  await tick(24) # Real controller crouch input must reach the deep pose before the first cut.
 label.text=build+' | '+trial.to_upper()+' | '+('LMB R / L / R / L' if count==4 else ('MMB LEFT' if button==MOUSE_BUTTON_MIDDLE else 'LMB RIGHT'))
 if crouch_mode!='':label.text+=' | CTRL DEEP CROUCH '+crouch_mode.to_upper()
 if angle!='gameplay':label.text+=' | '+angle.to_upper()+' CAMERA FIXTURE'
 var start:=serial
 var start_index:=records.size()
 var event_start:=events.size()
 var before_attack:int=mission.melee.attack_id
 var before_hits:int=mission.melee.hit_count
 var before_feedback:int=mission.melee.contact_feedback_count
 begin_case('dual_'+trial+'_'+('left' if button==MOUSE_BUTTON_MIDDLE else str(count))+'_'+angle+('_crouch_'+crouch_mode if crouch_mode!='' else ''))
 await tap(button)
 for chain in range(1,count):
  await tap()
  for i in 100:
   if mission.melee.attack_id>=before_attack+chain+1:break
   await tick(1)
 for i in 140:
  if mission.melee.attack_id>=before_attack+count and mission.melee.phase=='idle':break
  await tick(1)
 await tick(6 if compact else 20);sample_enabled=false
 var clips:={};var indices:Array=[];var hands:Array=[];var hit_hands:Array=[];var unique_hits:={}
 var duplicate_hits:=0;var idle_gaps:=0;var finite:=true;var max_hold:=0.0;var crouch_attack_samples:=0;var uncrouched_attack_samples:=0;var moving_attack_samples:=0
 for i in range(start_index,records.size()):
  var row:Dictionary=records[i]
  finite=finite and row.finite
  max_hold=maxf(max_hold,float(row.hitstop_remaining))
  if row.phase=='idle' and row.attack_id>before_attack and row.attack_id<before_attack+count:idle_gaps+=1
  if row.phase=='attack':
   if row.crouched:crouch_attack_samples+=1
   else:uncrouched_attack_samples+=1
   if row.speed>.1:moving_attack_samples+=1
   var id:=str(row.attack_id)
   if not clips.has(id):clips[id]=[]
   if row.source_clip not in clips[id]:clips[id].append(row.source_clip)
 for i in range(event_start,events.size()):
  var event:Dictionary=events[i]
  if event.event=='attack_started':indices.append(event.combo_index);hands.append(event.get('attack_hand',''))
  if event.event=='hit':
   var id:=str(event.attack_id)+'/'+str(event.target)
   if unique_hits.has(id):duplicate_hits+=1
   unique_hits[id]=true;hit_hands.append(event.get('attack_hand',''))
 var result:={'trial':trial,'crouch_mode':crouch_mode,'crouch_attack_samples':crouch_attack_samples,'uncrouched_attack_samples':uncrouched_attack_samples,'moving_attack_samples':moving_attack_samples,'button':button,'angle':angle,'start_frame':start,'end_frame':serial,'attacks_started':mission.melee.attack_id-before_attack,'hit_delta':mission.melee.hit_count-before_hits,'feedback_delta':mission.melee.contact_feedback_count-before_feedback,'target_hp':mission.melee.training_targets[0].health,'unique_hits':unique_hits.size(),'duplicate_hits':duplicate_hits,'combo_indices':indices,'attack_hands':hands,'hit_hands':hit_hands,'active_source_clips_by_attack':clips,'idle_gap_frames':idle_gaps,'max_hitstop':max_hold,'finite':finite,'final_phase':mission.melee.phase,'actual_stats':mission.get_player_stats()}
 outcomes.append(result);print('DUAL_INPUT_COMBAT|'+JSON.stringify(result))
 check(result.attacks_started==count,segment+' exact attack count')
 check(result.hit_delta==(count if trial=='hit' else 0),segment+' swept hit count')
 check(result.feedback_delta==result.hit_delta and duplicate_hits==0,segment+' unique contact feedback')
 check(finite and mission.melee.phase=='idle',segment+' finite pose and idle recovery')
 check(trial!='whiff' or (is_zero_approx(max_hold) and result.target_hp==600),segment+' whiff has no damage or hitstop')
 if count==4:
  check(indices==[0,1,2,3] and hands==['r','l','r','l'] and idle_gaps==0,segment+' direct R/L/R/L links')
  var clip_ok:=true
  var expected_clips:=['Dual_Lane_A_Right','Dual_Lane_A_Left','Dual_Lane_B_Right','Dual_Lane_B_Left']
  if crouch_mode!='':expected_clips=['Dual_Crouch_A_Right','Dual_Crouch_A_Left','Dual_Crouch_B_Right','Dual_Crouch_B_Left']
  for index in 4:clip_ok=clip_ok and clips.get(str(before_attack+index+1),[])==[expected_clips[index]]
  check(clip_ok,segment+' independent right/left A/B source clips')
 if button==MOUSE_BUTTON_MIDDLE:check(hands==['l'],segment+' explicit left attack')
 if crouch_mode!='':
  check(crouch_attack_samples>0 and uncrouched_attack_samples==0,segment+' actual CTRL crouch maintained for every attack sample')
  check((moving_attack_samples>0) if crouch_mode=='walk' else moving_attack_samples==0,segment+' expected crouched locomotion')
  emit_key(KEY_CTRL,false);emit_key(KEY_W,false);await tick(10)
func traversal_case(action:String):
 if not await dual():return
 await ready_energy(220.0)
 var at:=Vector3(0,.04,10)
 if action=='vault':at=Vector3(-4.7,.04,2.8)
 if action=='climb':at=Vector3(8.7,.04,-1.2)
 await settle(at,0.0)
 label.text='ORIGINAL CONTROLLER | '+action.to_upper()+' | '+('100 ms EQUIPMENT DISPLAY RETRACTION, NOT BACK STOW' if action in ['vault','climb'] else 'HELD EQUIPMENT | SCRIPTED KEY INPUT')
 var start_index:=records.size();var attack_before:int=mission.melee.attack_id
 begin_case('traversal_'+action)
 var observe_episode:bool=is_instance_valid(geometry_observer) and action in ['jump','roll','slide','vault','climb']
 if observe_episode:geometry_observer.start_episode(action)
 emit_key(KEY_W,true)
 match action:
  'crouch':emit_key(KEY_CTRL,true);await tick(25);emit_key(KEY_CTRL,false);emit_key(KEY_SHIFT,true);await tick(24)
  'jump':await tick(8);emit_key(KEY_SPACE,true);await tick(12);emit_key(KEY_SPACE,false);await tick(38)
  'slide':emit_key(KEY_SHIFT,true);await tick(22);emit_key(KEY_CTRL,true);await tick(24);emit_key(KEY_CTRL,false);await tick(22)
  'roll':await tick(10);emit_key(KEY_V,true);await tick(2);emit_key(KEY_V,false);await tick(44)
  'vault':await tick(18);emit_key(KEY_SPACE,true);await tick(3);emit_key(KEY_SPACE,false);await tick(35)
  'climb':await tick(8);emit_key(KEY_SPACE,true);await tick(3);emit_key(KEY_SPACE,false);await tick(42)
 release_all();await tick(12 if compact else 26)
 if action in ['jump','roll','slide','vault','climb']:
  await wait_dual_ready('post_'+action+'_retrieval')
 if observe_episode:
  await tick(3) # Six actual60Hz final poses beyond first readiness, retained for boundary QA.
  var observed:Dictionary=geometry_observer.finish_episode()
  check(observed.passed,action+' exact post-protected observer reaches real readiness within 240 final frames')
 sample_enabled=false
 var states:Array=[];var crouched:=false;var finite:=true;var hidden:=0
 var allow_retract:bool=action in ['vault','climb']
 for i in range(start_index,records.size()):
  var row:Dictionary=records[i]
  if row.controller_state not in states:states.append(row.controller_state)
  crouched=crouched or row.crouched;finite=finite and row.finite
  if not row.gear_visible or not row.left_visible:hidden+=1
 var expected:String={'jump':'AIR','slide':'SLIDE','roll':'ROLL','vault':'VAULT','climb':'MANTLE'}.get(action,'GROUND')
 var result:={'traversal':action,'states':states,'expected_state':expected,'crouched':crouched,'finite':finite,'hidden_equipment_frames':hidden,'attacks_started':mission.melee.attack_id-attack_before,'end_state':mission.player.get_state_name(),'protected_body_samples':protected_body_samples,'protected_body_error':protected_body_error,'protected_arm_samples':protected_arm_samples,'protected_arm_error':protected_arm_error,'protected_nonarm_error':protected_nonarm_error,'allow_support_display_retraction':allow_retract,'start_frame':records[start_index].frame,'end_frame':serial,'actual_stats':mission.get_player_stats()}
 outcomes.append(result);print('DUAL_INPUT_TRAVERSAL|'+JSON.stringify(result))
 check(expected in states and (action!='crouch' or crouched),action+' original state entry')
 check(finite and (hidden==0 if not allow_retract else true) and result.attacks_started==0 and mission.player.get_state_name()=='GROUND',action+' expected display convention and ground recovery')
 # Original arm equality is intentionally replaced: authorized held carry changes arms,
 # while original controller/non-arm body remains exact. Actual support arms are checked separately.
 check(protected_body_error<.00001 and protected_nonarm_error<.00001,action+' original protected non-arm body preserved; held arms separately measured')
 verify_presentation(start_index,action,allow_retract,allow_retract)

func pending_interruption_case():
 if not await dual():return
 await settle(Vector3(0,0.04,10),0.0)
 if not await wait_dual_ready('settled_pending_roll'):return
 await key(KEY_X);await tick(12) # Ordinary toggle leaves the existing main sword.
 check(not mission.melee.dual_wield,'pending-roll setup uses normal X offhand toggle')
 var start_index:=records.size();var id:int=mission.melee.attack_id;var hits:int=mission.melee.hit_count
 label.text='REAL EARLY X + LMB THEN V ROLL | PENDING INPUT MUST CANCEL | ORIGINAL ROLL'
 begin_case('pending_equip_roll_interruption')
 if is_instance_valid(geometry_observer):geometry_observer.start_episode('pending_roll')
 await tick(1);await key(KEY_X);await tap(MOUSE_BUTTON_LEFT);await key(KEY_V);await tick(45)
 release_all();await wait_dual_ready('post_pending_roll_inventory_equip')
 if is_instance_valid(geometry_observer):
  await tick(3)
  var observed:Dictionary=geometry_observer.finish_episode()
  check(observed.passed,'pending roll observer reaches readiness with final boundary context')
 sample_enabled=false
 var saw_roll:=false
 for i in range(start_index,records.size()):saw_roll=saw_roll or records[i].controller_state=='ROLL'
 check(saw_roll,'early equipment interruption enters original real-input roll')
 check(mission.melee.attack_id==id and mission.melee.hit_count==hits and not mission.melee.get_state().attack_buffered,'roll cancels early buffered input without phantom attack or damage')
 verify_presentation(start_index,'pending_equip_roll_interruption',false,true,true)
 outcomes.append({'pending_interruption':true,'roll_seen':saw_roll,'attacks_started':mission.melee.attack_id-id,'hits_added':mission.melee.hit_count-hits,'end_ready':mission.melee.pose.is_dual_combat_ready(),'start_frame':records[start_index].frame,'end_frame':serial})
func push_case():
 if not await dual():return
 var crate:RigidBody3D=mission._push_crate
 await settle(crate.global_position+Vector3(0,0.04-crate.global_position.y,1.55),0.0)
 if not await wait_dual_ready('settled_push'):return
 label.text='ACTUAL W INPUT PUSH | TEMPORARY EQUIPMENT DISPLAY RETRACTION | NOT BACK STOW'
 var start_index:=records.size();var before_attacks:int=mission.melee.attack_id;var inventory:Array=mission.melee.items.duplicate(true)
 var crate_start:Vector3=crate.global_position
 begin_case('push_equipment_display')
 if is_instance_valid(geometry_observer):geometry_observer.start_episode('push')
 await tick(2);emit_key(KEY_W,true);await tick(65)
 release_all();await tick(12)
 await wait_dual_ready('post_push_display_restore')
 if is_instance_valid(geometry_observer):
  await tick(3)
  var observed:Dictionary=geometry_observer.finish_episode()
  check(observed.passed,'push exact observer reaches real readiness within 240 post-support frames')
 sample_enabled=false
 verify_presentation(start_index,'push',true,true)
 check(mission.melee.items==inventory and mission.melee.attack_id==before_attacks,'push retains inventory without synthetic combat')
 outcomes.append({'push':true,'crate_movement_m':crate.global_position.distance_to(crate_start),'start_frame':records[start_index].frame,'end_frame':serial,'end_ready':mission.melee.pose.is_dual_combat_ready()})
func wall_proximity_case():
 if not await dual():return
 # Existing solid WestServiceBlock face: no new wall or controller-state fixture.
 await settle(Vector3(-6.65,0.04,1.0),PI/2.0)
 if not await wait_dual_ready('settled_wall_proximity'):return
 label.text='ORDINARY WALL PROXIMITY | NO PUSH / VAULT / MANTLE | SWORDS REMAIN DISPLAYED'
 var start_index:=records.size();begin_case('ordinary_wall_proximity');await tick(24);sample_enabled=false
 var support:=false;var opaque:=true
 for i in range(start_index,records.size()):
  var row:Dictionary=records[i];support=support or row.presentation.support
  for side in ['r','l']:
   var hand:Dictionary=row.presentation.hands[side];opaque=opaque and hand.displayed and hand.materials.min_alpha>=0.99999
 check(mission.melee.obstructed and not support,'wall negative control is actual obstruction without hand support')
 check(not support and opaque,'ordinary nearby wall never conceals either existing sword')
 verify_presentation(start_index,'ordinary_wall_proximity',false)
 outcomes.append({'wall_proximity':true,'support_seen':support,'both_fully_displayed':opaque,'obstructed':mission.melee.obstructed,'position':xyz(mission.player.global_position)})
func set_angle(name:String):
 angle=name
 if name=='gameplay':mission.player.get_node('CameraRig').get_camera().current=true;return
 review_camera.current=true
 var center:Vector3=Vector3(.4,1.25,13.9)
 var offset:Vector3={'front':Vector3(1.1,.8,2.4),'side':Vector3(4.0,0.9,.8),'closeup':Vector3(1.1,.45,2.5)}[name]
 review_camera.global_position=center+offset;review_camera.look_at(center);review_camera.fov=60 if name=='front' else (45 if name=='side' else 38)
func guard_case():
 if not await dual():return
 await ready_energy(100.0);await settle(Vector3(7.6,.04,13.9),PI)
 if not await wait_dual_ready('settled_guard'):return
 label.text='DUAL SWORD GUARD | RMB HOLD + T TRAINING RIG | ACTUAL INPUT'
 begin_case('dual_guard');var before:int=mission.melee.blocked_count
 await key(KEY_T);mouse(true,MOUSE_BUTTON_RIGHT);await tick(69 if compact else 75)
 check(mission.melee.phase=='block','RMB enters dual guard')
 mouse(false,MOUSE_BUTTON_RIGHT);await key(KEY_T);await tick(6 if compact else 20);sample_enabled=false
 outcomes.append({'guard':true,'blocked_delta':mission.melee.blocked_count-before,'last_damage':mission.melee.last_damage,'last_absorbed':mission.melee.last_absorbed,'end_phase':mission.melee.phase,'actual_stats':mission.get_player_stats()})
 check(mission.melee.blocked_count>before,'dual guard receives actual training hit')
func switching_case():
 label.text='NORMAL EQUIPMENT INPUT | 1 SWORD / 2 AXE / 3 SPEAR / 4 SHIELD / 5 DUAL / F UNEQUIP'
 await settle(Vector3(.4,.04,13.9),PI);begin_case('switching')
 if mission.melee.dual_wield:await key(KEY_X)
 if mission.melee.off_hand=='shield':await key(KEY_4)
 for pair in [[KEY_1,'sword'],[KEY_2,'axe'],[KEY_3,'spear']]:
  await key(pair[0]);await tick(8 if compact else 16)
  check(mission.melee.main_hand==pair[1] and not mission.melee.dual_wield and not mission.melee.two_handed,'single weapon '+pair[1])
 await key(KEY_1);await key(KEY_4);await tick(8 if compact else 20)
 check(mission.melee.off_hand=='shield' and not mission.melee.dual_wield,'shield replaces left sword')
 await key(KEY_5);await tick(8 if compact else 20)
 check(mission.melee.dual_wield and mission.melee.off_hand!='shield','5 selects two separate swords')
 if not await wait_dual_ready('equipment_key_5'):return
 await key(KEY_F);await tick(8 if compact else 20)
 check(mission.melee.main_hand=='' and mission.melee.off_hand=='' and not mission.melee.dual_wield,'F unequips both sword slots')
 await key(KEY_1);await key(KEY_X);await tick(8 if compact else 20);check(mission.melee.dual_wield,'1 then X selects both inventory swords')
 if not await wait_dual_ready('equipment_reselect'):return
 sample_enabled=false
func pickup_all():
 for kind in ['sword','sword_off','axe','spear','shield']:
  label.text='NORMAL E INPUT PICKUP | '+kind.to_upper()
  detail.text='Starting position and full armor are fixtures. All pickups use normal E input.'
  var item:Dictionary={}
  for candidate in mission.melee.targets:
   if candidate.weapon==kind:item=candidate;break
  if item.is_empty():check(false,kind+' pickup exists');continue
  await settle(Vector3(item.point.x,.04,item.point.z-1.2),PI)
  print('PICKUP_FIXTURE|',kind,'|nearest=',mission._nearest_target().get('id','none'),'|LOS=',mission._line_of_sight(item),'|can=',mission.melee.can_pickup(item),'|position=',mission.player.global_position)
  begin_case('pickup_'+kind);await key(KEY_E,42);await tick(2 if compact else 8);sample_enabled=false
  check(mission.melee._find(kind)>=0,kind+' normal E pickup')
 label.text='X EQUIPS TWO SWORDS | ACTUAL INVENTORY | ONE SWORD IN EACH HAND SLOT'
 label.text='INVENTORY EQUIP | EXISTING RIGHT STAYS SHOWN | LEFT APPEARS IN PREPARED CLOSED HAND'
 var equip_start:=records.size()
 # A labelled live camera fixture shows the actual visibility edge, not a pose replay.
 var center:Vector3=mission.player.global_position+Vector3.UP*1.15
 var front:Vector3=model.skeleton.global_basis*Vector3(0,0,1)
 review_camera.global_position=center+front*3.0+Vector3(0.65,0.25,0)
 review_camera.look_at(center);review_camera.fov=48;review_camera.current=true;angle='live_equipment_review'
 label.text+=' | LIVE REVIEW CAMERA'
 begin_case('initial_dual_equipment');await tick(1);await key(KEY_X)
 if not await wait_dual_ready('initial_X_inventory_equip'):return
 sample_enabled=false
 verify_presentation(equip_start,'initial_X_inventory_equip',false,true,true)
 set_angle('gameplay')
 check(mission.melee.dual_wield,'X equips dual swords before inventory review')
 await key(KEY_TAB);await tick(18 if compact else 50)
 if screenshots and DisplayServer.get_name()!='headless':root.get_texture().get_image().save_png(out+'/inventory-both-swords.png')
 await key(KEY_TAB);await tick(5)
 outcomes.append({'inventory':mission.melee.items.duplicate(true),'state_after_pickups':mission.melee.get_state(),'frame':serial})
func run():
 DirAccess.make_dir_recursive_absolute(out+'/stills');root.size=Vector2i(1280,720)
 root.content_scale_size=Vector2i(1920,1080);root.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS;root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
 mission=load('res://scenes/field_run.tscn').instantiate();root.add_child(mission);current_scene=mission
 model=mission.player.get_node('Model');Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
 if geometry_out!='':
  geometry_observer=GeometryObserver.new();geometry_observer.setup(self,geometry_out)
 mission.melee.combat_event.connect(func(event:Dictionary):
  var entry:=event.duplicate();entry['engine_frame']=entry.get('frame',0);entry['frame']=serial;entry['segment']=segment;entry['dual_combat_ready']=mission.melee.pose.is_dual_combat_ready();events.append(entry))
 node_added.connect(func(node:Node):
  if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:audio_nodes+=1)
 model.pose_mod.modification_processed.connect(before_body);model.melee_body.modification_processed.connect(after_body)
 model.push_hand_pose.modification_processed.connect(before_arms);model.melee_pose.modification_processed.connect(after_arms)
 review_camera=Camera3D.new();mission.add_child(review_camera)
 var layer:=CanvasLayer.new();layer.layer=50;root.add_child(layer)
 var bg:=ColorRect.new();layer.add_child(bg);bg.position=Vector2(300,8);bg.size=Vector2(1600,80);bg.color=Color(.02,.06,.08,.92);bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
 label=Label.new();layer.add_child(label);label.position=Vector2(315,15);label.add_theme_font_size_override('font_size',23)
 detail=Label.new();layer.add_child(detail);detail.position=Vector2(315,49);detail.add_theme_font_size_override('font_size',20)
 frame_stamp=Label.new();layer.add_child(frame_stamp);frame_stamp.position=Vector2(315,90);frame_stamp.add_theme_font_size_override('font_size',20)
 var badge:=Label.new();layer.add_child(badge);badge.position=Vector2(300,1045);badge.add_theme_font_size_override('font_size',18)
 badge.text='SCRIPTED INPUT IN ORIGINAL GAME SCENE, NOT HUMAN PLAY | POSITION / ARMOR / TARGET RESET / REVIEW CAMERA FIXTURES | SILENT 1x'
 var risk:=Label.new();layer.add_child(risk);risk.position=Vector2(300,975);risk.add_theme_font_size_override('font_size',18);risk.modulate=Color(1.0,.75,.35)
 risk.text=review_warning if review_warning!='' else 'DISPLAY: New items appear in prepared closed hands. Vault / mantle / push temporarily retract equipment.\nInventory presentation convention, not continuous physical back stow. Partial alpha remains displayed geometry.'
 await tick(10 if compact else 15)
 for slot in mission.armor.equipment:
  mission.armor.equipment[slot].equipped=true;mission.armor.equipment[slot].durability=mission.armor.Catalog.DATA[slot].max_durability;mission.armor.visuals[slot].visible=true
 await pickup_all()
 if not review_only and not traversals_only:
  await combat_case('hit',4);await combat_case('whiff',4);await combat_case('hit',1,MOUSE_BUTTON_MIDDLE)
  await combat_case('whiff',4,MOUSE_BUTTON_LEFT,'idle');await combat_case('whiff',4,MOUSE_BUTTON_LEFT,'walk')
  await guard_case();await switching_case();await pending_interruption_case()
 if not combat_only:
  if not review_only:
   for action in ['crouch','jump','slide','roll','vault','climb']:await traversal_case(action)
   await push_case();await wall_proximity_case()
  if not compact and not traversals_only:
   for view in ['front','side','closeup']:
    set_angle(view);await combat_case('whiff',4)
 set_angle('gameplay');release_all();check(audio_nodes==0,'no new audio nodes during gameplay')
 var early_dual_starts:=0
 for event in events:
  if event.event=='attack_started' and event.get('dual_wield',false) and not event.get('dual_combat_ready',false):early_dual_starts+=1
 check(early_dual_starts==0,'ordinary dual combat never starts before actual grip acquisition')
 if is_instance_valid(geometry_observer):check(geometry_observer.finish(),'exact input observer exports final poses with stable source and one update per frame')
 var data:={'build':build,'review_warning':review_warning,'fps':60,'delivery_fps':30,'compact_capture':compact,'total_frames':serial,'presentation_contract':'Inventory equip in prepared closed hand; actual vault/mantle/push permit 100ms temporary display retraction, not physical back stow; positive alpha is displayed geometry','fixtures':['player teleport','camera yaw reset','nine equipped armor slots','training target reset','separately labelled review camera views'],'method':'actual field_run runtime with InputEventKey and InputEventMouseButton; not human gameplay; no direct attack/damage/phase injection; no stats refill; normal-speed render','frames':records,'events':events,'input_events':input_log,'outcomes':outcomes,'checks':checks,'new_audio_nodes':audio_nodes,'failed_checks':failed}
 var file:=FileAccess.open(out+'/input-frames.json',FileAccess.WRITE);file.store_string(JSON.stringify(data,'  '));file.close()
 print('DUAL_SWORD_INPUT_RESULT|failed=',failed,'|frames=',serial,'|samples=',records.size(),'|audio_nodes=',audio_nodes)
 quit(0 if failed==0 else 3)
