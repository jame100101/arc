extends RefCounted
## Reused actual-input Depot acceptance. No production state mutations.
const DEPOT := "res://scenes/maps/depot_yard.tscn"
const DEPOT_ID := "depot_dispatch"
const POWER := "depot_power"
const SEND := "depot_transmitted"
const REWARD := "depot_manifest"
const EARLIER := ["pine_recovery", "pine_relay", "pine_survey"]
const EARLIER_REWARDS := ["pine_recovery_token", "relay_record", "survey_report"]
const POWER_APPROACH := Vector3(-4, 0, 6.25)
const SEND_APPROACH := Vector3(4, 0, -3.75)
const EXIT := Vector3(0, 0, -11)

static func _same_earlier_rewards(t: Variant, profile: Dictionary) -> bool:
	for completed in EARLIER:
		if not completed in profile.get("completed_missions", []):
			return false
	for reward in EARLIER_REWARDS:
		if int(profile.get("stash", {}).get(reward, 0)) != 1:
			return false
	return true


static func deploy_depot(t: Variant, prior_receipts: int) -> bool:
	var profile: Dictionary = t.snapshot()
	if not t.check(_same_earlier_rewards(t, profile)
		and DEPOT_ID in profile.get("unlocked_missions", [])
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0
		and profile.get("receipts", {}).size() == prior_receipts and profile.get("active", {}).is_empty(),
		"genuine earlier sorties unlocked Depot without granting its reward"): return false
	var menu: Variant = t.current_scene
	var row: Button = t.get_button_named("Map_campaign")
	var next: Button = t.get_button_named("MissionNext")
	if not t.check(await t.click(row) and menu.entries[menu.selected].id == "pine_relay",
		"actual compact mission row selects relay"): return false
	for target: String in ["pine_survey", DEPOT_ID]:
		if not t.check(await t.click(next) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual Next selects " + target): return false
	if not t.check(await t.click(menu.start_button) and await t.wait_scene(DEPOT),
		"actual Start loads the independently authored depot scene"): return false
	t.mission = t.current_scene
	t.player = t.mission.get_node("Player")
	await t.ticks(12)
	return t.check(t.player.input_enabled and not t.paused and t.player.is_on_floor()
		and absf(t.player.global_position.x) < 0.4 and absf(t.player.global_position.z - 10.0) < 0.5
		and t.snapshot().get("active", {}).get("mission_id") == DEPOT_ID,
		"depot entry binds the intended campaign on grounded spawn", {"spawn": str(t.player.global_position)})


static func _pending(t: Variant, events: Array, label: String, prior_receipts: int) -> bool:
	var profile: Dictionary = t.snapshot()
	var active: Dictionary = profile.get("active", {})
	var state: Dictionary = t.mission.get_ui_state()
	return t.check(active.get("mission_id") == DEPOT_ID and active.get("interactions", []) == events
		and not active.get("extraction_confirmed", false) and not state.get("completed", false)
		and float(state.get("extraction", 0.0)) <= 0.001
		and profile.get("receipts", {}).size() == prior_receipts and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		label, {"active": active, "extraction": state.get("extraction", -1.0)})


static func _check_gate_blocked(t: Variant, gate: Node3D) -> bool:
	if not await t.move_to(Vector3(0,0,2.4), "south side of locked gate", 0.25): return false
	var gate_collision := false
	t.push_key(KEY_W, true)
	for frame in 75:
		await t.ticks()
		for i in t.player.get_slide_collision_count():
			if t.player.get_slide_collision(i).get_collider() == gate:
				gate_collision = true
	t.push_key(KEY_W, false)
	await t.ticks(8)
	return t.check(gate_collision and t.player.is_on_floor() and t.player.global_position.z > 0.0 and t.player.global_position.z < 1.5,
		"W presses into the actual gate shape without crossing it", {"position": str(t.player.global_position), "collision": gate_collision})


static func _prompt(t: Variant, id: String) -> bool:
	var state: Dictionary = t.mission.get_ui_state()
	return t.check(state.get("interaction_id") == id and state.get("interaction_ready", false),
		"real HUD interaction available: " + id,
		{"prompt": state.get("interaction_id", ""), "position": str(t.player.global_position)})


static func _hold_key(t: Variant, tick_count: int) -> void:
	t.push_key(KEY_E, true)
	await t.ticks(tick_count)


static func _release_key(t: Variant) -> void:
	t.push_key(KEY_E, false)
	await t.ticks(5)


static func _progress(t: Variant) -> float:
	return float(t.mission.get_ui_state().get("interaction_progress", 0.0))


static func _settlement(t: Variant, label: String, prior_receipts: int) -> bool:
	var profile: Dictionary = t.snapshot()
	var found := 0
	var receipts: Dictionary = profile.get("receipts", {})
	var receipt: Dictionary = t.campaign.get("receipt")
	for entry: Dictionary in receipts.values():
		if entry.get("mission_id") == DEPOT_ID and entry.get("outcome") == "extracted":
			found += 1
	var rewards: Dictionary = receipt.get("rewards", {})
	return t.check(_same_earlier_rewards(t, profile) and receipts.size() == prior_receipts + 1 and found == 1
		and profile.get("active", {}).is_empty() and DEPOT_ID in profile.get("completed_missions", [])
		and receipt.get("mission_id") == DEPOT_ID and receipt.get("outcome") == "extracted"
		and rewards.size() == 1 and int(rewards.get(REWARD, 0)) == 1
		and int(profile.get("stash", {}).get(REWARD, 0)) == 1,
		label, {"receipt": receipt, "receipts": receipts.size(), "stash": profile.get("stash", {})})


static func drive_depot(t: Variant, leave_during_dwell: bool, prior_receipts: int, capture: Callable, retained_abandon: Callable) -> bool:
	var gate := t.mission.get_node_or_null("Gate") as Node3D
	if not t.check(gate != null, "scene owns named physical gate"): return false
	var gate_height := gate.global_position.y
	if not await _check_gate_blocked(t, gate): return false
	if not await capture.call("01-depot-locked-gate.png"): return false
	if not await t.move_to(Vector3(0,0,6.25), "south transfer lane", 0.30): return false
	if not await t.move_to(POWER_APPROACH, "power control", 0.30) or not _prompt(t, POWER): return false
	await _hold_key(t, 25)
	if not t.check(_progress(t) > 0.05 and _progress(t) < 0.85, "a partial real E hold is visible but insufficient",
		{"progress": _progress(t)}): return false
	if not _pending(t, [], "partial power hold cannot create an objective record", prior_receipts): return false
	await _release_key(t)
	if not t.check(_progress(t) <= 0.001 and is_equal_approx(gate.global_position.y, gate_height),
		"releasing E resets the timer and leaves the gate in place", {"progress": _progress(t)}): return false
	await _hold_key(t, 75)
	await _release_key(t)
	if not _pending(t, [POWER], "only stable uninterrupted power hold records the first event", prior_receipts): return false
	await t.ticks(65)
	if not t.check(gate.global_position.y - gate_height >= 3.2, "powered gate physically raises above the walkway",
		{"height_change": gate.global_position.y - gate_height}): return false
	if not await t.move_to(Vector3(0,0,6.25), "south transfer lane back", 0.30): return false
	if not await t.move_to(Vector3(0,0,-3.75), "north side through raised gate", 0.30): return false
	if not await t.move_to(EXIT, "exit before dispatch", 0.45): return false
	await t.ticks(205)
	if not _pending(t, [POWER], "standing in the actual exit for >3s before dispatch does not extract", prior_receipts): return false
	if not await t.move_to(Vector3(0,0,-3.75), "return lane toward dispatch", 0.30): return false
	if not await t.move_to(SEND_APPROACH, "north dispatch control", 0.30) or not _prompt(t, SEND): return false
	await _hold_key(t, 75)
	await _release_key(t)
	if not _pending(t, [POWER, SEND], "real dispatch hold records the ordered second event without paying yet", prior_receipts): return false
	if not await t.move_to(Vector3(0,0,-3.75), "exit approach lane", 0.30): return false
	if not await t.move_to(EXIT, "authorized exit", 0.45): return false
	await t.ticks(65)
	var countdown := float(t.mission.get_ui_state().get("extraction", 0.0))
	if not t.check(countdown > 0.1 and countdown < 0.95,
		"entering the activated physical zone starts a dwell, not instant settlement", {"countdown": countdown}): return false
	if leave_during_dwell:
		var profile: Dictionary = t.snapshot()
		var active: Dictionary = profile.get("active", {})
		if not t.check(active.get("interactions", []) == [POWER, SEND] and not active.get("extraction_confirmed", false)
			and int(profile.get("stash", {}).get(REWARD, 0)) == 0 and not "floodway_transit" in profile.get("unlocked_missions", []),
			"both committed objectives and partial dwell are still unpaid", {"dwell":countdown,"active":active}):
			return false
		return await t.abandon() and retained_abandon.call()
	if t.mode in ["grounded", "first-four"] and not await t.interrupt_exit_dwell_with_jump(1.75, 0.55): return false
	# Wait by process frame, not physics, so a success-induced pause cannot hang the test.
	for i in 205:
		if t.paused: break
		await t.ticks()
	return t.check(t.mission.get_ui_state().get("completed", false) and t.paused,
		"standing in the normal zone triggered actual completion and settlement")

