extends "res://tests/test_pine_first_two.gd"
## The earliest three contracts played through from an empty isolated profile.
const Route = preload("res://tests/pine_survey_route.gd")

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode == "first-three" and not check(not FileAccess.file_exists(PROFILE_PATH)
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
		"first-three":
			await _play_both()
			if failures.is_empty(): await _play_survey()
		"first-three-read":
			await _read_three()
		_: check(false, "unknown first-three mode: " + mode)
	finish()

func _observe_station(anchor: Vector3, expected: Array, interruptions: bool) -> bool:
	return await Route.observe(self, anchor, expected, interruptions, _skip_capture)

func _skip_capture(_filename: String) -> bool:
	return true

func _play_survey() -> void:
	var second := snapshot()
	if not check(_two_distinct(second) and current_scene.scene_file_path == MENU,
		"same running game returned from M2 with two receipts"): return
	if not await Route.deploy_survey(self): return
	var opened := snapshot()
	if not check(root.get_node_or_null("ArcCampaign") == campaign and player.is_on_floor()
		and opened.get("active", {}).get("id") == "sortie-3"
		and int(opened.get("generation")) > int(second.get("generation"))
		and opened.get("receipts") == second.get("receipts") and opened.get("stash") == second.get("stash"),
		"same profile starts distinct M3 without altering two earned receipts"): return
	if not await Route.drive_survey(self, _observe_station): return
	if not Route.survey_receipt(self, "actual M3 optical survey settles one report"): return
	var complete := snapshot()
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	for id in second.get("receipts", {}):
		if not check(complete.get("receipts", {}).get(id) == second.get("receipts", {}).get(id),
			"M3 settlement leaves unchanged receipt " + id): return
	if not _three_distinct(complete) or not await return_after_settlement(): return
	check(not digest.is_empty() and snapshot() == complete and FileAccess.get_sha256(PROFILE_PATH) == digest,
		"real M3 Return preserves all three earned receipts and saved bytes", {"sha256": digest})

func _three_distinct(profile: Dictionary) -> bool:
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var completed: Array = profile.get("completed_missions", [])
	var unlocked: Array = profile.get("unlocked_missions", [])
	var unique: bool = receipts.size() == 3 and profile.get("active", {}).is_empty()
	var ids := [RECOVERY, RELAY, Route.SURVEY]
	var rewards := [FIRST_REWARD, RECORD, Route.REPORT]
	for i in ids.size():
		var id := "sortie-%d" % (i + 1)
		var row: Dictionary = receipts.get(id, {})
		var prize: Dictionary = row.get("rewards", {})
		unique = unique and row.get("id") == id and row.get("mission_id") == ids[i] \
			and row.get("outcome") == "extracted" and prize.size() == 1 \
			and int(prize.get(rewards[i], 0)) == 1 and int(stash.get(rewards[i], 0)) == 1 \
			and ids[i] in completed
	return check(unique and "depot_dispatch" in unlocked and not "depot_dispatch" in completed,
		"three distinct paid main receipts and Depot unlock, no active sortie",
		{"generation": profile.get("generation"), "receipts": receipts.size(), "stash": stash})

func _read_three() -> void:
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var profile := snapshot()
	if not _three_distinct(profile): return
	await frames(45)
	check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and snapshot() == profile,
		"fresh idle menu does not rewrite three earned receipts", {"sha256": digest})
