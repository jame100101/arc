extends "res://tests/test_normal_sortie.gd"
## Starts from an isolated profile earned via M1→M2→M3 using ordinary input.
## No teleport, direct completion, save write, or campaign mutator.
const DEPOT := "res://scenes/maps/depot_yard.tscn"
const DEPOT_ID := "depot_dispatch"
const POWER := "depot_power"
const SEND := "depot_transmitted"
const REWARD := "depot_manifest"
const EARLIER := ["pine_recovery", "pine_relay", "pine_survey"]
const EARLIER_REWARDS := ["pine_recovery_token", "relay_record", "survey_report"]
const VIEW := Vector2i(1280, 800)
const POWER_APPROACH := Vector3(-4, 0, 6.25)
const SEND_APPROACH := Vector3(4, 0, -3.75)
const EXIT := Vector3(0, 0, -11)
var visual_dir := ""
const DepotRoute = preload("res://tests/depot_input_route.gd")
var prior_receipts := 3

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="):
			visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func _same_earlier_rewards(profile: Dictionary) -> bool:
	return DepotRoute._same_earlier_rewards(self, profile)

func deploy_depot() -> bool:
	return await DepotRoute.deploy_depot(self, prior_receipts)

func _pending(events: Array, label: String) -> bool:
	return DepotRoute._pending(self, events, label, prior_receipts)

func _check_gate_blocked(gate: Node3D) -> bool:
	return await DepotRoute._check_gate_blocked(self, gate)

func _prompt(id: String) -> bool:
	return DepotRoute._prompt(self, id)

func _hold_key(tick_count: int) -> void:
	await DepotRoute._hold_key(self, tick_count)

func _release_key() -> void:
	await DepotRoute._release_key(self)

func _progress() -> float:
	return DepotRoute._progress(self)

func _settlement(label: String) -> bool:
	return DepotRoute._settlement(self, label, prior_receipts)

func _capture(file: String) -> bool:
	if visual_dir.is_empty(): return true
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var shot := root.get_texture().get_image()
	if not check(shot != null and not shot.is_empty() and shot.get_size() == VIEW,
		"native 1280×800 frame captured: " + file): return false
	var path := visual_dir.path_join(file)
	var miniature := shot.duplicate() as Image
	miniature.resize(16, 10, Image.INTERPOLATE_LANCZOS)
	var low := 1.0
	var high := 0.0
	for x in miniature.get_width():
		for y in miniature.get_height():
			var value := miniature.get_pixel(x, y).get_luminance()
			low = minf(low, value)
			high = maxf(high, value)
	var saved := shot.save_png(path)
	var read_back := Image.new()
	return check(high - low >= 0.04 and saved == OK and read_back.load(path) == OK and read_back.get_size() == VIEW,
		"verified rendered evidence: " + file, {"luminance": high-low, "error": saved})

func drive_depot(leave_during_dwell := false) -> bool:
	return await DepotRoute.drive_depot(self, leave_during_dwell, prior_receipts, _capture, _saved_abandon)

func drive_redeploy() -> bool:
	var gate := mission.get_node_or_null("Gate") as Node3D
	if not check(gate != null, "redeploy check finds physical gate"): return false
	var closed_height := gate.global_position.y
	if not await move_to(Vector3(0,0,6.25), "south transfer lane", 0.30): return false
	if not await move_to(POWER_APPROACH, "power control before redeploy", 0.30) or not _prompt(POWER): return false
	await _hold_key(120)
	await _release_key()
	await ticks(40)
	if not _pending([POWER], "pre-redeploy attempt has a real committed power event"): return false
	if not check(gate.global_position.y - closed_height >= 3.2, "gate has raised before redeploy"): return false
	if not await pause_redeploy(): return false
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	if not check(active.get("mission_id") == DEPOT_ID and active.get("interactions", []).is_empty()
		and not active.get("extraction_confirmed", false) and profile.get("receipts", {}).size() == 4
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0
		and is_equal_approx(gate.global_position.y, closed_height)
		and not mission.get_ui_state().get("powered", true) and _progress() <= 0.001
		and absf(player.global_position.z - 10.0) < 0.5,
		"actual restart resets gate, old interaction and extraction without paying",
		{"height": gate.global_position.y, "active": active, "position": str(player.global_position)}):
		return false
	return await _check_gate_blocked(gate)

func _saved_abandon() -> bool:
	var p := snapshot()
	var records: Dictionary = p.get("receipts", {})
	var row: Dictionary = records.get("sortie-4", {})
	return check(_same_earlier_rewards(p) and records.size() == 4 and p.get("active", {}).is_empty()
		and row.get("mission_id") == DEPOT_ID and row.get("outcome") == "abandoned" and row.get("rewards", {}).is_empty()
		and not DEPOT_ID in p.get("completed_missions", []) and not "floodway_transit" in p.get("unlocked_missions", [])
		and int(p.get("stash", {}).get(REWARD, 0)) == 0
		and current_scene.status_label.text.contains("已放弃"),
		"front menu and profile reflect the exact unpaid abandoned Depot", {"receipt":row})

func _retained_abandon() -> bool:
	var r: Dictionary = snapshot().get("receipts", {}).get("sortie-4", {})
	return check(r.get("mission_id") == DEPOT_ID and r.get("outcome") == "abandoned" and r.get("rewards", {}).is_empty()
		and snapshot().get("active", {}).is_empty() and "floodway_transit" in snapshot().get("unlocked_missions", []),
		"the first attempt remains unpaid and only later completion unlocks Floodway", {"old_receipt":r})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key, false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"mode": mode, "steps": evidence, "failures": failures,
				"method": "real menu and depot scene; synthetic mouse and WASD/E keys; observed physics, objective gates and profile only"}, "  "))
			file.close()
	print("DEPOT_INPUT_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280,720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"visual evidence has an active renderer and an output directory"):
			finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"locked":
			check(not DEPOT_ID in snapshot().get("unlocked_missions", [])
				and not current_scene.entries.any(func(entry): return entry.get("mission_id", "") == DEPOT_ID),
				"without M3 settlement the switchyard is not selectable")
		"depot", "grounded":
			if await deploy_depot() and await drive_depot() and _settlement("first depot success grants one dispatch reward"):
				if not visual_dir.is_empty():
					var button := find_settlement_return()
					if not check(button != null and button.name == "CampaignReturn" and button.is_visible_in_tree(),
						"actual settlement visible before screenshot") or not await _capture("02-depot-settlement.png"): finish(); return
				await return_after_settlement()
		"dwell-return":
			if await deploy_depot(): await drive_depot(true)
		"dwell-fresh-retry":
			prior_receipts = 4
			if _saved_abandon() and await deploy_depot() \
				and _pending([], "fresh deployment inherits no prior objective or exit progress") \
				and await drive_depot() and _settlement("one fresh clear pays exactly one manifest") \
				and _retained_abandon():
				await return_after_settlement()
		"dwell-read":
			prior_receipts = 4
			_settlement("new process reads exact one fresh Depot reward")
			_retained_abandon()
		"restart":
			if await deploy_depot(): await drive_redeploy()
		"read":
			_settlement("fresh process recovers the depot receipt and the earlier three rewards unchanged")
		_:
			check(false, "unknown depot mode " + mode)
	finish()
