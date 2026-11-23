extends SceneTree
## Real input, real geometry, and the actual pickup-to-grid inventory bridge.
var failures := 0
var assertions := 0
var mission: Node3D
var hud: CanvasLayer
var inventory: Control
var audio_nodes: Array[String] = []
var output := "res://artifacts/live-field-data/integration"
func _initialize() -> void:
	node_added.connect(func(node: Node):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: audio_nodes.append(str(node.name)))
	run.call_deferred()
func check(ok: bool, title: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|")+title)
func frames(n := 3) -> void:
	for i in n: await process_frame
func physics(n := 3) -> void:
	for i in n:
		await physics_frame
		await process_frame
func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code,true)
	await frames()
	key(code,false)
	await frames()
func joy(code: JoyButton) -> void:
	for down in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = code
		event.pressed = down
		Input.parse_input_event(event)
		await frames()
func capture(title: String) -> void:
	if DisplayServer.get_name() == "headless": return
	# Flush queued UI-node replacement/deletion before drawing the saved frame.
	await frames(3)
	RenderingServer.force_draw()
	check(root.get_texture().get_image().save_png(output+"/"+title+".png") == OK,"Rendered "+title)
func place(pos: Vector3, yaw := 0.0) -> void:
	mission.player.teleport(pos,yaw)
	await physics(10)
func collect(pos: Vector3) -> void:
	await place(pos)
	key(KEY_E,true)
	await physics(84)
	key(KEY_E,false)
	await physics(3)
func mouse(design: Vector2, down: bool) -> void:
	var p: Vector2 = inventory.canvas.position+design*inventory.canvas.scale
	var event := InputEventMouseButton.new()
	event.position = p
	event.global_position = p
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	Input.parse_input_event(event)
func drag(from: Vector2,to: Vector2) -> void:
	mouse(from,true)
	await frames(2)
	for i in range(1,9):
		var event := InputEventMouseMotion.new()
		event.position = inventory.canvas.position+from.lerp(to,i/8.0)*inventory.canvas.scale
		event.global_position = event.position
		event.relative = (to-from)*inventory.canvas.scale/8.0
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(event)
		await frames(2)
	mouse(to,false)
	await frames(4)
