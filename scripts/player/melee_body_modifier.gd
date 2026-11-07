class_name MeleeBodyModifier
extends SkeletonModifier3D
## Coordinated attack body BEFORE FootIK. The controller remains the only root
## motion authority. Traversal/carry exits leave every base bone untouched.
const Timing = preload("res://scripts/player/melee_attack_timing.gd")
const DualBodyMotion = preload("res://scripts/player/melee_dual_body_motion.gd")
const LIB: AnimationLibrary = preload("res://assets/animations/twohand_fullbody.res")
const ONE_HAND: AnimationLibrary = preload("res://assets/animations/melee_cc0.res")
const TORSO := ["spine_01", "spine_02", "spine_03", "neck_01", "Head"]
var _dual_motion = DualBodyMotion.new()
var animator: Node
var current_clip := ""
var sample_time := 0.0
var hip_sample_time := 0.0
var full_weight := 0.0
## The later grip modifier must not replace these torso bones when this is true.
var active_pose := false
var layer_weight := 0.0
var clock := 0.0
## Actual normalized chain progress, independent of discarded source clips.
var chain_debug := {}
var _last_onehand_delta := {}
var _chain_from_delta := {}
var _last_onehand_kind := ""
var _last_onehand_phase := ""
var _last_onehand_index := 0
var _sharp_sword_sample := false

func _process_modification() -> void:
 active_pose = false
 var sk := get_skeleton()
 if not sk or not is_instance_valid(animator): return
 var pose: Node = animator.get("melee_pose")
 if not is_instance_valid(pose) or not pose.combat_enabled or pose._passive_mode() != "":
  full_weight = 0.0; layer_weight = 0.0; _reset_onehand_chain(); _dual_motion.reset(); return
 if pose.carry_mode == "stowed" or (pose.carry_mode == "hand" and pose._carry_t < 1.0):
  full_weight = 0.0; layer_weight = 0.0; _reset_onehand_chain(); _dual_motion.reset(); return
 var striking: bool = pose.phase in ["windup", "attack", "recovery"]
 clock += get_process_delta_time()
 layer_weight = move_toward(layer_weight, 1.0, get_process_delta_time() / 0.22) if pose.two_handed else 1.0
 var pc: Node = animator.get("_pc")
 var moving: bool = float(animator.get("p_speed")) > 0.30
 var crouched: bool = is_instance_valid(pc) and pc.is_crouched
 if not is_instance_valid(pc):
  var base_name: String = animator.anim_player.current_animation if animator.get("anim_player") else ""
  moving = base_name in ["walk", "jog", "sprint", "crouch_walk"]
  crouched = base_name in ["crouch_idle", "crouch_walk"]
 full_weight = move_toward(full_weight, 0.0 if moving or crouched else 1.0, get_process_delta_time() / 0.22)
 if pose.get("dual_wield") == true:
  _reset_onehand_chain()
  _dual_motion.apply(self, sk, pose, striking, moving, crouched)
  return
 _dual_motion.reset()
 if pose.two_handed or pose.kind == "spear":
  _reset_onehand_chain()
  _apply_reference_chain(sk, pose, striking, moving, crouched)
  return
 if not pose.two_handed and not striking:
  layer_weight = 0.0; _reset_onehand_chain(); return
 active_pose = true
 var incoming := _onehand_body_snapshot(sk)
 _apply_onehand_sample(sk, pose, pose.phase, pose.progress, pose.combo_index, crouched)
 var chaining: bool = pose.combo_chained and pose.phase == "windup"
 if chaining:
  if _last_onehand_phase != "windup" or _last_onehand_index != pose.combo_index or _chain_from_delta.is_empty():
   if _last_onehand_kind == pose.kind and _last_onehand_phase == "recovery":
    _chain_from_delta = _last_onehand_delta.duplicate()
   else:
    # Direct-seek fixtures and interrupted playback have no preceding frame.
    # Reconstruct the actual weighted prior recovery, not a raw source pose.
    var next_pose := _onehand_body_snapshot(sk)
    var next_clip := current_clip; var next_time := sample_time; var next_hip_time := hip_sample_time
    _restore_onehand_body(sk, incoming)
    _apply_onehand_sample(sk, pose, "recovery", pose.combo_from_progress, (pose.combo_index + 1) % 2, crouched)
    _chain_from_delta = _onehand_body_delta(sk, incoming)
    _restore_onehand_body(sk, next_pose)
    current_clip = next_clip; sample_time = next_time; hip_sample_time = next_hip_time
  var blend: float = pose.get_one_hand_chain_blend(pose.progress)
  for b in incoming:
   if not _chain_from_delta.has(b): continue
   var from: Transform3D = incoming[b]
   var delta: Transform3D = _chain_from_delta[b]
   from.basis = delta.basis * from.basis
   from.origin += delta.origin
   sk.set_bone_pose(b, from.interpolate_with(sk.get_bone_pose(b), blend))
 else:
  _chain_from_delta.clear()
 _last_onehand_delta = _onehand_body_delta(sk, incoming)
 _last_onehand_kind = pose.kind; _last_onehand_phase = pose.phase; _last_onehand_index = pose.combo_index

