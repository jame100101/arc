extends "res://tests/run_tests.gd"
## Independent regression: retain the original 112 checks unchanged.
## godot --headless --fixed-fps 60 -s res://tests/test_push_hand_contact.gd -- --hz=60
## Add --raw to disable only the new hand-contact modifier for an A/B baseline.

func _run() -> void:
	await tick(5)
	var am: Node = pc.get_node("Model")
	if "--raw" in OS.get_cmdline_user_args():
		am.push_hand_pose.active = false
	print("INFO|hand_contact_hz=%d|raw=%s" % [hz, "--raw" in OS.get_cmdline_user_args()])
	check("original_rig_preserved", am.skeleton.get_bone_count() == 65 and am.anim_tree.active and am.foot_ik != null and am.arm_ik != null and am.arm_ik_r != null)
	for crate in ["Crate2", "Crate5", "Crate1"]:
		await _check_hand_contact(am, main.get_node("Props/" + crate), crate)
	release_all()
	await tick(secs(1.0))
	check("push_hand_release", is_zero_approx(am.push_hand_pose.hand_weight), "contact weight=%.5f" % am.push_hand_pose.hand_weight)
	var index: int = am.skeleton.find_bone("index_02_l")
	var parent: int = am.skeleton.get_bone_parent(index)
	var local: Transform3D = am._final_pose[parent].affine_inverse() * am._final_pose[index]
	var rest: Transform3D = am.skeleton.get_bone_rest(index)
	var restored_curl := rad_to_deg(local.basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion()))
	check("source_hand_pose_restored", restored_curl > 20.0, "source index curl=%.2fdeg" % restored_curl)
	# Seed real contact again, then teleport only 10 cm: this exercises the
	# explicit hook, not the animator's >2 m distance fallback.
	var heavy: RigidBody3D = main.get_node("Props/Crate5")
	await place(heavy.global_position + Vector3(0, 0.02 - heavy.global_position.y, 2.0))
	press("move_forward")
	await tick(secs(1.5))
	check("teleport_push_precondition", am.push_w > 0.99, "push weight=%.3f" % am.push_w)
	release_all()
	pc.teleport(pc.global_position + Vector3(0.1, 0, 0), pc.facing_yaw)
	check("teleport_clears_hand_contact", is_zero_approx(am.push_w) and is_zero_approx(am.push_hand_pose.hand_weight) and am._push_body == null and is_zero_approx(am.hand_ik_weight), "push=%.3f palm=%.3f arm=%.3f" % [am.push_w, am.push_hand_pose.hand_weight, am.hand_ik_weight])
	print("SUMMARY|hz=%d|pass=%d|fail=%d" % [hz, passes, fails])
	quit(0 if fails == 0 else 1)


func _check_hand_contact(am: Node, crate: RigidBody3D, label: String) -> void:
	await place(crate.global_position + Vector3(0, 0.02 - crate.global_position.y, 2.0))
	await tick(secs(0.5))
	press("move_forward")
	var samples := 0
	var clearance := INF
	var farthest := -INF
	var open_error := 0.0
	var wrist_error := 0.0
	var tangent_error := 0.0
	for frame in secs(2.5):
		await tick()
		if frame < secs(1.2) or not pc.is_pushing or am.push_w < 0.999:
			continue
		samples += 1
		var normal: Vector3 = am.push_face.normal if am._push_tall else Vector3.UP
		var plane_point: Vector3 = am.push_hand_t[0] - normal * (0.04 if am._push_tall else 0.03)
		for sd in ["l", "r"]:
			var side := 0 if sd == "l" else 1
			wrist_error = maxf(wrist_error, am.get_final_bone_world("hand_" + sd).distance_to(am.push_hand_t[side]))
			for finger in ["index", "middle", "ring", "pinky", "thumb"]:
				for joint in ["01", "02", "03", "04_leaf"]:
					var bn: String = finger + "_" + joint + "_" + sd
					var b: int = am.skeleton.find_bone(bn)
					var pos: Vector3 = am.get_final_bone_world(bn)
					var gap := (pos - plane_point).dot(normal)
					clearance = minf(clearance, gap)
					farthest = maxf(farthest, gap)
					if finger != "thumb" and joint != "04_leaf":
						var p: int = am.skeleton.get_bone_parent(b)
						var local: Transform3D = am._final_pose[p].affine_inverse() * am._final_pose[b]
						var rest: Transform3D = am.skeleton.get_bone_rest(b)
						open_error = maxf(open_error, rad_to_deg(local.basis.get_rotation_quaternion().angle_to(rest.basis.get_rotation_quaternion())))
			var along: Vector3 = am.get_final_bone_world("middle_04_leaf_" + sd) - am.get_final_bone_world("middle_01_" + sd)
			tangent_error = maxf(tangent_error, absf(along.normalized().dot(normal)))
	release_all()
	metric(label + "_finger_clearance_min_m", clearance)
	metric(label + "_finger_clearance_max_m", farthest)
	metric(label + "_finger_open_error_deg", open_error)
	metric(label + "_palm_tangent_error", tangent_error)
	metric(label + "_wrist_target_error_m", wrist_error)
	check(label + "_open_contact", samples > hz / 2 and open_error < 1.0 and tangent_error < 0.05 and clearance > -0.01 and farthest < 0.07 and wrist_error < 0.04, "samples=%d finger gap=%.4f..%.4fm curl=%.2fdeg tangent=%.3f wrist=%.4fm" % [samples, clearance, farthest, open_error, tangent_error, wrist_error])
