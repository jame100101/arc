extends "res://tests/test_depot_hold_guidance.gd"
## Last ordinary hold tick is not valid after the player leaves the floor.
func move_to(goal: Vector3, label: String, radius: float = 0.45) -> bool:
	if not await super.move_to(goal, label, radius): return false
	if label not in ["power control", "north dispatch control"]: return true
	var id := POWER if label == "power control" else SEND
	if ("--dispatch-only" in OS.get_cmdline_user_args()) and id == POWER: return true
	var before := snapshot()
	var path := "user://arc_campaign_v1.json"
	var hash := FileAccess.get_sha256(path)
	var backup := FileAccess.get_sha256(path + ".bak")
	var gate: Node3D = mission.get_node("Gate")
	var gate_y := gate.position.y
	var powered_before: bool = mission.powered
	var threshold: float = mission.HOLD_SECONDS
	push_key(KEY_E, true)
	for i in 85:
		if float(mission.get("_hold")) + 1.0 / 60.0 >= threshold or mission.get("_active_id") != id and i > 2: break
		await ticks()
	if not check(player.is_on_floor() and mission.get("_active_id") == id
		and float(mission.get("_hold")) + 1.0 / 60.0 >= threshold,
		"ordinary hold reaches the last grounded tick at " + id, {"hold":mission.get("_hold")}): return false
	push_key(KEY_SPACE, true)
	await ticks()
	push_key(KEY_SPACE, false)
	var target: Dictionary = mission._targets[0] if id == POWER else mission._targets[1]
	var distance: float = (player.global_position + Vector3.UP).distance_to(target.point)
	if not check(not player.is_on_floor() and distance < mission.REACH,
		"actual jump leaves floor while still in reach of " + id, {"distance":distance}): return false
	if not check(not target.taken and mission.powered == powered_before and not mission.transmitted
		and is_equal_approx(gate.position.y, gate_y) and snapshot() == before
		and FileAccess.get_sha256(path) == hash and FileAccess.get_sha256(path + ".bak") == backup
		and float(mission.get("_hold")) == 0.0,
		"airborne final tick preserves control, gate and exact profile at " + id,
		{"taken":target.taken,"powered":mission.powered,"transmitted":mission.transmitted,
		"gate_y":gate.position.y,"active":snapshot().get("active")}): return false
	for i in 90:
		if player.is_on_floor(): break
		await ticks()
	await ticks(75)
	if not check(player.is_on_floor() and not target.taken and snapshot() == before
		and FileAccess.get_sha256(path) == hash and FileAccess.get_sha256(path + ".bak") == backup,
		"unreleased E cannot resume or write on landing at " + id): return false
	_expect_cue(id, "waiting_release", true, "landing with held E requires release at " + id)
	push_key(KEY_E, false)
	await ticks(6)
	_expect_cue(id, "ready", false, "fresh hold available after landing at " + id)
	return true
