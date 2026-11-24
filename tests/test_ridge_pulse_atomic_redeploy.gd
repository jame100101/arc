extends "res://tests/test_durable_pulse.gd"
## Uses a legitimately earned isolated QA profile and blocks only its temp write.
const SAVE := "user://arc_campaign_v1.json"

func _pause_control(label: String) -> Button:
	for b in mission.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.is_queued_for_deletion() and b.text.contains(label): return b
	return null

func _disk_hashes() -> Array:
	return [FileAccess.get_sha256(SAVE), FileAccess.get_sha256(SAVE + ".bak")]

func _fresh_reissue() -> bool:
	if not await _issue_and_equip(): return false
	var rifle: Node3D = mission.get("firearm")
	var rig: CameraRig = player.get_node("CameraRig")
	var shots := int(rifle.shots_fired)
	for i in 24:
		var aim := (Vector3(-2.8,1.2,16.7)-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI),-0.30,0.30),
			clampf(asin(aim.y)-rig.pitch,-0.22,0.22))
		await ticks()
	_mouse_edge(MOUSE_BUTTON_LEFT,true)
	await ticks(90)
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	await ticks(12)
	if not check(rifle.shots_fired == shots + 1 and rifle.hud_snapshot().ammo == 4 and rifle.hud_snapshot().reserve == 15,
		"real charged shot spends one cell before replacement"): return false
	var prior := snapshot()
	var old_id: String = prior.active.id
	var hashes := _disk_hashes()
	var blocked := ProjectSettings.globalize_path(SAVE + ".tmp")
	await tap_key(KEY_ESCAPE)
	var restart := _pause_control("重新部署")
	if not check(paused and restart != null and not FileAccess.file_exists(blocked) and not DirAccess.dir_exists_absolute(blocked),
		"reject-existing guard for isolated obstruction and actual pause control"): return false
	if not check(DirAccess.make_dir_absolute(blocked) == OK, "isolated temporary path obstructed"): return false
	var clicked := await click(restart)
	var removed := DirAccess.remove_absolute(blocked)
	var hud := mission.get_node("HUD")
	if not check(clicked and removed == OK and campaign.get("last_error") == ERR_CANT_CREATE and paused
		and hud.get("_redeploy_error") and hud.get("_menu") == "pause" and snapshot() == prior and _disk_hashes() == hashes,
		"actual failed Redeploy retains live ID and both save files", {"error": campaign.get("last_error")}): return false
	if not check(await click(_pause_control("返回行动")) and not paused and player.input_enabled
		and snapshot() == prior and rifle.equipped_item_id() == PULSE and rifle.hud_snapshot().ammo == 4
		and rifle.hud_snapshot().reserve == 15 and pulse_rows().size() == 1 and count_entitlement() == 1,
		"actual Resume retains the equipped Pulse and 4/15 ammo"): return false
	await tap_key(KEY_ESCAPE)
	if not check(paused and await click(_pause_control("重新部署")), "real Redeploy retried after clearing obstruction"): return false
	await ticks(32)
	var now := snapshot()
	var receipt: Dictionary = now.get("receipts", {}).get(old_id, {})
	var active: Dictionary = now.get("active", {})
	if not check(not paused and player.input_enabled and active.get("id", "") != old_id
		and active.get("mission_id") == SIDE and active.get("ridge_loadout") == PULSE and active.get("interactions", []).is_empty()
		and int(now.get("generation")) == int(prior.get("generation")) + 1 and now.get("stash") == prior.get("stash")
		and now.get("receipts", {}).size() == prior.get("receipts", {}).size() + 1 and receipt.get("outcome") == "abandoned"
		and receipt.get("rewards", {}).is_empty(), "retry atomically replaces old live sortie and records one unpaid receipt"): return false
	for id in prior.get("receipts", {}):
		if not check(now.receipts.get(id) == prior.receipts.get(id), "existing receipt unchanged: " + id): return false
	return await _issue_and_equip()
