extends "res://tests/test_campaign_main_six.gd"
## Continuous 10 Hz window from the end of M4 to entering M5, while the
## inherited normal route still actually plays five missions and settles.
const STRIDE := 6
var _first_tick := -1
var _last_tick := -1
var _visual := false
var _events: Array[Dictionary] = []
var _images: Array[Dictionary] = []
var _done := false

func run() -> void:
	if output.is_empty():
		push_error("--evidence must point to an isolated evidence prefix.")
		quit(2)
		return
	_visual = DisplayServer.get_name() != "headless" and mode == "main-six"
	if _visual:
		RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	await super.run()

func _observe() -> void:
	if _done or mode != "main-six":
		return
	var frame := Engine.get_process_frames()
	if _first_tick < 0:
		if not is_instance_valid(mission) or current_scene != mission:
			return
		if current_scene.scene_file_path != Depot.DEPOT:
			return
		var dwell: float = mission.extraction
		var active: Dictionary = snapshot().get("active", {})
		if active.get("mission_id") != Depot.DEPOT_ID or dwell <= 0.67 or dwell >= 0.90 or paused:
			return
		_first_tick = frame
		_mark("m4_live_exit", {"progress": dwell})
	if _events.size() >= 3:
		_observe_floodway_open(frame)
	if _done or not _visual or (frame - _first_tick) % STRIDE != 0:
		return
	if _images.size() >= 240:
		failures.append("continuous capture exceeded the planned wall of 240 samples")
		_done = true
		return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	var name := "%s-%04d.png" % [output, _images.size()]
	if image.get_size() != Vector2i(1280, 720) or image.save_png(name) != OK:
		failures.append("rendered image missing or wrong size")
		_done = true
		return
	_images.append({
		"tick": frame,
		"scene": current_scene.scene_file_path if is_instance_valid(current_scene) else "",
	})

func _mark(id: String, details: Dictionary = {}) -> void:
	_events.append({"id": id, "tick": Engine.get_process_frames(), "details": details})

func return_after_settlement() -> bool:
	var handoff := not _done and _first_tick >= 0
	if handoff:
		if not check(find_settlement_return() != null, "successful M4 result is visible before clicking Return"):
			return false
		_mark("m4_settlement")
		await frames(48)
	var result: bool = await super.return_after_settlement()
	if result and handoff:
		_mark("main_menu")
	return result

func _play_final_routes() -> void:
	await frames(44)
	var fourth := snapshot()
	if not _four_distinct(fourth) or not await FinalRoutes._deploy(self):
		return
	var opened := snapshot()
	if not check(root.get_node_or_null("ArcCampaign") == campaign and opened.get("active", {}).get("id") == "sortie-5"
		and int(opened.get("generation")) > int(fourth.get("generation"))
		and opened.get("receipts") == fourth.get("receipts") and opened.get("stash") == fourth.get("stash"),
		"actual handoff starts M5 without changing the four earlier rewards"):
		return
	await frames(64)
	if not await FinalRoutes._walk_clean(self, "west") or not FinalRoutes._settlement(self, "actual M5 west clear"):
		return
	var fifth := snapshot()
	for id in fourth.get("receipts", {}):
		if not check(fourth.get("receipts", {}).get(id) == fifth.get("receipts", {}).get(id), "M5 preserves " + id):
			return
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	if await return_after_settlement():
		check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and fifth == snapshot(),
			"ordinary M5 Return preserves five paid receipts", {"sha256":digest})

func _read_completion() -> void:
	var snapshot_before := snapshot()
	var digest := FileAccess.get_sha256(PROFILE_PATH)
	if not FinalRoutes._settlement(self, "fresh process recovers five actual receipts"):
		return
	if not check("ridge_relay_defense" in snapshot_before.get("unlocked_missions", [])
		and not "ridge_relay_defense" in snapshot_before.get("completed_missions", []), "Ridge unlocked, not completed"):
		return
	await frames(45)
	check(not digest.is_empty() and digest == FileAccess.get_sha256(PROFILE_PATH) and snapshot_before == snapshot(),
		"fresh idle menu preserves exact save", {"sha256":digest})

func _observe_floodway_open(frame: int) -> void:
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != FinalRoutes.FLOODWAY or paused:
		return
	var pc := current_scene.get_node_or_null("Player") as CharacterBody3D
	if pc == null or not pc.input_enabled or not pc.is_on_floor():
		return
	var active: Dictionary = snapshot().get("active", {})
	if active.get("mission_id") != FinalRoutes.FLOODWAY_ID or active.get("id") != "sortie-5":
		return
	var hud := current_scene.get_node_or_null("HUD")
	if hud == null or hud._objective() != "沿西侧高桥或东侧低桥穿越泄洪渠":
		return
	if not _events.any(func(event): return event.id == "m5_live_floodway"):
		var data: Dictionary = current_scene.get_ui_state()
		_mark("m5_live_floodway", {"objective": hud._objective(), "marker": data.get("target_label"), "id": active.get("id")})
	for event in _events:
		if event.id == "m5_live_floodway" and frame - int(event.tick) >= 60:
			_last_tick = frame
			_done = true

func finish() -> void:
	if mode == "main-six":
		check(_events.map(func(event): return event.id) == [
			"m4_live_exit", "m4_settlement", "main_menu", "m5_live_floodway"
		] and _last_tick > _first_tick, "complete live M4-to-M5 capture window")
		if _visual:
			check(_images.size() > 36 and _images.size() <= 240 and _images[0].tick == _first_tick,
				"capture starts at the actual exit countdown")
			for i in range(1, _images.size()):
				if _images[i].tick != _images[0].tick + i * STRIDE:
					check(false, "capture has a missing or duplicated tick"); break
		var file := FileAccess.open(output + "-capture.json", FileAccess.WRITE)
		if file == null:
			check(false, "capture metadata write failed")
		else:
			file.store_string(JSON.stringify({
				"fixed_steps_per_second": 60, "frame_stride": STRIDE, "driver": DisplayServer.get_name(),
				"adapter": RenderingServer.get_video_adapter_name(), "first_tick": _first_tick,
				"last_tick": _last_tick, "images": _images, "events": _events, "failures": failures
			}))
			file.close()
	super.finish()
