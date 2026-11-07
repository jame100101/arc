extends "res://tools/dual_sword_clearance_export.gd"
## Same exact ordered 60-Hz fixture, with EVERY frame recorded for one bounded
## guard change. Optional --helper=/absolute/oracle_without_class_name.gd.
var temporal_rows: Array = []
var helper_path := ""
var temporal_out := "/tmp/dual_guard_temporal.json"
var installed := false
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--helper="):helper_path=arg.trim_prefix("--helper=")
  if arg.begins_with("--temporal-out="):temporal_out=arg.trim_prefix("--temporal-out=")
 await super.run()
 var f:=FileAccess.open(temporal_out,FileAccess.WRITE)
 f.store_string(JSON.stringify({"helper_oracle":helper_path,"runtime_helper_sha256":FileAccess.get_sha256("res://scripts/player/melee_dual_sword_pose.gd"),"fps":60,"rows":temporal_rows}));f.close()
 print("GUARD_TEMPORAL|",temporal_out,"|frames=",temporal_rows.size())
func advance_pose(phase:String,p:float,combo:int,enabled:bool):
 if not installed:
  if helper_path!="":model.melee_pose._dual_pose=load(helper_path).new()
  installed=true
 await super.advance_pose(phase,p,combo,enabled)
 var sk:=model.skeleton
 var body:Dictionary={}
 for name in ["root","pelvis","spine_01","spine_02","spine_03","Head","thigh_r","calf_r","foot_r","thigh_l","calf_l","foot_l"]:
  body[name]=xf(model._final_pose[sk.find_bone(name)])
 temporal_rows.append({"clip":clip,"time":clock_s,"combo":combo,"phase":phase,"p":p,"enabled":enabled,"right_weapon":xf(model.melee_pose.weapon.transform),"left_weapon":xf(model.melee_pose.off_weapon.transform),"left_elbow":vec(model._final_pose[sk.find_bone("lowerarm_l")].origin),"left_wrist":vec(model._final_pose[sk.find_bone("hand_l")].origin),"body":body})
