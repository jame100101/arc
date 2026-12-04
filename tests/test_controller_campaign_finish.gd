extends "res://tests/test_ridge_signal_input.gd"
func joy_edge(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func joy(button: JoyButton) -> void:
	joy_edge(button, true)
	await frames(2)
	joy_edge(button, false)
	await frames(2)

func _focus() -> String:
	var c := root.gui_get_focus_owner()
	return String(c.name) if c else "(none)"


func _expect_focus(button: Button, label: String) -> bool:
	return check(is_instance_valid(button) and root.gui_get_focus_owner() == button and button.is_visible_in_tree()
		and not button.disabled, label, {"focus":_focus()})

# Follow Godot's visible focus graph, then send real D-pad events for every edge.
func _navigate_lobby(goal: Button, label: String) -> bool:
	var start := root.gui_get_focus_owner()
	if not is_instance_valid(start) or not is_instance_valid(goal):
		return check(false, label + ": missing focus endpoint")
	var nav := {SIDE_LEFT: JOY_BUTTON_DPAD_LEFT, SIDE_TOP: JOY_BUTTON_DPAD_UP,
		SIDE_RIGHT: JOY_BUTTON_DPAD_RIGHT, SIDE_BOTTOM: JOY_BUTTON_DPAD_DOWN}
	var seen := {}
	seen[start] = []
	var queue: Array[Control] = [start]
	while not queue.is_empty() and not seen.has(goal):
		var node: Control = queue.pop_front()
		for side: Side in nav:
			var neighbor := node.find_valid_focus_neighbor(side)
			if not neighbor is Button or neighbor.disabled or not neighbor.is_visible_in_tree() or seen.has(neighbor):
				continue
			seen[neighbor] = seen[node] + [nav[side]]
			queue.append(neighbor)
	if not check(seen.has(goal), label + ": visible D-pad route exists", {"focus":_focus()}): return false
	for button: JoyButton in seen[goal]:
		await joy(button)
	return _expect_focus(goal, label)


func _deploy_with_pad() -> bool:
	var p := snapshot()
	var before := FileAccess.get_sha256("user://arc_campaign_v1.json")
	_start_receipts = p.get("receipts", {}).size()
	_start_reward = int(p.get("stash", {}).get(ARCHIVE, 0))
	_start_gear = int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0))
	if not check(_base_m6(p) and _start_receipts == 6 and SIDE in p.get("unlocked_missions", [])
		and p.get("active", {}).is_empty(), "six input-earned receipts expose the optional mission"): return false
	var menu := current_scene
	if not _expect_focus(menu.start_button, "default focus is the real Start button"): return false
	await joy(JOY_BUTTON_DPAD_UP)
	if not _expect_focus(menu.character_buttons[1], "D-pad Up from Start reaches Human in the compact layout"): return false
	await joy(JOY_BUTTON_DPAD_LEFT)
	if not _expect_focus(menu.character_buttons[0], "D-pad Left from Human reaches Mechanical"): return false
	if not await _navigate_lobby(get_button_named("Map_campaign"), "D-pad reaches the actual campaign row"): return false
	await joy(JOY_BUTTON_A)
	if not check(menu.entries[menu.selected].get("mission_id", "") == "pine_relay", "A selects the real campaign carousel"): return false
	await joy(JOY_BUTTON_DPAD_RIGHT)
	if not _expect_focus(menu.mission_previous, "first D-pad Right reaches Previous"): return false
	await joy(JOY_BUTTON_DPAD_RIGHT)
	if not _expect_focus(menu.mission_next, "second D-pad Right reaches Next"): return false
	for id in ["pine_survey","depot_dispatch","floodway_transit",ID,SIDE]:
		await joy(JOY_BUTTON_A)
		if not check(menu.entries[menu.selected].get("mission_id", "") == id and _focus() == "MissionNext",
			"actual pad A advances once and retains Next focus: " + id, {"focus":_focus()}): return false
	if not await _navigate_lobby(menu.start_button, "D-pad returns to Start without losing optional selection"): return false
	if not check(menu.entries[menu.selected].get("mission_id", "") == SIDE and snapshot() == p
		and FileAccess.get_sha256("user://arc_campaign_v1.json") == before, "controller browsing does not write the earned save"): return false
	await joy(JOY_BUTTON_A)
	if not check(await wait_scene(RIDGE), "real focused pad A enters optional Ridge"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active: Dictionary = snapshot().get("active", {})
	_sortie_id = str(active.get("id", ""))
	_spawn_health = int(mission.get_player_stats().get("health", 0))
	return check(active.get("mission_id") == SIDE and active.get("ridge_loadout") == "basic"
		and player.input_enabled and player.is_on_floor() and not paused and _no_main_wave(),
		"optional contract alone loads as a grounded character, with default loadout")

func _return_with_pad() -> bool:
	var b: Button = find_settlement_return()
	if not _expect_focus(b, "settlement focuses the one visible Return button"): return false
	var p := snapshot()
	var before := FileAccess.get_sha256("user://arc_campaign_v1.json")
	await joy(JOY_BUTTON_B)
	if not check(paused and _focus() == "CampaignReturn" and snapshot() == p, "pad B does not resume or dismiss a paid settlement",
		{"focus":_focus(),"paused":paused}): return false
	await joy(JOY_BUTTON_A)
	if not check(await wait_scene(MENU) and not paused, "pad A returns from the actual settlement"): return false
	return check(_focus() == "Start" and snapshot() == p and FileAccess.get_sha256("user://arc_campaign_v1.json") == before
		and current_scene.entries.any(func(entry): return entry.get("mission_id", "") == SIDE),
		"normal Start focus, optional availability and exact settlement bytes survive pad Return", {"focus":_focus()})

func run() -> void:
	if mode == "read":
		await super.run()
		return
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy_with_pad() and await _run_sample(false) and await _run_exit() and _receipt("extracted", 1):
		await _return_with_pad()
	finish()
