extends RefCounted
## Ordinary optional Ridge input; shared by standalone and full-campaign acceptance.
const SIDE := "ridge_signal_cache"
const ARCHIVE := "ridge_signal_archive"
const RECOVERED_GEAR_KEY := "pulse_projector"
const DISABLED := "ridge_jammer_disabled"
const SAMPLED := "ridge_signal_sampled"
const RIDGE := "res://scenes/maps/ridge_outpost.tscn"
const ID := "ridge_relay_defense"
const RELAY := Vector3(0, 0, 1.0)
const EXIT := Vector3(0, 0, -13)
const MinimapRouteProbe = preload("res://tests/minimap_route_probe.gd")

static func _deploy_signal(t: Variant, carry_recovered := false) -> bool:
	var p: Dictionary = t.snapshot()
	t._start_receipts = p.get("receipts", {}).size()
	t._start_reward = int(p.get("stash", {}).get(ARCHIVE, 0))
	t._start_gear = int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0))
	if not t.check(t._base_m6(p) and SIDE in p.get("unlocked_missions", []) and p.get("active", {}).is_empty(),
		"earned M6 predecessor and normal menu unlock the separate optional contract"): return false
	var menu: Variant = t.current_scene
	if not t.check(await t.click(t.get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign carousel starts at relay"): return false
	for target in ["pine_survey", "depot_dispatch", "floodway_transit", ID, SIDE]:
		if not t.check(await t.click(t.get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual carousel Next selects " + target): return false
	if carry_recovered:
		var choice: Button = t.get_button_named("RidgeLoadoutChoice")
		if not t.check(choice != null and choice.text.contains("基础") and await t.click(choice)
				and choice.text.contains("携带"), "actual menu loadout button explicitly chooses recovered pulse"): return false
	if not t.check(await t.click(menu.start_button) and await t.wait_scene(RIDGE), "ordinary Start opens shared ridge geometry"): return false
	t.mission = t.current_scene
	t.player = t.mission.get_node("Player")
	await t.ticks(12)
	var active: Dictionary = t.snapshot().get("active", {})
	t._sortie_id = str(active.get("id", ""))
	if not t.check(active.get("ridge_loadout", "") == (RECOVERED_GEAR_KEY if carry_recovered else "basic"),
			"active sortie carries exact committed menu choice"): return false
	t._spawn_health = int(t.mission.get_player_stats().get("health", 0))
	if not t._accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_jammer": Vector2(6, 3)},
		"ridge_jammer", "optional spawn shows actual jammer only, never main relay"): return false
	return t.check(t.player.input_enabled and t.player.is_on_floor() and not t.paused
		and absf(t.player.global_position.z - 12.0) < 0.55 and active.get("mission_id") == SIDE and not t._sortie_id.is_empty()
		and t.mission.get("side_contract") and _no_main_wave(t),
		"on ground with side contract active; main defense is not running")


static func _no_main_wave(t: Variant) -> bool:
	return int(t.mission.defense.wave) == 0 and t.mission.get("_actors").is_empty()


static func _pending_signal(t: Variant, events: Array, label: String) -> bool:
	var p: Dictionary = t.snapshot()
	var active: Dictionary = p.get("active", {})
	return t.check(active.get("mission_id") == SIDE and active.get("id") == t._sortie_id
		and active.get("interactions", []) == events and not active.get("extraction_confirmed", false)
		and not t.mission.get("completed") and p.get("receipts", {}).size() == t._start_receipts
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == t._start_reward
		and int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0)) == t._start_gear and _no_main_wave(t), label,
		{"active": active, "extraction": t.mission.get("extraction"), "step": t.mission.get_ui_state().get("step"),
		"reward": p.get("stash", {}).get(ARCHIVE, 0)})


static func _fire_at_jammer(t: Variant, jammer: Node3D) -> bool:
	var firearm: Node3D = t.mission.firearm
	var rig: CameraRig = t.player.get_node("CameraRig")
	var camera := rig.get_camera()
	var old_hits: int = int(firearm.get_state().hits)
	var old_jammer_hits: int = jammer.accepted_hits
	var was_live: bool = not jammer.is_disabled()
	t._mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 12:
		for i in 15:
			var aim := (jammer.global_position + Vector3.UP * 0.76 - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await t.ticks()
		t._mouse_edge(MOUSE_BUTTON_LEFT, true)
		await t.ticks(5)
		t._mouse_edge(MOUSE_BUTTON_LEFT, false)
		await t.ticks(11)
		if jammer.is_disabled() or t.paused: break
	t._mouse_edge(MOUSE_BUTTON_RIGHT, false)
	# The last ray can miss after the actual disabling hit in the same burst.
	# Require the live target's own accepted hits to account for every game hit.
	var registered_hits := int(firearm.get_state().hits) - old_hits
	var target_hits := int(jammer.accepted_hits) - old_jammer_hits
	return t.check(was_live and not t.paused and jammer.is_disabled() and target_hits > 0
		and registered_hits == target_hits,
		"ordinary LMB hit the live distinct jammer through the production firearm rays",
		{"player": str(t.player.global_position), "jammer": str(jammer.global_position), "hits_before": old_hits,
		"hits_after": firearm.get_state().hits, "jammer_hits": jammer.accepted_hits, "target_hit_delta":target_hits, "final_ray_still_on_target":firearm.last_hit.get("collider")==jammer, "hp": t.mission.get_player_stats().get("health")})


static func _run_sample(t: Variant, test_negative: bool) -> bool:
	if test_negative:
		# Do not touch the actual sampler. The original north exit must not
		# settle the optional contract merely because the same map is open.
		for point in [Vector3(0, 0, 5), Vector3(0, 0, -6), EXIT]:
			if not await t._grounded(point, "north exit before optional objective"): return false
		await t.ticks(190)
		if not _pending_signal(t, [], "standing in north exit before the scan cannot extract or award"): return false
		for point in [Vector3(0, 0, -6), Vector3(0, 0, 6)]:
			if not await t._grounded(point, "return south for rifle and scanner"): return false
	if not await t._arm() or not await t._grounded(RELAY, "ridge signal scanner"): return false
	var jammer: Node3D = t.mission.get("side_jammer")
	if not t.check(is_instance_valid(jammer) and not jammer.is_disabled()
		and absf(jammer.global_position.x - 6.0) < 0.75 and absf(jammer.global_position.z - 3.0) < 0.75,
		"stationary distinct jammer is live at actual side scene position"): return false
	if test_negative:
		# Probe real controls before disabling the objective blocker.
		if not t.check(not t.mission.get_ui_state().get("interaction_ready"),
			"live jammer blocks the physical scanner prompt"): return false
		t.push_key(KEY_E, true)
		await t.ticks(114)
		t.push_key(KEY_E, false)
		await t.ticks(8)
		if not _pending_signal(t, [], "long E against a live jammer creates no interaction or stash payout"): return false
		var hp := int(t.mission.get_player_stats().get("health", 0))
		if not t.check(jammer.landed_pulses > 0 and hp > 0 and hp < t._spawn_health,
			"live jammer uses its distinct pulse to reduce actual player health",
			{"landed_pulses": jammer.landed_pulses, "initial_hp": t._spawn_health, "hp": hp}): return false
		if not await t._grounded(RELAY, "scanner ring before engaging the jammer"): return false
	if not await _fire_at_jammer(t, jammer) or not await t._grounded(RELAY, "return to scanner after jammer shutdown"): return false
	if not t._accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_signal_sample": Vector2.ZERO},
		"ridge_signal_sample", "ordinary jammer shutdown replaces marker with sample"): return false
	if not _pending_signal(t, [DISABLED], "disabled emitter alone does not grant the sample or payout"): return false
	if not t.check(t.mission.get_ui_state().get("interaction_id") == SAMPLED and t.mission.get_ui_state().get("interaction_ready"),
		"actual scanner becomes available after jammer shutdown"):
		return false
	if not t.visual_dir.is_empty():
		var rig: CameraRig = t.player.get_node("CameraRig")
		var camera := rig.get_camera()
		var point := Vector3(0, 0.7, 0)
		for i in 30:
			var aim := (point - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await t.ticks()
		if not await t._capture("01-signal-cache.png"): return false
	if test_negative:
		await t.tap_key(KEY_E)
		if not _pending_signal(t, [DISABLED], "short E does not commit the scan"): return false
	t.push_key(KEY_E, true)
	await t.ticks(134)
	t.push_key(KEY_E, false)
	await t.ticks(8)
	if not t._accept_minimap(MinimapRouteProbe.RIDGE, {"extraction": Vector2(0, -13)},
		"extraction", "real sampled signal replaces sample with north exit"): return false
	return _pending_signal(t, [DISABLED, SAMPLED], "held E records a real signal sample and still no payout before exit")


static func _run_exit(t: Variant) -> bool:
	for point in [Vector3(0, 0, -7), EXIT]:
		if not await t._grounded(point, "north optional contract exit approach"): return false
	await t.ticks(40)
	var fraction := float(t.mission.get("extraction"))
	if not t.check(not t.paused and fraction > 0.08 and fraction < 0.95,
		"optional extraction begins a dwell, not an immediate settlement", {"dwell": fraction}): return false
	for i in 240:
		if t.paused: break
		await t.ticks()
	return t.check(t.paused and bool(t.mission.get("completed")), "real presence at the north exit completes optional extraction")


static func _receipt(t: Variant, outcome: String, amount: int, gear_delta := 0) -> bool:
	var p: Dictionary = t.snapshot()
	var row: Dictionary = p.get("receipts", {}).get(t._sortie_id, {})
	var rewards: Dictionary = row.get("rewards", {})
	return t.check(t._base_m6(p) and row.get("mission_id") == SIDE and row.get("outcome") == outcome
		and p.get("receipts", {}).size() == t._start_receipts + 1 and p.get("active", {}).is_empty()
		and int(p.get("stash", {}).get(ARCHIVE, 0)) == t._start_reward + amount
		and int(p.get("stash", {}).get(RECOVERED_GEAR_KEY, 0)) == t._start_gear + gear_delta
		and rewards.size() == int(amount > 0) + int(gear_delta > 0)
		and (int(rewards.get(ARCHIVE, 0)) == amount if amount > 0 else not rewards.has(ARCHIVE))
		and (int(rewards.get(RECOVERED_GEAR_KEY, 0)) == gear_delta if gear_delta > 0 else not rewards.has(RECOVERED_GEAR_KEY)),
		"side receipt preserves M1–M6, archive " + str(amount) + " and gear " + str(gear_delta) + " on " + outcome, {"receipt": row, "stash": p.get("stash")})

