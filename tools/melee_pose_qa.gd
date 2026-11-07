extends SceneTree
## Numeric fixture, not live-input footage or a mesh-level penetration proof.
var out:="res://../qa/pose"
var model:CharacterAnimator
var obstructed:=false
func _initialize():run.call_deferred()
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
  if arg=="--blocked=1":obstructed=true
 DirAccess.make_dir_recursive_absolute(out)
 var world:=Node3D.new();root.add_child(world)
 model=CharacterAnimator.new();world.add_child(model);model.set_process(false)
 model.anim_tree.active=false
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.anim_player.play("idle")
 for warmup in 3:
  model.anim_player.advance(0.016)
  model.skeleton.advance(0.016)
  await process_frame
 var rows:Array[Dictionary]=[]
 var total:=0;var bad_torso:=0;var bad_head:=0;var max_error:=0.0;var max_reach:=0.0;var min_torso:=99.0;var min_head:=99.0
 for clip in ["idle","walk","crouch_walk"]:
  model.anim_player.play(clip)
  for kind in ["sword","axe","spear"]:
   for two in [false,true]:
    if kind=="spear" and two:continue
    for phase in ["idle","windup","attack","recovery","block"]:
     var row:={"clip":clip,"weapon":kind,"two_handed":two,"phase":phase,"samples":21,"max_grip_m":0.0,"max_reach_clamp_m":0.0,"min_torso_proxy_m":99.0,"min_head_proxy_m":99.0,"torso_proxy_intersections":0,"head_proxy_intersections":0}
     for sample in 21:
      model.melee_pose.blocked_pose=obstructed
      model.melee_pose.set_combat_state(kind,two,false,phase,float(sample)/20.0,true)
      model.anim_player.advance(0.037)
      model.skeleton.advance(0.037)
      await process_frame
      var debug:=model.melee_pose.get_debug_state()
      var error:=maxf(float(debug.right_grip_error_m),float(debug.left_grip_error_m) if two else 0.0)
      row.max_grip_m=maxf(row.max_grip_m,error)
      row.max_reach_clamp_m=maxf(row.max_reach_clamp_m,debug.reach_clamp_m)
      var clearance:=_clearance(kind)
      row.min_torso_proxy_m=minf(row.min_torso_proxy_m,clearance.x)
      row.min_head_proxy_m=minf(row.min_head_proxy_m,clearance.y)
      if clearance.x<0:row.torso_proxy_intersections+=1
      if clearance.y<0:row.head_proxy_intersections+=1
     total+=21;bad_torso+=row.torso_proxy_intersections;bad_head+=row.head_proxy_intersections
     max_error=maxf(max_error,row.max_grip_m);max_reach=maxf(max_reach,row.max_reach_clamp_m)
     min_torso=minf(min_torso,row.min_torso_proxy_m);min_head=minf(min_head,row.min_head_proxy_m)
     rows.append(row)
     print("POSE_QA|",clip,"|",kind,"|",two,"|",phase,"|",row)
 var result:={"engine":Engine.get_version_info().string,"method":"Authored pose fixture over idle/walk/crouch_walk animation clips; no mesh-level collision proof.","obstruction_fixture":obstructed,"samples":total,"max_grip_error_m":max_error,"max_reach_clamp_m":max_reach,"torso_proxy_intersections":bad_torso,"head_proxy_intersections":bad_head,"min_torso_proxy_m":min_torso,"min_head_proxy_m":min_head,"proxy_definition":"Weapon shaft/blade centerline sampled every ~2cm with approximate shaft/blade radius; torso vertical capsule radius 0.16m follows pelvis/spine03, head sphere radius 0.12m follows Head. Does not prove clearance from arms, armor, level geometry, or all animations.","rows":rows}
 var file:=FileAccess.open(out+"/pose_qa.json",FileAccess.WRITE);file.store_string(JSON.stringify(result,"  "));file.close()
 print("RESULT|POSE_QA|samples=",total,"|max_grip_m=",max_error,"|torso_proxy=",bad_torso,"|head_proxy=",bad_head,"|min_torso=",min_torso,"|min_head=",min_head)
 quit()
func _point(name:String)->Vector3:
 return model._final_pose[model.skeleton.find_bone(name)].origin
func _clearance(kind:String)->Vector2:
 var pelvis:=_point("pelvis")+Vector3(0,0.08,0)
 var chest:=_point("spine_03")+Vector3(0,0.13,0)
 var head:=_point("Head")+Vector3(0,0.065,0)
 var low:float=-0.7 if kind=="spear" else -0.23
 var high:float={"sword":1.03,"axe":0.76,"spear":1.27}[kind]
 var xf:=model.melee_pose.weapon.transform
 var min_torso:=99.0;var min_head:=99.0
 for i in 101:
  var p:=xf*Vector3(0,lerpf(low,high,float(i)/100.0),0)
  var closest:=Geometry3D.get_closest_point_to_segment(p,pelvis,chest)
  var radius:=0.022
  if kind=="sword" and float(i)/100.0>0.31:radius=0.035
  min_torso=minf(min_torso,p.distance_to(closest)-0.16-radius)
  min_head=minf(min_head,p.distance_to(head)-0.12-radius)
 if kind=="axe":
  for v in [Vector3(.24,.82,0),Vector3(.32,.67,0),Vector3(.27,.52,0)]:
   var p:Vector3=xf*v
   var closest:=Geometry3D.get_closest_point_to_segment(p,pelvis,chest)
   min_torso=minf(min_torso,p.distance_to(closest)-0.16-0.035)
   min_head=minf(min_head,p.distance_to(head)-0.12-0.035)
 return Vector2(min_torso,min_head)
