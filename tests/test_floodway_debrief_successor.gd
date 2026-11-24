extends "res://tests/test_floodway_input.gd"
## Ordinary M5 west route, followed by the actual settlement and menu.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opened"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if mode == "ridge-clear-read":
		await _read_completed_chain()
		finish()
		return
	if mode == "ridge-handoff-read":
		_read_after_ridge_exit()
		finish()
		return
	if not await _deploy(): finish(); return
	if not check(campaign.settlement_successor(mission).is_empty(), "active M5 has no route hint before settlement"): finish(); return
	if not await _walk_clean("west") or not _settlement("actual M5 clear before hint"): finish(); return
	await frames(2)
	var hud: Node = mission.get_node("HUD")
	var text: String = hud.get("_settlement_footer")
	if not check(text == "下一项已解锁：山脊中继站 · 守线" and campaign.settlement_successor(mission) == "ridge_relay_defense",
			"actual existing M5 debrief footer names the committed main successor", {"text": text}): finish(); return
	var committed := snapshot()
	if not await return_after_settlement(): finish(); return
	if not check(current_scene.entries[current_scene.selected].get("id", "") == "training"
		and current_scene.entries.any(func(entry): return entry.get("mission_id", "") == "ridge_relay_defense")
		and snapshot().get("active", {}).is_empty(), "unchanged training-default menu, real successor available, no auto-launch"): finish(); return
	if mode in ["ridge-handoff", "ridge-clear"]:
		if not await _continue_to_ridge(committed): finish(); return
		if mode == "ridge-clear":
			await _clear_ridge(committed)
	finish()

func _continue_to_ridge(committed: Dictionary) -> bool:
	return await FloodwayRidgeRoute._continue_to_ridge(self, committed)

func _read_after_ridge_exit() -> void:
	var profile := snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var abandoned := 0
	var cleared := 0
	for entry: Dictionary in receipts.values():
		if entry.get("mission_id") == "ridge_relay_defense" and entry.get("outcome") == "abandoned" \
			and entry.get("rewards", {}).is_empty():
			abandoned += 1
		if entry.get("mission_id") == FLOODWAY_ID and entry.get("outcome") == "extracted" \
			and int(entry.get("rewards", {}).get(REWARD, 0)) == 1:
			cleared += 1
	check(_earlier(profile) and receipts.size() == 6 and cleared == 1 and abandoned == 1
		and profile.get("active", {}).is_empty()
		and int(profile.get("stash", {}).get(REWARD, 0)) == 1
		and int(profile.get("stash", {}).get("ridge_relay_record", 0)) == 0
		and "ridge_relay_defense" in profile.get("unlocked_missions", [])
		and not "ridge_relay_defense" in profile.get("completed_missions", []),
		"fresh process preserves M5 and recovers just the unfinished M6 without paying it",
		{"cleared_m5": cleared, "abandoned_m6": abandoned, "receipts": receipts.size(),
			"generation": profile.get("generation"), "sha256": FileAccess.get_sha256("user://arc_campaign_v1.json")})

func _ridge_state() -> Dictionary:
	return FloodwayRidgeRoute._ridge_state(self)

func _clear_ridge(floodway_commit: Dictionary) -> bool:
	return await FloodwayRidgeRoute._clear_ridge(self, floodway_commit)

func _six_receipts() -> bool:
	return FloodwayRidgeRoute._six_receipts(self)

func _read_completed_chain() -> void:
	if not _six_receipts(): return
	var path := "user://arc_campaign_v1.json"
	var before := FileAccess.get_sha256(path)
	var p := snapshot()
	await frames(45)
	check(not before.is_empty() and before == FileAccess.get_sha256(path) and snapshot() == p,
		"fresh idle menu performs no profile writes", {"sha256": before})
