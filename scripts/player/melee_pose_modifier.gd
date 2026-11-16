class_name MeleePoseModifier
extends SkeletonModifier3D
## CC0 sampled upper-body melee plus rigid grip correction. Runs after traversal/push IK; lower-body
## animation/foot placement and bone-bound armor remain untouched.
## The weapon transform is authored first, then both wrists are solved to its
## rigid grip markers. Shaft positions are never inferred from two noisy arms.

const Visual = preload("res://scripts/game/melee_visual.gd")
const Carry = preload("res://scripts/player/weapon_carry_pose.gd")
const ArmClearance = preload("res://scripts/player/melee_arm_clearance.gd")
const AttackTiming = preload("res://scripts/player/melee_attack_timing.gd")
const GripAnatomy = preload("res://scripts/player/melee_grip_anatomy.gd")
const TechniquePath = preload("res://scripts/player/melee_technique_path.gd")
const DualSwordPose = preload("res://scripts/player/melee_dual_sword_pose.gd")
var inspection_progress := -1.0
var inspection_hand := "main"
var kind := ""
var two_handed := false
var dual_wield := false
var attack_hand := "r"
var combo_from_index := 0
var off_weapon: Node3D
var _dual_pose = DualSwordPose.new()
var has_shield := false
var combo_index := 0
var combo_chained := false
var combo_from_progress := 0.0
var phase := "idle"
var progress := 0.0
var combat_enabled := false
var animator:Node
var equipment_visible:=false
var carry_mode := "combat"
var _carry_previous := "combat"
var _carry_t := 1.0
var _carry_from := Transform3D.IDENTITY
var _carry_shield_from := Transform3D.IDENTITY
var _carry_mesh_bounds := {}
var carry_floor_correction := Vector3.ZERO
var carry_shield_floor_correction := Vector3.ZERO
var carry_off_floor_correction := Vector3.ZERO
var _carry_last_world := Transform3D.IDENTITY
var _carry_last_root := Vector3.ZERO
var _carry_last_valid := false
## Core may set this on a confirmed nearby world obstacle. Presentation only.
var blocked_pose := false
var _obstruction_blend := 0.0
var weapon: Node3D
var shield_visual: Node3D
var grip_error_right := 0.0
var grip_error_left := 0.0
var reach_error := 0.0
var grip_center_right := Vector3.ZERO
var grip_center_left := Vector3.ZERO
var _bones := {}
var _weapon_kind := ""
var _tip := Vector3.ZERO
var _base := Vector3.ZERO
var _natural_base := Vector3.ZERO
var _natural_tip := Vector3.ZERO
var _last_pose := Transform3D.IDENTITY
var _phase_old := ""
var _blend_pose := Transform3D.IDENTITY
var _transition := 1.0
var _have_pose := false
var _shield_raise := 0.0
var _grip_mode_old := false
const MOTION_LIBRARY: AnimationLibrary = preload("res://assets/animations/melee_cc0.res")
const KAYKIT_LIBRARY: AnimationLibrary = preload("res://assets/animations/kaykit_melee_cc0.res")
var _motion_clock := 0.0
var source_clip := ""
var source_time := 0.0
var _using_source := false
var _source_poles := {}
var _arm_bend_memory := {}
var _empty_hand_rotations := {}
var _block_motion_weight := 0.0
var _support_grip_weight := 1.0
var _draw_left_start := Transform3D.IDENTITY
var _draw_left_local := Transform3D.IDENTITY
var _draw_left_clavicle := Quaternion.IDENTITY
var _draw_left_active := false


func set_combat_state(new_kind: String, new_two_handed: bool, new_shield: bool, new_phase: String, new_progress: float, enabled: bool, keep_gear_visible:bool=false, new_combo_index:int=0, new_combo_chained:bool=false, new_combo_from_progress:float=0.0, new_dual_wield:bool=false, new_attack_hand:String="r", new_combo_from_index:int=0) -> void:
	var entering_dual := false
	var retained_dual := {}
	if entering_dual and kind == "sword" and _have_pose and is_instance_valid(weapon) and weapon.visible:
		retained_dual.r = weapon.transform
	kind = new_kind
	combo_index = new_combo_index
	combo_chained = new_combo_chained
	combo_from_progress = new_combo_from_progress
	# The retired shared-hilt mode cannot be re-enabled by an old caller.
	two_handed = false
	if false: _dual_pose.reset()
	dual_wield = false
	attack_hand = "l" if dual_wield and new_attack_hand == "l" else "r"
	combo_from_index = new_combo_from_index
	has_shield = new_shield and not dual_wield
	phase = "attack" if new_phase in ["active","strike"] else new_phase
	progress = clampf(new_progress,0.0,1.0)
	combat_enabled = enabled and (kind in ["sword","axe","spear"] or has_shield)
	equipment_visible=(enabled or keep_gear_visible) and (kind!="" or has_shield)
	_sync_visuals()
	if entering_dual: _dual_pose.begin_equipment(retained_dual)
	if weapon: weapon.visible = equipment_visible and kind != "" and (not dual_wield or _dual_pose.allows_equipment_visual("r"))
	if shield_visual: shield_visual.visible = equipment_visible and has_shield
	if off_weapon: off_weapon.visible = equipment_visible and dual_wield and _dual_pose.allows_equipment_visual("l")

func is_dual_combat_ready() -> bool:
	# Check live protection as well as the last rendered contact. A stale
	# singlehand/combat report must never authorize the first dual draw frame.
	if not dual_wield or not combat_enabled or not equipment_visible or _passive_mode()!="":return false
	if is_instance_valid(animator) and str(animator.get("anim_state")) in ["jump","air","roll","slide","slide_exit","vault","mantle"]:return false
	return _dual_pose.is_acquired()

func get_weapon_tip_world(side: String = "") -> Vector3:
	if dual_wield: return _dual_pose.tip_world(attack_hand if side == "" else side)
	return _tip

func get_weapon_base_world(side: String = "") -> Vector3:
	if dual_wield: return _dual_pose.base_world(attack_hand if side == "" else side)
	return _base

func get_clearance_segment_world() -> PackedVector3Array:
	if dual_wield: return _dual_pose.segment_world(attack_hand)
	return PackedVector3Array([_natural_base,_natural_tip])

func get_clearance_segments_world() -> Array[PackedVector3Array]:
	if dual_wield: return [_dual_pose.segment_world("r"), _dual_pose.segment_world("l")]
	return [get_clearance_segment_world()]

func get_debug_state() -> Dictionary:
	return {"kind":kind,"dual_wield":dual_wield,"attack_hand":attack_hand,"off_weapon_visible":is_instance_valid(off_weapon) and off_weapon.visible,"two_handed":two_handed,"shield":has_shield,"phase":phase,"enabled":combat_enabled,"right_grip_error_m":grip_error_right,"left_grip_error_m":grip_error_left,"reach_clamp_m":reach_error,"right_grip":grip_center_right,"left_grip":grip_center_left,"support_grip_weight":_support_grip_weight,"source_clip":source_clip,"source_time":source_time,"carry_mode":carry_mode,"equipment_visible":equipment_visible,"weapon_visible":is_instance_valid(weapon) and weapon.visible}

func _sync_visuals() -> void:
	var sk := get_skeleton()
	if not sk: return
	if _weapon_kind != kind:
		if is_instance_valid(weapon): weapon.queue_free()
		weapon = null
		_weapon_kind = kind
		_arm_bend_memory.clear()
		if kind in ["sword","axe","spear"]:
			weapon = Visual.build(kind)
			sk.add_child(weapon)
		_have_pose = false
		_transition = 1.0
		_blend_pose = Transform3D.IDENTITY
		_phase_old = ""
	if dual_wield and not is_instance_valid(off_weapon):
		off_weapon = Visual.build("sword")
		off_weapon.name = "ARC_Sword_Left"
		sk.add_child(off_weapon)
		_dual_pose.reset()
	if is_instance_valid(off_weapon): off_weapon.visible = equipment_visible and dual_wield and _dual_pose.allows_equipment_visual("l")
	if has_shield and not is_instance_valid(shield_visual):
		shield_visual = Visual.build("shield")
		sk.add_child(shield_visual)

