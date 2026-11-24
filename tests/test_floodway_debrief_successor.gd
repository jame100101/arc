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

func _ridge_state() -> Dictionary:
	var state: Dictionary = mission.get_ui_state()
	return {"wave": state.get("defense_wave", -1), "remaining": state.get("defense_remaining", -1),
		"seconds": state.get("defense_seconds", -1), "player": str(player.global_position)}

func _clear_ridge(floodway_commit: Dictionary) -> bool:
	mission = current_scene
	player = mission.get_node("Player")
	if not await move_to(Vector3(-2.55, 0, 11.15), "Ridge rifle pickup", 0.24): return false
	if not check(player.is_on_floor() and mission.get_ui_state().get("interaction_id") == "rifle",
		"same-process M6 shows real pickup prompt"): return false
	await tap_key(KEY_E)
	if not check(mission.firearm.owns_rifle(), "ordinary E picked up the Ridge rifle"): return false
	await tap_key(KEY_5)
	if not check(mission.firearm.get_state().equipped, "ordinary 5 equipped the Ridge rifle"): return false
	if not await move_to(Vector3(0, 0, 1), "Ridge relay ring", 0.24): return false
	for index in [1, 2]:
		for i in 380:
			if paused or int(_ridge_state().wave) >= index: break
			await ticks()
		var actors: Array = mission.get("_actors").duplicate()
		var expected := 2 if index == 1 else 3
		if not check(not paused and int(_ridge_state().wave) == index and actors.size() == expected
			and int(_ridge_state().remaining) == expected, "same-process active Ridge wave %d" % index, _ridge_state()): return false
		for actor in actors:
			if not await preload("res://tests/ridge_combat_route.gd").fire_at(self, actor, _ridge_state): return false
	for i in 1250:
		if bool(mission.get("defended")) or paused: break
		await ticks()
	var defense := snapshot()
	if not check(not paused and player.is_on_floor() and mission.get("defended")
		and float(_ridge_state().seconds) >= 17.99 and defense.get("receipts") == floodway_commit.get("receipts")
		and defense.get("stash") == floodway_commit.get("stash")
		and defense.get("active", {}).get("interactions", []) == ["ridge_defended"],
		"real two-wave defense finished but no early settlement or Ridge reward", _ridge_state()): return false
	for point in [Vector3(0,0,-7), Vector3(0,0,-13)]:
		if not await move_to(point, "Ridge north exit approach", 0.24): return false
	await ticks(48)
	var fraction: float = mission.get("extraction")
	if not check(player.is_on_floor() and not paused and fraction > 0.08 and fraction < 0.95,
		"north exit starts a grounded dwell, not immediate payout", {"dwell": fraction}): return false
	for i in 207:
		if paused: break
		await ticks()
	if not check(paused and mission.get("completed"), "actual Ridge exit settles the sixth mission"): return false
	var complete := snapshot()
	var receipts: Dictionary = complete.get("receipts", {})
	for id in floodway_commit.get("receipts", {}):
		if not check(receipts.get(id) == floodway_commit.get("receipts").get(id),
			"unchanged prior receipt " + id): return false
	if not _six_receipts(): return false
	var saved_hash := FileAccess.get_sha256("user://arc_campaign_v1.json")
	if not await return_after_settlement(): return false
	return check(FileAccess.get_sha256("user://arc_campaign_v1.json") == saved_hash and snapshot() == complete
		and not saved_hash.is_empty(), "actual Return keeps both receipts and saved bytes", {"sha256": saved_hash})

func _six_receipts() -> bool:
	var p := snapshot()
	var receipts: Dictionary = p.get("receipts", {})
	var ids := EARLIER + [FLOODWAY_ID, "ridge_relay_defense"]
	var rewards := EARLIER_REWARDS + [REWARD, "ridge_relay_record"]
	var unique := receipts.size() == ids.size()
	for i in ids.size():
		var id := "sortie-%d" % (i + 1)
		var row: Dictionary = receipts.get(id, {})
		unique = unique and row.get("id") == id and row.get("mission_id") == ids[i] \
			and row.get("outcome") == "extracted" and row.get("rewards", {}).size() == 1 and int(row.get("rewards", {}).get(rewards[i], 0)) == 1 \
			and int(p.get("stash", {}).get(rewards[i], 0)) == 1 and ids[i] in p.get("completed_missions", [])
	return check(unique and p.get("active", {}).is_empty()
		and "ridge_signal_cache" in p.get("unlocked_missions", []),
		"exactly six distinct extracted receipts, six unique rewards, no active sortie and optional unlocked",
		{"receipts": receipts.size(), "generation": p.get("generation"), "stash": p.get("stash")})

func _read_completed_chain() -> void:
	if not _six_receipts(): return
	var path := "user://arc_campaign_v1.json"
	var before := FileAccess.get_sha256(path)
	var p := snapshot()
	await frames(45)
	check(not before.is_empty() and before == FileAccess.get_sha256(path) and snapshot() == p,
		"fresh idle menu performs no profile writes", {"sha256": before})
