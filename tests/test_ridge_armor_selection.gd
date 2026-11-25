extends "res://tests/test_ridge_input.gd"
## Start from five ordinary earned clears in an isolated profile. Actual GUI
## clicks and input, no test calls to armor equip, removal or selection.
const PROFILE := "user://arc_campaign_v1.json"

func run() -> void:
	root.size = Vector2i(1280, 720)
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary front menu loads"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if await _deploy(): await armor_from_field()
	finish()

func armor_from_field() -> void:
	var initial := snapshot()
	var save_hash := FileAccess.get_sha256(PROFILE)
	var backup_hash := FileAccess.get_sha256(PROFILE + ".bak")
	var armor: Node = mission.armor
	if not await _grounded(Vector3(2.8, 0, 11.2), "authored south chest armor"): return
	if not check(mission.get_ui_state().get("interaction_kind") == "armor"
		and mission.get_ui_state().get("interaction_ready"), "actual pickup prompt offers chest armor",
		{"target":mission.get_ui_state().get("interaction_id")}): return
	await tap_key(KEY_E)
	if not check(armor.get_state().slots.chest.equipped and armor.get_state().slots.chest.durability == 180,
		"single E uses the real armor equip path"): return
	await tap_key(KEY_TAB)
	var bag: Control = mission.get_node("HUD/WenrexaInventory")
	if not check(paused and bag.visible and bag.selected_armor_slot == "chest" and not bag.armor_drop.disabled,
		"actual Tab opens the worn armor slot"): return
	if not check(await click(bag.armor_slots.get("helmet")), "click the empty helmet slot while paused"): return
	await frames(8)
	var selected: String = bag.selected_armor_slot
	check(selected == "helmet" and bag.armor_drop.disabled
		and bag.armor_drop.text.contains("空槽") and bag.selected_info.text.contains("头盔")
		and armor.selected_slot == selected and armor.get_state().slots.chest.equipped,
		"empty helmet stays selected and cannot invoke drop on the unrelated worn chest",
		{"bag_slot":selected, "armor_slot":armor.selected_slot, "drop_text":bag.armor_drop.text,
			"drop_enabled":not bag.armor_drop.disabled,"detail":bag.selected_info.text})
	if not check(await click(bag.armor_slots.get("chest")), "click the worn chest slot explicitly"): return
	await frames(8)
	if not check(bag.selected_armor_slot == "chest" and not bag.armor_drop.disabled and await click(bag.armor_drop),
		"the actual chest drop is still available when chosen"): return
	await ticks(5)
	var drops: Array = armor.targets.filter(func(item: Dictionary) -> bool: return not item.respawns)
	if not check(not paused and not bag.visible and not armor.get_state().slots.chest.equipped
		and drops.size() == 1 and drops[0].slot == "chest" and drops[0].durability == 180,
		"real drop resumes play and leaves just one normal recoverable chest item"): return
	await tap_key(KEY_E)
	check(armor.get_state().slots.chest.equipped and armor.get_state().slots.chest.durability == 180
		and armor.targets.all(func(item: Dictionary) -> bool: return item.respawns),
		"fresh E recovers exactly the dropped chest, with its original durability",
		{"target":mission.get_ui_state().get("interaction_id")})
	check(initial == snapshot() and save_hash == FileAccess.get_sha256(PROFILE)
		and backup_hash == FileAccess.get_sha256(PROFILE + ".bak"),
		"field armor select, remove and recover do not write the campaign profile",
		{"primary":save_hash,"backup":backup_hash})
