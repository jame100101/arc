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
var prior_receipts := 3

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="):
			visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func _same_earlier_rewards(profile: Dictionary) -> bool:
	for completed in EARLIER:
		if not completed in profile.get("completed_missions", []):
			return false
	for reward in EARLIER_REWARDS:
		if int(profile.get("stash", {}).get(reward, 0)) != 1:
			return false
	return true

func deploy_depot() -> bool:
	var profile := snapshot()
	if not check(_same_earlier_rewards(profile)
		and DEPOT_ID in profile.get("unlocked_missions", [])
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0
		and profile.get("receipts", {}).size() == prior_receipts and profile.get("active", {}).is_empty(),
		"genuine earlier sorties unlocked Depot without granting its reward"): return false
	var menu := current_scene
	var row := get_button_named("Map_campaign")
	var next := get_button_named("MissionNext")
	if not check(await click(row) and menu.entries[menu.selected].id == "pine_relay",
		"actual compact mission row selects relay"): return false
	for target: String in ["pine_survey", DEPOT_ID]:
		if not check(await click(next) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual Next selects " + target): return false
	if not check(await click(menu.start_button) and await wait_scene(DEPOT),
		"actual Start loads the independently authored depot scene"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	return check(player.input_enabled and not paused and player.is_on_floor()
		and absf(player.global_position.x) < 0.4 and absf(player.global_position.z - 10.0) < 0.5
		and snapshot().get("active", {}).get("mission_id") == DEPOT_ID,
		"depot entry binds the intended campaign on grounded spawn", {"spawn": str(player.global_position)})

func _pending(events: Array, label: String) -> bool:
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	var state: Dictionary = mission.get_ui_state()
	return check(active.get("mission_id") == DEPOT_ID and active.get("interactions", []) == events
		and not active.get("extraction_confirmed", false) and not state.get("completed", false)
		and float(state.get("extraction", 0.0)) <= 0.001
		and profile.get("receipts", {}).size() == prior_receipts and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		label, {"active": active, "extraction": state.get("extraction", -1.0)})

func _check_gate_blocked(gate: Node3D) -> bool:
	if not await move_to(Vector3(0,0,2.4), "south side of locked gate", 0.25): return false
	var gate_collision := false
	push_key(KEY_W, true)
	for frame in 75:
		await ticks()
		for i in player.get_slide_collision_count():
			if player.get_slide_collision(i).get_collider() == gate:
				gate_collision = true
	push_key(KEY_W, false)
	await ticks(8)
	return check(gate_collision and player.is_on_floor() and player.global_position.z > 0.0 and player.global_position.z < 1.5,
		"W presses into the actual gate shape without crossing it", {"position": str(player.global_position), "collision": gate_collision})

func _prompt(id: String) -> bool:
	var state: Dictionary = mission.get_ui_state()
	return check(state.get("interaction_id") == id and state.get("interaction_ready", false),
		"real HUD interaction available: " + id,
		{"prompt": state.get("interaction_id", ""), "position": str(player.global_position)})

func _hold_key(tick_count: int) -> void:
	push_key(KEY_E, true)
	await ticks(tick_count)

func _release_key() -> void:
	push_key(KEY_E, false)
	await ticks(5)

func _progress() -> float:
	return float(mission.get_ui_state().get("interaction_progress", 0.0))

func _settlement(label: String) -> bool:
	var profile := snapshot()
	var found := 0
	var receipts: Dictionary = profile.get("receipts", {})
	var receipt: Dictionary = campaign.get("receipt")
	for entry: Dictionary in receipts.values():
		if entry.get("mission_id") == DEPOT_ID and entry.get("outcome") == "extracted":
			found += 1
	var rewards: Dictionary = receipt.get("rewards", {})
	return check(_same_earlier_rewards(profile) and receipts.size() == prior_receipts + 1 and found == 1
		and profile.get("active", {}).is_empty() and DEPOT_ID in profile.get("completed_missions", [])
		and receipt.get("mission_id") == DEPOT_ID and receipt.get("outcome") == "extracted"
		and rewards.size() == 1 and int(rewards.get(REWARD, 0)) == 1
		and int(profile.get("stash", {}).get(REWARD, 0)) == 1,
		label, {"receipt": receipt, "receipts": receipts.size(), "stash": profile.get("stash", {})})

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
	var gate := mission.get_node_or_null("Gate") as Node3D
	if not check(gate != null, "scene owns named physical gate"): return false
	var gate_height := gate.global_position.y
	if not await _check_gate_blocked(gate): return false
	if not await _capture("01-depot-locked-gate.png"): return false
	if not await move_to(Vector3(0,0,6.25), "south transfer lane", 0.30): return false
	if not await move_to(POWER_APPROACH, "power control", 0.30) or not _prompt(POWER): return false
	await _hold_key(25)
	if not check(_progress() > 0.05 and _progress() < 0.85, "a partial real E hold is visible but insufficient",
		{"progress": _progress()}): return false
	if not _pending([], "partial power hold cannot create an objective record"): return false
	await _release_key()
	if not check(_progress() <= 0.001 and is_equal_approx(gate.global_position.y, gate_height),
		"releasing E resets the timer and leaves the gate in place", {"progress": _progress()}): return false
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER], "only stable uninterrupted power hold records the first event"): return false
	await ticks(65)
	if not check(gate.global_position.y - gate_height >= 3.2, "powered gate physically raises above the walkway",
		{"height_change": gate.global_position.y - gate_height}): return false
	if not await move_to(Vector3(0,0,6.25), "south transfer lane back", 0.30): return false
	if not await move_to(Vector3(0,0,-3.75), "north side through raised gate", 0.30): return false
	if not await move_to(EXIT, "exit before dispatch", 0.45): return false
	await ticks(205)
	if not _pending([POWER], "standing in the actual exit for >3s before dispatch does not extract"): return false
	if not await move_to(Vector3(0,0,-3.75), "return lane toward dispatch", 0.30): return false
	if not await move_to(SEND_APPROACH, "north dispatch control", 0.30) or not _prompt(SEND): return false
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER, SEND], "real dispatch hold records the ordered second event without paying yet"): return false
	if not await move_to(Vector3(0,0,-3.75), "exit approach lane", 0.30): return false
	if not await move_to(EXIT, "authorized exit", 0.45): return false
	await ticks(65)
	var countdown := float(mission.get_ui_state().get("extraction", 0.0))
	if not check(countdown > 0.1 and countdown < 0.95,
		"entering the activated physical zone starts a dwell, not instant settlement", {"countdown": countdown}): return false
	if leave_during_dwell:
		var profile := snapshot()
		var active: Dictionary = profile.get("active", {})
		if not check(active.get("interactions", []) == [POWER, SEND] and not active.get("extraction_confirmed", false)
			and int(profile.get("stash", {}).get(REWARD, 0)) == 0 and not "floodway_transit" in profile.get("unlocked_missions", []),
			"both committed objectives and partial dwell are still unpaid", {"dwell":countdown,"active":active}):
			return false
		return await abandon() and _saved_abandon()
	if mode == "grounded" and not await interrupt_exit_dwell_with_jump(1.75, 0.55): return false
	# Wait by process frame, not physics, so a success-induced pause cannot hang the test.
	for i in 205:
		if paused: break
		await ticks()
	return check(mission.get_ui_state().get("completed", false) and paused,
		"standing in the normal zone triggered actual completion and settlement")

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