func _bone(name: String) -> int:
	if not _bones.has(name): _bones[name] = get_skeleton().find_bone(name)
	return int(_bones[name])

func _process_modification() -> void:
	var sk := get_skeleton()
	if not sk:return
	_sync_visuals()
	if not dual_wield or not equipment_visible: _dual_pose.apply_cancelled_equipment(self,sk)
	if not equipment_visible:return
	if dual_wield:
		_dual_pose.apply(self, sk)
		return
	var passive_mode:=_passive_mode()
	if passive_mode!="":
		_arm_bend_memory.clear()
		_apply_passive_carry(sk,passive_mode)
		return
	if not combat_enabled:return
	if carry_mode=="stowed" or (carry_mode=="hand" and _carry_t<1.0):
		_apply_passive_carry(sk,"hand")
		return
	if carry_mode!="combat":
		# Capture the real free hand once. The full-body combat layer starts
		# blending its arms on subsequent frames; sampling that as a fresh
		# draw origin would drag the reaching hand back through the abdomen.
		var chest_bone:=_bone("spine_03")
		var chest_motion:=sk.get_bone_global_pose(chest_bone)*sk.get_bone_global_rest(chest_bone).affine_inverse()
		_draw_left_local=chest_motion.affine_inverse()*sk.get_bone_global_pose(_bone("hand_l"))
		_draw_left_clavicle=sk.get_bone_pose_rotation(_bone("clavicle_l"))
		_carry_previous=carry_mode
		_blend_pose=_last_pose
		_transition=0.0
		_have_pose=true
		_phase_old=phase
		_grip_mode_old=two_handed
		_carry_shield_from=shield_visual.transform if is_instance_valid(shield_visual) else Transform3D.IDENTITY
	carry_mode="combat"
	reach_error = 0.0
	_support_grip_weight = 1.0
	_motion_clock += get_process_delta_time()
	_block_motion_weight = move_toward(_block_motion_weight,1.0 if phase=="block" else 0.0,get_process_delta_time()/0.40)
	# Keep the support hand on its real locomotion pose until the weapon
	# reaches the front draw lane, then close it onto the hilt. A two-hand
	# grip is not physically present while the weapon is still at the hip.
	var draw_left_rotations:={}
	_draw_left_active=_carry_previous!="combat" and two_handed
	if _draw_left_active:
		var chest_bone:=_bone("spine_03")
		var chest_motion:=sk.get_bone_global_pose(chest_bone)*sk.get_bone_global_rest(chest_bone).affine_inverse()
		_draw_left_start=chest_motion*_draw_left_local
		draw_left_rotations["clavicle_l"]=_draw_left_clavicle
	_empty_hand_rotations.clear()
	if not two_handed and not has_shield and phase in ["idle","stagger"]:
		for name in ["clavicle_l","upperarm_l","lowerarm_l","hand_l"]:
			_empty_hand_rotations[name] = sk.get_bone_pose_rotation(_bone(name))
	_using_source = _apply_source_motion(sk)
	if (not _using_source or kind=="spear") and not _body_owns_strike():
		var twist := lerpf(-0.20,0.45,progress)+sin(progress*PI)*0.30 if phase == "attack" else (-0.20*progress if phase=="windup" else (0.45*(1.0-progress) if phase=="recovery" else 0.0))
		if kind == "spear": twist *= 0.45
		for name in ["spine_02","spine_03"]:
			_rotate_global(sk,_bone(name),Quaternion(Vector3.UP,twist*0.5))
	var source_weapon_pose:=_pose_from_source_hand(sk)
	if two_handed:
		# Protract both shoulder girdles for a held two-hand guard. A fixed
		# T-pose shoulder plus hand-only pushes exhausts reach and makes the
		# elbows fold through the chest. Bone lengths are unchanged.
		var chest_bone:=_bone("spine_03")
		var chest_frame:Basis=(sk.get_bone_global_pose(chest_bone).basis*sk.get_bone_global_rest(chest_bone).basis.inverse()).orthonormalized()
		var reach_weight:=smoothstep(0.0,0.75,progress) if phase=="windup" else (1.0-smoothstep(0.15,1.0,progress) if phase=="recovery" else (1.0 if phase=="attack" else 0.25))
		var advance:=chest_frame*Vector3(0,0,lerpf(0.090,0.115,reach_weight))
		for side in ["r","l"]:
			var clavicle:=_bone("clavicle_"+side)
			var shoulder:=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin
			var root:=sk.get_bone_global_pose(clavicle).origin
			var target:=shoulder+advance
			_rotate_global(sk,clavicle,Quaternion((shoulder-root).normalized(),(target-root).normalized()))
		source_weapon_pose.origin+=advance
	_source_poles.clear()
	for side in ["r","l"]:
		_source_poles[side] = sk.get_bone_global_pose(_bone("lowerarm_"+side)).origin
	# Preserve animated pelvis/crouch/breath height; author in character-facing
	# skeleton coordinates with shoulder-height translation, not world space.
	var shoulder_y := (sk.get_bone_global_pose(_bone("upperarm_r")).origin.y + sk.get_bone_global_pose(_bone("upperarm_l")).origin.y)*0.5
	var shoulder_center:=(sk.get_bone_global_pose(_bone("upperarm_r")).origin+sk.get_bone_global_pose(_bone("upperarm_l")).origin)*0.5
	var offset := Vector3(shoulder_center.x,shoulder_y-1.4555,shoulder_center.z+0.0654)
	var pose := _weapon_pose()
	if _using_source and kind!="spear" and (not two_handed or phase!="block"): pose = source_weapon_pose
	if two_handed:
		# The body supplies the shoulder motion. Do not rotate an already
		# actor-authored cut by the chest again: that reverses its target plane.
		pose = _weapon_pose()
		pose.origin += offset

	# UAL's original wrist roll gives this mesh a glancing cut. Pronation
	# aligns the real +X edge with tangential stroke velocity; carry stays
	# neutral. The same rigid frame drives the anatomical palm correction.
	if not two_handed and kind in ["sword","axe"] and phase in ["windup","attack","recovery"]:
		var cut_roll:=smoothstep(0.0,0.80,progress) if phase=="windup" else (1.0-smoothstep(0.0,1.0,progress) if phase=="recovery" else 1.0)
		# The original descending cut and the authored reverse cut have
		# different wrist pronation. Measured source blade tangents require
		# about -10 degrees for B, not the first cut's 47-degree correction.
		var cut_angle:=deg_to_rad(-10.0 if combo_index==1 else 47.0)*cut_roll
		if combo_chained and phase=="windup":
			var previous_angle:=deg_to_rad(47.0 if combo_index==1 else -10.0)*(1.0-smoothstep(0.0,1.0,combo_from_progress))
			cut_angle=lerpf(previous_angle,cut_angle,get_one_hand_chain_blend(progress))
		pose.basis=pose.basis*Basis(Vector3.UP,cut_angle)
	if kind=="sword" and not two_handed and phase=="recovery":pose.origin.x-=sin(progress*PI)*0.08
	if two_handed and phase=="recovery" and not _using_source: pose.origin.z+=sin(progress*PI)*0.06
	# Deep crouch puts the head level with the shoulders. Carry the long
	# two-hand sword hilt below the chin rather than drawing it through it.
	if kind=="sword" and two_handed and not _using_source:
		pose.origin.y-=clampf((1.27-shoulder_y)/0.35,0.0,1.0)*0.17
	if weapon:
		var natural:=pose
		if not two_handed and (not _using_source or kind=="spear"): natural.origin+=offset
		natural=_fit_weapon_pose(sk,natural)
		_natural_base=sk.global_transform*(natural*(weapon.get_node("Base") as Marker3D).position)
		_natural_tip=sk.global_transform*(natural*(weapon.get_node("Tip") as Marker3D).position)
	_obstruction_blend=move_toward(_obstruction_blend,1.0 if blocked_pose and phase in ["idle","block"] else 0.0,get_process_delta_time()/0.14)
	if _obstruction_blend>0.0:
		var compact:=_pose(Vector3(-0.34,1.29,0.12),Vector3(-0.08,0.996,0.035))
		if kind=="spear": compact=TechniquePath.frame(Vector3(-0.42,1.29,0.30),Vector3(0.05,0.93,0.36),Vector3.UP)
		if two_handed:
			compact=_pose(Vector3(-0.04,1.43,0.24),Vector3(-0.35,0.936,0.03))
			if kind=="sword": compact.origin.y-=clampf((1.27-shoulder_y)/0.35,0.0,1.0)*0.17
		if two_handed and _using_source:
			var torso_bone:=_bone("spine_03")
			compact=_grip_body_frame(sk,torso_bone)*compact
		pose=pose.interpolate_with(compact,smoothstep(0.0,1.0,_obstruction_blend))
	if not two_handed and (not _using_source or kind=="spear"): pose.origin += offset
	# Smooth state changes, but never filter the hit-synced attack segment.
	if (_phase_old != phase or _grip_mode_old != two_handed) and _have_pose and _carry_previous=="combat":
		_blend_pose = _last_pose
		_transition = 0.0
		_phase_old = phase
	if _carry_previous!="combat":
		# Draw along an external arc instead of cutting a diagonal through
		# the chest. Fit only the leading hand until support acquisition.
		_transition=minf(_transition+get_process_delta_time()/0.42,1.0)
		var draw_t:=smoothstep(0.0,1.0,_transition)
		pose=_blend_pose.interpolate_with(pose,draw_t)
		var chest_bone:=_bone("spine_03")
		var chest_basis:Basis=(sk.get_bone_global_pose(chest_bone).basis*sk.get_bone_global_rest(chest_bone).basis.inverse()).orthonormalized()
		pose.origin+=chest_basis*Vector3(0,0,0.18*sin(draw_t*PI))
		pose=_fit_weapon_pose(sk,pose,_transition>=0.70)
	elif kind=="spear" and phase=="windup" and _have_pose:
		# Keep the held grip continuous when attacking from a raised guard or
		# interrupted inspection; the thrust endpoint is still hit-clock exact.
		pose=_blend_pose.interpolate_with(pose,smoothstep(0.0,0.65,progress))
		pose=_fit_weapon_pose(sk,pose)
	elif _have_pose and phase in ["idle","block"]:
		_transition = minf(_transition + get_process_delta_time()*3.5,1.0)
		pose = _blend_pose.interpolate_with(pose,smoothstep(0.0,1.0,_transition))
		pose = _fit_weapon_pose(sk, pose)
	else:
		pose = _fit_weapon_pose(sk, pose)
	if inspection_progress>=0.0 and inspection_hand=="main":
		pose=_fit_weapon_pose(sk,_inspection_pose(pose,offset,false))
	_last_pose = pose
	_phase_old = phase
	_grip_mode_old = two_handed
	_have_pose = true
	if weapon:
		weapon.transform = pose
		if not draw_left_rotations.is_empty():
			_support_grip_weight=smoothstep(0.10,0.85,_transition)
			var clavicle:=_bone("clavicle_l")
			sk.set_bone_pose_rotation(clavicle,(draw_left_rotations["clavicle_l"] as Quaternion).slerp(sk.get_bone_pose_rotation(clavicle),smoothstep(0.0,0.60,_transition)))
		grip_center_right = pose.origin
		_pose_grip(sk,"r",pose.origin,pose.basis)
		if two_handed:
			grip_center_left = pose * Vector3(0,Visual.left_grip(kind),0)
			_pose_grip(sk,"l",grip_center_left,pose.basis)
			# Reconcile the two elbow orbits once both true wrists are known.
			_pose_grip(sk,"r",pose.origin,pose.basis)
			_pose_grip(sk,"l",grip_center_left,pose.basis)
		# Empty off-hand is never constrained to a fixed grip: its locomotion
		# tracks continue untouched. During a strike the CC0 counterbalance
		# motion is sampled, then blended back during recovery.
		var tip := weapon.get_node("Tip") as Marker3D
		var base := weapon.get_node("Base") as Marker3D
		_tip = sk.global_transform * (pose * tip.position)
		_base = sk.global_transform * (pose * base.position)
	if has_shield and shield_visual:
		var shield_pos := Vector3(0.30,1.26,0.22)+offset
		var shield_axis := Vector3.UP
		var shield_face := Vector3(0.35,0,1).normalized()
		_shield_raise=move_toward(_shield_raise,1.0 if phase=="block" else 0.0,get_process_delta_time()/0.14)
		var raise_blend:=smoothstep(0.0,1.0,_shield_raise)
		shield_pos=shield_pos.lerp(Vector3(0.12,1.39,0.37)+offset,raise_blend)
		shield_face=shield_face.slerp(Vector3(0,0,1),raise_blend)
		if kind=="spear":
			# Follow the left shoulder AND chest orientation during gait. A
			# fixed actor-facing shield can trap the wrist behind the elbow
			# while the jogging chest counter-rotates under it.
			var chest_bone:=_bone("spine_03")
			var chest_frame:Basis=(sk.get_bone_global_pose(chest_bone).basis*sk.get_bone_global_rest(chest_bone).basis.inverse()).orthonormalized()
			var relative:=Vector3(0.12,-0.1955,0.3454).lerp(Vector3(-0.06,-0.0655,0.4954),raise_blend)
			shield_pos=sk.get_bone_global_pose(_bone("upperarm_l")).origin+chest_frame*relative
			shield_axis=chest_frame*shield_axis
			shield_face=chest_frame*shield_face
		var sb := _basis(shield_axis,shield_face)
		var shield_pose:=Transform3D(sb,shield_pos)
		if _transition<1.0 and _carry_previous!="combat":
			shield_pose=_carry_shield_from.interpolate_with(shield_pose,smoothstep(0.0,1.0,_transition))
		if inspection_progress>=0.0 and inspection_hand=="off":
			shield_pose=_inspection_pose(shield_pose,offset,true)
		shield_visual.transform=shield_pose
		grip_center_left=shield_pose.origin
		_pose_grip(sk,"l",shield_pose.origin,shield_pose.basis)
	if _transition>=1.0:_carry_previous="combat"

