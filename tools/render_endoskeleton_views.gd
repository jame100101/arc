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
 for i in 40:await physics_frame;await process_frame
 print('START ',pose.weapon.transform)
 pose.begin_stow()
 var sk=am.skeleton
 var source_poses=[]
 for b in sk.get_bone_count():source_poses.append(sk.get_bone_pose(b))
 pc.set_physics_process(false);am.set_process(false);am.anim_tree.active=false
 pc.get_node('CameraRig').set_process(false);pc.get_node('CameraRig').set_physics_process(false)
 var modifiers=[]
 for child in sk.get_children():
  if child is SkeletonModifier3D:modifiers.append(child)
 var camera:=Camera3D.new();world.add_child(camera);camera.current=true
 var light:=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=Vector3(-35,-30,0);light.light_energy=1.2
 var en:=WorldEnvironment.new();world.add_child(en);en.environment=Environment.new();en.environment.background_mode=Environment.BG_COLOR;en.environment.background_color=Color(0.18,0.20,0.23);en.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;en.environment.ambient_light_color=Color.WHITE;en.environment.ambient_light_energy=0.65
 root.size=Vector2i(640,640)
 DirAccess.make_dir_recursive_absolute("res://.audit/endoskeleton-views")
 var sync_failures:=0
 var frames=[];var max_grip:=0.0;var max_reach:=0.0
 for i in [0,30,42,54,66,78,90]:
  for b in sk.get_bone_count():sk.set_bone_pose(b,source_poses[b])
  for modifier in modifiers:modifier.active=true
  pose.stow_time=minf(float(i)/60.0,1.30)
  if i>=78:pose.stowing=false;pose.equipped=false;pose.back_stowed=true
  await process_frame;await process_frame
  var frozen=am._final_pose.duplicate()
  for modifier in modifiers:modifier.active=false
  for b in sk.get_bone_count():
   var parent=sk.get_bone_parent(b)
   sk.set_bone_pose(b,frozen[parent].affine_inverse()*frozen[b] if parent>=0 else frozen[b])
  var expected_digest:=""
  var view_states=[]
  if true:
   for angle in [0,90,180,270]:
    var a=deg_to_rad(float(angle));camera.position=Vector3(sin(a)*2.8,1.35,cos(a)*2.8);camera.look_at(Vector3(0,1.0,0));camera.make_current();await process_frame;await process_frame;await RenderingServer.frame_post_draw
    var matrices=[]
    for bone in sk.get_bone_count():matrices.append(var_to_str(sk.get_bone_global_pose(bone)))
    var digest=JSON.stringify(matrices).sha256_text()
    if expected_digest.is_empty():expected_digest=digest
    if digest!=expected_digest:sync_failures+=1
    view_states.append({'angle':angle,'time':pose.stow_time,'bones_sha256':digest,'weapon':var_to_str(pose.weapon.transform)})
    root.get_texture().get_image().save_png('res://.audit/endoskeleton-views/f%02d_a%03d.png'%[i,angle])
  var s=am.skeleton;var d:Dictionary=pose.stow_debug.duplicate(true)
  max_grip=maxf(max_grip,d.get('right_grip_error',0.0));max_reach=maxf(max_reach,d.get('reach_error',0.0))
  var bones={}
  for n in ['upperarm_r','lowerarm_r','hand_r','upperarm_l','lowerarm_l','hand_l']:
   var t=s.get_bone_global_pose(s.find_bone(n));bones[n]=[t.origin.x,t.origin.y,t.origin.z]
  d['view_states']=view_states;d['bones']=bones;d['weapon']=var_to_str(pose.weapon.transform);frames.append(d)
 var file=FileAccess.open('res://.audit/endoskeleton-views/samples.json',FileAccess.WRITE);file.store_string(JSON.stringify(frames))
 print('SYNC_FAILURES ',sync_failures)
 print('MAX_GRIP ',max_grip,' MAX_REACH ',max_reach)
 quit(1 if sync_failures>0 or max_grip>0.003 or max_reach>0.003 else 0)
