extends SceneTree
## Focused deterministic body-chain regression. Captures final modifier output,
## not the restored animation pose outside Skeleton3D's finalisation callback.
## Run: UAL_EXTRAS=0 godot --headless --path . --fixed-fps 60 \
##      --script res://tests/test_melee_body_coordination.gd
const MODES := [["sword", false], ["sword", true], ["axe", false], ["axe", true], ["spear", false]]
const Timing = preload("res://scripts/player/melee_attack_timing.gd")
const LOWER := ["thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]
const BODY := ["pelvis", "spine_01", "spine_02", "spine_03"]
var model: CharacterAnimator
var before_body := {}
var after_body := {}
var passed := 0
var failed := 0
var rows: Array = []

func _initialize() -> void: run.call_deferred()
func check(ok: bool, title: String, detail := "") -> void:
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + title + "|" + detail)

func run() -> void:
 var world := Node3D.new(); root.add_child(world)
 model = CharacterAnimator.new(); world.add_child(model)
 model.set_process(false); model.anim_tree.active = false
 model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 model.pose_mod.modification_processed.connect(func(): before_body = _snapshot())
 model.melee_body.modification_processed.connect(func(): after_body = _snapshot())
 await process_frame
 check(model.melee_body.get_index() < model.foot_ik.get_index(), "Body transfer precedes foot placement")
 _test_shared_timing()
 for clip in ["idle", "jog", "crouch_walk"]:
  for mode in MODES: await _test_cycle(clip, mode[0], mode[1])
 _test_protected_actions()
 var out := FileAccess.open("res://artifacts/melee_body_coordination_metrics.json", FileAccess.WRITE)
 out.store_string(JSON.stringify(rows, "  ")); out.close()
 print("RESULT|MELEE_BODY_COORDINATION|passed=", passed, "|failed=", failed)
 world.queue_free(); await process_frame
 quit(1 if failed else 0)

func _snapshot() -> Dictionary:
 var result := {}
 for name in BODY + LOWER:
  var b := model.skeleton.find_bone(name)
  result[name] = model.skeleton.get_bone_global_pose(b)
  result[name + "_local"] = model.skeleton.get_bone_pose(b)
 return result

func _sample(clip: String, kind: String, two: bool, phase: String, p: float) -> Dictionary:
 model.skeleton.reset_bone_poses()
 model.anim_player.play(clip); model.anim_player.seek(0.31, true)
 model.p_speed = 4.2 if clip == "jog" else 0.0
 model.melee_pose.set_combat_state(kind, two, false, phase, p, true)
 model.skeleton.advance(1.0 / 60.0)
 await process_frame
 var result := {}
 for name in BODY + LOWER:
  var b := model.skeleton.find_bone(name)
  result[name] = model._final_pose[b]
  var parent := model.skeleton.get_bone_parent(b)
  var parent_pose: Transform3D = model._final_pose[parent] if parent >= 0 else Transform3D.IDENTITY
  result[name + "_local"] = parent_pose.affine_inverse() * model._final_pose[b]
 return result

func _angle(a: Transform3D, b: Transform3D) -> float:
 return a.basis.orthonormalized().get_rotation_quaternion().angle_to(b.basis.orthonormalized().get_rotation_quaternion())