func _inspection_pose(rest:Transform3D,offset:Vector3,is_shield:bool) -> Transform3D:
	# Lift, turn both faces through the light, then return. This is a purely
	# presentational one-hand gesture: existing rigid grip IK remains owner.
	var p:=clampf(inspection_progress,0.0,1.0)
	var weight:=smoothstep(0.0,0.22,p)*(1.0-smoothstep(0.76,1.0,p))
	var turn:=sin(smoothstep(0.20,0.78,p)*TAU-PI*0.5)*0.60
	var center:=Vector3(0.30,1.43,0.42) if is_shield else Vector3(-0.31,1.43,0.40)
	var axis:=Vector3(0.10,0.97,0.12) if is_shield else Vector3(-0.30,0.94,0.17)
	# Long spear stays upright outside the torso rather than sweeping a shaft
	# through the head. Sword/axe use the same anatomical right-hand grip.
	if kind=="spear" and not is_shield:
		center=Vector3(-0.42,1.29,0.34)
		axis=Vector3(-0.12,0.92,0.38)
	var target:=_pose(center+offset,axis)
	if kind=="spear" and not is_shield:
		target=TechniquePath.frame(center+offset,axis,Vector3.UP)
	target.basis=target.basis*Basis(Vector3.UP,turn*0.35 if kind=="spear" and not is_shield else turn)
	return rest.interpolate_with(target,weight)

