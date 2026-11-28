extends "res://tests/test_depot_input.gd"
## Normal Depot equipment UI using isolated earned save, existing prompts and InputEvents.
var markers: Array[Dictionary] = []
var first := 0
var rendered := false

func mark(id: String) -> void:
	var f := Engine.get_process_frames() - first
	markers.append({"id": id, "frame": f, "seconds": float(f) / 30.0})
	print("DEPOT_BACKPACK_MARK|", id, "|", f)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output, FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify({"fps": 30, "width": 1280, "height": 720, "rendered": rendered,
		"events": markers, "steps": evidence, "failures": failures,
		"method": "normal Depot entry and backpack, synthetic mouse and keyboard; no production scene/state writes"}, "  "))
	file.close()
	print("DEPOT_BACKPACK_RESULT|%d|%d|%d" % [markers.size(), evidence.size(), failures.size()])
	quit(0 if failures.is_empty() and markers.size() == 9 else 1)

func double_click_item(slot: Button) -> void:
	var p := slot.get_global_transform_with_canvas() * (slot.size * 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.position = p
		e.global_position = p
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.double_click = down
		Input.parse_input_event(e)
		await frames(3)

func perform() -> bool:
	var camera := root.get_camera_3d()
	if not check(camera != null and camera.current, "live Depot camera active"): return false
	mark("depot")
	await frames(16)
	if not await move_to(Vector3(-2.55, 0, 11.15), "normal rifle pickup", 0.30): return false
	var gun: Node3D = mission.firearm
	var hint: Dictionary = mission.get_ui_state()
	if not check(hint.get("interaction_id") == "rifle" and hint.get("interaction_ready") and not gun.owns_rifle(),
		"ordinary pickup prompt identifies original rifle", {"hint": hint.get("interaction_id")}): return false
	mark("pickup")
	await frames(22)
	await tap_key(KEY_E)
	if not check(gun.owns_rifle() and not gun.equipped, "one E acquires rifle without equipping"): return false
	mark("acquired")
	await frames(12)
	await tap_key(KEY_TAB)
	var hud := mission.get_node("HUD")
	var bag: Control = hud.get("_inventory")
	var index: int = bag.weapon_item_index("rifle")
	if not check(paused and bag.is_visible_in_tree() and index >= 0, "normal Tab opens actual populated backpack"): return false
	mark("backpack")
	await frames(30)
	var item: Dictionary = bag.items[index]
	var cell: Vector2i = item.cell
	var slot := bag.find_child("Cell_%d_%d_%d" % [item.grid, cell.x, cell.y], true, false) as Button
	if not check(slot != null and await click(slot) and bag.selected == index and str(bag.selected_info.text).contains("训练步枪"),
		"click real rifle cell and inspect its details"): return false
	if not check(not gun.equipped, "first click only selects"): return false
	mark("selected")
	await frames(50)
	await double_click_item(slot)
	await frames(11)
	if not check(bag.is_visible_in_tree() and mission.firearm.equipped and bag.weapon_slot_labels["main"].text == "已装备",
		"double click equips rifle into actual main slot"): return false
	mark("equipped")
	await frames(55)
	await tap_key(KEY_TAB)
	if not check(not paused and not bag.is_visible_in_tree() and camera == root.get_camera_3d() and player.input_enabled,
		"Tab returns to same camera with controls live"): return false
	mark("resumed")
	var gun_state: Dictionary = gun.get_state()
	if not check(int(gun_state.get("ammo", -1)) == 24 and int(gun_state.get("reserve", -1)) == 96, "no ammo changes on bag equip"): return false
	if not await move_to(Vector3(-2.0, 0, 8.5), "resume normal movement with rifle", 0.35): return false
	if not _pending([], "backpack actions do not advance objectives or pay"): return false
	mark("walk")
	await frames(22)
	return true

func run() -> void:
	first = Engine.get_process_frames()
	rendered = DisplayServer.get_name() != "headless"
	if output.is_empty() or (not rendered and not "--headless-check" in OS.get_cmdline_user_args()): quit(2); return
	if not check(not rendered or (root.size == Vector2i(1280, 720) and RenderingServer.render_loop_enabled), "real 720p window"):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	mark("menu")
	await frames(28)
	if await deploy_depot(): await perform()
	finish()
