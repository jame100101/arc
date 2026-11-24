extends "res://tests/test_normal_sortie.gd"
## No migration seeds, position warps, direct completion or save writes.
## Use the existing isolated relay-input profile after actual M1+M2 success.
const SURVEY := "pine_survey"
const REPORT := "survey_report"
const NORTH := "survey_north"
const SOUTH := "survey_south"
const RELAY_JUNCTION := Vector3(21.4, 0, 19.5)
const EXIT := Vector3(21.74, 0, 16.35)
const NORTH_STOP := Vector3(27, 0, 22)
const SOUTH_STOP := Vector3(27, 0, 25)
const NORTH_ANCHOR := Vector3(29, 0, 22)
const SOUTH_ANCHOR := Vector3(29, 0, 25)
const VISUAL_SIZE := Vector2i(1280, 800)
var visual_dir := ""
const PineSurveyRoute = preload("res://tests/pine_survey_route.gd")

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="): visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func capture_if_requested(filename: String) -> bool:
	if visual_dir.is_empty(): return true
	if not check(DisplayServer.get_name() != "headless", "visual mode uses a real display renderer"): return false
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var shot := root.get_texture().get_image()
	var file := visual_dir.path_join(filename)
	var wanted := VISUAL_SIZE
	if not check(shot != null and shot.get_size() == wanted and not shot.is_empty(),
		"rendered a nonempty 1280×800 viewport: " + filename): return false
	var sample := shot.duplicate() as Image
	sample.resize(16,10,Image.INTERPOLATE_LANCZOS)
	var low := 1.0
	var high := 0.0
	for x in sample.get_width():
		for y in sample.get_height():
			var light := sample.get_pixel(x,y).get_luminance()
			low = minf(low,light)
			high = maxf(high,light)
	if not check(high-low >= 0.04, "rendered frame is not blank: " + filename, {"luminance_spread":high-low}): return false
	var saved := shot.save_png(file)
	var loaded := Image.new()
	var reread := loaded.load(file)
	return check(saved == OK and reread == OK and loaded.get_size() == wanted and not loaded.is_empty(),
		"saved and reloaded PNG: " + filename, {"path":file, "save_error":saved, "load_error":reread})

func deploy_survey() -> bool:
	return await PineSurveyRoute.deploy_survey(self)

func precise_move(goal: Vector3, label: String) -> bool:
	return await PineSurveyRoute.precise_move(self, goal, label)

func aim_at(point: Vector3, count: int) -> void:
	await PineSurveyRoute.aim_at(self, point, count)

func progress() -> float:
	return PineSurveyRoute.progress(self)

func pending(required: Array, label: String) -> bool:
	return PineSurveyRoute.pending(self, required, label)

func observe(anchor: Vector3, expected: Array, interruptions: bool) -> bool:
	return await PineSurveyRoute.observe(self, anchor, expected, interruptions, capture_if_requested)

func drive_survey() -> bool:
	return await PineSurveyRoute.drive_survey(self, observe)

func survey_receipt(label: String) -> bool:
	return PineSurveyRoute.survey_receipt(self, label)

func finish() -> void:
	for key: Key in keys.keys(): push_key(key,false)
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	if not output.is_empty():
		var f := FileAccess.open(output, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"mode":mode,"failures":failures,"steps":evidence,
				"method":"actual production menu/terrain, synthetic WASD/E/RMB; CameraRig.add_look for headless relative look; no position/mission/save mutation"}, "  "))
			f.close()
	print("PINE_SURVEY_RESULT|%d steps|%d failures" % [evidence.size(),failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280,720) if visual_dir.is_empty() else VISUAL_SIZE
	if not visual_dir.is_empty():
		RenderingServer.render_loop_enabled = false
		if not check(DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"visual output directory ready"):
			finish()
			return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign singleton available"): finish(); return
	match mode:
		"locked":
			check(not SURVEY in snapshot().get("unlocked_missions", [])
				and current_scene.find_child("MissionNext",true,false) == null,
				"fresh or M1-only profile cannot select Mission 3")
		"survey":
			if await deploy_survey() and await drive_survey():
				if survey_receipt("successful third sortie settles exactly one distinct reward"):
					if not visual_dir.is_empty():
						for i in 15:
							if find_settlement_return() != null: break
							await frames()
						var button := find_settlement_return()
						if not check(paused and button != null and button.name == "CampaignReturn" and button.is_visible_in_tree(),
							"real settlement visible before screenshot") or not await capture_if_requested("02-survey-settlement.png"):
							finish()
							return
					await return_after_settlement()
		"read":
			survey_receipt("fresh process recovers third receipt without duplicating earlier or survey rewards")
		_: check(false, "unknown survey test mode: " + mode)
	finish()
