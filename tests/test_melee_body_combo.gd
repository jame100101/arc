extends SceneTree
## The second one-hand action shares the arm clip/time and bridges the actual
## weighted previous body delta; the original first-strike output is unchanged.
var model: CharacterAnimator
var passed := 0
var failed := 0
func _initialize(): run.call_deferred()
func check(ok: bool, name: String, detail := ""):
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + name + "|" + detail)
func pose_error(a: Array[Transform3D], b: Array[Transform3D]) -> float:
 var maximum := 0.0
 for i in a.size():
  maximum = maxf(maximum, a[i].origin.distance_to(b[i].origin))
  for axis in 3: maximum = maxf(maximum, a[i].basis[axis].distance_to(b[i].basis[axis]))
 return maximum
func sample(kind: String, gait: String, phase: String, p: float, index: int, chained: bool, from_p := 0.18) -> Array[Transform3D]:
 model.skeleton.reset_bone_poses(); model.anim_player.play(gait); model.anim_player.seek(0.31, true)
 model.p_speed = 4.0 if gait == "jog" else 0.0
 model.melee_body.full_weight = 1.0 if gait == "idle" else 0.0; model.melee_body.layer_weight = 1.0
 model.melee_pose.set_combat_state(kind, false, false, phase, p, true, false, index, chained, from_p)
 model.melee_body._process_modification()
 var result: Array[Transform3D] = []
 for b in model.skeleton.get_bone_count(): result.append(model.skeleton.get_bone_pose(b))
 return result
func run():
 model = CharacterAnimator.new(); root.add_child(model); model.set_process(false); model.anim_tree.active = false
 model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 await process_frame
 for kind in ["sword", "axe"]:
  for gait in ["idle", "jog", "crouch_walk"]:
   for index in [0, 1]:
    var label := "%s/%s/%d" % [kind, gait, index]
    model.melee_body._reset_onehand_chain()
    var previous := sample(kind, gait, "recovery", 0.18, (index + 1) % 2, false)
    var start := sample(kind, gait, "windup", 0.0, index, true)
    var error := pose_error(previous, start)
    check(error < 0.000002, "Queued body begins at previous recovery " + label, "max %.9f" % error)
    model.melee_body._reset_onehand_chain()
    var direct := sample(kind, gait, "windup", 0.0, index, true)
    error = pose_error(previous, direct)
    check(error < 0.000002, "Direct seek reconstructs weighted previous recovery " + label, "max %.9f" % error)
    var settled := sample(kind, gait, "windup", 0.90, index, true)
    var unchained := sample(kind, gait, "windup", 0.90, index, false)
    check(pose_error(settled, unchained) < 0.000002, "Body bridge ends with current clip " + label)
    sample(kind, gait, "attack", 0.4, index, false)
    var info: Dictionary = model.melee_pose.get_one_hand_attack_sample(index, "attack", 0.4)
    check(model.melee_body.current_clip == info.clip and is_equal_approx(model.melee_body.sample_time, info.time), "Body and arms share clip/time " + label)
 print("RESULT|MELEE_BODY_COMBO|passed=", passed, "|failed=", failed)
 model.queue_free(); await process_frame
 quit(1 if failed else 0)
