extends "res://tests/test_floodway_input.gd"
## Floodway chest armor, through the normal menu and synthetic gameplay events.
var order := "fast"
var pad := false

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--order="): order = a.trim_prefix("--order=")
		if a == "--pad-order": pad = true
	super._initialize()

func _edge(key: Key, pressed: bool) -> void:
	if pad:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = JOY_BUTTON_X if key == KEY_E else JOY_BUTTON_BACK
		event.pressed = pressed
		Input.parse_input_event(event)
	else:
		push_key(key, pressed)
	Input.flush_buffered_events()

func _walk_clean(kind: String) -> bool:
	if not check(order in ["fast", "neutral", "through", "inside"], "known ordering"): return false
	if not await _grounded(2.8, 9.3, "south-bank spot outside gear reach"): return false
	if not check(str(mission.get_ui_state().get("interaction_id", "")).is_empty(), "no target before holding interact", {"id":mission.get_ui_state().get("interaction_id")}): return false
	var ids: Array[String] = []
	mission.interaction_committed.connect(func(id: String): ids.append(id))
	var before := snapshot()
	_edge(KEY_E, true)
	await ticks(2)
	if not check(bool(mission.get("_pressed_last")) and ids.is_empty(), "old held level without gear commit"): return false
	if not await _grounded(2.8, 12.1, "near the south-bank armor"): return false
	var s: Dictionary = mission.get_ui_state()
	var goal := str(s.get("interaction_id", ""))
	if not check(goal.begins_with("armor_") and bool(s.get("interaction_ready")) and ids.is_empty(), "available armor not equipped by walking in on old held level", {"id":goal,"events":ids}): return false
	_edge(KEY_TAB, true)
	_edge(KEY_TAB, false)
	if not check(paused and not player.input_enabled, "Backpack opens normally"): return false
	if order != "through": _edge(KEY_E, false)
	await frames(8)
	if order == "inside": _edge(KEY_E, true)
	var expect_new := order in ["fast", "neutral"]
	var first := Engine.get_physics_frames()
	_edge(KEY_TAB, true)
	var neutral := not Input.is_action_pressed("interact")
	_edge(KEY_TAB, false)
	if not check(not paused and player.input_enabled and neutral == expect_new, "Backpack closes normally"): return false
	if order == "neutral": await ticks()
	var stale := bool(mission.get("_pressed_last"))
	if expect_new: _edge(KEY_E, true)
	if not check(Engine.get_physics_frames() == first + (1 if order == "neutral" else 0) and Input.is_action_pressed("interact"), "measured exact first tap ordering", {"pre":first,"after":Engine.get_physics_frames(),"old_bit":stale}): return false
	await ticks(7)
	var equipped := bool(mission.get("armor").get_state().get("equipped"))
	check((ids == [goal] and equipped) if expect_new else (ids.is_empty() and not equipped), "fresh tap equips once; old and inside holds do not", {"ids": ids.duplicate(),"expected_item":goal,"order":order,"pad":pad,"equipped":equipped,"latch":bool(mission.get("_request_release"))})
	_edge(KEY_E, false)
	await ticks(2)
	if ids.is_empty():
		_edge(KEY_E, true)
		await ticks(5)
		_edge(KEY_E, false)
		await ticks(2)
	if not check(ids == [goal] and bool(mission.get("armor").get_state().get("equipped")) and snapshot() == before,
		"one armor equip after valid tap, no premature campaign payout", {"ids":ids.duplicate()}): return false
	return await super._walk_clean(kind)
