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
	var profile := snapshot()
	if not check("pine_recovery" in profile.get("completed_missions", [])
		and "pine_relay" in profile.get("completed_missions", [])
		and SURVEY in profile.get("unlocked_missions", [])
		and int(profile.get("stash", {}).get(REPORT, 0)) == 0
		and profile.get("receipts", {}).size() == 2,
		"actual earlier settlements unlocked the survey without granting its reward",
		{"receipts":profile.get("receipts",{}), "unlocked":profile.get("unlocked_missions",[])}): return false
	var menu := current_scene
	var row := menu.find_child("Map_campaign", true, false) as Button
	var next := menu.find_child("MissionNext", true, false) as Button
	if not check(await click(row) and str(menu.entries[menu.selected].id) == "pine_relay",
		"compact mission row initially selects the second action"): return false
	if not check(await click(next) and str(menu.entries[menu.selected].id) == SURVEY,
		"actual next-mission button selects the third action"): return false
	if not check(await click(menu.start_button) and await wait_scene(FOREST),
		"actual Start loads the existing Pine scene in survey mode"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	return check(player.input_enabled and not paused and bool(mission.get_ui_state().get("survey_run", false))
		and snapshot().get("active", {}).get("mission_id") == SURVEY,
		"live survey accepts player input and is bound to the correct durable sortie",
		{"point":str(player.global_position), "active":snapshot().get("active",{})})

func precise_move(goal: Vector3, label: String) -> bool:
	for i in 520:
		var delta := goal - player.global_position
		delta.y = 0.0
		if delta.length() < 0.25: break
		var local := delta.rotated(Vector3.UP, -player.get_camera_yaw())
		push_key(KEY_A, local.x < -0.10)
		push_key(KEY_D, local.x > 0.10)
		push_key(KEY_W, local.z < -0.10)
		push_key(KEY_S, local.z > 0.10)
		await ticks()
	for key: Key in MOVE: push_key(key, false)
	await ticks(8)
	var here := player.global_position
	var error := Vector2(here.x-goal.x, here.z-goal.z).length()
	return check(player.is_on_floor() and error < 0.45, "WASD reached " + label,
		{"point":str(here),"error_m":error})

func aim_at(point: Vector3, count: int) -> void:
	# CameraRig is the project's supported test seam for relative look.
	# Actual right-button input activates the same Focus path as ordinary play.
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	for i in count:
		var d := (point-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-d.x,-d.z)-rig.yaw,-PI,PI),-0.28,0.28),
			clampf(asin(d.y)-rig.pitch,-0.22,0.22))
		await ticks()

func progress() -> float:
	return float(mission.get_ui_state().get("interaction_progress", 0.0))

func pending(required: Array, label: String) -> bool:
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	var state: Dictionary = mission.get_ui_state()
	return check(active.get("mission_id") == SURVEY and active.get("interactions", []) == required
		and not active.get("extraction_confirmed", false) and not mission.completed
		and int(state.get("survey_count", -1)) == required.size()
		and float(state.get("extraction", 0.0)) <= 0.001
		and int(profile.get("stash", {}).get(REPORT,0)) == 0
		and profile.get("receipts", {}).size() == 2, label, {"active":active, "state":state})

