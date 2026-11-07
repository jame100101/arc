extends SceneTree
## Real engine animation fixture, not human gameplay or generated motion.
const Catalog=preload('res://scripts/game/melee_catalog.gd')
var model:CharacterAnimator
var label:Label
var snapshots:=0
var serial:=0
var out:='/tmp/dual_sword_capture'
var records:Array=[]
var smoke:=false
var quick:=false
var closeup:=false
var cameras:Array[Camera3D]=[]
var acquisition_waits:Array=[]
func _initialize():run.call_deferred()
func xyz(v:Vector3)->Array:return [v.x,v.y,v.z]
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with('--out='):out=arg.trim_prefix('--out=')
  if arg=='--smoke':smoke=true
  if arg=='--quick':quick=true
  if arg=='--closeup':closeup=true
 DirAccess.make_dir_recursive_absolute(out+'/stills')
 root.size=Vector2i(1800,1000);root.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();world.add_child(env);env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color('17212b')
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color('c9d7e6');env.environment.ambient_light_energy=0.8
 for angles in [Vector3(-35,-25,0),Vector3(-20,145,0)]:
  var sun:=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=angles;sun.light_energy=1.1
 model=CharacterAnimator.new();world.add_child(model);model.rotation.y=PI
 model.set_process(false);model.anim_tree.active=false
 model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.skeleton_updated.connect(func():snapshots+=1)
 for slot in ['chest','helmet','shoulder_l','shoulder_r','glove_l','glove_r','belt','legs','boots']:
  ArmorVisual.create_slot_equipped(model.skeleton,slot)
 var views:=[Vector3(0,1.15,-4),Vector3(4,1.15,0.30),Vector3(-2.8,1.8,3.3)]
 for i in 3:
  var panel:=SubViewportContainer.new();root.add_child(panel);panel.position=Vector2(i*600,100);panel.size=Vector2(600,850)
  var view:=SubViewport.new();panel.add_child(view);view.size=Vector2i(600,850);view.world_3d=root.world_3d;view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
  var camera:=Camera3D.new();camera.physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF;view.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=5.2;camera.position=views[i];camera.look_at_from_position(views[i],Vector3(0,1.18,0.30 if i==1 else 0.0));camera.far=30
  # Center both independent sword arcs; old one-weapon lateral camera offsets are removed.
  cameras.append(camera)
  var caption:=Label.new();root.add_child(caption);caption.position=Vector2(i*600+20,103);caption.text=(['RIGHT GRIP','LEFT GRIP','BOTH / ABOVE'] if closeup else ['FRONT','RIGHT SIDE','REAR OBLIQUE'])[i];caption.add_theme_font_size_override('font_size',24)
 label=Label.new();root.add_child(label);label.position=Vector2(22,18);label.add_theme_font_size_override('font_size',28)
 var badge:=Label.new();root.add_child(badge);badge.position=Vector2(22,61);badge.text='NATIVE GODOT POSE FIXTURE | NOT INPUT GAMEPLAY | NINE ARMOR SLOTS | 30 FPS | THREE SYNCHRONIZED VIEWS';badge.add_theme_font_size_override('font_size',19)
 var foot:=Label.new();root.add_child(foot);foot.position=Vector2(22,961);foot.text='Inventory item appears in a prepared closed hand. Not physical back draw. Actual-input film covers support/display transitions.';foot.add_theme_font_size_override('font_size',18)
 await process_frame
 for gait in (['idle'] if quick else ['idle','walk','jog','sprint','crouch_idle','crouch_walk']):
  for i in (3 if smoke else 24):await sample('sword',false,gait,'idle',0.0,i/30.0,false,i in [0,12,23],0,false,0)
 # Four deliberately queued strokes in all repaired stances: right A, left A, right B, left B.
 for attack_gait in ['idle','crouch_idle','crouch_walk']:
  # Let stance/equipment transfer settle naturally before starting each chain.
  for i in (3 if smoke else 15):await sample('sword',false,attack_gait,'idle',0.0,i/30.0,false,i==14,0,false,0)
  if not await wait_fixture_ready(attack_gait):quit(3);return
  var clock:=0.0
  for index in (range(1) if smoke else range(4)):
   for phase in ['windup','attack','recovery']:
    var key:String='active' if phase=='attack' else phase
    var end_p:=0.18 if phase=='recovery' and index<3 else 1.0
    var duration:float=Catalog.DATA.sword[key]
    var steps:=maxi(2,ceili(duration*end_p*30))
    for i in range(steps+1):
     await sample('sword',false,attack_gait,phase,minf(i/30.0/duration,end_p),clock,false,i in [0,steps/2,steps],index,index>0,(index+3)%4)
     clock+=1.0/30.0
 for phase in ['block','idle']:
  for i in (3 if smoke else 24):await sample('sword',false,'idle',phase,0.0,i/30.0,false,i in [0,12,23],0,false,0)
 var file:=FileAccess.open(out+'/frames.json',FileAccess.WRITE)
 file.store_string(JSON.stringify({'fixture':'real Godot runtime animation, not input gameplay or generated motion','presentation_contract':'New equipment is inventory display in prepared closed hands, not physical back draw. Actual-input film separately covers support display retraction.','fps':30,'armor_slots':9,'views':(['right_grip','left_grip','both_above'] if closeup else ['front','right_side','rear_oblique']),'closeup_tracking':closeup,'acquisition_waits':acquisition_waits,'closeup_limit':'Camera framing is measured at each pose; this is not a continuous palm mesh clearance claim. Exact pose witnesses and geometry report are separate.','frames':records},'  '))
 print('DUAL_SWORD_CAPTURE|frames=',serial,'|snapshots=',snapshots,'|out=',out)
 quit()
