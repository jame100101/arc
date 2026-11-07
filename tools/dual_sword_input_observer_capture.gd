extends RefCounted
## Read-only observer attached to the real scene's final skeleton_updated signal.
## Never advances animation, writes pose/controller state, or starts combat.
var harness:SceneTree
var model:Node3D
var mission:Node3D
var output_path:=""
var rows:Array=[]
var episodes:Array=[]
var initial_sources:Dictionary={}
var manifest:Dictionary={}
var episode:Dictionary={}
var snapshots:=0
var duplicate_process_updates:=0
var last_process_frame:=-1
var completed:=false
func vec(v:Vector3)->Array:return [v.x,v.y,v.z]
func xf(t:Transform3D)->Array:return [vec(t.basis.x),vec(t.basis.y),vec(t.basis.z),vec(t.origin)]
func plain(value):
 match typeof(value):
  TYPE_TRANSFORM3D:return xf(value)
  TYPE_VECTOR3:return vec(value)
  TYPE_BASIS:return [vec(value.x),vec(value.y),vec(value.z)]
  TYPE_QUATERNION:return [value.x,value.y,value.z,value.w]
  TYPE_DICTIONARY:
   var result:Dictionary={}
   for key in value:result[key]=plain(value[key])
   return result
  TYPE_ARRAY:
   var result:Array=[]
   for item in value:result.append(plain(item))
   return result
 return value
func source_hashes()->Dictionary:
 var result:Dictionary={}
 for directory in ["scripts/player","scripts/game","scenes"]:
  for name in DirAccess.get_files_at("res://"+directory):
   if name.ends_with(".gd") or name.ends_with(".tscn"):
    var path:String=directory+"/"+name;result[path]=FileAccess.get_sha256("res://"+path)
 for path in ["project.godot","tools/record_dual_sword_inputs_capture.gd","tools/dual_sword_input_observer_capture.gd","assets/animations/twohand_fullbody.res","assets/animations/melee_cc0.res","assets/animations/ual_clips.res","assets/characters/ubc_male/ubc_male.scn"]:
  result[path]=FileAccess.get_sha256("res://"+path)
 return result
func setup(owner:SceneTree,path:String):
 harness=owner;mission=harness.mission;model=harness.model;output_path=path
 initial_sources=source_hashes()
 model.skeleton.skeleton_updated.connect(observe_final_pose)
func gather(node:Node3D,t:Transform3D,bone:int,label:String,result:Array):
 t=t*node.transform
 if node is MeshInstance3D and node.mesh:
  var vertices:Array=[]
  for v in node.mesh.get_faces():vertices.append(vec(t*v))
  result.append({"label":label,"bone":bone,"vertices":vertices,"mesh_name":str(node.name),"part_child_index":node.get_index()})
 for child in node.get_children():
  if child is Node3D:gather(child,t,bone,label,result)
func build_manifest():
 var sk:Skeleton3D=model.skeleton
 var names:Array=[];var parents:Array=[];var armor:Array=[];var skin:Array=[];var weapons:Dictionary={}
 for i in sk.get_bone_count():names.append(sk.get_bone_name(i));parents.append(sk.get_bone_parent(i))
 # Read equipped live geometry, including each actual BoneAttachment child.
 for slot in mission.armor.visuals:
  var root:Node3D=mission.armor.visuals[slot]
  for attachment in root.get_children():
   if not attachment is BoneAttachment3D:continue
   var bone:int=sk.find_bone(attachment.bone_name)
   for child in attachment.get_children():
    if child is Node3D:gather(child,Transform3D.IDENTITY,bone,str(slot)+":"+str(attachment.bone_name),armor)
 for node in model.character.find_children("*","MeshInstance3D",true,false):
  if not node.skin:continue
  var bindings:Array=[]
  for i in node.skin.get_bind_count():
   var bone:int=node.skin.get_bind_bone(i)
   if bone<0:bone=sk.find_bone(node.skin.get_bind_name(i))
   bindings.append({"bone":bone,"pose":xf(node.skin.get_bind_pose(i))})
  for si in node.mesh.get_surface_count():
   var a:Array=node.mesh.surface_get_arrays(si)
   if a[Mesh.ARRAY_BONES]==null:continue
   var vertices:Array=[]
   for v in a[Mesh.ARRAY_VERTEX]:vertices.append(vec(v))
   skin.append({"name":str(node.name),"vertices":vertices,"indices":Array(a[Mesh.ARRAY_INDEX]),"bones":Array(a[Mesh.ARRAY_BONES]),"weights":Array(a[Mesh.ARRAY_WEIGHTS]),"bindings":bindings})
 for side in ["r","l"]:
  var weapon:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
  if not is_instance_valid(weapon):continue
  var parts:Array=[];var markers:Dictionary={}
  for child in weapon.get_children():
   if child is Node3D:gather(child,Transform3D.IDENTITY,-1,"weapon_"+side,parts)
  for name in ["GripRight","GripLeft","Base","Tip"]:markers[name]=vec((weapon.get_node(name) as Node3D).position)
  weapons[side]={"parts":parts,"markers":markers,"own_hand_grip_marker":"GripRight","instance_id":weapon.get_instance_id()}
 manifest={"bones":names,"bone_parents":parents,"armor":armor,"skin":skin,"weapons":weapons}
