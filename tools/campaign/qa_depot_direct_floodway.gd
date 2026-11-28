extends "res://tests/test_campaign_first_four.gd"
## Real M4 debrief -> Next -> M5, from an input-earned three-clear profile.
const FLOODWAY := "res://scenes/maps/floodway.tscn"
const STRIDE := 6
var first := -1
var stop := false
var visual := false
var menu_visit := false
var outgoing := false
var reveal := false
var camera_ready := false
var samples: Array[Dictionary] = []
var marks: Array[Dictionary] = []

func run() -> void:
	if output.is_empty(): quit(2); return
	root.size = Vector2i(1280,720)
	visual = DisplayServer.get_name() != "headless"
	if visual: RenderingServer.render_loop_enabled = false
	process_frame.connect(_observe)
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
		if not is_instance_valid(mission) or current_scene != mission or path != Depot.DEPOT or paused: return
		if float(mission.extraction) < 0.87: return
		first = frame
		_mark("m4_dwell")
	var transition := root.get_node("ArcMissionTransition")
	var alpha: float = transition._shade.modulate.a if transition._shade.visible else 0.0
	menu_visit = menu_visit or path == MENU
	if transition.busy and paused and alpha > 0.1:
		if path == Depot.DEPOT and not outgoing:
			outgoing = true
			_mark("m4_fade")
		elif path == FLOODWAY and alpha < 0.95 and not reveal:
			reveal = true
			var actor: Node3D = current_scene.get_node("Player")
			var camera: Camera3D = current_scene.get_node("FieldControls").camera.get_camera()
			camera_ready = camera.global_position.y > actor.global_position.y + 0.8 \
				and camera.global_position.distance_to(actor.global_position) > 1.0
			_mark("m5_reveal")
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
	samples.append({"tick":frame,"scene":path,"alpha":alpha,"paused":paused})

func _route() -> void:
	var seed := snapshot()
	if not _three_distinct(seed) or not await Depot.deploy_depot(self,3): return
	if not await Depot.drive_depot(self,false,3,_skip_capture,_unexpected_abandon): return
	if not Depot._settlement(self,"M4 pays one dispatch manifest",3): return
	var fourth := snapshot()
	if not _four_distinct(fourth): return
	for id in seed.get("receipts",{}):
		if not check(fourth.get("receipts",{}).get(id)==seed.get("receipts",{}).get(id),"unchanged paid "+id): return
	var old: WeakRef = weakref(current_scene)
	var next := get_button_named("CampaignContinue")
	if not check(next != null and next.text=="下一关" and next.has_focus() and find_settlement_return()!=null and paused and first>=0,"M4 debrief still offers both choices"): return
	_mark("m4_debrief")
	await frames(72)
	if not check(await click(next),"click real Next controls, not Return"): return
	var transition := root.get_node("ArcMissionTransition")
	var deadline := Time.get_ticks_msec()+65000
	while Time.get_ticks_msec()<deadline:
		if not transition.busy and old.get_ref()==null: break
		await frames()
		if not visual: OS.delay_msec(2)
	if not check(not transition.busy and not paused and old.get_ref()==null and current_scene.scene_file_path==FLOODWAY and not menu_visit and outgoing and reveal and camera_ready,
		"both fades with chase camera ready; no visit to the front menu",
		{"source_fade":outgoing, "destination_fade":reveal,"camera":camera_ready,"menu":menu_visit,"scene":current_scene.scene_file_path}): return
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	var active := snapshot()
	var hud: Node = mission.get_node("HUD")
	if not check(player.input_enabled and player.is_on_floor() and active.get("active",{}).get("id")=="sortie-5"
		and active.get("active",{}).get("mission_id")=="floodway_transit"
		and active.get("receipts")==fourth.get("receipts") and active.get("stash")==fourth.get("stash")
		and hud._objective()=="沿西侧高桥或东侧低桥穿越泄洪渠","grounded M5 has correct objective, no extra reward"): return
	_mark("m5_live")
	var pos := player.global_position
	push_key(KEY_W,true)
	await ticks(24)
	push_key(KEY_W,false)
	await ticks(12)
	check(pos.distance_to(player.global_position)>0.55 and snapshot().get("receipts")==fourth.get("receipts"),"normal move in M5, same rewards")
	stop = true
	if visual:
		check(samples.size()>24 and samples[0].tick==first,"subsampled uninterrupted game frames")
		for i in range(1,samples.size()):
			if samples[i].tick!=first+i*STRIDE:
				check(false,"noncontiguous visual samples")
				break
