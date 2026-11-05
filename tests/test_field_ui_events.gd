extends SceneTree
## End-to-end UI acceptance. All actions are real key/mouse events; no UI setters,
## button signal emission, mission writes, teleport or manual HUD layout calls.
var mission: Node3D
var hud: CanvasLayer
var rig: Node3D
var failures := 0
var assertions := 0
var _keys := {}
func _initialize() -> void:
	call_deferred("run")
func tick(frames := 4) -> void:
	for i in frames:
		await process_frame
func check(value: bool, label: String, detail := "") -> void:
	assertions += 1
	if value:
		print("PASS|" + label + "|" + detail)
	else:
		failures += 1
		push_error("FAIL|" + label + "|" + detail)
func key(code: Key, pressed: bool) -> void:
	if bool(_keys.get(code, false)) == pressed: return
	_keys[code] = pressed
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code, true)
	await tick(2)
	key(code, false)
	await tick(6)
func click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	Input.parse_input_event(move)
	await tick(2)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await tick(3)
func find_button(word: String) -> Button:
	for child in hud.get_node("FieldInstruments").get_children():
		if child is Button and word in child.text:
			return child
	return null
func walk_to(goal: Vector3) -> bool:
	for i in 700:
		var delta: Vector3 = goal - mission.player.global_position
		delta.y = 0
		if delta.length() < 0.26:
			for code in [KEY_W, KEY_A, KEY_S, KEY_D]: key(code, false)
			await tick(12)
			return true
		var largest := maxf(absf(delta.x), absf(delta.z))
		key(KEY_A, delta.x < -0.18 and absf(delta.x) > largest * 0.45)
		key(KEY_D, delta.x > 0.18 and absf(delta.x) > largest * 0.45)
		key(KEY_W, delta.z < -0.18 and absf(delta.z) > largest * 0.45)
		key(KEY_S, delta.z > 0.18 and absf(delta.z) > largest * 0.45)
		await tick(1)
	for code in [KEY_W, KEY_A, KEY_S, KEY_D]: key(code, false)
	return false
func run() -> void:
	root.size = Vector2i(1280,720)
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	hud = mission.get_node("HUD")
	rig = mission.get_node("Player/CameraRig")
	await tick(20)
	await tap(KEY_ESCAPE)
	check(paused and hud._menu == "pause", "Escape opens pause")
	var before: Vector3 = mission.player.global_position
	var yaw_before: float = rig.yaw
	key(KEY_W, true)
	await tick(30)
	key(KEY_W, false)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(150,60)
	motion.position = Vector2(600,300)
	Input.parse_input_event(motion)
	await tick(5)
	check(before.distance_to(mission.player.global_position) < 0.00001 and not mission.player.input_enabled, "paused movement isolated")
	check(absf(rig.yaw - yaw_before) < 0.00001, "paused mouse look isolated")
	await tap(KEY_ESCAPE)
	check(not paused and hud._menu == "", "Escape closes pause")
	await tap(KEY_TAB)
	check(paused and hud._menu == "inventory", "Tab opens inventory")
	await tap(KEY_TAB)
	check(not paused and hud._menu == "", "Tab closes inventory")
	await tap(KEY_ESCAPE)
	var resume := find_button("RESUME")
	check(resume != null and resume.get_global_rect().has_point(Vector2(200,490)), "Resume has real intended hit area")
	await click(Vector2(200,490))
	check(not paused and hud._menu == "" and mission.player.input_enabled, "mouse Resume resumes gameplay")
	await tap(KEY_ESCAPE)
	var slider: HSlider
	var invert: CheckBox
	for child in hud.get_node("FieldInstruments").get_children():
		if child is HSlider: slider = child
		if child is CheckBox: invert = child
	check(slider.get_global_rect().has_point(Vector2(1060,512)) and invert.get_global_rect().has_point(Vector2(810,552)), "settings laid out at designed positions", str(slider.get_global_rect()))
	var old_sensitivity: float = rig.mouse_sensitivity
	await click(Vector2(1060,512))
	check(rig.mouse_sensitivity > old_sensitivity + 0.0005 and is_equal_approx(rig.mouse_sensitivity, slider.value), "mouse slider changes camera sensitivity", str(rig.mouse_sensitivity))
	var old_invert: bool = rig.invert_y
	await click(Vector2(810,552))
	check(rig.invert_y != old_invert and invert.button_pressed == rig.invert_y, "mouse checkbox changes camera inversion")
	await click(Vector2(200,490))
	check(await walk_to(Vector3(-5.3,0,5.5)), "real keys reach supply case", str(mission.player.global_position))
	key(KEY_E, true)
	await tick(100)
	key(KEY_E, false)
	await tick(4)
	check(mission.cargo == 1, "real E hold produces nonzero inventory before restart", str(mission.cargo))
	await tap(KEY_ESCAPE)
	var restart := find_button("RESTART")
	check(restart != null and restart.get_global_rect().has_point(Vector2(200,548)), "Restart has real intended hit area")
	await click(Vector2(200,548))
	check(not paused and mission.player.global_position.distance_to(mission.SPAWN) < 0.1, "mouse Restart returns to spawn", str(mission.player.global_position))
	check(mission.cargo == 0 and not mission.battery and not mission.powered and not mission.completed and mission.extraction == 0, "mouse Restart resets mission progress")
	check(mission._targets[0].taken == false and mission._targets[0].visual.visible, "mouse Restart restores searched case")
	print("FIELD_UI_EVENTS_RESULT|assertions=%d|failures=%d|display=%s" % [assertions, failures, DisplayServer.get_name()])
	paused = false
	mission.queue_free()
	await tick(3)
	quit(1 if failures else 0)