func run() -> void:
	root.size = Vector2i(1920,1080)
	if "--720" in OS.get_cmdline_user_args():
		root.size = Vector2i(1280,720)
		output += "/720p"
	DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name() != "headless": RenderingServer.set_render_loop_enabled(false)
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics(16)
	hud = mission.get_node("HUD")
	inventory = hud._inventory
	var instruments: RefCounted = hud._instruments
	check(hud._minimap_visible and hud._status_visible,"Map and live status start visible")
	var live: Dictionary = instruments.combat_values(mission.get_ui_state())
	var vitals: Dictionary = mission.get_player_stats()
	check(live.connected and is_equal_approx(live.health_ratio, float(vitals.health) / float(vitals.max_health))
		and is_equal_approx(live.energy_ratio, float(vitals.energy) / float(vitals.max_energy)),
		"Current status uses live health and stamina without a portrait dependency")
	check(instruments._map_image.texture == instruments._map_viewport.get_texture(),"Circular terrain comes from the actual scene viewport")
	var art_source := FileAccess.get_file_as_string("res://scripts/ui/field_instruments.gd")
	check(not art_source.contains("TERRAIN_EXAMPLE") and not art_source.contains("player-portrait-reference.png"),"Scene texture and status bars use real game sources, not preview examples")
	check(not art_source.contains("func _panel(") and not art_source.contains("velocity.normalized()"),"Wrong rectangular cards, stick figure and teal velocity stroke are removed")
	check(instruments.map_ready and instruments.world_bounds == Rect2(-15,-29,30,46),"Map bounds derive from the real foundation BoxMesh")
	check(instruments.marker_inside_circle(mission._targets[0].point),"Nearby real supply marker is inside circular view")
	check(not instruments.marker_inside_circle(mission.EXIT_CENTER),"Distant extraction is clipped from circular view")
	var map_rect: Rect2 = instruments.map_rect()
	check(is_equal_approx(map_rect.size.x/map_rect.size.y,1.0),"Reference minimap uses a circular bounding square")
	check(instruments.world_to_map(mission.player.global_position+Vector3(0,0,-13)).is_equal_approx(map_rect.get_center()-Vector2(0,map_rect.size.y*0.25)),"World -Z maps north with uniform live meter scale")
	check(instruments.world_to_map(mission.player.global_position+Vector3(13,0,13)).is_equal_approx(map_rect.get_center()+map_rect.size*0.25),"Southeast relative world offset preserves equal X/Z scale")
	check(instruments.facing_direction().is_equal_approx(Vector2.UP),"Initial character body heading points north")
	check(hud._safe_prompt_position(Vector2(1080,150)).x < 900,"Context prompt stays clear of minimap")
	check(hud._safe_prompt_position(instruments.STATUS_PANEL.position + Vector2(12,16)).x < 900,"Context prompt stays clear of current lower-right status")
	check(instruments.motion_caption(mission.player.get_debug_info()) == "站立","Person status uses actual stationary state")
	check(inventory.field_item_count() == 0 and inventory.items.size() == 23,"Empty real task inventory is separate from 23 existing examples")
	await capture("01-minimap-status")
	var before: Vector3 = mission.player.global_position
	var map_before: Vector2 = instruments.world_to_map(mission._targets[0].point)
	key(KEY_W,true)
	await physics(40)
	check(mission.player.global_position.distance_to(before) > 1.0,"Player actually moves under W input")
	check(instruments.world_to_map(mission._targets[0].point).y > map_before.y and instruments.world_to_map(mission.player.global_position).is_equal_approx(map_rect.get_center()),"Real northward movement translates map targets while player stays centered")
	check(mission.player.move_velocity.length() > 0.2 and instruments.motion_caption(mission.player.get_debug_info()) == "移动","Person status reflects actual movement, no fabricated health")
	key(KEY_SHIFT,true)
	await physics(25)
	check(mission.player.is_sprinting,"Actual sprint state is available to compact person status")
	await capture("02-moving-sprinting")
	key(KEY_SHIFT,false)
	key(KEY_W,false)
	await physics(20)
	await tap(KEY_C)
	check(instruments.motion_caption(mission.player.get_debug_info()) == "蹲伏","Crouch changes actual status caption")
	await tap(KEY_C)
	await place(Vector3(0,0,11),PI/2)
	check(instruments.facing_direction().distance_to(Vector2.LEFT) < 0.02,"Westward body facing maps left, independently of Node rotation")
	await capture("03-heading-west")
	await tap(KEY_M)
	check(not hud._minimap_visible and hud._status_visible,"M hides only minimap")
	await tap(KEY_K)
	check(not hud._minimap_visible and not hud._status_visible,"K independently hides person status")
	await capture("04-instruments-hidden")
	await joy(JOY_BUTTON_DPAD_RIGHT)
	await joy(JOY_BUTTON_DPAD_LEFT)
	check(hud._minimap_visible and hud._status_visible,"Controller right/left restore compact instruments")
	await tap(KEY_TAB)
	var map_setting: bool = hud._minimap_visible
	var status_setting: bool = hud._status_visible
	await tap(KEY_M)
	await tap(KEY_K)
	check(paused and hud._menu == "inventory" and hud._minimap_visible == map_setting and hud._status_visible == status_setting,"Instrument toggles do not leak through inventory menu")
	await tap(KEY_TAB)
	# Intentionally collect B before A to prove the bridge uses IDs, not counts.
	await collect(Vector3(7,1.5,-4.5))
	check(mission.cargo == 1 and inventory.field_item_index("supply_b") >= 0 and inventory.field_item_index("supply_a") < 0,"Actual B pickup enters inventory with correct object identity")
	check(instruments.live_markers(mission.get_ui_state()).all(func(marker): return marker.id != "supply_b"),"Collected B disappears from actual circular map markers")
	await tap(KEY_TAB)
	check(paused and inventory.visible and inventory.field_item_count() == 1,"Tab opens the same inventory with actual collected cargo")
	var id: int = inventory.field_item_index("supply_b")
	inventory.select_item(id)
	check(inventory.selected_info.text.contains("任务物品") and not inventory.selected_info.text.contains("示例物品"),"Real cargo detail is explicitly distinguished from sample loot")
	await capture("05-live-cargo-inventory")
	# Grid 3 is now the real weapon bag; task cargo retains native drag in grid 4.
	await drag(Vector2(1303,310),Vector2(1712,818))
	id = inventory.field_item_index("supply_b")
	check(inventory.items[id].grid == 4 and inventory.items[id].cell == Vector2i.ZERO,"Native mouse drag moves the actual task item across existing grids")
	check(inventory.quick_transfer(id),"Actual task item uses existing quick-transfer path")
	var saved_grid: int = inventory.items[id].grid
	var saved_cell: Vector2i = inventory.items[id].cell
	await tap(KEY_TAB)
	await tap(KEY_TAB)
	id = inventory.field_item_index("supply_b")
	check(inventory.items[id].grid == saved_grid and inventory.items[id].cell == saved_cell,"Actual item placement persists across close/reopen")
	await capture("06-cargo-transfer")
	await tap(KEY_TAB)
	await collect(Vector3(-5.3,0,5.5))
	await collect(Vector3(-5.5,0,-9.4))
	check(mission.cargo == 2 and mission.battery and inventory.field_item_count() == 3,"Both real supplies and battery appear exactly once")
	check(instruments.live_markers(mission.get_ui_state()).all(func(marker): return not marker.id in ["supply_a","supply_b","battery"]),"All collected supply and battery markers are removed")
	await tap(KEY_TAB)
	check(inventory.move_item(inventory.field_item_index("battery"),4,Vector2i(2,2)),"Actual battery can move to a different backpack before installation")
	await capture("07-full-mission-cargo")
	await tap(KEY_TAB)
	await collect(Vector3(4.5,0,-14.3))
	check(mission.powered and inventory.field_item_index("battery") < 0 and inventory.field_item_count() == 2,"Installing battery consumes its actual inventory entry")
	check(inventory.field_item_index("supply_a") >= 0 and inventory.field_item_index("supply_b") >= 0,"Consuming battery does not delete collected supplies")
	await physics(120)
	check(instruments.live_markers(mission.get_ui_state()).all(func(marker): return marker.id != "console"),"Powered console marker disappears from the live circular map")
	await capture("08-powered-map-status")
	await tap(KEY_TAB)
	await capture("09-battery-consumed-inventory")
	await tap(KEY_TAB)
	hud._restart()
	await physics(8)
	check(inventory.field_item_count() == 0 and inventory.items.size() == 23,"Restart clears actual cargo while retaining all reference items")
	check(mission.cargo == 0 and not mission.battery and not mission.powered,"Actual mission data resets with inventory")
	check(audio_nodes.is_empty(),"No audio player created throughout movement, toggles, inventory, pickups and restart")
	print("FIELD_INSTRUMENTS_RESULT|assertions=%d|failures=%d|display=%s" % [assertions,failures,DisplayServer.get_name()])
	paused = false
	quit(1 if failures else 0)
