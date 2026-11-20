extends "res://tests/test_ridge_input.gd"
## Optional real-menu route. Only existing game input entry points progress the side contract.
const SIDE := "ridge_signal_cache"
const ARCHIVE := "ridge_signal_archive"
const RECOVERED_GEAR_KEY := "pulse_projector"
const DISABLED := "ridge_jammer_disabled"
const SAMPLED := "ridge_signal_sampled"
var _start_receipts := 0
var _start_reward := 0
var _start_gear := 0
var _sortie_id := ""
var _spawn_health := 0

func _base_m6(p: Dictionary) -> bool:
	return _earlier(p) and ID in p.get("completed_missions", []) and int(p.get("stash", {}).get(REWARD, 0)) == 1

func _deploy_signal(carry_recovered := false) -> bool:
	var p := snapshot()
	_start_receipts = p.get("receipts", {}).size()
	_start_reward = int(p.get("stash", {}).get(ARCHIVE, 0))
	_start_gear = int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0))
	if not check(_base_m6(p) and SIDE in p.get("unlocked_missions", []) and p.get("active", {}).is_empty(),
		"earned M6 predecessor and normal menu unlock the separate optional contract"): return false
	var menu := current_scene
	if not check(await click(get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign carousel starts at relay"): return false
	for target in ["pine_survey", "depot_dispatch", "floodway_transit", ID, SIDE]:
		if not check(await click(get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual carousel Next selects " + target): return false
	if carry_recovered:
		var choice := get_button_named("RidgeLoadoutChoice")
		if not check(choice != null and choice.text.contains("基础") and await click(choice)
				and choice.text.contains("携带"), "actual menu loadout button explicitly chooses recovered pulse"): return false
	if not check(await click(menu.start_button) and await wait_scene(RIDGE), "ordinary Start opens shared ridge geometry"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active: Dictionary = snapshot().get("active", {})
	_sortie_id = str(active.get("id", ""))
	if not check(active.get("ridge_loadout", "") == (RECOVERED_GEAR_KEY if carry_recovered else "basic"),
			"active sortie carries exact committed menu choice"): return false
	_spawn_health = int(mission.get_player_stats().get("health", 0))
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_jammer": Vector2(6, 3)},
		"ridge_jammer", "optional spawn shows actual jammer only, never main relay"): return false
	return check(player.input_enabled and player.is_on_floor() and not paused
		and absf(player.global_position.z - 12.0) < 0.55 and active.get("mission_id") == SIDE and not _sortie_id.is_empty()
		and mission.get("side_contract") and _no_main_wave(),
		"on ground with side contract active; main defense is not running")

func _no_main_wave() -> bool:
	return int(mission.defense.wave) == 0 and mission.get("_actors").is_empty()

func _pending_signal(events: Array, label: String) -> bool:
	var p := snapshot()
	var active: Dictionary = p.get("active", {})
	return check(active.get("mission_id") == SIDE and active.get("id") == _sortie_id
		and active.get("interactions", []) == events and not active.get("extraction_confirmed", false)
		and not mission.get("completed") and p.get("receipts", {}).size() == _start_receipts
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == _start_reward
		and int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0)) == _start_gear and _no_main_wave(), label,
		{"active": active, "extraction": mission.get("extraction"), "step": mission.get_ui_state().get("step"),
		"reward": p.get("stash", {}).get(ARCHIVE, 0)})

func _fire_at_jammer(jammer: Node3D) -> bool:
	var firearm: Node3D = mission.firearm
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	var old_hits: int = int(firearm.get_state().hits)
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 12:
		for i in 15:
			var aim := (jammer.global_position + Vector3.UP * 0.76 - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await ticks()
		_mouse_edge(MOUSE_BUTTON_LEFT, true)
		await ticks(5)
		_mouse_edge(MOUSE_BUTTON_LEFT, false)
		await ticks(11)
		if jammer.is_disabled() or paused: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	return check(not paused and jammer.is_disabled() and jammer.accepted_hits > 0
		and int(firearm.get_state().hits) > old_hits and firearm.last_hit.get("collider") == jammer,
		"ordinary LMB hit the live distinct jammer through the production firearm rays",
		{"player": str(player.global_position), "jammer": str(jammer.global_position), "hits_before": old_hits,
		"hits_after": firearm.get_state().hits, "jammer_hits": jammer.accepted_hits, "hp": mission.get_player_stats().get("health")})

func _run_sample(test_negative: bool) -> bool:
	if test_negative:
		# Do not touch the actual sampler. The original north exit must not
		# settle the optional contract merely because the same map is open.
		for point in [Vector3(0, 0, 5), Vector3(0, 0, -6), EXIT]:
			if not await _grounded(point, "north exit before optional objective"): return false
		await ticks(190)
		if not _pending_signal([], "standing in north exit before the scan cannot extract or award"): return false
		for point in [Vector3(0, 0, -6), Vector3(0, 0, 6)]:
			if not await _grounded(point, "return south for rifle and scanner"): return false
	if not await _arm() or not await _grounded(RELAY, "ridge signal scanner"): return false
	var jammer: Node3D = mission.get("side_jammer")
	if not check(is_instance_valid(jammer) and not jammer.is_disabled()
		and absf(jammer.global_position.x - 6.0) < 0.75 and absf(jammer.global_position.z - 3.0) < 0.75,
		"stationary distinct jammer is live at actual side scene position"): return false
	if test_negative:
		# Probe real controls before disabling the objective blocker.
		if not check(not mission.get_ui_state().get("interaction_ready"),
			"live jammer blocks the physical scanner prompt"): return false
		push_key(KEY_E, true)
		await ticks(114)
		push_key(KEY_E, false)
		await ticks(8)
		if not _pending_signal([], "long E against a live jammer creates no interaction or stash payout"): return false
		var hp := int(mission.get_player_stats().get("health", 0))
		if not check(jammer.landed_pulses > 0 and hp > 0 and hp < _spawn_health,
			"live jammer uses its distinct pulse to reduce actual player health",
			{"landed_pulses": jammer.landed_pulses, "initial_hp": _spawn_health, "hp": hp}): return false
		if not await _grounded(RELAY, "scanner ring before engaging the jammer"): return false
	if not await _fire_at_jammer(jammer) or not await _grounded(RELAY, "return to scanner after jammer shutdown"): return false
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_signal_sample": Vector2.ZERO},
		"ridge_signal_sample", "ordinary jammer shutdown replaces marker with sample"): return false
	if not _pending_signal([DISABLED], "disabled emitter alone does not grant the sample or payout"): return false
	if not check(mission.get_ui_state().get("interaction_id") == SAMPLED and mission.get_ui_state().get("interaction_ready"),
		"actual scanner becomes available after jammer shutdown"):
		return false
	if not visual_dir.is_empty():
		var rig: CameraRig = player.get_node("CameraRig")
		var camera := rig.get_camera()
		var point := Vector3(0, 0.7, 0)
		for i in 30:
			var aim := (point - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await ticks()
		if not await _capture("01-signal-cache.png"): return false
	if test_negative:
		await tap_key(KEY_E)
		if not _pending_signal([DISABLED], "short E does not commit the scan"): return false
	push_key(KEY_E, true)
	await ticks(134)
	push_key(KEY_E, false)
	await ticks(8)
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"extraction": Vector2(0, -13)},
		"extraction", "real sampled signal replaces sample with north exit"): return false
	return _pending_signal([DISABLED, SAMPLED], "held E records a real signal sample and still no payout before exit")

func _run_exit() -> bool:
	for point in [Vector3(0, 0, -7), EXIT]:
		if not await _grounded(point, "north optional contract exit approach"): return false
	await ticks(40)
	var fraction := float(mission.get("extraction"))
	if not check(not paused and fraction > 0.08 and fraction < 0.95,
		"optional extraction begins a dwell, not an immediate settlement", {"dwell": fraction}): return false
	for i in 240:
		if paused: break
		await ticks()
	return check(paused and bool(mission.get("completed")), "real presence at the north exit completes optional extraction")

func _receipt(outcome: String, amount: int, gear_delta := 0) -> bool:
	var p := snapshot()
	var row: Dictionary = p.get("receipts", {}).get(_sortie_id, {})
	var rewards: Dictionary = row.get("rewards", {})
	return check(_base_m6(p) and row.get("mission_id") == SIDE and row.get("outcome") == outcome
		and p.get("receipts", {}).size() == _start_receipts + 1 and p.get("active", {}).is_empty()
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == _start_reward + amount
		and int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0)) == _start_gear + gear_delta
		and rewards.size() == int(amount > 0) + int(gear_delta > 0)
		and (int(rewards.get(ARCHIVE, 0)) == amount if amount > 0 else not rewards.has(ARCHIVE))
		and (int(rewards.get(RECOVERED_GEAR_KEY, 0)) == gear_delta if gear_delta > 0 else not rewards.has(RECOVERED_GEAR_KEY)),
		"side receipt preserves M1–M6, archive " + str(amount) + " and gear " + str(gear_delta) + " on " + outcome, {"receipt": row, "stash": p.get("stash")})

