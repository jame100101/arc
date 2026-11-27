extends "res://tests/test_depot_input.gd"
## Normal menu and Depot console with synthetic keyboard/controller button events.
## No direct state mutation; precise same-physics-tick edge after Backpack closes.
func run() -> void:
	root.size = VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign available") or not await deploy_depot(): finish(); return
	if not await move_to(Vector3(0,0,6.25), "south lane", 0.30) or not await move_to(POWER_APPROACH, "console", 0.30) or not _prompt(POWER): finish(); return
	if not await _exercise(): check(false, "edge sequence incomplete")
	finish()

func _edge(key: Key, pressed: bool) -> void:
	if mode.begins_with("pad_"):
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = JOY_BUTTON_X if key == KEY_E else JOY_BUTTON_BACK
		event.pressed = pressed
		Input.parse_input_event(event)
	else:
		push_key(key, pressed)
	Input.flush_buffered_events()

func _exercise() -> bool:
	var order := mode.trim_prefix("pad_")
	if not order in ["fast", "neutral_tick", "inside", "through"]:
		return check(false, "known input order")
	var old := order == "neutral_tick"
	var inside := order == "inside"
	var through := order == "through"
	_edge(KEY_E, true)
	await ticks(25)
	if not check(_progress() > 0.05 and bool(mission.get("_pressed_last")), "partial valid hold before pause", {"progress":_progress()}): return false
	_edge(KEY_TAB, true)
	_edge(KEY_TAB, false)
	if not check(paused, "normal inventory button opens Backpack"): return false
	if not through: _edge(KEY_E, false)
	await frames(8)
	if inside: _edge(KEY_E, true)
	var before := Engine.get_physics_frames()
	_edge(KEY_TAB, true)
	var resumed_neutral := not Input.is_action_pressed("interact")
	_edge(KEY_TAB, false)
	if not check(not paused and player.input_enabled and resumed_neutral == (not inside and not through),
		"normal inventory button closes Backpack with intended input level", {"neutral":resumed_neutral}): return false
	if old: await ticks()
	var bit_at_fresh := bool(mission.get("_pressed_last"))
	if not inside and not through: _edge(KEY_E, true)
	if not check(Engine.get_physics_frames() == before + (1 if old else 0) and Input.is_action_pressed("interact"),
		"fresh sample has requested ordering", {"physics_before":before,"physics_at_e":Engine.get_physics_frames(),"previous_bit":bit_at_fresh}): return false
	await ticks(22)
	var found := _progress()
	var success := found > 0.05
	if not check(success == (not inside and not through), "new edge works; inside and through never resume",
			{"progress":found,"latch":mission.get("_request_release"),"accepted":success,"mode":mode}):
		return false
	if not _pending([], "no power or payout before a complete fresh hold"): return false
	if inside or through:
		_edge(KEY_E, false)
		await ticks()
		_edge(KEY_E, true)
	await ticks(78)
	_edge(KEY_E, false)
	await ticks(55)
	return _pending([POWER], "one valid fresh hold records power without paying") and check(
		bool(mission.get("_gate_fully_open")), "physical gate opens after one valid hold")
