extends "res://tests/test_ridge_input.gd"
## One uninterrupted sample window on the normal failure route.
var taking := false
var first_frame := -1
var samples: Array[Dictionary] = []
var p_before: Dictionary = {}

func _sample_frame() -> void:
	var scene := current_scene
	var frame := Engine.get_process_frames()
	var world := is_instance_valid(scene) and scene.scene_file_path == RIDGE and is_instance_valid(mission) and scene == mission
	var hp := int(_state().hp) if world else -1
	if not taking:
		if not world or paused or hp > 20 or hp <= 0: return
		taking = true
		first_frame = frame
	if (frame - first_frame) % 3 != 0: return
	if samples.size() >= 600:
		check(false,"continuous capture exceeded 60 seconds")
		taking=false
		process_frame.disconnect(_sample_frame)
		return
	RenderingServer.force_draw()
	var shot := root.get_texture().get_image()
	var index := samples.size()
	if shot == null or shot.get_size() != VIEW or shot.save_png(output.get_base_dir().path_join("%04d.png"%index)) != OK:
		check(false,"failed to save continuous game sample %d"%index)
		process_frame.disconnect(_sample_frame)
		return
	var hud := mission.get_node("HUD") if world else null
	samples.append({"idx":index,"frame":frame,"scene":scene.scene_file_path if is_instance_valid(scene) else "",
		"hp":hp,"paused":paused,"menu":str(hud.get("_menu")) if hud else "",
		"sortie":str(snapshot().get("active",{}).get("id",""))})

func _capture(file: String) -> bool:
	if file == "03-ridge-failure.png":
		await frames(36)
	return true

func return_after_settlement() -> bool:
	var ok := await super.return_after_settlement()
	if ok: await frames(18)
	return ok

func run() -> void:
	root.size=VIEW
	if not check(DisplayServer.get_name()!="headless","actual rendered cloud engine"):finish();return
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	p_before=snapshot()
	process_frame.connect(_sample_frame)
	mode="failure"
	var ok := false
	if await _deploy():ok=await _enemy_failure()
	if ok:await frames(27)
	if process_frame.is_connected(_sample_frame):process_frame.disconnect(_sample_frame)
	var active: Dictionary=snapshot().get("active",{})
	var receipts: Dictionary=snapshot().get("receipts",{})
	var failed: Dictionary=receipts.get("sortie-6",{})
	check(ok and active.get("id")=="sortie-7" and receipts.size()==6 and failed.get("outcome")=="failed"
		and failed.get("rewards",{}).is_empty(),"normal failure unpaid, distinct new sortie")
	for id in p_before.get("receipts",{}):
		check(p_before.receipts[id]==receipts.get(id),"prior receipt unchanged: "+str(id))
	check(samples.size()>20 and samples.front().hp>0 and samples.back().hp==1350,"continuous tail begins alive and ends restored")
	check(samples.any(func(x):return x.hp==0 and x.menu=="settlement") and samples.any(func(x):return x.scene==MENU),
		"recorded both failed debrief and main menu")
	var out := FileAccess.open(output.get_base_dir().path_join("frames.json"),FileAccess.WRITE)
	out.store_string(JSON.stringify({"adapter":RenderingServer.get_video_adapter_name(),
		"sample_hz":10,"samples":samples,"profile":snapshot()},"  "))
	out.close()
	finish()
