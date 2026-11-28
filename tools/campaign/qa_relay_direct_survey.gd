extends "res://tests/test_pine_first_three.gd"
## Actual Pine-to-Pine Next: blank M1 -> M2 or earned-profile M2 -> M3.
## Use --mode=direct-1-2 for M1 and --mode=direct-2-3 for M2.
const STRIDE := 10
var first := -1
var from_m1 := false
var source_chapter := 2
var outgoing_id := 0
var stop := false
var visual := false
var menu_visit := false
var outgoing := false
var reveal := false
var camera_ready := false
var samples: Array[Dictionary] = []
var marks: Array[Dictionary] = []

func run() -> void:
	if output.is_empty() or mode not in ["direct-1-2", "direct-2-3"]: quit(2); return
	from_m1 = mode == "direct-1-2"
	source_chapter = 1 if from_m1 else 2
	root.size = Vector2i(1280,720)
	visual = DisplayServer.get_name() != "headless"
	if visual: RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
	if from_m1 and not check(not FileAccess.file_exists(PROFILE_PATH) and not FileAccess.file_exists(PROFILE_PATH + ".bak"), "no prior profile or backup"):
		finish(); return
	if check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "real front menu brings back earned campaign"):
		campaign = root.get_node("ArcCampaign")
		await _route()
	var f := FileAccess.open(output+"-capture.json",FileAccess.WRITE)
	if f == null: quit(2); return
	f.store_string(JSON.stringify({"marks":marks,"samples":samples,"stride":STRIDE,"fixed_fps":60,"errors":failures,"driver":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name()}))
	f.close()
	finish()

func _mark(id: String) -> void:
	marks.append({"id":id,"tick":Engine.get_process_frames()})

func _observe() -> void:
	if stop or not is_instance_valid(current_scene): return
	var frame := Engine.get_process_frames()
	var path := current_scene.scene_file_path
	if first < 0:
		if not is_instance_valid(mission) or current_scene != mission or path != FOREST or paused: return
		if float(mission.extraction) < 0.96: return
		first = frame
		outgoing_id = current_scene.get_instance_id()
		_mark("m%d_dwell" % (source_chapter))
	var transition := root.get_node("ArcMissionTransition")
	var alpha: float = transition._shade.modulate.a if transition._shade.visible else 0.0
	menu_visit = menu_visit or path == MENU
	if transition.busy and paused and alpha > 0.1:
		if path == FOREST and current_scene.get_instance_id() == outgoing_id and not outgoing:
			outgoing = true
			_mark("m%d_fade" % (source_chapter))
		elif path == FOREST and current_scene.get_instance_id() != outgoing_id and alpha < 0.95 and not reveal:
			reveal = true
			var actor: Node3D = current_scene.get_node("Player")
			var camera: Camera3D = current_scene.get_node("FieldControls").camera.get_camera()
			camera_ready = camera.global_position.y > actor.global_position.y + 0.8 \
				and camera.global_position.distance_to(actor.global_position) > 1.0
			_mark("m%d_reveal" % (source_chapter + 1))
	if not visual or (frame-first)%STRIDE != 0: return
	if samples.size() >= 120:
		stop = true
		check(false,"capture cap breached")
		return
	RenderingServer.force_draw()
	var im := root.get_texture().get_image()
	if im.get_size()!=Vector2i(1280,720) or im.save_png("%s-frame-%04d.png" % [output,samples.size()]) != OK:
		stop = true
		check(false,"real viewport read failed")
		return
	samples.append({"tick":frame,"scene":path,"alpha":alpha,"paused":paused,"scene_id":current_scene.get_instance_id()})

func _route() -> void:
	var seed := snapshot()
	var second: Dictionary
	if from_m1:
		expect_locked()
		if not failures.is_empty() or not await deploy() or not await live_route(): return
		if not check_profile("extracted", 1): return
		second = snapshot()
		var paid: Dictionary = second.get("receipts", {}).get("sortie-1", {})
		if not check(paid.get("mission_id")==RECOVERY and paid.get("outcome")=="extracted"
			and paid.get("rewards",{}).size()==1 and int(paid.get("rewards",{}).get(FIRST_REWARD,0))==1
			and second.get("stash",{}).size()==1 and int(second.get("stash",{}).get(FIRST_REWARD,0))==1 and RELAY in second.get("unlocked_missions",[]),
			"one paid M1 receipt unlocks relay with no extra rewards"): return
	else:
		if not check(seed.get("receipts",{}).size()==1 and seed.get("active",{}).is_empty()
			and seed.get("receipts",{}).get("sortie-1",{}).get("mission_id")==RECOVERY
			and seed.get("receipts",{}).get("sortie-1",{}).get("outcome")=="extracted"
			and int(seed.get("stash",{}).get(FIRST_REWARD,0))==1,"only one normal M1 clear in the isolated profile"): return
		if not await deploy_relay() or not await drive_relay(): return
		if not check_relay_receipt("M2 pays one relay record"): return
		second = snapshot()
		if not _two_distinct(second): return
	for id in seed.get("receipts",{}):
		if not check(second.get("receipts",{}).get(id)==seed.get("receipts",{}).get(id),"unchanged paid "+id): return
	var old: WeakRef = weakref(current_scene)
	var next := get_button_named("CampaignContinue")
	if not check(next != null and next.text=="下一关" and next.has_focus() and find_settlement_return()!=null and paused and first>=0,"source debrief still offers both choices"): return
	_mark("m%d_debrief" % (source_chapter))
	await frames(48)
	if not check(await click(next),"click real Next controls, not Return"): return
	var transition := root.get_node("ArcMissionTransition")
	var deadline := Time.get_ticks_msec()+65000
	while Time.get_ticks_msec()<deadline:
		if not transition.busy and old.get_ref()==null: break
		await frames()
		if not visual: OS.delay_msec(2)
	if not check(not transition.busy and not paused and old.get_ref()==null and current_scene.scene_file_path==FOREST and current_scene.get_instance_id()!=outgoing_id and not menu_visit and outgoing and reveal and camera_ready,
		"both fades with chase camera ready; no visit to the front menu",
		{"source_fade":outgoing, "destination_fade":reveal,"camera":camera_ready,"menu":menu_visit,"scene":current_scene.scene_file_path}): return
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active := snapshot()
	var hud: Node = mission.get_node("HUD")
	var field: Dictionary = mission.get_ui_state()
	var objective_ready: bool = (bool(field.get("relay_run")) and not mission.powered and not hud._objective().is_empty()) if from_m1 \
		else (bool(field.get("survey_run")) and int(field.get("survey_count", -1))==0 and not hud._objective().is_empty())
	if not check(player.input_enabled and player.is_on_floor() and active.get("active",{}).get("id")==("sortie-2" if from_m1 else "sortie-3")
		and active.get("active",{}).get("mission_id")== (RELAY if from_m1 else Route.SURVEY)
		and active.get("receipts")==second.get("receipts") and active.get("stash")==second.get("stash")
		and objective_ready,"incoming mission has correct objective, no extra reward"): return
	_mark("m%d_live" % (source_chapter + 1))
	var pos := player.global_position
	push_key(KEY_W,true)
	await ticks(24)
	push_key(KEY_W,false)
	await ticks(12)
	check(pos.distance_to(player.global_position)>0.55 and snapshot().get("receipts")==second.get("receipts"),"normal move in incoming mission, same rewards")
	stop = true
	if visual:
		check(samples.size()>16 and samples[0].tick==first,"subsampled uninterrupted game frames")
		for i in range(1,samples.size()):
			if samples[i].tick!=first+i*STRIDE:
				check(false,"noncontiguous visual samples")
				break
