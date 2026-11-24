extends "res://tests/test_normal_sortie.gd"
## Mission 2 integration. Run separate engine processes with a shared ISOLATED
## HOME/XDG: this test --mode=locked, inherited test --mode=success, this test
## --mode=relay, then this test --mode=read. No test method advances the mission.
const RECOVERY := "pine_recovery"
const RELAY := "pine_relay"
const RELAY_NODE := "Map_pine_relay"
const CACHE := "relay_cache"
const RECORD := "relay_record"
const CAMP := Vector3(21.44, 0, 39.65)
const CACHE_APPROACH := Vector3(17.2, 0, 31)
const RELAY_APPROACH := Vector3(21.4, 0, 19.5)
const FIRST_REWARD := "pine_recovery_token"

func expect_locked() -> void:
	var profile := snapshot()
	check(current_scene.find_child(RELAY_NODE, true, false) == null
		and not RELAY in profile.get("unlocked_missions", []), "fresh profile has no Mission 2 button or unlock")
	check(profile.get("active", {}).is_empty() and profile.get("receipts", {}).is_empty()
		and profile.get("stash", {}).is_empty(), "locked landing grants no progression")

func deploy_relay() -> bool:
	var profile := snapshot()
	var unlocked: Array = profile.get("unlocked_missions", [])
	var completed: Array = profile.get("completed_missions", [])
	if not check(RELAY in unlocked and RECOVERY in completed, "recovered Mission 1 completion legitimately unlocks Mission 2"): return false
	if not check(int(profile.get("stash", {}).get(RECORD, 0)) == 0,
		"Mission 2 payoff absent on first entry"): return false
	var menu := current_scene
	var button := menu.find_child(RELAY_NODE, true, false) as Button
	if not check(button != null and not button.disabled and await click(button), "Mission 2 button is visible, unlocked and clicked"): return false
	var entry: Dictionary = menu.entries[menu.selected]
	if not check(str(entry.get("id", "")) == RELAY, "actual menu selected Mission 2 identity", {"entry":entry.get("id")}): return false
	if not check(await click(menu.start_button) and await wait_scene(FOREST), "actual async menu entry launches ready shared Pine scene"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active: Dictionary = snapshot().get("active", {})
	var planar_delta := Vector2(player.global_position.x - CAMP.x, player.global_position.z - CAMP.z).length()
	var exit_point: Vector3 = mission.get("EXIT_CENTER")
	var exit_error := Vector2(exit_point.x - CAMP.x, exit_point.z - CAMP.z).length()
	return check(player.input_enabled and not paused and active.get("mission_id") == RELAY
		and planar_delta < 0.75 and exit_error < 0.75, "Mission 2 opens at camp, with distinct durable sortie and extraction at camp",
		{"active":active, "spawn":str(player.global_position), "exit":str(exit_point)})

func press_interact(down: bool) -> void:
	if mode != "relay-held-pad":
		push_key(KEY_E, down)
		return
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_X
	event.pressed = down
	Input.parse_input_event(event)

func hold_e(n: int) -> void:
	press_interact(true)
	await ticks(n)
	press_interact(false)
	await ticks(4)

func expect_pending(required: Array, label: String) -> bool:
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	var current: Dictionary = mission.get_ui_state()
	return check(active.get("mission_id") == RELAY and active.get("interactions", []) == required
		and not bool(active.get("extraction_confirmed", false)) and not mission.completed
		and float(current.get("extraction",0.0)) <= 0.001 and int(profile.get("stash",{}).get(RECORD,0)) == 0
		and profile.get("receipts",{}).size() == 1, label,
		{"active":active,"status":current.get("status"),"progress":current.get("extraction")})

func drive_relay() -> bool:
	await check_live_backpack("中继记录 0/1", "M2 initial")
	await ticks(265)
	if not expect_pending([], "camp dwell alone does not complete Mission 2"): return false
	if not await move_to(Vector3(17.7, 0, 34), "trail above camp"): return false
	if not await move_to(CACHE_APPROACH, "pre-relay cache approach"): return false
	# Cache can be hidden or disabled until relay; use E anyway, then check live
	# campaign authority rather than hardcoding a view implementation.
	await hold_e(2)
	if not expect_pending([], "data cache does not commit before the relay is online"): return false
	if not await move_to(Vector3(17.8, 0, 27.7), "creek trail"): return false
	if mode in ["relay-held-entry", "relay-held-pad"]:
		# A hold begun out of range never activates the relay on approach.
		press_interact(true)
		await ticks(3)
	if not await move_to(RELAY_APPROACH, "relay face"): return false
	if mode in ["relay-held-entry", "relay-held-pad"]:
		await ticks(85)
		var held_prompt: Dictionary = mission.get_ui_state()
		check(held_prompt.get("interaction_id") == "console" and held_prompt.get("interaction_ready")
			and held_prompt.get("interaction_requires_release") and held_prompt.get("interaction_progress") == 0.0,
			"relay prompts release/repress for a hold that began out of range",
			{"requires_release":held_prompt.get("interaction_requires_release"),"progress":held_prompt.get("interaction_progress")})
		if not expect_pending([], "holding E while approaching never activates the relay"): return false
		press_interact(false)
		await ticks(3)
		check(mission.get_ui_state().get("interaction_requires_release") == false,
			"release restores the ordinary held-interaction prompt")
	var prompt: Dictionary = mission.get_ui_state()
	if not check(prompt.get("interaction_id") == "console" and bool(prompt.get("interaction_ready", false)),
		"Mission 2 starts with an actionable relay even without Mission 1 supplies",
		{"id":prompt.get("interaction_id"),"status":prompt.get("status")}): return false
	await hold_e(2)
	if not expect_pending([], "short E tap does not activate the relay"): return false
	if mode in ["relay-held-entry", "relay-held-pad"]:
		press_interact(true)
		await ticks(24)
		var moving: Dictionary = mission.get_ui_state()
		check(moving.get("interaction_progress",0.0) > 0.0 and not moving.get("interaction_requires_release"),
			"a legitimate console hold progresses without a false release prompt")
		if not await move_to(Vector3(20.0, 0, 20.0), "step out of relay reach mid hold", 0.30): return false
		if not await move_to(RELAY_APPROACH, "return to relay while keeping E held"): return false
		var retry: Dictionary = mission.get_ui_state()
		check(retry.get("interaction_id") == "console" and retry.get("interaction_ready")
			and retry.get("interaction_requires_release") and retry.get("interaction_progress") == 0.0,
			"interrupted hold asks for a new press on return",
			{"requires_release":retry.get("interaction_requires_release"),"progress":retry.get("interaction_progress")})
		press_interact(false)
		await ticks(3)
	await hold_e(88)
	if not expect_pending(["console"], "held E activates relay first without settling or granting the cache"): return false
	# Return along the same physical trail, skipping cache input on this pass.
	if not await move_to(Vector3(17.8, 0, 27.7), "creek trail after relay"): return false
	if not await move_to(CACHE_APPROACH, "passed cache without collecting"): return false
	if not await move_to(Vector3(17.7, 0, 34), "camp approach before cache"): return false
	if not await move_to(CAMP, "camp before cache", 0.65): return false
	await ticks(265)
	if not expect_pending(["console"], "even powered relay plus camp dwell cannot omit the data cache"): return false
	if not await move_to(Vector3(17.7, 0, 34), "camp return trail"): return false
	if not await move_to(CACHE_APPROACH, "online data cache"): return false
	prompt = mission.get_ui_state()
	if not check(prompt.get("interaction_id") == CACHE and bool(prompt.get("interaction_ready", false)),
		"online data cache now has a real interaction prompt", {"id":prompt.get("interaction_id")}): return false
	await hold_e(2)
	if not expect_pending(["console", CACHE], "one E press records ordered relay data without early rewards"): return false
	await check_live_backpack("中继记录 1/1", "M2 after real record pickup")
	await check_field_item(CACHE, "中继记录", "中继记录", "")
	if not await move_to(Vector3(17.7, 0, 34), "camp last approach"): return false
	if not await move_to(CAMP, "camp extraction", 0.65): return false
	await ticks(265)
	return check(mission.completed and mission.extraction >= 1.0,
		"real route returned to camp and finished extraction by physical dwell after both objectives",
		{"point":str(player.global_position),"status":mission.get_ui_state().get("status")})

func check_relay_receipt(label: String) -> bool:
	var profile := snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var stash: Dictionary = profile.get("stash", {})
	var completed: Array = profile.get("completed_missions", [])
	var receipt: Dictionary = campaign.get("receipt")
	var rewards: Dictionary = receipt.get("rewards", {})
	var recovery_count := 0
	var relay_count := 0
	for value: Dictionary in receipts.values():
		if value.get("mission_id") == RECOVERY and value.get("outcome") == "extracted": recovery_count += 1
		if value.get("mission_id") == RELAY and value.get("outcome") == "extracted": relay_count += 1
	return check(profile.get("active",{}).is_empty() and receipts.size() == 2 and recovery_count == 1
		and relay_count == 1 and RECOVERY in completed and RELAY in completed and receipt.get("mission_id") == RELAY
		and receipt.get("outcome") == "extracted" and receipts.get(receipt.get("id"),{}).get("mission_id") == RELAY
		and rewards.size() == 1 and int(rewards.get(RECORD,0)) == 1 and int(stash.get(FIRST_REWARD,0)) == 1
		and int(stash.get(RECORD,0)) == 1, label, {"receipt":receipt,"receipts":receipts,"stash":stash})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key,false)
	if not output.is_empty():
		var f := FileAccess.open(output, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"mode":mode,"failures":failures,"steps":evidence,
				"method":"actual production menu, map, WASD and E synthetic events; no teleport, no direct mission or save mutations"}, "  "))
			f.close()
	print("PINE_RELAY_RESULT|%d steps|%d failures" % [evidence.size(),failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign singleton available"): finish(); return
	match mode:
		"locked": expect_locked()
		"relay", "relay-held-entry", "relay-held-pad":
			if await deploy_relay() and await drive_relay():
				check_relay_receipt("first successful relay record settled exactly once")
				await return_after_settlement()
		"read": check_relay_receipt("new process recovered Mission 2 result and both distinct rewards without duplication")
		_: check(false, "unknown Mission 2 mode: " + mode)
	finish()
