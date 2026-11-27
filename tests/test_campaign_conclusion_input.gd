extends "res://tests/test_ridge_signal_input.gd"
## Final campaign status through ordinary menu and earned profiles only.

const CONCLUSION := "主线 6/6 已完成"

func _menu_width() -> bool:
	var label: Label = current_scene.status_label
	var font: Font = label.get_theme_font("font")
	var pixels := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	return check(pixels <= label.size.x, "status remains in its existing rectangle", {"text_px": pixels, "width": label.size.x})

func _menu_state(want_title: bool, prior: String, label: String) -> bool:
	var status: String = current_scene.status_label.text
	var title := status.contains(CONCLUSION)
	var concise := not want_title or not prior.is_empty() or status == CONCLUSION
	return check(concise and (title == want_title) and (prior.is_empty() or status.contains(prior)),
		label, {"status": status}) and _menu_width()

func _navigate_completed() -> bool:
	var menu := current_scene
	if not check(await click(get_button_named("Map_campaign")), "normal campaign row still selects"): return false
	for target in ["pine_survey", "depot_dispatch", "floodway_transit", ID, SIDE]:
		if not check(await click(get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id", "") == target,
				"normal carousel advances through " + target): return false
		if not _menu_state(true, "", "campaign conclusion survives selection"):
			return false
	var body: Label = menu.description_label
	return check(menu.operation_line.text.begins_with("支线") and body.text.ends_with("北侧撤离。") and int(snapshot().get("stash", {}).get(REWARD, 0)) == 1,
		"optional new selection remains identified and original first-clear reward remains exactly one")

func _fail_once() -> bool:
	if not await _deploy_signal(): return false
	if not await _grounded(RELAY, "scanner inside real jammer reach"): return false
	var jammer: Node3D = mission.get("side_jammer")
	if not check(is_instance_valid(jammer) and not jammer.is_disabled(), "live jammer begins failure route"): return false
	for i in 3500:
		if paused: break
		await ticks()
	if not check(paused and int(mission.get_player_stats().get("health", -1)) <= 0 and jammer.landed_pulses > 0,
			"actual jammer pulses fail optional sortie, no simulated damage"): return false
	return _receipt("failed", 0) and await return_after_settlement() and _menu_state(true, "上次行动：失败", "optional defeat retains main completion and latest outcome")

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opened"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"empty":
			if _menu_state(false, "", "brand new profile cannot claim completion"):
				check(current_scene.status_label.text.is_empty() and snapshot().get("completed_missions", []).is_empty(),
					"original empty status and training default survive")
		"finish":
			if _menu_state(false, "上次行动：成功撤离", "earned M5 displays previous receipt, not main completion") 				and await _deploy() and await _defend() and _settlement() and await return_after_settlement() 				and _menu_state(true, "", "first actual M6 clear returns to meaningful main conclusion"):
				await _navigate_completed()
		"read":
			if _settlement() and _menu_state(true, "", "new process with earned M6 still shows main conclusion"):
				await _navigate_completed()
		"fail":
			if _menu_state(true, "", "ordinary completed menu before optional mission"):
				await _fail_once()
		"read_failed":
			_menu_state(true, "上次行动：失败", "new process retains previous optional defeat and completed main")
		"backup":
			if _menu_state(false, "已从备份恢复玩家档案。", "startup preserves backup recovery notification precedence"):
				await _navigate_completed()
		"recovered_open":
			_menu_state(false, "已收尾上次未完成的行动，未发放收益。", "startup preserves recovered abandoned-sortie notice precedence")
		_:
			check(false, "unknown conclusion evidence mode " + mode)
	finish()
