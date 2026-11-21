extends "res://tests/test_ridge_signal_input.gd"
## Uninterrupted synthetic inputs through the actual game; wall speed is guarded, not represented by playback.
const PIXELS := Vector2i(640,360)
const FRAME_BYTES := 640*360*3
const CAP := 200
const ROUTE := ["ridge_ready","move_to_pickup","pickup_prompt","rifle_acquired","inventory","resumed","walk_after","walk_to_plateau","settled","end"]
var launch_steps: Array[Dictionary] = []
var route_steps: Array[String] = []
var launch_started := -1
var trace_only := false
var raw: FileAccess
var trace: FileAccess
var records := 0
var previous_process := -1
var previous_physics := -1
var previous_draw := -1
var capture_started := -1
var ready_clock := -1
var ready_count := 0
var ready_deltas: Array[int] = []
var output_dir := ""
var ended := false

func launch_mark(id: String) -> void:
	var row := {"id":id,"process":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),
		"wall_ms":Time.get_ticks_msec()-launch_started,"recorded":false}
	launch_steps.append(row)
	print("RIDGE_POSTREADY_LAUNCH|",JSON.stringify(row))

func _launch_heartbeat() -> void:
	var process := Engine.get_process_frames()
	if process%10==0:
		print("RIDGE_POSTREADY_LAUNCH_PROGRESS|", process, "|", Time.get_ticks_msec()-launch_started)

func mark(id: String) -> void:
	route_steps.append(id)
	var row := {"type":"event","id":id,"index":records,"wall_ms":Time.get_ticks_msec()-capture_started}
	trace.store_line(JSON.stringify(row))
	trace.flush()
	print("RIDGE_EXCERPT|",JSON.stringify(row))

func _draw() -> void:
	if ended: return
	var now := Time.get_ticks_msec()
	var process := Engine.get_process_frames()
	var physics := Engine.get_physics_frames()
	if records>=CAP or now-capture_started>=105000 or (records>0 and process != previous_process+1):
		_abort.call_deferred("nonadjacent process/draw or capture cap")
		ended = true
		return
	if not trace_only:
		var image := root.get_texture().get_image()
		if image == null or image.is_empty() or image.get_size()!=PIXELS:
			_abort.call_deferred("non-native 640x360 viewport")
			ended = true
			return
		image.convert(Image.FORMAT_RGB8)
		var data := image.get_data()
		if data.size()!=FRAME_BYTES:
			_abort.call_deferred("invalid RGB24 size")
			ended = true
			return
		raw.store_buffer(data)
	var clock := Time.get_ticks_msec()
	trace.store_line(JSON.stringify({"type":"frame","index":records,"process":process,"physics":physics,
		"physics_delta":physics-previous_physics if records else 0,"wall_ms":clock-capture_started,
		"draw_gap_ms":clock-previous_draw if records else 0,"bytes":0 if trace_only else raw.get_position(),"paused":paused}))
	records+=1
	if ready_clock>=0:
		ready_count+=1
		if ready_count>=3 and ready_count<=12: ready_deltas.append(clock-previous_draw)
		if ready_count==12:
			ready_deltas.sort()
			if clock-ready_clock>12000 or (ready_deltas[4]+ready_deltas[5])*0.5>380.0:
				ended = true
				_abort.call_deferred("live 12-frame wall cost gate")
		if ready_count>=12 and records%10==0:
			var nominal_ms: float=(ready_deltas[4]+ready_deltas[5])*0.5
			if clock-capture_started+(CAP-records)*nominal_ms>105000:
				ended = true
				_abort.call_deferred("projected remaining wall budget")
	previous_process=process
	previous_physics=physics
	previous_draw=clock
	if records%10==0: progress.call_deferred(records, 0 if trace_only else raw.get_position(), clock-capture_started)

func progress(n: int, bytes: int, ms: int) -> void:
	if ended: return
	trace.flush()
	print("RIDGE_EXCERPT_PROGRESS|",n,"|",bytes,"|",ms)

