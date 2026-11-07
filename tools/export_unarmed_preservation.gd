extends SceneTree
func _initialize():run.call_deferred()
func xf(t:Transform3D)->Array:return [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
func run():
 var out:="/tmp/unarmed.json"
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--out="):out=arg.trim_prefix("--out=")
 var model:=CharacterAnimator.new();root.add_child(model);model.set_process(false);model.anim_tree.active=false;model.anim_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL;model.skeleton.modifier_callback_mode_process=Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 await process_frame
 var rows:Array=[];var missing:Array=[]
 for clip in ["idle","walk","jog","sprint","crouch_idle","crouch_walk","jump","air","roll","slide","vault","mantle"]:
  if not model.anim_player.has_animation(clip):missing.append(clip);continue
  for phase in [0.0,0.25,0.5,0.75,0.999]:
   model.skeleton.reset_bone_poses();model.anim_state=clip;model.anim_player.play(clip);model.anim_player.seek(model.anim_player.get_animation(clip).length*phase,true)
   model.melee_pose.set_combat_state("",false,false,"idle",0.0,false,false,0,false,0.0,false)
   model.skeleton.advance(1.0/60.0);await process_frame
   var poses:Array=[]
   for pose in model._final_pose:poses.append(xf(pose))
   rows.append({"clip":clip,"phase":phase,"poses":poses})
 FileAccess.open(out,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"missing":missing}))
 print("UNARMED_PRESERVATION|rows=",rows.size(),"|missing=",missing);quit()
