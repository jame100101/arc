extends "res://tests/test_floodway_input.gd"
## Pick up armor normally at the end of dry and observe the existing HUD row.
func _walk_clean(kind: String) -> bool:
	if not check(kind == "east", "use east mode for the toast overlap test"): return false
	if not await _grounded(2.8, 12.1, "near the south-bank armor"): return false
	if not await _wait_phase("dry", 4.55): return false
	for tick in 300:
		if _remaining() <= 0.48: break
		await ticks()
	var pre: Dictionary = mission.get_ui_state()
	var expects_priority := "--expect-legacy" not in OS.get_cmdline_user_args()
	var item_id := str(pre.get("interaction_id",""))
	if not check(_phase() == "dry" and item_id.begins_with("armor_") and pre.get("interaction_ready",false),
		"the actual armor prompt is ready late in dry", {"item": item_id, "dry_left": _remaining()}): return false
	var ids: Array[String] = []
	mission.interaction_committed.connect(func(id: String): ids.append(id))
	push_key(KEY_E,true)
	await ticks(2)
	push_key(KEY_E,false)
	await ticks(4)
	var hud := mission.get_node("HUD")
	if not check(ids == [item_id] and float(hud.get("_toast_remaining")) > 2.5, "normal E equips once and starts the transient toast",
		{"toast": hud.get("_toast"),"time": hud.get("_toast_remaining"),"events":ids}): return false
	if not await _capture("dry-pickup.png"): return false
	if not await _wait_phase("rising", 1.6): return false
	var rising: Dictionary = mission.get_ui_state()
	if not check(str(rising.get("objective_detail")) == "东桥水位上涨，不要进入"
		and float(hud.get("_toast_remaining")) > 1.9
		and bool(rising.get("objective_detail_priority", false)) == expects_priority,
		"natural rising overlaps existing actionable detail and real armor toast",
		{"detail": rising.get("objective_detail"),"toast": hud.get("_toast"),"remaining": _remaining(),"toast_left":hud.get("_toast_remaining")}): return false
	if not await _capture("rising-overlap.png"): return false
	for tick in 180:
		if _phase() == "wet": break
		await ticks()
	if not check(_phase() == "wet" and _stage() == 0 and ids == [item_id]
		and not bool(mission.get_ui_state().get("objective_detail_priority", false))
		and int(snapshot().get("receipts",{}).size()) == 4,
		"warning does not affect armor, route or receipts"): return false
	if not await _capture("high-flow.png"): return false
	# Intentionally stop before completing a sortie; this is a HUD-only probe.
	return false
