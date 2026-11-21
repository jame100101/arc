extends "res://tests/test_floodway_input.gd"
## Ordinary M5 west route, followed by the actual settlement and menu.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opened"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if not await _deploy(): finish(); return
	if not check(campaign.settlement_successor(mission).is_empty(), "active M5 has no route hint before settlement"): finish(); return
	if not await _walk_clean("west") or not _settlement("actual M5 clear before hint"): finish(); return
	await frames(2)
	var hud: Node = mission.get_node("HUD")
	var text: String = hud.get("_settlement_footer")
	if not check(text == "下一项已解锁：山脊中继站 · 守线" and campaign.settlement_successor(mission) == "ridge_relay_defense",
			"actual existing M5 debrief footer names the committed main successor", {"text": text}): finish(); return
	if not await return_after_settlement(): finish(); return
	check(current_scene.entries[current_scene.selected].get("id", "") == "training"
		and current_scene.entries.any(func(entry): return entry.get("mission_id", "") == "ridge_relay_defense")
		and snapshot().get("active", {}).is_empty(), "unchanged training-default menu, real successor available, no auto-launch")
	finish()
