extends "res://tests/test_ridge_signal_hold_guidance.gd"
## Launch from the normal menu with an isolated input-earned six-clear profile.
func _grounded(point: Vector3, label: String) -> bool:
	if not await super._grounded(point, label): return false
	if label != "return to scanner after jammer shutdown": return true
	var before := snapshot()
	var path := "user://arc_campaign_v1.json"
	var hash := FileAccess.get_sha256(path)
	push_key(KEY_E, true)
	var threshold: float = mission.SIDE_HOLD_SECONDS
	for i in 120:
		if float(mission.get("_hold")) + 1.0 / 60.0 >= threshold or mission.side_sampled: break
		await ticks()
	if not check(player.is_on_floor() and not mission.side_sampled and float(mission.get("_hold")) + 1.0 / 60.0 >= threshold,
		"ordinary scanner hold reaches last grounded tick", {"hold":mission.get("_hold"),"threshold":threshold}): return false
	push_key(KEY_SPACE, true)
	await ticks()
	push_key(KEY_SPACE, false)
	var target: Dictionary = mission._nearest_target()
	var distance: float = (player.global_position + Vector3.UP).distance_to(mission._side_target.point)
	if not check(not player.is_on_floor() and distance < 1.20,
		"actual jump is airborne but stays within scanner reach", {"distance":distance,"point":str(player.global_position)}): return false
	if not check(not mission.side_sampled and snapshot() == before and FileAccess.get_sha256(path) == hash
		and target.get("id") == SAMPLED and float(mission.get("_hold")) == 0.0,
		"airborne final tick leaves scanner available and preserves exact save",
		{"sampled":mission.side_sampled,"target":target.get("id"),"hold":mission.get("_hold"),"active":snapshot().get("active")}): return false
	for i in 90:
		if player.is_on_floor(): break
		await ticks()
	await ticks(110)
	if not check(player.is_on_floor() and not mission.side_sampled and snapshot() == before and FileAccess.get_sha256(path) == hash
		and bool(mission.get_ui_state().get("interaction_requires_release")),
		"unreleased E cannot resume on landing or record sample", mission.get_ui_state()): return false
	push_key(KEY_E, false)
	await ticks(6)
	_cue("ready", false, "fresh press is available after release")
	return true