func _apply_onehand_sample(sk: Skeleton3D, pose: Node, phase: String, p: float, index: int, crouched: bool) -> void:
 # Sword body/edge share a narrower source filter. Hips lead the chest
 # and hand, while the existing weighted bridge carries A into B.
 _sharp_sword_sample = pose.kind == "sword"
 var info: Dictionary = pose.get_one_hand_attack_sample(index, phase, p)
 current_clip = info.clip
 var a: Animation = ONE_HAND.get_animation(current_clip)
 sample_time = info.time
 hip_sample_time = pose.get_one_hand_attack_sample(index, phase, clampf(p + (0.13 if pose.kind == "sword" else 0.08) * sin(p * PI), 0.0, 1.0)).time
 var striking := phase in ["windup", "attack", "recovery"]
 var transition := 1.0
 if striking:
  if phase == "windup": transition = 1.0 if pose.combo_chained else smoothstep(0.0, 0.28, p)
  elif phase == "recovery": transition = 1.0 - smoothstep(0.40 if pose.two_handed else 0.10, 1.0, p)
 var idle := LIB.get_animation("Melee_2H_Idle")
 var pelvis_track := -1
 for t in a.get_track_count():
  var name := String(a.track_get_path(t)).get_slice(":", 1)
  var b := sk.find_bone(name)
  if b < 0: continue
  var lower: bool = name == "pelvis" or name.begins_with("thigh") or name.begins_with("calf") or name.begins_with("foot") or name.begins_with("ball")
  var torso: bool = name in TORSO
  # One-handed source arms are exclusively owned by MeleePose, including the
  # free arm. No idle locomotion, shield arm or clavicle is replaced here.
  if not pose.two_handed and not lower and not torso: continue
  var w: float = (full_weight if lower else 1.0) * layer_weight
  if not pose.two_handed:
   w *= transition * ((0.46 if lower else 0.68) if pose.kind == "sword" else (0.42 if lower else (0.36 if pose.kind == "spear" else 0.60)))
  if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
   if name == "pelvis": pelvis_track = t
   if w <= 0.0: continue
   var q := _sample_rotation(a, t, hip_sample_time if lower else sample_time)
   if pose.two_handed and striking and transition < 1.0:
    var idle_track := idle.find_track(a.track_get_path(t), Animation.TYPE_ROTATION_3D)
    if idle_track >= 0: q = idle.rotation_track_interpolate(idle_track, fmod(clock, idle.length)).slerp(q, transition)
   sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(q, w))
  elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and name == "pelvis" and pose.two_handed and w > 0.0:
   var at := a.position_track_interpolate(t, hip_sample_time)
   if striking and transition < 1.0:
    var idle_track := idle.find_track(a.track_get_path(t), Animation.TYPE_POSITION_3D)
    if idle_track >= 0: at = idle.position_track_interpolate(idle_track, fmod(clock, idle.length)).lerp(at, transition)
   sk.set_bone_pose_position(b, sk.get_bone_pose_position(b).lerp(at, w))
 if striking:
  _transfer_missing_hips(sk, a, pelvis_track, transition * layer_weight, crouched)
  _load_and_follow_through(sk, pose.kind, pose.two_handed, phase, p, transition * layer_weight, crouched, index)

