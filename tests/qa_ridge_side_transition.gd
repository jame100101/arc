extends "res://tests/test_ridge_signal_input.gd"
## Play the final main mission from a genuinely earned five-clear profile,
## then activate the explicit side operation. No persistence or outcome seam.
const PROFILE := "user://arc_campaign_v1.json"
var _capture_start := -1
var _capture_stop := false
var _capture_count := 0
var _visual := false
var _menus := 0
var _source_id := 0
var _covered_old := false
var _covered_new := false

func run() -> void:
	root.size = Vector2i(1280,720)
	scene_changed.connect(func():
		if is_instance_valid(current_scene) and current_scene.scene_file_path == MENU: _menus += 1)
	_visual = mode == "handoff" and DisplayServer.get_name() != "headless" and not output.is_empty()
	if _visual: RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary front menu"):
		finish(); return
	campaign = root.get_node("ArcCampaign")
	if mode == "read":
		var digest := FileAccess.get_sha256(PROFILE)
		_read_signal()
		await frames(32)
		check(digest == FileAccess.get_sha256(PROFILE), "cold idle startup preserves disk bytes")
	else:
		await _play()
	finish()

func _observe() -> void:
	if mode != "handoff" or _capture_stop or not is_instance_valid(current_scene): return
	var frame := Engine.get_process_frames()
	if _capture_start < 0:
		if not is_instance_valid(mission) or current_scene != mission or paused or float(mission.extraction) < 0.72: return
		_capture_start = frame
	var transition := root.get_node("ArcMissionTransition")
	if transition.busy and paused and transition._shade.modulate.a > 0.1:
		_covered_old = _covered_old or current_scene.get_instance_id() == _source_id
		if current_scene.get_instance_id() != _source_id and transition._shade.modulate.a < 0.95 and current_scene.scene_file_path == RIDGE:
			var actor := current_scene.get_node("Player") as Node3D
			var camera := root.get_camera_3d()
			_covered_new = _covered_new or (is_instance_valid(camera) and camera.global_position.y > actor.global_position.y + 0.8
				and camera.global_position.distance_to(actor.global_position) > 1.0)
	if not _visual or (frame - _capture_start) % 6 != 0: return
	if _capture_count >= 125:
		failures.append("capture exceeded 125 contiguous samples")
		_capture_stop = true
		return
	RenderingServer.force_draw()
	var im := root.get_texture().get_image()
	if im.get_size() != Vector2i(1280,720) or im.save_png("%s-frame-%04d.png" % [output, _capture_count]) != OK:
		failures.append("render readback failed")
		_capture_stop = true
		return
	_capture_count += 1

func _play() -> void:
	var earlier := snapshot()
	if not await _deploy(): return
	_source_id = mission.get_instance_id()
	if not await _defend() or not _settlement(): return
	var before := snapshot()
	var digest := FileAccess.get_sha256(PROFILE)
	var old: WeakRef = weakref(current_scene)
	if not check(_base_m6(before) and before.get("receipts", {}).size() == 6 and before.get("active", {}).is_empty()
		and before.get("stash", {}).get(ARCHIVE, 0) == 0, "six actual paid records, no side payout"): return
	for k in earlier.get("receipts", {}):
		if not check(before.receipts.get(k) == earlier.receipts[k], "earlier receipt unchanged: " + k): return
	_start_receipts = 6
	_start_reward = int(before.stash.get(ARCHIVE, 0))
	_start_gear = int(before.stash.get(RECOVERED_GEAR_KEY, 0))
	var button := get_button_named("CampaignContinue")
	if not check(button != null and button.text == "开始支线" and find_settlement_return() != null,
		"optional action is distinct from Return"): return
	await frames(49)
	if not check(current_scene.get_instance_id() == _source_id and paused and FileAccess.get_sha256(PROFILE) == digest,
		"settled main mission never auto-starts the side operation"): return
	if not check(await click(button), "clicked the actual optional action"): return
	var transition := root.get_node("ArcMissionTransition")
	var deadline := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < deadline and (transition.busy or old.get_ref() != null):
		await frames()
		if DisplayServer.get_name() == "headless": OS.delay_msec(2)
	if not check(is_instance_valid(current_scene) and old.get_ref() == null and current_scene.scene_file_path == RIDGE
		and not paused and not transition.busy and _menus == 1 and _covered_old and _covered_new,
		"same PackedScene freshly deployed and camera ready during fade; no menu visit"): return
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active: Dictionary = snapshot().get("active", {})
	_sortie_id = str(active.get("id", ""))
	_spawn_health = int(mission.get_player_stats().get("health", 0))
	var hud := mission.get_node("HUD")
	if not check(_sortie_id == "sortie-7" and active.get("mission_id") == SIDE and active.get("ridge_loadout") == "basic"
		and mission.side_contract and player.input_enabled and player.is_on_floor()
		and snapshot().get("receipts") == before.get("receipts") and snapshot().get("stash") == before.get("stash")
		and hud._objective() == "停用干扰装置" and _no_main_wave(),
		"aligned side camera, live input, jammer objective only; six rewards retained",
		{"active":active,"objective":hud._objective()}): return
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_jammer": Vector2(6,3)}, "ridge_jammer", "side spawn shows jammer, no relay defense"): return
	await frames(64)
	_capture_stop = true
	if not await _run_sample(true) or not await _run_exit() or not _receipt("extracted",1): return
	var after := snapshot()
	for k in before.get("receipts", {}):
		if not check(after.receipts.get(k) == before.receipts[k], "post-side main receipt unchanged: " + k): return
	var final_digest := FileAccess.get_sha256(PROFILE)
	if not await return_after_settlement(): return
	check(_menus == 2 and final_digest == FileAccess.get_sha256(PROFILE) and snapshot() == after,
		"only the deliberate final Return visits the menu; all seven receipts persisted",
		{"digest":final_digest,"frames":_capture_count})
