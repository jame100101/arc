class_name MeleeDualSwordPose
extends RefCounted
## Two independent one-handed weapons. No shared-hilt or two-hand grip path.
## Independent authored down/up routes use actor-facing shoulder-relative lanes.
## Carry is mirrored by rotation conjugation, never a rendered reflection.
const Carry = preload("res://scripts/player/weapon_carry_pose.gd")
const ARM_NAMES := ["clavicle", "upperarm", "lowerarm", "hand"]
const REFLECT := Basis(Vector3(-1,0,0), Vector3(0,1,0), Vector3(0,0,1))
var _last := {"r": Transform3D.IDENTITY, "l": Transform3D.IDENTITY}
var _from := {"r": Transform3D.IDENTITY, "l": Transform3D.IDENTITY}
var _tip := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var _base := {"r": Vector3.ZERO, "l": Vector3.ZERO}
var _natural := {"r": PackedVector3Array(), "l": PackedVector3Array()}
var _mode := ""
var _transfer := 1.0
var _have_pose := false
var _mirror_frames := {}
var _last_key := ""
var _chain_key := -1
var _chain_from := {}
var _chain_lane_from := {}
var _last_lane := {}
var _dt := 1.0 / 60.0
var _last_world := {}
var _last_root := Vector3.ZERO
var _acquired := false
var _equip_owned := {"r":false,"l":false}
var _equip_initialized := false
var _equip_clock := 0.0
var _equip_start := {}
var _equip_fingers := {}
var _empty_arm_last := {}
var _empty_protected_from := {}
const EQUIP_RECEIVE_TIME := 0.60
const EQUIP_DURATION := 0.80
const CLIMB_HIDE_TIME := 0.10
const CLIMB_HAND_RELEASE_TIME := 0.15
var _climb_clock := 0.0
var _climb_from := {}
var _climb_arm_from := {}
var _climb_release_pose := {}
var _climb_release_elbow := {}
var _climb_source_q := {}
var _climb_display_owned := {"r":false,"l":false}
var _temporarily_hidden := {"r":false,"l":false}
var _restore_started := {"r":-1.0,"l":-1.0}
var _presentation_materials := {}
var _protected_owned := {"r":false,"l":false}
var _held_route_time := 0.0
var _held_route_from := {}
var _held_palm_memory := {}
var _held_bend_world := {}
var _held_anatomical_route := false
var _held_pending_roll := false
var _draw_metadata := {}
var _draw_evaluation_time := 0.0
var _normal_passive_time := {"r":0.0,"l":0.0}
var _held_return_from_air := false


func reset() -> void:
 _clear_presentation_materials()
 _mode = ""
 _held_anatomical_route = false
 _held_pending_roll = false
 _acquired = false
 _equip_owned = {"r":false,"l":false}
 _equip_initialized = false
 _equip_clock = 0.0
 _equip_start.clear()
 _equip_fingers.clear()
 _empty_arm_last.clear()
 _empty_protected_from.clear()
 _climb_clock = 0.0
 _climb_from.clear()
 _climb_arm_from.clear()
 _climb_release_pose.clear()
 _climb_release_elbow.clear()
 _climb_source_q.clear()
 _climb_display_owned = {"r":false,"l":false}
 _temporarily_hidden = {"r":false,"l":false}
 _restore_started = {"r":-1.0,"l":-1.0}
 _transfer = 1.0
 _have_pose = false
 _mirror_frames.clear()
 _chain_key = -1
 _chain_from.clear()
 _natural = {"r": PackedVector3Array(), "l": PackedVector3Array()}
 _tip = {"r": Vector3.ZERO, "l": Vector3.ZERO}
 _base = {"r": Vector3.ZERO, "l": Vector3.ZERO}
 _chain_lane_from.clear()
 _last_lane.clear()
 _last_world.clear()
 _draw_metadata.clear()
 _draw_evaluation_time = 0.0
 _normal_passive_time = {"r":0.0,"l":0.0}
 _held_return_from_air = false

func is_acquired() -> bool:
 return _acquired and _have_pose and _mode == "combat" and _transfer >= 1.0

func acquisition_state() -> Dictionary:
 # Read-only evidence. A palm marker is not a mesh-surface assertion: final
 # own-hilt skin contact is independently tested by the geometry fixture.
 return {"mode":_mode,"evaluation_time_s":_draw_evaluation_time,"equip_duration_s":EQUIP_DURATION,"receive_time_s":EQUIP_RECEIVE_TIME,"display_hide_duration_s":CLIMB_HIDE_TIME,"free_hand_release_duration_s":CLIMB_HAND_RELEASE_TIME,"physical_mount_used":false,"hands":_draw_metadata.duplicate(true),"body_override_active":false}

func tip_world(side: String) -> Vector3:
 return _tip["l" if side == "l" else "r"]

func base_world(side: String) -> Vector3:
 return _base["l" if side == "l" else "r"]

func segment_world(side: String) -> PackedVector3Array:
 return _natural["l" if side == "l" else "r"]

