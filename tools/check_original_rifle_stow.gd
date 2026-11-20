extends SceneTree
var pc:Node3D
func _initialize():run.call_deferred()
func run():
 var world:=Node3D.new();root.add_child(world);current_scene=world
 var floor_body:=StaticBody3D.new();world.add_child(floor_body)
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(20,0.2,20);shape.shape=box;shape.position.y=-0.1;floor_body.add_child(shape)
 pc=load('res://scenes/player.tscn').instantiate();world.add_child(pc);pc.position=Vector3(0,0.05,0)
 var am=pc.get_node('Model');var pose=am.firearm_pose
 for i in 45:await physics_frame;await process_frame
 pose.equipped=true;pose.usable=true
 pose.aiming=OS.get_cmdline_user_args().has("--ads")
 for i in 40:await physics_frame;await process_frame
 print('START ',pose.weapon.transform)
 var before:Transform3D=pose.weapon.transform
 pose.begin_stow()
 var frames=[];var max_grip:=0.0;var max_reach:=0.0
 for i in 79:
  pose.stow_time=float(i)/60.0
  await process_frame;await process_frame
  if i==0:print('START_DISCONTINUITY_M ',before.origin.distance_to(pose.weapon.position),' ROT_RAD ',before.basis.get_rotation_quaternion().angle_to(pose.weapon.basis.get_rotation_quaternion()))
  var s=am.skeleton;var d:Dictionary=pose.stow_debug.duplicate(true)
  max_grip=maxf(max_grip,d.get('right_grip_error',0.0));max_reach=maxf(max_reach,d.get('reach_error',0.0))
  var bones={}
  for n in ['upperarm_r','lowerarm_r','hand_r','upperarm_l','lowerarm_l','hand_l']:
   var t=s.get_bone_global_pose(s.find_bone(n));bones[n]=[t.origin.x,t.origin.y,t.origin.z]
  d['bones']=bones;d['weapon']=var_to_str(pose.weapon.transform);frames.append(d)
 var file=FileAccess.open('res://.audit/holster-numeric-ads.json' if pose.aiming else 'res://.audit/holster-numeric.json',FileAccess.WRITE);file.store_string(JSON.stringify(frames))
 print('MAX_GRIP ',max_grip,' MAX_REACH ',max_reach)
 quit(1 if max_grip>0.003 or max_reach>0.003 else 0)
