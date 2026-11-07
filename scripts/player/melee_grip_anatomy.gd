class_name MeleeGripAnatomy
extends RefCounted
## Experimental UBC handshake grip calibration, pending whole-pose verification.
## The shaft exits the thumb/index web diagonally through the palm.
## Right incline 35 degrees; left incline 25 with fixed opposing-oblique
## roll: sword 135 degrees, axe 105 degrees. Whole-pose verification required.
## Palm +X equality is NOT an anatomical validity condition.
## Do not aim the hand frame at its shoulder independently of the weapon:
## doing so freely spins the edge inside a supposedly closed grip.
## This helper is opt-in for the revised two-hand strike. It does not alter
## existing one-hand poses, fingers, arm IK, armor, or weapon geometry.

const PALM_CONTACT_DISTAL_M := 0.087
const PALM_CONTACT_INWARD_M := 0.025
const MAX_GRIP_ROLL_RADIANS := PI / 18.0 # Additional authored adjustment only.
const WEB_DISTAL_M := 0.080
const WEB_INDEXWARD_M := 0.065
const WEB_DORSAL_M := -0.012
const CONTACT_INDEXWARD_M := 0.020

static func profile(sk: Skeleton3D, side: String) -> Dictionary:
	assert(side in ["l", "r"])
	var hand := sk.find_bone("hand_" + side)
	var index := sk.find_bone("index_01_" + side)
	var pinky := sk.find_bone("pinky_01_" + side)
	var thumb := sk.find_bone("thumb_01_" + side)
	assert(hand >= 0 and index >= 0 and pinky >= 0 and thumb >= 0)
	var inverse_hand := sk.get_bone_global_rest(hand).affine_inverse()
	var index_point := inverse_hand * sk.get_bone_global_rest(index).origin
	var pinky_point := inverse_hand * sk.get_bone_global_rest(pinky).origin
	var thumb_point := inverse_hand * sk.get_bone_global_rest(thumb).origin
	var indexward := (index_point - pinky_point).normalized()
	var distal := ((index_point + pinky_point) * 0.5).slide(indexward).normalized()
	var handedness := -1.0 if side == "l" else 1.0
	var dorsal := distal.cross(indexward).normalized() * handedness
	var source := Basis(dorsal, distal, indexward * handedness)
	# Keep the established cylinder placement. It is a calibrated contact
	# point, NOT evidence that the actual skinned web/fingers do not intersect.
	var contact := distal * PALM_CONTACT_DISTAL_M - dorsal * PALM_CONTACT_INWARD_M
	return {
		"source_frame": source,
		"indexward": indexward,
		"distal": distal,
		"dorsal": dorsal,
		"legacy_grip_local": contact,
		"grip_local": _calibrated_contact(distal, indexward, dorsal, side, 0.018),
		"web_skin_local": distal * WEB_DISTAL_M + indexward * WEB_INDEXWARD_M + dorsal * WEB_DORSAL_M,
		"index_base_local": index_point,
		"pinky_base_local": pinky_point,
		"thumb_base_local": thumb_point,
		"handedness": handedness,
	}

static func hand_basis(sk: Skeleton3D, side: String, weapon_basis: Basis, authored_roll_radians: float = 0.0, weapon_kind: String = "sword") -> Basis:
	var anatomy := profile(sk, side)
	var frame := weapon_basis.orthonormalized()
	var adjustment := clampf(authored_roll_radians, -MAX_GRIP_ROLL_RADIANS, MAX_GRIP_ROLL_RADIANS)
	var roll := (deg_to_rad(105.0 if weapon_kind == "axe" else 135.0) if side == "l" else 0.0) + adjustment
	var beta := incline(side)
	var radial := frame.x * cos(roll) + frame.z * sin(roll)
	var distal := radial * cos(beta) + frame.y * sin(beta)
	var indexward := frame.y * cos(beta) - radial * sin(beta)
	var handedness: float = anatomy.handedness
	var dorsal := distal.cross(indexward).normalized() * handedness
	var target := Basis(dorsal, distal, indexward * handedness)
	return (target * (anatomy.source_frame as Basis).inverse()).orthonormalized()

static func incline(side: String) -> float:
	return deg_to_rad(25.0 if side == "l" else 35.0)

static func _calibrated_contact(distal: Vector3, indexward: Vector3, dorsal: Vector3, side: String, shaft_radius: float) -> Vector3:
	# Measured inside-web skin coordinates from the real closed UBC hand.
	# Put the cylinder one radius toward the palm side of that surface and
	# move down its diagonal line to the established central-grip marker.
	var contact_distal := WEB_DISTAL_M - tan(incline(side)) * (WEB_INDEXWARD_M - CONTACT_INDEXWARD_M)
	return distal * contact_distal + indexward * CONTACT_INDEXWARD_M + dorsal * (WEB_DORSAL_M - shaft_radius)

static func grip_local(sk: Skeleton3D, side: String, shaft_radius: float = 0.018) -> Vector3:
	var a := profile(sk, side)
	return _calibrated_contact(a.distal, a.indexward, a.dorsal, side, shaft_radius)

static func wrist_offset(sk: Skeleton3D, side: String, weapon_basis: Basis, authored_roll_radians: float = 0.0, shaft_radius: float = 0.018, weapon_kind: String = "sword") -> Vector3:
	return -(hand_basis(sk, side, weapon_basis, authored_roll_radians, weapon_kind) * grip_local(sk, side, shaft_radius))

static func wrap_fingers(sk: Skeleton3D, side: String, grip: Vector3, shaft: Vector3, shaft_radius: float = 0.018) -> void:
	# Each finger closes in its own actual flexion plane. Fixed fist angles
	# cannot wrap a diagonal shaft, especially with the ring and little fingers.
	# Invoke after the initial finger curl, before final thumb opposition.
	var a := profile(sk, side)
	var hand := sk.get_bone_global_pose(sk.find_bone("hand_" + side))
	var radial := -(hand.basis * (a.dorsal as Vector3)) * (shaft_radius + 0.006)
	for finger in ["index", "middle", "ring", "pinky"]:
		var base := sk.find_bone(finger + "_01_" + side)
		var end := sk.find_bone(finger + "_04_leaf_" + side)
		var plane_axis := sk.get_bone_global_pose(base).basis.x.normalized()
		var divisor := plane_axis.dot(shaft)
		if absf(divisor) < 0.1: continue
		var height := (sk.get_bone_global_pose(base).origin - grip - radial).dot(plane_axis) / divisor
		var target := grip + radial + shaft * height
		var angles := [1.02, 1.30, 0.92]
		for iteration in 12:
			for joint in [2, 1, 0]:
				var bone := sk.find_bone(finger + "_%02d_" % (joint + 1) + side)
				var current := sk.get_bone_global_pose(bone)
				var axis := current.basis.x.normalized()
				var from := (sk.get_bone_global_pose(end).origin - current.origin).slide(axis).normalized()
				var to := (target - current.origin).slide(axis).normalized()
				var correction := atan2(axis.dot(from.cross(to)), from.dot(to))
				angles[joint] = clampf(angles[joint] + correction, 0.10, 1.90)
				sk.set_bone_pose_rotation(bone, sk.get_bone_rest(bone).basis.get_rotation_quaternion() * Quaternion(Vector3.RIGHT, angles[joint]))
