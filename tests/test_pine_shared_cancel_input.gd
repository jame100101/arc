extends "res://tests/test_normal_sortie.gd"
## Independent race reproduction. All dispatch via InputEvent; no invoking buttons,
## or campaign mutations except normal program entry. `inflight` mode never
## gives the menu a frame between start/cancel/retry. `warm-cache` deliberately
## retains a read-only PackedScene and allows the canceled request to drain.
const RECOVERY := "pine_recovery"
const RELAY := "pine_relay"
var retained_cache: PackedScene

func click_immediate(control: Button) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree() or control.disabled:
		return false
	var at := control.get_global_transform_with_canvas() * (control.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	for press in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if press else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	return true

func finish() -> void:
	for key: Key in keys.keys(): push_key(key,false)
	if not output.is_empty():
		var f := FileAccess.open(output, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"mode":mode,"failures":failures,
				"checks":evidence,
				"method":"Cloud Godot 4.6.3 headless, synthetic physical InputEventKey/mouse clicks routed through menu; no direct UI actions or mission/profile mutations. Flushes immediate synthetic inputs so the transition is reproducible; warm-cache deliberately retains a read-only PackedScene. M1 completion was earned in a separate real-input process on same isolated profile."},"  "))
			f.close()
	print("ARC_SHARED_CANCEL_RESULT|%s|%d steps|%d failures" % [mode, evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	if mode not in ["inflight", "warm-cache"]:
		check(false, "unknown shared cancellation mode: " + mode); finish(); return
	var warm := mode == "warm-cache"
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	var menu := current_scene
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign singleton available"): finish(); return
	var initial := snapshot()
	if not check(RECOVERY in initial.get("completed_missions",[]) and RELAY in initial.get("unlocked_missions",[])
		and initial.get("active",{}).is_empty() and initial.get("receipts",{}).size() == 1
		and int(initial.get("stash",{}).get("pine_recovery_token",0)) == 1,
		"fresh process reopened genuine M1 clear and M2 unlock", {"profile":initial}): finish(); return
	if warm:
		retained_cache = ResourceLoader.load(FOREST, "PackedScene") as PackedScene
		if not check(retained_cache != null and ResourceLoader.has_cached(FOREST),
			"warm-cache harness retains live Pine PackedScene"): finish(); return
	else:
		if not check(not ResourceLoader.has_cached(FOREST),
			"cold process has not cached the shared Pine scene"): finish(); return
	if not check(await click(menu.find_child("Map_pine_relay",true,false))
		and menu.entries[menu.selected].get("mission_id") == RELAY, "actual Mission 2 map click selects relay"): finish(); return
	if not check(click_immediate(menu.start_button) and menu.loading and menu.requested_mission == RELAY
		and menu.requested_path == FOREST and menu.pending_paths.size() == 1 and menu.pending_paths.has(FOREST),
		"M2 Start issued one actual threaded shared Pine request",
		{"selected_mission":menu.requested_mission,"pending_paths":menu.pending_paths.keys(),
		"loader_status":ResourceLoader.load_threaded_get_status(FOREST)}): finish(); return

	push_key(KEY_ESCAPE,true)
	Input.flush_buffered_events()
	push_key(KEY_ESCAPE,false)
	Input.flush_buffered_events()
	if not check(current_scene == menu and not menu.loading and menu.requested_path.is_empty() and menu.requested_mission.is_empty()
		and menu.pending_paths.has(FOREST) and not menu.start_button.disabled and root.gui_get_focus_owner() == menu.start_button
		and snapshot().get("active",{}).is_empty() and snapshot().get("receipts",{}).size() == 1,
		"raw Escape canceled M2, restored Start focus, and neither made a sortie nor consumed old pending resource",
		{"focus":str(root.gui_get_focus_owner()),"pending_paths":menu.pending_paths.keys(),
		"loader_status":ResourceLoader.load_threaded_get_status(FOREST)}): finish(); return

	if warm:
		var deadline := Time.get_ticks_msec() + 20000
		while not menu.pending_paths.is_empty() and Time.get_ticks_msec() < deadline:
			await frames()
			if DisplayServer.get_name() == "headless": OS.delay_msec(5)
		if not check(current_scene == menu and menu.pending_paths.is_empty() and ResourceLoader.has_cached(FOREST)
			and snapshot().get("active",{}).is_empty(),
			"canceled request drained without deploying; retained scene remains in Godot cache"): finish(); return

	if not check(click_immediate(menu.find_child("Map_pine_forest",true,false))
		and menu.entries[menu.selected].get("mission_id") == RECOVERY,
		"actual Mission 1 map button selected after Mission 2 cancellation"): finish(); return
	if not check(click_immediate(menu.start_button) and menu.loading and menu.requested_mission == RECOVERY
		and menu.requested_path == FOREST and menu.pending_paths.size() == 1 and menu.pending_paths.has(FOREST)
		and (not warm or ResourceLoader.has_cached(FOREST)),
		"M1 Start uses same pending or cached scene with only logical M1 identity",
		{"selected_mission":menu.requested_mission,"pending_paths":menu.pending_paths.keys(),
		"loader_status":ResourceLoader.load_threaded_get_status(FOREST),
		"resource_cached":ResourceLoader.has_cached(FOREST)}): finish(); return
	if not check(await wait_scene(FOREST), "shared threaded callback enters ready Pine exactly once"): finish(); return
	mission = current_scene
	player = mission.get_node("Player")
	var after := snapshot()
	var active: Dictionary = after.get("active",{})
	var exit_point: Vector3 = mission.get("EXIT_CENTER")
	var recovery_exit := Vector2(exit_point.x,exit_point.z).distance_to(Vector2(21.74,16.35)) < 0.75
	if not check(active.get("mission_id") == RECOVERY and active.get("id") == "sortie-2" and recovery_exit
		and mission.get_ui_state().get("status") == "RECOVER THE MANIFEST" and player.input_enabled,
		"shared map initialized only Mission 1 live sortie and correct route, not stale Mission 2",
		{"active":active,"exit":str(exit_point),"status":mission.get_ui_state().get("status")}): finish(); return
	var receipts: Dictionary = after.get("receipts",{})
	var no_relay_receipt := true
	for receipt: Dictionary in receipts.values():
		no_relay_receipt = no_relay_receipt and receipt.get("mission_id") != RELAY
	check(receipts == initial.get("receipts",{}) and no_relay_receipt
		and not after.get("stash",{}).has("relay_record") and int(after.get("next_sortie",0)) == 3,
		"no Mission 2 receipt/reward or hidden extra sortie was created", {"receipts":receipts,"stash":after.get("stash"),"next_sortie":after.get("next_sortie")})
	finish()
