extends "res://tests/test_ridge_input.gd"
## Normal M6 menu, ground pickup and actual Backpack weapon-cell events.
const STRIDE := 5
var capture_dir := ""
var recording := false
var process_tick := 0
var captured := 0
var sample_ticks: Array[int] = []
var markers: Array[Dictionary] = []
var capture_error := OK

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--equip-capture="): capture_dir = arg.trim_prefix("--equip-capture=")
	super._initialize()

func _sample() -> void:
	if not recording or capture_dir.is_empty() or capture_error != OK: return
	process_tick += 1
	if process_tick % STRIDE != 1: return
	if captured >= 144:
		capture_error = ERR_OUT_OF_MEMORY
		return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW:
		capture_error = ERR_CANT_CREATE
		return
	capture_error = image.save_jpg(capture_dir.path_join("frame-%04d.jpg" % (captured + 1)), 0.94)
	if capture_error == OK:
		captured += 1
		sample_ticks.append(process_tick)

func _mark(name: String) -> void:
	markers.append({"name":name,"sample":captured,"process_tick":process_tick})

func _cell_double_click(cell: Control) -> void:
	var point := cell.get_global_transform_with_canvas() * (cell.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.double_click = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(2)

func _equip_through_backpack() -> bool:
	if not await _grounded(Vector3(-2.55, 0, 11.15), "south rifle pickup"): return false
	var firearm: Node3D = mission.firearm
	var hud := mission.get_node("HUD")
	var inv: Control = hud.get("_inventory")
	var before := snapshot()
	var ids: Array[String] = []
	mission.interaction_committed.connect(func(id: String): ids.append(id))
	if not check(mission.get_ui_state().get("interaction_id") == "rifle" and not firearm.owns_rifle(),
		"active ground rifle and player does not own it"): return false
	recording = true
	_mark("ground_prompt")
	await frames(26)
	await tap_key(KEY_E)
	var ammo := int(firearm.get_state().ammo)
	if not check(firearm.owns_rifle() and not bool(firearm.get_state().equipped) and ids == ["rifle"],
		"ordinary E picks up once without equipping"): return false
	_mark("pickup")
	await frames(32)
	var camera := root.get_camera_3d()
	var transform := camera.global_transform
	var position := player.global_position
	await tap_key(KEY_TAB)
	var index: int = inv.weapon_item_index("rifle")
	if not check(paused and inv.is_visible_in_tree() and index >= 0, "Backpack shows the actual picked up rifle"): return false
	_mark("backpack")
	var item: Dictionary = inv.items[index]
	var cell := inv.find_child("Cell_%d_%d_%d" % [item.grid,item.cell.x,item.cell.y], true, false) as Button
	if not check(is_instance_valid(cell) and cell.is_visible_in_tree() and not item.equipped,
		"visible unequipped rifle cell", {"grid":item.grid,"cell":str(item.cell)}): return false
	await frames(35)
	if not check(await click(cell) and int(inv.get("selected")) == index and not bool(firearm.get_state().equipped),
		"single click selects without equipping"): return false
	_mark("select")
	await frames(32)
	await _cell_double_click(cell)
	await frames(12)
	var slot: int = inv.weapon_index_for_hand("main")
	if not check(slot >= 0 and bool(firearm.get_state().equipped) and inv.items[slot].weapon_id == "rifle"
		and int(inv.items[slot].grid) == -1 and paused and ids == ["rifle"], "double-click equips actual rifle and frees the occupied cells"): return false
	_mark("equipped_in_backpack")
	await frames(45)
	await tap_key(KEY_TAB)
	await ticks(18)
	var drift := camera.global_position.distance_to(transform.origin)
	var turn := rad_to_deg(camera.global_basis.get_rotation_quaternion().angle_to(transform.basis.get_rotation_quaternion()))
	if not check(not paused and not inv.is_visible_in_tree() and player.input_enabled and root.get_camera_3d() == camera
		and player.global_position.distance_to(position) < 0.08 and drift < 0.08 and turn < 1.0,
		"close Backpack returns to the same controllable viewpoint", {"camera_m":drift,"camera_degrees":turn}): return false
	_mark("return")
	await frames(22)
	if not await _grounded(Vector3(-3.65, 0, 11.15), "resume walking with equipped rifle"): return false
	await frames(24)
	_mark("walk")
	if not check(bool(firearm.get_state().equipped) and ammo == int(firearm.get_state().ammo) and ids == ["rifle"]
		and snapshot() == before, "equipped rifle stays out while moving, no duplicate item, ammo use or settlement"):
		return false
	return true

func run() -> void:
	root.size = VIEW
	if not capture_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless" and not DirAccess.dir_exists_absolute(capture_dir)
			and DirAccess.make_dir_recursive_absolute(capture_dir) == OK, "real viewport and unused capture directory"):
			finish(); return
		RenderingServer.render_loop_enabled = false
		process_frame.connect(_sample)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	var ok := await _deploy() and await _equip_through_backpack()
	recording = false
	if not capture_dir.is_empty():
		var receipt := FileAccess.open(capture_dir.path_join("capture.json"), FileAccess.WRITE)
		if receipt != null:
			receipt.store_string(JSON.stringify({"ok":ok and failures.is_empty() and capture_error == OK, "fps":12, "stride":STRIDE,"samples":sample_ticks,"markers":markers,"renderer":RenderingServer.get_video_adapter_name(),"display":DisplayServer.get_name(),"size":[1280,800]}, "  "))
			receipt.close()
		check(ok and capture_error == OK and receipt != null and markers.size() == 7 and captured >= 30, "full continuous capture saved", {"samples":captured,"error":capture_error})
	finish()
