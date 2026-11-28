extends "res://tests/test_floodway_input.gd"
## Optional QA, one normal west/high-bridge sortie from an independently earned four-clear profile.
const FPS := 30
const MARKS := ["menu", "spawn", "west_entry", "west_mid_wet", "north_bank", "exit_dwell", "settlement", "return"]
var frame_zero := 0
var marks: Array[Dictionary] = []
var windowed := false

func note(id: String) -> void:
	var frame := Engine.get_process_frames() - frame_zero
	marks.append({"id": id, "frame": frame, "seconds": float(frame) / FPS})
	print("FLOOD_MOVIE_MARK|", id, "|", frame)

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
		"method": "normal menu, ordinary synthetic click/WASD, live high bridge across flowing floodwater, dwell, settlement and normal return; independently earned four-clear profile"
	}, "  "))
	file.close()
	print("FLOOD_MOVIE_RESULT|%d|%d|%d" % [marks.size(), evidence.size(), failures.size()])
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
	if not await _grounded(WEST_X, SPAWN_Z, "west south staging") or not await _grounded(WEST_X, 4.7, "west near gate"):
		finish(); return
	note("west_entry")
	if not await _grounded(WEST_X, 0.0, "high bridge midpoint") or not await _wait_phase("wet", 0.85):
		finish(); return
	if not check(_stage() == 2 and str(mission.get("route_kind")) == "west", "normal west route still valid during live wet flow"):
		finish(); return
	note("west_mid_wet")
	if not await _grounded(WEST_X, -4.7, "west far gate") or not await _grounded(WEST_X, FAR_BANK, "west north bank"):
		finish(); return
	if not check(bool(mission.get("crossed")) and str(mission.get("route_kind")) == "west", "valid ordered west crossing") or not _pending([EVENT], 4, "one crossing, no early payment"):
		finish(); return
	if not _accept_minimap(MinimapRouteProbe.FLOOD, {"extraction": Vector2(0,-13)}, "extraction", "west cross exposes only the authorized exit"):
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