func wait_fixture_ready(gait:String)->bool:
 var start:=serial
 for i in 120:
  if model.melee_pose.is_dual_combat_ready():break
  await sample('sword',false,gait,'idle',0.0,i/30.0,false,i%15==0,0,false,0)
 var acquired:bool=model.melee_pose.is_dual_combat_ready()
 acquisition_waits.append({'gait':gait,'start_frame':start,'end_frame':serial,'waited_frames':serial-start,'timeout_frames':120,'ready':acquired})
 if not acquired:push_error('Dual fixture did not acquire both real grips within 120 frames: '+gait)
 return acquired
func sample(kind:String,two:bool,gait:String,phase:String,p:float,t:float,shield:bool,save:bool,index:int=0,chained:bool=false,from_index:int=0):
 model.skeleton.reset_bone_poses()
 model.p_speed={'idle':0.0,'walk':2.0,'jog':4.0,'sprint':7.0,'crouch_idle':0.0,'crouch_walk':1.0}[gait]
 if model.anim_player.current_animation!=gait:model.anim_player.play(gait)
 model.anim_player.seek(fmod(t,model.anim_player.get_animation(gait).length),true)
 model.melee_pose.blocked_pose=false
 model.melee_pose.set_combat_state('sword',false,false,phase,p,true,false,index,chained,0.18,true,'r' if index%2==0 else 'l',from_index)
 var before:=snapshots
 model.skeleton.advance(1.0/30.0)
 # Await this pose's deferred skin/bone update, then center cameras before its render.
 if snapshots==before:await model.skeleton.skeleton_updated
 label.text='DUAL SWORDS | %s | %s %.2f | %s STRIKE %d | FRAME %04d'%[gait.to_upper(),phase.to_upper(),p,('RIGHT' if index%2==0 else 'LEFT'),index+1,serial]
 if snapshots-before!=1 or model._final_pose.size()!=model.skeleton.get_bone_count():
  push_error('Missing or duplicate final pose at frame '+str(serial));quit(2);return
 if closeup:
  var left:Vector3=model._final_pose[model.skeleton.find_bone('hand_l')].origin
  var right:Vector3=model._final_pose[model.skeleton.find_bone('hand_r')].origin
  var center:Vector3=model.skeleton.global_transform*((left+right)*0.5)
  var right_world:Vector3=model.skeleton.global_transform*right
  var left_world:Vector3=model.skeleton.global_transform*left
  var targets:Array[Vector3]=[right_world,left_world,center]
  var directions:=[Vector3(0.4,0.15,1),Vector3(-0.4,0.15,1),Vector3(0,1,0.3)]
  for i in cameras.size():
   cameras[i].size=0.85 if i<2 else 1.85
   cameras[i].look_at_from_position(targets[i]+directions[i].normalized()*4.0,targets[i]);cameras[i].reset_physics_interpolation()
 if DisplayServer.get_name()!='headless':await RenderingServer.frame_post_draw
 else:await process_frame
 var bones:={}
 for name in ['spine_03','upperarm_l','lowerarm_l','hand_l','upperarm_r','lowerarm_r','hand_r']:
  bones[name]=xyz(model._final_pose[model.skeleton.find_bone(name)].origin)
 if phase=='attack':
  var expected:=('Dual_Crouch_' if gait.begins_with('crouch') else 'Dual_Lane_')+('A' if index<2 else 'B')+('_Right' if index%2==0 else '_Left')
  if model.melee_pose.source_clip!=expected:
   push_error('Unexpected active dual source: '+model.melee_pose.source_clip+' expected '+expected);quit(3);return
 var row:={'frame':serial,'time':serial/30.0,'kind':kind,'two_handed':false,'dual_wield':true,'combo_index':index,'active_hand':'r' if index%2==0 else 'l','gait':gait,'phase':phase,'progress':p,'shield':shield,'fresh_final_pose':true,'dual_combat_ready':model.melee_pose.is_dual_combat_ready(),'source_clip':model.melee_pose.source_clip,'source_time':model.melee_pose.source_time,'grip_r':model.melee_pose.grip_error_right,'grip_l':model.melee_pose.grip_error_left,'bones_skeleton_space':bones}
 var framing:Array=[]
 for camera in cameras:
  var tip_px:Vector2=camera.unproject_position(model.melee_pose.get_weapon_tip_world())
  var base_px:Vector2=camera.unproject_position(model.melee_pose.get_weapon_base_world())
  framing.append({'tip_px':[tip_px.x,tip_px.y],'base_px':[base_px.x,base_px.y],'tip_margin_px':minf(minf(tip_px.x,600-tip_px.x),minf(tip_px.y,850-tip_px.y))})
 row['framing']=framing
 var both_framing:Array=[]
 for side in ['r','l']:
  for i in cameras.size():
   var px:Vector2=cameras[i].unproject_position(model.melee_pose.get_weapon_tip_world(side))
   both_framing.append({'side':side,'view':i,'tip_px':[px.x,px.y],'tip_margin_px':minf(minf(px.x,600-px.x),minf(px.y,850-px.y))})
 row['both_blades_framing']=both_framing
 var palms:Array=[]
 for side in ['r','l']:
  var world_hand:Vector3=model.skeleton.global_transform*model._final_pose[model.skeleton.find_bone('hand_'+side)].origin
  for i in cameras.size():
   var px:Vector2=cameras[i].unproject_position(world_hand)
   palms.append({'side':side,'view':i,'palm_px':[px.x,px.y],'palm_margin_px':minf(minf(px.x,600-px.x),minf(px.y,850-px.y))})
 row['palm_framing']=palms
 row['right_tip']=xyz(model.melee_pose.get_weapon_tip_world('r'))
 row['left_tip']=xyz(model.melee_pose.get_weapon_tip_world('l'))
 row['right_base']=xyz(model.melee_pose.get_weapon_base_world('r'))
 row['left_base']=xyz(model.melee_pose.get_weapon_base_world('l'))
 if save and DisplayServer.get_name()!='headless':
  var path:='stills/%04d_%s_%dh_%s_%s_%03d_shield_%s.png'%[serial,kind,2 if two else 1,gait,phase,roundi(p*100),str(shield)]
  root.get_texture().get_image().save_png(out+'/'+path);row['png']=path
 records.append(row);serial+=1
