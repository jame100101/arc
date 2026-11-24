extends "res://tests/test_pine_first_three.gd"
## The same isolated zero-save campaign continues through the distinct Depot scene.
const Depot = preload("res://tests/depot_input_route.gd")

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode == "first-four" and not check(not FileAccess.file_exists(PROFILE_PATH)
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
		"first-four":
			await _play_both()
			if failures.is_empty(): await _play_survey()
			if failures.is_empty(): await _play_depot()
		"first-four-read": await _read_four()
		_: check(false, "unknown first-four mode: " + mode)
	finish()

func _unexpected_abandon() -> bool:
	return check(false, "normal first Depot clear never chooses an abandon")

func _play_depot() -> void:
	var third := snapshot()
	if not _three_distinct(third) or not check(current_scene.scene_file_path == MENU,
		"same running game returned from M3"): return
	if not await Depot.deploy_depot(self, 3): return
	var opened := snapshot()
	if not check(root.get_node_or_null("ArcCampaign") == campaign
		and opened.get("active", {}).get("id") == "sortie-4"
		and int(opened.get("generation")) > int(third.get("generation"))
		and opened.get("receipts") == third.get("receipts") and opened.get("stash") == third.get("stash"),
		"real menu starts distinct M4 in same process without changing three earned receipts"): return
	if not await Depot.drive_depot(self, false, 3, _skip_capture, _unexpected_abandon): return
	if not Depot._settlement(self, "actual M4 dispatch settles exactly one manifest", 3): return
	var complete := snapshot()
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	for id in third.get("receipts", {}):
		if not check(complete.get("receipts", {}).get(id) == third.get("receipts", {}).get(id),
			"M4 leaves unchanged receipt " + id): return
	if not _four_distinct(complete) or not await return_after_settlement(): return
	check(not digest.is_empty() and snapshot() == complete and FileAccess.get_sha256(PROFILE_PATH) == digest,
		"real M4 Return preserves all four receipts and saved bytes", {"sha256": digest})

func _four_distinct(profile: Dictionary) -> bool:
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var completed: Array = profile.get("completed_missions", [])
	var unlocked: Array = profile.get("unlocked_missions", [])
	var unique: bool = receipts.size() == 4 and profile.get("active", {}).is_empty()
	var ids := [RECOVERY, RELAY, Route.SURVEY, Depot.DEPOT_ID]
	var rewards := [FIRST_REWARD, RECORD, Route.REPORT, Depot.REWARD]
	for i in ids.size():
		var id := "sortie-%d" % (i + 1)
		var row: Dictionary = receipts.get(id, {})
		var prize: Dictionary = row.get("rewards", {})
		unique = unique and row.get("id") == id and row.get("mission_id") == ids[i] \
			and row.get("outcome") == "extracted" and prize.size() == 1 \
			and int(prize.get(rewards[i], 0)) == 1 and int(stash.get(rewards[i], 0)) == 1 \
			and ids[i] in completed
	return check(unique and "floodway_transit" in unlocked and not "floodway_transit" in completed,
		"four distinct paid main receipts and Floodway unlock, no active sortie",
		{"generation": profile.get("generation"), "receipts": receipts.size(), "stash": stash})

func _read_four() -> void:
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var profile := snapshot()
	if not _four_distinct(profile): return
	await frames(45)
	check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and snapshot() == profile,
		"fresh idle menu does not rewrite four earned receipts", {"sha256": digest})
