class_name MeleePoseModifier
extends SkeletonModifier3D
## Authored upper-body melee layer. Runs after traversal/push IK; lower-body
## animation/foot placement and bone-bound armor remain untouched.
## The weapon transform is authored first, then both wrists are solved to its
## rigid grip markers. Shaft positions are never inferred from two noisy arms.

const Visual = preload("res://scripts/game/melee_visual.gd")
var kind := ""
var two_handed := false
var has_shield := false
var phase := "idle"
var progress := 0.0
var combat_enabled := false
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

func set_combat_state(new_kind: String, new_two_handed: bool, new_shield: bool, new_phase: String, new_progress: float, enabled: bool) -> void:
	kind = new_kind
	two_handed = new_two_handed and kind in ["sword","axe"]
	has_shield = new_shield and not two_handed
	phase = "attack" if new_phase in ["active","strike"] else new_phase
	progress = clampf(new_progress,0.0,1.0)
	combat_enabled = enabled and (kind in ["sword","axe","spear"] or has_shield)
	_sync_visuals()
	if weapon: weapon.visible = combat_enabled and kind != ""
	if shield_visual: shield_visual.visible = combat_enabled and has_shield

func get_weapon_tip_world() -> Vector3:
	return _tip

func get_weapon_base_world() -> Vector3:
	return _base

func get_clearance_segment_world() -> PackedVector3Array:
	return PackedVector3Array([_natural_base,_natural_tip])

func get_debug_state() -> Dictionary:
	return {"kind":kind,"two_handed":two_handed,"shield":has_shield,"phase":phase,"enabled":combat_enabled,"right_grip_error_m":grip_error_right,"left_grip_error_m":grip_error_left,"reach_clamp_m":reach_error,"right_grip":grip_center_right,"left_grip":grip_center_left}

func _sync_visuals() -> void:
	var sk := get_skeleton()
	if not sk: return
	if _weapon_kind != kind:
		if is_instance_valid(weapon): weapon.queue_free()
		weapon = null
		_weapon_kind = kind
		if kind in ["sword","axe","spear"]:
			weapon = Visual.build(kind)
			sk.add_child(weapon)
		_have_pose = false
	if has_shield and not is_instance_valid(shield_visual):
		shield_visual = Visual.build("shield")
		sk.add_child(shield_visual)

func _bone(name: String) -> int:
	if not _bones.has(name): _bones[name] = get_skeleton().find_bone(name)
	return int(_bones[name])

func _process_modification() -> void:
	var sk := get_skeleton()
	if not sk or not combat_enabled: return
	_sync_visuals()
	reach_error = 0.0
	# Subtle chest counterturn gives power without replacing locomotion legs.
	var twist := lerpf(-0.20,0.45,progress)+sin(progress*PI)*0.30 if phase == "attack" else (-0.20*progress if phase=="windup" else (0.45*(1.0-progress) if phase=="recovery" else 0.0))
	if kind == "spear": twist *= 0.45
	for name in ["spine_02","spine_03"]:
		_rotate_global(sk,_bone(name),Quaternion(Vector3.UP,twist*0.5))
	# Preserve animated pelvis/crouch/breath height; author in character-facing
	# skeleton coordinates with shoulder-height translation, not world space.
	var shoulder_y := (sk.get_bone_global_pose(_bone("upperarm_r")).origin.y + sk.get_bone_global_pose(_bone("upperarm_l")).origin.y)*0.5
	var shoulder_center:=(sk.get_bone_global_pose(_bone("upperarm_r")).origin+sk.get_bone_global_pose(_bone("upperarm_l")).origin)*0.5
	var offset := Vector3(shoulder_center.x,shoulder_y-1.4555,shoulder_center.z+0.0654)
	var pose := _weapon_pose()
	# Deep crouch puts the head level with the shoulders. Carry the long
	# two-hand sword hilt below the chin rather than drawing it through it.
	if kind=="sword" and two_handed:
		pose.origin.y-=clampf((1.27-shoulder_y)/0.35,0.0,1.0)*0.17
	if weapon:
		var natural:=pose
		natural.origin+=offset
		natural=_fit_weapon_pose(sk,natural)
		_natural_base=sk.global_transform*(natural*(weapon.get_node("Base") as Marker3D).position)
		_natural_tip=sk.global_transform*(natural*(weapon.get_node("Tip") as Marker3D).position)
	_obstruction_blend=move_toward(_obstruction_blend,1.0 if blocked_pose and phase in ["idle","block"] else 0.0,get_process_delta_time()/0.14)
	if _obstruction_blend>0.0:
		var compact:=_pose(Vector3(-0.34,1.29,0.12),Vector3(-0.08,0.996,0.035))
		if two_handed:
			compact=_pose(Vector3(-0.04,1.43,0.24),Vector3(-0.35,0.936,0.03))
			if kind=="sword": compact.origin.y-=clampf((1.27-shoulder_y)/0.35,0.0,1.0)*0.17
		pose=pose.interpolate_with(compact,smoothstep(0.0,1.0,_obstruction_blend))
	pose.origin += offset
	# Smooth state changes, but never filter the hit-synced attack segment.
	if (_phase_old != phase or _grip_mode_old != two_handed) and _have_pose:
		_blend_pose = _last_pose
		_transition = 0.0
		_phase_old = phase
	if _have_pose and phase in ["idle","block"]:
		_transition = minf(_transition + get_process_delta_time()*9.0,1.0)
		pose = _blend_pose.interpolate_with(pose,smoothstep(0.0,1.0,_transition))
	pose = _fit_weapon_pose(sk, pose)
	_last_pose = pose
	_phase_old = phase
	_grip_mode_old = two_handed
	_have_pose = true
	if weapon:
		weapon.transform = pose
		grip_center_right = pose.origin
		_pose_grip(sk,"r",pose.origin,pose.basis)
		if two_handed:
			grip_center_left = pose * Vector3(0,Visual.LEFT_GRIP,0)
			_pose_grip(sk,"l",grip_center_left,pose.basis)
		else:
			_relax_free_arm(sk,offset)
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
		var sb := _basis(shield_axis,shield_face)
		shield_visual.transform=Transform3D(sb,shield_pos)
		grip_center_left=shield_pos
		_pose_grip(sk,"l",shield_pos,sb)

