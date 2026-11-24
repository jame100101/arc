extends RefCounted
## Shared actual-menu and synthetic-input route used by both survey fixtures.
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

static func deploy_survey(t: Variant) -> bool:
	var profile: Dictionary = t.snapshot()
	if not t.check("pine_recovery" in profile.get("completed_missions", [])
		and "pine_relay" in profile.get("completed_missions", [])
		and SURVEY in profile.get("unlocked_missions", [])
		and int(profile.get("stash", {}).get(REPORT, 0)) == 0
		and profile.get("receipts", {}).size() == 2,
		"actual earlier settlements unlocked the survey without granting its reward",
		{"receipts":profile.get("receipts",{}), "unlocked":profile.get("unlocked_missions",[])}): return false
	var menu: Variant = t.current_scene
	var row: Button = menu.find_child("Map_campaign", true, false) as Button
	var next: Button = menu.find_child("MissionNext", true, false) as Button
	if not t.check(await t.click(row) and str(menu.entries[menu.selected].id) == "pine_relay",
		"compact mission row initially selects the second action"): return false
	if not t.check(await t.click(next) and str(menu.entries[menu.selected].id) == SURVEY,
		"actual next-mission button selects the third action"): return false
	if not t.check(await t.click(menu.start_button) and await t.wait_scene(t.FOREST),
		"actual Start loads the existing Pine scene in survey mode"): return false
	t.mission = t.current_scene
	t.player = t.mission.get_node("Player")
	await t.ticks(12)
	return t.check(t.player.input_enabled and not t.paused and bool(t.mission.get_ui_state().get("survey_run", false))
		and t.snapshot().get("active", {}).get("mission_id") == SURVEY,
		"live survey accepts player input and is bound to the correct durable sortie",
		{"point":str(t.player.global_position), "active":t.snapshot().get("active",{})})

static func precise_move(t: Variant, goal: Vector3, label: String) -> bool:
	for i in 520:
		var delta: Vector3 = goal - t.player.global_position
		delta.y = 0.0
		if delta.length() < 0.25: break
		var local: Vector3 = delta.rotated(Vector3.UP, -t.player.get_camera_yaw())
		t.push_key(KEY_A, local.x < -0.10)
		t.push_key(KEY_D, local.x > 0.10)
		t.push_key(KEY_W, local.z < -0.10)
		t.push_key(KEY_S, local.z > 0.10)
		await t.ticks()
	for key: Key in t.MOVE: t.push_key(key, false)
	await t.ticks(8)
	var here: Vector3 = t.player.global_position
	var error := Vector2(here.x-goal.x, here.z-goal.z).length()
	return t.check(t.player.is_on_floor() and error < 0.45, "WASD reached " + label,
		{"point":str(here),"error_m":error})

static func aim_at(t: Variant, point: Vector3, count: int) -> void:
	# CameraRig is the project's supported test seam for relative look.
	# Actual right-button input activates the same Focus path as ordinary play.
	var rig: CameraRig = t.player.get_node("CameraRig")
	var camera := rig.get_camera()
	for i in count:
		var d := (point-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-d.x,-d.z)-rig.yaw,-PI,PI),-0.28,0.28),
			clampf(asin(d.y)-rig.pitch,-0.22,0.22))
		await t.ticks()

static func progress(t: Variant) -> float:
	return float(t.mission.get_ui_state().get("interaction_progress", 0.0))

static func pending(t: Variant, required: Array, label: String) -> bool:
	var profile: Dictionary = t.snapshot()
	var active: Dictionary = profile.get("active", {})
	var state: Dictionary = t.mission.get_ui_state()
	return t.check(active.get("mission_id") == SURVEY and active.get("interactions", []) == required
		and not active.get("extraction_confirmed", false) and not t.mission.completed
		and int(state.get("survey_count", -1)) == required.size()
		and float(state.get("extraction", 0.0)) <= 0.001
		and int(profile.get("stash", {}).get(REPORT,0)) == 0
		and profile.get("receipts", {}).size() == 2, label, {"active":active, "state":state})

