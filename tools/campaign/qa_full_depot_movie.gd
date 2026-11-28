extends "res://tests/test_depot_input.gd"
## Optional QA; use an isolated copy of a normally earned three-clear profile.
const FPS := 30
var first_frame := 0
var marks: Array[Dictionary] = []
var rendered := false

func mark(id: String) -> void:
	var f := Engine.get_process_frames() - first_frame
	marks.append({"id": id, "frame": f, "seconds": float(f) / FPS})
	print("DEPOT_MOVIE_MARK|", id, "|", f)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({
		"fps": FPS, "width": 1280, "height": 720, "rendered": rendered,
		"events": marks, "steps": evidence, "failures": failures,
		"engine_frames": Engine.get_process_frames() - first_frame,
		"method": "normal ARC menu and Depot mission, synthetic keyboard and clicks, earned isolated profile"
	}, "  "))
	file.close()
	print("DEPOT_MOVIE_RESULT|%d|%d|%d" % [marks.size(), evidence.size(), failures.size()])
	quit(0 if failures.is_empty() and marks.size() == 8 else 1)

func run() -> void:
	first_frame = Engine.get_process_frames()
	rendered = DisplayServer.get_name() != "headless"
	if not check(not output.is_empty() and (rendered or "--headless-check" in OS.get_cmdline_user_args()), "capture path and mode are explicit"):
		quit(2)
		return
	if not check(not rendered or (root.size == Vector2i(1280, 720) and RenderingServer.render_loop_enabled), "real 720p rendering available"):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"):
		finish(); return
	mark("menu")
	await frames(39)
	if not await deploy_depot():
		finish(); return
	mark("depot")
	await frames(22)
	var gate := mission.get_node_or_null("Gate") as Node3D
	if not check(gate != null, "live gate exists"):
		finish(); return
	var initial_y := gate.global_position.y
	if not await move_to(Vector3(0,0,6.25), "south transfer lane", 0.30) or not await move_to(POWER_APPROACH, "power control", 0.30) or not _prompt(POWER):
		finish(); return
	mark("power")
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER], "normal E hold records power without payment"):
		finish(); return
	await ticks(45)
	if not check(gate.global_position.y - initial_y >= 3.2, "powered gate physically raised"):
		finish(); return
	mark("gate")
	if not await move_to(Vector3(0,0,6.25), "return to lane", 0.30) or not await move_to(Vector3(0,0,-3.75), "through actual raised gate", 0.30) or not await move_to(SEND_APPROACH, "north dispatch control", 0.30) or not _prompt(SEND):
		finish(); return
	mark("dispatch")
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER, SEND], "ordered dispatch recorded without early reward"):
		finish(); return
	if not await move_to(Vector3(0,0,-3.75), "exit approach lane", 0.30) or not await move_to(EXIT, "authorized exit", 0.45):
		finish(); return
	await ticks(34)
	var progress := float(mission.get_ui_state().get("extraction", 0.0))
	if not check(progress > 0.05 and progress < 0.9 and not paused, "ordinary timed extraction, not instant completion", {"progress": progress}):
		finish(); return
	mark("dwell")
	for i in 205:
		if paused: break
		await frames()
	if not check(mission.get_ui_state().get("completed", false) and paused and find_settlement_return() != null, "actual settlement is visible") or not _settlement("Depot paid once and prior receipts retained"):
		finish(); return
	mark("settlement")
	await frames(85)
	if not await return_after_settlement():
		finish(); return
	if not check(current_scene.entries.any(func(e): return e.get("mission_id") == "floodway_transit"), "returned menu exposes M5"):
		finish(); return
	mark("return")
	await frames(39)
	finish()
