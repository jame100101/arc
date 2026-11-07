extends SceneTree
## Byte-comparable final-pose regression of retained single-hand modes.
var model:CharacterAnimator
var frames:=0
var rows:Array=[]
func _initialize():run.call_deferred()
func xf(t:Transform3D)->Array:return [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
func run():
 var out:='/tmp/singlehand_preservation.json'
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with('--out='):out=arg.trim_prefix('--out=')
 model=CharacterAnimator.new();root.add_child(model);model.set_process(false);model.anim_tree.active=false
 model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.skeleton_updated.connect(func():frames+=1)
 await process_frame
 for gait in ['idle','walk','jog','sprint','crouch_idle','crouch_walk']:
  model.p_speed={'idle':0.0,'walk':2.0,'jog':4.0,'sprint':7.0,'crouch_idle':0.0,'crouch_walk':1.0}[gait]
  for config in [['sword',false],['axe',false],['spear',false],['sword',true]]:
   for index in ([0] if config[0]=='spear' else [0,1]):
    for phase in ['idle','windup','attack','recovery','block']:
     for p in ([0.0] if phase in ['idle','block'] else [0.0,0.25,0.5,0.75,1.0]):
      model.skeleton.reset_bone_poses();model.anim_player.play(gait);model.anim_player.seek(0.31,true)
      model.melee_pose.set_combat_state(config[0],false,config[1],phase,p,true,false,index,false,0.0)
      var before:=frames;model.skeleton.advance(1.0/60.0);await process_frame
      assert(frames==before+1,'Exactly one final skeleton update required')
      var poses:Array=[]
      for pose:Transform3D in model._final_pose:poses.append(xf(pose))
      rows.append({'gait':gait,'kind':config[0],'shield':config[1],'index':index,'phase':phase,'p':p,'poses':poses,'weapon':xf(model.melee_pose.weapon.transform),'shield_pose':xf(model.melee_pose.shield_visual.transform) if config[1] else [],'source':model.melee_pose.source_clip,'source_time':model.melee_pose.source_time})
 var f:=FileAccess.open(out,FileAccess.WRITE);f.store_string(JSON.stringify({'rows':rows,'frames':frames,'bones':model.skeleton.get_bone_count()}));f.close()
 print('SINGLEHAND_PRESERVATION|rows=',rows.size(),'|out=',out)
 quit()