func apply(o, sk: Skeleton3D) -> void:
 # A passive windup ramp belongs to one uninterrupted combat lifetime.
 # In particular, readiness may return immediately before a fresh input.
 if _mode != "combat": _normal_passive_time = {"r":0.0,"l":0.0}
 _acquired = false
 _dt = maxf(o.get_process_delta_time(), 1.0 / 120.0)
 var protected_action := str(o.animator.get("anim_state")) if is_instance_valid(o.animator) else ""
 var passive: String = o._passive_mode()
 var protected_tail: bool = is_instance_valid(o.animator) and str(o.animator.get("anim_state")) in ["jump", "air", "roll", "slide", "slide_exit", "vault", "mantle"]
 if not _equip_initialized:
  var retained := {}
  if o._have_pose and o.carry_mode in ["combat","hand"] and is_instance_valid(o.weapon) and o.weapon.visible:
   retained.r = o.weapon.transform
  begin_equipment(retained)
 var active_hand_support := false
 if is_instance_valid(o.animator):
  var pc: Node = o.animator.get("_pc")
  active_hand_support = (is_instance_valid(pc) and pc.is_pushing) or float(o.animator.get("hand_ik_weight")) > 0.01 or float(o.animator.get("push_w")) > 0.01
 var climb_presentation: bool = protected_action in ["vault","mantle"] or active_hand_support
 var finishing_presentation := _mode == "climb_display" and _climb_clock < CLIMB_HIDE_TIME+CLIMB_HAND_RELEASE_TIME
 if climb_presentation or finishing_presentation:
  _climb_presentation(o,sk)
  return
 if passive != "" or protected_tail:
  _protected_owned = _equip_owned.duplicate()
  var action := str(o.animator.get("anim_state")) if is_instance_valid(o.animator) else ""
  if (action in ["jump","air","roll","slide","slide_exit"]) and (_protected_owned.r or _protected_owned.l):
   _held_protected(o,sk,false)
   return
  if _protected_owned.r or _protected_owned.l:
   # Disabled ordinary combat (menu/interact) is not hand support. Keep
   # genuine held grips in the benign guard-return lane, never a brace.
   _held_protected(o,sk,true)
   _acquired = false
   if _mode == "combat": _mode = "held_return"
   o.carry_mode = "hand"
   o._carry_previous = "hand"
  else:
   _mode = "equip_pending_protected"
   for side in ["r","l"]: _publish_pending(o,sk,side)
  return
 if not o.combat_enabled: return
 if _mode in ["protected_hand","held_return","protected_support"] and _equip_owned.r and _equip_owned.l:
  _held_protected(o,sk,true)
  return
 if _mode not in ["combat","equip"]: _start_equip(o,sk)
 if _mode == "equip":
  _equip(o,sk)
  return
 if _mode != "combat": _begin_transfer("combat")
 # Preserve the true gait arms before taking over. Acquisition blends actual
 # bones, not just sword markers; protected states never reach this branch.
 var original_arm := {}
 var original_hand := {}
 var original_elbow := {}
 if _transfer < 1.0:
  for side in ["r","l"]:
   original_hand[side] = o._pose_from_source_hand(sk,side)
   original_elbow[side] = sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin
  for bone in sk.get_bone_count():
   var name := str(sk.get_bone_name(bone))
   for prefix in ["clavicle_","upperarm_","lowerarm_","hand_","thumb_","index_","middle_","ring_","pinky_"]:
    if name.begins_with(prefix):
     original_arm[bone] = sk.get_bone_pose_rotation(bone)
     break
 o.carry_mode = "combat"
 o.reach_error = 0.0
 o.grip_error_right = 0.0
 o.grip_error_left = 0.0
 o._support_grip_weight = 0.0 # No support hand exists in this mode.
 o._draw_left_active = false
 o._using_source = true
 o._motion_clock += _dt
 var speed := float(o.animator.get("p_speed")) if is_instance_valid(o.animator) else 0.0
 Carry.apply(sk, speed)
 var carry := {}
 for joint in ARM_NAMES:
  var name: String = joint + "_r"
  carry[name] = sk.get_bone_pose_rotation(sk.find_bone(name))
 # The mirrored carry uses calibrated left bone axes, not a negative-scale hand.
 for joint in ARM_NAMES:
  var right_name: String = joint + "_r"
  var left_name: String = joint + "_l"
  carry[left_name] = _mirror_rotation(sk, joint, carry[right_name])
  sk.set_bone_pose_rotation(sk.find_bone(left_name), carry[left_name])
 var crouch := _crouch_weight(o)
 var stance := _standing_frame(sk).slerp(Basis.IDENTITY,crouch)
 var striking: bool = o.phase in ["windup", "attack", "recovery"]
 var sample: Dictionary = o.get_one_hand_attack_sample(int(o.combo_index / 2), o.phase, o.progress)
 o.source_clip = ("Dual_Crouch_" if crouch >= 0.5 else "Dual_Lane_") + ("B" if int(o.combo_index / 2) == 1 else "A") + ("_Left" if o.attack_hand == "l" else "_Right") if striking else "Dual_Independent_Lane_Guard"
 o.source_time = float(sample.time) if striking else 0.0
 var target := {}
 var chaining: bool = striking and o.combo_chained and o.phase == "windup"
 var new_chain := chaining and (_chain_key != int(o.combo_index) or not _last_key.ends_with(":windup"))
 if new_chain:
  _chain_key = int(o.combo_index)
  var inverse_chest := _chest_frame(sk).affine_inverse()
  for side in ["r", "l"]:
   _chain_from[side] = inverse_chest * (_last[side] as Transform3D)
   # _last is from the prior update: invert that update's lane, not the
   # current moving shoulder frame, or the hilt freezes for one whole tick.
   if _last_lane.has(side):
    _chain_lane_from[side] = _last_lane[side]
   else:
    var lane_from: Transform3D = _last[side]
    lane_from.origin = stance.inverse() * (lane_from.origin - sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin)
    lane_from.basis = stance.inverse() * lane_from.basis
    _chain_lane_from[side] = lane_from
 if not chaining: _chain_key = -1
 for side in ["r", "l"]:
  var pose := _lane_attack_pose(o, sk, side)
  var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin
  pose.origin = shoulder + stance * (pose.origin - shoulder)
  pose.basis = stance * pose.basis
  if chaining and _chain_lane_from.has(side):
   var outgoing: Transform3D = _chain_lane_from[side]
   outgoing.origin = sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin + stance * outgoing.origin
   outgoing.basis = stance * outgoing.basis
   pose = outgoing.interpolate_with(pose,smoothstep(0.0,0.90,o.progress))
  target[side] = _fit_reach(o, sk, side, pose)
 o._source_poles.clear()
 for side in ["r", "l"]:
  o._source_poles[side] = sk.get_bone_global_pose(sk.find_bone("lowerarm_" + side)).origin
 # Preserve the impact interval exactly. Smoothing is only draw / stance.
 if _transfer < 1.0:
  _transfer = minf(1.0, _transfer + _dt / 0.60)
  var t := smoothstep(0.0, 1.0, _transfer)
  var chest := _chest_frame(sk)
  for side in ["r", "l"]:
   var pose: Transform3D = (_from[side] as Transform3D).interpolate_with(target[side], t)
   pose.origin += chest.basis * Vector3((-0.10 if side == "r" else 0.10), 0.02, 0.16) * sin(t * PI)
   target[side] = _fit_reach(o, sk, side, pose)

 for side in ["r", "l"]:
  var visual: Node3D = o.weapon if side == "r" else o.off_weapon
  visual.transform = target[side]
  var local_lane: Transform3D = target[side]
  local_lane.origin = stance.inverse() * (local_lane.origin - sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin)
  local_lane.basis = stance.inverse() * local_lane.basis
  _last_lane[side] = local_lane
  _natural[side] = PackedVector3Array([sk.global_transform * (target[side] * visual.get_node("Base").position), sk.global_transform * (target[side] * visual.get_node("Tip").position)])
 # Fit each wrist to ITS OWN rigid hilt. The other sword never supplies a target.
 for side in (["l", "r"] if o.attack_hand == "r" else ["r", "l"]):
  var pose: Transform3D = target[side]
  var hand_target := pose
  if original_arm.size() > 0:
   var clavicle := sk.find_bone("clavicle_" + side)
   sk.set_bone_pose_rotation(clavicle,(original_arm[clavicle] as Quaternion).slerp(sk.get_bone_pose_rotation(clavicle),smoothstep(0.0,1.0,_transfer)))
   # Reach behind the palm first, with the hand aligned to the hilt. The
   # last approach is lateral to the shaft, not up through pommel/guard.
   var pregrip := pose
   pregrip.origin += pose.basis.z * (0.20 if side == "r" else -0.20)
   var low := pose
   low.origin = sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin + stance * Vector3(0.25 if side == "l" else -0.25,-0.35,0.10)
   if _transfer < 0.40:
    hand_target = (original_hand[side] as Transform3D).interpolate_with(low,smoothstep(0.0,0.40,_transfer))
   elif _transfer < 0.75:
    hand_target = low.interpolate_with(pregrip,smoothstep(0.40,0.75,_transfer))
   else:
    hand_target = pregrip.interpolate_with(pose,smoothstep(0.75,1.0,_transfer))
   o._source_poles[side] = original_elbow[side]
  o._pose_grip(sk, side, hand_target.origin, hand_target.basis)
  # The inactive sword may cross the fitted forearm during its return even
  # though the hilt lane is clear. Keep the hilt fixed and coordinate shaft
  # yaw with that actual forearm. Preserve the authored active strike.
  if striking and side != o.attack_hand and _transfer >= 1.0:
   var weight := smoothstep(0.0,0.14,float(_normal_passive_time[side]))
   if o.phase == "recovery": weight *= 1.0-smoothstep(0.0,1.0,o.progress)
   _normal_passive_time[side] += _dt
   pose = _coordinate_passive_wrist(o,sk,side,pose,stance,weight)
   target[side] = pose
   var visual: Node3D = o.weapon if side == "r" else o.off_weapon
   visual.transform = pose
   o._pose_grip(sk,side,pose.origin,pose.basis)
   var actual_lane := pose
   actual_lane.origin = stance.inverse() * (pose.origin-sk.get_bone_global_pose(sk.find_bone("upperarm_"+side)).origin)
   actual_lane.basis = stance.inverse() * pose.basis
   _last_lane[side] = actual_lane
   _natural[side] = PackedVector3Array([sk.global_transform*(pose*visual.get_node("Base").position),sk.global_transform*(pose*visual.get_node("Tip").position)])
  else:
   _normal_passive_time[side] = 0.0
  if side == "r": o.grip_center_right = pose.origin
  else: o.grip_center_left = pose.origin
 if original_arm.size() > 0:
  for bone in original_arm:
   var name := str(sk.get_bone_name(bone))
   var finger := name.begins_with("thumb_") or name.begins_with("index_") or name.begins_with("middle_") or name.begins_with("ring_") or name.begins_with("pinky_")
   var acquire := smoothstep(0.0,0.75 if finger else 0.25,_transfer)
   sk.set_bone_pose_rotation(bone,(original_arm[bone] as Quaternion).slerp(sk.get_bone_pose_rotation(bone),acquire))
  if _transfer < 1.0: o.carry_mode = "hand"
  for side in ["r", "l"]:
   var actual: Vector3 = o._pose_from_source_hand(sk,side).origin
   var error: float = actual.distance_to((target[side] as Transform3D).origin)
   if side == "r":
    o.grip_center_right = actual
    o.grip_error_right = error
   else:
    o.grip_center_left = actual
    o.grip_error_left = error
 for side in ["r", "l"]:
  _publish(o, sk, side, target[side])
 o._carry_previous = "combat" if _transfer >= 1.0 else "hand"
 o._carry_t = 1.0
 o._transition = _transfer
 o._have_pose = true
 _have_pose = true
 _acquired = _transfer >= 1.0 and o.grip_error_right < 0.003 and o.grip_error_left < 0.003
 _last_root = _root_position(o, sk)
 _last_key = str(o.combo_index) + ":" + o.phase

