extends SceneTree
## Optional live UI input check. Run twice with the same isolated user directory.
const PREFS := "user://arc_camera_preferences.cfg"
var checks: Array[Dictionary] = []
var route: Array[String] = []
var metrics := {}
var restart := false
var controls: Node
var hud: CanvasLayer
var camera: Node

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int = 1) -> void:
	for i in range(count):
		await process_frame

func _check(name: String, pass_condition: bool) -> bool:
	checks.append({"name":name,"pass":pass_condition})
	return pass_condition

func _click(node: Control) -> void:
	var position_on_screen := node.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = position_on_screen
		event.global_position = position_on_screen
		event.pressed = pressed
		root.push_input(event)
		await _frames()

func _pad(button: int) -> void:
	for pressed in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames()

func _key(code: Key) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await _frames()

func _focus() -> String:
	var focus := root.gui_get_focus_owner()
	if focus is CheckBox: return "InvertY"
	if focus is Slider: return str(focus.name)
	return (focus as Button).text if focus is Button else ""

func _pulse() -> float:
	var pitch_before: float = camera.pitch
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_RIGHT_Y
	event.axis_value = 0.6
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(6)
	var zero := InputEventJoypadMotion.new()
	zero.axis = JOY_AXIS_RIGHT_Y
	zero.axis_value = 0.0
	Input.parse_input_event(zero)
	Input.flush_buffered_events()
	await _frames(2)
	return camera.pitch - pitch_before

func _mouse_pulse() -> float:
	var pitch_before: float = camera.pitch
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(0.0, 30.0)
	event.screen_relative = event.relative
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(2)
	return camera.pitch - pitch_before

func _snapshot() -> void:
	var path := OS.get_environment("ARC_CAMERA_QA_SCREEN")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	_check("actual window screenshot written", root.get_texture().get_image().save_png(path) == OK)

func _finish() -> void:
	var out := {"checks":checks,"focus":route,"metrics":metrics,"restart":restart,
		"display":DisplayServer.get_name()}
	var result := JSON.stringify(out)
	print("ARC_PAUSE_QA ",result)
	if not OS.get_environment("ARC_CAMERA_QA_RECEIPT").is_empty():
		var f := FileAccess.open(OS.get_environment("ARC_CAMERA_QA_RECEIPT"), FileAccess.WRITE)
		if f != null: f.store_line(result)
	var failed := checks.any(func(row: Dictionary) -> bool: return not row.pass)
	quit(1 if failed else 0)

func _run() -> void:
	restart = OS.get_environment("ARC_CAMERA_QA_RESTART") == "1"
	if not _check("explicit isolated QA opt-in", OS.get_environment("ARC_CAMERA_QA_ISOLATED") == "1"):
		_finish()
		return
	var graphical := DisplayServer.get_name() != "headless"
	if not _check("expected isolated preference file", FileAccess.file_exists(PREFS) == restart):
		_finish()
		return
	Input.use_accumulated_input = false
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	await _frames(8)
	var map := current_scene.find_child("Map_training", true, false) as Button
	var start := current_scene.find_child("Start", true, false) as Button
	if not _check("normal lobby training and start", map != null and start != null):
		_finish()
		return
	await _click(map)
	await _click(start)
	for i in range(350):
		OS.delay_msec(10)
		if current_scene != null and current_scene.scene_file_path == "res://scenes/field_run.tscn":
			break
		await _frames(1)
	await _frames(8)
	if not _check("training entered from lobby", current_scene != null and current_scene.scene_file_path == "res://scenes/field_run.tscn"):
		_finish()
		return
	controls = current_scene.get_node("FieldControls")
	hud = current_scene.get_node("HUD")
	camera = controls.camera
	var initial := await _pulse()
	metrics["initial_stick"] = initial
	_check("normal stick pitch from saved setting", initial > 0.04 if restart else initial < -0.04)
	if graphical:
		_check("game has captured mouse", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
		var initial_mouse := await _mouse_pulse()
		metrics["initial_mouse"] = initial_mouse
		_check("mouse pitch matches saved gain and inversion", absf(initial_mouse - (0.078 if restart else -0.066)) < 0.0001)
	await _pad(JOY_BUTTON_START)
	if not _check("Start pauses and focuses Continue", paused and controls.menu_open and _focus() == "继续行动"):
		_finish()
		return
	var active: Array = hud.get("_settings_controls")
	metrics["active_settings"] = active.map(func(control: Control) -> String: return str(control.name))
	var invert := hud.find_child("InvertY", true, false) as CheckBox
	var sensitivity := hud.find_child("Sensitivity", true, false) as HSlider
	var distance := hud.find_child("CameraDistance", true, false) as HSlider
	if not _check("read visible preference values", active.size() == 3 and invert != null and distance != null and sensitivity != null and invert.button_pressed == restart):
		_finish()
		return
	metrics["saved_sensitivity"] = sensitivity.value
	metrics["saved_camera_distance"] = distance.value
	_check("saved or authored camera distance is visible", is_equal_approx(distance.value, controls.camera_start_distance + (0.3 if restart else 0.0)))
	_check("visible base distance is applied to rig", is_equal_approx(distance.value, camera.distance))
	if restart:
		await _snapshot()
		_check("mouse slider survived restart", absf(sensitivity.value - 0.0026) < 0.00001)
		await _key(KEY_ESCAPE)
		_check("Escape leaves pause on restart", not paused and camera.input_enabled)
		_finish()
		return
	route.append(_focus())
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	route.append(_focus())
	# Directional entry from the action column can reach any of the aligned settings.
	for i in 3:
		if _focus() == "Sensitivity":
			break
		await _pad(JOY_BUTTON_DPAD_UP)
		route.append(_focus())
	if not _check("D-pad reaches sensitivity from pause actions", _focus() == "Sensitivity"):
		_finish()
		return
	for i in range(4):
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check("four directions change mouse gain by four steps", absf(sensitivity.value - 0.0026) < 0.00001)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	route.append(_focus())
	_check("D-pad from sensitivity reaches distance", _focus() == "CameraDistance")
	for i in 3:
		await _pad(JOY_BUTTON_DPAD_RIGHT)
	_check("three steps update distance and rig target", is_equal_approx(distance.value, controls.camera_start_distance + 0.3) and is_equal_approx(camera._zoom_target, distance.value))
	await _pad(JOY_BUTTON_DPAD_DOWN)
	route.append(_focus())
	_check("D-pad from distance reaches inversion", _focus() == "InvertY")
	await _pad(JOY_BUTTON_A)
	_check("one normal A toggles inversion", invert.button_pressed and camera.invert_y)
	await _snapshot()
	await _pad(JOY_BUTTON_DPAD_LEFT)
	route.append(_focus())
	_check("D-pad returns to a pause action", _focus() in ["继续行动","重新部署","返回主菜单"])
	await _key(KEY_ESCAPE)
	_check("Escape resumes without another action", not paused and camera.input_enabled and current_scene.scene_file_path == "res://scenes/field_run.tscn")
	var after := await _pulse()
	metrics["after_stick"] = after
	_check("identical stick pulse reverses pitch", after > 0.04 and is_equal_approx(after,-initial))
	if graphical:
		var after_mouse := await _mouse_pulse()
		metrics["after_mouse"] = after_mouse
		_check("same mouse pulse reverses and uses new gain", absf(after_mouse - 0.078) < 0.0001)
	_check("normal UI input writes a preference file", FileAccess.file_exists(PREFS))
	_finish()
