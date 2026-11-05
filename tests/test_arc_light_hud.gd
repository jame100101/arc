extends SceneTree
## Actual input and mission logic. Teleport is used only to arrange visual fixtures;
## the independent FIELD route regression covers traversal without teleportation.
var mission: Node3D
var hud: CanvasLayer
var failures := 0
var assertions := 0
var keys := {}
var pad := {}
var output := "res://artifacts/arc-light"
var audio_nodes_seen: Array[String] = []
var capture_on_demand := false
func _initialize() -> void:
	node_added.connect(func(node: Node):
		if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
			audio_nodes_seen.append(str(node.name)))
	run.call_deferred()
func tick(n := 1) -> void:
	for i in n:
		await process_frame
func physics(n := 1) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool, description: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|")+description)
func key(code: Key, down: bool) -> void:
	if keys.get(code,false) == down: return
	keys[code] = down
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code,true)
	await tick(2)
	key(code,false)
	await tick(3)
func joy(code: JoyButton, down: bool) -> void:
	pad[code] = down
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = down
	Input.parse_input_event(event)
func joy_tap(code: JoyButton) -> void:
	joy(code,true)
	await tick(2)
	joy(code,false)
	await tick(3)
func point(design: Vector2) -> Vector2:
	return hud._draw_origin+design*hud._draw_scale
func move_mouse(design: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point(design)
	event.global_position = event.position
	event.relative = Vector2(2,0)
	Input.parse_input_event(event)
func mouse_button(design: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point(design)
	event.global_position = event.position
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	event.pressed = down
	Input.parse_input_event(event)
func place(position: Vector3) -> void:
	mission.player.teleport(position,0.0)
	await physics(8)
func screenshot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	if capture_on_demand:
		RenderingServer.force_draw()
	else:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output+"/"+name+".png") == OK,"Rendered "+name)
func has_audio(node: Node) -> bool:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D: return true
	for child in node.get_children():
		if has_audio(child): return true
	return false
func hold_pickup(position: Vector3) -> void:
	await place(position)
	key(KEY_E,true)
	await physics(84)
	key(KEY_E,false)
	await physics(3)
