extends "res://tests/test_normal_sortie.gd"
## Default character, real M1, player input only. Headless route preflight or cloud PNGs.
const SUPPLY := Vector3(17.7,0,34)
const TRUNK_STOP := Vector3(16.92,0,33.72)
const ART := preload("res://scripts/player/appearance_catalog.gd")
var phase := ""
var rig: CameraRig
var stage: Node
var trace: Array[Dictionary] = []
var sequences := {}
var rendered := false
var turn_input := 0.0
var adapter := ""

func vec(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func frames(n: int = 1) -> void:
	for unused in n:
		await process_frame
		if phase.is_empty(): continue
		var cam := rig.get_camera()
		var masks := []
		for batch in stage.tree_batches:
			masks.append(hash(batch.flags))
		var id: int = sequences.get(phase, 0)
		var s := {"phase":phase,"index":id,"process":Engine.get_process_frames(),
			"physics":Engine.get_physics_frames(),"body":vec(player.global_position),
			"velocity":vec(player.velocity),"camera":vec(cam.global_position),
			"forward":vec(-cam.global_basis.z),"fov":cam.fov,"yaw":rig.yaw,
			"boom":rig.get("_cur_dist"),"obstructed":rig.last_obstructed,
			"model_visible":player.get_node("Model").visible,"near":stage.near_count,
			"far":stage.far_count,"lod_clock":stage.get("_clock"),"lod_mask_hash":masks,
			"e":keys.get(KEY_E,false),"move":[keys.get(KEY_A,false),keys.get(KEY_D,false),keys.get(KEY_W,false),keys.get(KEY_S,false)],
			"mouse_dx":turn_input,"cargo":mission.cargo,"prompt":mission.get_ui_state().get("interaction_id")}
		if rendered:
			RenderingServer.force_draw()
			var img := root.get_texture().get_image()
			if not check(img != null and img.get_size() == Vector2i(1280,720)
				and img.save_png(output.get_base_dir().path_join("%s-%03d.png" % [phase,id])) == OK,
				"read rendered sample "+phase+" "+str(id)): phase=""; return
		trace.append(s)
		sequences[phase] = id + 1

func drive(goal: Vector3) -> void:
	var v := (goal - player.global_position).rotated(Vector3.UP,-player.get_camera_yaw())
	push_key(KEY_A,v.x < -0.14)
	push_key(KEY_D,v.x > 0.14)
	push_key(KEY_W,v.z < -0.14)
	push_key(KEY_S,v.z > 0.14)

func planar_distance(goal: Vector3) -> float:
	var v := goal-player.global_position
	return Vector2(v.x,v.z).length()

func finish() -> void:
	phase=""
	for key: Key in keys.keys(): push_key(key,false)
	var dst := FileAccess.open(output, FileAccess.WRITE)
	if dst == null: quit(2); return
	dst.store_string(JSON.stringify({"adapter":adapter,"rendered":rendered,"sequences":sequences,
		"trace":trace,"steps":evidence,"failures":failures}, "  "))
	dst.close()
	print("ARC_M1_PICKUP|",JSON.stringify(sequences),"|failures=",failures.size())
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	rendered = DisplayServer.get_name() != "headless"
	adapter = RenderingServer.get_video_adapter_name() if rendered else "headless"
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "actual ARC menu"): finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(campaign != null and ART.active_id() == ART.HUMAN and snapshot().get("active",{}).is_empty(),
		"clean profile with default human"): finish(); return
	RenderingServer.render_loop_enabled = false
	if not await deploy(): finish(); return
	rig=player.get_node("CameraRig")
	var trunks := mission.find_child("SourceTrunkpine264",true,false)
	if not check(trunks is StaticBody3D and rig.get_camera().current, "authored pine and normal player view located"):
		finish(); return
	stage = trunks.get_parent()
	# Stay on the original route and begin sampling while still walking.
	if not await move_to(Vector3(18.35,0,35.35),"approach lane",0.29): finish(); return
	drive(SUPPLY)
	for i in 100:
		if planar_distance(SUPPLY) < 0.85: break
		drive(SUPPLY)
		await frames()
	phase="pickup"
	for i in 12:
		if planar_distance(SUPPLY) < 0.40: break
		drive(SUPPLY)
		await frames()
	for key: Key in MOVE: push_key(key,false)
	await frames(5)
	var prompt: Dictionary = mission.get_ui_state()
	if not check(prompt.get("interaction_id") == "supply_a" and prompt.get("interaction_ready"),
		"walk and stop reaches actual pickup",{"position":vec(player.global_position),"prompt":prompt.get("interaction_id")}):
		finish(); return
	push_key(KEY_E,true)
	await frames(1)
	push_key(KEY_E,false)
	await frames(15)
	if not check(mission.cargo==1 and not mission.completed,"single E picked up exactly one supply"): finish(); return
	phase=""
	if not await move_to(TRUNK_STOP,"near authored pine",0.30): finish(); return
	if not check(planar_distance(trunks.global_position)<1.85 and (not rendered or Input.mouse_mode==Input.MOUSE_MODE_CAPTURED),
		"near authored trunk",{"dist":planar_distance(trunks.global_position),"mouse_mode":Input.mouse_mode}): finish(); return
	if not rendered:
		finish(); return # Dummy display cannot capture the mouse.
	phase="trunk"
	await frames(4)
	# Sweep the actual camera by mouse; no direct rig transform or look helper.
	for i in 16:
		var event := InputEventMouseMotion.new()
		event.relative=Vector2(60,0)
		event.screen_relative=event.relative
		turn_input=event.relative.x
		Input.parse_input_event(event)
		await frames()
	turn_input=0.0
	await frames(12)
	phase=""
	check(sequences.get("pickup",0)>=24 and sequences.get("trunk",0)==32,"both consecutive samples recorded")
	check(absf(trace.back().yaw - trace[trace.size()-32].yaw)>1.1,"mouse route actually turned normal camera")
	finish()
