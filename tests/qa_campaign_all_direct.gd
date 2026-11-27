extends "res://tests/test_campaign_main_six.gd"
## Six main missions without returning to the front menu between them.
## Reuses authored live-input routes, not save seeding or direct objective calls.
const Ridge := "res://scenes/maps/ridge_outpost.tscn"
var _front_visits := 0

func run() -> void:
	if mode not in ["main-six", "deploy-denied"]:
		await super.run()
		return
	root.size = Vector2i(1280, 720)
	scene_changed.connect(func():
		if is_instance_valid(current_scene) and current_scene.scene_file_path == MENU:
			_front_visits += 1)
	if mode == "deploy-denied":
		await _play_denied()
	else:
		await _play()
	finish()

func _play() -> void:
	if not check(not FileAccess.file_exists(PROFILE_PATH) and not FileAccess.file_exists(PROFILE_PATH + ".bak")
		and change_scene_to_file(MENU) == OK and await wait_scene(MENU), "blank profile through configured menu"): return
	campaign = root.get_node("ArcCampaign")
	if not await deploy() or not await live_route() or not check_profile("extracted", 1): return
	if not await _advance(RELAY, FOREST, 2): return
	if not await drive_relay() or not check_relay_receipt("real M2 extracts one relay record"): return
	if not await _advance(Route.SURVEY, FOREST, 3): return
	if not await Route.drive_survey(self, _observe_station) or not Route.survey_receipt(self, "real M3 earns one report"): return
	if not await _advance(Depot.DEPOT_ID, Depot.DEPOT, 4): return
	if not await Depot.drive_depot(self, false, 3, _skip_capture, _unexpected_abandon): return
	if not Depot._settlement(self, "real M4 earns one manifest", 3): return
	if not await _advance(FinalRoutes.FLOODWAY_ID, FinalRoutes.FLOODWAY, 5): return
	if not await FinalRoutes._walk_clean(self, "west") or not FinalRoutes._settlement(self, "real M5 earns one survey report"): return
	var fifth := snapshot()
	if not await _advance("ridge_relay_defense", Ridge, 6): return
	if not await FinalRoutes._clear_ridge(self, fifth): return
	if not _completion_menu(): return
	check(_front_visits == 2, "only startup and chosen final Return visited the front menu", {"visits": _front_visits})

func return_after_settlement() -> bool:
	var active := snapshot()
	var branch := get_button_named("CampaignContinue")
	if active.get("receipts", {}).size() == 6 and not check(
		is_instance_valid(branch) and branch.text == "开始支线", "optional operation requires its own explicit choice"): return false
	return await super.return_after_settlement()

func _advance(id: String, path: String, ordinal: int) -> bool:
	var previous := snapshot()
	var origin: WeakRef = weakref(current_scene)
	var next := get_button_named("CampaignContinue")
	if not check(paused and is_instance_valid(next) and next.text == "下一关" and next.has_focus(),
		"ready next button after real settlement: " + id): return false
	if ordinal % 2 == 0:
		if not await click(next): return false
	else:
		await tap_key(KEY_ENTER)
	var transition := root.get_node("ArcMissionTransition")
	var deadline := Time.get_ticks_msec() + 40000
	var covered := false
	while Time.get_ticks_msec() < deadline:
		covered = covered or (transition.busy and paused)
		if not transition.busy and origin.get_ref() == null:
			break
		await frames()
		if DisplayServer.get_name() == "headless": OS.delay_msec(2)
	if not check(covered and not transition.busy and not paused and origin.get_ref() == null
		and is_instance_valid(current_scene) and current_scene.scene_file_path == path,
		"next switches fresh scene behind deliberate transition: " + id,
		{"covered": covered, "busy": transition.busy, "paused": paused, "origin_gone": origin.get_ref() == null,
			"scene": current_scene.scene_file_path if is_instance_valid(current_scene) else ""}): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var current := snapshot()
	return check(player.is_on_floor() and player.input_enabled and _front_visits == 1
		and current.get("active", {}).get("id") == "sortie-%d" % ordinal
		and current.get("active", {}).get("mission_id") == id
		and current.get("receipts") == previous.get("receipts") and current.get("stash") == previous.get("stash"),
		"live destination keeps all paid rewards and accepts input: " + id)

func _play_denied() -> void:
	if not check(not FileAccess.file_exists(PROFILE_PATH) and not FileAccess.file_exists(PROFILE_PATH + ".bak")
		and change_scene_to_file(MENU) == OK and await wait_scene(MENU), "blank test profile via real menu"): return
	campaign = root.get_node("ArcCampaign")
	if not await deploy() or not await live_route() or not check_profile("extracted", 1): return
	var committed := snapshot()
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	var obstacle := ProjectSettings.globalize_path(PROFILE_PATH + ".tmp")
	if not check(DirAccess.make_dir_absolute(obstacle) == OK, "isolated write-denial fixture"): return
	var result := await _try_denied(committed, digest)
	DirAccess.remove_absolute(obstacle)
	if not result: return
	var back := current_scene.find_child("MapLoadFailure", false, false)
	if not check(back != null, "Pine rejection shows its existing recovery screen"): return
	var buttons := back.find_children("*", "Button", true, false)
	if not check(buttons.size() == 1 and await click(buttons[0]) and await wait_scene(MENU)
		and not paused and snapshot() == committed, "existing recovery returns without altering earned progress"): return
	if not await deploy_relay(): return
	check(snapshot().get("active", {}).get("id") == "sortie-2" and snapshot().get("receipts") == committed.get("receipts"),
		"same destination can be retried without duplicating the paid receipt")

func _try_denied(committed: Dictionary, digest: String) -> bool:
	var next := get_button_named("CampaignContinue")
	if not check(next != null and await click(next), "real button attempts guarded destination deployment"): return false
	var overlay := root.get_node("ArcMissionTransition")
	var deadline := Time.get_ticks_msec() + 20000
	while overlay.busy and Time.get_ticks_msec() < deadline:
		await frames()
		if DisplayServer.get_name() == "headless": OS.delay_msec(2)
	return check(not overlay.busy and not overlay._shade.visible and paused and current_scene != mission
		and not current_scene.ready_for_play and snapshot() == committed and FileAccess.get_sha256(PROFILE_PATH) == digest,
		"destination save failure reveals recovery, does not resume gameplay, and preserves the saved receipt")
