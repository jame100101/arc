extends SceneTree

const Defense = preload("res://scripts/campaign/ridge_relay_objective.gd")
var flags: Array[String] = []
var steps := 0
var waves: Array[Vector2i] = []
var completions: Array[int] = []
var d := Defense.new()

func check(ok: bool, label: String) -> void:
	steps += 1
	if not ok:
		flags.append(label)
	print(("%s " % ("PASS" if ok else "FAIL")) + label)

func tick_for(seconds: float, on_relay: bool, running := true) -> void:
	for i in roundi(seconds * 60):
		d.advance(1.0 / 60.0, on_relay, running)

func _initialize() -> void:
	d.wave_requested.connect(func(a: int, w: int) -> void: waves.append(Vector2i(a,w)))
	d.defense_completed.connect(func(a: int) -> void: completions.append(a))
	d.advance(0.016, true, true)
	check(waves.is_empty(), "unbound controller inert")
	d.reset_for_sortie()
	tick_for(3.0, false)
	tick_for(3.0, true, false)
	check(not d.started and waves.is_empty(), "outside and paused cannot start")
	d.advance(0.016, true, true)
	var first: int = d.attempt
	check(d.started and waves == [Vector2i(first,1)] and d.remaining_enemies() == 2, "enter starts wave one exactly once")
	tick_for(20.0, true)
	check(d.relay_seconds == Defense.RELAY_SECONDS and not d.complete and d.wave == 1, "time alone cannot win or advance a live wave")
	check(not d.record_defeat(first + 1, 1, 0) and not d.record_defeat(first, 2, 0), "wrong sortie and wrong wave rejected")
	check(not d.record_defeat(first, 1, -1) and not d.record_defeat(first, 1, 2), "unregistered roster slots rejected")
	check(d.record_defeat(first, 1, 0) and not d.record_defeat(first, 1, 0) and d.remaining_enemies() == 1, "single score for a real roster slot")
	check(d.record_defeat(first, 1, 1) and d.remaining_enemies() == 0, "wave one cleared")
	tick_for(12.0, true, false)
	check(d.wave == 1 and d.relay_seconds == Defense.RELAY_SECONDS, "paused relay and respite freeze")
	tick_for(12.0, false)
	check(d.wave == 1 and d.relay_seconds == 0.0, "leave clears continuity without respawning or advancing wave")
	tick_for(3.0, true)
	check(d.wave == 1, "second wave cannot start early")
	tick_for(1.1, true)
	check(d.wave == 2 and waves.size() == 2 and d.remaining_enemies() == 3, "full reoccupied respite starts wave two once")
	check(not d.record_defeat(first, 1, 0), "late callback from prior wave rejected")
	check(d.record_defeat(first, 2, 0) and d.record_defeat(first, 2, 1) and d.record_defeat(first, 2, 2), "wave two exact unique roster")
	check(not d.complete and completions.is_empty(), "enemy clearance alone cannot win")
	tick_for(10.0, true)
	tick_for(0.1, false)
	tick_for(17.9, true)
	check(not d.complete and d.relay_seconds < Defense.RELAY_SECONDS, "cannot combine time across interruptions")
	tick_for(0.2, true)
	check(d.complete and completions == [first], "both conditions trigger exactly once")
	tick_for(40.0, true)
	check(completions == [first] and not d.record_defeat(first, 2, 0), "finished defense sealed")
	d.reset_for_sortie()
	d.advance(0.016, true, true)
	check(d.attempt != first and d.wave == 1 and not d.complete and not d.record_defeat(first, 1, 0), "redeploy clean and stale callback rejected")
	var second: int = d.attempt
	d.cancel_sortie()
	tick_for(100.0, true)
	check(not d.complete and not d.record_defeat(second, 1, 0) and d.relay_seconds == 0.0, "cancelled attempt never scores")
	print("ARC_RIDGE_OBJECTIVE %d checks %d failures" % [steps, flags.size()])
	quit(0 if flags.is_empty() else 1)