func _passive_mode() -> String:
	if not is_instance_valid(animator):return "" if combat_enabled else "stowed"
	var pc:Node=animator.get("_pc")
	if not is_instance_valid(pc):return "" if combat_enabled else "stowed"
	if pc.state in [PlayerController.State.SLIDE,PlayerController.State.ROLL,PlayerController.State.TRAVERSE] or pc.is_pushing:return "stowed"
	if str(animator.get("anim_state")) in ["slide","slide_exit","vault","mantle"] or animator.get("_vault_tail") or float(animator.get("hand_ik_weight"))>0.01 or float(animator.get("push_w"))>0.01:return "stowed"
	if pc.state==PlayerController.State.AIR or not combat_enabled:return "hand"
	return ""

func _apply_passive_carry(sk: Skeleton3D, mode: String) -> void:
	# Artistic visible quick-stow/quick-draw, not hand-authored sheathing.
	# Only equipment transforms change; original traversal bones are untouched.
	if carry_mode != mode:
		# Fresh transition must not use the old world-space pose from a previous
		# jump/traverse. The climb fixture later runs off its platform into AIR.
		if carry_mode == "combat": _carry_last_valid = false
		_carry_t = 0.0
		_carry_from = weapon.transform if is_instance_valid(weapon) else Transform3D.IDENTITY
		_carry_shield_from = shield_visual.transform if is_instance_valid(shield_visual) else Transform3D.IDENTITY
		_carry_previous = carry_mode
	carry_mode = mode
	var was_transferring := _carry_t < 1.0
	_carry_t = minf(1.0, _carry_t + get_process_delta_time() / (0.10 if mode == "stowed" else 0.24))
	var spine := sk.get_bone_global_pose(_bone("spine_03"))
	var delta: Basis = (spine.basis * sk.get_bone_global_rest(_bone("spine_03")).basis.inverse()).orthonormalized()
	if is_instance_valid(weapon):
		var pose := _pose_from_source_hand(sk)
		if mode == "stowed":
			# Center the complete shaft across the back, not its grip marker.
			var frame := _basis(Vector3.RIGHT, Vector3(0, 0, -1))
			var center := 0.40 if kind == "sword" else (0.295 if kind == "axe" else 0.2725)
			var anchor := Vector3(0, 0.03, -0.25) - frame * Vector3(0, center, 0)
			pose = Transform3D(delta * frame, spine.origin + delta * anchor)
		else:
			_curl_fingers(sk, "r")
		var t := smoothstep(0.0, 1.0, _carry_t)
		if _carry_t < 1.0:
			pose = _carry_from.interpolate_with(pose, t)
			pose.origin += delta * Vector3(-0.18 * sin(t * PI), 0.12 * sin(t * PI), 0)
		carry_floor_correction = Vector3.ZERO
		pose = _clear_carry_floor(sk, pose, weapon)
		var root_position: Vector3 = animator._pc.global_position if is_instance_valid(animator) and is_instance_valid(animator.get("_pc")) else sk.global_position
		var world_pose := sk.global_transform * pose
		if mode == "hand" and was_transferring and _carry_last_valid:
			var previous := _carry_last_world
			previous.origin += root_position - _carry_last_root
			var maximum := 0.0
			for marker in ["Base", "Tip"]:
				var point: Vector3 = weapon.get_node(marker).position
				maximum = maxf(maximum, (world_pose * point).distance_to(previous * point))
			var limit := 12.0 * get_process_delta_time()
			if maximum > limit:
				world_pose = previous.interpolate_with(world_pose, limit / maximum)
				pose = sk.global_transform.affine_inverse() * world_pose
				pose = _clear_carry_floor(sk, pose, weapon)
				_carry_t = minf(_carry_t, 0.99)
		weapon.transform = pose
		_carry_last_world = sk.global_transform * pose
		_carry_last_root = root_position
		_carry_last_valid = true
		_last_pose = pose
		_have_pose = true
		_tip = sk.global_transform * (pose * (weapon.get_node("Tip") as Marker3D).position)
		_base = sk.global_transform * (pose * (weapon.get_node("Base") as Marker3D).position)
		_natural_base = _base
		_natural_tip = _tip
	if is_instance_valid(shield_visual) and has_shield:
		var pose := _pose_from_source_hand(sk, "l")
		if mode == "stowed":
			pose = Transform3D(delta * _basis(Vector3.UP, Vector3(0, 0, -1)), spine.origin + delta * Vector3(0.03, 0.01, -0.31))
		else:
			_curl_fingers(sk, "l")
		if _carry_t < 1.0:
			pose = _carry_shield_from.interpolate_with(pose, smoothstep(0.0, 1.0, _carry_t))
		shield_visual.transform = _clear_carry_floor(sk, pose, shield_visual)

func _clear_carry_floor(sk: Skeleton3D, pose: Transform3D, visual: Node3D) -> Transform3D:
	# Complete visual bounding box, not only the strike segment. In particular
	# the spear butt extends to -0.725m while its strike Base marker is +0.96m.
	# A back mount may move upward on contact; never modify the character bones.
	if visual == weapon: carry_floor_correction = Vector3.ZERO
	elif dual_wield and visual == off_weapon: carry_off_floor_correction = Vector3.ZERO
	else: carry_shield_floor_correction = Vector3.ZERO
	if not is_instance_valid(animator) or not is_instance_valid(animator.get("_pc")): return pose
	var pc: PlayerController = animator.get("_pc")
	# A ledge beneath the traversing capsule is not an infinite floor beneath
	# the back-mounted equipment outside that ledge. Preserve the true mount.
	if pc.state == PlayerController.State.TRAVERSE: return pose
	var support := pc.global_position
	var normal := pc.get_floor_normal() if pc.is_on_floor() else Vector3.UP
	if not pc.is_on_floor():
		var query := PhysicsRayQueryParameters3D.create(pc.global_position + Vector3.UP * 0.5, pc.global_position - Vector3.UP * 4.0, pc.collision_mask, [pc.get_rid()])
		var hit := pc.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or (hit.normal as Vector3).dot(Vector3.UP) < 0.4: return pose
		support = hit.position
		normal = hit.normal
	var key := visual.get_instance_id()
	if not _carry_mesh_bounds.has(key):
		var bounds := AABB()
		var first := true
		for child in visual.find_children("*", "MeshInstance3D", true, false):
			var mesh := child as MeshInstance3D
			var relative := visual.global_transform.affine_inverse() * mesh.global_transform
			var box: AABB = relative * mesh.get_aabb()
			bounds = box if first else bounds.merge(box)
			first = false
		_carry_mesh_bounds[key] = bounds
	var bounds: AABB = _carry_mesh_bounds[key]
	var world := sk.global_transform * pose
	var minimum := INF
	for i in 8:
		minimum = minf(minimum, (world * bounds.get_endpoint(i) - support).dot(normal))
	if minimum < 0.035:
		var shift := normal * (0.035 - minimum)
		pose.origin += sk.global_basis.inverse() * shift
		if visual == weapon: carry_floor_correction = shift
		elif dual_wield and visual == off_weapon: carry_off_floor_correction = shift
		else: carry_shield_floor_correction = shift
	return pose