func _test_cycle(clip: String, kind: String, two: bool) -> void:
 var label := "%s/%dh/%s" % [kind, 2 if two else 1, clip]
 for i in 32: await _sample(clip, kind, two, "idle", 0.0)
 var baseline := await _sample(clip, kind, two, "idle", 0.0)
 var samples: Array = []
 var ownership_error := 0.0
 var protected_lower_error := 0.0
 var finite := true
 var hips_lead := false
 var point_leads := false
 var exact_lower_error := 0.0
 var reference_chain := two or kind == "spear"
 for phase in ["windup", "attack", "recovery"]:
  for i in 17:
   var row := await _sample(clip, kind, two, phase, i / 16.0)
   samples.append(row)
   for name in BODY:
    finite = finite and (row[name] as Transform3D).is_finite()
    ownership_error = maxf(ownership_error, _angle(after_body[name], row[name]))
   if phase == "attack" and i == 4:
    hips_lead = model.melee_body.hip_sample_time > model.melee_body.sample_time + 0.0001
    if kind == "spear":
     var chain: Dictionary = model.melee_body.chain_debug
     point_leads = chain.weapon > chain.chest and chain.chest > chain.hips and chain.hips > chain.foot
   if clip == "crouch_walk":
    protected_lower_error = maxf(protected_lower_error, _angle(before_body.pelvis, after_body.pelvis))
    protected_lower_error = maxf(protected_lower_error, (before_body.pelvis as Transform3D).origin.distance_to((after_body.pelvis as Transform3D).origin))
   if clip != "idle":
    for name in LOWER:
     protected_lower_error = maxf(protected_lower_error, _angle(before_body[name], after_body[name]))
    if reference_chain:
     for name in ["pelvis"] + LOWER:
      exact_lower_error = maxf(exact_lower_error, _transform_error(before_body[name], after_body[name]))
      exact_lower_error = maxf(exact_lower_error, _transform_error(before_body[name + "_local"], after_body[name + "_local"]))
 var ranges := {}
 for name in BODY + ["spine_02_local", "spine_03_local"]:
  var maximum := 0.0
  for a in samples:
   for b in samples: maximum = maxf(maximum, _angle(a[name], b[name]))
  ranges[name] = rad_to_deg(maximum)
 var shift := 0.0
 for a in samples:
  for b in samples: shift = maxf(shift, (a.pelvis as Transform3D).origin.distance_to((b.pelvis as Transform3D).origin))
 var detail := "pelvis %.2fdeg / chest %.2fdeg / mid-spine %.2fdeg / upper-spine %.2fdeg / pelvis %.4fm" % [ranges.pelvis, ranges.spine_03, ranges.spine_02_local, ranges.spine_03_local, shift]
 check(finite and ranges.spine_03 > 8.0 and ranges.spine_02_local > 2.0, "Visible distributed spine motion " + label, detail)
 if clip == "idle" or (not reference_chain and clip != "crouch_walk"): check(ranges.pelvis > 4.0 and shift > 0.008, "Pelvis turns and transfers weight " + label, detail)
 if kind == "spear": check(point_leads, "Point leads body and supporting foot " + label)
 else: check(hips_lead, "Hips lead the chest during acceleration " + label)
 check(ownership_error < 0.0015, "Later grip correction preserves body ownership " + label, "max %.5fdeg" % rad_to_deg(ownership_error))
 if clip != "idle": check(protected_lower_error < 0.0015, "Base gait leg directions and crouch depth retained " + label, "max %.6f" % protected_lower_error)
 if reference_chain:
  check(ranges.pelvis < 35.0 and ranges.spine_03 < 55.0, "Reference cut never inherits source spin " + label, detail)
  if clip != "idle": check(exact_lower_error < 0.000002, "Every gait/crouch lower transform is unchanged " + label, "max %.8f" % exact_lower_error)
  if clip == "idle":
   var loaded: Dictionary = samples[16]
   var finished: Dictionary = samples[33]
   var relative: Basis = (finished.pelvis.basis * loaded.pelvis.basis.inverse()).orthonormalized()
   var yaw := atan2(relative.z.x, relative.z.z)
   check(yaw > 0.08 and yaw < 0.65, "Hips release right-to-left without spinning " + label, "yaw %.2fdeg" % rad_to_deg(yaw))
   var knees := maxf(_angle(loaded.calf_l_local, finished.calf_l_local), _angle(loaded.calf_r_local, finished.calf_r_local))
   check(knees > deg_to_rad(1.0), "Planted stance transfers through knee flexion " + label, "knee %.2fdeg" % rad_to_deg(knees))
   var feet_error := 0.0
   if kind != "spear":
    for row in samples:
     for foot in ["foot_l", "foot_r"]: feet_error = maxf(feet_error, (row[foot] as Transform3D).origin.distance_to((baseline[foot] as Transform3D).origin))
    check(feet_error < 0.004, "Cut keeps planted foot positions " + label, "max %.6fm" % feet_error)
 var returned := samples.back() as Dictionary
 # The two-hand guard breathes. Compare the immediately following guard,
 # not a baseline captured a full breathing cycle earlier.
 var guard := await _sample(clip, kind, two, "idle", 0.0)
 check(_angle(returned.spine_03, guard.spine_03) < 0.01, "Recovery returns the torso to guard " + label)
 rows.append({"mode":label,"excursion_deg":ranges,"pelvis_shift_m":shift,"ownership_error_deg":rad_to_deg(ownership_error),"base_leg_error":protected_lower_error})

