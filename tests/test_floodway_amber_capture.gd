extends "res://tests/test_floodway_input.gd"
## Observes the live clock while using the same WASD route and exit as normal play.
var recording := false
var route_tick := 0
var sample_count := 0
var entered_dry := false
var first_cross_phase := ""
var sampled_phases: Dictionary = {}

func ticks(n: int = 1) -> void:
	for i in n:
		await physics_frame
		await process_frame
		if not recording:
			continue
		route_tick += 1
		if _stage() == 1 and _phase() == "dry":
			entered_dry = true
		if bool(mission.get("crossed")) and first_cross_phase.is_empty():
			first_cross_phase = _phase()
		if visual_dir.is_empty() or route_tick % 6 != 0:
			continue
		sampled_phases[_phase()] = true
		RenderingServer.force_draw()
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.get_size() != VIEW:
			check(false, "capture has no 1280×800 viewport", {"tick": route_tick})
			recording = false
			continue
		var path := visual_dir.path_join("amber-%04d.png" % sample_count)
		if image.save_png(path) != OK:
			check(false, "could not save viewport frame", {"path": path})
			recording = false
			continue
		sample_count += 1

func _walk_clean(kind: String) -> bool:
	if not check(kind == "east", "amber capture only accepts east mode"): return false
	if not await _grounded(EAST_X, SPAWN_Z, "east staging"): return false
	if not await _grounded(EAST_X, 9.0, "approach past nearby gear"): return false
	if not await _wait_phase("dry", 4.55): return false
	for tick in 300:
		if _remaining() <= 2.55:
			break
		await ticks()
	if not check(_phase() == "dry" and _remaining() > 2.5 and _stage() == 0,
		"late dry approach without clock or position changes", {"remaining": _remaining()}): return false
	recording = true
	for z: float in [5.3, 0.0, -5.3, FAR_BANK]:
		if not await _grounded(EAST_X, z, "east bridge z=%0.1f" % z): return false
	if not check(entered_dry and first_cross_phase == "rising" and bool(mission.get("crossed"))
		and str(mission.get("route_kind")) == "east",
		"east started dry and actually crossed before high flow", {"cross_phase": first_cross_phase}): return false
	if not _pending([EVENT], 4, "one crossing event; no early reward"): return false
	if not _accept_minimap(MinimapRouteProbe.FLOOD, {"extraction": Vector2(0, -13)},
		"extraction", "north exit is the next target"): return false
	var success := await _finish_at_exit()
	if success:
		await ticks(42)
	recording = false
	if not visual_dir.is_empty() and not check(sample_count >= 70
		and sampled_phases.has("dry") and sampled_phases.has("rising"),
		"continuous 10Hz viewport samples spanning dry, rising and settlement",
		{"samples": sample_count, "route_ticks": route_tick, "phases": sampled_phases}): return false
	return success