func _body_owns_strike() -> bool:
	return phase in ["windup","attack","recovery"] and is_instance_valid(animator) and is_instance_valid(animator.get("melee_body")) and animator.melee_body.active_pose

func get_one_hand_attack_sample(index:int, sample_phase:String, p:float) -> Dictionary:
	# Deterministic shared clock for the body modifier (which runs first)
	# and the later arm/weapon modifier. Sword anticipation and acceleration
	# are shared; axe source timing remains unchanged.
	if kind=="sword":p=AttackTiming.sword_progress(index,sample_phase,p)
	var clip:="Sword_Regular_B" if index==1 else "Sword_Attack"
	var time:=0.0
	if index==1:
		match sample_phase:
			"windup":time=lerpf(0.0,0.15,p)
			"attack":time=lerpf(0.15,0.37,p)
			_:time=lerpf(0.37,MOTION_LIBRARY.get_animation(clip).length,p)
	else:
		match sample_phase:
			"windup":time=lerpf(0.0,0.30,p)
			"attack":time=lerpf(0.30,0.55 if kind=="sword" else 0.63,p)
			_:time=lerpf(0.55 if kind=="sword" else 0.63,0.74,smoothstep(0.0,0.48 if kind=="sword" else 0.28,p))
	return {"clip":clip,"time":time}

func get_one_hand_chain_blend(p:float) -> float:
	return smoothstep(0.0,0.90,p) if combo_chained and phase=="windup" else 1.0

func _apply_source_motion(sk: Skeleton3D) -> bool:
	# UAL's 65-bone rotations are baked at 60Hz against this exact UBC rest
	# skeleton. Root/pelvis/legs stay under the locomotion and foot-IK system.
	# No fixed left-arm IK is ever used for a one-handed carry.
	source_clip = ""
	source_time = 0.0
	if two_handed:
		if is_instance_valid(animator) and animator.get("melee_body") and animator.melee_body.active_pose:
			source_clip=animator.melee_body.current_clip;source_time=animator.melee_body.sample_time;return true
		return false
	if kind=="spear": return _apply_adapted_motion(sk)
	if kind not in ["sword","axe"]: return false
	var speed:=float(animator.get("p_speed")) if is_instance_valid(animator) else 0.0
	Carry.apply(sk,speed)
	var carry_rotations:={}
	for name in ["clavicle_r","upperarm_r","lowerarm_r","hand_r"]:
		carry_rotations[name]=sk.get_bone_pose_rotation(_bone(name))
	var striking := phase in ["windup","attack","recovery"]
	var chain_transfer:=striking and combo_chained and phase=="windup"
	if not striking and _block_motion_weight<=0.0:
		source_clip="Anatomical_Gait_Carry"
		return true
	var body_weight := 0.0
	var arm_weight := 0.94
	if striking:
		body_weight = 1.0
		if phase == "windup": body_weight = 1.0 if chain_transfer else smoothstep(0.0,0.38,progress)
		elif phase == "recovery": body_weight = 1.0-smoothstep(0.10,1.0,progress)
		arm_weight = 1.0
		if kind in ["sword","axe"]:
			var sample:=get_one_hand_attack_sample(combo_index,phase,progress)
			source_clip=sample.clip;source_time=sample.time
		else:
			source_clip="TreeChopping_Loop"
			match phase:
				"windup": source_time=lerpf(0.60,0.966666,progress)
				"attack": source_time=lerpf(0.0,0.32,progress)
				"recovery": source_time=lerpf(0.32,0.60,progress)
	else:
		source_clip="Sword_Idle"
		source_time=fmod(_motion_clock,1.66666)
		if _block_motion_weight>0.0 and not has_shield:
			body_weight=0.35*smoothstep(0.0,1.0,_block_motion_weight)
	var anim:=MOTION_LIBRARY.get_animation(source_clip)
	var previous_sample:=get_one_hand_attack_sample((combo_index+1)%2,"recovery",combo_from_progress) if chain_transfer else {}
	var previous_anim:Animation=MOTION_LIBRARY.get_animation(previous_sample.clip) if chain_transfer else null
	for t in anim.get_track_count():
		var name:=String(anim.track_get_path(t)).get_slice(":",1)
		var b:=_bone(name)
		if b<0: continue
		var right_arm:=name in ["clavicle_r","upperarm_r","lowerarm_r","hand_r"]
		var left_arm:=name in ["clavicle_l","upperarm_l","lowerarm_l","hand_l"]
		var torso:=name in ["spine_01","spine_02","spine_03","neck_01","Head"]
		var weight:=arm_weight if right_arm else (body_weight if torso or left_arm else 0.0)
		if torso and _body_owns_strike():weight=0.0
		if has_shield and left_arm: weight=0.0
		var chain_arm:=chain_transfer and (right_arm or (left_arm and not has_shield))
		if weight>0.0 or chain_arm:
			var q:=_sample_smooth_rotation(anim,t,source_time)
			if not striking and _block_motion_weight>0.0 and not has_shield:
				q=q.slerp(MOTION_LIBRARY.get_animation("Sword_Block").rotation_track_interpolate(t,0.38),smoothstep(0.0,1.0,_block_motion_weight))
			if right_arm and not striking:
				q=(carry_rotations[name] as Quaternion).slerp(q,smoothstep(0.0,1.0,_block_motion_weight))
			if right_arm and striking and not chain_transfer:
				var carry:Quaternion=carry_rotations[name]
				var attack_blend:=smoothstep(0.0,0.55,progress) if phase=="windup" else (1.0-smoothstep(0.10,1.0,progress) if phase=="recovery" else 1.0)
				q=carry.slerp(q,attack_blend)
			var result:=sk.get_bone_pose_rotation(b).slerp(q,weight)
			if chain_arm:
				# Continue from the previous cut's actual recovery sample,
				# including its carry fade. Never jump back to the new clip's
				# frame zero or reset the free arm to idle at the link boundary.
				var previous_track:=previous_anim.find_track(anim.track_get_path(t),Animation.TYPE_ROTATION_3D)
				if previous_track>=0:
					var from_q:=_sample_smooth_rotation(previous_anim,previous_track,float(previous_sample.time))
					var from_weight:=1.0-smoothstep(0.10,1.0,combo_from_progress)
					var base:Quaternion=carry_rotations[name] if right_arm else sk.get_bone_pose_rotation(b)
					result=base.slerp(from_q,from_weight).slerp(result,get_one_hand_chain_blend(progress))
			sk.set_bone_pose_rotation(b,result)
	return true

func _apply_adapted_motion(sk: Skeleton3D) -> bool:
	# The one-hand stab supplies counterbalance timing only. Its dagger-sized
	# hand path is not a spear grip: use the rigid spear path and anatomical
	# wrist/elbow solve below, while the body modifier owns point-body-foot timing.
	if phase not in ["windup","attack","recovery"]: return false
	source_clip="Melee_1H_Attack_Stab" if kind=="spear" else ("Melee_2H_Attack_Chop" if kind=="axe" else "Melee_2H_Attack_Slice")
	var anim:=KAYKIT_LIBRARY.get_animation(source_clip)
	var cut_start:=0.36 if kind=="sword" else 0.37
	var cut_end:=0.68 if kind=="sword" else 0.67
	var norm:=0.0
	match phase:
		"windup":norm=lerpf(0.0,cut_start,progress)
		"attack":norm=lerpf(cut_start,cut_end,progress)
		"recovery":norm=lerpf(cut_end,1.0,progress)
	source_time=norm*anim.length
	var w:=smoothstep(0.0,0.25,progress) if phase=="windup" else (1.0-smoothstep(0.65,1.0,progress) if phase=="recovery" else 1.0)
	for t in anim.get_track_count():
		var name:=String(anim.track_get_path(t)).get_slice(":",1)
		var torso:=name in ["spine_01","spine_02","spine_03","neck_01","Head"]
		var arm:=name in ["upperarm_l","lowerarm_l","upperarm_r","lowerarm_r"]
		if not torso and not arm:continue
		if torso and _body_owns_strike():continue
		if has_shield and name.ends_with("_l"):continue
		var b:=_bone(name)
		var amount:=w*(0.22 if torso else 0.65)
		if torso and phase=="recovery":amount*=1.0-smoothstep(0.10,0.65,progress)
		sk.set_bone_pose_rotation(b,sk.get_bone_pose_rotation(b).slerp(_sample_smooth_rotation(anim,t,source_time),amount))
	return true