func _reset_onehand_chain() -> void:
 _last_onehand_delta.clear(); _chain_from_delta.clear()
 _last_onehand_kind = ""; _last_onehand_phase = ""; _last_onehand_index = 0

func _onehand_body_snapshot(sk: Skeleton3D) -> Dictionary:
 var result := {}
 for b in sk.get_bone_count():
  var name := sk.get_bone_name(b)
  if name in TORSO or name == "pelvis" or name.begins_with("thigh") or name.begins_with("calf") or name.begins_with("foot") or name.begins_with("ball"):
   result[b] = sk.get_bone_pose(b)
 return result

func _restore_onehand_body(sk: Skeleton3D, poses: Dictionary) -> void:
 for b in poses: sk.set_bone_pose(b, poses[b])

func _onehand_body_delta(sk: Skeleton3D, incoming: Dictionary) -> Dictionary:
 var result := {}
 for b in incoming:
  var before: Transform3D = incoming[b]
  var after := sk.get_bone_pose(b)
  result[b] = Transform3D((after.basis * before.basis.inverse()).orthonormalized(), after.origin - before.origin)
 return result

func _apply_reference_chain(sk: Skeleton3D, pose: Node, striking: bool, moving: bool, crouched: bool) -> void:
 # Retain the existing upper guard, over the normal locomotion stance.
 # Neither attack clips nor the squat, parallel-foot 2H idle legs are sampled.
 # The upper guard is merely an initial elbow reference for the later grip IK.
 if moving or crouched: full_weight = 0.0
 if pose.two_handed:
  _apply_two_hand_guard(sk, full_weight)
 elif not striking:
  layer_weight = 0.0
  return
 active_pose = true
 if not striking:
  current_clip = "Melee_2H_Idle"
  chain_debug.clear()
  return
 var kind: String = pose.kind
 var p: float = pose.progress
 var phase: String = pose.phase
 current_clip = "Reference_Spear_Point_Body_Foot" if kind == "spear" else ("Reference_Axe_Edge_Chop" if kind == "axe" else "Reference_Sword_Right_High_Left_Low")
 sample_time = Timing.attack_progress(kind, p, "chest") if phase == "attack" else p
 hip_sample_time = Timing.attack_progress(kind, p, "hips") if phase == "attack" else p
 chain_debug = {"hips": Timing.attack_progress(kind, p, "hips"), "chest": Timing.attack_progress(kind, p, "chest"), "weapon": Timing.attack_progress(kind, p, "weapon"), "foot": Timing.attack_progress(kind, p, "foot"), "phase": phase}
 var w: float = layer_weight
 var hip_yaw := Timing.chain_value(kind, phase, p, "hips", -0.22, 0.24)
 var chest_yaw := Timing.chain_value(kind, phase, p, "chest", -0.12, 0.16)
 var hip_pitch := Timing.chain_value(kind, phase, p, "hips", -0.025, 0.045)
 var chest_pitch := Timing.chain_value(kind, phase, p, "chest", -0.055, 0.10)
 var chest_roll := Timing.chain_value(kind, phase, p, "chest", -0.035, 0.045)
 var hip_shift := Vector3(
  Timing.chain_value(kind, phase, p, "hips", -0.025, 0.035),
  Timing.chain_value(kind, phase, p, "knees", -0.042, -0.030),
  Timing.chain_value(kind, phase, p, "hips", -0.035, 0.070))
 if kind == "axe":
  hip_yaw *= 0.58; chest_yaw *= 0.55; chest_roll *= 0.50
  hip_pitch *= 1.35; chest_pitch *= 1.45; hip_shift.y *= 1.20
 elif kind == "spear":
  hip_yaw = Timing.chain_value(kind, phase, p, "hips", -0.045, 0.085)
  chest_yaw = Timing.chain_value(kind, phase, p, "chest", -0.035, 0.10)
  hip_pitch = Timing.chain_value(kind, phase, p, "hips", -0.015, 0.05)
  chest_pitch = Timing.chain_value(kind, phase, p, "chest", -0.025, 0.085)
  chest_roll = 0.0
  hip_shift = Vector3(
   Timing.chain_value(kind, phase, p, "hips", -0.008, 0.012),
   Timing.chain_value(kind, phase, p, "knees", -0.016, -0.035),
   Timing.chain_value(kind, phase, p, "hips", -0.025, 0.110))
 var lower_weight: float = full_weight * w
 if lower_weight > 0.0:
  var feet: Array[Transform3D] = []
  var knees: Array[Vector3] = []
  for side in ["l", "r"]:
   feet.append(sk.get_bone_global_pose(sk.find_bone("foot_" + side)))
   knees.append(sk.get_bone_global_pose(sk.find_bone("calf_" + side)).origin)
  var pelvis := sk.find_bone("pelvis")
  _rotate_global(sk, pelvis, Quaternion(Vector3.UP, hip_yaw * lower_weight) * Quaternion(Vector3.RIGHT, hip_pitch * lower_weight))
  var parent := sk.get_bone_parent(pelvis)
  var frame := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
  sk.set_bone_pose_position(pelvis, sk.get_bone_pose_position(pelvis) + frame.inverse() * hip_shift * lower_weight)
  # Feet hold their stance while knees yield to the shifted pelvis. The
  # thrust's small supporting step follows the point and body, never leads.
  if kind == "spear":
   var step := Timing.attack_progress(kind, p, "foot") if phase == "attack" else (1.0 if phase == "recovery" else 0.0)
   var returning := 1.0 - smoothstep(0.12, 1.0, p) if phase == "recovery" else 1.0
   feet[0].origin.z += 0.085 * step * returning * lower_weight
   if phase == "attack": feet[0].origin.y += 0.065 * sin(step * PI) * lower_weight
   elif phase == "recovery": feet[0].origin.y += 0.035 * sin((1.0 - returning) * PI) * lower_weight
  for i in 2: _solve_stance_leg(sk, ["l", "r"][i], feet[i], knees[i])
 # In gait/crouch the pelvis, every leg local transform, and foot path are
 # untouched. Existing locomotion supplies the lower-body effort; distribute
 # the missing small hip contribution through the lower spine, not the legs.
 var spine_yaw := chest_yaw + hip_yaw * (1.0 - full_weight) * 0.70
 var spine_pitch := chest_pitch + hip_pitch * (1.0 - full_weight) * 0.60
 for i in 3:
  var fraction: float = [0.38, 0.34, 0.28][i]
  var q := Quaternion(Vector3.UP, spine_yaw * w * fraction) * Quaternion(Vector3.RIGHT, spine_pitch * w * fraction) * Quaternion(Vector3.BACK, chest_roll * w * fraction)
  _rotate_global(sk, sk.find_bone(["spine_01", "spine_02", "spine_03"][i]), q)
 # Eyes stay with the target instead of following the hands into the finish.
 var gaze := (hip_yaw * full_weight + spine_yaw) * w
 _rotate_global(sk, sk.find_bone("neck_01"), Quaternion(Vector3.UP, -gaze * 0.30))
 _rotate_global(sk, sk.find_bone("Head"), Quaternion(Vector3.UP, -gaze * 0.40))