func _weapon_pose() -> Transform3D:
	var idle: Transform3D
	var wind: Transform3D
	var finish: Transform3D
	var guard: Transform3D
	if kind == "spear":
		# One-handed forward thrust. Butt stays beside right hip, never through torso.
		idle=_pose(Vector3(-0.34,1.28,0.25),Vector3(-0.09,0.43,0.90))
		wind=_pose(Vector3(-0.38,1.34,0.17),Vector3(-0.04,0.13,1.0))
		finish=_pose(Vector3(-0.27,1.40,0.48),Vector3(0.15,0.08,1))
		guard=_pose(Vector3(-0.34,1.39,0.29),Vector3(0.05,0.88,0.47))
	elif two_handed:
		idle=_pose(Vector3(-0.055,1.40,0.29),Vector3(-0.24,0.87,0.43))
		if kind=="axe":
			wind=_pose(Vector3(-0.08,1.58,0.27),Vector3(-0.30,0.91,0.29))
			finish=_pose(Vector3(0.01,1.40,0.43),Vector3(0.18,-0.10,0.98))
			guard=_pose(Vector3(-0.09,1.49,0.33),Vector3(0.62,0.72,0.30))
		else:
			wind=_pose(Vector3(-0.16,1.51,0.38),Vector3(-0.72,0.53,0.45))
			finish=_pose(Vector3(0.08,1.42,0.46),Vector3(0.75,-0.24,0.61))
			guard=_pose(Vector3(-0.075,1.49,0.33),Vector3(0.65,0.67,0.36))
	else:
		idle=_pose(Vector3(-0.31,1.25,0.25),Vector3(-0.20,0.85,0.49))
		if kind=="axe":
			wind=_pose(Vector3(-0.35,1.52,0.21),Vector3(-0.45,0.81,0.38))
			finish=_pose(Vector3(-0.12,1.28,0.38),Vector3(0.48,-0.24,0.84))
			guard=_pose(Vector3(-0.27,1.46,0.28),Vector3(0.20,0.89,0.40))
		else:
			wind=_pose(Vector3(-0.34,1.43,0.36),Vector3(-0.82,0.38,0.43))
			finish=_pose(Vector3(0.04,1.40,0.46),Vector3(0.79,-0.30,0.53))
			guard=_pose(Vector3(-0.24,1.42,0.31),Vector3(0.30,0.83,0.47))
	if kind == "sword":
		# A cut follows the plane through the two blade directions. Keeping the
		# broad face aimed at the camera instead makes quaternion interpolation
		# loop above the target. The edge must lead through the forward arc.
		var cut_normal:=wind.basis.y.cross(finish.basis.y).normalized()
		wind.basis=_basis(wind.basis.y,cut_normal)
		finish.basis=_basis(finish.basis.y,cut_normal)
	var p := smoothstep(0.0,1.0,progress)
	match phase:
		"windup": return idle.interpolate_with(wind,p)
		"attack": return wind.interpolate_with(finish,p)
		"recovery":
			var returning:=finish.interpolate_with(idle,p)
			# Reorient the edge away from the chest before drawing the hands back.
			returning.origin=finish.origin.lerp(idle.origin,p*p)
			return returning
		"block": return idle if has_shield else guard
	return idle

func _pose(center: Vector3, axis: Vector3) -> Transform3D:
	return Transform3D(_basis(axis,Vector3(0,0,1)),center)

func _basis(axis: Vector3, face: Vector3) -> Basis:
	var y:=axis.normalized()
	var z:=face.slide(y).normalized()
	if z.length_squared()<0.1: z=Vector3.UP.slide(y).normalized()
	var x:=y.cross(z).normalized()
	return Basis(x,y,x.cross(y).normalized())