func start_episode(action:String):
 if manifest.is_empty():build_manifest()
 episode={"action":action,"start_row":rows.size(),"seen_protected":false,"was_protected":false,"seen_non_ground":false,"controller_exit_row":-1,"protection_exit_row":-1,"first_ready_row":-1,"ready_tail_frames":0,"required_ready_tail_frames":6,"post_exit_frames":0,"timeout_frames":240,"timed_out":false,"finished":false}
 last_process_frame=-1
func observe_final_pose():
 if episode.is_empty() or episode.finished:return
 var sk:Skeleton3D=model.skeleton
 var pose:Node=model.melee_pose
 var process_frame:int=Engine.get_process_frames()
 if last_process_frame==process_frame:duplicate_process_updates+=1
 last_process_frame=process_frame
 snapshots+=1
 var protected:bool=harness.is_protected()
 var ground:bool=mission.player.state==PlayerController.State.GROUND
 var ready:bool=pose.is_dual_combat_ready()
 if not ground:episode.seen_non_ground=true
 if episode.seen_non_ground and ground and episode.controller_exit_row<0:episode.controller_exit_row=rows.size()
 if protected:episode.seen_protected=true
 if episode.seen_protected and episode.was_protected and not protected and episode.protection_exit_row<0:episode.protection_exit_row=rows.size()
 if episode.protection_exit_row>=0:episode.post_exit_frames+=1
 var stage:="approach"
 if protected:stage="protected"
 elif episode.protection_exit_row>=0:stage="post_protected_ready" if ready else "post_protected_retrieval"
 var poses:Array=[]
 var finite:=sk.global_transform.is_finite()
 var cache_error:=0.0
 for i in sk.get_bone_count():
  var actual:Transform3D=sk.get_bone_global_pose(i)
  poses.append(xf(actual));finite=finite and actual.is_finite()
  if i<model._final_pose.size():cache_error=maxf(cache_error,harness.pose_error(actual,model._final_pose[i]))
 var source_support_poses:Array=[]
 for source_pose in harness.arm_before:source_support_poses.append(xf(source_pose))
 var weapons:Dictionary={};var contacts:Dictionary={}
 for side in ["r","l"]:
  var weapon:Node3D=pose.weapon if side=="r" else pose.off_weapon
  if not is_instance_valid(weapon):continue
  var markers:Dictionary={}
  for name in ["GripRight","GripLeft","Base","Tip"]:markers[name]=vec(weapon.transform*(weapon.get_node(name) as Node3D).position)
  var hand:Transform3D=sk.get_bone_global_pose(sk.find_bone("hand_"+side))
  var anatomy:Dictionary=MeleeGripAnatomy.profile(sk,side)
  var palm:Vector3=hand*(anatomy.legacy_grip_local as Vector3)
  var hilt:Vector3=weapon.transform*(weapon.get_node("GripRight") as Node3D).position
  contacts[side]={"actual_palm_skeleton_space":vec(palm),"actual_hilt_skeleton_space":vec(hilt),"actual_palm_to_hilt_error_m":palm.distance_to(hilt)}
  var alpha_values:Array=[]
  var material_index:=0
  for child in weapon.find_children("*","MeshInstance3D",true,false):
   if child.material_override is StandardMaterial3D:
    alpha_values.append({"index":material_index,"mesh":str(child.name),"path":str(weapon.get_path_to(child)),"alpha":child.material_override.albedo_color.a,"transparency":child.material_override.transparency})
    material_index+=1
  weapons[side]={"actual_material_alpha":alpha_values,"transform":xf(weapon.transform),"world_transform":xf(weapon.global_transform),"render_world_transform":xf(model.render_xf(weapon)),"visible":weapon.is_visible_in_tree(),"instance_id":weapon.get_instance_id(),"markers_skeleton_space":markers,"getter_tip_world":vec(pose.get_weapon_tip_world(side)),"getter_base_world":vec(pose.get_weapon_base_world(side))}
  finite=finite and weapon.transform.is_finite()
 var helper=pose._dual_pose
 var acquired:bool=helper.is_acquired()
 var acquisition:Dictionary=plain(helper.acquisition_state())
 var floor_r:Vector3=pose.carry_floor_correction
 var floor_l:Vector3=pose.carry_off_floor_correction
 var floor_debug:={"right_world":vec(floor_r),"left_world":vec(floor_l),"right_magnitude_m":floor_r.length(),"left_magnitude_m":floor_l.length()}
 var debug:Dictionary=plain(pose.get_debug_state())
 debug["floor_correction"]=floor_debug
 var equipped:Dictionary={}
 for slot in mission.armor.visuals:equipped[slot]=mission.armor.visuals[slot].is_visible_in_tree()
 var row:={"clip":"input_"+str(episode.action),"action":episode.action,"kind":"sword","dual":mission.melee.dual_wield,"two":false,"phase":mission.melee.phase,"p":mission.melee.progress,"combo_index":mission.melee.combo_index,"combo_chained":mission.melee.combo_chained,"combo_from_progress":mission.melee.combo_from_progress,"combo_from_index":mission.melee.combo_from_index,"attack_hand":mission.melee.attack_hand,"enabled":pose.combat_enabled,"stage":stage,"step":rows.size()-int(episode.start_row),"time_s":harness.serial/60.0,"harness_frame":harness.serial,"process_frame":process_frame,"frames_drawn_before_final_pose":Engine.get_frames_drawn(),"physics_frame":Engine.get_physics_frames(),"snapshot_id":snapshots,"poses":poses,"source_support_poses":source_support_poses,"weapons":weapons,"debug":debug,"acquisition_state":acquisition,"acquired":acquired,"public_ready":ready,"floor_correction":floor_debug,"skeleton_global_transform":xf(sk.global_transform),"skeleton_render_transform":xf(model._final_xf),"player_global_transform":xf(mission.player.global_transform),"player_position":vec(mission.player.global_position),"controller_state":mission.player.get_state_name(),"animation":model.anim_state,"anim_state":model.anim_state,"protected":protected,"crouched":mission.player.is_crouched,"actual_ready":ready,"contacts":contacts,"finite":finite,"final_pose_cache_error":cache_error,"armor_visible":equipped}
 row.merge({"support_state":support_state(),"current_action_phase":mission.melee.phase,"current_carry_mode":pose.carry_mode,"last_acquisition_metadata":acquisition,"acquisition_metadata_semantics":"Retained last acquisition route metadata; hands.phase is not the current combat/action phase."})
 rows.append(row)
 if episode.protection_exit_row>=0 and ready and episode.first_ready_row<0:episode.first_ready_row=rows.size()-1
 if episode.first_ready_row>=0:
  episode.ready_tail_frames=rows.size()-1-int(episode.first_ready_row)
  if episode.ready_tail_frames>=episode.required_ready_tail_frames:episode.finished=true
 if episode.first_ready_row<0 and int(episode.post_exit_frames)>240:episode.timed_out=true;episode.finished=true
 episode.was_protected=protected
