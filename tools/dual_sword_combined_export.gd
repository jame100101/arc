extends "res://tools/dual_sword_clearance_export.gd"
## QA only: readiness-aware ordered fixture; every actual update is retained.
## Guard and attacks wait for the public readiness accessor, bounded at 240
## enabled updates. This is a native modifier fixture, not actual-input gameplay.
var temporal_rows: Array = []
var helper_path := ""
var temporal_out := "/tmp/dual_final_temporal.json"
var installed := false
var tracked_clip := ""
var clip_frame := -1
var scheduled_frame := -1
var acquisition_updates := 0
var source_pose_cache:Array=[]

func capture_source_pose():
 source_pose_cache.clear()
 for bone in model.skeleton.get_bone_count():source_pose_cache.append(xf(model.skeleton.get_bone_global_pose(bone)))


func json_value(value):
 if value is Transform3D:return xf(value)
 if value is Vector3:return vec(value)
 if value is Dictionary:
  var result:Dictionary={}
  for key in value:result[key]=json_value(value[key])
  return result
 if value is Array:
  var result:Array=[]
  for item in value:result.append(json_value(item))
  return result
 return value

func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--helper="):helper_path=arg.trim_prefix("--helper=")
  if arg.begins_with("--temporal-out="):temporal_out=arg.trim_prefix("--temporal-out=")
 await super.run()
 var f:=FileAccess.open(temporal_out,FileAccess.WRITE)
 assert(f!=null)
 f.store_string(JSON.stringify({"helper_oracle":helper_path,"fps":60,"source_sha256_at_start":initial_sources,"source_sha256_at_end":source_hashes(),"rows":temporal_rows}))
 f.close()
 print("FINAL_TEMPORAL|",temporal_out,"|frames=",temporal_rows.size())

func source_hashes()->Dictionary:
 var hashes:=super.source_hashes()
 var own_path:String=get_script().resource_path.trim_prefix("res://")
 hashes[own_path]=FileAccess.get_sha256("res://"+own_path)
 hashes["assets/characters/ubc_male/ubc_male.scn"]=FileAccess.get_sha256("res://assets/characters/ubc_male/ubc_male.scn")
 if helper_path!="":hashes[helper_path]=FileAccess.get_sha256(helper_path)
 return hashes

func save_row(_phase:String,_p:float,_combo:int,_enabled:bool,_stage:String,_step:int):
 pass # Dense rows are saved below, never mixed with sparse fixture checkpoints.

func advance_pose(phase:String,p:float,combo:int,enabled:bool):
 if not installed:
  model.push_hand_pose.modification_processed.connect(capture_source_pose)
  if helper_path!="":model.melee_pose._dual_pose=load(helper_path).new()
  installed=true
 if tracked_clip!=clip:
  tracked_clip=clip
  clip_frame=-1
  scheduled_frame=-1
  acquisition_updates=0
 scheduled_frame+=1
 if enabled and phase in ["block","windup","attack"]:
  while not model.melee_pose.is_dual_combat_ready():
   assert(acquisition_updates<240,"Dual acquisition did not reach public readiness within 240 actual enabled updates")
   await capture_update("idle",0.0,0,true,"draw")
 var stage:="chain"
 if scheduled_frame<36:stage="warmup"
 elif scheduled_frame<67:stage="carry"
 elif scheduled_frame<104:stage="draw"
 elif scheduled_frame<123:stage="ready"
 elif scheduled_frame<160:stage="guard"
 elif scheduled_frame<185:stage="guard_release"
 await capture_update(phase,p,combo,enabled,stage)

func capture_update(phase:String,p:float,combo:int,enabled:bool,stage:String):
 clip_frame+=1
 await super.advance_pose(phase,p,combo,enabled)
 if enabled:acquisition_updates+=1
 var sk:=model.skeleton
 var parts:Dictionary={}
 for name in ["root","pelvis","spine_01","spine_02","spine_03","Head","thigh_r","calf_r","foot_r","thigh_l","calf_l","foot_l","clavicle_r","upperarm_r","lowerarm_r","hand_r","clavicle_l","upperarm_l","lowerarm_l","hand_l"]:
  parts[name]=xf(model._final_pose[sk.find_bone(name)])
 var helper=model.melee_pose._dual_pose
 var acquired:bool=helper.has_method("is_acquired") and helper.is_acquired()
 var public_ready:bool=model.melee_pose.is_dual_combat_ready()
 var acquisition:Dictionary=json_value(helper.acquisition_state()) if helper.has_method("acquisition_state") else {}
 if enabled and (not acquired or acquisition.get("mode","")=="draw"):stage="draw"
 var palms:Dictionary={}
 for side in ["r","l"]:
  var hand:Transform3D=model._final_pose[sk.find_bone("hand_"+side)]
  var local:Vector3=MeleeGripAnatomy.profile(sk,side).legacy_grip_local
  palms[side]=vec(hand*local)
 temporal_rows.append({"clip":clip,"clip_frame":clip_frame,"time":clock_s,"combo":combo,"phase":phase,"p":p,"enabled":enabled,"stage":stage,"carry_mode":model.melee_pose.carry_mode,"acquired":acquired,"public_ready":public_ready,"acquisition_state":acquisition,"skeleton_global_transform":xf(sk.global_transform),"palms":palms,"debug":model.melee_pose.get_debug_state(),"right_weapon":xf(model.melee_pose.weapon.transform),"left_weapon":xf(model.melee_pose.off_weapon.transform),"left_elbow":parts.lowerarm_l[3],"left_wrist":parts.hand_l[3],"right_elbow":parts.lowerarm_r[3],"right_wrist":parts.hand_r[3],"parts":parts})
 if enabled:
  super.save_row(phase,p,combo,enabled,stage,clip_frame)
  rows[-1]["acquired"]=acquired
  rows[-1]["public_ready"]=public_ready
  rows[-1]["acquisition_state"]=acquisition
  rows[-1]["skeleton_global_transform"]=xf(sk.global_transform)
  rows[-1]["source_support_poses"]=source_pose_cache.duplicate(true)
  rows[-1]["skeleton_render_transform"]=xf(model._final_xf)
  rows[-1]["contacts"]={}
  for side in ["r","l"]:
   var weapon:Node3D=model.melee_pose.weapon if side=="r" else model.melee_pose.off_weapon
   var alphas:Array=[]
   for mesh in weapon.find_children("*","MeshInstance3D",true,false):
    var material:Material=mesh.material_override
    if material is StandardMaterial3D:alphas.append({"mesh":str(mesh.name),"alpha":material.albedo_color.a,"transparency":material.transparency})
   rows[-1].weapons[side]["actual_material_alpha"]=alphas
   rows[-1].weapons[side]["visible"]=weapon.is_visible_in_tree()
   var palm:Vector3=Vector3(palms[side][0],palms[side][1],palms[side][2])
   var hilt:Vector3=weapon.transform*(weapon.get_node("GripRight") as Node3D).position
   rows[-1].contacts[side]={"actual_palm_to_hilt_error_m":palm.distance_to(hilt),"actual_palm_skeleton_space":vec(palm),"actual_hilt_skeleton_space":vec(hilt)}
