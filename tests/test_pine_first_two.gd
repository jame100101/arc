extends "res://tests/test_pine_relay_input.gd"
## One normal game process, a blank isolated profile, real mission/settlement controls.
const PROFILE_PATH := "user://arc_campaign_v1.json"

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode == "first-two" and not check(not FileAccess.file_exists(PROFILE_PATH)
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
		"first-two": await _play_both()
		"first-two-read": await _read_both()
		_: check(false, "unknown first-two mode: " + mode)
	finish()

func _play_both() -> void:
	expect_locked()
	if not failures.is_empty() or not await deploy() or not await live_route(): return
	if not check_profile("extracted", 1): return
	var first := snapshot()
	var settled_sha := FileAccess.get_sha256(PROFILE_PATH)
	var receipt: Dictionary = first.get("receipts", {}).get("sortie-1", {})
	if not check(receipt.get("id") == "sortie-1" and receipt.get("mission_id") == RECOVERY
		and int(receipt.get("rewards", {}).get(FIRST_REWARD, 0)) == 1 and not settled_sha.is_empty(),
		"M1 has a unique actual receipt and one saved reward"): return
	var first_scene: WeakRef = weakref(mission)
	if not await return_after_settlement(): return
	if not check(snapshot() == first and FileAccess.get_sha256(PROFILE_PATH) == settled_sha,
		"ordinary M1 Return leaves the actual settlement bytes unchanged"): return
	if not await deploy_relay(): return
	var second := snapshot()
	var active: Dictionary = second.get("active", {})
	if not check(first_scene.get_ref() == null and root.get_node_or_null("ArcCampaign") == campaign
		and active.get("id") == "sortie-2" and second.get("receipts") == first.get("receipts")
		and second.get("stash") == first.get("stash") and int(second.get("generation")) > int(first.get("generation")),
		"same process reloads shared Pine scene with a fresh M2 while preserving M1",
		{"active": active, "generation_before": first.get("generation"), "generation_after": second.get("generation")}):
		return
	if not await drive_relay(): return
	if not check_relay_receipt("same-process M2 settles one relay record without paying M1 twice"): return
	var complete := snapshot()
	var final_sha := FileAccess.get_sha256(PROFILE_PATH)
	if not check(complete.get("receipts", {}).get("sortie-1") == receipt and _two_distinct(complete),
		"both unique receipts stored, M3 unlocked, no active sortie"): return
	if not await return_after_settlement(): return
	check(not final_sha.is_empty() and FileAccess.get_sha256(PROFILE_PATH) == final_sha and snapshot() == complete,
		"ordinary M2 Return leaves both paid receipts and exact save intact",
		{"sha256": final_sha, "generation": complete.get("generation")})

func _two_distinct(profile: Dictionary) -> bool:
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var completed: Array = profile.get("completed_missions", [])
	var unlocked: Array = profile.get("unlocked_missions", [])
	var first: Dictionary = receipts.get("sortie-1", {})
	var second: Dictionary = receipts.get("sortie-2", {})
	if receipts.size() != 2 or profile.get("active", {}) != {}: return false
	for pair in [[first, "sortie-1", RECOVERY, FIRST_REWARD], [second, "sortie-2", RELAY, RECORD]]:
		var row: Dictionary = pair[0]
		var reward: Dictionary = row.get("rewards", {})
		if row.get("id") != pair[1] or row.get("mission_id") != pair[2] or row.get("outcome") != "extracted" \
			or reward.size() != 1 or int(reward.get(pair[3], 0)) != 1 or int(stash.get(pair[3], 0)) != 1 \
			or not pair[2] in completed:
			return false
	return "pine_survey" in unlocked and not "pine_survey" in completed

func _read_both() -> void:
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var profile := snapshot()
	if not check(_two_distinct(profile), "fresh process recovered both real receipts and M3 access"): return
	await frames(45)
	check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and snapshot() == profile,
		"idle startup does not rewrite the just-completed profile", {"sha256": digest})
