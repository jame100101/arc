extends "res://tests/test_ridge_input.gd"
## Same-process natural defeat and retry. Record one contiguous, late successful segment.
const STRIDE := 6
const LIMIT := 330
var capture_dir := ""
var recording := false
var process_tick := 0
var sample_ticks: Array[int] = []
var markers: Array[Dictionary] = []
var capture_error := OK

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--retry-capture="): capture_dir = arg.trim_prefix("--retry-capture=")
	super._initialize()

func _sample() -> void:
	if not recording or capture_dir.is_empty() or capture_error != OK: return
	process_tick += 1
	if process_tick % STRIDE != 1: return
	if sample_ticks.size() >= LIMIT:
		capture_error = ERR_OUT_OF_MEMORY
		return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW:
		capture_error = ERR_CANT_CREATE
		return
	capture_error = image.save_jpg(capture_dir.path_join("frame-%04d.jpg" % (sample_ticks.size() + 1)), 0.94)
	if capture_error == OK: sample_ticks.append(process_tick)

func _mark(label: String) -> void:
	var state := _state()
	markers.append({"label": label, "sample": sample_ticks.size(), "frame": Engine.get_process_frames(),
		"physics": Engine.get_physics_frames(), "state": state})

func _fire_at(guard: Node3D) -> bool:
	var last := int(_state().wave) == 2 and int(_state().remaining) == 1
	if last:
		recording = true
		_mark("final_scout")
	var success: bool = await super._fire_at(guard)
	if last and success: _mark("final_scout_down")
	return success

func _pending(events: Array, receipts: int, label: String) -> bool:
	var ok := super._pending(events, receipts, label)
	if ok and events == [EVENT]: _mark("defense_complete_no_reward")
	return ok

func run() -> void:
	root.size = VIEW
	if not capture_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless" and not DirAccess.dir_exists_absolute(capture_dir)
			and DirAccess.make_dir_recursive_absolute(capture_dir) == OK, "fresh real output directory"): finish(); return
		RenderingServer.render_loop_enabled = false
		process_frame.connect(_sample)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	# No save fault injection on this route. The normal defeat and redeploy use the unmodified store.
	mode = "failure"
	if not await _deploy() or not await _enemy_failure(): finish(); return
	retry_failure_receipt = snapshot().get("receipts", {}).get("sortie-6", {}).duplicate(true)
	if not check(not retry_failure_receipt.is_empty() and snapshot().get("active", {}).get("id") == "sortie-7",
		"actual unpaid defeat remains and the new active sortie has a different id"): finish(); return
	# The inherited label selects the two-receipt assertion only; no campaign state is mutated.
	mode = "failure-save-clear"
	if not await _defend() or not _settlement(): finish(); return
	_mark("extracted_once")
	await frames(78)
	recording = false
	if not await return_after_settlement(): finish(); return
	check(snapshot().get("receipts", {}).get("sortie-6", {}) == retry_failure_receipt
		and int(snapshot().get("stash", {}).get(REWARD, 0)) == 1, "normal return preserves failure and one reward")
	check(markers.size() == 4 and markers[3].physics > markers[0].physics,
		"final actual combat through settlement markers in one second-sortie session")
	if not capture_dir.is_empty():
		check(sample_ticks.size() >= 40 and capture_error == OK, "unbroken captured segment", {"frames": sample_ticks.size(), "error": capture_error})
		var f := FileAccess.open(capture_dir.path_join("capture.json"), FileAccess.WRITE)
		if f == null: check(false, "write capture receipt")
		else:
			f.store_string(JSON.stringify({"markers": markers, "ticks": sample_ticks, "stride": STRIDE, "fps": 10}, "  "))
			f.close()
	finish()
