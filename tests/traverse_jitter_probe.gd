extends "res://tests/run_tests.gd"
## Continuous final rendered bone trajectories, including entry and exit.
var recording := false
var samples: Array = []
func tick(n := 1) -> void:
	for i in n:
		await physics_frame
		if recording:
			var row := {"state": pc.get_state_name(), "u": _anim.get_traverse_progress(), "offset": [_anim._tr_off, _anim._tr_fwd_off], "bones": {}}
			for b in POP_BONES:
				var p: Vector3 = _anim.get_final_bone_world(b)
				row.bones[b] = [p.x, p.y, p.z]
			samples.append(row)
func _run() -> void:
	await tick(5)
	_anim = pc.get_node("Model")
	for kind in ["vault", "mantle"]:
		samples = []
		if kind == "vault":
			await place(Vector3(L.VAULT_X, 0.02, L.VAULT_Z + 3.0))
			press("move_forward")
			await walk_until_z(L.VAULT_Z + 1.0, 2.0)
		else:
			await place(Vector3(L.MANTLE_X, 0.02, L.MANTLE_Z + 1.0))
			press("move_forward")
			await tick(secs(0.4))
		recording = true
		press("jump")
		await tick(secs(1.7))
		recording = false
		print("TRAJECTORY|", kind, "|", JSON.stringify(samples))
		var max_jump := 0.0
		for bone in POP_BONES:
			var peak := 0.0
			for i in range(2, samples.size()):
				var a: Array = samples[i - 2].bones[bone]
				var b: Array = samples[i - 1].bones[bone]
				var c: Array = samples[i].bones[bone]
				var d := Vector3(c[0] - 2.0 * b[0] + a[0], c[1] - 2.0 * b[1] + a[1], c[2] - 2.0 * b[2] + a[2]).length()
				peak = maxf(peak, d)
			metric(kind + "_" + bone + "_max_d2_m", peak)
			max_jump = maxf(max_jump, peak * hz)
		check(kind + "_continuous_pose", max_jump < 12.0, "entire entry/action/exit velocity jump %.3f m/s" % max_jump)
		var monotone := true
		var previous := pc.traverse_position_at(0.0)
		for i in range(1, 201):
			var p := pc.traverse_position_at(float(i) / 200.0)
			monotone = monotone and (p - previous).dot(pc._tr_dir) >= -0.00001
			previous = p
		check(kind + "_path_monotone", monotone and pc.traverse_position_at(1.0).distance_to(pc._tr_points[2]) < 0.00001, "no reversal or endpoint overshoot")
		release_all()
		await tick(secs(0.5))
	print("SUMMARY|hz=%d|pass=%d|fail=%d" % [hz, passes, fails])
	quit(0 if fails == 0 else 1)