func _sample_smooth_rotation(anim: Animation, track: int, time: float) -> Quaternion:
	if kind=="sword" and source_clip in ["Sword_Attack","Sword_Regular_B"]:
		return AttackTiming.sword_rotation(anim,track,time)
	# Preserve the recorded arc while spreading a very sharp 30Hz source cut
	# over neighbouring samples. This is temporal quaternion filtering, not
	# an interpolation between three fixed weapon transforms.
	var q:=anim.rotation_track_interpolate(track,clampf(time-0.15,0.0,anim.length))
	var sum:=1.0
	var weights:=[2.0,3.0,4.0,5.0,6.0,7.0,8.0,9.0,10.0,9.0,8.0,7.0,6.0,5.0,4.0,3.0,2.0,1.0]
	for i in 18:
		var w:float=weights[i]
		var sample:=anim.rotation_track_interpolate(track,clampf(time+(i-8)*0.0166667,0.0,anim.length))
		q=q.slerp(sample,w/(sum+w));sum+=w
	return q.normalized()

func _pose_from_source_hand(sk: Skeleton3D, side: String = "r") -> Transform3D:
	var a:=sk.get_bone_rest(_bone("index_01_"+side)).origin
	var b:=sk.get_bone_rest(_bone("pinky_01_"+side)).origin
	var across:=(a-b).normalized()
	var along:=((a+b)*0.5).slide(across).normalized()
	var out:=along.cross(across).normalized()
	var sign_side:=-1.0 if side=="l" else 1.0
	out*=sign_side;across*=sign_side
	var hand:=sk.get_bone_global_pose(_bone("hand_"+side))
	var frame:=hand.basis*Basis(out,along,across)
	var wb:=Basis(frame.x,-frame.z,frame.y).orthonormalized() if side=="l" else Basis(-frame.x,frame.z,frame.y).orthonormalized()
	if kind=="spear" and side=="r":wb=GripAnatomy.spear_weapon_basis(sk,hand.basis)
	if kind in ["sword","axe"] and not (side=="l" and has_shield and not two_handed):
		wb=Basis(frame.y,-frame.z,-frame.x).orthonormalized() if side=="l" else Basis(frame.y,frame.z,frame.x).orthonormalized()
	return Transform3D(wb,hand*(along*0.087-out*0.025))

func _grip_body_frame(sk: Skeleton3D, _torso_bone: int) -> Transform3D:
	var shoulders := (sk.get_bone_global_pose(_bone("upperarm_r")).origin + sk.get_bone_global_pose(_bone("upperarm_l")).origin)*0.5
	return Transform3D(Basis.IDENTITY, Vector3(shoulders.x,shoulders.y-1.4555,shoulders.z+0.0654))

func _weapon_pose() -> Transform3D:
	if two_handed or kind=="spear": return TechniquePath.weapon_pose(kind,phase,progress)
	# Source-driven one-handed attacks retain their accepted first stroke.
	# These fallback guard poses are used only without a sampled source.
	var idle:=_pose(Vector3(-0.31,1.25,0.25),Vector3(-0.20,0.85,0.49))
	var wind:Transform3D
	var finish:Transform3D
	var guard:Transform3D
	if kind=="axe":
		wind=_pose(Vector3(-0.35,1.52,0.21),Vector3(-0.45,0.81,0.38))
		finish=_pose(Vector3(-0.12,1.28,0.38),Vector3(0.48,-0.24,0.84))
		guard=_pose(Vector3(-0.27,1.46,0.28),Vector3(0.20,0.89,0.40))
	else:
		wind=_pose(Vector3(-0.34,1.43,0.36),Vector3(-0.82,0.38,0.43))
		finish=_pose(Vector3(0.04,1.40,0.46),Vector3(0.79,-0.30,0.53))
		guard=_pose(Vector3(-0.24,1.42,0.31),Vector3(0.30,0.83,0.47))
		var normal:=wind.basis.y.cross(finish.basis.y).normalized()
		wind.basis=_basis(wind.basis.y,normal);finish.basis=_basis(finish.basis.y,normal)
	var p:=smoothstep(0.0,1.0,progress)
	match phase:
		"windup":return idle.interpolate_with(wind,p)
		"attack":return wind.interpolate_with(finish,p)
		"recovery":
			var returning:=finish.interpolate_with(idle,p)
			returning.origin=finish.origin.lerp(idle.origin,p*p)
			return returning
		"block":return idle if has_shield else guard
	return idle

func _pose(center: Vector3, axis: Vector3) -> Transform3D:
	return Transform3D(_basis(axis,Vector3(0,0,1)),center)

func _basis(axis: Vector3, face: Vector3) -> Basis:
	var y:=axis.normalized()
	var z:=face.slide(y).normalized()
	if z.length_squared()<0.1: z=Vector3.UP.slide(y).normalized()
	var x:=y.cross(z).normalized()
	return Basis(x,y,x.cross(y).normalized())


func _palm_along(side: String, wb: Basis, sk: Skeleton3D = null, grip: Vector3 = Vector3.ZERO) -> Vector3:
	# A spear lies diagonally through the closed hand, allowing a neutral
	# thrusting wrist rather than forcing a sword-style 90-degree wrist bend.
	if kind=="spear" and side=="r": return GripAnatomy.spear_distal(wb)
	if kind in ["sword","axe"] and not (side=="l" and has_shield and not two_handed):

		return wb.x
	return wb.z

func _grip_frame(_sk: Skeleton3D, _side: String, _grip: Vector3, wb: Basis) -> Basis:
	# The shaft cannot spin independently inside either closed hand.
	return wb

func _grip_wrist_offset(sk: Skeleton3D, side: String, wb: Basis, grip: Vector3) -> Vector3:
	if kind=="spear" and side=="r":return GripAnatomy.spear_wrist_offset(sk,wb)
	if two_handed:return GripAnatomy.wrist_offset(sk,side,wb,0.0,0.020 if kind=="axe" else 0.018,kind)
	wb=_grip_frame(sk,side,grip,wb)
	# Offset is expressed directly in the authored weapon frame. The grip
	# basis construction below maps along/out exactly to these axes.
	if kind in ["sword","axe"]:
		return -_palm_along(side,wb,sk,grip)*0.087+wb.z*(-0.025 if side=="l" else 0.025)
	return -_palm_along(side,wb)*0.087+wb.x*(0.025 if side=="l" else -0.025)

