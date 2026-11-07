extends SceneTree
## Optional prior-version oracle. --baseline=/absolute/path/to/body_without_class_name.gd
var model: CharacterAnimator
var baseline_path := ""
func _initialize(): run.call_deferred()
func run():
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--baseline="): baseline_path = arg.trim_prefix("--baseline=")
 if baseline_path.is_empty(): push_error("Supply a prior-version body script without class_name"); quit(2); return
 model = CharacterAnimator.new(); root.add_child(model); model.set_process(false); model.anim_tree.active = false
 model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 var legacy: SkeletonModifier3D = load(baseline_path).new()
 legacy.animator = model; model.skeleton.add_child(legacy)
 await process_frame
 var maximum := 0.0; var count := 0
 for clip in ["idle", "jog", "crouch_walk"]:
  for kind in ["sword", "axe"]:
   model.melee_body.layer_weight = 1.0; legacy.layer_weight = 1.0
   model.melee_body.full_weight = 1.0 if clip == "idle" else 0.0; legacy.full_weight = model.melee_body.full_weight
   model.melee_body.clock = 0.0; legacy.clock = 0.0
   for phase in ["windup", "attack", "recovery"]:
    for i in 33:
     model.melee_pose.set_combat_state(kind, false, false, phase, i / 32.0, true)
     model.skeleton.reset_bone_poses(); model.anim_player.play(clip); model.anim_player.seek(0.31, true)
     model.p_speed = 4.2 if clip == "jog" else 0.0
     model.melee_body._process_modification()
     var current: Array[Transform3D] = []
     for b in model.skeleton.get_bone_count(): current.append(model.skeleton.get_bone_pose(b))
     model.skeleton.reset_bone_poses(); model.anim_player.play(clip); model.anim_player.seek(0.31, true)
     legacy._process_modification()
     for b in model.skeleton.get_bone_count():
      var old := model.skeleton.get_bone_pose(b)
      maximum = maxf(maximum, current[b].origin.distance_to(old.origin))
      for axis in 3: maximum = maxf(maximum, current[b].basis[axis].distance_to(old.basis[axis]))
      count += 1
 print("RESULT|ONEHAND_BODY_PRIOR_VERSION|samples=", count, "|maximum_transform_error=", maximum)
 model.queue_free(); await process_frame
 quit(1 if maximum > 0.0000001 else 0)
