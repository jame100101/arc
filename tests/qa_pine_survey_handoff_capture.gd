extends "res://tests/test_pine_first_three.gd"
## Continuous 10 Hz window from the end of M2 to entering M3, while the
## inherited normal route still actually plays all three missions and settles.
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
	_visual = DisplayServer.get_name() != "headless" and mode == "first-three"
	if _visual:
		RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	await super.run()

func _observe() -> void:
	if _done or mode != "first-three":
		return
	var frame := Engine.get_process_frames()
	if _first_tick < 0:
		if not is_instance_valid(mission) or current_scene != mission:
			return
		var dwell: float = mission.extraction
		var active: Dictionary = snapshot().get("active", {})
		if active.get("mission_id") != RELAY or dwell <= 0.67 or dwell >= 0.90 or paused:
			return
		_first_tick = frame
		_mark("m2_live_exit", {"progress": dwell})
	if _events.size() >= 3:
		_observe_survey_open(frame)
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
		if not check(find_settlement_return() != null, "successful M2 result is visible before clicking Return"):
			return false
		_mark("m2_settlement")
		await frames(60)
	var result: bool = await super.return_after_settlement()
	if result and handoff:
		_mark("main_menu")
	return result

func _play_survey() -> void:
	await frames(50)
	await super._play_survey()

func _observe_survey_open(frame: int) -> void:
	if not is_instance_valid(mission) or current_scene != mission or paused:
		return
	var state: Dictionary = mission.get_ui_state()
	if not state.get("survey_run", false) or not player.input_enabled:
		return
	var active: Dictionary = snapshot().get("active", {})
	if active.get("mission_id") != Route.SURVEY:
		return
	var hud: Node = mission.get_node("HUD")
	var objective: String = hud._objective()
	if objective != "靠近东坡观测点，持续对准记录":
		return
	if not _events.any(func(event): return event.id == "m3_live_camp"):
		_mark("m3_live_camp", {"objective": objective, "marker": state.get("target_label"), "id": active.get("id")})
	for event in _events:
		if event.id == "m3_live_camp" and frame - int(event.tick) >= 60:
			_last_tick = frame
			_done = true

func check_live_backpack(expected: String, label: String) -> void:
	if label == "M3 initial":
		await frames(64)
	await super.check_live_backpack(expected, label)

func _skip_capture(_filename: String) -> bool:
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_kind") == "survey" and str(state.get("target_label", "")).contains("观测点"),
		"first optical dwell has the genuine actionable survey marker", {"target": state.get("target_label")}):
		return false
	if not _visual:
		return true
	RenderingServer.force_draw()
	return check(root.get_texture().get_image().save_png(output + "-focus.png") == OK,
		"separate live optical focus screenshot captured outside the handoff clip")

func finish() -> void:
	if mode == "first-three":
		check(_events.map(func(event): return event.id) == [
			"m2_live_exit", "m2_settlement", "main_menu", "m3_live_camp"
		] and _last_tick > _first_tick, "complete live M2-to-M3 capture window")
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
