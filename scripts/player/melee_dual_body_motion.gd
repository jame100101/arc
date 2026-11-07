extends RefCounted
## The dual-sword layer is independent of the accepted one-hand path. Its
## hips/chest follow the same filtered UAL source clock as the striking arm.
## Reflect the anatomical rotation deltas, never copy a right local quaternion
## onto a left bone. Only the currently striking side drives the body.
const LIB: AnimationLibrary = preload("res://assets/animations/melee_cc0.res")
const BODY := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"]
const REFLECT := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK)
var _last_delta := {}
var _from_delta := {}
var _last_phase := ""
var _last_index := -1
var _last_side := ""
var _tracks := {}

func reset() -> void:
 _last_delta.clear(); _from_delta.clear()
 _last_phase = ""; _last_index = -1; _last_side = ""

func apply(body: Node, sk: Skeleton3D, pose: Node, striking: bool, moving: bool, crouched: bool) -> void:
 if not striking:
  body.layer_weight = 0.0
  reset()
  return
 body.active_pose = true
 # Do not ease pelvis/leg ownership into gait. Their original animation is
 # authoritative from the first moving/crouched frame through the last one.
 if moving or crouched: body.full_weight = 0.0
 var incoming := _snapshot(sk)
 var feet: Array[Transform3D] = []
 var knees: Array[Vector3] = []
 if body.full_weight > 0.0:
  for side in ["l", "r"]:
   feet.append(sk.get_bone_global_pose(sk.find_bone("foot_" + side)))
   knees.append(sk.get_bone_global_pose(sk.find_bone("calf_" + side)).origin)
 _sample(body, sk, pose, pose.phase, pose.progress, pose.combo_index, pose.attack_hand)
 var chaining: bool = pose.combo_chained and pose.phase == "windup"
 if chaining:
  if _last_phase != "windup" or _last_index != pose.combo_index or _last_side != pose.attack_hand or _from_delta.is_empty():
   if _last_phase == "recovery" and _last_index == pose.combo_from_index:
    _from_delta = _last_delta.duplicate()
   else:
    # Direct seek and interrupted playback use the explicit prior stroke,
    # including its hand and A/B variation, not (next + 1) % 2.
    var next := _snapshot(sk)
    var debug: Dictionary = body.chain_debug.duplicate()
    var next_clip: String = body.current_clip
    var next_time: float = body.sample_time
    var next_hip: float = body.hip_sample_time
    _restore(sk, incoming)
    _sample(body, sk, pose, "recovery", pose.combo_from_progress, pose.combo_from_index, "r" if pose.combo_from_index % 2 == 0 else "l")
    _from_delta = _delta(sk, incoming)
    _restore(sk, next)
    body.current_clip = next_clip; body.sample_time = next_time; body.hip_sample_time = next_hip; body.chain_debug = debug
  var blend: float = pose.get_one_hand_chain_blend(pose.progress)
  for b in incoming:
   if not _from_delta.has(b): continue
   var previous: Transform3D = incoming[b]
   var d: Transform3D = _from_delta[b]
   previous.basis = d.basis * previous.basis
   previous.origin += d.origin
   sk.set_bone_pose(b, previous.interpolate_with(sk.get_bone_pose(b), blend))
 else:
  _from_delta.clear()
 _last_delta = _delta(sk, incoming)
 _last_phase = pose.phase; _last_index = pose.combo_index; _last_side = pose.attack_hand
 # A small pelvis load yields through the existing stance solver. Source
 # leg tracks are never copied. This also preserves foot positions while
 # the two opposite-side body deltas cross-fade through a linked windup.
 if body.full_weight > 0.0:
  for i in 2: body._solve_stance_leg(sk, ["l", "r"][i], feet[i], knees[i])

