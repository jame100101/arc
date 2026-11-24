extends "res://tests/test_ridge_input.gd"
## Optional real-menu route. Only existing game input entry points progress the side contract.
const SIDE := "ridge_signal_cache"
const ARCHIVE := "ridge_signal_archive"
const RECOVERED_GEAR_KEY := "pulse_projector"
const DISABLED := "ridge_jammer_disabled"
const SAMPLED := "ridge_signal_sampled"
const RidgeSignalRoute = preload("res://tests/ridge_signal_route.gd")
var _start_receipts := 0
var _start_reward := 0
var _start_gear := 0
var _sortie_id := ""
var _spawn_health := 0

func _base_m6(p: Dictionary) -> bool:
	return _earlier(p) and ID in p.get("completed_missions", []) and int(p.get("stash", {}).get(REWARD, 0)) == 1

func _deploy_signal(carry_recovered := false) -> bool:
	return await RidgeSignalRoute._deploy_signal(self, carry_recovered)

func _no_main_wave() -> bool:
	return RidgeSignalRoute._no_main_wave(self)

func _pending_signal(events: Array, label: String) -> bool:
	return RidgeSignalRoute._pending_signal(self, events, label)

func _fire_at_jammer(jammer: Node3D) -> bool:
	return await RidgeSignalRoute._fire_at_jammer(self, jammer)

func _run_sample(test_negative: bool) -> bool:
	return await RidgeSignalRoute._run_sample(self, test_negative)

func _run_exit() -> bool:
	return await RidgeSignalRoute._run_exit(self)

func _receipt(outcome: String, amount: int, gear_delta := 0) -> bool:
	return RidgeSignalRoute._receipt(self, outcome, amount, gear_delta)

func _enemy_signal_failure() -> bool:
	if not await _grounded(RELAY, "scanner inside the live jammer reach"): return false
	var jammer: Node3D = mission.get("side_jammer")
	if not check(is_instance_valid(jammer) and not jammer.is_disabled(), "live jammer begins failure route"): return false
	for i in 3500:
		if paused: break
		await ticks()
	var hp := int(mission.get_player_stats().get("health", -1))
	if not check(paused and hp <= 0 and jammer.landed_pulses > 0, "actual jammer pulses can fail optional sortie without simulated damage",
		{"hp": hp, "landed_pulses": jammer.landed_pulses}): return false
	if not _receipt("failed", 0): return false
	if not await return_after_settlement() or not await _deploy_signal(): return false
	var fresh: Node3D = mission.get("side_jammer")
	return check(is_instance_valid(fresh) and not fresh.is_disabled() and fresh.landed_pulses == 0,
		"ordinary retry loaded a fresh jammer and no optional waves") \
		and _pending_signal([], "actual retry has no carried objective or payout")

func _read_signal() -> void:
	var p := snapshot()
	var positive := 0
	for row: Dictionary in p.get("receipts", {}).values():
		if row.get("mission_id") == SIDE and row.get("outcome") == "extracted" and int(row.get("rewards", {}).get(ARCHIVE, 0)) == 1:
			positive += 1
	check(_base_m6(p) and SIDE in p.get("completed_missions", []) and p.get("active", {}).is_empty()
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == 1 and positive == 1,
		"fresh process reads exactly one side archive while preserving the six main clears", {"paid_receipts": positive, "stash": p.get("stash")})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key, false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"mode": mode, "steps": evidence, "failures": failures,
				"method": "normal menu/WASD/E/LMB and camera seam; authenticated roster, hold, exit and durable receipt"}, "  "))
			file.close()
	print("RIDGE_SIGNAL_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280, 720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"side capture has active renderer and output directory"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"locked":
			var p := snapshot()
			check(not _base_m6(p) and not SIDE in p.get("unlocked_missions", [])
				and not current_scene.entries.any(func(entry): return entry.get("mission_id", "") == SIDE),
				"without M6 settlement the optional contract is not selectable")
		"side":
			if await _deploy_signal() and await _run_sample(true) and await _run_exit() and _receipt("extracted", 1):
				if not await _capture("02-signal-settlement.png"): finish(); return
				await return_after_settlement()
		"replay":
			if await _deploy_signal() and await _run_sample(false) and await _run_exit() and _receipt("extracted", 0):
				await return_after_settlement()
		"failure":
			if await _deploy_signal(): await _enemy_signal_failure()
		"abandon":
			if await _deploy_signal() and await _run_sample(false) and await abandon(): _receipt("abandoned", 0)
		"read":
			_read_signal()
		_:
			check(false, "unknown optional ridge mode " + mode)
	finish()
