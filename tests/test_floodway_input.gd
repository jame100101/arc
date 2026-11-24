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

const MinimapRouteProbe = preload("res://tests/minimap_route_probe.gd")

func _accept_minimap(bounds: Rect2, expected: Dictionary, chosen: String, label: String) -> bool:
	var result := MinimapRouteProbe.actor_map(mission, player, bounds, expected, chosen)
	return check(result.ok, "live minimap " + label, result)

func _accept_crossing_map(east_z: float, west_z: float, chosen: String, label: String) -> bool:
	return _accept_minimap(MinimapRouteProbe.FLOOD, {"east_crossing": Vector2(5.5, east_z),
		"west_crossing": Vector2(-13.0, west_z)}, chosen, label)

func _accept_route_target(x: float, z: float, expected_label: String, label: String) -> bool:
	var state: Dictionary = mission.get_ui_state()
	var point: Vector3 = state.get("target_world", Vector3.ZERO)
	return check(state.get("target_visible", false) and state.get("interaction_id", "") == ""
		and Vector2(point.x, point.z).is_equal_approx(Vector2(x,z)) and state.get("target_label", "") == expected_label,
		label, {"position":str(point), "label":state.get("target_label"), "phase":_phase()})

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="):
			visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func _earlier(profile: Dictionary) -> bool:
	for id in EARLIER:
		if not id in profile.get("completed_missions", []): return false
	for reward in EARLIER_REWARDS:
		if int(profile.get("stash", {}).get(reward, 0)) != 1: return false
	return true