static func observe(t: Variant, anchor: Vector3, expected: Array, interruptions: bool, capture: Callable) -> bool:
	var ground: Dictionary = t.mission.stage.sample_ground(anchor)
	if not t.check(not ground.is_empty(), "survey station exists over real terrain", {"anchor":str(anchor)}): return false
	var point: Vector3 = ground.position + Vector3.UP * 1.10
	var rig: CameraRig = t.player.get_node("CameraRig")
	if not t.check(t.mission.get_ui_state().get("interaction_kind") == "survey",
		"existing HUD slot prompts optical survey instead of ordinary E pickup", {"state":t.mission.get_ui_state()}): return false
	if interruptions:
		await aim_at(t, point, 38)
		await t.tap_key(KEY_E)
		await aim_at(t, point, 110)
		if not t.check(not rig.is_focusing() and progress(t) <= 0.001,
			"centering the lens or pressing E without Focus cannot accumulate progress",
			{"progress":progress(t)}): return false
		if not pending(t, [], "unfocused view and E produce no durable objective"): return false
		t._mouse_edge(MOUSE_BUTTON_RIGHT, true)
		await aim_at(t, point, 42)
		if not t.check(rig.is_focusing() and progress(t) > 0.10 and progress(t) < 0.80,
			"real right-button Focus accumulates but does not skip the dwell", {"progress":progress(t)}): return false
		if not await capture.call("01-survey-focus.png"): return false
		t._mouse_edge(MOUSE_BUTTON_RIGHT, false)
		await aim_at(t, point, 3)
		if not t.check(not rig.is_focusing() and progress(t) <= 0.001,
			"releasing right button while centered clears the optical timer", {"progress":progress(t)}): return false
		t._mouse_edge(MOUSE_BUTTON_RIGHT, true)
		await aim_at(t, point, 42)
		if not t.check(rig.is_focusing() and progress(t) > 0.10 and progress(t) < 0.80,
			"re-focus starts a fresh partial dwell", {"progress":progress(t)}): return false
		await aim_at(t, point + Vector3(0,0,6), 18)
		if not t.check(rig.is_focusing() and progress(t) <= 0.001,
			"turning away clears progress even while right button is held", {"progress":progress(t)}): return false
		if not pending(t, [], "both interrupted holds leave no durable objective"): return false
	t._mouse_edge(MOUSE_BUTTON_RIGHT, true)
	# Observe until the named station actually commits. A timeout is a test error;
	# the only inputs here are camera look plus the physical RMB event.
	for i in 9:
		await aim_at(t, point, 16)
		if t.snapshot().get("active", {}).get("interactions", []) == expected: break
	t._mouse_edge(MOUSE_BUTTON_RIGHT, false)
	await t.ticks(4)
	return pending(t, expected, "uninterrupted focus commits only " + str(expected.back()))

static func drive_survey(t: Variant, observation: Callable) -> bool:
	await t.check_live_backpack("观测点 0/2", "M3 initial")
	for waypoint: Array in [
		[Vector3(17.7,0,34),"trail above camp"], [Vector3(17.2,0,31),"cache trail"],
		[Vector3(17.8,0,27.7),"creek trail"], [RELAY_JUNCTION,"old relay junction"],
		[EXIT,"north exit before observations"]
	]:
		if not await precise_move(t, waypoint[0], waypoint[1]): return false
	await t.ticks(265)
	if not pending(t, [], "unobserved north exit cannot start a settlement"): return false
	if not await precise_move(t, RELAY_JUNCTION, "east survey junction"): return false
	if not await precise_move(t, NORTH_STOP, "north approach without stopping to scan"): return false
	if not await precise_move(t, SOUTH_STOP, "south station first"): return false
	if not await observation.call(SOUTH_ANCHOR, [SOUTH], true): return false
	await t.check_live_backpack("观测点 1/2", "M3 after first observation")
	if not await precise_move(t, NORTH_STOP, "north station second"): return false
	if not await observation.call(NORTH_ANCHOR, [SOUTH, NORTH], false): return false
	await t.check_live_backpack("观测点 2/2", "M3 after both observations")
	if not await precise_move(t, RELAY_JUNCTION, "west return junction"): return false
	if not await precise_move(t, EXIT, "north exit after both observations"): return false
	await t.ticks(265)
	return t.check(t.mission.completed and t.mission.extraction >= 1.0,
		"physical north exit dwell completes the two-observation sortie",
		{"point":str(t.player.global_position),"state":t.mission.get_ui_state()})

static func survey_receipt(t: Variant, label: String) -> bool:
	var profile: Dictionary = t.snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var receipt: Dictionary = t.campaign.get("receipt")
	var prizes: Dictionary = receipt.get("rewards", {})
	var surveys := 0
	for value: Dictionary in receipts.values():
		if value.get("mission_id") == SURVEY and value.get("outcome") == "extracted":
			surveys += 1
	return t.check(profile.get("active", {}).is_empty() and receipts.size() == 3 and surveys == 1
		and SURVEY in profile.get("completed_missions", []) and receipt.get("mission_id") == SURVEY
		and receipt.get("outcome") == "extracted" and prizes.size() == 1
		and int(prizes.get(REPORT,0)) == 1 and int(stash.get(REPORT,0)) == 1
		and int(stash.get("relay_record",0)) == 1 and int(stash.get("pine_recovery_token",0)) == 1,
		label, {"receipt":receipt,"num_receipts":receipts.size(),"stash":stash})

