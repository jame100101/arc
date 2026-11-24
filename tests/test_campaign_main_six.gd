extends "res://tests/test_campaign_first_four.gd"
## From empty storage through six complete sorties, with one running game/profile.
const FinalRoutes = preload("res://tests/floodway_ridge_route.gd")

func run() -> void:
	root.size = Vector2i(1280, 720)
	if mode == "main-six" and not check(not FileAccess.file_exists(PROFILE_PATH)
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
		"main-six":
			await _play_both()
			if failures.is_empty(): await _play_survey()
			if failures.is_empty(): await _play_depot()
			if failures.is_empty(): await _play_final_routes()
		"main-six-read": await _read_completion()
		_: check(false, "unknown main-six mode: " + mode)
	finish()

func _play_final_routes() -> void:
	var fourth := snapshot()
	if not _four_distinct(fourth) or not check(current_scene.scene_file_path == MENU,
		"actual M4 Return reaches the front menu in this running game"): return
	if not await FinalRoutes._deploy(self): return
	var opened := snapshot()
	if not check(root.get_node_or_null("ArcCampaign") == campaign
		and opened.get("active", {}).get("id") == "sortie-5"
		and int(opened.get("generation")) > int(fourth.get("generation"))
		and opened.get("receipts") == fourth.get("receipts") and opened.get("stash") == fourth.get("stash"),
		"actual menu starts a distinct M5 without changing the four earned receipts"): return
	if not await FinalRoutes._walk_clean(self, "west") or not FinalRoutes._settlement(self, "actual M5 clear"): return
	var fifth := snapshot()
	for id in fourth.get("receipts", {}):
		if not check(fourth.get("receipts", {}).get(id) == fifth.get("receipts", {}).get(id),
			"M5 leaves unchanged receipt " + id): return
	if not await return_after_settlement() or not await FinalRoutes._continue_to_ridge(self, fifth): return
	if not await FinalRoutes._clear_ridge(self, fifth): return
	_completion_menu()

func _completion_menu() -> bool:
	var menu := current_scene
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	return check(menu.scene_file_path == MENU and menu.status_label.text.contains("主线 6/6 已完成")
		and menu.entries.any(func(item): return item.get("mission_id", "") == "ridge_signal_cache")
		and not digest.is_empty(), "normal menu displays six completed and exposes the unlocked optional operation",
		{"status": menu.status_label.text, "sha256": digest})

func _read_completion() -> void:
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var profile := snapshot()
	if not FinalRoutes._six_receipts(self) or not _completion_menu(): return
	await frames(45)
	check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and snapshot() == profile,
		"fresh idle menu does not rewrite the six paid receipts", {"sha256": digest, "generation": profile.get("generation")})