func _deploy() -> bool:
	var profile := snapshot()
	if not check(_earlier(profile) and FLOODWAY_ID in profile.get("unlocked_missions", [])
		and not FLOODWAY_ID in profile.get("completed_missions", [])
		and profile.get("receipts", {}).size() == 4 and profile.get("active", {}).is_empty()
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		"actual four predecessor clears unlock floodway without paying it"): return false
	var menu := current_scene
	if not check(await click(get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign row selects relay"): return false
	var next := get_button_named("MissionNext")
	for target in ["pine_survey", "depot_dispatch", FLOODWAY_ID]:
		if not check(await click(next) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual Next selects " + target): return false
	if not check(await click(menu.start_button) and await wait_scene(FLOODWAY),
		"real Start opens the distinct floodway scene"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	if not _accept_crossing_map(5.3, 4.7, "west_crossing", "spawn has both entries, no clipped exit"): return false
	return check(_at_spawn() and str(snapshot().get("active", {}).get("mission_id", "")) == FLOODWAY_ID,
		"campaign binds to the actual grounded floodway scene", {"spawn": str(player.global_position)})

func _at_spawn() -> bool:
	return player.input_enabled and not paused and player.is_on_floor() 		and absf(player.global_position.x) < 0.45 and absf(player.global_position.z - SPAWN_Z) < 0.55

func _phase() -> String:
	return str(mission.get("phase"))

func _remaining() -> float:
	return float(mission.get("phase_remaining"))

func _stage() -> int:
	return int(mission.get("route_stage"))

func _wait_phase(wanted: String, remaining: float = 0.0) -> bool:
	for tick in 1020:
		if _phase() == wanted and _remaining() >= remaining:
			return check(true, "observed physical " + wanted + " phase without changing clock",
				{"remaining": _remaining(), "elapsed_ticks": tick})
		await ticks()
	return check(false, "timed out waiting for actual " + wanted, {"current": _phase(), "remaining": _remaining()})

func _pending(events: Array, receipt_count: int, label: String) -> bool:
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	return check(active.get("mission_id") == FLOODWAY_ID and active.get("interactions", []) == events
		and not active.get("extraction_confirmed", false) and not bool(mission.get("completed"))
		and float(mission.get("extraction")) <= 0.001 and profile.get("receipts", {}).size() == receipt_count
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		label, {"active": active, "extraction": mission.get("extraction"), "stage": _stage(), "phase": _phase()})

func _grounded(x: float, z: float, label: String) -> bool:
	if not await move_to(Vector3(x, 0, z), label, 0.24): return false
	return check(player.is_on_floor(), "grounded at " + label, {"point": str(player.global_position)})

func _walk_clean(kind: String) -> bool:
	var x := WEST_X if kind == "west" else EAST_X
	var near := 4.7 if kind == "west" else 5.3
	if not await _grounded(x, SPAWN_Z, kind + " south staging"): return false
	if kind == "east":
		# The staging armor legitimately owns the world prompt. Walk past it,
		# but stay south of the entry before observing the route locator.
		if not await _grounded(EAST_X, 9.0, "east approach clear of gear"): return false
		if not await _wait_phase("rising", 0.65): return false
		if not check(_stage() == 0, "dry-start gate still closed to new east entrants once rising"): return false
		if not _accept_crossing_map(5.3, 4.7, "west_crossing", "fresh rising phase highlights the accessible west entry"): return false
		if not _accept_route_target(WEST_X, 4.7, "西侧高桥 · 常开", "fresh rising phase world marker agrees with minimap"): return false
		if not await _wait_phase("dry", 4.55): return false
		if not _accept_crossing_map(5.3, 4.7, "east_crossing", "dry phase restores preferred east entry near player"): return false
		if not _accept_route_target(EAST_X, 5.3, "东侧低桥", "dry phase world marker preserves east entry"): return false
	for p in [near, 0.0, -near, FAR_BANK]:
		if not await _grounded(x, p, "%s crossing z=%0.1f" % [kind, p]): return false
		if kind == "west" and is_zero_approx(p):
			if not await _wait_phase("wet", 0.85): return false
			if not check(_stage() == 2 and str(mission.get("route_kind")) == "west",
				"west route remains valid through actual flow", {"stage": _stage()}): return false
			if not _accept_crossing_map(5.3, -4.7, "west_crossing", "west midway advances west marker only"): return false
	if not check(bool(mission.get("crossed")) and str(mission.get("route_kind")) == kind,
		"observed legitimate ordered crossing on " + kind,
		{"route": mission.get("route_kind"), "stage": _stage(), "phase": _phase()}): return false
	if not _pending([EVENT], 4, "crossing records exactly one event but not the reward"): return false
	await check_live_backpack("北岸出口内停留撤离", "M5 after real crossing")
	if not _accept_minimap(MinimapRouteProbe.FLOOD, {"extraction": Vector2(0, -13)},
		"extraction", "valid crossing exposes north exit only"): return false
	return await _finish_at_exit()

func _finish_at_exit() -> bool:
	if not await _grounded(0.0, FAR_BANK, "north approach"): return false
	if not await _grounded(EXIT.x, EXIT.z, "authorized actual north exit"): return false
	await ticks(55)
	var countdown := float(mission.get("extraction"))
	if not check(countdown > 0.1 and countdown < 0.95 and not paused,
		"physical exit starts a dwell, not instant settlement", {"fraction": countdown}): return false
	if mode == "grounded" and not await interrupt_exit_dwell_with_jump(1.75, 0.55): return false
	for i in 205:
		if paused: break
		await ticks()
	return check(paused and bool(mission.get("completed")),
		"ordinary dwell triggers true settlement", {"fraction": mission.get("extraction")})

func _walk_wet_then_redeploy() -> bool:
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
	if not await pause_redeploy(): return false
	return check(_at_spawn() and _stage() == 0 and not bool(mission.get("crossed")),
		"redeploy clears traversal and returns to the actual grounded spawn") 		and _pending([], 5, "replacement sortie starts without inherited objective, extraction or reward")

func _settlement(label: String) -> bool:
	var profile := snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var found := 0
	for item: Dictionary in receipts.values():
		if item.get("mission_id") == FLOODWAY_ID and item.get("outcome") == "extracted" 			and item.get("rewards", {}).size() == 1 and int(item.get("rewards", {}).get(REWARD, 0)) == 1:
			found += 1
	return check(_earlier(profile) and found == 1 and receipts.size() == 5 and profile.get("active", {}).is_empty()
		and FLOODWAY_ID in profile.get("completed_missions", []) and int(profile.get("stash", {}).get(REWARD, 0)) == 1,
		label, {"extracted": found, "receipts": receipts.size(), "stash": profile.get("stash", {})})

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
		"read":
			_settlement("fresh process reads the floodway receipt and four earlier rewards unchanged")
		_:
			check(false, "unknown floodway mode " + mode)
	finish()