func _enemy_signal_failure() -> bool:
	if not await _grounded(RELAY, "scanner inside the live jammer reach"): return false
	var jammer: Node3D = mission.get("side_jammer")
	if not check(is_instance_valid(jammer) and not jammer.is_disabled(), "live jammer begins failure route"): return false
	for i in 3500:
		if paused: break
		await ticks()
	var hp := int(mission.get_player_stats().get("health", -1))
	if not check(paused and hp <= 0 and jammer.landed_pulses > 0, "actual jammer pulses can fail optional sortie without simulated damage",
		{"hp": hp, "landed_pulses": jammer.landed_pulses}): return false
	if not _receipt("failed", 0): return false
	if not await return_after_settlement() or not await _deploy_signal(): return false
	var fresh: Node3D = mission.get("side_jammer")
	return check(is_instance_valid(fresh) and not fresh.is_disabled() and fresh.landed_pulses == 0,
		"ordinary retry loaded a fresh jammer and no optional waves") \
		and _pending_signal([], "actual retry has no carried objective or payout")

func _read_signal() -> void:
	var p := snapshot()
	var positive := 0
	for row: Dictionary in p.get("receipts", {}).values():
		if row.get("mission_id") == SIDE and row.get("outcome") == "extracted" and int(row.get("rewards", {}).get(ARCHIVE, 0)) == 1:
			positive += 1
	check(_base_m6(p) and SIDE in p.get("completed_missions", []) and p.get("active", {}).is_empty()
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == 1 and positive == 1,
		"fresh process reads exactly one side archive while preserving the six main clears", {"paid_receipts": positive, "stash": p.get("stash")})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key, false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"mode": mode, "steps": evidence, "failures": failures,
				"method": "normal menu/WASD/E/LMB and camera seam; authenticated roster, hold, exit and durable receipt"}, "  "))
			file.close()
	print("RIDGE_SIGNAL_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280, 720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"side capture has active renderer and output directory"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"locked":
			var p := snapshot()
			check(not _base_m6(p) and not SIDE in p.get("unlocked_missions", [])
				and not current_scene.entries.any(func(entry): return entry.get("mission_id", "") == SIDE),
				"without M6 settlement the optional contract is not selectable")
		"side":
			if await _deploy_signal() and await _run_sample(true) and await _run_exit() and _receipt("extracted", 1):
				if not await _capture("02-signal-settlement.png"): finish(); return
				await return_after_settlement()
		"replay":
			if await _deploy_signal() and await _run_sample(false) and await _run_exit() and _receipt("extracted", 0):
				await return_after_settlement()
		"failure":
			if await _deploy_signal(): await _enemy_signal_failure()
		"abandon":
			if await _deploy_signal() and await _run_sample(false) and await abandon(): _receipt("abandoned", 0)
		"read":
			_read_signal()
		_:
			check(false, "unknown optional ridge mode " + mode)
	finish()