func support_state()->Dictionary:
 # Read-only snapshot at the same final update; source endpoints come from the
 # existing pre-melee PushHandContact callback, never a re-sampled animation.
 var sk:Skeleton3D=model.skeleton
 var source_hands:Dictionary={};var source_endpoints:Dictionary={}
 for side in ["l","r"]:
  var endpoints:Dictionary={}
  for prefix in ["clavicle","upperarm","lowerarm","hand"]:
   var bone:int=sk.find_bone(prefix+"_"+side)
   if bone>=0 and bone<harness.arm_before.size():
    var source:Transform3D=harness.arm_before[bone]
    endpoints[prefix]={"bone":bone,"skeleton_transform":xf(source),"raw_world_transform":xf(sk.global_transform*source),"render_world_transform":xf(model._final_xf*source)}
    if prefix=="hand":source_hands[side]=xf(source)
  source_endpoints[side]=endpoints
 var plants:Array=[];var targets:Array=[]
 for target in model._ik_t:
  plants.append(vec(target.global_position));targets.append(xf(target.global_transform))
 return {"hand_order":["l","r"],"source_hands":source_hands,"source_endpoints":source_endpoints,"source_endpoint_origin":"existing harness.arm_before snapshot after PushHandContact and before melee modifier","hand_w":plain(model.hand_w),"functional":plain(model.hand_contact),"hand_contact":plain(model.hand_contact),"hand_ik_weight":model.hand_ik_weight,"core_w":plain(model._core_w),"core_plan":plain(model._core_plan),"plants":plants,"plant_set":plain(model._plant_set),"ik_target_world_transforms":targets,"ik_filtered_target_world":plain(model._ik_tf_world),"tr_top":model._tr_top,"tr_clip_time_s":model._tr_clip_t,"tr_reach":model._tr_reach,"core_progress":model._core_u,"core_release_time_s":model._core_release_t,"vault_tail":model._vault_tail,"push_w":model.push_w,"push_hand_normal":vec(model.push_hand_pose.hand_surface_normal),"push_hand_forward":vec(model.push_hand_pose.hand_forward),"push_hand_weight":model.push_hand_pose.hand_weight,"push_hand_targets_world":plain(model.push_hand_t),"push_normal_world":vec(model._push_n),"push_face":{"normal":vec(model.push_face.normal),"d":model.push_face.d},"push_hold_time_s":model._push_hold,"push_tall":model._push_tall,"controller_pushing":mission.player.is_pushing,"controller_push_point_world":vec(mission.player.push_point),"controller_push_normal_world":vec(mission.player.push_normal),"controller_traverse_kind":mission.player.traverse_kind,"controller_traverse_time_s":mission.player._tr_time,"controller_traverse_duration_s":mission.player._tr_duration,"wall_obstructed":mission.melee.obstructed,"pose_blocked":model.melee_pose.blocked_pose,"obstruction_blend":model.melee_pose._obstruction_blend}
