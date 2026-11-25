extends "res://tests/test_ridge_input.gd"
## The final defense tick must use the current grounded sample, not last tick's.
func _relay_boundary() -> bool:
	if not await _arm() or not await _grounded(RELAY, "relay ring"): return false
	if not await _wave(1, 2) or not await _wave(2, 3): return false
	var initial: Dictionary = snapshot()
	var frames_required := int(round(60.0 * mission.Defense.RELAY_SECONDS))
	var near_end: float = mission.Defense.RELAY_SECONDS - 1.1 / 60.0
	for i in frames_required:
		if float(_state().seconds) >= near_end or mission.defended or paused: break
		await ticks()
	if not check(player.is_on_floor() and float(_state().seconds) >= near_end and not mission.defended
		and not paused and int(_state().remaining) == 0, "actual waves cleared one relay tick before completion", _state()): return false
	push_key(KEY_SPACE, true)
	await ticks()
	push_key(KEY_SPACE, false)
	var offset: Vector3 = player.global_position - mission.relay_center
	if not check(not player.is_on_floor() and Vector2(offset.x, offset.z).length() <= mission.RELAY_RADIUS
		and absf(offset.y) < 0.4, "actual last-tick jump remains inside relay bounds", {"offset":str(offset)}): return false
	if not check(not mission.defended and float(_state().seconds) == 0.0 and snapshot() == initial
		and int(_state().wave) == 2 and int(_state().remaining) == 0,
		"airborne final tick resets relay without recording objective or respawning scouts",
		{"state":_state(),"defended":mission.defended,"active":snapshot().get("active")}): return false
	for i in 100:
		if player.is_on_floor(): break
		if mission.defended or float(_state().seconds) != 0.0:
			return check(false, "airborne ticks cannot accrue relay time", _state())
		await ticks()
	if not check(player.is_on_floor() and float(_state().seconds) <= 1.01 / 60.0
		and not mission.defended and snapshot() == initial, "landing starts fresh at no more than one qualifying tick", _state()): return false
	await ticks(frames_required - 20)
	if not check(not mission.defended and snapshot() == initial and float(_state().seconds) > 17.0,
		"new full grounded interval is required", _state()): return false
	for i in 40:
		if mission.defended or paused: break
		await ticks()
	if not check(mission.defended and player.is_on_floor() and not paused, "fresh grounded relay interval completes defense", _state()): return false
	if not _pending([EVENT], 5, "reaccrued defense records objective but no reward"): return false
	for point in [Vector3(0, 0, -7), EXIT]:
		if not await _grounded(point, "normal north exit"): return false
	for i in 207:
		if paused: break
		await ticks()
	return check(paused and mission.completed, "normal north exit settles exactly once")

func run() -> void:
	if mode == "read":
		await super.run()
		return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy() and await _relay_boundary() and _settlement():
		await return_after_settlement()
	finish()