func _sample(body: Node, sk: Skeleton3D, pose: Node, phase: String, p: float, index: int, side: String) -> void:
 var variation := (index / 2) as int
 var info: Dictionary = pose.get_one_hand_attack_sample(variation, phase, p)
 body.current_clip = info.clip
 body.sample_time = info.time
 body.hip_sample_time = pose.get_one_hand_attack_sample(variation, phase, clampf(p + 0.08 * sin(p * PI), 0.0, 1.0)).time
 var weight := 1.0
 if phase == "windup": weight = 1.0 if pose.combo_chained else smoothstep(0.0, 0.28, p)
 elif phase == "recovery": weight = 1.0 - smoothstep(0.10, 1.0, p)
 weight *= body.layer_weight
 var pelvis := _source_delta(body, sk, "pelvis", body.hip_sample_time, side).get_euler()
 var mid := _source_delta(body, sk, "spine_02", body.sample_time, side).get_euler()
 var chest := _source_delta(body, sk, "spine_03", body.sample_time, side).get_euler()
 # Source B includes a full turn. Preserve its reversed cut and the source
 # acceleration, but bound the share transferred to a player-controlled body.
 # Source B contains a full spin. Its reverse cut retains the hip/chest
 # sequence but keeps the standing follow-through aimed across the opponent.
 var crouch := clampf(float(pose.animator._crouch_s),0.0,1.0)
 if not pose.animator.anim_tree.active:
  crouch = 1.0 if str(pose.animator.anim_player.current_animation).begins_with("crouch") else 0.0
 var reverse_turn := lerpf(0.70,1.0,crouch) if variation == 1 else 1.0
 var hip_yaw := clampf(pelvis.y * 0.24, -0.48, 0.48) * reverse_turn
 var lower: float = body.full_weight
 if lower > 0.0:
  var hip_rotation := Vector3(pelvis.x * 0.10, hip_yaw, pelvis.z * 0.08)
  body._rotate_global(sk, sk.find_bone("pelvis"), Quaternion.IDENTITY.slerp(Basis.from_euler(hip_rotation).get_rotation_quaternion(), lower * weight))
  var drive := 0.0
  var load := 0.0
  if phase == "windup": load = smoothstep(0.0, 1.0, p)
  elif phase == "attack":
   drive = smoothstep(0.08, 0.85, p); load = 1.0 - drive
  else: drive = 1.0 - smoothstep(0.12, 1.0, p)
  var shift := Vector3(-sin(hip_yaw) * 0.025, -0.020 * load - 0.012 * drive, -0.018 * load + 0.030 * drive)
  var b := sk.find_bone("pelvis")
  var parent := sk.get_bone_parent(b)
  var frame := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
  sk.set_bone_pose_position(b, sk.get_bone_pose_position(b) + frame.inverse() * shift * lower * weight)
 # Distribute source hip motion into the lower spine, especially while gait
 # owns the hips. The independently animated middle/upper spine retains the
 # source's pitch, lateral give, and delayed follow-through.
 var lower_spine := Vector3(pelvis.x * 0.04, pelvis.y * lerpf(0.20, 0.08, lower), pelvis.z * 0.035)
 var middle_spine := mid * Vector3(0.32, 0.35, 0.32)
 middle_spine.y += pelvis.y * 0.035
 var upper_spine := chest * Vector3(0.28, 0.28, 0.28)
 lower_spine.y *= reverse_turn
 middle_spine.y *= reverse_turn
 upper_spine.y *= reverse_turn
 for item in [["spine_01", lower_spine], ["spine_02", middle_spine], ["spine_03", upper_spine]]:
  body._rotate_global(sk, sk.find_bone(item[0]), Quaternion.IDENTITY.slerp(Basis.from_euler(item[1]).get_rotation_quaternion(), weight))
 for item in [["neck_01", 0.20], ["Head", 0.15]]:
  var q := _source_delta(body, sk, item[0], body.sample_time, side).get_rotation_quaternion()
  body._rotate_global(sk, sk.find_bone(item[0]), Quaternion.IDENTITY.slerp(q, weight * item[1]))
 body.chain_debug = {"dual_wield": true, "side": side, "variation": variation, "phase": phase, "source_time": body.sample_time, "hip_source_time": body.hip_sample_time, "source_hip_yaw": pelvis.y, "source_chest_yaw": chest.y, "weight": weight}

func _source_delta(body: Node, sk: Skeleton3D, name: String, time: float, side: String) -> Basis:
 var a: Animation = LIB.get_animation(body.current_clip)
 var key: String = body.current_clip + "/" + name
 if not _tracks.has(key):
  _tracks[key] = -1
  for t in a.get_track_count():
   if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(t)).get_slice(":", 1) == name:
    _tracks[key] = t
    break
 var track: int = _tracks[key]
 if track < 0: return Basis.IDENTITY
 var b := sk.find_bone(name)
 var parent := sk.get_bone_parent(b)
 var frame := sk.get_bone_global_rest(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
 var start: Quaternion = body._sample_rotation(a, track, 0.0)
 var current: Quaternion = body._sample_rotation(a, track, time)
 var result := (frame * Basis(current * start.inverse()) * frame.inverse()).orthonormalized()
 return (REFLECT * result * REFLECT).orthonormalized() if side == "l" else result

func _snapshot(sk: Skeleton3D) -> Dictionary:
 var result := {}
 for name in BODY:
  var b := sk.find_bone(name)
  if b >= 0: result[b] = sk.get_bone_pose(b)
 return result

func _restore(sk: Skeleton3D, snapshot: Dictionary) -> void:
 for b in snapshot: sk.set_bone_pose(b, snapshot[b])

func _delta(sk: Skeleton3D, incoming: Dictionary) -> Dictionary:
 var result := {}
 for b in incoming:
  var before: Transform3D = incoming[b]
  var after := sk.get_bone_pose(b)
  result[b] = Transform3D((after.basis * before.basis.inverse()).orthonormalized(), after.origin - before.origin)
 return result