func _apply_two_hand_guard(sk: Skeleton3D, lower_weight: float) -> void:
 var idle := LIB.get_animation("Melee_2H_Idle")
 sample_time = fmod(clock, idle.length)
 hip_sample_time = sample_time
 var pelvis := sk.find_bone("pelvis")
 var original_pelvis := sk.get_bone_global_pose(pelvis).basis.orthonormalized()
 var guard_pelvis := original_pelvis
 for t in idle.get_track_count():
  var name := String(idle.track_get_path(t)).get_slice(":", 1)
  var b := sk.find_bone(name)
  if b < 0: continue
  var lower := name == "pelvis" or name.begins_with("thigh") or name.begins_with("calf") or name.begins_with("foot") or name.begins_with("ball")
  if name == "pelvis" and idle.track_get_type(t) == Animation.TYPE_ROTATION_3D:
   var parent := sk.get_bone_parent(pelvis)
   var frame := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
   guard_pelvis = (frame * Basis(idle.rotation_track_interpolate(t, sample_time))).orthonormalized()
  if lower or idle.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
  sk.set_bone_pose_rotation(b, sk.get_bone_pose_rotation(b).slerp(idle.rotation_track_interpolate(t, sample_time), layer_weight))
 # The idle source was authored on a squatting pelvis. Keep its upper guard
 # upright while retaining the ordinary idle's staggered feet and leg poses.
 # This correction changes only spine_01, never pelvis/legs or controller.
 if lower_weight > 0.0:
  var compensation := (guard_pelvis * original_pelvis.inverse()).get_rotation_quaternion()
  _rotate_global(sk, sk.find_bone("spine_01"), Quaternion.IDENTITY.slerp(compensation, lower_weight * layer_weight))