func _abort(reason: String) -> void:
	check(false,reason)
	_close()
	finish()

func _close() -> void:
	ended = true
	if RenderingServer.frame_post_draw.is_connected(_draw): RenderingServer.frame_post_draw.disconnect(_draw)
	if process_frame.is_connected(_draw): process_frame.disconnect(_draw)
	if RenderingServer.frame_post_draw.is_connected(_launch_heartbeat):
		RenderingServer.frame_post_draw.disconnect(_launch_heartbeat)
	if raw != null: raw.close()
	if trace != null: trace.close()

func _compact_click(control: Control) -> bool:
	if not is_instance_valid(control) or not control.is_visible_in_tree(): return false
	var point := control.get_global_transform_with_canvas() * (control.size * .5)
	if not Rect2(Vector2.ZERO,Vector2(PIXELS)).has_point(point): return false
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position=point
		e.global_position=point
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		await frames()
	return true

func _walk(goal: Vector3, label: String) -> bool:
	var from: Vector3=player.global_position
	for i in 34:
		var delta: Vector3=goal-player.global_position
		delta.y=0
		if delta.length()<.26: break
		var v := delta.rotated(Vector3.UP,-player.get_camera_yaw())
		push_key(KEY_A,v.x<-.15)
		push_key(KEY_D,v.x>.15)
		push_key(KEY_W,v.z<-.15)
		push_key(KEY_S,v.z>.15)
		await frames()
	for k: Key in MOVE: push_key(k,false)
	await frames(2)
	return check(player.is_on_floor() and Vector2(player.global_position.x-goal.x,player.global_position.z-goal.z).length()<.58
		and from.distance_to(player.global_position)>.7,"ordinary movement "+label,{"from":str(from),"to":str(player.global_position)})

