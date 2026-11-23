extends "res://tests/test_normal_sortie.gd"
## Isolated menu regression. The fixtures use the actual save service; corrupt
## primary bytes are deliberate and never touch an existing profile.
const Service = preload("res://scripts/campaign/sortie_service.gd")
const PATH := "user://arc_campaign_v1.json"
func send_input(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func joy(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		send_input(event)
func escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		send_input(event)
func put(path: String, content: PackedByteArray) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null: return false
	file.store_buffer(content)
	file.close()
	return FileAccess.get_file_as_bytes(path) == content
func run() -> void:
	if mode == "character-read":
		await read_character_retry()
		finish()
		return
	var backup := "--backup" in OS.get_cmdline_user_args()
	var recovered: String = "已从备份恢复玩家档案。" if backup else "已收尾上次未完成的行动，未发放收益。"
	if FileAccess.file_exists(PATH) or FileAccess.file_exists(PATH + ".bak"):
		push_error("Isolated empty profile required")
		quit(2)
		return
	var service := Service.new()
	if not check_fixture(service, backup):
		quit(2)
		return
	root.size = Vector2i(1280, 800)
	if change_scene_to_file(MENU) != OK:
		quit(2)
		return
	await scene_changed
	await process_frame
	var menu := current_scene
	campaign = root.get_node("ArcCampaign")
	var profile: Dictionary = campaign.snapshot()
	var receipt: Dictionary = profile.get("receipts", {}).get("sortie-1", {})
	check(menu.status_label.text == recovered, "initial real menu shows recovery result")
	check(profile.get("active", {}).is_empty() and receipt.get("outcome") == "abandoned"
		and receipt.get("rewards", {}).is_empty() and profile.get("stash", {}).is_empty(),
		"valid opening settles or restores the exact unpaid disposition")
	if mode == "character-retry":
		await exercise_character_retry(menu, recovered)
		finish()
		return
	var main := FileAccess.get_sha256(PATH)
	var secondary := FileAccess.get_sha256(PATH + ".bak")
	menu.map_buttons[1].grab_focus()
	joy(JOY_BUTTON_A)
	check(menu.selected == 1 and menu.status_label.text == recovered, "choosing the forest retains recovery result")
	for button in ["B", "Esc"]:
		menu.start_button.grab_focus()
		joy(JOY_BUTTON_A)
		check(menu.loading and menu.status_label.text == "正在加载…" and menu.back_button.has_focus(),
			button + " actual request has priority over recovery notice")
		if button == "B": joy(JOY_BUTTON_B)
		else: escape()
		check(not menu.loading and menu.status_label.text == recovered and menu.start_button.has_focus(),
			button + " cancellation restores recovery result")
		var deadline := Time.get_ticks_msec() + 12000
		while not menu.pending_paths.is_empty() and Time.get_ticks_msec() < deadline:
			await create_timer(.01).timeout
		check(current_scene == menu and menu.pending_paths.is_empty(), button + " drains without late entry")
	menu.map_buttons[0].grab_focus()
	joy(JOY_BUTTON_A)
	check(menu.selected == 0 and menu.status_label.text == recovered, "back to training retains recovery result")
	check(campaign.snapshot() == profile and FileAccess.get_sha256(PATH) == main
		and FileAccess.get_sha256(PATH + ".bak") == secondary, "menu interaction changes neither save file nor receipts")
	if await deploy():
		check(snapshot().get("active", {}).get("id") == "sortie-2",
			"real play starts a new persisted sortie after recovery")
		if await abandon():
			check(current_scene.status_label.text == "上次行动：已放弃"
				and snapshot().get("receipts", {}).get("sortie-2", {}).get("outcome") == "abandoned",
				"recent settlement replaces the obsolete recovery message")
	finish()
func check_fixture(service: RefCounted, backup: bool) -> bool:
	if service.open(PATH) != OK: return false
	var deployed: Dictionary = service.deploy("pine_recovery")
	if deployed.error != OK: return false
	if not backup: return true
	if service.settle("sortie-1", "abandoned").error != OK: return false
	return put(PATH + ".bak", FileAccess.get_file_as_bytes(PATH)) and put(PATH, "broken test primary".to_utf8_buffer())

func exercise_character_retry(menu: Control, recovered: String) -> void:
	var blocked := ProjectSettings.globalize_path(PATH + ".tmp")
	var initial := snapshot()
	var main := FileAccess.get_sha256(PATH)
	if not check(DirAccess.make_dir_absolute(blocked) == OK, "isolated temp directory forces write failure"): return
	var appearance = preload("res://scripts/player/appearance_catalog.gd")
	var robot: Button = menu.character_buttons[0]
	var human: Button = menu.character_buttons[1]
	const SAVE_ERROR := "角色选择未保存，请重试。"
	check(await click(robot) and menu.status_label.text == SAVE_ERROR, "menu reports the failed robot save")
	check(snapshot() == initial and FileAccess.get_sha256(PATH) == main and appearance.active_id() == appearance.HUMAN
		and menu.selection_summary.text.ends_with("人类"), "failed choice leaves durable profile, summary and appearance unchanged")
	if not check(DirAccess.remove_absolute(blocked) == OK, "remove isolated write obstruction"): return
	check(await click(robot) and snapshot().get("character_id") == appearance.ROBOT
		and appearance.active_id() == appearance.ROBOT and menu.selection_summary.text.ends_with("机械骨骼"),
		"retry via same button persists and applies the robot choice")
	check(menu.status_label.text == recovered, "successful retry clears stale character error and restores actual recovery status",
		{"status":menu.status_label.text})
	var recovered_save := snapshot()
	main = FileAccess.get_sha256(PATH)
	check(recovered_save.get("receipts") == initial.get("receipts") and recovered_save.get("stash") == initial.get("stash")
		and int(recovered_save.get("generation")) == int(initial.get("generation")) + 1,
		"exactly one successful write preserves prior receipts and stash")
	if not check(DirAccess.make_dir_absolute(blocked) == OK, "isolate second write failure"): return
	check(await click(human) and menu.status_label.text == SAVE_ERROR and snapshot() == recovered_save,
		"failed different choice does not replace the committed robot")
	check(await click(robot) and menu.status_label.text == recovered and snapshot() == recovered_save
		and FileAccess.get_sha256(PATH) == main, "reselecting the saved character clears canceled error with no write",
		{"status":menu.status_label.text})
	check(DirAccess.remove_absolute(blocked) == OK, "clean up isolated second write obstruction")

func read_character_retry() -> void:
	root.size = Vector2i(1280, 800)
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "new process opens real front menu"): return
	campaign = root.get_node("ArcCampaign")
	var state := snapshot()
	var appearance = preload("res://scripts/player/appearance_catalog.gd")
	check(state.get("character_id") == appearance.ROBOT and appearance.active_id() == appearance.ROBOT
		and current_scene.selection_summary.text.ends_with("机械骨骼"), "committed robot survives process restart")
	check(state.get("receipts", {}).size() == 1 and state.get("receipts", {}).get("sortie-1", {}).get("outcome") == "abandoned"
		and state.get("stash", {}).is_empty() and state.get("active", {}).is_empty(),
		"restart preserves the exact unpaid result")
