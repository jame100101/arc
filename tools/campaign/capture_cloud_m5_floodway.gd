extends "res://tests/test_floodway_input.gd"
## Reuse the normal menu/physical flooding route. Only observe real simulation.
var rendered := false
var adapter := ""
var trace: Array[Dictionary] = []
var counts := {}
var initial := {}
var sortie := ""

func capture_frames(label: String, count: int) -> void:
	counts[label] = count
	for i in count:
		await frames(2)
		var state: Dictionary = mission.get_ui_state()
		var id := "%s-%03d.png" % [label,i]
		if rendered:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			check(img != null and img.get_size() == VIEW and img.save_png(output.get_base_dir().path_join(id)) == OK, "native canvas " + id)
		trace.append({"label": label, "i":i, "frame":Engine.get_process_frames(), "phase":_phase(), "remaining":_remaining(),
			"stage":_stage(), "route":mission.get("route_kind"), "crossed":mission.get("crossed"),
			"complete":state.completed, "dwell":state.extraction, "target":state.target_label, "objective":state.objective_zh,
			"position":str(player.global_position), "menu":str(mission.get_node("HUD").get("_menu")),
			"markers":Array(mission.minimap_markers()).map(func(row):return row.id)})

func _capture(file: String) -> bool:
	if file == "01-floodway-rising.png":
		for i in 80:
			if _remaining() <= 0.18: break
			await frames()
		if not check(_phase() == "rising" and _stage() == 2, "sample starts before actual rising-to-flow transition"): return false
		await capture_frames("a-east-overflow",8)
		return check(_phase() == "wet" and _stage() == 0, "overflow was recorded and reset the route")
	return true

func recover_and_settle() -> bool:
	if not await _invalidate_east_and_reach_exit(): return false
	await capture_frames("b-north-denied",1)
	for point: Vector2 in [Vector2(0,FAR_BANK),Vector2(WEST_X,FAR_BANK),Vector2(WEST_X,-4.7),
		Vector2(WEST_X,0),Vector2(WEST_X,4.7),Vector2(WEST_X,SPAWN_Z)]:
		if not await _grounded(point.x,point.y,"southbound via high bridge"): return false
	if not _pending([],4,"reverse crossing still cannot settle") or not check(snapshot().get("active",{}).get("id")==sortie,"same sortie, no redeploy"): return false
	for p in [4.7,0.0]:
		if not await _grounded(WEST_X,p,"northbound west approach"): return false
	if not await _wait_phase("wet",0.85): return false
	if not check(_stage()==2 and mission.get("route_kind")=="west","high bridge remains valid during active flood"): return false
	if not _accept_crossing_map(5.3,-4.7,"west_crossing","west midpoint points north along the bridge"): return false
	await capture_frames("c-west-high-bridge",4)
	# Preserve the normal movement driver while capturing just a few live steps.
	_attempt_capture_crossing = true
	if not await _grounded(WEST_X,-4.7,"northbound west crossing") or not await _grounded(WEST_X,FAR_BANK,"north bank after valid route"): return false
	_attempt_capture_crossing = false
	if not _pending([EVENT],4,"valid crossing records one objective, no early reward"): return false
	if not _accept_minimap(MinimapRouteProbe.FLOOD,{"extraction":Vector2(0,-13)},"extraction","valid crossing replaces bridge markers with only the exit"):return false
	await capture_frames("e-exit-authorized",1)
	if not await _grounded(0.0,FAR_BANK,"north exit approach") or not await _grounded(EXIT.x,EXIT.z,"authorized northern exit"):return false
	for i in 220:
		if float(mission.get("extraction")) >= 0.89:break
		await frames()
	var dwell := float(mission.get("extraction"))
	if not check(dwell>=0.89 and dwell<1.0 and not paused and snapshot().get("receipts",{}).size()==4,"authorized dwell remains unpaid just before confirmation",{"dwell":dwell}):return false
	await capture_frames("f-dwell-to-settlement",10)
	return check(paused and bool(mission.get("completed")) and find_settlement_return()!=null,"visible actual settlement")

var _attempt_capture_crossing := false
func move_to(goal:Vector3,label:String,radius:float=0.45) -> bool:
	if not _attempt_capture_crossing or label!="northbound west crossing":
		return await super.move_to(goal,label,radius)
	# Normal WASD and grounded checks remain the authority. A coroutine watches
	# the already-active movement drive without setting player or route state.
	_watch_crossing.call_deferred()
	return await super.move_to(goal,label,radius)

func _watch_crossing() -> void:
	for i in 120:
		if player.global_position.z<=-3.8:
			await capture_frames("d-crossing",10)
			return
		await frames()
	check(false,"could not capture ordinary final crossing")

func read_archive() -> bool:
	var s:=snapshot()
	var r:Dictionary=s.get("receipts",{}).get("sortie-5",{})
	return _settlement("one new floodway report and four earlier intact rewards") and check(
		r.get("mission_id")==FLOODWAY_ID and r.get("outcome")=="extracted"
		and "ridge_relay_defense" in s.get("unlocked_missions",[]) and not "ridge_relay_defense" in s.get("completed_missions",[]),
		"sortie-5 pays once and unlocks Ridge only",{"receipt":r,"unlocked":s.get("unlocked_missions",[])})

func finish() -> void:
	for k:Key in keys.keys():push_key(k,false)
	var dst:=FileAccess.open(output,FileAccess.WRITE)
	if dst==null:quit(2);return
	dst.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,
		"profile":snapshot(),"sortie":sortie,"failures":failures,"steps":evidence},"  "))
	dst.close()
	print("ARC_M5_CAPTURE|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"actual front menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if mode=="read":read_archive();finish();return
	initial=snapshot()
	if not await _deploy():finish();return
	sortie=str(snapshot().get("active",{}).get("id",""))
	if not check(sortie=="sortie-5" and initial.get("character_id")=="human","genuine M4 clear then normal human M5 sortie"):finish();return
	if not await recover_and_settle() or not read_archive():finish();return
	await capture_frames("g-settlement",1)
	for i in range(1,5):
		var id:="sortie-%s" % i
		check(snapshot().get("receipts",{}).get(id)==initial.get("receipts",{}).get(id),"earlier receipt unchanged: "+id)
	await return_after_settlement()
	finish()
