extends "res://tests/test_normal_sortie.gd"
## Bounded viewport capture of one actual M1 success with ordinary synthetic input.
const FPS := 30
const FRAME_SIZE := Vector2i(1280,720)
var marks: Array[Dictionary] = []
var frame_zero: int
var rendered := false
var frame_dir := ""
var sample_count := 0
var record_error := ""
const MAX_SAMPLES := 600

func _sample() -> void:
	var simulation_frame := Engine.get_process_frames() - frame_zero
	if simulation_frame % 3 != 0 or not record_error.is_empty(): return
	if sample_count >= MAX_SAMPLES:
		record_error = "sample cap exceeded"
		return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != FRAME_SIZE:
		record_error = "missing expected viewport at frame %d" % simulation_frame
		return
	if image.save_jpg(frame_dir.path_join("m1-%04d.jpg" % sample_count), 0.91) != OK:
		record_error = "could not save viewport at frame %d" % simulation_frame
		return
	sample_count += 1

func mark(id: String) -> void:
	var frame := Engine.get_process_frames()
	var offset := frame - frame_zero
	marks.append({"id":id,"frame":offset,"seconds":float(offset)/FPS,"engine_process_frame":frame})
	print("ARC_MOVIE_MARK|",id,"|",offset)

func finish() -> void:
	if rendered and process_frame.is_connected(_sample):
		process_frame.disconnect(_sample)
		check(record_error.is_empty() and sample_count >= 250, "continuous sample budget",
			{"samples":sample_count,"error":record_error})
	for k: Key in keys.keys(): push_key(k, false)
	var receipt := frame_dir.path_join("route.json") if rendered else output
	var file := FileAccess.open(receipt,FileAccess.WRITE)
	if file == null:
		quit(2); return
	file.store_string(JSON.stringify({"schema":2,"fps":FPS,"width":FRAME_SIZE.x,"height":FRAME_SIZE.y,
		"sample_count":sample_count,"sample_rate":10,"rendered":rendered,"engine":Engine.get_version_info().get("string",""),"events":marks,
		"steps":evidence,"failures":failures,"frames":Engine.get_process_frames()-frame_zero,
		"method":"normal scene and synthetic InputEvent keyboard/mouse; not OS/device input; complete first M1 success only"}, "  "))
	file.close()
	print("ARC_MOVIE_RESULT|%d marks|%d failures" % [marks.size(),failures.size()])
	quit(0 if failures.is_empty() and marks.size()==13 else 1)

func _reserve_frame_dir() -> bool:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frame-dir="): frame_dir = arg.trim_prefix("--frame-dir=")
	# Nonrecursive mkdir rejects existing paths, including an empty prior take.
	if not frame_dir.is_absolute_path() or DirAccess.make_dir_absolute(frame_dir) != OK:
		push_error("Use a new absolute --frame-dir with an existing writable parent.")
		return false
	return true

func run() -> void:
	if "--capture-dir-preflight" in OS.get_cmdline_user_args():
		quit(0 if _reserve_frame_dir() else 2)
		return
	frame_zero=Engine.get_process_frames()
	rendered=DisplayServer.get_name()!="headless"
	if not rendered and (output.is_empty() or not "--headless-check" in OS.get_cmdline_user_args()):
		push_error("Headless mode needs --headless-check and --evidence."); quit(2); return
	root.size=FRAME_SIZE
	if rendered:
		if not _reserve_frame_dir():
			quit(2); return
		RenderingServer.render_loop_enabled = false
		process_frame.connect(_sample)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	if not check(not rendered or (root.size==FRAME_SIZE and not RenderingServer.render_loop_enabled), "720p continuous capture configured"):
		finish(); return
	mark("menu")
	await frames(42)
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(campaign != null and snapshot().get("active",{}).is_empty(), "started from new isolated profile"):
		finish(); return
	if not await deploy(): finish(); return
	var rig: CameraRig=player.get_node("CameraRig")
	var camera:=rig.get_camera()
	if not check(camera!=null and camera.current,"normal player camera active"): finish(); return
	mark("forest")
	await frames(39)
	if not await move_to(Vector3(17.7,0,34),"first authored supply"): finish(); return
	await frames(28)
	if not await interact("supply_a"): finish(); return
	mark("picked_up")
	await frames(32)
	await tap_key(KEY_TAB)
	var hud: Node=mission.get_node("HUD")
	var inventory: Control=hud.get("_inventory")
	var item_index: int=inventory.field_item_index("supply_a")
	if not check(paused and hud.get("_menu")=="inventory" and inventory.visible and item_index>=0
		and inventory.field_item_count()==1, "Tab opened existing inventory with one real picked-up supply"):
		finish(); return
	mark("inventory")
	await frames(33)
	var item: Dictionary=inventory.get("items")[item_index]
	var cargo_cell: Control
	for cell: Control in inventory.get("cells"):
		if cell.get("grid_id")==item.grid and cell.get("cell")==item.cell:
			cargo_cell=cell; break
	if not check(await click(cargo_cell), "normal mouse click addressed actual cargo cell"):
		finish(); return
	if not check(int(inventory.get("selected"))==item_index and inventory.get("selected_info").text.contains("任务物品"),
		"clicked real cargo, not the sample inventory slots"):
		finish(); return
	mark("selected")
	await frames(62)
	await tap_key(KEY_TAB)
	if not check(not paused and not inventory.visible and current_scene==mission and camera.current
		and rig.get_camera()==camera and player.input_enabled and mission.cargo==1 and not mission.completed,
		"Tab returned to same live player camera and retained cargo without settling"):
		finish(); return
	mark("resumed")
	await frames(30)
	for step: Array in [[Vector3(17.2,0,31), "battery"],
		[Vector3(17.8,0,27.7), "supply_b"], [Vector3(21.4,0,19.5), "console", 88]]:
		if not await move_to(step[0],step[1]) or not await interact(step[1], int(step[2]) if step.size() == 3 else 2):
			finish(); return
		mark(str(step[1]))
		await frames(25)
	if not await move_to(mission.EXIT_CENTER, "north extraction", 0.65): finish(); return
	if not check(mission.extraction > 0.0 and mission.extraction < 1.0 and not paused
		and not snapshot().get("active",{}).is_empty(), "entered live exit countdown without instant settlement"):
		finish(); return
	mark("exit_countdown")
	for i in 260:
		if mission.completed and paused: break
		await ticks()
	if not check(mission.completed and mission.extraction>=1.0 and paused, "ordinary exit dwell completed just one sortie"):
		finish(); return
	if not check_profile("extracted", 1): finish(); return
	var view: Node = mission.get_node("HUD")
	if not check(view.get("_menu")=="settlement" and find_settlement_return()!=null, "actual settlement panel and Return visible"):
		finish(); return
	mark("settlement")
	await frames(80)
	if not await return_after_settlement(): finish(); return
	mark("returned_menu")
	var menu := current_scene
	if not check(menu.status_label.text.contains("成功撤离") and menu.entries.any(func(e): return e.get("mission_id")=="pine_relay"),
		"returned normal menu shows saved outcome and unlocked M2"): finish(); return
	await frames(58)
	mark("last_menu")
	await frames(9)
	finish()
