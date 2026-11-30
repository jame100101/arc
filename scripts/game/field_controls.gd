class_name FieldControls
extends Node
## Owns field-only input and pause. UI can connect menu_changed and call
## set_menu_open(false). Camera and character never consume look/movement in menu.
signal menu_changed(open: bool)
signal settings_changed
const Preferences = preload("res://scripts/game/field_preferences.gd")
var _invert_y := false
var _camera_distance := 2.8
var _has_camera_distance_preference := false
var _save_warning_emitted := false

@export var player_path: NodePath = NodePath("../Player")
@export var camera_path: NodePath = NodePath("../Player/CameraRig")
@export_range(0.0005, 0.005, 0.0001) var mouse_sensitivity := 0.0022
@export_range(0.1, 0.4, 0.01) var move_deadzone := 0.20
@export_range(0.1, 0.4, 0.01) var look_deadzone := 0.18
@export_group("Initial camera framing")
@export_range(1.8, 4.2, 0.01) var camera_start_distance := 2.8
@export_range(0.9, 1.8, 0.01) var camera_standing_height := 1.48
@export_range(-25.0, 15.0, 0.5) var camera_start_pitch_deg := -12.0
var menu_open := false
var _interact_pressed := false
var _player_was_enabled := true
var player: PlayerController
var camera: CameraRig

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("field_controls")
	ensure_actions()
	get_window().focus_exited.connect(_on_focus_exited)
	player = get_node_or_null(player_path) as PlayerController
	camera = get_node_or_null(camera_path) as CameraRig
	var saved:=Preferences.read_values()
	mouse_sensitivity=float(saved.get("mouse_sensitivity",mouse_sensitivity))
	_invert_y=bool(saved.get("invert_y",camera.invert_y if camera else false))
	_has_camera_distance_preference=saved.has("camera_distance")
	_camera_distance=float(saved.get("camera_distance",camera_start_distance))
	if camera:
		camera.field_camera_enabled = true
		camera.zoom_min = Preferences.DISTANCE_MIN
		camera.zoom_max = Preferences.DISTANCE_MAX
		camera.set_base_distance(_camera_distance, true)
		camera.pitch = deg_to_rad(camera_start_pitch_deg)
		camera.shoulder_offset = 0.58
		camera.height_stand = camera_standing_height
		camera.fov_base = 70.0
		camera.fov_sprint_add = 3.0
		camera.fov_slide_add = 2.0
		camera.dip_impulse_per_mps = 0.12
		camera.dip_impulse_max = 1.0
		camera.invert_y = _invert_y
		camera.mouse_sensitivity = mouse_sensitivity
		camera.look_deadzone = look_deadzone

func _on_focus_exited() -> void:
	if not is_inside_tree():return
	# A background window must not keep firing or finish a held interaction.
	# Preserve an existing menu and require an explicit user resume.
	if menu_open:return
	var mission:=get_parent()
	if mission.has_method("cancel_interaction"):mission.cancel_interaction()
	set_menu_open(true)

func _input(event: InputEvent) -> void:
	if ArcMissionTransition.busy: return
	if not menu_open and player and player.input_enabled and not get_tree().paused and not event.is_echo() and event.is_action_pressed("interact"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless":
			_interact_pressed = true
	if not menu_open and not event.is_echo() and event.is_action_pressed("switch_shoulder"):
		if camera:
			camera.swap_shoulder()
		get_viewport().set_input_as_handled()

# Preserve E/X when both browser input events arrive before the next physics tick.
func take_interact_press() -> bool:
	var pressed := _interact_pressed
	_interact_pressed = false
	return pressed

func set_menu_open(open: bool) -> void:
	if menu_open == open:
		return
	menu_open = open
	_interact_pressed = false
	if player:
		if open:
			_player_was_enabled = player.input_enabled
		player.input_enabled = false if open else _player_was_enabled
		player.jump_buffer = 0.0
		player.roll_buffer = 0.0
		player.crouch_buffer = 0.0
		# Menu key/button presses must not become gameplay edges on resume.
		for action in player.EDGE_ACTIONS:
			player._prev_pressed[action] = Input.is_action_pressed(action)
	if camera:
		camera.set_input_enabled(not open)
	get_tree().paused = open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	menu_changed.emit(open)

func set_mouse_sensitivity(value: float) -> void:
	if not is_finite(value):return
	mouse_sensitivity = clampf(value, 0.0005, 0.005)
	if camera:
		camera.mouse_sensitivity = mouse_sensitivity
	_save_preferences()
	settings_changed.emit()

func set_invert_y(enabled: bool) -> void:
	_invert_y = enabled
	if camera:
		camera.invert_y = enabled
	_save_preferences()
	settings_changed.emit()

func set_camera_distance(value: float) -> void:
	if not is_finite(value):return
	_camera_distance = clampf(value, Preferences.DISTANCE_MIN, Preferences.DISTANCE_MAX)
	_has_camera_distance_preference = true
	if camera:
		camera.set_base_distance(_camera_distance)
	_save_preferences()
	settings_changed.emit()

func _save_preferences() -> void:
	var error:=Preferences.write_values(mouse_sensitivity,_invert_y,Preferences.PATH,
		_camera_distance if _has_camera_distance_preference else null)
	if error!=OK and not _save_warning_emitted:
		_save_warning_emitted=true
		push_warning("Camera preferences could not be saved; current controls remain active.")

func get_settings() -> Dictionary:
	return {"mouse_sensitivity": mouse_sensitivity, "camera_distance": _camera_distance, "invert_y": _invert_y, "move_deadzone": move_deadzone, "look_deadzone": look_deadzone}

func ensure_actions() -> void:
	_key("field_menu", KEY_ESCAPE)
	_key("field_inventory", KEY_TAB)
	_button("field_inventory", JOY_BUTTON_BACK)
	# Godot's built-in UI actions in this project contain keyboard events only.
	_button("ui_accept", JOY_BUTTON_A)
	_button("ui_up", JOY_BUTTON_DPAD_UP)
	_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_button("ui_right", JOY_BUTTON_DPAD_RIGHT)
	_key("switch_shoulder", KEY_Q)
	_key("interact", KEY_E)
	_button("field_menu", JOY_BUTTON_START)
	_button("switch_shoulder", JOY_BUTTON_RIGHT_STICK)
	_button("jump", JOY_BUTTON_A)
	_button("interact", JOY_BUTTON_X)
	_button("roll", JOY_BUTTON_B)
	_button("crouch_toggle", JOY_BUTTON_Y)
	_button("sprint", JOY_BUTTON_LEFT_STICK)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0, move_deadzone)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0, move_deadzone)
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0, move_deadzone)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0, move_deadzone)
	_axis("look_left", JOY_AXIS_RIGHT_X, -1.0, look_deadzone)
	_axis("look_right", JOY_AXIS_RIGHT_X, 1.0, look_deadzone)
	_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0, look_deadzone)
	_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0, look_deadzone)
	_axis("aim", JOY_AXIS_TRIGGER_LEFT, 1.0, 0.15)

func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)

func _key(action: String, code: Key) -> void:
	_ensure(action)
	var event := InputEventKey.new()
	event.physical_keycode = code
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _button(action: String, button: JoyButton) -> void:
	_ensure(action)
	var event := InputEventJoypadButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)

func _axis(action: String, axis: JoyAxis, value: float, deadzone: float) -> void:
	_ensure(action)
	InputMap.action_set_deadzone(action, deadzone)
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