func _fit_weapon_pose(sk: Skeleton3D, pose: Transform3D, fit_support: bool = true) -> Transform3D:
	# Project the entire rigid weapon into the intersection of both arm reach
	# volumes. This prevents detached support fingers at sweep endpoints while
	# preserving the exact grip separation and the blade's authored angle.
	if not weapon: return pose
	var legs:=ArmClearance.leg_segments(sk)
	for iteration in 32:
		var correction:=0.0
		for side in (["r","l"] if two_handed and fit_support else ["r"]):
			var upper:=_bone("upperarm_"+side)
			var lower:=_bone("lowerarm_"+side)
			var hand:=_bone("hand_"+side)
			var shoulder:=sk.get_bone_global_pose(upper).origin
			var a:=sk.get_bone_rest(lower).origin.length()
			var b:=sk.get_bone_rest(hand).origin.length()
			var grip:=pose.origin + (pose.basis.y*Visual.left_grip(kind) if side=="l" else Vector3.ZERO)
			var wrist:=grip+_grip_wrist_offset(sk,side,pose.basis,grip)
			var delta:=wrist-shoulder
			var excess:=delta.length()-(a+b-0.012)
			if excess>0.0:
				pose.origin-=delta.normalized()*excess
				correction=maxf(correction,excess)
		# Keep the rigid shaft/blade outside padded body proxies as well as
		# inside both reach spheres. Padding covers the chest/helmet shells;
		# this is not a claim of triangle-exact armor collision detection.
		var pelvis:=sk.get_bone_global_pose(_bone("pelvis")).origin+Vector3(0,0.08,0)
		var chest:=sk.get_bone_global_pose(_bone("spine_03")).origin+Vector3(0,0.13,0)
		var head:=sk.get_bone_global_pose(_bone("Head")).origin+Vector3(0,0.065,0)
		var low:float=-0.70 if kind=="spear" else (-0.285 if kind=="sword" else -0.23)
		var high:float={"sword":1.03,"axe":0.82,"spear":1.27}.get(kind,1.0)
		var samples:Array[Vector3]=[]
		for i in 33:samples.append(Vector3(0,lerpf(low,high,i/32.0),0))
		if kind=="axe":samples.append_array([Vector3(.24,.82,0),Vector3(.32,.67,0),Vector3(.27,.52,0)])
		elif kind=="sword":samples.append_array([Vector3(-.145,.11,0),Vector3(.145,.11,0),Vector3(-.05,.15,0),Vector3(.05,.15,0),Vector3(-.042,.86,0),Vector3(.042,.86,0)])
		elif kind=="spear":samples.append_array([Vector3(-.058,1.05,0),Vector3(.058,1.05,0)])
		for local in samples:
			var p:=pose*local
			var nearest:=Geometry3D.get_closest_point_to_segment(p,pelvis,chest)
			for proxy in [[nearest,0.200],[head,0.175]]:
				var away:Vector3=p-proxy[0]
				var overlap:float=float(proxy[1])-away.length()
				if overlap>0.0:
					var push:=away.normalized()*overlap if away.length()>0.0001 else Vector3(0,0,overlap)
					pose.origin+=push;correction=maxf(correction,overlap);p+=push
			# Raised knees and boots are outside the original torso proxy.
			# All rigid weapon samples use the same posed-leg clearance.
			var leg_push:=ArmClearance.segment_correction(p,legs,0.035)
			pose.origin+=leg_push;correction=maxf(correction,leg_push.length())
		# Fit both anatomical palms, not just the blade centerline. The same
		# translation preserves rigid grip spacing and reaches both wrists.
		for side in (["r","l"] if two_handed and fit_support else ["r"]):
			for palm_t in [0.0,0.5,1.0]:
				var grip:=pose.origin + (pose.basis.y*Visual.left_grip(kind) if side=="l" else Vector3.ZERO)
				var wrist:=grip+_grip_wrist_offset(sk,side,pose.basis,grip)
				var push:=ArmClearance.palm_correction(sk,wrist.lerp(grip,palm_t),0.110 if two_handed else 0.075)
				pose.origin+=push
				correction=maxf(correction,push.length())
				var leg_push:=ArmClearance.segment_correction(wrist.lerp(grip,palm_t)+push,legs,0.075)
				pose.origin+=leg_push;correction=maxf(correction,leg_push.length())
		if correction<0.0001: break
	# Reach is a hard constraint. Alternating armor/leg projections can fail
	# to converge in a compressed crouch; never leave the visible weapon
	# detached from a clamped wrist. Remaining clearance must be reported,
	# rather than stretching bones or hiding a grip error.
	for iteration in 16:
		var excess_max:=0.0
		for side in (["r","l"] if two_handed and fit_support else ["r"]):
			var shoulder:=sk.get_bone_global_pose(_bone("upperarm_"+side)).origin
			var reach:=sk.get_bone_rest(_bone("lowerarm_"+side)).origin.length()+sk.get_bone_rest(_bone("hand_"+side)).origin.length()-0.012
			var grip:=pose.origin+(pose.basis.y*Visual.left_grip(kind) if side=="l" else Vector3.ZERO)
			var delta:=grip+_grip_wrist_offset(sk,side,pose.basis,grip)-shoulder
			var excess:=delta.length()-reach
			if excess>0.0:pose.origin-=delta.normalized()*excess;excess_max=maxf(excess_max,excess)
		if excess_max<0.00001:break
	return pose

func _pose_grip(sk: Skeleton3D, side: String, grip: Vector3, wb: Basis) -> void:
	wb=_grip_frame(sk,side,grip,wb)
	var hand:=_bone("hand_"+side)
	var index:=_bone("index_01_"+side)
	var pinky:=_bone("pinky_01_"+side)
	var a:=sk.get_bone_rest(index).origin
	var b:=sk.get_bone_rest(pinky).origin
	var across:=(a-b).normalized()
	var along:=((a+b)*0.5).slide(across).normalized()
	var out:=along.cross(across).normalized()
	var sign_side:=-1.0 if side=="l" else 1.0
	out*=sign_side
	across*=sign_side
	var source:=Basis(out,along,across)
	# Wrist is behind the knuckles; palm closes around the shaft, not on wrist.
	var back:=wb.x*(1.0 if side=="l" else -1.0)
	if kind in ["sword","axe"] and not (side=="l" and has_shield and not two_handed):back=wb.z*(-1.0 if side=="l" else 1.0)
	var palm_along:=_palm_along(side,wb,sk,grip)
	var target:=Basis(back,palm_along,back.cross(palm_along))
	var hb:=(target*source.inverse()).orthonormalized()
	var grip_local:=along*0.087-out*0.025
	if two_handed:
		hb=GripAnatomy.hand_basis(sk,side,wb,0.0,kind)
		grip_local=GripAnatomy.grip_local(sk,side,0.020 if kind=="axe" else 0.018)
	if kind=="spear" and side=="r":
		hb=GripAnatomy.spear_hand_basis(sk,wb)
		grip_local=GripAnatomy.spear_grip_local(sk)
	var wrist:=grip-hb*grip_local
	if side=="l" and _draw_left_active and _support_grip_weight<1.0:
		# Solve the actual reaching hand on every IK pass. Solving a hidden
		# final grip first polluted elbow history and bent the bracer through
		# the abdomen even when a post-blended wrist looked safely outside.
		var chest_bone:=_bone("spine_03")
		var chest_basis:Basis=(sk.get_bone_global_pose(chest_bone).basis*sk.get_bone_global_rest(chest_bone).basis.inverse()).orthonormalized()
		wrist=_draw_left_start.origin.lerp(wrist,_support_grip_weight)+chest_basis*Vector3(0.10,0,0.22)*sin(_support_grip_weight*PI)
		hb=_draw_left_start.basis.slerp(hb,_support_grip_weight)
	var pole:Vector3=_source_poles.get(side,Vector3(0.67 if side=="l" else -0.67,1.10,0.10))
	if not _using_source: pole=Vector3(0.67 if side=="l" else -0.67,1.10,0.10)
	var wrist_forward:Vector3=hb*along if two_handed or dual_wield else Vector3.ZERO
	if kind=="spear" and (side=="r" or has_shield):
		wrist_forward=(hb*sk.get_bone_rest(hand).basis.inverse()*sk.get_bone_rest(hand).origin).normalized()
	_solve_arm(sk,side,wrist,pole,wrist_forward,hb if kind=="spear" else Basis.IDENTITY)
	_set_global_basis(sk,hand,hb)
	_curl_fingers(sk,side)
	if two_handed:
		GripAnatomy.wrap_fingers(sk,side,grip,wb.y,0.020 if kind=="axe" else 0.018)
		_oppose_gripping_thumb(sk,side)
	if kind=="spear" and side=="r":
		GripAnatomy.wrap_fingers(sk,side,grip,wb.y,0.019)
		_oppose_gripping_thumb(sk,side)
	var actual:=sk.get_bone_global_pose(hand)*grip_local
	var error:=actual.distance_to(grip)
	if side=="r": grip_error_right=error
	else: grip_error_left=error

