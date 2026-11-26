class_name BodyPoseModifier
extends SkeletonModifier3D
## Procedural layer applied AFTER the AnimationTree pose (pure presentation):
##   * bank: whole-body roll about the ground contact point (root bone pivot)
##   * lean: forward/back pitch distributed over the spine (accel / braking)
##   * orientation warp: pelvis (and so the legs) yawed toward the velocity
##     direction, spine + neck counter-rotated so the chest/head keep facing
##   * pelvis_drop: lowers the pelvis on slopes/stairs so the downhill foot
##     does not float
## Skeleton space here is the glTF character space: +Y up, character faces +Z,
## character's right is -X.

var bank := 0.0          # rad, + = lean to the character's right
var pitch := 0.0         # rad, + = lean forward
var warp := 0.0          # rad, + = legs turned to the character's left (CCW from above)
var pelvis_drop := 0.0   # m
var head_pitch := 0.0    # rad, small head stabilisation

## Optional second instance after ArmIK: orient palms and relax the source
## locomotion clip's clenched fingers only while making push contact.
var hands_only := false
var hand_weight := 0.0
var hand_side := "" # empty applies the original crate contact to both hands
var hand_surface_normal := Vector3.UP # skeleton space, away from crate
var hand_forward := Vector3.FORWARD  # skeleton space, along contact surface

var _b := {}


func _bone(n: String) -> int:
	if not _b.has(n):
		_b[n] = get_skeleton().find_bone(n)
	return _b[n]


func _rot_global(sk: Skeleton3D, bone: int, q: Quaternion) -> void:
	# Rotate `bone` about its own origin by skeleton-space rotation q.
	var g := sk.get_bone_global_pose(bone)
	var ng := Transform3D(Basis(q) * g.basis, g.origin)
	var p := sk.get_bone_parent(bone)
	var pg := sk.get_bone_global_pose(p) if p >= 0 else Transform3D.IDENTITY
	var local := pg.affine_inverse() * ng
	sk.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if hands_only:
		_pose_contact_hands(sk)
		return
	var up := Vector3.UP
	var fwd := Vector3(0, 0, 1)
	var left := Vector3(1, 0, 0)   # rotating +angle about +X tips +Y toward +Z (forward)
	var pelvis := _bone("pelvis")
	if absf(pelvis_drop) > 0.0005:
		sk.set_bone_pose_position(pelvis, sk.get_bone_pose_position(pelvis) + _root_space_down(sk) * pelvis_drop)
	# Bank + a little of the pitch at the root (pivot = ground point between the feet).
	var root := _bone("root")
	var q_root := Quaternion(fwd, bank) * Quaternion(left, pitch * 0.25)
	if not q_root.is_equal_approx(Quaternion.IDENTITY):
		_rot_global(sk, root, q_root)
	if absf(warp) > 0.0005:
		_rot_global(sk, pelvis, Quaternion(up, warp))
	var spine := ["spine_01", "spine_02", "spine_03", "neck_01"]
	var warp_share := [0.3, 0.3, 0.25, 0.15]
	var pitch_share := [0.3, 0.3, 0.15, 0.0]
	for i in spine.size():
		var b := _bone(spine[i])
		var q := Quaternion(up, -warp * warp_share[i]) * Quaternion(left, pitch * pitch_share[i])
		if i == 3:
			q = q * Quaternion(left, head_pitch - pitch * 0.4)
		if not q.is_equal_approx(Quaternion.IDENTITY):
			_rot_global(sk, b, q)


func _root_space_down(sk: Skeleton3D) -> Vector3:
	# pelvis position is expressed in the root bone's space (Z-up in the source rig)
	var rg := sk.get_bone_global_pose(_bone("root"))
	return rg.basis.inverse() * Vector3.DOWN


func _pose_contact_hands(sk: Skeleton3D) -> void:
	var w := clampf(hand_weight, 0.0, 1.0)
	if w <= 0.0:
		return
	var normal := hand_surface_normal.normalized()
	var forward := hand_forward.slide(normal).normalized()
	if forward.length_squared() < 0.5:
		return
	for sd in ["l", "r"]:
		if not hand_side.is_empty() and sd != hand_side:
			continue
		var hand := _bone("hand_" + sd)
		var index := _bone("index_01_" + sd)
		var pinky := _bone("pinky_01_" + sd)
		if hand < 0 or index < 0 or pinky < 0:
			continue
		# Derive the hand plane from this skeleton's open rest pose instead
		# of assuming wrist axes match the IK target's look_at convention.
		var a := sk.get_bone_rest(index).origin
		var b := sk.get_bone_rest(pinky).origin
		var across := (a - b).normalized()
		var along := ((a + b) * 0.5).slide(across).normalized()
		var out := along.cross(across).normalized()
		# Mirrored palms use opposite handedness at the finger-base line.
		var sign_side := -1.0 if sd == "l" else 1.0
		out *= sign_side
		across *= sign_side
		var source := Basis(out, along, across)
		var target := Basis(normal, forward, normal.cross(forward))
		var current := sk.get_bone_global_pose(hand).basis.get_rotation_quaternion()
		var desired := (target * source.inverse()).get_rotation_quaternion()
		_rot_global(sk, hand, current.slerp(desired, w) * current.inverse())
		for finger in ["index", "middle", "ring", "pinky", "thumb"]:
			for joint in ["01", "02", "03"]:
				var bone := _bone(finger + "_" + joint + "_" + sd)
				if bone >= 0:
					var rest := sk.get_bone_rest(bone).basis.get_rotation_quaternion()
					sk.set_bone_pose_rotation(bone, sk.get_bone_pose_rotation(bone).slerp(rest, w))

		# The UBC thumb is splayed out of the rest palm plane. With the palm
		# facing the box its tip would pierce the surface even with open
		# fingers. Rotate only the thumb base so its open tip meets the palm
		# plane, preserving its lengths and the source rig's natural spread.
		var thumb := _bone("thumb_01_" + sd)
		var tip := _bone("thumb_04_leaf_" + sd)
		if thumb >= 0 and tip >= 0:
			var hand_rest := sk.get_bone_global_rest(hand).affine_inverse()
			var base := (hand_rest * sk.get_bone_global_rest(thumb)).origin
			var end := (hand_rest * sk.get_bone_global_rest(tip)).origin
			var v := end - base
			var height := clampf(-base.dot(out), -v.length(), v.length())
			var tangent := v.slide(out).normalized()
			var aim := tangent * sqrt(maxf(v.length_squared() - height * height, 0.0)) + out * height
			var correction := Quaternion(v.normalized(), aim.normalized())
			var rest := sk.get_bone_rest(thumb).basis.get_rotation_quaternion()
			sk.set_bone_pose_rotation(thumb, sk.get_bone_pose_rotation(thumb).slerp(correction * rest, w))
