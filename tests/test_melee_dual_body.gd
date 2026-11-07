extends SceneTree
## Dedicated body-only dual-sword fixtures. Run with --fixed-fps 60.
## Optional --baseline=/absolute/path/to/original_body_without_class_name.gd
## compares every local bone/root with the accepted one-hand implementation.
const BODY := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
const LOWER := ["pelvis", "thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r", "ball_l", "ball_r"]
const GAITS := ["idle", "walk", "jog", "sprint", "crouch_idle", "crouch_walk"]
var model: CharacterAnimator
var passed := 0
var failed := 0
var rows := []
var baseline_path := ""
var output_path := ""

func _initialize() -> void: run.call_deferred()
func check(ok: bool, name: String, detail := "") -> void:
 if ok: passed += 1
 else: failed += 1
 print(("PASS|" if ok else "FAIL|") + name + "|" + detail)

func _error(a: Transform3D, b: Transform3D) -> float:
 var value := a.origin.distance_to(b.origin)
 for axis in 3: value = maxf(value, a.basis[axis].distance_to(b.basis[axis]))
 return value

func _pose_error(a: Array, b: Array) -> float:
 var value := 0.0
 for i in a.size(): value = maxf(value, _error(a[i], b[i]))
 return value

func _local() -> Array:
 var result := []
 for b in model.skeleton.get_bone_count(): result.append(model.skeleton.get_bone_pose(b))
 return result

func _globals() -> Dictionary:
 var result := {}
 for name in BODY + LOWER:
  result[name] = model.skeleton.get_bone_global_pose(model.skeleton.find_bone(name))
 return result

func _base(gait: String) -> void:
 model.skeleton.reset_bone_poses()
 model.anim_player.play(gait); model.anim_player.seek(0.31, true)
 model.p_speed = 4.0 if gait in ["walk", "jog", "sprint", "crouch_walk"] else 0.0
 model.melee_body.full_weight = 1.0 if gait == "idle" else 0.0
 model.melee_body.layer_weight = 1.0

func _sample(gait: String, phase: String, p: float, index: int, chained := false, from_index := 0, from_p := 0.18) -> Dictionary:
 _base(gait)
 model.melee_pose.set_combat_state("sword", false, false, phase, p, true, false, index, chained, from_p, true, "r" if index % 2 == 0 else "l", from_index)
 var before := _local()
 var before_global := _globals()
 var root_before := model.transform
 model.melee_body._process_modification()
 return {"before": before, "before_global": before_global, "local": _local(), "global": _globals(), "root_error": _error(root_before, model.transform)}

func _delta(row: Dictionary, name: String) -> Basis:
 return (row.global[name].basis * row.before_global[name].basis.inverse()).orthonormalized()

func run() -> void:
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--baseline="): baseline_path = arg.trim_prefix("--baseline=")
  if arg.begins_with("--out="): output_path = arg.trim_prefix("--out=")
 model = CharacterAnimator.new(); root.add_child(model); model.set_process(false); model.anim_tree.active = false
 model.anim_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 model.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
 await process_frame
 check(model.melee_body.get_index() < model.foot_ik.get_index(), "Body precedes existing foot IK")
 _test_source_and_mirror()
 _test_lower_tracks_and_support()
 _test_chain()
 _test_protected()
 if not baseline_path.is_empty(): _test_onehand_oracle()
 if not output_path.is_empty():
  var file := FileAccess.open(output_path, FileAccess.WRITE)
  file.store_string(JSON.stringify({"passed": passed, "failed": failed, "rows": rows}, "  ")); file.close()
 print("RESULT|MELEE_DUAL_BODY|passed=", passed, "|failed=", failed)
 model.queue_free(); await process_frame
 quit(1 if failed else 0)

