extends "res://tests/test_campaign_main_six.gd"
## Six first clears plus the optional operation from blank storage, in one game.
const SignalRoute = preload("res://tests/ridge_signal_route.gd")
var _start_receipts := 0
var _start_reward := 0
var _start_gear := 0
var _sortie_id := ""
var _spawn_health := 0
var visual_dir := ""

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode == "main-and-signal" and not check(not FileAccess.file_exists(PROFILE_PATH)
		and not FileAccess.file_exists(PROFILE_PATH + ".bak"), "isolated profile is genuinely empty"):
		finish(); return
	var entry := str(ProjectSettings.get_setting("application/run/main_scene"))
	if not check(entry == MENU and change_scene_to_file(entry) == OK and await wait_scene(MENU),
		"actual configured startup scene opens the front menu"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "ordinary startup initializes campaign"):
		finish(); return
	match mode:
		"main-and-signal":
			await _play_both()
			if failures.is_empty(): await _play_survey()
			if failures.is_empty(): await _play_depot()
			if failures.is_empty(): await _play_final_routes()
			if failures.is_empty(): await _play_signal()
		"main-and-signal-read": await _read_signal_completion()
		_: check(false, "unknown main-and-signal mode: " + mode)
	finish()

func _base_m6(p: Dictionary) -> bool:
	for id in FinalRoutes.EARLIER + [FinalRoutes.FLOODWAY_ID, "ridge_relay_defense"]:
		if not id in p.get("completed_missions", []): return false
	for reward in FinalRoutes.EARLIER_REWARDS + [FinalRoutes.REWARD, "ridge_relay_record"]:
		if int(p.get("stash", {}).get(reward, 0)) != 1: return false
	return true

func _accept_minimap(bounds: Rect2, expected: Dictionary, chosen: String, label: String) -> bool:
	return FinalRoutes._accept_minimap(self, bounds, expected, chosen, label)

func _grounded(point: Vector3, label: String) -> bool:
	if not await move_to(point, label, 0.24): return false
	return check(player.is_on_floor(), "grounded at " + label, {"point": str(player.global_position)})

func _arm() -> bool:
	if not await _grounded(Vector3(-2.55, 0, 11.15), "south rifle pickup"): return false
	if not check(mission.get_ui_state().get("interaction_id") == "rifle", "ordinary pickup prompt"): return false
	await tap_key(KEY_E)
	if not check(mission.firearm.owns_rifle(), "ordinary E acquired rifle"): return false
	await tap_key(KEY_5)
	return check(mission.firearm.get_state().equipped, "ordinary 5 equipped rifle")

func _capture(_filename: String) -> bool:
	return true

func _play_signal() -> void:
	var six := snapshot()
	if not FinalRoutes._six_receipts(self): return
	if not await SignalRoute._deploy_signal(self): return
	var opened := snapshot()
	if not check(root.get_node_or_null("ArcCampaign") == campaign and _sortie_id == "sortie-7"
		and opened.get("receipts") == six.get("receipts") and opened.get("stash") == six.get("stash")
		and int(opened.get("generation")) > int(six.get("generation")),
		"same process launches the separate side contract without mutating six main receipts"): return
	if not await SignalRoute._run_sample(self, true) or not await SignalRoute._run_exit(self): return
	if not SignalRoute._receipt(self, "extracted", 1): return
	var complete := snapshot()
	for id in six.get("receipts", {}):
		if not check(complete.get("receipts", {}).get(id) == six.get("receipts", {}).get(id),
			"optional settlement preserves exact main receipt " + id): return
	if not _seven_receipts(complete): return
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	if not await return_after_settlement() or not _completion_menu(): return
	check(not digest.is_empty() and snapshot() == complete and FileAccess.get_sha256(PROFILE_PATH) == digest,
		"actual optional Return leaves the seven paid receipts and exact save intact", {"sha256": digest})

func _seven_receipts(p: Dictionary) -> bool:
	var receipts: Dictionary = p.get("receipts", {})
	var stash: Dictionary = p.get("stash", {})
	var ids := FinalRoutes.EARLIER + [FinalRoutes.FLOODWAY_ID, "ridge_relay_defense", SignalRoute.SIDE]
	var rewards := FinalRoutes.EARLIER_REWARDS + [FinalRoutes.REWARD, "ridge_relay_record", SignalRoute.ARCHIVE]
	var unique: bool = receipts.size() == ids.size() and p.get("active", {}).is_empty()
	for i in ids.size():
		var id := "sortie-%d" % (i + 1)
		var row: Dictionary = receipts.get(id, {})
		var prize: Dictionary = row.get("rewards", {})
		unique = unique and row.get("id") == id and row.get("mission_id") == ids[i] \
			and row.get("outcome") == "extracted" and prize.size() == 1 and int(prize.get(rewards[i], 0)) == 1 \
			and int(stash.get(rewards[i], 0)) == 1 and ids[i] in p.get("completed_missions", [])
	return check(unique and int(stash.get(SignalRoute.RECOVERED_GEAR_KEY, 0)) == 0
		and SignalRoute.SIDE in p.get("unlocked_missions", []),
		"exactly seven earned receipts; optional archive once and no unearned gear",
		{"generation": p.get("generation"), "receipts": receipts.size(), "stash": stash})

func _read_signal_completion() -> void:
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var profile := snapshot()
	if not _seven_receipts(profile) or not _completion_menu(): return
	await frames(45)
	check(not digest.is_empty() and snapshot() == profile and FileAccess.get_sha256(PROFILE_PATH) == digest,
		"fresh idle menu does not rewrite the seven paid receipts", {"sha256": digest})
