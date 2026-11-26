extends "res://tests/test_ridge_input.gd"
## Actual earned menu/scene, normal simulated input, camera look seam only.
var rendered:=false
var adapter:=""
var initial:={}
var counts:={}
var trace:Array[Dictionary]=[]
var pending_wave_clip:=""
var current_clip:=""
var shot_recorded:={}
var sortie:=""

func capture(label:String,count:int) -> void:
	counts[label]=count
	for i in count:
		await frames(2)
		var state:Dictionary=mission.get_ui_state()
		var hud:=mission.get_node("HUD")
		if rendered:
			RenderingServer.force_draw()
			var screenshot:=root.get_texture().get_image()
			var file:="%s-%03d.png" % [label,i]
			check(screenshot!=null and screenshot.get_size()==VIEW and screenshot.save_png(output.get_base_dir().path_join(file))==OK,
				"actual original frame "+file)
		trace.append({"label":label,"i":i,"frame":Engine.get_process_frames(),"wave":state.defense_wave,
			"remaining":state.defense_remaining,"seconds":state.defense_seconds,"dwell":state.extraction,
			"objective":state.objective_zh,"menu":str(hud.get("_menu")),"complete":state.completed,
			"hits":mission.firearm.get_state().hits,"position":str(player.global_position)})

func _mouse_edge(button:MouseButton,down:bool) -> void:
	super._mouse_edge(button,down)
	if button==MOUSE_BUTTON_LEFT and down and not pending_wave_clip.is_empty() and not shot_recorded.has(pending_wave_clip):
		shot_recorded[pending_wave_clip]=true
		current_clip=pending_wave_clip
		_shot_frames.call_deferred(pending_wave_clip)

func _shot_frames(label:String) -> void:
	await capture(label,8)
	current_clip=""

func _wave(index:int,count:int) -> bool:
	pending_wave_clip="b-first-wave" if index==1 else "c-second-wave"
	var ok:=await super._wave(index,count)
	pending_wave_clip=""
	for frame in 90:
		if current_clip.is_empty():break
		await frames()
	return ok and check(shot_recorded.has("b-first-wave" if index==1 else "c-second-wave") and current_clip.is_empty(),"actual shot clip completed")

func play_normal() -> bool:
	if not await _arm():return false
	await capture("a-equipped",1)
	if not await _grounded(RELAY,"real relay ring"):return false
	if not await _wave(1,2) or not await _wave(2,3):return false
	for i in 1250:
		if bool(mission.get("defended")) or paused:break
		await ticks()
	if not check(not paused and mission.get("defended") and float(_state().seconds)>=17.99,
		"two waves and 18 seconds complete but do not pay"):return false
	if not _pending([EVENT],5,"one defense event before actual exit"):return false
	if not _accept_minimap(MinimapRouteProbe.RIDGE,{"extraction":Vector2(0,-13)},"extraction","actual defense changes destination to north exit"):return false
	await capture("d-defense-complete",1)
	for point in [Vector3(0,0,-7),EXIT]:
		if not await _grounded(point,"exit approach"):return false
	for i in 220:
		if float(mission.get("extraction"))>=0.89:break
		await frames()
	var dwell:=float(mission.get("extraction"))
	if not check(dwell>=0.89 and dwell<1.0 and not paused and snapshot().get("receipts",{}).size()==5,
		"exit stays unpaid before full dwell",{"dwell":dwell}):return false
	await capture("e-extraction-settlement",10)
	return check(paused and mission.get("completed") and find_settlement_return()!=null,"actual open sixth mission settlement")

func read_archive() -> bool:
	if not _settlement():return false
	var p:=snapshot()
	var expected:=PRIOR+[ID]
	var rewards:=PRIOR_REWARDS+[REWARD]
	var rows:Dictionary=p.get("receipts",{})
	var all_ok: bool=rows.size()==6 and "ridge_signal_cache" in p.get("unlocked_missions",[]) and not "ridge_signal_cache" in p.get("completed_missions",[])
	for i in expected.size():
		var key:="sortie-%s" % (i+1)
		var row:Dictionary=rows.get(key,{})
		all_ok=all_ok and row.get("id")==key and row.get("mission_id")==expected[i] and row.get("outcome")=="extracted" \
			and row.get("rewards",{}).size()==1 and int(row.get("rewards",{}).get(rewards[i],0))==1 and int(p.stash.get(rewards[i],0))==1
	return check(all_ok,"six genuine main receipts and unique rewards; optional side contract remains unfinished")

func finish() -> void:
	for k:Key in keys.keys():push_key(k,false)
	var f:=FileAccess.open(output,FileAccess.WRITE)
	if f==null:quit(2);return
	f.store_string(JSON.stringify({"rendered":rendered,"adapter":adapter,"counts":counts,"trace":trace,"sortie":sortie,
		"profile":snapshot(),"checks":evidence,"failures":failures},"  "))
	f.close()
	print("ARC_M6_CAPTURE|",JSON.stringify(counts),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	adapter=RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"real front menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if mode=="read":read_archive();finish();return
	initial=snapshot()
	if not await _deploy():finish();return
	sortie=str(snapshot().get("active",{}).get("id",""))
	if not check(sortie=="sortie-6" and initial.get("character_id")=="human","genuine earned M5 archive to normal M6 human sortie"):finish();return
	if not await play_normal() or not read_archive():finish();return
	await capture("f-final",1)
	for i in range(1,6):
		var prior:="sortie-%s" % i
		check(snapshot().get("receipts",{}).get(prior)==initial.get("receipts",{}).get(prior),"prior receipt stays identical: "+prior)
	await return_after_settlement()
	finish()