func _mirror_rotation(sk: Skeleton3D, joint: String, q: Quaternion) -> Quaternion:
 if not _mirror_frames.has(joint):
  var r := sk.find_bone(joint + "_r")
  var l := sk.find_bone(joint + "_l")
  var pr := sk.get_bone_parent(r)
  var pl := sk.get_bone_parent(l)
  var parent_r := sk.get_bone_global_rest(pr).basis
  var parent_l := sk.get_bone_global_rest(pl).basis
  _mirror_frames[joint] = parent_l.inverse() * REFLECT * parent_r
 var r := sk.find_bone(joint + "_r")
 var l := sk.find_bone(joint + "_l")
 var frame: Basis = _mirror_frames[joint]
 var delta := Basis(q) * sk.get_bone_rest(r).basis.inverse()
 var result := frame * delta * frame.inverse() * sk.get_bone_rest(l).basis
 return result.orthonormalized().get_rotation_quaternion()

func _chest_frame(sk: Skeleton3D) -> Transform3D:
 var b := sk.find_bone("spine_03")
 return sk.get_bone_global_pose(b) * sk.get_bone_global_rest(b).affine_inverse()

# Dual attacks use authored, actor-facing lanes instead of projecting a
# cross-body sweep against changing contact normals. Both blades keep a clear
# middle corridor and the returning hand stays on its own side throughout.
func _crouch_weight(o) -> float:
 # Shoulder height also drops during sprint/attack lean; it is not stance.
 # Runtime uses the animator's smoothed stance. Manually sampled fixtures
 # use their actual clip, because the AnimationTree is deliberately disabled.
 if not is_instance_valid(o.animator): return 0.0
 if o.animator.anim_tree.active: return clampf(float(o.animator._crouch_s),0.0,1.0)
 return 1.0 if str(o.animator.anim_player.current_animation).begins_with("crouch") else 0.0