func run() -> void:
	root.size = Vector2i(1920,1080)
	for arg in OS.get_cmdline_user_args():
		if arg == "--capture-on-demand":
			capture_on_demand = true
			RenderingServer.set_render_loop_enabled(false)
		if arg == "--720":
			root.size = Vector2i(1280,720)
			output += "/720p"
	DirAccess.make_dir_recursive_absolute(output)
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	hud = mission.get_node("HUD")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics(12)
	var source := FileAccess.get_file_as_string("res://scripts/ui/field_hud.gd")
	for name in ["_draw_mission","_draw_footer","_target","_draw_extraction","_draw_guide","_draw_completed"]:
		var body := source.get_slice("func "+name+"(",1).get_slice("\nfunc ",0)
		check(not body.contains("_soft_backing("),"Transparent scene layer: "+name)
	check(hud.FIELD_PROMPT_SIZE.x*hud.FIELD_PROMPT_SIZE.y < 284*101*0.28,"Prompt reserved bounds reduced by over 72 percent")
	check(hud._interaction_phase == "navigation" and not mission.get_ui_state().interaction_ready,"Distant target has locator without actionable key")
	await screenshot("01-world-navigation")
	await place(Vector3(4.5,0,-14.3))
	check(hud._interaction_phase == "blocked" and mission.get_ui_state().interaction_kind == "console","Console displays actual unmet requirements")
	key(KEY_E,true)
	await physics(8)
	key(KEY_E,false)
	check(not mission.powered and mission._hold == 0,"Blocked console cannot be activated")
	await screenshot("02-console-locked")
	await place(Vector3(-5.3,0,5.5))
	check(hud._interaction_phase == "ready" and mission.get_ui_state().interaction_id == "supply_a","Approach inside reach exposes correct contextual key")
	await screenshot("03-supply-ready")
	key(KEY_E,true)
	await physics(31)
	check(hud._interaction_phase == "holding" and mission.get_ui_state().interaction_progress > 0.2,"E starts real hold progress")
	await screenshot("04-supply-holding")
	key(KEY_E,false)
	await physics(3)
	check(mission._hold == 0 and mission.cargo == 0,"Release cancels hold without collecting")
	check(hud._toast.begins_with("交互已取消"),"Cancelled hold shows short state feedback")
	key(KEY_E,true)
	await physics(20)
	await place(Vector3(0,0,10))
	check(mission._hold == 0 and not mission.get_ui_state().interaction_ready,"Leaving reach clears progress and actionable key")
	key(KEY_E,false)
	await physics(2)
	await place(Vector3(-5.3,0,5.5))
	key(KEY_E,true)
	await physics(25)
	await tap(KEY_ESCAPE)
	check(paused and hud._menu == "pause" and mission._hold == 0,"Pause cancels in-flight hold rather than freezing it")
	var before: Vector3 = mission.player.global_position
	key(KEY_W,true)
	await tick(5)
	check(mission.player.global_position.is_equal_approx(before) and not mission.player.input_enabled,"Menu isolates movement input")
	key(KEY_W,false)
	await screenshot("05-pause-settings")
	move_mouse(Vector2(200,490))
	await tick(4)
	check(hud._buttons[0].is_hovered(),"Native pointer hover is live")
	await screenshot("06-button-hover")
	mouse_button(Vector2(200,490),true)
	await tick(3)
	check(hud._buttons[0].is_pressed(),"Native pressed state is live")
	await screenshot("07-button-active")
	move_mouse(Vector2(600,600))
	mouse_button(Vector2(600,600),false)
	await tick(3)
	await tap(KEY_ESCAPE)
	await physics(85)
	check(mission.cargo == 0 and mission._hold == 0,"Still-held E cannot finish after resume until released")
	check(hud._interaction_phase == "waiting_release" and mission.get_ui_state().interaction_requires_release,"HUD explains release lock instead of showing a dead action")
	await screenshot("13-release-required")
	key(KEY_E,false)
	await physics(2)
	await tap(KEY_ESCAPE)
	key(KEY_E,true)
	await tick(3)
	await tap(KEY_ESCAPE)
	await physics(85)
	check(mission.cargo == 0 and mission._hold == 0,"New E press inside menu cannot leak into gameplay")
	key(KEY_E,false)
	await physics(2)
	key(KEY_E,true)
	await physics(84)
	key(KEY_E,false)
	await physics(3)
	check(mission.cargo == 1 and hud._toast.begins_with("物资 +1"),"Fresh E hold collects once and reports true success")
	await screenshot("08-pickup-confirmed")
	key(KEY_E,true)
	await physics(80)
	key(KEY_E,false)
	check(mission.cargo == 1,"Repeated hold cannot duplicate pickup")
	await joy_tap(JOY_BUTTON_DPAD_UP)
	check(hud._using_pad and hud._guide,"D-pad Up opens controller guide")
	await screenshot("09-controller-guide")
	await joy_tap(JOY_BUTTON_BACK)
	check(paused and hud._inventory.visible,"Controller View opens preserved inventory")
	check(hud._inventory.items.size()-hud._inventory.field_item_count() == 23 and hud._inventory.cells.size() == 252,"Previously delivered inventory remains intact")
	await screenshot("14-inventory-preserved")
	await joy_tap(JOY_BUTTON_B)
	check(not paused and not hud._inventory.visible,"Controller B closes inventory")
	await joy_tap(JOY_BUTTON_START)
	check(paused and hud._buttons[0].has_focus(),"Controller Start opens menu with usable focus")
	await joy_tap(JOY_BUTTON_A)
	check(not paused,"Controller A activates focused Resume")
	await tap(KEY_H)
	check(not hud._using_pad,"Keyboard input restores keyboard hints")
	await hold_pickup(Vector3(7,1.5,-4.5))
	await place(Vector3(-5.5,0,-9.4))
	joy(JOY_BUTTON_X,true)
	await physics(25)
	check(mission._hold > 0 and hud._using_pad,"Controller X starts real world hold interaction")
	joy(JOY_BUTTON_X,false)
	await physics(3)
	check(mission._hold == 0 and not mission.battery,"Controller X release cancels without collecting")
	joy(JOY_BUTTON_X,true)
	await physics(84)
	joy(JOY_BUTTON_X,false)
	await physics(3)
	check(mission.cargo == 2 and mission.battery,"Existing supply and battery objects fill real task requirements")
	await place(Vector3(4.5,0,-14.3))
	check(hud._interaction_phase == "ready","Console becomes actionable only after requirements")
	key(KEY_E,true)
	await physics(30)
	await screenshot("10-console-powering")
	await physics(54)
	key(KEY_E,false)
	await physics(120)
	check(mission.powered and mission._door.position.y >= 5.8,"Real console interaction opens actual gate")
	await place(Vector3(0,0,-24))
	await physics(70)
	check(mission.extraction > 0 and not hud._should_show_target(),"Extraction countdown replaces target locator")
	await screenshot("11-extraction-countdown")
	await place(Vector3(0,0,-20))
	check(mission.extraction == 0,"Leaving extraction zone cancels countdown")
	await place(Vector3(0,0,-24))
	await physics(250)
	check(mission.completed and not hud._should_show_target(),"Four-second dwell completes actual mission")
	await screenshot("12-extraction-success")
	check(not has_audio(mission) and audio_nodes_seen.is_empty(),"No audio nodes added across the entire interaction run")
	await tap(KEY_ENTER)
	check(not mission.completed and mission.cargo == 0 and not mission.powered,"Enter restarts actual mission after completion")
	check(audio_nodes_seen.is_empty(),"Restart does not introduce an audio node")
	check(hud._field_font != hud._latin and hud._field_font.fallbacks[0] != hud._font,"Bold field face remains isolated from pause and inventory type")
	print("ARC_LIGHT_INTERACTION_RESULT|assertions=%d|failures=%d|display=%s" % [assertions,failures,DisplayServer.get_name()])
	paused = false
	quit(1 if failures else 0)
