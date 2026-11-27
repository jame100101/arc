extends "res://tests/test_campaign_main_six.gd"
## Actual menu startup and grounded routes. At the fifth extraction invoke the
## real settlement control, not the launch API or a fixture-prepared receipt.
const RIDGE := "res://scenes/maps/ridge_outpost.tscn"
var _capture_tick := -1
var _capture_end := -1
var _frames := 0
var _visual := false
var _seen_source_fade := false
var _seen_destination_fade := false
var _visited_menu := false
var _first_reveal_camera_ok := false

func run() -> void:
	_visual = DisplayServer.get_name() != "headless" and mode in ["main-six", "floodway-clip"] and not output.is_empty()
	if _visual: RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	if mode != "floodway-clip":
		await super.run()
		return
	root.size = Vector2i(1280, 720)
	if check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary startup after an earned four-mission profile"):
		campaign = root.get_node("ArcCampaign")
		await _play_final_routes()
	finish()

func _observe() -> void:
	if mode not in ["main-six", "floodway-clip"] or _capture_end >= 0 and Engine.get_process_frames() > _capture_end: return
	var node := root.get_node_or_null("ArcMissionTransition")
	var frame := Engine.get_process_frames()
	if _capture_tick < 0:
		if not is_instance_valid(mission) or current_scene != mission or current_scene.scene_file_path != FinalRoutes.FLOODWAY: return
		if float(mission.extraction) < 0.72 or paused: return
		_capture_tick = frame
	if is_instance_valid(current_scene):
		var path := current_scene.scene_file_path
		_visited_menu = _visited_menu or path == MENU
		if node.busy and node._shade.modulate.a > 0.1 and paused:
			_seen_source_fade = _seen_source_fade or path == FinalRoutes.FLOODWAY
			if path == RIDGE and node._shade.modulate.a < 0.95 and not _seen_destination_fade:
				_seen_destination_fade = true
				var actor: Node3D = current_scene.get_node("Player")
				var camera: Camera3D = current_scene.get_node("FieldControls").camera.get_camera()
				_first_reveal_camera_ok = camera.global_position.y > actor.global_position.y + 0.8 \
					and camera.global_position.distance_to(actor.global_position) > 1.0
	if not _visual or (frame - _capture_tick) % 6 != 0: return
	if _frames > 150:
		failures.append("capture exceeded 150 samples")
		_capture_end = frame - 1
		return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1280, 720) or image.save_png("%s-frame-%04d.png" % [output, _frames]) != OK:
		failures.append("capture failed")
		_capture_end = frame - 1
		return
	_frames += 1

func _play_final_routes() -> void:
	var fourth := snapshot()
	if not _four_distinct(fourth) or not await FinalRoutes._deploy(self): return
	if not await FinalRoutes._walk_clean(self, "west") or not FinalRoutes._settlement(self, "actual M5 clear"): return
	var fifth := snapshot()
	var saved_hash := FileAccess.get_sha256(PROFILE_PATH)
	if not check(fifth.get("receipts", {}).size() == 5 and not saved_hash.is_empty() and not _visited_menu,
		"fifth sortie has committed one new receipt"): return
	var next := get_button_named("CampaignContinue")
	if not check(is_instance_valid(next) and next.text == "下一关" and next.has_focus()
		and find_settlement_return() != null and paused, "settlement offers focused Next and separate Return"): return
	await frames(52)
	if not check(await click(next), "ordinary pointer clicks Next in settlement"): return
	var overlay := root.get_node("ArcMissionTransition")
	if not check(overlay.busy and current_scene == mission and paused and FileAccess.get_sha256(PROFILE_PATH) == saved_hash,
		"outgoing fade leaves source paused and its receipt unchanged"): return
	await tap_key(KEY_ENTER)
	if not check(await wait_scene(RIDGE), "Next reaches Ridge directly"): return
	for i in 120:
		if not overlay.busy: break
		await frames()
	await ticks(12)
	var active: Dictionary = snapshot().get("active", {})
	var actor: CharacterBody3D = current_scene.get_node("Player")
	var hud: Node = current_scene.get_node("HUD")
	if not check(not overlay.busy and not paused and actor.input_enabled and actor.is_on_floor()
		and _seen_source_fade and _seen_destination_fade and _first_reveal_camera_ok and not _visited_menu
		and active.get("mission_id") == "ridge_relay_defense" and active.get("id") == "sortie-6"
		and snapshot().get("receipts") == fifth.get("receipts") and snapshot().get("stash") == fifth.get("stash")
		and hud._objective() == "进入中继区，开始传输",
		"transition is smoothly revealed on both sides; one new sortie, existing receipts unchanged and live Ridge objective",
		{"active": active, "objective": hud._objective(), "frames": _frames}): return
	await frames(68)
	_capture_end = Engine.get_process_frames()
	if not await FinalRoutes._clear_ridge(self, fifth): return
	_completion_menu()
