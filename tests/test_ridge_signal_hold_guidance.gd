extends "res://tests/test_ridge_signal_input.gd"
## Normal side-contract route; extra scanner probes use the same ordinary input.

func _grounded(point: Vector3, label: String) -> bool:
	if label != "return to scanner after jammer shutdown":
		return await super._grounded(point, label)
	var outside := Vector3(0, 0, 5)
	var before := snapshot()
	if not await super._grounded(outside, "beyond the actual scanner reach"): return false
	if not check(mission.get_ui_state().get("interaction_id") != SAMPLED,
		"begin E outside the scanner interaction"): return false
	push_key(KEY_E, true)
	await ticks(3)
	if not await super._grounded(point, label): return false
	await ticks(134)
	_cue("waiting_release", true, "out-of-range E requires release at the available scanner")
	if not check(snapshot() == before, "out-of-range held E did not record sample or pay"): return false
	push_key(KEY_E, false)
	await ticks(6)
	_cue("ready", false, "releasing restores the fresh scanner action")
	push_key(KEY_E, true)
	await ticks(26)
	_cue("holding", false, "fresh E legitimately starts scanner progress")
	if not await super._grounded(outside, "walk out during live scan"): return false
	if not await super._grounded(point, "return without releasing E"): return false
	await ticks(134)
	_cue("waiting_release", true, "interrupted E requires release on re-entry")
	if not check(snapshot() == before, "interrupted held E did not record sample or pay"): return false
	push_key(KEY_E, false)
	await ticks(6)
	_cue("ready", false, "second release restores the fresh scanner action")
	return true

func _cue(expected: String, release: bool, label: String) -> void:
	var state: Dictionary = mission.get_ui_state()
	var hud := mission.get_node("HUD")
	var actual: String = hud.get("_interaction_phase")
	var progress := float(state.get("interaction_progress", -1.0))
	check(state.get("interaction_id") == SAMPLED and state.get("interaction_ready")
		and state.get("interaction_requires_release") == release and actual == expected
		and (progress > 0.0 and progress < 1.0 if expected == "holding" else is_zero_approx(progress)),
		label, {"phase": actual, "progress": progress, "release": state.get("interaction_requires_release")})
