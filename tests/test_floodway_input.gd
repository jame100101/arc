extends "res://tests/test_normal_sortie.gd"
## Both clean routes start from independent copies of an actual M1→M4 cleared profile.
## All deployment, traversal, negative checks and exit use ordinary synthetic input.
const FLOODWAY := "res://scenes/maps/floodway.tscn"
const FLOODWAY_ID := "floodway_transit"
const EARLIER := ["pine_recovery", "pine_relay", "pine_survey", "depot_dispatch"]
const EARLIER_REWARDS := ["pine_recovery_token", "relay_record", "survey_report", "depot_manifest"]
const EVENT := "floodway_crossed"
const REWARD := "floodway_report"
const VIEW := Vector2i(1280, 800)
const EAST_X := 5.5
const WEST_X := -13.0
const SPAWN_Z := 12.0
const FAR_BANK := -11.0
const EXIT := Vector3(0, 0, -13)
var visual_dir := ""
const FloodwayRidgeRoute = preload("res://tests/floodway_ridge_route.gd")

const MinimapRouteProbe = preload("res://tests/minimap_route_probe.gd")

func _accept_minimap(bounds: Rect2, expected: Dictionary, chosen: String, label: String) -> bool:
	return FloodwayRidgeRoute._accept_minimap(self, bounds, expected, chosen, label)

func _accept_crossing_map(east_z: float, west_z: float, chosen: String, label: String) -> bool:
	return FloodwayRidgeRoute._accept_crossing_map(self, east_z, west_z, chosen, label)

func _accept_route_target(x: float, z: float, expected_label: String, label: String) -> bool:
	return FloodwayRidgeRoute._accept_route_target(self, x, z, expected_label, label)

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="):
			visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func _earlier(profile: Dictionary) -> bool:
	return FloodwayRidgeRoute._earlier(self, profile)

func _deploy() -> bool:
	return await FloodwayRidgeRoute._deploy(self)

func _at_spawn() -> bool:
	return FloodwayRidgeRoute._at_spawn(self)

func _phase() -> String:
	return FloodwayRidgeRoute._phase(self)

func _remaining() -> float:
	return FloodwayRidgeRoute._remaining(self)

func _stage() -> int:
	return FloodwayRidgeRoute._stage(self)

func _wait_phase(wanted: String, remaining: float = 0.0) -> bool:
	return await FloodwayRidgeRoute._wait_phase(self, wanted, remaining)

func _pending(events: Array, receipt_count: int, label: String) -> bool:
	return FloodwayRidgeRoute._pending(self, events, receipt_count, label)

func _grounded(x: float, z: float, label: String) -> bool:
	return await FloodwayRidgeRoute._grounded(self, x, z, label)

func _walk_clean(kind: String) -> bool:
	return await FloodwayRidgeRoute._walk_clean(self, kind)

func _finish_at_exit() -> bool:
	return await FloodwayRidgeRoute._finish_at_exit(self)

func _invalidate_east_and_reach_exit() -> bool:
	if not await _grounded(EAST_X, SPAWN_Z, "east staging for interruption"): return false
	if not await _wait_phase("dry", 4.55): return false
	if not await _grounded(EAST_X, 5.3, "east approach") or not await _grounded(EAST_X, 0.0, "east midpoint"):
		return false
	if not check(_stage() >= 2 and not bool(mission.get("crossed")), "actual dry approach and middle entered in order",
		{"stage": _stage(), "phase": _phase()}): return false
	if not await _wait_phase("rising", 0.65): return false
	if not _accept_crossing_map(-5.3, 4.7, "east_crossing", "east rising advances east marker only"): return false
	if not _accept_route_target(EAST_X, -5.3, "东侧低桥", "existing east attempt keeps its valid far gate during amber warning"): return false
	if not await _capture("01-floodway-rising.png"): return false
	if not await _wait_phase("wet", 0.85): return false
	await ticks(3)
	if not check(_stage() == 0 and str(mission.get("route_kind")).is_empty() and not bool(mission.get("crossed")),
		"physical flow clears the east route sequence", {"stage": _stage()}): return false
	if not _accept_crossing_map(5.3, 4.7, "west_crossing", "wet interruption highlights usable west entry, no extraction marker"): return false
	if not _accept_route_target(WEST_X, 4.7, "西侧高桥 · 常开", "world target also redirects to west when actual flow invalidates east"): return false
	if not _pending([], 4, "wet midpoint resets uncompleted east attempt without paying"): return false
	if not await _grounded(EAST_X, FAR_BANK, "north bank without a valid crossing"): return false
	if not await _grounded(0.0, FAR_BANK, "north approach after invalid east attempt"): return false
	if not await _grounded(EXIT.x, EXIT.z, "exit without valid crossing"): return false
	await ticks(210)
	if not _pending([], 4, "standing in actual exit for more than 3s cannot settle an invalid crossing"): return false
	return true