func _standing_frame(sk: Skeleton3D) -> Basis:
 # A standing torso turns through its authored body strike. Transport both
 # lanes with its horizontal shoulder frame so an inward pommel cannot lag
 # inside the chest. No pitch enters the crouched route or mirrored basis.
 var across := sk.get_bone_global_pose(sk.find_bone("upperarm_l")).origin - sk.get_bone_global_pose(sk.find_bone("upperarm_r")).origin
 across.y = 0.0
 if across.length_squared() < 0.0001: return Basis.IDENTITY
 across = across.normalized()
 return Basis(across,Vector3.UP,across.cross(Vector3.UP).normalized())

func _lane_pose(sk: Skeleton3D, side: String, position: Vector3, blade: Vector3) -> Transform3D:
 var sign_side := 1.0 if side == "l" else -1.0
 var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin
 position.x *= sign_side
 blade.x *= sign_side
 blade = blade.normalized()
 var palm := Vector3(0.0, -0.85, 0.53).slide(blade).normalized()
 return Transform3D(Basis(palm, blade, palm.cross(blade).normalized()), shoulder + position)

func _lane_attack_pose(o, sk: Skeleton3D, side: String) -> Transform3D:
 var guard := _lane_pose(sk, side, Vector3(0.22,-0.15,0.34), Vector3(0.75,0.30,0.55))
 if side != o.attack_hand or o.phase not in ["windup", "attack", "recovery"]: return guard
 var second := int(o.combo_index / 2) == 1
 var wind := _lane_pose(sk, side, Vector3(0.22,-0.12,0.31), Vector3(0.70,0.55,0.45))
 var finish := _lane_pose(sk, side, Vector3(0.22,-0.16,0.38), Vector3(-0.18,-0.30,0.94))
 if second:
  # B is the reverse cut: its edge crosses forward before following the
  # torso's outward turn. Preserve the already-cleared crouched route.
  var crouch := _crouch_weight(o)
  var wind_blade := Vector3(-0.85,-0.20,0.48).lerp(Vector3(0.65,-0.25,0.72),crouch)
  var finish_blade := Vector3(0.65,0.55,0.55).lerp(Vector3(-0.15,0.68,0.72),crouch)
  wind = _lane_pose(sk, side, Vector3(0.25,-0.17,0.34), wind_blade)
  finish = _lane_pose(sk, side, Vector3(0.22,-0.10,0.34), finish_blade)
 var t := smoothstep(0.0,1.0,o.progress)
 match o.phase:
  "windup": return guard.interpolate_with(wind,t)
  "attack": return wind.interpolate_with(finish,t)
  "recovery": return finish.interpolate_with(guard,t)
 return guard

func _coordinate_passive_wrist(_o, sk: Skeleton3D, side: String, pose: Transform3D, frame: Basis, weight: float) -> Transform3D:
 # Same measured forearm/shaft relation as the held roll correction. The
 # shaft crosses the fist, never runs along it. Origin stays exact.
 var wrist := sk.get_bone_global_pose(sk.find_bone("hand_"+side)).origin
 var elbow := sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
 var forearm := (wrist-elbow).normalized()
 var shaft := Vector3(forearm.z,0.0,-forearm.x).normalized()
 var outside := frame * Vector3(-1.0 if side == "r" else 1.0,0,0)
 if shaft.dot(outside) < 0.0: shaft = -shaft
 if shaft.length_squared() > 0.1:
  var anatomical := Basis(forearm,shaft,forearm.cross(shaft)).orthonormalized()
  pose.basis = pose.basis.slerp(anatomical,weight)
 return pose

func _fit_reach(o, sk: Skeleton3D, side: String, pose: Transform3D) -> Transform3D:
 # A single continuous radial reach clamp, never repeated contact projection.
 var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_" + side)).origin
 var reach := sk.get_bone_rest(sk.find_bone("lowerarm_" + side)).origin.length() + sk.get_bone_rest(sk.find_bone("hand_" + side)).origin.length() - 0.012
 var wrist: Vector3 = pose.origin + o._grip_wrist_offset(sk, side, pose.basis, pose.origin)
 var delta := wrist - shoulder
 if delta.length() > reach: pose.origin -= delta.normalized() * (delta.length() - reach)
 return pose

func _begin_transfer(mode: String) -> void:
 _from = _last.duplicate()
 _transfer = 0.0 if _have_pose else 1.0
 _mode = mode

func begin_equipment(retained: Dictionary) -> void:
 # A newly selected inventory item has no physical back mount in this
 # comparison. Existing visible weapons retain their exact current owner.
 _equip_initialized = true
 for side in ["r","l"]:
  _equip_owned[side] = retained.has(side)
  if retained.has(side): _last[side] = retained[side]

func allows_equipment_visual(side: String) -> bool:
 return bool(_equip_owned.get(side,false))

func _capture_empty_arm(sk: Skeleton3D, side: String) -> void:
 var bones := {}
 for bone in sk.get_bone_count():
  var name := str(sk.get_bone_name(bone))
  if not name.ends_with("_"+side): continue
  for prefix in ["clavicle_","upperarm_","lowerarm_","hand_","thumb_","index_","middle_","ring_","pinky_"]:
   if name.begins_with(prefix):
    bones[bone] = sk.get_bone_pose(bone)
    break
 _empty_arm_last[side] = bones

