extends "res://tests/test_ridge_signal_input.gd"
var rendered := false
var adapter := ""
var trace: Array[Dictionary] = []
var counts := {}
var initial := {}
var watch_jammer := false
var shot_recorded := false
var recording_shot := false

func stills(label:String,count:int) -> void:
	counts[label]=count
	for i in count:
		await frames(2)
		var state:Dictionary=mission.get_ui_state()
		var hud:=mission.get_node("HUD")
		var j:Node3D=mission.get("side_jammer")
		var frame_name:="%s-%03d.png" % [label,i]
		if rendered:
			RenderingServer.force_draw()
			var img:=root.get_texture().get_image()
			check(img!=null and img.get_size()==VIEW and img.save_png(output.get_base_dir().path_join(frame_name))==OK,
				"actual 1280x800 frame "+frame_name)
		trace.append({"label":label,"i":i,"frame":Engine.get_process_frames(),"phase":str(hud.get("_interaction_phase")),
			"progress":state.interaction_progress,"objective":state.objective_zh,"ready":state.interaction_ready,
			"dwell":state.extraction,"complete":state.completed,"menu":str(hud.get("_menu")),"wave":state.defense_wave,
			"disabled":j.is_disabled(),"jammer_hits":j.accepted_hits,"pulses":j.landed_pulses,"hp":mission.get_player_stats().health,
			"markers":Array(mission.minimap_markers()).map(func(row):return row.id)})

func record_shot() -> void:
	await stills("c-jammer-hit",8)
	recording_shot=false

func _mouse_edge(button:MouseButton,down:bool) -> void:
	super._mouse_edge(button,down)
	if watch_jammer and down and button==MOUSE_BUTTON_LEFT and not shot_recorded:
		shot_recorded=true
		recording_shot=true
		record_shot.call_deferred()

func aim_at_world(point:Vector3) -> void:
	var rig:CameraRig=player.get_node("CameraRig")
	var cam:=rig.get_camera()
	for i in 24:
		var v:Vector3=(point-cam.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-v.x,-v.z)-rig.yaw,-PI,PI),-0.28,0.28),clampf(asin(v.y)-rig.pitch,-0.22,0.22))
		await ticks()

func actual_side() -> bool:
	for point in [Vector3(0,0,5),Vector3(0,0,-6),EXIT]:
		if not await _grounded(point,"exit before optional objectives"):return false
	await ticks(190)
	if not _pending_signal([],"north exit cannot pay before signal scan"):return false
	await stills("a-exit-blocked",1)
	for point in [Vector3(0,0,-6),Vector3(0,0,6)]:
		if not await _grounded(point,"walk back to equipment"):return false
	if not await _arm() or not await _grounded(RELAY,"actual scanner"):return false
	var j:Node3D=mission.get("side_jammer")
	if not check(is_instance_valid(j) and not j.is_disabled() and not mission.get_ui_state().interaction_ready,"real scanner unavailable while jammer lives"):return false
	push_key(KEY_E,true)
	await ticks(114)
	push_key(KEY_E,false)
	await ticks(8)
	if not _pending_signal([],"holding before shutdown records nothing"):
		return false
	if not check(j.landed_pulses>0 and int(mission.get_player_stats().health)<_spawn_health and int(mission.get_player_stats().health)>0,
		"active optional jammer actually applies damage",{"pulses":j.landed_pulses,"health":mission.get_player_stats().health}):return false
	if not await _grounded(RELAY,"actual scanner after pulse"):return false
	await aim_at_world(j.global_position+Vector3.UP*0.78)
	await stills("b-jammer-live",1)
	watch_jammer=true
	if not await _fire_at_jammer(j):return false
	watch_jammer=false
	for i in 90:
		if not recording_shot:break
		await frames()
	if not check(shot_recorded and not recording_shot,"real firing interval captured"):return false
	if not await _grounded(RELAY,"return to scanner after shutdown"):return false
	await aim_at_world(Vector3(0,0.7,0))
	if not _pending_signal([DISABLED],"disabled by real hit but no scan or payout") or not check(
		mission.get_ui_state().interaction_id==SAMPLED and mission.get_ui_state().interaction_ready,"scanner is now available"):return false
	if not _accept_minimap(MinimapRouteProbe.RIDGE,{"ridge_signal_sample":Vector2.ZERO},"ridge_signal_sample","only scanner after shutdown"):return false
	await stills("d-ready-to-scan",1)
	await tap_key(KEY_E)
	if not _pending_signal([DISABLED],"brief E is not a scan"):return false
	push_key(KEY_E,true)
	for i in 120:
		if float(mission.get_ui_state().interaction_progress)>=0.86:break
		await frames()
	var p:=float(mission.get_ui_state().interaction_progress)
	if not check(p>=0.86 and p<1.0,"capture starts during real hold",{"progress":p}):return false
	await stills("e-hold-scan",11)
	push_key(KEY_E,false)
	await ticks(8)
	if not _accept_minimap(MinimapRouteProbe.RIDGE,{"extraction":Vector2(0,-13)},"extraction","after scan map shows exit only"):return false
	if not _pending_signal([DISABLED,SAMPLED],"real completed scan still does not pay"):return false
	for point in [Vector3(0,0,-7),EXIT]:
		if not await _grounded(point,"walk to authorized north zone"):return false
	for i in 200:
		if float(mission.get("extraction"))>=0.89:break
		await frames()
	var dwell:=float(mission.get("extraction"))
	if not check(dwell>=0.89 and dwell<1.0 and not paused and snapshot().get("receipts",{}).size()==_start_receipts,
		"actual exit still unpaid near completion",{"dwell":dwell}):return false
	await stills("f-extraction",10)
	return check(paused and mission.get("completed") and find_settlement_return()!=null,"true side settlement window")

func finish() -> void:
	for key:Key in keys.keys():push_key(key,false)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,
		"profile":snapshot(),"sortie":_sortie_id,"checks":evidence,"failures":failures},"  "))
	f.close()
	print("ARC_SIDE_CAPTURE|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"real front menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if mode=="read":_read_signal();finish();return
	initial=snapshot()
	if not await _deploy_signal():finish();return
	var replay:=mode=="replay"
	var count:=7 if replay else 6
	if not check(_sortie_id=="sortie-%d" % (count+1) and initial.get("character_id")=="human" and _start_receipts==count and _start_reward==(1 if replay else 0),
		"human deploys from real earned archive with expected granted rewards"):finish();return
	if not await actual_side() or not _receipt("extracted",0 if replay else 1):finish();return
	await stills("g-settlement",1)
	for i in range(1,count+1):
		var id:="sortie-%s" % i
		check(initial.get("receipts",{}).get(id)==snapshot().get("receipts",{}).get(id),"prior main receipt unchanged "+id)
	await return_after_settlement()
	finish()
