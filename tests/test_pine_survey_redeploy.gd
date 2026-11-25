extends "res://tests/test_pine_first_three.gd"
## Seed only with the two ordinary clears from test_pine_first_two.gd.
func run() -> void:
	root.size = Vector2i(1280, 720)
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary front menu loads"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if mode == "read":
		await read_redeploy()
	elif mode == "redeploy":
		await play_redeploy()
	else:
		check(false, "unknown survey redeploy mode: " + mode)
	finish()

func visit(anchor: Vector3, stop: Vector3, expected: Array) -> bool:
	if not await Route.precise_move(self, stop, "optical station"): return false
	var point: Vector3 = mission.stage.sample_ground(anchor).position + Vector3.UP * 1.10
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for i in 10:
		await Route.aim_at(self, point, 16)
		if snapshot().get("active", {}).get("interactions", []) == expected: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	await ticks(4)
	return check(snapshot().get("active", {}).get("interactions", []) == expected
		and mission.get_ui_state().get("survey_count") == expected.size(),
		"focused optical station records exactly " + str(expected))

func survey_approach() -> bool:
	for point: Vector3 in [Vector3(17.7,0,34), Vector3(17.2,0,31), Vector3(17.8,0,27.7), Route.RELAY_JUNCTION, Route.NORTH_STOP]:
		if not await Route.precise_move(self, point, "survey trail"): return false
	return true

func play_redeploy() -> void:
	var initial := snapshot()
	if not _two_distinct(initial) or not await Route.deploy_survey(self): return
	if not await survey_approach(): return
	if not await visit(Route.NORTH_ANCHOR, Route.NORTH_STOP, [Route.NORTH]): return
	if not await visit(Route.SOUTH_ANCHOR, Route.SOUTH_STOP, [Route.NORTH, Route.SOUTH]): return
	if not await Route.precise_move(self, Route.NORTH_STOP, "return north around terrain"): return
	if not await Route.precise_move(self, Route.RELAY_JUNCTION, "exit approach"): return
	if not await Route.precise_move(self, Route.EXIT, "armed exit"): return
	if not check(mission.extraction > 0.0 and mission.extraction < 1.0 and not mission.completed,
		"real exit dwell started after both surveys, but has not settled", {"extraction":mission.extraction}): return
	if not await pause_redeploy(): return
	var reset := snapshot()
	if not check(reset.get("active", {}).get("mission_id") == Route.SURVEY and reset.active.interactions.is_empty()
		and mission.get_ui_state().get("survey_count") == 0 and mission.extraction == 0.0
		and reset.get("stash") == initial.get("stash") and reset.get("unlocked_missions") == initial.get("unlocked_missions"),
		"armed extraction and both observations reset without reward or progression"): return
	if not await survey_approach(): return
	if not await Route.precise_move(self, Route.RELAY_JUNCTION, "reset exit approach"): return
	if not await Route.precise_move(self, Route.EXIT, "reset locked exit"): return
	await ticks(260)
	if not check(not mission.completed and mission.extraction == 0.0 and snapshot() == reset,
		"returning to the exit after redeploy does not settle without new surveys"): return
	if not await Route.precise_move(self, Route.RELAY_JUNCTION, "return to survey trail"): return
	if not await Route.precise_move(self, Route.NORTH_STOP, "approach south station"): return
	if not await visit(Route.SOUTH_ANCHOR, Route.SOUTH_STOP, [Route.SOUTH]): return
	if not await visit(Route.NORTH_ANCHOR, Route.NORTH_STOP, [Route.SOUTH, Route.NORTH]): return
	if not await Route.precise_move(self, Route.RELAY_JUNCTION, "second exit approach"): return
	if not await Route.precise_move(self, Route.EXIT, "second armed exit"): return
	await ticks(260)
	if not check(mission.completed, "ordinary new dwell settles only the replacement sortie"): return
	var profile := snapshot()
	if not final_receipts(profile): return
	for id in initial.get("receipts", {}):
		if not check(profile.receipts.get(id) == initial.receipts.get(id), "prior paid receipt unchanged " + id): return
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	if await return_after_settlement():
		check(snapshot() == profile and FileAccess.get_sha256(PROFILE_PATH) == digest,
			"ordinary debrief Return does not rewrite the settled profile", {"sha256":digest})

func final_receipts(profile: Dictionary) -> bool:
	var receipts: Dictionary = profile.get("receipts", {})
	var refused: Dictionary = receipts.get("sortie-3", {})
	var paid: Dictionary = receipts.get("sortie-4", {})
	return check(profile.get("active", {}).is_empty() and receipts.size() == 4
		and refused.get("mission_id") == Route.SURVEY and refused.get("outcome") == "abandoned"
		and refused.get("rewards", {}).is_empty()
		and paid.get("mission_id") == Route.SURVEY and paid.get("outcome") == "extracted"
		and paid.get("rewards", {}).size() == 1 and int(paid.get("rewards", {}).get(Route.REPORT, 0)) == 1 and profile.get("stash", {}).get(Route.REPORT) == 1
		and "depot_dispatch" in profile.get("unlocked_missions", []),
		"one unpaid survey abandon and one replacement survey reward, Depot unlocked",
		{"abandoned":refused,"paid":paid,"generation":profile.get("generation")})

func read_redeploy() -> void:
	var profile := snapshot()
	if not final_receipts(profile): return
	var primary := FileAccess.get_sha256(PROFILE_PATH)
	var backup := FileAccess.get_sha256(PROFILE_PATH + ".bak")
	await frames(45)
	check(not primary.is_empty() and not backup.is_empty() and profile == snapshot()
		and FileAccess.get_sha256(PROFILE_PATH) == primary and FileAccess.get_sha256(PROFILE_PATH + ".bak") == backup,
		"fresh idle startup preserves exact primary and backup bytes",
		{"primary":primary,"backup":backup})