func _transform_error(a: Transform3D, b: Transform3D) -> float:
 var error := a.origin.distance_to(b.origin)
 for axis in 3: error = maxf(error, a.basis[axis].distance_to(b.basis[axis]))
 return error

func _test_shared_timing() -> void:
 for kind in ["sword", "axe", "spear"]:
  for part in ["hips", "chest", "weapon", "knees", "foot"]:
   var previous := 0.0
   var monotone := true
   for i in 101:
    var value := Timing.attack_progress(kind, i / 100.0, part)
    monotone = monotone and value >= previous and value >= 0.0 and value <= 1.0
    previous = value
   check(monotone and is_zero_approx(Timing.attack_progress(kind, 0.0, part)) and is_equal_approx(Timing.attack_progress(kind, 1.0, part), 1.0), "Continuous monotone chain endpoints " + kind + "/" + part)
  var hips := Timing.attack_progress(kind, 0.25, "hips")
  var chest := Timing.attack_progress(kind, 0.25, "chest")
  var weapon := Timing.attack_progress(kind, 0.25, "weapon")
  var foot := Timing.attack_progress(kind, 0.25, "foot")
  check(weapon > chest and chest > hips and hips > foot if kind == "spear" else hips > chest and chest > weapon, "Technique-specific acceleration order " + kind)

func _all_bones() -> Array[Transform3D]:
 var result: Array[Transform3D] = []
 for b in model.skeleton.get_bone_count(): result.append(model.skeleton.get_bone_pose(b))
 return result

func _test_protected_actions() -> void:
 var pc := PlayerController.new()
 model._pc = pc
 var cases := ["air", "slide", "roll", "traverse", "push", "push_blend", "hand_ik", "vault_tail", "slide_exit", "vault", "mantle", "stowed", "carry_transition", "disabled"]
 for case in cases:
  var error := 0.0
  var untouched := true
  for mode in MODES:
   pc.state = PlayerController.State.GROUND
   pc.is_pushing = false
   model.anim_state = "ground"; model.push_w = 0.0; model.hand_ik_weight = 0.0; model._vault_tail = false
   model.melee_pose.carry_mode = "combat"; model.melee_pose._carry_t = 1.0
   match case:
    "air": pc.state = PlayerController.State.AIR
    "slide": pc.state = PlayerController.State.SLIDE
    "roll": pc.state = PlayerController.State.ROLL
    "traverse": pc.state = PlayerController.State.TRAVERSE
    "push": pc.is_pushing = true
    "push_blend": model.push_w = 0.2
    "hand_ik": model.hand_ik_weight = 0.2
    "vault_tail": model._vault_tail = true
    "slide_exit", "vault", "mantle": model.anim_state = case
    "stowed": model.melee_pose.carry_mode = "stowed"
    "carry_transition": model.melee_pose.carry_mode = "hand"; model.melee_pose._carry_t = 0.5
   model.skeleton.reset_bone_poses()
   model.anim_player.play("idle"); model.anim_player.seek(0.31, true)
   model.melee_pose.set_combat_state(mode[0], mode[1], false, "attack", 0.5, case != "disabled")
   var before := _all_bones()
   var root_before := model.transform
   model.melee_body._process_modification()
   var after := _all_bones()
   for b in before.size(): error = maxf(error, _transform_error(before[b], after[b]))
   error = maxf(error, _transform_error(root_before, model.transform))
   untouched = untouched and not model.melee_body.active_pose
  check(untouched and error < 0.000002, "Every bone and root unchanged across all weapons: " + case, "max %.8f" % error)
 model._pc = null; pc.free()
 model.anim_state = "ground"; model.push_w = 0.0; model.hand_ik_weight = 0.0; model._vault_tail = false