func _publish_pending(o, sk: Skeleton3D, side: String) -> void:
 if _mode == "protected_hand" and _empty_protected_from.has(side):
  # A prepared but still empty arm enters the unchanged rolling animation
  # continuously. The new inventory item has never been made visible.
  var blend := smoothstep(0.0,0.14,_held_route_time)
  for bone in _empty_protected_from[side]:
   var start: Transform3D = _empty_protected_from[side][bone]
   sk.set_bone_pose(bone,start.interpolate_with(sk.get_bone_pose(bone),blend))
 _capture_empty_arm(sk,side)
 _last[side] = o._pose_from_source_hand(sk,side)
 var visual: Node3D = o.weapon if side == "r" else o.off_weapon
 visual.visible = false
 _tip[side] = Vector3.ZERO
 _base[side] = Vector3.ZERO
 _natural[side] = PackedVector3Array()
 _draw_metadata[side] = {"phase":"presentation_hidden" if _temporarily_hidden[side] else "equip_pending","owner":"inventory_hidden" if _temporarily_hidden[side] else "unequipped","presentation":"temporary_climb_hide" if _temporarily_hidden[side] else "new_inventory_item","inventory_retained":true,"presentation_alpha":0.0,"palm_at_hilt":false,"fingers_closed":false,"grasp_aligned":false,"visible":false}

func _start_equip(o, sk: Skeleton3D) -> void:
 _mode = "equip"
 _equip_clock = 0.0
 _restore_started = {"r":-1.0,"l":-1.0}
 _transfer = 0.0
 _equip_start.clear()
 _equip_fingers.clear()
 var inverse := _chest_frame(sk).affine_inverse()
 for side in ["r","l"]:
  var start: Transform3D = _last[side] if _equip_owned[side] or (_have_pose and _empty_arm_last.has(side)) else o._pose_from_source_hand(sk,side)
  _equip_start[side] = inverse * start
  var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_"+side)).origin
  var elbow := sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
  var wrist := sk.get_bone_global_pose(sk.find_bone("hand_"+side)).origin
  o._arm_bend_memory[side] = inverse.basis * (elbow-shoulder).slide((wrist-shoulder).normalized()).normalized()
  for finger in ["thumb","index","middle","ring","pinky"]:
   for joint in 3:
    var bone := sk.find_bone(finger+"_%02d_"%(joint+1)+side)
    _equip_fingers[bone] = sk.get_bone_pose_rotation(bone)

func _equip(o, sk: Skeleton3D) -> void:
 var t := _equip_clock
 _draw_evaluation_time = t
 # The terminal equip frame must use the SAME carry clavicles as combat.
 # Otherwise the first guard update moves the shoulder/hand frame abruptly.
 var clavicle_from := {}
 for side in ["r","l"]:
  clavicle_from[side] = sk.get_bone_pose_rotation(sk.find_bone("clavicle_"+side))
 var speed := float(o.animator.get("p_speed")) if is_instance_valid(o.animator) else 0.0
 Carry.apply(sk,speed)
 var right_clavicle := sk.get_bone_pose_rotation(sk.find_bone("clavicle_r"))
 for side in ["r","l"]:
  var target_clavicle: Quaternion = right_clavicle if side == "r" else _mirror_rotation(sk,"clavicle",right_clavicle)
  sk.set_bone_pose_rotation(sk.find_bone("clavicle_"+side),(clavicle_from[side] as Quaternion).slerp(target_clavicle,smoothstep(0.0,EQUIP_DURATION,t)))
 var chest := _chest_frame(sk)
 var stance := _standing_frame(sk).slerp(Basis.IDENTITY,_crouch_weight(o))
 o.carry_mode = "hand"
 o.source_clip = "Dual_New_Item_Hand_Equip_Comparison"
 o.source_time = t
 o._using_source = true
 o._source_poles.clear()
 o._support_grip_weight = 0.0
 o._draw_left_active = false
 var finished := true
 for side in ["r","l"]:
  var was_owned: bool = _equip_owned[side]
  var sign_side := -1.0 if side == "r" else 1.0
  var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_"+side)).origin
  var start: Transform3D = chest * (_equip_start[side] as Transform3D)
  var goal := _lane_pose(sk,side,Vector3(0.22,-0.15,0.34),Vector3(0.75,0.30,0.55))
  goal.origin = shoulder + stance * (goal.origin-shoulder)
  goal.basis = stance * goal.basis
  var receive := goal
  receive.origin += stance * Vector3(sign_side*0.08,0,0)
  receive = _fit_reach(o,sk,side,receive)
  var target := start.interpolate_with(receive,smoothstep(0.0,EQUIP_RECEIVE_TIME,t))
  if t >= EQUIP_RECEIVE_TIME:
   target = receive.interpolate_with(goal,smoothstep(EQUIP_RECEIVE_TIME,EQUIP_DURATION,t))
  else:
   target.origin += chest.basis * Vector3(sign_side*0.08,0,0.04) * sin(smoothstep(0.0,EQUIP_RECEIVE_TIME,t)*PI)
  target = _fit_reach(o,sk,side,target)
  var visual: Node3D = o.weapon if side == "r" else o.off_weapon
  # The existing visible sword is always published from its actual hand.
  # The new item remains unequipped while the EMPTY hand prepares its pose.
  visual.transform = target
  o._source_poles[side] = shoulder + chest.basis * Vector3(sign_side*0.35,-0.10,0.05)
  o._pose_grip(sk,side,target.origin,target.basis)
  var closed := 1.0 if was_owned else smoothstep(0.25,EQUIP_RECEIVE_TIME,t)
  if closed < 1.0:
   for finger in ["thumb","index","middle","ring","pinky"]:
    for joint in 3:
     var bone := sk.find_bone(finger+"_%02d_"%(joint+1)+side)
     sk.set_bone_pose_rotation(bone,(_equip_fingers[bone] as Quaternion).slerp(sk.get_bone_pose_rotation(bone),closed))
  var actual: Transform3D = o._pose_from_source_hand(sk,side)
  var error := actual.origin.distance_to(target.origin)
  var axis := actual.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())
  var contact := closed >= 1.0 and error < 0.003 and axis < 0.001
  if not was_owned and t >= EQUIP_RECEIVE_TIME and contact:
   _equip_owned[side] = true
   if _temporarily_hidden[side]: _restore_started[side] = t
  var alpha := 0.0 if _temporarily_hidden[side] else 1.0
  if _temporarily_hidden[side] and float(_restore_started[side]) >= 0.0:
   alpha = smoothstep(0.0,0.12,t-float(_restore_started[side]))
   if alpha >= 1.0: _temporarily_hidden[side] = false
  if _equip_owned[side]:
   _set_presentation_alpha(visual,alpha)
   visual.visible = alpha > 0.0
   _publish(o,sk,side,actual)
   _natural[side] = PackedVector3Array([_base[side],_tip[side]])
  else:
   _publish_pending(o,sk,side)
  _draw_metadata[side] = {"phase":"ready" if t >= EQUIP_DURATION else ("settle" if _equip_owned[side] else "prepare_empty_hand"),"owner":"hand" if _equip_owned[side] else "unequipped","visible":visual.visible,"new_grip_ownership_edge":not was_owned and _equip_owned[side],"presentation_alpha":alpha,"presentation":"climb_restore" if _temporarily_hidden[side] or float(_restore_started[side])>=0.0 else "new_inventory_item","palm_at_hilt":contact and _equip_owned[side],"palm_error_m":error,"axis_error_rad":axis,"fingers_closed":closed >= 1.0,"grasp_aligned":contact and _equip_owned[side]}
  if side == "r":
   o.grip_center_right = actual.origin
   o.grip_error_right = error if _equip_owned[side] else 1.0
  else:
   o.grip_center_left = actual.origin
   o.grip_error_left = error if _equip_owned[side] else 1.0
  finished = finished and contact and _equip_owned[side] and alpha >= 1.0
 _equip_clock = minf(EQUIP_DURATION,_equip_clock+_dt)
 _transfer = clampf(t/EQUIP_DURATION,0.0,1.0)
 if t >= EQUIP_DURATION and finished:
  _mode = "combat"
  _transfer = 1.0
  _acquired = true
  o.carry_mode = "combat"
 o._carry_t = _transfer
 o._transition = _transfer
 o._carry_previous = o.carry_mode
 o._have_pose = true
 _have_pose = true
 _last_root = _root_position(o,sk)

