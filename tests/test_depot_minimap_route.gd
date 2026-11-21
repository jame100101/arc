extends "res://tests/test_depot_input.gd"
## Read-only marker probes during normal Depot player input.

const RouteMap = preload("res://tests/minimap_route_probe.gd")
const FLOOR := Rect2(-18, -14, 36, 28)
const POWER_AT := Vector2(-4, 5)
const SEND_AT := Vector2(4, -5)
const EXIT_AT := Vector2(0, -11)

func _markers(expected: Dictionary, chosen: String, label: String) -> bool:
	var result := RouteMap.actor_map(mission, player, FLOOR, expected, chosen)
	return check(result.ok, label, result)

func _marker_ids() -> Array:
	var instrument: Variant = mission.get_node("HUD").get("_instruments")
	var rows: Array = instrument.live_markers(mission.get_ui_state())
	return rows.map(func(row: Dictionary): return row.id)

func deploy_depot() -> bool:
	if not await super.deploy_depot(): return false
	if mode == "baseline":
		return check(_marker_ids() == [POWER, SEND, "extraction"],
			"exact baseline prematurely advertises all three waypoints", {"markers": _marker_ids()})
	return _markers({POWER: POWER_AT}, POWER, "spawn shows only the authored powered-off control")

func _pending(events: Array, label: String) -> bool:
	if not super._pending(events, label): return false
	if events.is_empty():
		return check(_marker_ids() == [POWER, SEND, "extraction"], "baseline still advertises premature routes after partial hold") 			if mode == "baseline" else _markers({POWER: POWER_AT}, POWER, "partial hold does not advance minimap")
	if events == [POWER] and not bool(mission.get("_gate_fully_open")):
		return check(_marker_ids() == [SEND, "extraction"], "baseline advertises dispatch and exit before physical gate stops") 			if mode == "baseline" else _markers({}, "", "gate rising removes prior power and does not point beyond a closed gate")
	if events == [POWER]:
		return check(_marker_ids() == [SEND, "extraction"], "baseline retains premature exit with dispatch") 			if mode == "baseline" else _markers({SEND: SEND_AT}, SEND, "after physical opening, only dispatch is marked even at premature exit")
	return check(_marker_ids() == ["extraction"], "baseline sends to authored exit") if mode == "baseline" 		else _markers({"extraction": EXIT_AT}, "extraction", "actual dispatch changes sole waypoint to authorized exit")

func _capture(file: String) -> bool:
	if file == "01-depot-locked-gate.png" and mode != "baseline":
		if not _markers({POWER: POWER_AT}, POWER, "physical blocked gate does not expose the next marker"): return false
	return await super._capture(file)

func _settlement(label: String) -> bool:
	if not super._settlement(label): return false
	if mode == "baseline":
		return check(_marker_ids() == ["extraction"], "baseline stale exit still present in minimap data at settlement")
	return _markers({}, "", "actual settlement has no stale minimap marker")

func _normal_floodway_after_depot() -> bool:
	if not await return_after_settlement(): return false
	var menu := current_scene
	if not check(menu.entries[menu.selected].get("id") == "training" and await click(get_button_named("Map_campaign")),
			"ordinary main menu still defaults to training and original campaign row works"): return false
	for id: String in ["pine_survey", DEPOT_ID, "floodway_transit"]:
		if not check(await click(menu.mission_next) and menu.entries[menu.selected].get("mission_id") == id, "normal arrow selects " + id): return false
	if not check(await click(menu.start_button) and await wait_scene("res://scenes/maps/floodway.tscn"), "normal menu enters newly unlocked floodway"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var instr: Variant = mission.get_node("HUD").get("_instruments")
	var markers: Array = _marker_ids()
	return check(instr._map_viewport.world_3d == mission.get_world_3d() and markers.has("west_crossing") and markers.has("east_crossing")
		and not POWER in markers and not SEND in markers and not "extraction" in markers,
		"next map uses own live geometry and only own legal initial markers", {"markers": markers})

func _terminal_vitals_probe() -> bool:
	var vitals: Node = mission.get_node("FieldVitals")
	# Depot has no authored hostile. Drive the real common vitals API in an isolated test;
	# this probes failure handling, not a Depot combat encounter or natural cause.
	vitals.apply_combat_damage(999999)
	await frames(15)
	var after := snapshot()
	return check(campaign.receipt.get("outcome") == "failed" and campaign.receipt.get("rewards") == {}
		and after.get("active", {}).is_empty() and int(after.get("stash", {}).get(REWARD, 0)) == 0
		and not "floodway_transit" in after.get("unlocked_missions", []),
		"controlled terminal vitals input writes actual failed receipt without advancing campaign") 		and _markers({}, "", "terminal failure has no stale Depot markers") and await return_after_settlement()

func run() -> void:
	root.size = Vector2i(1280,720) if visual_dir.is_empty() else VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"baseline", "markers":
			if await deploy_depot() and await drive_depot() and _settlement("one original manifest reward and normal settlement"):
				if mode == "markers":
					await frames(3)
					var instrument: Variant = mission.get_node("HUD").get("_instruments")
					if check(not instrument._map_image.is_visible_in_tree(), "existing minimap remains hidden in settled frame"):
						await _normal_floodway_after_depot()
		"restart":
			if await deploy_depot() and await drive_redeploy():
				_markers({POWER: POWER_AT}, POWER, "same-map redeploy restores only power at physically locked gate")
		"failure":
			if await deploy_depot(): await _terminal_vitals_probe()
		_:
			check(false, "unknown Depot minimap test mode " + mode)
	finish()