func _solve_arm(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3, palm_forward:Vector3=Vector3.ZERO, grip_hand_basis:Basis=Basis.IDENTITY) -> void:
	var upper:=_bone("upperarm_"+side)
	var lower:=_bone("lowerarm_"+side)
	var hand:=_bone("hand_"+side)
	var origin:=sk.get_bone_global_pose(upper).origin
	var elbow:=sk.get_bone_global_pose(lower).origin
	var wrist:=sk.get_bone_global_pose(hand).origin
	var a:=origin.distance_to(elbow)
	var b:=elbow.distance_to(wrist)
	var delta:=target-origin
	var length:=clampf(delta.length(),absf(a-b)+0.005,a+b-0.004)
	reach_error=maxf(reach_error,absf(delta.length()-length))
	var forward:=delta.normalized()
	var bend:=(pole-origin).slide(forward).normalized()
	if bend.length_squared()<0.1: bend=Vector3.DOWN.slide(forward).normalized()
	var adjacent:=(a*a-b*b+length*length)/(2.0*length)
	var height:=sqrt(maxf(a*a-adjacent*adjacent,0.0))
	# Select an outward elbow on the exact two-bone reach circle. The old
	# source pole could put the humerus/bracer through the chest even when
	# its weapon axis cleared it. This changes articulation, never arm length.
	var chest_bone:=_bone("spine_03")
	var chest_frame:Basis=(sk.get_bone_global_pose(chest_bone).basis*sk.get_bone_global_rest(chest_bone).basis.inverse()).orthonormalized()
	var previous:Vector3=chest_frame*(_arm_bend_memory.get(side,Vector3.ZERO) as Vector3)
	var grip_visual:Node3D = off_weapon if dual_wield and side == "l" else weapon
	bend=ArmClearance.safe_bend(sk,side,origin,origin+forward*length,forward,adjacent,height,bend,two_handed or dual_wield or (kind=="spear" and (side=="r" or has_shield)),previous,grip_visual.transform if is_instance_valid(grip_visual) else Transform3D.IDENTITY,kind,get_process_delta_time()*0.5 if two_handed else get_process_delta_time(),palm_forward,kind=="spear" and (side=="r" or has_shield))
	_arm_bend_memory[side]=chest_frame.inverse()*bend
	var desired_elbow:=origin+forward*adjacent+bend*height
	# Rebuild humerus swing from its anatomical rest frame. Retaining the
	# retargeted source roll after a large elbow correction used to flip the
	# rigid pauldron under the arm and into the chest side straps.
	var rest_upper:=sk.get_bone_global_rest(upper)
	var rest_direction:=(sk.get_bone_global_rest(lower).origin-rest_upper.origin).normalized()
	var local_direction:=(chest_frame.inverse()*(desired_elbow-origin)).normalized()
	var upper_basis:=chest_frame*Basis(Quaternion(rest_direction,local_direction))*rest_upper.basis
	_set_global_basis(sk,upper,upper_basis)
	elbow=sk.get_bone_global_pose(lower).origin
	wrist=sk.get_bone_global_pose(hand).origin
	var actual_target:=origin+forward*length
	# Retargeted forearm roll is not preserved after a new elbow orbit:
	# otherwise its rigid cuff can turn inward through the opposite bracer.
	var rest_lower:=sk.get_bone_global_rest(lower)
	var rest_forearm:=(sk.get_bone_global_rest(hand).origin-rest_lower.origin).normalized()
	var local_forearm:=(chest_frame.inverse()*(actual_target-elbow)).normalized()
	var lower_basis:=chest_frame*Basis(Quaternion(rest_forearm,local_forearm))*rest_lower.basis
	if kind=="spear" and (side=="r" or has_shield) and is_instance_valid(weapon):
		# Forearm pronation belongs to the same closed grip as the hand.
		# Match its neutral wrist frame, then swing only enough to connect the
		# elbow. The former shaft-avoidance roll could twist this joint by 180°.
		var desired_hand:=grip_hand_basis
		var neutral_lower:=desired_hand*sk.get_bone_rest(hand).basis.inverse()
		var bone_axis:Vector3=sk.get_bone_rest(hand).origin.normalized()
		var neutral_axis:Vector3=(neutral_lower*bone_axis).normalized()
		lower_basis=Basis(Quaternion(neutral_axis,(actual_target-elbow).normalized()))*neutral_lower
	_set_global_basis(sk,lower,lower_basis)

func _set_global_basis(sk: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent:=sk.get_bone_parent(bone)
	var parent_basis:=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone,(parent_basis.inverse()*basis).orthonormalized().get_rotation_quaternion())

func _rotate_global(sk: Skeleton3D, bone: int, q: Quaternion) -> void:
	if bone>=0: _set_global_basis(sk,bone,Basis(q)*sk.get_bone_global_pose(bone).basis)

func _curl_fingers(sk: Skeleton3D, side: String) -> void:
	# UBC finger local +X is the flexion axis on both mirrored hands.
	for finger in ["index","middle","ring","pinky"]:
		for joint in 3:
			var bone:=_bone(finger+"_%02d_"%(joint+1)+side)
			var angle:float=[1.02,1.30,0.92][joint]
			sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))
	for joint in 3:
		var bone:=_bone("thumb_%02d_"%(joint+1)+side)
		var angle:float=([0.62,0.78,0.64] if two_handed else [0.36,0.64,0.64])[joint]
		sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))

func _oppose_gripping_thumb(sk: Skeleton3D, side: String) -> void:
	# Flexion alone leaves the thumb in an open C. Oppose its base gently
	# toward the curled index, rather than treating a palm marker as proof of
	# a closed grip. Finger lengths and the rigid hilt stay unchanged.
	var base:=_bone("thumb_01_"+side)
	var tip:=_bone("thumb_04_leaf_"+side)
	var index:=_bone("index_02_"+side)
	var root:=sk.get_bone_global_pose(base)
	var current:=sk.get_bone_global_pose(tip).origin-root.origin
	var target:=sk.get_bone_global_pose(index).origin-root.origin
	if current.length()<0.001 or target.length()<0.001:return
	var q:=Quaternion(current.normalized(),target.normalized())
	var angle:=q.get_angle()
	if angle>0.42:q=Quaternion.IDENTITY.slerp(q,0.42/angle)
	_set_global_basis(sk,base,Basis(q)*root.basis)

func _relax_free_arm(sk: Skeleton3D, offset: Vector3) -> void:
	if has_shield: return
	# Keep the off-hand away from the swept blade and from the chest armor.
	var target:=Vector3(0.34,1.12,0.12)+offset
	_solve_arm(sk,"l",target,Vector3(0.67,1.16,-0.08)+offset)
	var rest:=sk.get_bone_global_rest(_bone("hand_l")).basis
	var rotated:=Basis(Vector3(0,0,1),-1.0)*rest
	_set_global_basis(sk,_bone("hand_l"),rotated)
	for finger in ["index","middle","ring","pinky","thumb"]:
		for joint in 3:
			var bone:=_bone(finger+"_%02d_"%(joint+1)+"l")
			sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,0.35))