func _held_protected(o, sk: Skeleton3D, returning: bool) -> void:
 # Dual-only safety carry: each sword remains owned by its actual hand.
 # The unchanged controller and lower body execute their original action.
 # Record the actual latest protected route, including mid-action changes.
 # Only AIR/jump returns use the correction; accepted slide/roll returns
 # retain their exact original algorithm.
 if not returning:
  _held_return_from_air = str(o.animator.get("anim_state")) in ["jump","air"]
 var mode := "held_return" if returning else "protected_hand"
 if _mode != mode:
  _held_pending_roll = not returning and str(o.animator.get("anim_state")) == "roll" and (_equip_owned.r != _equip_owned.l)
  if not returning and str(o.animator.get("anim_state")) in ["roll","slide","slide_exit"]:
   _held_anatomical_route = true
  _held_route_time = 0.0
  _held_route_from = _last.duplicate()
  _empty_protected_from = _empty_arm_last.duplicate(true)
  _held_palm_memory = _last.duplicate()
  _held_bend_world.clear()
  for side in ["r","l"]:
   _held_bend_world[side] = _chest_frame(sk).basis * (o._arm_bend_memory.get(side,Vector3.ZERO) as Vector3)
  _mode = mode
 _draw_evaluation_time = _held_route_time
 var duration := 0.40 if returning else 0.14
 var blend := smoothstep(0.0,duration,_held_route_time)
 var frame := _standing_frame(sk)
 var floor_local := sk.global_transform.affine_inverse() * _root_position(o,sk)
 o.carry_mode = "hand"
 o.source_clip = "Dual_Held_Protected_Return" if returning else "Dual_Held_Protected"
 o.source_time = _held_route_time
 o._using_source = true
 o._source_poles.clear()
 o._support_grip_weight = 0.0
 o._draw_left_active = false
 var aligned := true
 for side in ["r","l"]:
  if not _protected_owned[side]:
   _publish_pending(o,sk,side)
   continue
  var sign_side := -1.0 if side == "r" else 1.0
  var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_"+side)).origin
  var target := _lane_pose(sk,side,Vector3(0.37,-0.03,0.24),Vector3(1.0,0.0,0.0))
  var blade := Vector3(sign_side,0,0)
  var palm := Vector3(0,0.15,1).normalized()
  target.basis = Basis(palm,blade,palm.cross(blade))
  if returning:
   target = _lane_pose(sk,side,Vector3(0.22,-0.15,0.34),Vector3(0.75,0.30,0.55))
  target.origin = shoulder + frame * (target.origin-shoulder)
  target.basis = frame * target.basis
  if not returning: target.origin.y = maxf(target.origin.y,floor_local.y+0.30)
  target = _fit_reach(o,sk,side,target)
  target = (_held_route_from[side] as Transform3D).interpolate_with(target,blend)
  if not returning:
   target.origin += frame * Vector3(sign_side*0.12,0.0,0.04) * sin(blend*PI)
   # Actual pommel/thigh triangle separation requires 14.84 mm outward
   # at inversion; 20 mm leaves a small margin within the measured reach.
   if side == "r" and str(o.animator.get("anim_state")) == "roll":
    target.origin += frame * Vector3(-0.020,0.0,0.0) * blend
   target = _fit_reach(o,sk,side,target)
  o._source_poles[side] = shoulder + frame * Vector3(sign_side*0.30,-0.10,-0.10)
  var visual: Node3D = o.weapon if side == "r" else o.off_weapon
  if not returning:
   var previous: Transform3D = _held_palm_memory[side]
   var transported := Basis(Quaternion(previous.basis.y,target.basis.y)) * previous.basis.x
   target.basis = Basis(transported,target.basis.y,transported.cross(target.basis.y))
  o._arm_bend_memory[side] = _chest_frame(sk).basis.inverse() * (_held_bend_world[side] as Vector3)
  visual.transform = target
  o._pose_grip(sk,side,target.origin,target.basis)
  if returning and _held_return_from_air:
   # A bounded orientation arc corrects the transient only. Both endpoint
   # bases stay the authored held/guard poses; the hilt is not translated.
   target = _coordinate_passive_wrist(o,sk,side,target,frame,sin(blend*PI))
   visual.transform = target
   o._pose_grip(sk,side,target.origin,target.basis)
  if not returning:
   var wrist := sk.get_bone_global_pose(sk.find_bone("hand_"+side)).origin
   var elbow := sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
   if _held_anatomical_route:
    # A sword's shaft crosses the fist: it must not point along the
    # forearm. Coordinate its horizontal yaw with the fitted forearm,
    # keeping the hilt's existing outside lane and floor height.
    var forearm := (wrist-elbow).normalized()
    var horizontal_blade := Vector3(forearm.z,0.0,-forearm.x).normalized()
    if horizontal_blade.dot(frame * Vector3(sign_side,0,0)) < 0.0:
     horizontal_blade = -horizontal_blade
    if horizontal_blade.length_squared() > 0.1:
     var anatomical := Basis(forearm,horizontal_blade,forearm.cross(horizontal_blade)).orthonormalized()
     target.basis = target.basis.slerp(anatomical,blend)
     if _held_pending_roll:
      # The outward horizontal branch can reverse when a newly held
      # forearm crosses its sign plane. A displayed sword must traverse
      # that half-turn, not inherit the branch's instantaneous sign jump.
      # Reuse the 140 ms entry timescale and the actual previous grip.
      var previous_basis := (_held_palm_memory[side] as Transform3D).basis
      var delta_q := previous_basis.get_rotation_quaternion().inverse() * target.basis.get_rotation_quaternion()
      var angle := 2.0 * atan2(Vector3(delta_q.x,delta_q.y,delta_q.z).length(),absf(delta_q.w))
      target.basis = previous_basis.slerp(target.basis,minf(1.0,(PI*_dt/duration)/maxf(angle,0.000001)))
     target = _fit_reach(o,sk,side,target)
     visual.transform = target
     o._pose_grip(sk,side,target.origin,target.basis)
   else:
    var desired_palm := (wrist-elbow).slide(target.basis.y).normalized()
    if desired_palm.length_squared() > 0.1:
     var angle := target.basis.x.signed_angle_to(desired_palm,target.basis.y)
     target.basis = Basis(target.basis.y,clampf(angle,-8.0*_dt,8.0*_dt)) * target.basis
     visual.transform = target
     o._pose_grip(sk,side,target.origin,target.basis)
  var actual: Transform3D = o._pose_from_source_hand(sk,side)
  _held_palm_memory[side] = actual
  var elbow_now := sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
  var wrist_now := sk.get_bone_global_pose(sk.find_bone("hand_"+side)).origin
  _held_bend_world[side] = (elbow_now-shoulder).slide((wrist_now-shoulder).normalized()).normalized()
  # Publish from the actual fitted hand, never a detached unreachable target.
  var axis_error := actual.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())
  var error := actual.origin.distance_to(target.origin)
  aligned = aligned and error < 0.003 and axis_error < 0.001
  _draw_metadata[side] = {"phase":mode,"owner":"hand","palm_at_hilt":true,"palm_error_m":0.0,"axis_error_rad":0.0,"fingers_closed":true,"grasp_aligned":true}
  _publish(o,sk,side,actual)
  _natural[side] = PackedVector3Array([_base[side],_tip[side]])
  if side == "r":
   o.grip_center_right = actual.origin
   o.grip_error_right = 0.0
  else:
   o.grip_center_left = actual.origin
   o.grip_error_left = 0.0
 _held_route_time += _dt
 _transfer = blend
 if returning and blend >= 1.0 and aligned:
  _held_return_from_air = false
  if _held_anatomical_route:
   # Keep the actually fitted elbow as the next combat solve's history.
   # Discard only this route's world-space transport caches, not a stale
   # pre-roll elbow branch that could perturb the return to locomotion.
   _held_anatomical_route = false
   _held_bend_world.clear()
   _held_palm_memory.clear()
  _mode = "combat"
  o.carry_mode = "combat"
  _acquired = true
 o._carry_t = blend
 o._transition = blend
 o._carry_previous = o.carry_mode
 o._have_pose = true
 _have_pose = true
 _last_root = _root_position(o,sk)