func _solve_stance_leg(sk: Skeleton3D, side: String, target: Transform3D, knee_hint: Vector3) -> void:
 var upper := sk.find_bone("thigh_" + side)
 var lower := sk.find_bone("calf_" + side)
 var foot := sk.find_bone("foot_" + side)
 var root := sk.get_bone_global_pose(upper).origin
 var knee := sk.get_bone_global_pose(lower).origin
 var ankle := sk.get_bone_global_pose(foot).origin
 var a := root.distance_to(knee)
 var b := knee.distance_to(ankle)
 var delta := target.origin - root
 var distance := clampf(delta.length(), absf(a - b) + 0.001, a + b - 0.002)
 var aim := delta.normalized()
 var bend := (knee_hint - root).slide(aim).normalized()
 # The knee follows the toe, without snapping through the leg plane at full
 # extension. The guard's original knee direction supplies the stable pole.
 if bend.length_squared() < 0.5: bend = Vector3.BACK.slide(aim).normalized()
 var along := (a * a - b * b + distance * distance) / (2.0 * distance)
 var height := sqrt(maxf(0.000001, a * a - along * along))
 var solved_knee := root + aim * along + bend * height
 _rotate_global(sk, upper, Quaternion((knee - root).normalized(), (solved_knee - root).normalized()))
 knee = sk.get_bone_global_pose(lower).origin
 ankle = sk.get_bone_global_pose(foot).origin
 _rotate_global(sk, lower, Quaternion((ankle - knee).normalized(), (target.origin - knee).normalized()))
 _set_global_basis(sk, foot, target.basis)

func _sample_rotation(a: Animation, track: int, time: float) -> Quaternion:
 if _sharp_sword_sample and current_clip in ["Sword_Attack", "Sword_Regular_B"]:
  return Timing.sword_rotation(a, track, time)
 if current_clip != "Sword_Attack" and current_clip != "Sword_Regular_B":
  return a.rotation_track_interpolate(track, time)
 # Same 19-sample triangular filter as the matching one-hand arm source.
 # Raw UAL hips reverse in two source frames; unfiltered hips would outrun
 # the filtered arms and introduce a false high-speed wrist discontinuity.
 var q := a.rotation_track_interpolate(track, clampf(time - 0.15, 0.0, a.length))
 var total := 1.0
 for i in 18:
  var w := float(10 - absi(i - 8))
  var next := a.rotation_track_interpolate(track, clampf(time + (i - 8) * 0.0166667, 0.0, a.length))
  q = q.slerp(next, w / (total + w)); total += w
 return q.normalized()

func _one_hand_time(kind: String, phase: String, p: float, length: float) -> float:
 if kind == "spear":
  if phase == "windup": return lerpf(0.0, 0.37, p) * length
  if phase == "attack": return lerpf(0.37, 0.67, p) * length
  return lerpf(0.67, 1.0, p) * length
 if phase == "windup": return lerpf(0.0, 0.30, p)
 if phase == "attack": return lerpf(0.30, 0.63, p)
 return lerpf(0.63, 0.74, smoothstep(0.0, 0.28, p))