func _test_source_and_mirror() -> void:
 for gait in GAITS:
  for variation in 2:
   var mirror_error := 0.0
   var yaw := 0.0
   var source_error := 0.0
   var hips_lead := true
   var progressive := true
   var previous_time := -1.0
   for i in 17:
    var p := i / 16.0
    var right := _sample(gait, "attack", p, variation * 2)
    var info: Dictionary = model.melee_pose.get_one_hand_attack_sample(variation, "attack", p)
    source_error = maxf(source_error, absf(model.melee_body.sample_time - info.time))
    progressive = progressive and model.melee_body.current_clip == info.clip and model.melee_body.sample_time >= previous_time
    previous_time = model.melee_body.sample_time
    if i > 0 and i < 16: hips_lead = hips_lead and model.melee_body.hip_sample_time > model.melee_body.sample_time
    var left := _sample(gait, "attack", p, variation * 2 + 1)
    for name in BODY:
     var r := _delta(right, name)
     var l := _delta(left, name)
     var reflect := Basis(Vector3.LEFT, Vector3.UP, Vector3.BACK)
     var expected := reflect * r * reflect
     for axis in 3: mirror_error = maxf(mirror_error, expected[axis].distance_to(l[axis]))
    yaw = maxf(yaw, absf(_delta(right, "spine_03").get_euler().y))
   var label: String = gait + "/" + str(variation)
   check(mirror_error < 0.00001, "Opposite-hand source body is anatomically mirrored " + label, "error %.8f" % mirror_error)
   check(yaw > deg_to_rad(15.0) and yaw < deg_to_rad(65.0), "Visible bounded side-specific torso turn " + label, "peak %.3fdeg" % rad_to_deg(yaw))
   check(source_error < 0.0000001 and hips_lead and progressive, "Monotonic shared source time and hip lead " + label)
   rows.append({"case": "mirror", "gait": gait, "variation": variation, "mirror_error": mirror_error, "torso_yaw_deg": rad_to_deg(yaw), "source_error": source_error})

func _test_lower_tracks_and_support() -> void:
 for gait in GAITS:
  for index in 4:
   var maximum_lower := 0.0
   var feet_error := 0.0
   var root_error := 0.0
   var hip_range := 0.0
   var shift := 0.0
   var middle := 0.0
   var lower_spine := 0.0
   var knee := 0.0
   var finite := true
   for phase in ["windup", "attack", "recovery"]:
    for i in 17:
     var row := _sample(gait, phase, i / 16.0, index)
     root_error = maxf(root_error, row.root_error)
     for name in LOWER:
      var b := model.skeleton.find_bone(name)
      maximum_lower = maxf(maximum_lower, _error(row.before[b], row.local[b]))
     for side in ["l", "r"]:
      feet_error = maxf(feet_error, row.before_global["foot_" + side].origin.distance_to(row.global["foot_" + side].origin))
      var b := model.skeleton.find_bone("calf_" + side)
      knee = maxf(knee, row.before[b].basis.get_rotation_quaternion().angle_to(row.local[b].basis.get_rotation_quaternion()))
     for name in BODY: finite = finite and row.global[name].is_finite()
     hip_range = maxf(hip_range, _delta(row, "pelvis").get_rotation_quaternion().get_angle())
     shift = maxf(shift, row.before_global.pelvis.origin.distance_to(row.global.pelvis.origin))
     var b := model.skeleton.find_bone("spine_02")
     middle = maxf(middle, row.before[b].basis.get_rotation_quaternion().angle_to(row.local[b].basis.get_rotation_quaternion()))
     b = model.skeleton.find_bone("spine_01")
     lower_spine = maxf(lower_spine, row.before[b].basis.get_rotation_quaternion().angle_to(row.local[b].basis.get_rotation_quaternion()))
   var label: String = gait + "/" + str(index)
   check(finite and root_error < 0.0000001, "Finite body and unchanged controller root " + label)
   check(middle > deg_to_rad(1.0) and lower_spine > deg_to_rad(1.0), "Distributed source spine contribution " + label, "lower %.3f / mid %.3fdeg" % [rad_to_deg(lower_spine), rad_to_deg(middle)])
   if gait != "idle":
    check(maximum_lower < 0.0000001, "All gait/crouch lower tracks unchanged " + label, "error %.9f" % maximum_lower)
   else:
    check(hip_range > deg_to_rad(8.0) and shift > 0.015 and knee > deg_to_rad(1.0), "Source pelvis load has knee support " + label, "hips %.3fdeg / shift %.4fm / knee %.3fdeg" % [rad_to_deg(hip_range), shift, rad_to_deg(knee)])
    check(feet_error < 0.004, "Planted feet keep floor stance " + label, "error %.6fm" % feet_error)
   var returned := _sample(gait, "recovery", 1.0, index)
   check(_pose_error(returned.before, returned.local) < 0.00001, "Recovery restores original body " + label)
   rows.append({"case": "support", "gait": gait, "index": index, "lower_error": maximum_lower, "feet_error_m": feet_error, "hip_deg": rad_to_deg(hip_range), "pelvis_shift_m": shift, "knee_deg": rad_to_deg(knee)})