func _clear_presentation_materials() -> void:
 # Equipment reset/cancellation is outside an active display transition.
 # Restore surviving meshes before releasing references to retired visuals.
 for entries in _presentation_materials.values():
  for entry in entries:
   if is_instance_valid(entry.mesh): entry.mesh.material_override = entry.original
 _presentation_materials.clear()

func _set_presentation_alpha(visual: Node3D, alpha: float) -> void:
 # Explicit inventory presentation, not a physical mount or shortened sword.
 # Every partially displayed mesh keeps its full original geometry.
 var key := visual.get_instance_id()
 if not _presentation_materials.has(key):
  var entries := []
  for mesh in visual.find_children("*","MeshInstance3D",true,false):
   var original: Material = mesh.material_override
   if original is StandardMaterial3D:
    var faded: StandardMaterial3D = original.duplicate()
    faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    entries.append({"mesh":mesh,"original":original,"faded":faded,"color":original.albedo_color})
  _presentation_materials[key] = entries
 for entry in _presentation_materials[key]:
  if not is_instance_valid(entry.mesh): continue
  if alpha >= 1.0:
   entry.mesh.material_override = entry.original
  else:
   var color: Color = entry.color
   color.a *= alpha
   entry.faded.albedo_color = color
   entry.mesh.material_override = entry.faded

