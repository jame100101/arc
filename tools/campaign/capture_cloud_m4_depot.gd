extends "res://tests/test_depot_input.gd"
## Cloud evidence of the same earned campaign, through actual menu, motion and E edges.
var rendered := false
var adapter := ""
var trace: Array[Dictionary] = []
var counts: Dictionary = {}
var gate: Node3D
var baseline := {}

func markers() -> Array:
	return Array(mission.minimap_markers()).map(func(row): return row.id)

func capture_part(part: String, samples: int) -> void:
	for i in samples:
		await frames(2)
		var st: Dictionary = mission.get_ui_state()
		var hud := mission.get_node("HUD")
		var id := "%s-%03d" % [part, i]
		if rendered:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			check(img != null and img.get_size() == VIEW and img.save_png(output.get_base_dir().path_join(id + ".png")) == OK, "actual 1280x800 frame " + id)
		trace.append({"part":part, "i":i, "frame":Engine.get_process_frames(), "physics":Engine.get_physics_frames(),
			"progress":st.interaction_progress, "phase":str(hud.get("_interaction_phase")), "toast":str(hud.get("_toast")),
			"id":st.interaction_id, "ready":st.interaction_ready, "release":st.interaction_requires_release,
			"objective":st.objective_zh, "detail":st.objective_detail, "marker_ids":markers(),
			"exit":st.extraction, "gate_y":gate.global_position.y, "menu":str(hud.get("_menu"))})
	counts[part] = samples

func wait_progress(v: float) -> bool:
	for i in 110:
		var p := _progress()
		if p >= v: return check(p < 0.98, "hold reached sample threshold before commit", {"sample":p,"threshold":v})
		await frames()
	return check(false, "timed out waiting for real E hold", {"threshold":v})

func drive_checked() -> bool:
	var closed_y := gate.global_position.y
	if not await _check_gate_blocked(gate): return false
	if not await move_to(Vector3(0,0,6.25), "south transfer lane", 0.30): return false
	if not await move_to(POWER_APPROACH, "power control", 0.30) or not _prompt(POWER): return false
	push_key(KEY_E,true)
	if not await wait_progress(0.43): return false
	await capture_part("a-power-hold", 3)
	push_key(KEY_E,false)
	await capture_part("b-power-release", 5)
	if not check(is_zero_approx(_progress()) and is_equal_approx(gate.global_position.y,closed_y), "released partial hold keeps gate shut") or not _pending([], "nothing recorded on power cancel"): return false
	push_key(KEY_E,true)
	if not await wait_progress(0.92): return false
	await capture_part("c-gate-opens", 10)
	push_key(KEY_E,false)
	await ticks(65)
	if not _pending([POWER],"fresh press commits power only") or not check(gate.global_position.y - closed_y >= 3.2 and markers() == [SEND], "raised physical gate and next marker is dispatch"): return false
	if not await move_to(Vector3(0,0,6.25), "south lane",0.30): return false
	if not await move_to(Vector3(0,0,-3.75), "walk through raised physical gate",0.30): return false
	if not await move_to(EXIT,"north exit before dispatch",0.45): return false
	await ticks(205)
	if not _pending([POWER],"standing at exit before dispatch cannot pay or start dwell"): return false
	if not await move_to(Vector3(0,0,-3.75),"return lane",0.30): return false
	push_key(KEY_E,true)
	await ticks(3)
	if not await move_to(SEND_APPROACH,"dispatch while E already held",0.30) or not _prompt(SEND): return false
	await ticks(65)
	if not _pending([POWER],"held approach still has no dispatch record") or not check(mission.get_ui_state().interaction_requires_release and str(mission.get_node("HUD").get("_interaction_phase")) == "waiting_release","actual HUD requests release"): return false
	await capture_part("d-dispatch-release-cue",3)
	push_key(KEY_E,false)
	await ticks(6)
	push_key(KEY_E,true)
	if not await wait_progress(0.92): return false
	await capture_part("e-dispatch-submit",9)
	push_key(KEY_E,false)
	await ticks(5)
	if not _pending([POWER,SEND],"dispatch records second objective without early reward") or not check(markers() == ["extraction"],"marker now points to extraction"): return false
	if not await move_to(Vector3(0,0,-3.75),"exit approach lane",0.30): return false
	if not await move_to(EXIT,"authorized exit",0.45): return false
	for i in 200:
		if float(mission.get_ui_state().extraction) >= 0.88: break
		await frames()
	var dwell := float(mission.get_ui_state().extraction)
	if not check(dwell >= 0.88 and dwell < 1.0 and not paused and snapshot().get("receipts",{}).size() == 3, "exit dwell remains unpaid just before completion",{"dwell":dwell}): return false
	await capture_part("f-exit",12)
	return check(paused and mission.get_ui_state().completed and find_settlement_return() != null, "uninterrupted dwell opens real settlement")

func finish() -> void:
	for key: Key in keys.keys(): push_key(key,false)
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null: quit(2); return
	file.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,
		"profile":snapshot(),"steps":evidence,"failures":failures,"mode":mode}, "  "))
	file.close()
	print("ARC_M4_CAPTURE|", JSON.stringify(counts), "|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func check_archive() -> bool:
	var p := snapshot()
	var entries: Dictionary = p.get("receipts",{})
	return check(p.get("active",{}).is_empty() and entries.size()==4
		and entries.get("sortie-4",{}).get("rewards",{}).size()==1
		and int(entries.get("sortie-4",{}).get("rewards",{}).get(REWARD,0))==1
		and entries.get("sortie-4",{}).get("mission_id") == DEPOT_ID
		and entries.get("sortie-4",{}).get("outcome")=="extracted"
		and _same_earlier_rewards(p) and p.get("stash",{}).get(REWARD,0)==1
		and DEPOT_ID in p.get("completed_missions",[]) and "floodway_transit" in p.get("unlocked_missions",[])
		and not "floodway_transit" in p.get("completed_missions",[]), "exact new receipt: one manifest; previous three rewards retained; M5 unlocked only")

func run() -> void:
	rendered = DisplayServer.get_name() != "headless"
	adapter = RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size = VIEW
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal ARC front menu"): finish(); return
	RenderingServer.render_loop_enabled = false
	campaign = root.get_node_or_null("ArcCampaign")
	if mode == "read":
		check_archive()
		finish()
		return
	baseline = snapshot()
	if not await deploy_depot(): finish(); return
	var act: Dictionary = snapshot().get("active",{})
	if not check(act.get("id")=="sortie-4" and baseline.get("character_id")=="human","genuine third-clear profile, default human and fresh fourth sortie"):
		finish(); return
	gate = mission.get_node("Gate")
	if not await drive_checked() or not _settlement("actual settlement: one M4 manifest") or not check_archive():
		finish(); return
	var entries: Dictionary = snapshot().get("receipts",{})
	for id in ["sortie-1","sortie-2","sortie-3"]:
		check(entries.get(id)==baseline.get("receipts",{}).get(id),"earlier record untouched: " + id)
	await capture_part("g-settlement",1)
	await return_after_settlement()
	finish()
