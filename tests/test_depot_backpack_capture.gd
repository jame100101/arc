extends "res://tests/test_depot_input.gd"
## One uninterrupted sample stream from partial console interaction through Backpack and back.
const STRIDE := 7
var take := ""
var capture_start := -1
var capture_problem := ""
var samples: Array[Dictionary] = []
var markers: Array[Dictionary] = []

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--take="): take = arg.trim_prefix("--take=")
	if not take.is_empty():
		if not take.is_absolute_path() or DisplayServer.get_name() == "headless" or DirAccess.make_dir_absolute(take) != OK:
			quit(2); return
		RenderingServer.render_loop_enabled = false
	root.size = VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "main menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton") or not await deploy_depot(): finish(); return
	if not await move_to(Vector3(0,0,6.25), "south transfer lane", 0.30) or not await move_to(POWER_APPROACH, "power control", 0.30) or not _prompt(POWER): finish(); return
	if not await _sequence(): check(false, "sequence incomplete")
	finish()

func _mark(name: String) -> void:
	markers.append({"name": name, "offset": Engine.get_process_frames() - capture_start,
		"progress": _progress(), "hold_latched": bool(mission.get_ui_state().get("interaction_requires_release"))})

func _sample() -> void:
	var i := Engine.get_process_frames() - capture_start
	if i % STRIDE != 0 or not capture_problem.is_empty(): return
	if samples.size() >= 60:
		capture_problem = "bounded frame limit"; return
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var file := "depot-%04d.jpg" % samples.size()
	if img == null or img.get_size() != VIEW or img.save_jpg(take.path_join(file), 0.94) != OK:
		capture_problem = "could not capture the actual viewport"; return
	samples.append({"file": file, "offset": i})

func _sequence() -> bool:
	var gate := mission.get_node_or_null("Gate") as Node3D
	var inventory := mission.find_child("WenrexaInventory", true, false) as Control
	if not check(gate != null and inventory != null and not inventory.visible, "real gate and closed Backpack present"): return false
	var closed_y := gate.global_position.y
	# Camera work uses an ordinary relative mouse event to look toward the console.
	if DisplayServer.get_name() != "headless":
		var rig: CameraRig = player.get_node("CameraRig")
		var cabinet := mission.get_node_or_null("PowerCabinet") as Node3D
		if cabinet == null: return check(false, "real cabinet missing")
		var v := (cabinet.global_position - player.global_position).normalized() + (gate.global_position - player.global_position).normalized()
		var angle := atan2(-v.x, -v.z)
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(-wrapf(angle - rig.yaw, -PI, PI) / rig.mouse_sensitivity, 0)
		motion.screen_relative = motion.relative
		motion.position = Vector2(root.size) * 0.5
		motion.global_position = motion.position
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await ticks(22)
	capture_start = Engine.get_process_frames()
	if not take.is_empty():
		process_frame.connect(_sample)
		_sample()
	_mark("near_console")
	await frames(12)
	push_key(KEY_E, true)
	await frames(28)
	if not check(_progress() > 0.05 and _progress() < 0.85, "power progress partial", {"progress": _progress()}): return false
	_mark("partial")
	await tap_key(KEY_TAB)
	if not check(paused and inventory.is_visible_in_tree() and Input.is_action_pressed("interact") and _progress() <= 0.001,
		"Backpack opens and cancels partial power while E stays down"): return false
	_mark("backpack")
	await frames(34)
	await tap_key(KEY_TAB)
	if not check(not paused and not inventory.visible and player.input_enabled and Input.is_action_pressed("interact"),
		"Backpack closes while old E remains down"): return false
	_mark("returned")
	await frames(75)
	if not _pending([], "old hold never commits or grants reward") or not check(_progress() <= 0.001 and is_equal_approx(closed_y, gate.global_position.y),
		"old hold keeps gate physically closed"): return false
	_mark("old_hold_rejected")
	push_key(KEY_E, false)
	await frames(15)
	if not check(not bool(mission.get_ui_state().get("interaction_requires_release")), "release clears gate latch"): return false
	_mark("released")
	push_key(KEY_E, true)
	await frames(103)
	push_key(KEY_E, false)
	if not _pending([POWER], "fresh hold commits only one power event without a payout"): return false
	await frames(40)
	if not check(gate.global_position.y - closed_y >= 3.2, "fresh hold raises physical gate"): return false
	_mark("gate_raised")
	await frames(15)
	if process_frame.is_connected(_sample): process_frame.disconnect(_sample)
	if not take.is_empty():
		if not check(capture_problem.is_empty() and samples.size() >= 35, "continuous actual samples complete", {"count":samples.size(),"error":capture_problem}): return false
		var f := FileAccess.open(take.path_join("samples.json"), FileAccess.WRITE)
		if f == null: return false
		f.store_string(JSON.stringify({"stride":STRIDE,"engine_hz":60,"samples":samples,"markers":markers},"  "))
		f.close()
	return true