func _climb_presentation(o, sk: Skeleton3D) -> void:
 if _mode != "climb_display":
  _climb_clock = 0.0
  _climb_from.clear()
  _climb_arm_from.clear()
  _climb_release_elbow.clear()
  _climb_source_q.clear()
  _climb_display_owned = _equip_owned.duplicate()
  var inverse := _chest_frame(sk).affine_inverse()
  for side in ["r","l"]:
   if _equip_owned[side]: _climb_from[side] = inverse * (_last[side] as Transform3D)
  _mode = "climb_display"
 _draw_evaluation_time = _climb_clock
 var chest := _chest_frame(sk)
 var inverse := chest.affine_inverse()
 var alpha := 1.0-smoothstep(0.0,CLIMB_HIDE_TIME,_climb_clock)
 var hand_blend := smoothstep(0.0,CLIMB_HIDE_TIME+CLIMB_HAND_RELEASE_TIME,_climb_clock)
 o.carry_mode = "hand"
 o.source_clip = "Dual_Climb_Inventory_Presentation"
 o.source_time = _climb_clock
 o._using_source = true
 o._source_poles.clear()
 o._support_grip_weight = 0.0
 o._draw_left_active = false
 for side in ["r","l"]:
  var visual: Node3D = o.weapon if side == "r" else o.off_weapon
  if _climb_display_owned[side] and hand_blend < 1.0:
   # Begin the actual hand transition immediately, including all displayed
   # fade frames. The rigid sword follows the real closed hand until hidden.
   # This uses the full 250 ms before native support, not a delayed catch-up.
   var source: Transform3D = inverse * o._pose_from_source_hand(sk,side)
   var start: Transform3D = _climb_from[side]
   var from_q := start.basis.get_rotation_quaternion()
   var source_q := source.basis.get_rotation_quaternion()
   var previous_q: Quaternion = _climb_source_q.get(side,from_q)
   if source_q.dot(previous_q) < 0.0: source_q = -source_q
   _climb_source_q[side] = source_q
   var target := chest * Transform3D(Basis(from_q.slerpni(source_q,hand_blend)),start.origin.lerp(source.origin,hand_blend))
   var source_elbow := inverse * sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
   var shoulder := sk.get_bone_global_pose(sk.find_bone("upperarm_"+side)).origin
   var sign_side := -1.0 if side == "r" else 1.0
   o._source_poles[side] = chest * (_climb_release_elbow[side] as Vector3).lerp(source_elbow,hand_blend) if _climb_release_elbow.has(side) else shoulder + chest.basis * Vector3(sign_side*0.35,-0.1,0.05)
   var source_fingers := {}
   for finger in ["thumb","index","middle","ring","pinky"]:
    for joint in 3:
     var bone := sk.find_bone(finger+"_%02d_"%(joint+1)+side)
     source_fingers[bone] = sk.get_bone_pose(bone)
   visual.transform = target
   o._pose_grip(sk,side,target.origin,target.basis)
   if not _climb_release_elbow.has(side):
    _climb_release_elbow[side] = inverse * sk.get_bone_global_pose(sk.find_bone("lowerarm_"+side)).origin
    _capture_empty_arm(sk,side)
    _climb_arm_from[side] = _empty_arm_last[side].duplicate(true)
   if alpha <= 0.0:
    var release := smoothstep(0.0,CLIMB_HAND_RELEASE_TIME,_climb_clock-CLIMB_HIDE_TIME)
    for bone in source_fingers:
     var finger_start: Transform3D = _climb_arm_from[side][bone]
     sk.set_bone_pose(bone,finger_start.interpolate_with(source_fingers[bone],release))
  if _climb_display_owned[side] and alpha > 0.0:
   var actual: Transform3D = o._pose_from_source_hand(sk,side)
   _publish(o,sk,side,actual)
   _natural[side] = PackedVector3Array([_base[side],_tip[side]])
   visual.visible = true
   _set_presentation_alpha(visual,alpha)
   _draw_metadata[side] = {"phase":"climb_display_retract","owner":"hand","presentation":"temporary_climb_hide","inventory_retained":true,"presentation_alpha":alpha,"visible":true,"palm_at_hilt":true,"palm_error_m":0.0,"axis_error_rad":0.0,"fingers_closed":true,"grasp_aligned":true}
  else:
   if _climb_display_owned[side]:
    _temporarily_hidden[side] = true
    _equip_owned[side] = false
   _publish_pending(o,sk,side)
   _set_presentation_alpha(visual,0.0)
  if side == "r":
   o.grip_center_right = o._pose_from_source_hand(sk,side).origin
   o.grip_error_right = 0.0 if visual.visible else 1.0
  else:
   o.grip_center_left = o._pose_from_source_hand(sk,side).origin
   o.grip_error_left = 0.0 if visual.visible else 1.0
 _climb_clock += _dt
 _acquired = false
 _have_pose = true
 o._have_pose = true
 o._carry_t = 0.0
 o._transition = 0.0
 o._carry_previous = "hand"
 _last_root = _root_position(o,sk)

func apply_cancelled_equipment(_o, _sk: Skeleton3D) -> void:
 # No body pose is cached or replaced. Ordinary singlehand/unarmed output
 # is untouched; a cancelled display transition restores its materials.
 _acquired = false
 _clear_presentation_materials()

func _root_position(o, sk: Skeleton3D) -> Vector3:
 return o.animator._pc.global_position if is_instance_valid(o.animator) and is_instance_valid(o.animator.get("_pc")) else sk.global_position

func _publish(o, sk: Skeleton3D, side: String, pose: Transform3D) -> void:
 var visual: Node3D = o.weapon if side == "r" else o.off_weapon
 visual.transform = pose
 _last[side] = pose
 _last_world[side] = sk.global_transform * pose
 _tip[side] = sk.global_transform * (pose * visual.get_node("Tip").position)
 _base[side] = sk.global_transform * (pose * visual.get_node("Base").position)
 if side == "r":
  o._last_pose = pose
  o._tip = _tip[side]
  o._base = _base[side]
  o._natural_base = _base[side]
  o._natural_tip = _tip[side]
