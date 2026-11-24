extends "res://tests/test_depot_input.gd"
## Exercises the existing real route, adding an out-of-range and interrupted hold at each control.

func move_to(goal: Vector3, label: String, radius: float = 0.45) -> bool:
	if label not in ["power control", "north dispatch control"]:
		return await super.move_to(goal, label, radius)
	var id := POWER if label == "power control" else SEND
	var outside := Vector3(0, 0, 6.25 if id == POWER else -3.75)
	var before := snapshot()
	var current: Dictionary = mission.get_ui_state()
	if not check(current.get("interaction_id") != id, "start E beyond range of " + id): return false
	push_key(KEY_E, true)
	await ticks(3)
	if not await super.move_to(goal, label, radius): return false
	await ticks(85)
	_expect_cue(id, "waiting_release", true, "out-of-range hold reaches " + id)
	if not check(before == snapshot(), "held approach to " + id + " does not write progression"): return false
	push_key(KEY_E, false)
	await ticks(6)
	_expect_cue(id, "ready", false, "release restores fresh action at " + id)
	push_key(KEY_E, true)
	await ticks(24)
	_expect_cue(id, "holding", false, "fresh E hold really progresses at " + id)
	if not await super.move_to(outside, "leave range while holding " + id, 0.30): return false
	if not await super.move_to(goal, "return without releasing " + id, radius): return false
	await ticks(85)
	_expect_cue(id, "waiting_release", true, "interrupted hold re-enters " + id)
	if not check(before == snapshot(), "interrupted hold cannot commit " + id): return false
	push_key(KEY_E, false)
	await ticks(6)
	_expect_cue(id, "ready", false, "second release restores fresh action at " + id)
	return true

func _expect_cue(id: String, phase: String, release: bool, label: String) -> void:
	var state: Dictionary = mission.get_ui_state()
	var hud := mission.get_node("HUD")
	var actual: String = hud.get("_interaction_phase")
	var progress := float(state.get("interaction_progress", -1.0))
	check(state.get("interaction_id") == id and state.get("interaction_ready")
		and state.get("interaction_requires_release") == release and actual == phase
		and (progress > 0.0 and progress < 1.0 if phase == "holding" else is_zero_approx(progress)),
		label, {"phase": actual, "progress": progress, "release": state.get("interaction_requires_release")})
