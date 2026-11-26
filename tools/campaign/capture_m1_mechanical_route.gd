extends "res://tests/test_normal_sortie.gd"
## Continuous Movie Maker companion. Same live buttons, physics and input as M1 QA.
const APPEARANCE := preload("res://scripts/player/appearance_catalog.gd")
const ENDO := preload("res://scripts/player/endoskeleton_shell.gd")
const FPS := 30
const FRAME_SIZE := Vector2i(1280,720)
var marks: Array[Dictionary] = []
var frame_zero: int
var rendered := false
var forest_probe := false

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
		"method":"normal scene and synthetic InputEvent keyboard/mouse; not OS/device input or a full sortie; open-ground crouch only, no roof"}, "  "))
	file.close()
	print("ARC_MOVIE_RESULT|%d marks|%d failures" % [marks.size(),failures.size()])
	quit(0 if failures.is_empty() and marks.size()==(5 if forest_probe else 10) else 1)

func run() -> void:
	forest_probe="--forest-probe" in OS.get_cmdline_user_args()
	frame_zero=Engine.get_process_frames()
	rendered=DisplayServer.get_name()!="headless"
	if output.is_empty() or (not rendered and not "--headless-check" in OS.get_cmdline_user_args()):
		push_error("Set --evidence and use a renderer, or explicitly use --headless-check."); quit(2); return
	root.size=FRAME_SIZE
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	if not check(not rendered or (root.size==FRAME_SIZE and RenderingServer.render_loop_enabled), "720p continuous capture configured"):
		finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign session present"): finish(); return
	var menu := current_scene
	var start := snapshot()
	var fresh: bool = (start.get("active",{}).is_empty() and start.get("receipts",{}).is_empty()
		and start.get("character_id","") == APPEARANCE.HUMAN and APPEARANCE.active_id() == APPEARANCE.HUMAN
		and menu.status_label.text.is_empty())
	if not check(fresh, "menu has clean default human profile before mechanical selection",
		{"active":start.get("active",{}),"receipts":start.get("receipts",{}).size(),
		"character":APPEARANCE.active_id(),"status":menu.status_label.text}):
		finish(); return
	mark("menu")
	await frames(42)
	if not check(await click(menu.character_buttons[0]) and APPEARANCE.active_id() == APPEARANCE.ROBOT
		and menu.selection_summary.text.ends_with("机械骨骼"), "actual menu selected mechanical skeleton"): finish(); return
	mark("mechanical_selected")
	await frames(27)
	if not await deploy(): finish(); return
	var model := player.get_node("Model")
	var skeleton: Skeleton3D = model.skeleton
	var shell := skeleton.get_node_or_null("RobotShell")
	if not check(shell is ENDO and shell.parts.size() > 0 and skeleton.get_bone_count() > 0
		and snapshot().get("active",{}).get("character_id") == APPEARANCE.ROBOT,
		"normal M1 deployed the live mechanical shell"): finish(); return
	var rig: CameraRig=player.get_node("CameraRig")
	var camera:=rig.get_camera()
	if not check(camera!=null and camera.current,"normal player camera active"): finish(); return
	mark("forest")
	await frames(22)
	if not check(player.is_on_floor() and not player.is_crouched, "standing shoulder-camera segment"): finish(); return
	mark("standing")
	await frames(18) # Keep the full standing sample free of pickup/equip input.
	var gun: Node = mission.firearm
	await tap_key(KEY_E)
	await tap_key(KEY_5)
	if not check(gun.owns_rifle() and gun.equipped, "normal E picked up and 5 equipped authored rifle"): finish(); return
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	await frames(21)
	var aim_fov := camera.fov
	if not check(rig.is_focusing() and aim_fov < 58.0, "actual RMB enters rifle aim", {"fov":aim_fov}):
		_mouse_edge(MOUSE_BUTTON_RIGHT, false)
		finish(); return
	mark("rifle_aim")
	await frames(18)
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	if forest_probe:
		await frames(42)
		finish(); return
	await tap_key(KEY_C)
	await frames(15)
	if not check(player.is_on_floor() and player.is_crouched, "C lowered the live character on open ground"): finish(); return
	mark("open_ground_crouch")
	if not await move_to(Vector3(17.7,0,34),"crouched approach to authored supply"): finish(); return
	await tap_key(KEY_C)
	await frames(12)
	if not check(not player.is_crouched, "second C leaves crouch before pickup"): finish(); return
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
		and inventory.field_item_count()==1 and gun.owns_rifle() and gun.equipped, "Tab opened actual supply cargo and the real rifle remains equipped"):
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
	check(Engine.get_process_frames()-frame_zero >= 360 and Engine.get_process_frames()-frame_zero <= 1200,
		"route duration is at least 12 and at most 40 seconds", {"frames":Engine.get_process_frames()-frame_zero})
	finish()