func _walk_wet_then_redeploy() -> bool:
	if not await _invalidate_east_and_reach_exit(): return false
	if not await pause_redeploy(): return false
	return check(_at_spawn() and _stage() == 0 and not bool(mission.get("crossed")),
		"redeploy clears traversal and returns to the actual grounded spawn") 		and _pending([], 5, "replacement sortie starts without inherited objective, extraction or reward")

func _recover_same_sortie() -> bool:
	var active: Dictionary = snapshot().get("active", {})
	var active_id := str(active.get("id",""))
	var file := "user://arc_campaign_v1.json"
	var primary := FileAccess.get_sha256(file)
	var backup := FileAccess.get_sha256(file+".bak")
	if not await _invalidate_east_and_reach_exit(): return false
	for point: Vector2 in [Vector2(0,FAR_BANK),Vector2(WEST_X,FAR_BANK),Vector2(WEST_X,-4.7),
		Vector2(WEST_X,0),Vector2(WEST_X,4.7),Vector2(WEST_X,SPAWN_Z)]:
		if not await _grounded(point.x,point.y,"west bridge southbound recovery"): return false
	if not _pending([],4,"reverse west traversal is not a northbound crossing"): return false
	if not check(snapshot().get("active",{}) == active and not active_id.is_empty()
		and FileAccess.get_sha256(file) == primary and FileAccess.get_sha256(file+".bak") == backup,
		"denied exit and reverse traversal retain original active sortie and exact files"): return false
	if not await _walk_clean("west"): return false
	if not _settlement("original M5 sortie grants one payout after the valid west crossing"): return false
	var result: Dictionary = snapshot().get("receipts",{}).get(active_id,{})
	if not check(result.get("outcome") == "extracted",
		"the earned receipt is keyed to the initial sortie, no redeploy", {"sortie_id":active_id}): return false
	var settled_primary := FileAccess.get_sha256(file)
	var settled_backup := FileAccess.get_sha256(file+".bak")
	if not await return_after_settlement(): return false
	return check(FileAccess.get_sha256(file)==settled_primary and FileAccess.get_sha256(file+".bak")==settled_backup,
		"ordinary settlement return preserves both files",{"primary":settled_primary,"backup":settled_backup})

func _settlement(label: String) -> bool:
	return FloodwayRidgeRoute._settlement(self, label)

func _capture(file: String) -> bool:
	if visual_dir.is_empty(): return true
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var shot := root.get_texture().get_image()
	if not check(shot != null and not shot.is_empty() and shot.get_size() == VIEW,
		"native 1280×800 frame captured: " + file): return false
	if file in ["01-floodway-rising.png", "02-floodway-settlement.png"]:
		var map_result := MinimapRouteProbe.rendered_map(mission, file == "01-floodway-rising.png", shot)
		if not check(map_result.ok, "Floodway minimap render gate: " + file, map_result): return false
	var path := visual_dir.path_join(file)
	var miniature := shot.duplicate() as Image
	miniature.resize(16, 10, Image.INTERPOLATE_LANCZOS)
	var low := 1.0
	var high := 0.0
	for x in miniature.get_width():
		for y in miniature.get_height():
			var value := miniature.get_pixel(x, y).get_luminance()
			low = minf(low, value)
			high = maxf(high, value)
	var saved := shot.save_png(path)
	var read_back := Image.new()
	return check(high - low >= 0.04 and saved == OK and read_back.load(path) == OK and read_back.get_size() == VIEW,
		"verified rendered evidence: " + file, {"luminance": high-low, "error": saved})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key, false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"mode": mode, "steps": evidence, "failures": failures,
				"method": "normal menu and physical traversal via synthetic input; waits for production phase; no state injection"}, "  "))
			file.close()
	print("FLOODWAY_INPUT_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280, 720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"visual evidence has an active renderer and an output directory"):
			finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"locked":
			check(not FLOODWAY_ID in snapshot().get("unlocked_missions", [])
				and not current_scene.entries.any(func(entry): return entry.get("mission_id", "") == FLOODWAY_ID),
				"without M4 settlement floodway is not selectable")
		"east", "west", "grounded":
			if await _deploy() and await _walk_clean("west" if mode == "grounded" else mode) and _settlement("first crossing grants one floodway survey report"):
				if not visual_dir.is_empty():
					var button := find_settlement_return()
					if not check(button != null and button.name == "CampaignReturn" and button.is_visible_in_tree(),
						"actual settlement visible before screenshot") or not await _capture("02-floodway-settlement.png"): finish(); return
				await return_after_settlement()
		"wet":
			if await _deploy(): await _walk_wet_then_redeploy()
		"wet-same-sortie":
			if await _deploy(): await _recover_same_sortie()
		"read":
			_settlement("fresh process reads the floodway receipt and four earlier rewards unchanged")
		_:
			check(false, "unknown floodway mode " + mode)
	finish()