func finish_episode()->Dictionary:
 var result:=episode.duplicate(true)
 result["end_row_exclusive"]=rows.size()
 result["captured_frames"]=rows.size()-int(episode.start_row)
 result["passed"]=bool(episode.seen_protected) and int(episode.protection_exit_row)>=0 and int(episode.first_ready_row)>=0 and not bool(episode.timed_out) and int(episode.ready_tail_frames)>=int(episode.required_ready_tail_frames)
 episodes.append(result);episode.clear()
 return result
func finish()->bool:
 if completed:return false
 completed=true
 var final_sources:=source_hashes()
 var unchanged:=initial_sources==final_sources
 var valid_final_poses:=true
 for row in rows:valid_final_poses=valid_final_poses and row.finite and row.final_pose_cache_error<0.00001 and row.poses.size()==manifest.bones.size()
 var data:=manifest.duplicate(true)
 data.merge({"fixture_version":"dual_swords_actual_input_observer_v2_display","method":"Read-only final skeleton_updated observer in original field_run scene. Physical key/mouse events only. Every protected episode and every final 60-Hz retrieval pose through actual readiness. No pose/phase/controller-state injection.","fps":60,"rows":rows,"episodes":episodes,"snapshot_count":snapshots,"duplicate_process_updates":duplicate_process_updates,"valid_final_poses":valid_final_poses,"source_sha256_at_start":initial_sources,"source_sha256_at_end":final_sources,"sources_unchanged_during_export":unchanged,"skeleton_global_transform":rows[0].skeleton_global_transform if not rows.is_empty() else xf(model.skeleton.global_transform),"per_row_skeleton_world_transforms":true,"input_events":harness.input_log,"fixtures":["player starting teleport","camera yaw reset","nine equipped armor slots","normal E pickups"],"limits":["Use each row's skeleton_global_transform for public getters, not the header transform.","skeleton_render_transform is the model's exact final-pose rendered world frame.","Grip errors are contact diagnostics, not mesh-clearance proof.","Positive actual material alpha remains displayed geometry. Inventory display retraction is not physical back stow."]})
 DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
 var f:=FileAccess.open(output_path,FileAccess.WRITE)
 if f==null:return false
 f.store_string(JSON.stringify(data));f.close()
 print("DUAL_INPUT_OBSERVER|",output_path,"|rows=",rows.size(),"|episodes=",episodes.size(),"|sources_unchanged=",unchanged)
 return unchanged and not rows.is_empty() and duplicate_process_updates==0 and valid_final_poses
