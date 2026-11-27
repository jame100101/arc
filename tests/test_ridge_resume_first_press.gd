extends "res://tests/test_ridge_signal_input.gd"
## Real optional-contract scanner after the normal jammer objective. Synthetic input only.
var order := ""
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

func _grounded(point: Vector3, label: String) -> bool:
	if not await super._grounded(point, label): return false
	if label != "return to scanner after jammer shutdown": return true
	if not check(order in ["fast", "neutral", "through", "inside"], "known ordering"): return false
	var before := snapshot()
	if not check(mission.get_ui_state().get("interaction_id") == SAMPLED and mission.get_ui_state().get("interaction_ready"),
		"actual side scanner available before interruption"): return false
	_edge(KEY_E, true)
	await ticks(26)
	if not check(_fraction() > 0.05 and bool(mission.get("_pressed_last")), "normal partial scan", {"progress":_fraction()}): return false
	_edge(KEY_TAB, true)
	_edge(KEY_TAB, false)
	if not check(paused and _fraction() <= 0.001, "Backpack stops partial scanner"): return false
	if order != "through": _edge(KEY_E, false)
	await frames(8)
	if order == "inside": _edge(KEY_E, true)
	var first := Engine.get_physics_frames()
	_edge(KEY_TAB, true)
	var neutral_on_close := not Input.is_action_pressed("interact")
	_edge(KEY_TAB, false)
	var expect_new := order in ["fast","neutral"]
	if not check(not paused and player.input_enabled and neutral_on_close == expect_new, "normal Backpack close"): return false
	if order == "neutral": await ticks()
	var bit := bool(mission.get("_pressed_last"))
	if expect_new: _edge(KEY_E, true)
	if not check(Engine.get_physics_frames() == first + (1 if order == "neutral" else 0) and Input.is_action_pressed("interact"),
		"measured exact input order", {"pre":first,"after":Engine.get_physics_frames(),"old_bit":bit}): return false
	await ticks(22)
	var f := _fraction()
	check((f > 0.05) == expect_new, "new scan starts, held and inside presses do not",
		{"progress":f,"order":order,"latch":bool(mission.get("_request_release")),"pad":pad})
	_edge(KEY_E, false)
	await ticks(8)
	return check(snapshot() == before, "partial interrupted scan does not record/payout; ordinary extraction follows")

func _fraction() -> float:
	return float(mission.get_ui_state().get("interaction_progress", -1.0))