func observe(anchor: Vector3, expected: Array, interruptions: bool) -> bool:
	var ground: Dictionary = mission.stage.sample_ground(anchor)
	if not check(not ground.is_empty(), "survey station exists over real terrain", {"anchor":str(anchor)}): return false
	var point: Vector3 = ground.position + Vector3.UP * 1.10
	var rig: CameraRig = player.get_node("CameraRig")
	if not check(mission.get_ui_state().get("interaction_kind") == "survey",
		"existing HUD slot prompts optical survey instead of ordinary E pickup", {"state":mission.get_ui_state()}): return false
	if interruptions:
		await aim_at(point, 38)
		await tap_key(KEY_E)
		await aim_at(point, 110)
		if not check(not rig.is_focusing() and progress() <= 0.001,
			"centering the lens or pressing E without Focus cannot accumulate progress",
			{"progress":progress()}): return false
		if not pending([], "unfocused view and E produce no durable objective"): return false
		_mouse_edge(MOUSE_BUTTON_RIGHT, true)
		await aim_at(point, 42)
		if not check(rig.is_focusing() and progress() > 0.10 and progress() < 0.80,
			"real right-button Focus accumulates but does not skip the dwell", {"progress":progress()}): return false
		if not await capture_if_requested("01-survey-focus.png"): return false
		_mouse_edge(MOUSE_BUTTON_RIGHT, false)
		await aim_at(point, 3)
		if not check(not rig.is_focusing() and progress() <= 0.001,
			"releasing right button while centered clears the optical timer", {"progress":progress()}): return false
		_mouse_edge(MOUSE_BUTTON_RIGHT, true)
		await aim_at(point, 42)
		if not check(rig.is_focusing() and progress() > 0.10 and progress() < 0.80,
			"re-focus starts a fresh partial dwell", {"progress":progress()}): return false
		await aim_at(point + Vector3(0,0,6), 18)
		if not check(rig.is_focusing() and progress() <= 0.001,
			"turning away clears progress even while right button is held", {"progress":progress()}): return false
		if not pending([], "both interrupted holds leave no durable objective"): return false
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	# Observe until the named station actually commits. A timeout is a test error;
	# the only inputs here are camera look plus the physical RMB event.
	for i in 9:
		await aim_at(point, 16)
		if snapshot().get("active", {}).get("interactions", []) == expected: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	await ticks(4)
	return pending(expected, "uninterrupted focus commits only " + str(expected.back()))

func drive_survey() -> bool:
	await check_live_backpack("观测点 0/2", "M3 initial")
	for waypoint: Array in [
		[Vector3(17.7,0,34),"trail above camp"], [Vector3(17.2,0,31),"cache trail"],
		[Vector3(17.8,0,27.7),"creek trail"], [RELAY_JUNCTION,"old relay junction"],
		[EXIT,"north exit before observations"]
	]:
		if not await precise_move(waypoint[0], waypoint[1]): return false
	await ticks(265)
	if not pending([], "unobserved north exit cannot start a settlement"): return false
	if not await precise_move(RELAY_JUNCTION, "east survey junction"): return false
	if not await precise_move(NORTH_STOP, "north approach without stopping to scan"): return false
	if not await precise_move(SOUTH_STOP, "south station first"): return false
	if not await observe(SOUTH_ANCHOR, [SOUTH], true): return false
	await check_live_backpack("观测点 1/2", "M3 after first observation")
	if not await precise_move(NORTH_STOP, "north station second"): return false
	if not await observe(NORTH_ANCHOR, [SOUTH, NORTH], false): return false
	await check_live_backpack("观测点 2/2", "M3 after both observations")
	if not await precise_move(RELAY_JUNCTION, "west return junction"): return false
	if not await precise_move(EXIT, "north exit after both observations"): return false
	await ticks(265)
	return check(mission.completed and mission.extraction >= 1.0,
		"physical north exit dwell completes the two-observation sortie",
		{"point":str(player.global_position),"state":mission.get_ui_state()})

func survey_receipt(label: String) -> bool:
	var profile := snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var receipt: Dictionary = campaign.get("receipt")
	var prizes: Dictionary = receipt.get("rewards", {})
	var surveys := 0
	for value: Dictionary in receipts.values():
		if value.get("mission_id") == SURVEY and value.get("outcome") == "extracted":
			surveys += 1
	return check(profile.get("active", {}).is_empty() and receipts.size() == 3 and surveys == 1
		and SURVEY in profile.get("completed_missions", []) and receipt.get("mission_id") == SURVEY
		and receipt.get("outcome") == "extracted" and prizes.size() == 1
		and int(prizes.get(REPORT,0)) == 1 and int(stash.get(REPORT,0)) == 1
		and int(stash.get("relay_record",0)) == 1 and int(stash.get("pine_recovery_token",0)) == 1,
		label, {"receipt":receipt,"num_receipts":receipts.size(),"stash":stash})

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