func _palm_along(side: String, wb: Basis) -> Vector3:
	# A spear lies diagonally through the closed hand, allowing a neutral
	# thrusting wrist rather than forcing a sword-style 90-degree wrist bend.
	if kind=="spear" and side=="r": return (wb.z*0.67+wb.y*0.74).normalized()
	return wb.z

func _grip_wrist_offset(sk: Skeleton3D, side: String, wb: Basis) -> Vector3:
	# Offset is expressed directly in the authored weapon frame. The grip
	# basis construction below maps along/out exactly to these axes.
	return -_palm_along(side,wb)*0.087+wb.x*(0.025 if side=="l" else -0.025)

func _fit_weapon_pose(sk: Skeleton3D, pose: Transform3D) -> Transform3D:
	# Project the entire rigid weapon into the intersection of both arm reach
	# volumes. This prevents detached support fingers at sweep endpoints while
	# preserving the exact grip separation and the blade's authored angle.
	if not weapon: return pose
	for iteration in 12:
		var correction:=0.0
		for side in (["r","l"] if two_handed else ["r"]):
			var upper:=_bone("upperarm_"+side)
			var lower:=_bone("lowerarm_"+side)
			var hand:=_bone("hand_"+side)
			var shoulder:=sk.get_bone_global_pose(upper).origin
			var a:=sk.get_bone_rest(lower).origin.length()
			var b:=sk.get_bone_rest(hand).origin.length()
			var grip:=pose.origin + (pose.basis.y*Visual.LEFT_GRIP if side=="l" else Vector3.ZERO)
			var wrist:=grip+_grip_wrist_offset(sk,side,pose.basis)
			var delta:=wrist-shoulder
			var excess:=delta.length()-(a+b-0.012)
			if excess>0.0:
				pose.origin-=delta.normalized()*excess
				correction=maxf(correction,excess)
		if correction<0.0001: break
	return pose

func _pose_grip(sk: Skeleton3D, side: String, grip: Vector3, wb: Basis) -> void:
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
	var palm_along:=_palm_along(side,wb)
	var target:=Basis(back,palm_along,back.cross(palm_along))
	var hb:=(target*source.inverse()).orthonormalized()
	var grip_local:=along*0.087-out*0.025
	var wrist:=grip-hb*grip_local
	var pole:=Vector3(0.67 if side=="l" else -0.67,1.10,0.10)
	_solve_arm(sk,side,wrist,pole)
	_set_global_basis(sk,hand,hb)
	_curl_fingers(sk,side)
	if kind=="spear" and side=="r": _wrap_spear_fingers(sk,side,grip,wb)
	var actual:=sk.get_bone_global_pose(hand)*grip_local
	var error:=actual.distance_to(grip)
	if side=="r": grip_error_right=error
	else: grip_error_left=error

func _solve_arm(sk: Skeleton3D, side: String, target: Vector3, pole: Vector3) -> void:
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
	var desired_elbow:=origin+forward*adjacent+bend*height
	_rotate_global(sk,upper,Quaternion((elbow-origin).normalized(),(desired_elbow-origin).normalized()))
	elbow=sk.get_bone_global_pose(lower).origin
	wrist=sk.get_bone_global_pose(hand).origin
	var actual_target:=origin+forward*length
	_rotate_global(sk,lower,Quaternion((wrist-elbow).normalized(),(actual_target-elbow).normalized()))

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
		var angle:float=[0.36,0.64,0.64][joint]
		sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angle))

func _wrap_spear_fingers(sk: Skeleton3D, side: String, grip: Vector3, wb: Basis) -> void:
	# The spear crosses the palm diagonally. Solve each finger in its own
	# flexion plane to the real cylinder, rather than reusing a perpendicular
	# sword fist (which leaves fingertips floating beside the thinner shaft).
	for finger in ["index","middle","ring","pinky"]:
		var base:=_bone(finger+"_01_"+side)
		var end:=_bone(finger+"_04_leaf_"+side)
		var plane_axis:=sk.get_bone_global_pose(base).basis.x.normalized()
		var radial:=wb.x*0.018
		var divisor:=plane_axis.dot(wb.y)
		if absf(divisor)<0.1: continue
		var height:=(sk.get_bone_global_pose(base).origin-grip-radial).dot(plane_axis)/divisor
		var target:=grip+radial+wb.y*height
		var angles:=[1.02,1.30,0.92]
		for iteration in 9:
			for joint in [2,1,0]:
				var bone:=_bone(finger+"_%02d_"%(joint+1)+side)
				var g:=sk.get_bone_global_pose(bone)
				var axis:=g.basis.x.normalized()
				var a:=(sk.get_bone_global_pose(end).origin-g.origin).slide(axis).normalized()
				var b:=(target-g.origin).slide(axis).normalized()
				var correction:=atan2(axis.dot(a.cross(b)),a.dot(b))
				angles[joint]=clampf(angles[joint]+correction,0.12,1.85)
				sk.set_bone_pose_rotation(bone,sk.get_bone_rest(bone).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,angles[joint]))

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
