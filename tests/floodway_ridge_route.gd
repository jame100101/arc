extends RefCounted
## Normal Floodway and Ridge routes shared by focused and full-campaign tests.
const FLOODWAY := "res://scenes/maps/floodway.tscn"
const FLOODWAY_ID := "floodway_transit"
const EARLIER := ["pine_recovery", "pine_relay", "pine_survey", "depot_dispatch"]
const EARLIER_REWARDS := ["pine_recovery_token", "relay_record", "survey_report", "depot_manifest"]
const EVENT := "floodway_crossed"
const REWARD := "floodway_report"
const VIEW := Vector2i(1280, 800)
const EAST_X := 5.5
const WEST_X := -13.0
const SPAWN_Z := 12.0
const FAR_BANK := -11.0
const EXIT := Vector3(0, 0, -13)
const MinimapRouteProbe = preload("res://tests/minimap_route_probe.gd")

static func _accept_minimap(t: Variant, bounds: Rect2, expected: Dictionary, chosen: String, label: String) -> bool:
	var result := MinimapRouteProbe.actor_map(t.mission, t.player, bounds, expected, chosen)
	return t.check(result.ok, "live minimap " + label, result)


static func _accept_crossing_map(t: Variant, east_z: float, west_z: float, chosen: String, label: String) -> bool:
	return _accept_minimap(t, MinimapRouteProbe.FLOOD, {"east_crossing": Vector2(5.5, east_z),
		"west_crossing": Vector2(-13.0, west_z)}, chosen, label)


static func _accept_route_target(t: Variant, x: float, z: float, expected_label: String, label: String) -> bool:
	var state: Dictionary = t.mission.get_ui_state()
	var point: Vector3 = state.get("target_world", Vector3.ZERO)
	return t.check(state.get("target_visible", false) and state.get("interaction_id", "") == ""
		and Vector2(point.x, point.z).is_equal_approx(Vector2(x,z)) and state.get("target_label", "") == expected_label,
		label, {"position":str(point), "label":state.get("target_label"), "phase":_phase(t)})


static func _earlier(t: Variant, profile: Dictionary) -> bool:
	for id in EARLIER:
		if not id in profile.get("completed_missions", []): return false
	for reward in EARLIER_REWARDS:
		if int(profile.get("stash", {}).get(reward, 0)) != 1: return false
	return true


