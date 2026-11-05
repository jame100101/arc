extends "res://tests/run_tests.gd"
## Continuous final-pose samples, including every tread edge (not just end poses).
func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts")
	await tick(5)
	for spec in [["walk", true], ["jog", false]]:
		await place(Vector3(L.STAIR_X, 0.02, L.STAIR_Z0 + 1.5))
		if spec[1]:
			press("walk_toggle"); await tick(); release("walk_toggle")
		press("move_forward")
		await _sample_stairs(spec[0], 8.0 if spec[1] else 4.0)
		release_all()
	print("SUMMARY|hz=%d|pass=%d|fail=%d" % [hz, passes, fails])
	quit(0 if fails == 0 else 1)

func _sample_stairs(label: String, duration: float) -> void:
	var am: Node = pc.get_node("Model")
	var history: Array = []
	var worst := {}
	var vertical := 0.0
	var prev_cd := [false, false]
	var breaks := 0
	var reversals := 0
	var prev_root := 0.0
	var prev_cap := 0.0
	var out := FileAccess.open("res://artifacts/stairs_%s_%d.csv" % [label,hz], FileAccess.WRITE)
	out.store_line("frame,z,cap_y,visual_y,pelvis_y,foot_l_y,foot_r_y,pelvis_off,ground_l,ground_r,planted_l,planted_r,cooldown_l,cooldown_r")
	for n in secs(duration):
		await tick()
		var cur := {}
		for b in ["pelvis", "foot_l", "foot_r", "calf_l", "calf_r"]:
			cur[b] = am.get_final_bone_world(b)
		cur["visual"] = am._final_xf.origin
		history.append(cur)
		if history.size() > 3: history.pop_front()
		if n > secs(0.4) and history.size() == 3:
			for b in cur:
				var d2: float = (history[2][b] - 2.0 * history[1][b] + history[0][b]).length()
				worst[b] = maxf(worst.get(b,0.0), d2)
			vertical = maxf(vertical, absf(history[2]["visual"].y - 2.0 * history[1]["visual"].y + history[0]["visual"].y))
			var dy: float = cur["visual"].y - prev_root
			var cy: float = pc.global_position.y - prev_cap
			if pc.global_position.z > -7.0 and dy < -0.025 and cy >= -0.002: reversals += 1
		prev_root = cur["visual"].y
		prev_cap = pc.global_position.y
		for i in 2:
			if am.foot_ik.cooldown[i] and not prev_cd[i]: breaks += 1
			prev_cd[i] = am.foot_ik.cooldown[i]
		out.store_line("%d,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%s,%s,%s,%s" % [n,pc.global_position.z,pc.global_position.y,cur["visual"].y,cur["pelvis"].y,cur["foot_l"].y,cur["foot_r"].y,am.foot_ik.pelvis_off,am.foot_ik.ground_s[0],am.foot_ik.ground_s[1],am.foot_ik.planted[0],am.foot_ik.planted[1],am.foot_ik.cooldown[0],am.foot_ik.cooldown[1]])
	for b in worst: metric(label+"_"+b+"_max_d2_m",worst[b])
	metric(label+"_lock_breaks",breaks)
	metric(label+"_upward_wrong_way_frames",reversals)
	metric(label+"_visual_vertical_max_d2_m",vertical)
	# Compare velocity discontinuities across sample rates, not unscaled
	# per-frame displacement. The full-3D root also includes collision braking.
	var rate_scale := 60.0 / hz
	check(label+"_stairs_continuous", vertical < 0.03 * rate_scale and worst.get("pelvis",1.0) < 0.06 * rate_scale, str(worst))
	check(label+"_knees_do_not_flip", maxf(worst.get("calf_l",1.0),worst.get("calf_r",1.0)) < 0.23 * rate_scale, str(worst))
	check(label+"_no_step_down_before_up",reversals == 0,"wrong way frames=%d" % reversals)
	check(label+"_no_relock_chatter",breaks <= 5,"breaks=%d" % breaks)