func _test_chain() -> void:
 for gait in GAITS:
  for from_index in 4:
   var index := (from_index + 1) % 4
   model.melee_body._dual_motion.reset()
   var previous := _sample(gait, "recovery", 0.18, from_index)
   var start := _sample(gait, "windup", 0.0, index, true, from_index)
   var label := "%s/%d>%d" % [gait, from_index, index]
   check(_pose_error(previous.local, start.local) < 0.00001, "Live chain starts at actual previous side " + label, "error %.9f" % _pose_error(previous.local, start.local))
   model.melee_body._dual_motion.reset()
   var direct := _sample(gait, "windup", 0.0, index, true, from_index)
   check(_pose_error(previous.local, direct.local) < 0.00001, "Direct seek reconstructs explicit previous index " + label, "error %.9f" % _pose_error(previous.local, direct.local))
   var settled := _sample(gait, "windup", 0.90, index, true, from_index)
   var fresh := _sample(gait, "windup", 0.90, index)
   check(_pose_error(settled.local, fresh.local) < 0.00001, "Linked windup arrives at new source " + label)

func _test_protected() -> void:
 var pc := PlayerController.new()
 model._pc = pc
 for action in ["air", "slide", "roll", "traverse", "push", "push_blend", "hand_ik", "vault_tail", "slide_exit", "vault", "mantle", "stowed", "carry_transition", "disabled"]:
  var error := 0.0
  var inactive := true
  for index in 4:
   pc.state = PlayerController.State.GROUND; pc.is_pushing = false
   model.anim_state = "ground"; model.push_w = 0.0; model.hand_ik_weight = 0.0; model._vault_tail = false
   model.melee_pose.carry_mode = "combat"; model.melee_pose._carry_t = 1.0
   match action:
    "air": pc.state = PlayerController.State.AIR
    "slide": pc.state = PlayerController.State.SLIDE
    "roll": pc.state = PlayerController.State.ROLL
    "traverse": pc.state = PlayerController.State.TRAVERSE
    "push": pc.is_pushing = true
    "push_blend": model.push_w = 0.2
    "hand_ik": model.hand_ik_weight = 0.2
    "vault_tail": model._vault_tail = true
    "slide_exit", "vault", "mantle": model.anim_state = action
    "stowed": model.melee_pose.carry_mode = "stowed"
    "carry_transition": model.melee_pose.carry_mode = "hand"; model.melee_pose._carry_t = 0.5
   _base("idle")
   model.melee_pose.set_combat_state("sword", false, false, "attack", 0.5, action != "disabled", false, index, false, 0.0, true, "r" if index % 2 == 0 else "l", 0)
   var before := _local()
   var root_before := model.transform
   model.melee_body._process_modification()
   error = maxf(error, _pose_error(before, _local()))
   error = maxf(error, _error(root_before, model.transform))
   inactive = inactive and not model.melee_body.active_pose
  check(inactive and error < 0.0000001, "Every bone/root protected: " + action, "error %.9f" % error)
 model._pc = null; pc.free()
 model.anim_state = "ground"; model.push_w = 0.0; model.hand_ik_weight = 0.0; model._vault_tail = false
 model.melee_pose.carry_mode = "combat"; model.melee_pose._carry_t = 1.0

func _test_onehand_oracle() -> void:
 var old: SkeletonModifier3D = load(baseline_path).new()
 old.animator = model; model.skeleton.add_child(old)
 var maximum := 0.0
 var samples := 0
 for gait in GAITS:
  for kind in ["sword", "axe", "spear"]:
   for shield in [false, true]:
    for index in 2:
     for chained in [false, true]:
      model.melee_body._reset_onehand_chain(); old._reset_onehand_chain()
      for phase in ["windup", "attack", "recovery"]:
       for i in 17:
        _base(gait)
        model.melee_pose.set_combat_state(kind, false, shield, phase, i / 16.0, true, false, index, chained, 0.18, false)
        model.melee_body.clock = 0.0
        model.melee_body._process_modification()
        var current := _local()
        _base(gait)
        old.full_weight = model.melee_body.full_weight; old.layer_weight = 1.0; old.clock = 0.0
        old._process_modification()
        maximum = maxf(maximum, _pose_error(current, _local()))
        samples += 1
 check(maximum < 0.0000001, "Accepted single-hand/shield/all-weapon body remains identical", "%d poses; maximum %.12f" % [samples, maximum])
 rows.append({"case": "onehand_oracle", "poses": samples, "maximum_error": maximum})
 old.queue_free()
