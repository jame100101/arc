extends "res://tests/test_durable_pulse.gd"
## Normal optional Ridge pickup: no inventory fabrication or campaign advancement seam.
const SAVE := "user://arc_campaign_v1.json"

func _has_world_pulse(target: Dictionary) -> bool:
	return pulse_rows().is_empty() and not target.taken and target.visual.visible and target.body.collision_layer != 0

func pickup_live() -> bool:
	var target: Dictionary = physical_pulse_targets()[0]
	var before := snapshot()
	var primary := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE + ".bak")
	if not check(_has_world_pulse(target) and str(mission.get_ui_state().get("interaction_id")) != PULSE,
		"at spawn the authored Pulse exists beyond the current target"): return false
	push_key(KEY_E,true)
	await ticks(6)
	if not await _grounded(PULSE_POINT, "approach actual Pulse with E held"): return false
	if not check(_has_world_pulse(target) and mission.get_ui_state().get("interaction_id") == PULSE
		and mission.get_ui_state().get("interaction_ready") and snapshot() == before,
		"press started out of reach cannot acquire merely by entering range"): return false
	push_key(KEY_E,false)
	await ticks(6)

	push_key(KEY_SPACE,true)
	await ticks()
	push_key(KEY_SPACE,false)
	var distance: float = (player.global_position + Vector3.UP).distance_to(target.point)
	var airborne_state: Dictionary = mission.get_ui_state()
	if not check(not player.is_on_floor() and distance < mission.REACH
		and airborne_state.get("interaction_id") == PULSE and not airborne_state.get("interaction_ready"),
		"after ordinary Space the already-airborne player is near the same unavailable Pulse",
		{"distance":distance,"point":str(player.global_position),"prompt":airborne_state.get("interaction_id")}): return false
	push_key(KEY_E,true)
	await ticks()
	if not check(not player.is_on_floor() and _has_world_pulse(target) and snapshot() == before,
		"actual E while airborne leaves world item and inventory intact"): return false
	for i in 100:
		if player.is_on_floor(): break
		await ticks()
	await ticks(8)
	if not check(player.is_on_floor() and _has_world_pulse(target) and snapshot() == before
		and FileAccess.get_sha256(SAVE) == primary and FileAccess.get_sha256(SAVE + ".bak") == backup,
		"holding E through landing does not auto-collect or write either profile file"): return false
	push_key(KEY_E,false)
	await ticks(6)
	if not await super.pickup_live(): return false
	await tap_key(KEY_E)
	await ticks(10)
	return check(pulse_rows().size() == 1 and target.taken and not target.visual.visible
		and target.body.collision_layer == 0 and snapshot() == before
		and FileAccess.get_sha256(SAVE) == primary and FileAccess.get_sha256(SAVE+".bak") == backup,
		"fresh grounded pickup removes world target once; repeated E pays and collects nothing")

func run() -> void:
	if mode != "pickup-read":
		await super.run()
		return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opens same extracted profile"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign authority exists in fresh process"): finish(); return
	var p := snapshot()
	var awards := 0
	for row: Dictionary in p.get("receipts", {}).values():
		var reward: Dictionary = row.get("rewards", {})
		if row.get("mission_id") == SIDE and row.get("outcome") == "extracted" and int(reward.get(PULSE,0)) == 1 and int(reward.get(ARCHIVE,0)) == 1:
			awards += 1
	check(awards == 1 and count_entitlement() == 1 and p.get("receipts", {}).size() == 7
		and p.get("active", {}).is_empty() and _base_m6(p), "fresh menu reads one earned Pulse and archive across seven paid receipts")
	finish()
