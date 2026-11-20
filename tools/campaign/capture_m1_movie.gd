extends "res://tests/test_normal_sortie.gd"
## Continuous Movie Maker companion. Same live buttons, physics and input as M1 QA.
const FPS := 30
const FRAME_SIZE := Vector2i(1280,720)
var marks: Array[Dictionary] = []
var frame_zero: int
var rendered := false

func mark(id: String) -> void:
	var frame := Engine.get_process_frames()
	var offset := frame - frame_zero
	marks.append({"id":id,"frame":offset,"seconds":float(offset)/FPS,"engine_process_frame":frame})
	print("ARC_MOVIE_MARK|",id,"|",offset)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		quit(2); return
	file.store_string(JSON.stringify({"schema":1,"fps":FPS,"width":FRAME_SIZE.x,"height":FRAME_SIZE.y,
		"rendered":rendered,"engine":Engine.get_version_info().get("string",""),"events":marks,
		"steps":evidence,"failures":failures,"frames":Engine.get_process_frames()-frame_zero,
		"method":"normal scene and synthetic InputEvent keyboard/mouse; not OS/device input or a full sortie"}, "  "))
	file.close()
	print("ARC_MOVIE_RESULT|%d marks|%d failures" % [marks.size(),failures.size()])
	quit(0 if failures.is_empty() and marks.size()==6 else 1)

func run() -> void:
	frame_zero=Engine.get_process_frames()
	rendered=DisplayServer.get_name()!="headless"
	if output.is_empty() or (not rendered and not "--headless-check" in OS.get_cmdline_user_args()):
		push_error("Set --evidence and use a renderer, or explicitly use --headless-check."); quit(2); return
	root.size=FRAME_SIZE
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	if not check(not rendered or (root.size==FRAME_SIZE and RenderingServer.render_loop_enabled), "720p continuous capture configured"):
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
	if not await move_to(Vector3(17.2,0,31),"continued toward the next authored pickup"): finish(); return
	await frames(44)
	check(Engine.get_process_frames()-frame_zero >= 360 and Engine.get_process_frames()-frame_zero <= 660,
		"route duration is at least 12 and at most 22 seconds", {"frames":Engine.get_process_frames()-frame_zero})
	finish()
