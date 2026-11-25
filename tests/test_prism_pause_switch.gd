extends "res://tests/test_prism_route.gd"
## Real inventory switch, interrupted by the existing pause/settings UI.

var pause_probe_done := false

func _wait_equipped(id: String) -> bool:
	if id == PULSE and not pause_probe_done:
		pause_probe_done = true
		if not await _pause_during_switch(): return false
	return await super._wait_equipped(id)

func _pause_during_switch() -> bool:
	var prior := snapshot()
	var save_path := "user://arc_campaign_v1.json"
	var digest := FileAccess.get_sha256(save_path)
	var rounds := _live()
	var serial := int(gun.shot_serial)
	if not check(gun.holstering and gun.pending_equipment == PULSE and gun.equipped_item_id() == ORIGINAL
		and rounds.display.kind == ORIGINAL, "backpack has queued Pulse while original remains authoritative"): return false
	await tap_key(KEY_ESCAPE)
	if not check(paused and ui.get("_menu") == "pause" and gun.holstering,
		"actual Escape opens Pause before the switch completes"): return false
	var progress := float(gun.holster_time)
	var invert: CheckBox
	for control in ui.get("_settings_controls"):
		if control is CheckBox and not control.is_queued_for_deletion() and control.text.contains("INVERT Y"):
			invert = control
			break
	if not check(is_instance_valid(invert) and invert.is_visible_in_tree(), "existing invert setting visible"): return false
	var original := invert.button_pressed
	var rig: CameraRig = player.get_node("CameraRig")
	if not check(await click(invert) and invert.button_pressed != original and rig.invert_y != original
		and await click(invert) and invert.button_pressed == original and rig.invert_y == original, "actual setting toggles twice and returns to its prior value"): return false
	await frames(88)
	var pending := _live()
	if not check(paused and gun.holstering and gun.pending_equipment == PULSE
		and is_equal_approx(float(gun.holster_time), progress) and int(gun.shot_serial) == serial
		and pending.display.kind == ORIGINAL and pending.ammo == rounds.ammo and pending.reserve == rounds.reserve
		and snapshot() == prior and not digest.is_empty() and FileAccess.get_sha256(save_path) == digest, "pause holds weapon transition, ammo/HUD and campaign bytes"): return false
	_mouse_edge(MOUSE_BUTTON_LEFT, true)
	await frames(4)
	await tap_key(KEY_ESCAPE)
	if not check(not paused and player.input_enabled, "ordinary Escape resumes existing live action"):
		_mouse_edge(MOUSE_BUTTON_LEFT, false); return false
	for i in 200:
		if gun.equipped_item_id() == PULSE: break
		await ticks()
	await ticks(90)
	var landing := _live()
	var safe := check(gun.equipped_item_id() == PULSE and not gun.holstering and gun.pending_equipment.is_empty()
		and landing.display.kind == PULSE and landing.ammo == 5 and landing.reserve == 15
		and not landing.charging and int(gun.shot_serial) == serial and snapshot() == prior
		and FileAccess.get_sha256(save_path) == digest,
		"switch resolves once; shooting input held across pause grants no charge or discharge")
	_mouse_edge(MOUSE_BUTTON_LEFT, false)
	await ticks(12)
	return safe