static func _deploy(t: Variant) -> bool:
	var profile: Dictionary = t.snapshot()
	if not t.check(_earlier(t, profile) and FLOODWAY_ID in profile.get("unlocked_missions", [])
		and not FLOODWAY_ID in profile.get("completed_missions", [])
		and profile.get("receipts", {}).size() == 4 and profile.get("active", {}).is_empty()
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		"actual four predecessor clears unlock floodway without paying it"): return false
	var menu: Variant = t.current_scene
	if not t.check(await t.click(t.get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign row selects relay"): return false
	var next: Button = t.get_button_named("MissionNext")
	for target in ["pine_survey", "depot_dispatch", FLOODWAY_ID]:
		if not t.check(await t.click(next) and menu.entries[menu.selected].get("mission_id", "") == target,
			"actual Next selects " + target): return false
	if not t.check(await t.click(menu.start_button) and await t.wait_scene(FLOODWAY),
		"real Start opens the distinct floodway scene"): return false
	t.mission = t.current_scene
	t.player = t.mission.get_node("Player")
	await t.ticks(12)
	if not _accept_crossing_map(t, 5.3, 4.7, "west_crossing", "spawn has both entries, no clipped exit"): return false
	return t.check(_at_spawn(t) and str(t.snapshot().get("active", {}).get("mission_id", "")) == FLOODWAY_ID,
		"campaign binds to the actual grounded floodway scene", {"spawn": str(t.player.global_position)})


static func _at_spawn(t: Variant) -> bool:
	return t.player.input_enabled and not t.paused and t.player.is_on_floor() 		and absf(t.player.global_position.x) < 0.45 and absf(t.player.global_position.z - SPAWN_Z) < 0.55


static func _phase(t: Variant) -> String:
	return str(t.mission.get("phase"))


static func _remaining(t: Variant) -> float:
	return float(t.mission.get("phase_remaining"))


static func _stage(t: Variant) -> int:
	return int(t.mission.get("route_stage"))


static func _wait_phase(t: Variant, wanted: String, remaining: float = 0.0) -> bool:
	for tick in 1020:
		if _phase(t) == wanted and _remaining(t) >= remaining:
			return t.check(true, "observed physical " + wanted + " phase without changing clock",
				{"remaining": _remaining(t), "elapsed_ticks": tick})
		await t.ticks()
	return t.check(false, "timed out waiting for actual " + wanted, {"current": _phase(t), "remaining": _remaining(t)})


static func _pending(t: Variant, events: Array, receipt_count: int, label: String) -> bool:
	var profile: Dictionary = t.snapshot()
	var active: Dictionary = profile.get("active", {})
	return t.check(active.get("mission_id") == FLOODWAY_ID and active.get("interactions", []) == events
		and not active.get("extraction_confirmed", false) and not bool(t.mission.get("completed"))
		and float(t.mission.get("extraction")) <= 0.001 and profile.get("receipts", {}).size() == receipt_count
		and int(profile.get("stash", {}).get(REWARD, 0)) == 0,
		label, {"active": active, "extraction": t.mission.get("extraction"), "stage": _stage(t), "phase": _phase(t)})


static func _grounded(t: Variant, x: float, z: float, label: String) -> bool:
	if not await t.move_to(Vector3(x, 0, z), label, 0.24): return false
	return t.check(t.player.is_on_floor(), "grounded at " + label, {"point": str(t.player.global_position)})


static func _walk_clean(t: Variant, kind: String) -> bool:
	var x := WEST_X if kind == "west" else EAST_X
	var near := 4.7 if kind == "west" else 5.3
	if not await _grounded(t, x, SPAWN_Z, kind + " south staging"): return false
	if kind == "east":
		# The staging armor legitimately owns the world prompt. Walk past it,
		# but stay south of the entry before observing the route locator.
		if not await _grounded(t, EAST_X, 9.0, "east approach clear of gear"): return false
		if not await _wait_phase(t, "rising", 0.65): return false
		if not t.check(_stage(t) == 0, "dry-start gate still closed to new east entrants once rising"): return false
		if not _accept_crossing_map(t, 5.3, 4.7, "west_crossing", "fresh rising phase highlights the accessible west entry"): return false
		if not _accept_route_target(t, WEST_X, 4.7, "西侧高桥 · 常开", "fresh rising phase world marker agrees with minimap"): return false
		if not await _wait_phase(t, "dry", 4.55): return false
		if not _accept_crossing_map(t, 5.3, 4.7, "east_crossing", "dry phase restores preferred east entry near player"): return false
		if not _accept_route_target(t, EAST_X, 5.3, "东侧低桥", "dry phase world marker preserves east entry"): return false
	for p in [near, 0.0, -near, FAR_BANK]:
		if not await _grounded(t, x, p, "%s crossing z=%0.1f" % [kind, p]): return false
		if kind == "west" and is_zero_approx(p):
			if not await _wait_phase(t, "wet", 0.85): return false
			if not t.check(_stage(t) == 2 and str(t.mission.get("route_kind")) == "west",
				"west route remains valid through actual flow", {"stage": _stage(t)}): return false
			if not _accept_crossing_map(t, 5.3, -4.7, "west_crossing", "west midway advances west marker only"): return false
	if not t.check(bool(t.mission.get("crossed")) and str(t.mission.get("route_kind")) == kind,
		"observed legitimate ordered crossing on " + kind,
		{"route": t.mission.get("route_kind"), "stage": _stage(t), "phase": _phase(t)}): return false
	if not _pending(t, [EVENT], 4, "crossing records exactly one event but not the reward"): return false
	await t.check_live_backpack("北岸出口内停留撤离", "M5 after real crossing")
	if not _accept_minimap(t, MinimapRouteProbe.FLOOD, {"extraction": Vector2(0, -13)},
		"extraction", "valid crossing exposes north exit only"): return false
	return await _finish_at_exit(t)


static func _finish_at_exit(t: Variant) -> bool:
	if not await _grounded(t, 0.0, FAR_BANK, "north approach"): return false
	if not await _grounded(t, EXIT.x, EXIT.z, "authorized actual north exit"): return false
	await t.ticks(55)
	var countdown := float(t.mission.get("extraction"))
	if not t.check(countdown > 0.1 and countdown < 0.95 and not t.paused,
		"physical exit starts a dwell, not instant settlement", {"fraction": countdown}): return false
	if t.mode == "grounded" and not await t.interrupt_exit_dwell_with_jump(1.75, 0.55): return false
	for i in 205:
		if t.paused: break
		await t.ticks()
	return t.check(t.paused and bool(t.mission.get("completed")),
		"ordinary dwell triggers true settlement", {"fraction": t.mission.get("extraction")})


static func _settlement(t: Variant, label: String) -> bool:
	var profile: Dictionary = t.snapshot()
	var receipts: Dictionary = profile.get("receipts", {})
	var found := 0
	for item: Dictionary in receipts.values():
		if item.get("mission_id") == FLOODWAY_ID and item.get("outcome") == "extracted" 			and item.get("rewards", {}).size() == 1 and int(item.get("rewards", {}).get(REWARD, 0)) == 1:
			found += 1
	return t.check(_earlier(t, profile) and found == 1 and receipts.size() == 5 and profile.get("active", {}).is_empty()
		and FLOODWAY_ID in profile.get("completed_missions", []) and int(profile.get("stash", {}).get(REWARD, 0)) == 1,
		label, {"extracted": found, "receipts": receipts.size(), "stash": profile.get("stash", {})})


static func _continue_to_ridge(t: Variant, committed: Dictionary) -> bool:
	var menu: Variant = t.current_scene
	var file := "user://arc_campaign_v1.json"
	var settled_hash := FileAccess.get_sha256(file)
	if not t.check(not settled_hash.is_empty() and t.snapshot() == committed,
		"ordinary Return preserves the just-committed profile"): return false
	if not t.check(await t.click(t.get_button_named("Map_campaign"))
		and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"actual campaign row opens on relay"): return false
	for id in ["pine_survey", "depot_dispatch", FLOODWAY_ID, "ridge_relay_defense"]:
		if not t.check(await t.click(t.get_button_named("MissionNext"))
			and menu.entries[menu.selected].get("mission_id", "") == id,
			"actual menu Next selects " + id): return false
	if not t.check(FileAccess.get_sha256(file) == settled_hash and t.snapshot() == committed,
		"browsing successors does not mutate the saved settlement"): return false
	if not t.check(await t.click(menu.start_button)
		and await t.wait_scene("res://scenes/maps/ridge_outpost.tscn"),
		"same process Start enters the actual Ridge scene"): return false
	var ridge_player: Variant = t.current_scene.get_node("Player") as CharacterBody3D
	await t.ticks(12)
	var opened: Dictionary = t.snapshot()
	var active: Dictionary = opened.get("active", {})
	var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	var next_id := "sortie-%d" % int(committed.get("next_sortie", -1))
	return t.check(t.root.get_node_or_null("ArcCampaign") == t.campaign and ridge_player.input_enabled
		and ridge_player.is_on_floor() and not t.paused and active.get("mission_id") == "ridge_relay_defense"
		and active.get("id") == next_id and not committed.get("receipts", {}).has(next_id)
		and int(opened.get("generation", -1)) > int(committed.get("generation", -1))
		and opened.get("receipts") == committed.get("receipts") and opened.get("stash") == committed.get("stash")
		and disk is Dictionary and disk.get("active", {}).get("id") == next_id
		and disk.get("receipts", {}).size() == 5 and FileAccess.get_sha256(file) != settled_hash,
		"same singleton starts a distinct M6 without erasing or duplicating the five earned receipts",
		{"active": active, "generation_before": committed.get("generation"), "generation_after": opened.get("generation"),
			"settled_sha256": settled_hash, "deployed_sha256": FileAccess.get_sha256(file)})


static func _ridge_state(t: Variant) -> Dictionary:
	var state: Dictionary = t.mission.get_ui_state()
	return {"wave": state.get("defense_wave", -1), "remaining": state.get("defense_remaining", -1),
		"seconds": state.get("defense_seconds", -1), "player": str(t.player.global_position)}


static func _clear_ridge(t: Variant, floodway_commit: Dictionary) -> bool:
	t.mission = t.current_scene
	t.player = t.mission.get_node("Player")
	if not await t.move_to(Vector3(-2.55, 0, 11.15), "Ridge rifle pickup", 0.24): return false
	if not t.check(t.player.is_on_floor() and t.mission.get_ui_state().get("interaction_id") == "rifle",
		"same-process M6 shows real pickup prompt"): return false
	await t.tap_key(KEY_E)
	if not t.check(t.mission.firearm.owns_rifle(), "ordinary E picked up the Ridge rifle"): return false
	await t.tap_key(KEY_5)
	if not t.check(t.mission.firearm.get_state().equipped, "ordinary 5 equipped the Ridge rifle"): return false
	if not await t.move_to(Vector3(0, 0, 1), "Ridge relay ring", 0.24): return false
	for index in [1, 2]:
		for i in 380:
			if t.paused or int(_ridge_state(t).wave) >= index: break
			await t.ticks()
		var actors: Array = t.mission.get("_actors").duplicate()
		var expected := 2 if index == 1 else 3
		if not t.check(not t.paused and int(_ridge_state(t).wave) == index and actors.size() == expected
			and int(_ridge_state(t).remaining) == expected, "same-process active Ridge wave %d" % index, _ridge_state(t)): return false
		for actor in actors:
			if not await preload("res://tests/ridge_combat_route.gd").fire_at(t, actor, func(): return _ridge_state(t)): return false
	for i in 1250:
		if bool(t.mission.get("defended")) or t.paused: break
		await t.ticks()
	var defense: Dictionary = t.snapshot()
	if not t.check(not t.paused and t.player.is_on_floor() and t.mission.get("defended")
		and float(_ridge_state(t).seconds) >= 17.99 and defense.get("receipts") == floodway_commit.get("receipts")
		and defense.get("stash") == floodway_commit.get("stash")
		and defense.get("active", {}).get("interactions", []) == ["ridge_defended"],
		"real two-wave defense finished but no early settlement or Ridge reward", _ridge_state(t)): return false
	for point in [Vector3(0,0,-7), Vector3(0,0,-13)]:
		if not await t.move_to(point, "Ridge north exit approach", 0.24): return false
	await t.ticks(48)
	var fraction: float = t.mission.get("extraction")
	if not t.check(t.player.is_on_floor() and not t.paused and fraction > 0.08 and fraction < 0.95,
		"north exit starts a grounded dwell, not immediate payout", {"dwell": fraction}): return false
	for i in 207:
		if t.paused: break
		await t.ticks()
	if not t.check(t.paused and t.mission.get("completed"), "actual Ridge exit settles the sixth mission"): return false
	var complete: Dictionary = t.snapshot()
	var receipts: Dictionary = complete.get("receipts", {})
	for id in floodway_commit.get("receipts", {}):
		if not t.check(receipts.get(id) == floodway_commit.get("receipts").get(id),
			"unchanged prior receipt " + id): return false
	if not _six_receipts(t): return false
	var saved_hash := FileAccess.get_sha256("user://arc_campaign_v1.json")
	if not await t.return_after_settlement(): return false
	return t.check(FileAccess.get_sha256("user://arc_campaign_v1.json") == saved_hash and t.snapshot() == complete
		and not saved_hash.is_empty(), "actual Return keeps both receipts and saved bytes", {"sha256": saved_hash})


static func _six_receipts(t: Variant) -> bool:
	var p: Dictionary = t.snapshot()
	var receipts: Dictionary = p.get("receipts", {})
	var ids := EARLIER + [FLOODWAY_ID, "ridge_relay_defense"]
	var rewards := EARLIER_REWARDS + [REWARD, "ridge_relay_record"]
	var unique := receipts.size() == ids.size()
	for i in ids.size():
		var id := "sortie-%d" % (i + 1)
		var row: Dictionary = receipts.get(id, {})
		unique = unique and row.get("id") == id and row.get("mission_id") == ids[i] \
			and row.get("outcome") == "extracted" and row.get("rewards", {}).size() == 1 and int(row.get("rewards", {}).get(rewards[i], 0)) == 1 \
			and int(p.get("stash", {}).get(rewards[i], 0)) == 1 and ids[i] in p.get("completed_missions", [])
	return t.check(unique and p.get("active", {}).is_empty()
		and "ridge_signal_cache" in p.get("unlocked_missions", []),
		"exactly six distinct extracted receipts, six unique rewards, no active sortie and optional unlocked",
		{"receipts": receipts.size(), "generation": p.get("generation"), "stash": p.get("stash")})

