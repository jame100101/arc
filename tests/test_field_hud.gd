extends SceneTree
## Headless behavioral contract; pixel review is a separate render test.
var errors := 0
func check(value: bool, description: String) -> void:
	if not value:
		errors += 1
		push_error(description)
	else: print("PASS ", description)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene := Node3D.new()
	root.add_child(scene)
	var hud = load("res://scripts/ui/field_hud.gd").new()
	scene.add_child(hud)
	await process_frame
	check(not hud._debug, "Developer metrics hidden by default")
	check(not hud._guide, "Controls guide collapses by default")
	check(hud.process_mode == Node.PROCESS_MODE_ALWAYS, "HUD remains interactive while paused")
	hud._open_menu("pause")
	check(paused, "Pause actually pauses SceneTree")
	check(hud._buttons.size() == 2, "Pause has Resume and Restart")
	hud._open_menu("inventory")
	check(paused and hud._inventory.visible and is_instance_valid(hud._inventory.close_button), "Inventory pauses and has close button")
	hud._open_menu("")
	check(not paused and hud._menu.is_empty(), "Close resumes the world")
	check(hud._surface.mouse_filter == Control.MOUSE_FILTER_IGNORE, "No invisible control intercepts gameplay")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_TAB
	event.pressed = true
	hud._input(event)
	check(hud._menu == "inventory", "Tab opens inventory")
	hud._input(event)
	check(hud._menu.is_empty(), "Tab closes inventory")
	event.physical_keycode = KEY_ESCAPE
	hud._input(event)
	check(hud._menu == "pause", "ESC opens pause")
	hud._input(event)
	check(hud._menu.is_empty(), "ESC closes pause")
	event.physical_keycode = KEY_F1
	hud._input(event)
	check(hud._debug, "F1 enables opt-in metrics")
	InputMap.add_action("field_menu")
	var binding := InputEventJoypadButton.new()
	binding.button_index = JOY_BUTTON_START
	InputMap.action_add_event("field_menu", binding)
	binding.pressed = true
	hud._input(binding)
	check(hud._menu == "pause" and hud._using_pad, "Gamepad Start opens pause with controller focus")
	hud._input(binding)
	check(hud._menu.is_empty(), "Gamepad Start resumes")
	check(hud._font.has_char(0x64A4), "Bundled font supports CJK (撤)")
	# Full scene integration: native widgets must update the actual camera, and
	# mouse/menu interaction must never leave the controller moving underneath.
	scene.queue_free()
	await process_frame
	var field = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(field)
	await process_frame
	await process_frame
	var actual_hud = field.get_node("HUD")
	var controls = field.get_node("FieldControls")
	var player = field.get_node("Player")
	actual_hud._open_menu("pause")
	check(actual_hud._settings_controls.size() == 2, "Pause exposes two real camera-setting widgets")
	var slider = actual_hud._settings_controls[0]
	var invert = actual_hud._settings_controls[1]
	slider.value = 0.0034
	check(is_equal_approx(controls.get_settings()["mouse_sensitivity"], 0.0034), "Sensitivity widget changes actual controller setting")
	invert.button_pressed = true
	check(controls.get_settings()["invert_y"], "Invert-Y widget changes actual camera setting")
	check(not player.input_enabled and paused, "Menu disables actor input and pauses simulation")
	var position_before: Vector3 = player.global_position
	Input.action_press("move_forward")
	for i in range(3): await process_frame
	check(player.global_position.is_equal_approx(position_before), "Held movement cannot move actor during menu interaction")
	Input.action_release("move_forward")
	actual_hud._open_menu("")
	check(player.input_enabled and not paused, "Closing menu restores actor input")
	field.interaction_committed.emit("supply_a")
	check(actual_hud._toast.begins_with("物资 +1") and actual_hud._toast_remaining > 0, "Supply success signal produces a timed feedback toast")
	field.interaction_committed.emit("battery")
	check(actual_hud._toast.begins_with("动力电池"), "Power-cell signal has its own feedback")
	field.interaction_committed.emit("console")
	check(actual_hud._toast.begins_with("供电已接入"), "Relay success signal confirms gate opening")
	field.queue_free()
	await process_frame
	await process_frame
	print("FIELD HUD TEST: ", "PASS" if errors == 0 else "FAIL", " errors=", errors)
	quit(errors)
