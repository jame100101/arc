extends "res://tests/test_floodway_input.gd"
## Ordinary M5 west route, followed by the actual settlement and menu.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opened"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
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
	if mode == "ridge-handoff":
		await _continue_to_ridge(committed)
	finish()

func _continue_to_ridge(committed: Dictionary) -> bool:
	var menu := current_scene
	var file := "user://arc_campaign_v1.json"
	var settled_hash := FileAccess.get_sha256(file)
	if not check(not settled_hash.is_empty() and snapshot() == committed,
		"ordinary Return preserves the just-committed profile"): return false
	if not check(await click(get_button_named("Map_campaign"))
		and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign row opens on relay"): return false
	for id in ["pine_survey", "depot_dispatch", FLOODWAY_ID, "ridge_relay_defense"]:
		if not check(await click(get_button_named("MissionNext"))
			and menu.entries[menu.selected].get("mission_id", "") == id,
			"actual menu Next selects " + id): return false
	if not check(FileAccess.get_sha256(file) == settled_hash and snapshot() == committed,
		"browsing successors does not mutate the saved settlement"): return false
	if not check(await click(menu.start_button)
		and await wait_scene("res://scenes/maps/ridge_outpost.tscn"),
		"same process Start enters the actual Ridge scene"): return false
	var ridge_player := current_scene.get_node("Player") as CharacterBody3D
	await ticks(12)
	var opened := snapshot()
	var active: Dictionary = opened.get("active", {})
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	var next_id := "sortie-%d" % int(committed.get("next_sortie", -1))
	return check(root.get_node_or_null("ArcCampaign") == campaign and ridge_player.input_enabled
		and ridge_player.is_on_floor() and not paused and active.get("mission_id") == "ridge_relay_defense"
		and active.get("id") == next_id and not committed.get("receipts", {}).has(next_id)
		and int(opened.get("generation", -1)) > int(committed.get("generation", -1))
		and opened.get("receipts") == committed.get("receipts") and opened.get("stash") == committed.get("stash")
		and disk is Dictionary and disk.get("active", {}).get("id") == next_id
		and disk.get("receipts", {}).size() == 5 and FileAccess.get_sha256(file) != settled_hash,
		"same singleton starts a distinct M6 without erasing or duplicating the five earned receipts",
		{"active": active, "generation_before": committed.get("generation"), "generation_after": opened.get("generation"),
			"settled_sha256": settled_hash, "deployed_sha256": FileAccess.get_sha256(file)})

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