func _transfer_missing_hips(sk: Skeleton3D, a: Animation, track: int, weight: float, crouched: bool) -> void:
 if track < 0 or full_weight >= 0.999: return
 var pelvis := sk.find_bone("pelvis")
 var parent := sk.get_bone_parent(pelvis)
 var frame := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
 var start := _sample_rotation(a, track, 0.0)
 var current := _sample_rotation(a, track, hip_sample_time)
 var delta := (frame * Basis(current) * Basis(start).inverse() * frame.inverse()).orthonormalized()
 # Only yaw is transferred into gait: retain crouch depth, stride knee/ankle
 # articulation and base lean. The feet remain under the following FootIK.
 var yaw := clampf(atan2(delta.z.x, delta.z.z), -1.05, 1.05)
 var missing := (1.0 - full_weight) * weight
 var thigh_bases: Array[Basis] = []
 for side in ["l", "r"]: thigh_bases.append(sk.get_bone_global_pose(sk.find_bone("thigh_" + side)).basis)
 if not crouched:
  _rotate_global(sk, pelvis, Quaternion(Vector3.UP, yaw * 0.32 * missing))
  for i in 2: _set_global_basis(sk, sk.find_bone("thigh_" + ["l", "r"][i]), thigh_bases[i])
 _rotate_global(sk, sk.find_bone("spine_01"), Quaternion(Vector3.UP, yaw * (0.48 if crouched else 0.38) * missing))

func _load_and_follow_through(sk: Skeleton3D, kind: String, two: bool, phase: String, p: float, weight: float, crouched: bool, index := 0) -> void:
 # Load the rear leg, drive from the hips, then let the chest settle later.
 # Bounded skeletal offsets are presentation only; never move the capsule.
 var drive := 0.0
 var load := 0.0
 if phase == "windup": load = sin(p * PI * 0.5)
 elif phase == "attack":
  drive = smoothstep(0.08, 0.85, p); load = 1.0 - drive
 else: drive = 1.0 - smoothstep(0.12, 1.0, p)
 var pelvis := sk.find_bone("pelvis")
 if not crouched:
  var shift := Vector3(0.0, -0.026 * load - 0.018 * drive, -0.025 * load + 0.045 * drive)
  if kind == "spear": shift.z *= 1.30
  elif kind == "sword": shift *= Vector3(1.0,1.35,1.60)
  # Strongest at a planted stance. Keep moving footfalls on their gait.
  shift *= weight * lerpf(0.30, 1.0, full_weight)
  var parent := sk.get_bone_parent(pelvis)
  var frame := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
  sk.set_bone_pose_position(pelvis, sk.get_bone_pose_position(pelvis) + frame.inverse() * shift)
 var direction := -1.0 if two or (kind == "sword" and index == 1) else 1.0
 var coil := direction * (-load * 0.10 + drive * 0.13) * weight
 var lean := (-0.045 * load + 0.085 * drive) * weight
 if kind == "spear": coil *= 0.45; lean *= 1.15
 elif kind == "sword": coil *= 1.35; lean *= 1.15
 # Preserve the accepted one-handed elastic coil through both spine joints.
 _rotate_global(sk, sk.find_bone("spine_02"), Quaternion(Vector3.UP, coil * 0.55) * Quaternion(Vector3.RIGHT, lean * 0.55))
 _rotate_global(sk, sk.find_bone("spine_03"), Quaternion(Vector3.UP, coil * 0.45) * Quaternion(Vector3.RIGHT, lean * 0.45))

func _set_global_basis(sk: Skeleton3D, bone: int, basis: Basis) -> void:
 var parent := sk.get_bone_parent(bone)
 var frame := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
 sk.set_bone_pose_rotation(bone, (frame.inverse() * basis.orthonormalized()).get_rotation_quaternion())

func _rotate_global(sk: Skeleton3D, bone: int, q: Quaternion) -> void:
 if bone >= 0: _set_global_basis(sk, bone, Basis(q) * sk.get_bone_global_pose(bone).basis)

