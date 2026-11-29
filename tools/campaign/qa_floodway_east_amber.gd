extends "res://tests/test_floodway_input.gd"
## Optional QA, one normal east/low-bridge sortie, started dry and finished during rising water from an independently earned four-clear profile.
const FPS := 30
const MARKS := ["menu", "spawn", "east_entry_dry", "east_mid_rising", "east_far_rising", "north_bank", "exit_dwell", "settlement", "return"]
var frame_zero := 0
var marks: Array[Dictionary] = []
var windowed := false

func note(id: String) -> void:
	var frame := Engine.get_process_frames() - frame_zero
	marks.append({"id": id, "frame": frame, "seconds": float(frame) / FPS})
	print("FLOOD_EAST_AMBER_MARK|", id, "|", frame)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		quit(2); return
	var ids: Array = marks.map(func(m: Dictionary): return m.id)
	var completed := ids == MARKS and failures.is_empty()
	file.store_string(JSON.stringify({
		"fps": FPS, "width": 1280, "height": 720, "rendered": windowed, "complete": completed,
		"events": marks, "steps": evidence, "failures": failures,
		"engine_frames": Engine.get_process_frames() - frame_zero,
		"method": "normal menu, ordinary synthetic click/WASD, live east low bridge with a dry entry and a rising-water completion, dwell, settlement and normal return; independently earned four-clear profile"
	}, "  "))
	file.close()
	print("FLOOD_EAST_AMBER_RESULT|%d|%d|%d" % [marks.size(), evidence.size(), failures.size()])
	quit(0 if completed else 1)

func run() -> void:
	frame_zero = Engine.get_process_frames()
	windowed = DisplayServer.get_name() != "headless"
	if not check(not output.is_empty() and (windowed or "--headless-check" in OS.get_cmdline_user_args()), "capture path and mode explicit"):
		quit(2); return
	if not check(not windowed or (root.size == Vector2i(1280, 720) and RenderingServer.render_loop_enabled), "real 720p rendering available"):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu loaded"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"):
		finish(); return
	note("menu")
	await frames(39)
	if not await _deploy():
		finish(); return
	note("spawn")
	if not await _grounded(EAST_X, SPAWN_Z, "east south staging") or not await _grounded(EAST_X, 9.0, "east approach"):
		finish(); return
	if not await _wait_phase("dry", 4.55):
		finish(); return
	if not await _grounded(EAST_X, 5.3, "east near gate"):
		finish(); return
	if not check(_phase() == "dry" and _stage() == 1 and str(mission.get("route_kind")) == "east", "east route started while dry"):
		finish(); return
	note("east_entry_dry")
	if not await _grounded(EAST_X, 0.0, "east midpoint"):
		finish(); return
	if not await _wait_phase("rising", 1.8):
		finish(); return
	var state: Dictionary = mission.get_ui_state()
	if not check(_stage() == 2 and state.objective_detail == "东桥水位上涨，已上桥就尽快通过", "rising water keeps the already-started crossing and tells the player to continue"):
		finish(); return
	if not _accept_crossing_map(-5.3, 4.7, "east_crossing", "rising shows east far gate"):
		finish(); return
	note("east_mid_rising")
	if not await _grounded(EAST_X, -5.3, "east far gate"):
		finish(); return
	if not check(_phase() == "rising" and bool(mission.get("crossed")) and str(mission.get("route_kind")) == "east", "three east gates completed before high flow", {"phase":_phase(), "remaining":_remaining()}):
		finish(); return
	note("east_far_rising")
	if not await _grounded(EAST_X, FAR_BANK, "east north bank") or not _pending([EVENT], 4, "one crossing, no early payment"):
		finish(); return
	if not _accept_minimap(MinimapRouteProbe.FLOOD, {"extraction": Vector2(0,-13)}, "extraction", "east cross exposes only the authorized exit"):
		finish(); return
	note("north_bank")
	if not await _grounded(0.0, FAR_BANK, "north approach") or not await _grounded(EXIT.x, EXIT.z, "authorized actual north exit"):
		finish(); return
	await ticks(55)
	var countdown := float(mission.get("extraction"))
	if not check(countdown > 0.1 and countdown < 0.95 and not paused, "timed exit dwell, no instant settlement", {"fraction": countdown}):
		finish(); return
	note("exit_dwell")
	for i in 205:
		if paused: break
		await ticks()
	if not check(paused and bool(mission.get("completed")) and find_settlement_return() != null, "actual success settlement visible") or not _settlement("one floodway reward preserves four prior clears"):
		finish(); return
	note("settlement")
	await frames(85)
	if not await return_after_settlement():
		finish(); return
	if not check(current_scene.entries.any(func(e): return e.get("mission_id") == "ridge_relay_defense"), "returned menu exposes Ridge"):
		finish(); return
	note("return")
	await frames(39)
	finish()