func _perform() -> bool:
	var p := snapshot()
	var seen: Array = []
	for receipt: Dictionary in p.get("receipts",{}).values():
		if receipt.get("outcome")=="extracted": seen.append(receipt.get("mission_id"))
	if not check(_base_m6(p) and seen.size()==6 and p.get("receipts",{}).size()==6 and p.get("active",{}).is_empty()
		and not p.get("completed_missions",[]).has(SIDE) and SIDE in p.get("unlocked_missions",[])
		and not p.get("stash",{}).has(ARCHIVE) and not p.get("stash",{}).has(RECOVERED_GEAR_KEY),
		"real prior six receipts, empty active, optional eligible/unpaid"): return false
	for item: String in PRIOR+[ID]:
		if not check(seen.count(item)==1,"unique earned predecessor "+item): return false
	var menu := current_scene
	launch_mark("menu")
	if not trace_only: RenderingServer.frame_post_draw.connect(_launch_heartbeat)
	await frames(12)
	if not await _compact_click(get_button_named("Map_campaign")) or menu.entries[menu.selected].get("mission_id","") != "pine_relay": return false
	for target in ["pine_survey","depot_dispatch","floodway_transit",ID,SIDE]:
		if not await _compact_click(get_button_named("MissionNext")) or menu.entries[menu.selected].get("mission_id","")!=target: return false
	launch_mark("start")
	if not await _compact_click(menu.start_button) or not await wait_scene(RIDGE): return false
	mission=current_scene
	player=mission.get_node("Player")
	var original := root.get_camera_3d()
	if not check(original!=null and player.input_enabled and player.is_on_floor() and not paused and mission.side_contract
		and str(snapshot().active.get("mission_id"))==SIDE and _no_main_wave(),"ready actual earned Ridge side, no main defense"): return false
	if not check(original.is_current() and player.global_position.distance_to(Vector3(0,0,12.0))<.4
		and not mission.firearm.owns_rifle(),"ordinary ready spawn and original player camera, no acquired rifle"): return false
	launch_mark("ridge_ready")
	if RenderingServer.frame_post_draw.is_connected(_launch_heartbeat):
		RenderingServer.frame_post_draw.disconnect(_launch_heartbeat)
	var launch := FileAccess.open(output_dir.path_join("launch.json"),FileAccess.WRITE)
	if not check(launch != null,"unrecorded launch receipt opened"): return false
	launch.store_string(JSON.stringify({"mode":"trace_only" if trace_only else "native", "launch":launch_steps,
		"mission_id":SIDE,"owned_sortie":str(snapshot().active.get("id","")),"same_player_camera":true}, "  "))
	launch.close()
	if not trace_only: raw=FileAccess.open(output_dir.path_join("frames.rgb"),FileAccess.WRITE)
	trace=FileAccess.open(output_dir.path_join("trace.jsonl"),FileAccess.WRITE)
	if not check(trace!=null and (trace_only or raw!=null),"private post-ready raw/trace opened"): return false
	capture_started=Time.get_ticks_msec()
	ready_clock=capture_started
	mark("ridge_ready")
	if trace_only: process_frame.connect(_draw)
	else: RenderingServer.frame_post_draw.connect(_draw)
	await frames(12)
	mark("move_to_pickup")
	if not await _walk(Vector3(-2.55,0,11.15),"to real rifle"): return false
	var state: Dictionary=mission.get_ui_state()
	if not check(state.get("interaction_ready",false) and state.get("interaction_id","")=="rifle","real pickup prompt"): return false
	mark("pickup_prompt")
	await frames(12)
	await tap_key(KEY_E)
	if not check(mission.firearm.owns_rifle(),"ordinary E acquired rifle"): return false
	mark("rifle_acquired")
	await tap_key(KEY_TAB)
	var hud := mission.get_node("HUD")
	var bag: Control=hud.get("_inventory")
	if not check(paused and bag.is_visible_in_tree() and bag.weapon_item_index("rifle")>=0,"open real backpack populated rifle cell"): return false
	mark("inventory")
	await frames(12)
	await tap_key(KEY_TAB)
	if not check(not paused and not bag.is_visible_in_tree() and original==root.get_camera_3d() and mission.firearm.owns_rifle(),"same player camera and kept rifle"): return false
	mark("resumed")
	await frames(3)
	mark("walk_after")
	if not await _walk(Vector3(-2.0,0,8.65),"after inventory"): return false
	mark("walk_to_plateau")
	if not await _walk(Vector3(1.3,0,7.4),"continuing across the original Ridge approach"): return false
	mark("settled")
	var settle_point: Vector3=player.global_position
	# Observe the normal camera/idle settling only; no fake inputs, padding, or frozen repeats.
	while records < 145 and not ended: await frames()
	if ended: return false
	mark("end")
	return check(route_steps==ROUTE and records>=140 and records<=CAP and not paused
		and root.get_camera_3d()==original and mission.firearm.owns_rifle() and player.is_on_floor()
		and settle_point.distance_to(player.global_position)<.15,
		"uninterrupted 7–10 second normalized post-ready sequence and an ordinary final state",
		{"frames":records,"settled_position":str(player.global_position),"drift_m":settle_point.distance_to(player.global_position)})

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="): output_dir=arg.trim_prefix("--output-dir=")
		if arg == "--trace-only": trace_only=true
	if not check((DisplayServer.get_name()=="headless")==trace_only and not output_dir.is_empty()
		and Engine.physics_ticks_per_second==60,"renderer mode and unchanged 60Hz physics"): finish(); return
	if trace_only: root.size=PIXELS
	if not check(trace_only or (root.size==PIXELS and DisplayServer.window_get_size()==PIXELS
		and root.get_visible_rect().size==Vector2(PIXELS)), "native 640x360 root, window and visible viewport, or explicit headless trace"):
		finish(); return
	launch_started=Time.get_ticks_msec()
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal front menu ready"): finish(); return
	campaign=root.get_node("ArcCampaign")
	if not await _perform():
		if not ended: _abort("actual excerpt route conditions failed")
		return
	_close()
	finish()
