extends "res://tests/test_campaign_first_four.gd"
## Continuous 10 Hz window from the end of M3 to entering M4, while the
## inherited normal route still actually plays all four missions and settles.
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
	_visual = DisplayServer.get_name() != "headless" and mode == "first-four"
	if _visual:
		RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	await super.run()

func _observe() -> void:
	if _done or mode != "first-four":
		return
	var frame := Engine.get_process_frames()
	if _first_tick < 0:
		if not is_instance_valid(mission) or current_scene != mission:
			return
		if current_scene.scene_file_path != FOREST:
			return
		var dwell: float = mission.extraction
		var active: Dictionary = snapshot().get("active", {})
		if active.get("mission_id") != Route.SURVEY or dwell <= 0.67 or dwell >= 0.90 or paused:
			return
		_first_tick = frame
		_mark("m3_live_exit", {"progress": dwell})
	if _events.size() >= 3:
		_observe_depot_open(frame)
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
		if not check(find_settlement_return() != null, "successful M3 result is visible before clicking Return"):
			return false
		_mark("m3_settlement")
		await frames(48)
	var result: bool = await super.return_after_settlement()
	if result and handoff:
		_mark("main_menu")
	return result

func _play_depot() -> void:
	await frames(44)
	await super._play_depot()

func _observe_depot_open(frame: int) -> void:
	if not is_instance_valid(current_scene) or current_scene.scene_file_path != Depot.DEPOT or paused:
		return
	var pc := current_scene.get_node_or_null("Player") as CharacterBody3D
	if pc == null or not pc.input_enabled or not pc.is_on_floor():
		return
	var active: Dictionary = snapshot().get("active", {})
	if active.get("mission_id") != Depot.DEPOT_ID or active.get("id") != "sortie-4":
		return
	var hud := current_scene.get_node_or_null("HUD")
	if hud == null or hud._objective() != "到西侧供电柜启动闸门":
		return
	if not _events.any(func(event): return event.id == "m4_live_depot"):
		var data: Dictionary = current_scene.get_ui_state()
		_mark("m4_live_depot", {"objective": hud._objective(), "marker": data.get("target_label"), "id": active.get("id")})
	for event in _events:
		if event.id == "m4_live_depot" and frame - int(event.tick) >= 60:
			_last_tick = frame
			_done = true

func finish() -> void:
	if mode == "first-four":
		check(_events.map(func(event): return event.id) == [
			"m3_live_exit", "m3_settlement", "main_menu", "m4_live_depot"
		] and _last_tick > _first_tick, "complete live M3-to-M4 capture window")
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
