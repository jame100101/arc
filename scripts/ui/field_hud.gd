extends CanvasLayer
## Lightweight field HUD with a separate translucent pause overlay.
## All interaction state comes from the existing real field mission.
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
const CampaignCatalog = preload("res://scripts/campaign/mission_catalog.gd")
const FieldMapCatalog = preload("res://scripts/menu/map_catalog.gd")
const SAVED_SETTLEMENT_FOOTER := "进度已保存，可以返回菜单重新出击。"
var _advance_error := false
const UI = preload("res://scripts/ui/wenrexa_theme.gd")
@export var player_path := NodePath("../Player")
@export var mission_path := NodePath("..")
const PAPER := UI.PAPER
const MUTED := UI.MUTED
const AMBER := UI.PROGRESS
const INK := UI.INK
const FIELD_PROMPT_SIZE := Vector2(184,42)
const FIELD_WHITE := Color("f4f4ee")
const FIELD_MUTED := Color("d4d6d3")
var _draw_origin := Vector2.ZERO
var _draw_scale := 1.0
var _surface: Control
var _font: Font
var _latin: Font
var _field_font: Font
var _scene_type := false
var _instruments: RefCounted
var _minimap_visible := true
var _status_visible := true
var _player: Node
var _mission: Node
var _controls: Node
var _state: Dictionary = {}
var _debug := false # Kept for diagnostic APIs; never painted in the player HUD.
var _guide := false
var _using_pad := false
var _menu := ""
var _buttons: Array[Button] = []
var _settings_controls: Array[Control] = []
var _toast := ""
var _toast_remaining := 0.0
var _timer := 0.0
var _completion_seen := false
var _settlement_footer := SAVED_SETTLEMENT_FOOTER
var _inventory: Control
var _pause_backdrop: ColorRect
var _previous_progress := 0.0
var _interaction_phase := "navigation"
var _committed_this_frame := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 12
	for child in get_children():
		child.queue_free()
	_font = load("res://assets/ui/NotoSansSC.otf")
	_latin = UI.FONT
	_latin.fallbacks = [_font]
	# Separate semibold field face keeps the delivered pause/inventory face intact.
	var field_cjk: Font = load("res://assets/ui/NotoSansSC-Bold.otf")
	(field_cjk as FontFile).oversampling = 2.0
	_field_font = UI.FONT_BOLD.duplicate()
	_field_font.fallbacks = [field_cjk]
	(_field_font as FontFile).oversampling = 2.0
	# Rasterize above native resolution instead of magnifying low-resolution glyphs.
	(_font as FontFile).oversampling = 2.0
	(_latin as FontFile).oversampling = 2.0
	_player = get_node_or_null(player_path)
	_mission = get_node_or_null(mission_path)
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_backdrop.color = Color("#0c1822a8")
	_pause_backdrop.hide()
	add_child(_pause_backdrop)
	_surface = Control.new()
	_surface.name = "FieldInstruments"
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_surface)
	_surface.draw.connect(_paint)
	_inventory = preload("res://scripts/ui/wenrexa_inventory.gd").new()
	_inventory.name = "WenrexaInventory"
	add_child(_inventory)
	_inventory.hide()
	_inventory.close_requested.connect(func(): _open_menu(""))
	_inventory.armor_drop_requested.connect(func(slot: String):
		_open_menu("")
		var armor := _armor_system()
		if armor != null: armor.drop_equipped(slot))
	_inventory.armor_slot_selected.connect(func(slot: String):
		var armor := _armor_system()
		if armor != null: armor.set_selected_slot(slot))
	_inventory.weapon_equip_requested.connect(func(kind: String):
		var melee := _melee_system()
		if melee != null: melee.equip_weapon(kind); _refresh_inventory_state())
	_inventory.weapon_stow_requested.connect(func(hand: String):
		var melee := _melee_system()
		if melee != null and _menu == "inventory" and _inventory.is_visible_in_tree():
			melee.stow_weapon(hand,true)
			_refresh_inventory_state())
	_inventory.weapon_move_requested.connect(func(id: String, grid: int, cell: Vector2i):
		var melee := _melee_system()
		if melee != null: melee.move_item(id,grid,cell); _refresh_inventory_state())
	_instruments = preload("res://scripts/ui/field_instruments.gd").new(self)
	ArcCampaign.settlement_changed.connect(_on_campaign_settlement)
	ArcMissionTransition.failed.connect(_on_advance_failed)
	call_deferred("_bind")

func _armor_system() -> Node:
	return _mission.get_node_or_null("FieldArmor") if is_instance_valid(_mission) else null

func _melee_system() -> Node:
	if not is_instance_valid(_mission): return null
	return _mission.get("melee") as Node

func _refresh_inventory_state() -> void:
	if is_instance_valid(_mission) and _mission.has_method("get_ui_state"):
		_state = _mission.get_ui_state()
		_sync_inventory_field_state()


func _sync_inventory_field_state() -> void:
	var state := _state
	# Map physics is paused in the backpack; gear buttons can still update its authority.
	if _inventory.visible and get_tree().paused:
		var melee := _melee_system()
		var armor := _armor_system()
		if melee != null or armor != null:
			state = state.duplicate()
			if melee != null: state["melee"] = melee.get_state()
			if armor != null: state["armor"] = armor.get_state()
	_inventory.set_field_state(state)

func _bind() -> void:
	if not is_inside_tree():return
	var found := get_tree().get_first_node_in_group("mission")
	if found != null:
		_mission = found
	if _mission != null and _mission.has_signal("interaction_committed"):
		_mission.interaction_committed.connect(_on_interaction_committed)
	_instruments.bind_world(_mission,_player)
	var armor := _armor_system()
	if armor != null: armor.feedback.connect(_on_vitals_feedback)
	var melee := _melee_system()
	if melee != null and melee.has_signal("feedback"): melee.feedback.connect(_on_melee_feedback)
	var vitals := get_tree().get_first_node_in_group("field_vitals")
	if vitals != null: vitals.feedback.connect(_on_vitals_feedback)
	_controls = get_tree().get_first_node_in_group("field_controls")
	if _controls != null and _controls.has_signal("menu_changed"):
		_controls.menu_changed.connect(_on_menu_changed)
		_on_menu_changed(_controls.menu_open)

func _on_interaction_committed(id: String) -> void:
	_committed_this_frame = true
	_previous_progress = 0.0
	var messages := {FirearmItem.ID:FirearmItem.NAME+" / 已入背包 · "+FirearmItem.SLOT+" 装备", FirearmItem.PULSE_ID:FirearmItem.PULSE_NAME+" / 已入背包", FirearmItem.PRISM_ID:FirearmItem.PRISM_NAME+" / 已入背包", "supply_a": "物资 +1  /  已收纳", "supply_b": "物资 +1  /  已收纳", "battery": "动力电池  /  已收纳", "console": "供电已接入  /  撤离通道开启"}
	if bool(_state.get("relay_run", false)):
		messages["console"] = "中继已启动 / 沿原路取回记录"
		messages["relay_cache"] = "记录已收纳 / 返回南侧营地"
	if id == "ridge_jammer_disabled": messages[id] = "干扰已停止 · 读取中继样本"
	if id == "depot_power": messages[id] = "供电已恢复 · 等待闸门开启"
	if id == "depot_transmitted": messages[id] = "清单已传送 · 从北环出口撤离"
	if id in ["survey_north", "survey_south"]: messages[id] = "北观测点已记录" if id == "survey_north" else "南观测点已记录"
	if id.begins_with("armor_") and is_instance_valid(_mission) and _mission.has_method("_target_label"): messages[id] = _mission._target_label(id)+"  /  已装备 · G 卸下"
	if id.begins_with("weapon_") and is_instance_valid(_mission): messages[id] = _mission._target_label(id)+"  /  已拾取 · Tab 管理武器"
	_toast = messages.get(id, "")
	_toast_remaining = 2.8 if not _toast.is_empty() else 0.0

func _on_melee_feedback(message: String) -> void:
	_on_vitals_feedback(message)
	if is_instance_valid(_inventory) and _inventory.visible:
		_inventory.show_weapon_feedback(message)

func _on_vitals_feedback(message: String) -> void:
	_toast = message
	_toast_remaining = 2.8

func _on_menu_changed(open: bool) -> void:
	if open and _menu.is_empty():
		_menu = "pause"
	elif not open:
		_menu = ""
	_rebuild_buttons()

func _on_campaign_settlement() -> void:
	if not ArcCampaign.has_outcome(_mission):
		return
	_open_menu("settlement")

func _input(event: InputEvent) -> void:
	if ArcMissionTransition.busy:
		get_viewport().set_input_as_handled()
		return
	# The settlement buttons retain focus and receive keyboard/controller input,
	# while the original pause/inventory toggles cannot resume a finished sortie.
	if _menu == "settlement":
		if event.is_action_pressed("field_inventory") or event.is_action_pressed("field_menu"):
			get_viewport().set_input_as_handled()
		return
	# A trigger that already activates aim should select its own prompts,
	# without lowering the general stick-drift threshold.
	var aiming_trigger: bool = (event is InputEventJoypadMotion and event.axis == JOY_AXIS_TRIGGER_LEFT
		and event.is_action_pressed(&"aim", false, true))
	if event is InputEventJoypadButton or aiming_trigger or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.25):
		_using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 1.0):
		_using_pad = false
	# A keyboard or pointer can open the backpack without any GUI focus.
	# Seed on explicit controller navigation, not on A/B or unrelated input.
	if (_menu == "inventory" and is_instance_valid(_inventory) and _inventory.is_visible_in_tree()
		and event is InputEventJoypadButton and event.pressed and event.button_index in [
			JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]):
		var owner := get_viewport().gui_get_focus_owner()
		if owner == null or not _inventory.is_ancestor_of(owner):
			_inventory.focus_for_controller()
			var seeded := get_viewport().gui_get_focus_owner()
			if seeded != null and _inventory.is_ancestor_of(seeded):
				get_viewport().set_input_as_handled()
				return
	if _menu.is_empty() and event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
		if event.button_index == JOY_BUTTON_DPAD_RIGHT: _minimap_visible = not _minimap_visible
		else: _status_visible = not _status_visible
		get_viewport().set_input_as_handled()
		return
	if _menu.is_empty() and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_DPAD_UP and event.pressed:
		_guide = not _guide
		get_viewport().set_input_as_handled()
		return
	if InputMap.has_action("field_inventory") and event.is_action_pressed("field_inventory") and not event.is_echo():
		_open_menu("inventory" if _menu != "inventory" else "")
		get_viewport().set_input_as_handled()
		return
	if not _menu.is_empty() and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B and event.pressed:
		_open_menu("")
		get_viewport().set_input_as_handled()
		return
	if InputMap.has_action("field_menu") and event.is_action_pressed("field_menu") and not event.is_echo():
		_open_menu("pause" if _menu.is_empty() else "")
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			_open_menu("pause" if _menu.is_empty() else "")
		KEY_TAB:
			_open_menu("inventory" if _menu != "inventory" else "")
		KEY_M:
			if _menu.is_empty(): _minimap_visible = not _minimap_visible
		KEY_K:
			if _menu.is_empty(): _status_visible = not _status_visible
		KEY_H:
			_guide = not _guide
		_:
			return
	get_viewport().set_input_as_handled()

var _redeploy_error := false

func _open_menu(kind: String) -> void:
	if kind != "pause": _redeploy_error = false
	# Re-latch on close too: pressing E/X for the first time inside a menu
	# must not start gameplay interaction on the first resumed frame.
	if _mission != null and _mission.has_method("cancel_interaction"):
		_mission.cancel_interaction()
		_previous_progress = 0.0
	_menu = kind
	if _controls != null and _controls.has_method("set_menu_open"):
		var was_open := bool(_controls.menu_open)
		_controls.set_menu_open(not kind.is_empty())
		if was_open != bool(_controls.menu_open):
			# The synchronous menu_changed handler already rebuilt the controls.
			return
	else:
		get_tree().paused = not kind.is_empty()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if kind.is_empty() else Input.MOUSE_MODE_VISIBLE
	_rebuild_buttons()

func _restart() -> void:
	var campaign_restart := ArcCampaign.owns(_mission)
	if campaign_restart:
		# Keep the real pause and the old world until the replacement save
		# commits. The map must not reset on a failed commit.
		_mission.restart_run()
		if ArcCampaign.last_error != OK:
			_redeploy_error = not ArcCampaign.has_outcome(_mission)
			return
	_open_menu("")
	_completion_seen = false
	_toast = ""
	_toast_remaining = 0.0
	_previous_progress = 0.0
	_committed_this_frame = false
	_guide = false
	if campaign_restart: return
	if _mission != null and _mission.has_method("restart_run"):
		_mission.restart_run()
	else:
		get_tree().reload_current_scene()

func _return_to_front_menu(path: String = "res://scenes/front_menu.tscn") -> void:
	if ArcCampaign.owns(_mission):
		var save_error: Error = ArcCampaign.leave(_mission)
		if save_error != OK:
			_open_menu("settlement")
			return
	_open_menu("")
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		_open_menu("settlement" if ArcCampaign.has_outcome(_mission) else "pause")
		var message := Label.new()
		message.name = "MenuReturnError"
		message.text = "无法返回主菜单，请重试。"
		message.position = Vector2(94, 380)
		message.set_meta("design_position", Vector2(94, 380))
		message.add_theme_font_override("font", _field_font)
		message.add_theme_font_size_override("font_size", 13)
		_surface.add_child(message)
		_settings_controls.append(message)

func _on_advance_failed() -> void:
	if _menu != "settlement": return
	_advance_error = true
	_rebuild_buttons()

func _advance_campaign() -> void:
	if ArcMissionTransition.busy or _menu != "settlement": return
	var next: String = ArcCampaign.settlement_successor(_mission)
	for entry in FieldMapCatalog.maps([next]):
		if entry.get("mission_id", "") == next and not next.is_empty():
			if not ArcMissionTransition.advance(_mission, str(entry.get("menu_title", entry.title))):
				_on_advance_failed()
			else:
				for button in _buttons: button.disabled = true
			return

func _rebuild_buttons() -> void:
	for button in _buttons:
		_surface.remove_child(button)
		button.queue_free()
	_buttons.clear()
	for control in _settings_controls:
		_surface.remove_child(control)
		control.queue_free()
	_settings_controls.clear()
	_surface.mouse_filter = Control.MOUSE_FILTER_STOP if not _menu.is_empty() else Control.MOUSE_FILTER_IGNORE
	_pause_backdrop.visible = _menu == "pause" or _menu == "settlement"
	_inventory.visible = _menu == "inventory"
	if _menu == "inventory":
		_sync_inventory_field_state()
		if _using_pad: _inventory.focus_for_controller()
		return
	if _menu.is_empty():
		return
	if _menu == "settlement":
		_settlement_footer = _describe_settlement_successor(ArcCampaign.settlement_successor(_mission))
		if ArcCampaign.web_settlement_pending:
			return
		if ArcCampaign.last_error != OK:
			_button("重试保存", Vector2(92, 412), func(): ArcCampaign.retry_settlement())
			_buttons[-1].name = "CampaignRetrySave"
		else:
			var next: String = ArcCampaign.settlement_successor(_mission)
			if not next.is_empty():
				var label := "重试转场" if _advance_error else ("开始支线" if next == CampaignCatalog.RIDGE_SIDE_ID else "下一关")
				_button(label, Vector2(92, 412), _advance_campaign)
				_buttons[-1].name = "CampaignContinue"
				_primary_style(_buttons[-1])
			_button("返回主菜单", Vector2(92, 412), _return_to_front_menu)
			_buttons[-1].name = "CampaignReturn"
		_buttons[0].grab_focus()
		return
	_button("继续行动", Vector2(92, 325), func(): _open_menu(""))
	if _menu == "pause":
		_button("重新部署", Vector2(92, 377), _restart)
		_button("返回主菜单", Vector2(92, 429), _return_to_front_menu)
		_build_settings()
	if not _buttons.is_empty():
		_buttons[0].grab_focus()

func _build_settings() -> void:
	if _controls == null or not _controls.has_method("get_settings"): return
	var settings: Dictionary = _controls.get_settings()
	var sensitivity := _add_settings_slider("Sensitivity", Vector2(802, 221), 0.0005, 0.005, 0.0001,
		float(settings.get("mouse_sensitivity", 0.0022)), _controls.set_mouse_sensitivity)
	var distance := _add_settings_slider("CameraDistance", Vector2(802, 285),
		FieldControls.Preferences.DISTANCE_MIN, FieldControls.Preferences.DISTANCE_MAX, 0.1,
		float(settings.get("camera_distance", 2.8)), _controls.set_camera_distance)
	var invert := CheckBox.new()
	invert.name = "InvertY"
	invert.text = "反转垂直视角"
	invert.button_pressed = bool(settings.get("invert_y", false))
	invert.set_meta("design_position", Vector2(796, 327))
	invert.size = Vector2(330, 32)
	invert.add_theme_icon_override("unchecked", _checkbox_icon(false))
	invert.add_theme_icon_override("checked", _checkbox_icon(true))
	invert.add_theme_font_override("font", _latin)
	invert.add_theme_font_size_override("font_size", 13)
	invert.add_theme_color_override("font_color", PAPER)
	invert.add_theme_stylebox_override("focus", UI.style(Color(UI.ACTIVE,0.2), UI.FOCUS,1))
	for state_name in ["normal", "hover", "pressed", "hover_pressed"]:
		invert.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())
	invert.toggled.connect(_controls.set_invert_y)
	_surface.add_child(invert)
	_settings_controls.append(invert)
	sensitivity.focus_neighbor_bottom = sensitivity.get_path_to(distance)
	distance.focus_neighbor_top = distance.get_path_to(sensitivity)
	distance.focus_neighbor_bottom = distance.get_path_to(invert)
	invert.focus_neighbor_top = invert.get_path_to(distance)

func _add_settings_slider(control_name: String, pos: Vector2, minimum: float,
	maximum: float, increment: float, value: float, changed: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.name = control_name
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = increment
	slider.value = value
	slider.custom_minimum_size = Vector2(300, 28)
	slider.size = Vector2(300, 28)
	slider.set_meta("design_position", pos)
	var track := UI.style(Color("#acc8cf70"), Color.TRANSPARENT, 0, 2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("focus", UI.style(Color.TRANSPARENT, UI.FOCUS,1))
	slider.add_theme_stylebox_override("grabber_area", StyleBoxEmpty.new())
	slider.add_theme_stylebox_override("grabber_area_highlight", StyleBoxEmpty.new())
	slider.add_theme_icon_override("grabber", UI.slider_thumb())
	slider.add_theme_icon_override("grabber_highlight", UI.slider_thumb(true))
	slider.add_theme_icon_override("grabber_disabled", UI.slider_thumb())
	slider.value_changed.connect(changed)
	_surface.add_child(slider)
	_settings_controls.append(slider)
	return slider

func _checkbox_icon(checked: bool) -> Texture2D:
	return UI.checkbox(checked)

func _button(title: String, pos: Vector2, action: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.position = pos
	b.size = Vector2(224, 40)
	b.set_meta("design_position", pos)
	UI.apply_button(b, Color("#253d49cd"), 15)
	b.add_theme_stylebox_override("normal", UI.style(Color("#253d49cd"), Color("#91bdcb88"), 1, 6))
	b.add_theme_stylebox_override("hover", UI.style(Color("#385967e5"), Color("a4ccd2"), 1, 6))
	b.add_theme_stylebox_override("pressed", UI.style(Color("#35655bea"), Color("c1e7de"), 1, 6))
	b.add_theme_stylebox_override("focus", UI.style(Color("#a9e4df24"), Color("b8f0e2"), 2, 6))
	b.pressed.connect(action)
	_surface.add_child(b)
	_buttons.append(b)

func _primary_style(button: Button) -> void:
	button.add_theme_stylebox_override("normal", UI.style(Color("#376258e8"), Color("#b5e2d9"), 1, 6))

func _process(delta: float) -> void:
	if _mission != null and _mission.has_method("get_ui_state"):
		_state = _mission.get_ui_state()
	if is_instance_valid(_inventory):
		_sync_inventory_field_state()
	_completion_seen = bool(_state.get("completed", false))
	var progress := float(_state.get("interaction_progress",0.0))
	if _previous_progress > 0.0 and progress == 0.0 and not _committed_this_frame and _menu.is_empty():
		_toast = "观测已中断 · 请重新对准" if _state.get("interaction_kind", "") == "survey" else "交互已取消 · 进度已清空"
		_toast_remaining = 1.6
	_previous_progress = progress
	_committed_this_frame = false
	_interaction_phase = "holding" if progress > 0 else ("ready" if bool(_state.get("interaction_ready",false)) else ("blocked" if _state.get("interaction_kind", "") == "console" else "navigation"))
	if _interaction_phase == "ready" and bool(_state.get("interaction_requires_release",false)):
		_interaction_phase = "waiting_release"

	if not get_tree().paused:
		_toast_remaining = maxf(0.0, _toast_remaining - delta)
	if _instruments != null:
		_instruments.update_live_scene_map()
		_instruments.set_map_visible(_minimap_visible and _menu.is_empty())
	_timer += delta
	# 30 Hz text/layout; interaction progress remains continuous.
	if _timer >= 1.0 / 30.0:
		_timer = 0.0
		_surface.queue_redraw()

func _physics_process(_delta: float) -> void:
	# After the actor tick, align scene projection before the render frame.
	if _instruments != null: _instruments.update_live_scene_map()

func _text(pos: Vector2, content: String, size: int = 16, color: Color = PAPER, latin := false) -> void:
	var f: Font = _field_font if _scene_type and is_instance_valid(_field_font) else _latin
	# Draw glyphs at final viewport pixel sizes. Scaling a 20px glyph cache by
	# 1.5 via draw_set_transform made 1080p text soft, even with clear geometry.
	var pixel_pos := (_draw_origin + pos * _draw_scale).round()
	var pixel_size := maxi(1, roundi(size * _draw_scale))
	_surface.draw_set_transform(Vector2.ZERO)
	# A single solid glyph pass everywhere: no shadow, outline or offset duplicate.
	_surface.draw_string(f, pixel_pos, content, HORIZONTAL_ALIGNMENT_LEFT, -1, pixel_size, color)
	_surface.draw_set_transform(_draw_origin, 0, Vector2.ONE * _draw_scale)

func _scene_text(pos: Vector2, content: String, size: int = 13, color: Color = FIELD_WHITE, latin := false, edge_pixels: int = 1) -> void:
	# Filled semibold glyphs with a one-pixel contrast edge remain readable on
	# the whitebox without putting a panel over the world. Menus are untouched.
	if is_instance_valid(_surface) and is_instance_valid(_field_font):
		var pixel_pos := (_draw_origin + pos * _draw_scale).round()
		var pixel_size := maxi(1,roundi(size*_draw_scale))
		_surface.draw_set_transform(Vector2.ZERO)
		_surface.draw_string_outline(_field_font,pixel_pos,content,HORIZONTAL_ALIGNMENT_LEFT,-1,pixel_size,edge_pixels,Color(0.025,0.035,0.035,0.92))
		_surface.draw_set_transform(_draw_origin,0,Vector2.ONE*_draw_scale)
	_scene_type = true
	_text(pos,content,size,color,latin)
	_scene_type = false

func _draw_observation_hold_track(bar: Rect2) -> void:
	# Keep both contrast edges inside the existing track on mixed terrain.
	var half := bar.size.y * 0.5
	_surface.draw_rect(Rect2(bar.position, Vector2(bar.size.x, half)), Color(1.0, 1.0, 1.0, 0.48))
	_surface.draw_rect(Rect2(bar.position + Vector2(0.0, half), Vector2(bar.size.x, half)), Color(0.075, 0.095, 0.10, 0.72))

func _field_key(pos: Vector2, label: String, compact := false, enabled := true) -> float:
	var h := 15.0 if compact else 19.0
	var width := maxf(h, label.length()*(6.0 if compact else 7.0)+8.0)
	var box := UI.style(FIELD_WHITE if enabled else Color("b9bdba"),Color(0.06,0.07,0.07,0.45),1,2)
	_surface.draw_style_box(box,Rect2(pos,Vector2(width,h)))
	var font_size := 9 if compact else 12
	var text_width := _latin.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	_text(pos+Vector2((width-text_width)*0.5,h-4),label,font_size,Color("1b2020"),true)
	return width

func _key(pos: Vector2, label: String, color: Color = PAPER, active := false) -> void:
	var width := 50.0 if label.length() > 3 else (38.0 if label.length() > 1 else 28.0)
	_surface.draw_style_box(UI.style(UI.ACTIVE if active else UI.HOVER, UI.BORDER, 1,14), Rect2(pos,Vector2(width,28)))
	var font_size := 11 if label.length() > 1 else 16
	var text_width := _latin.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	_text(pos + Vector2((width-text_width)*0.5,20),label,font_size,color,true)

func _diamond(pos: Vector2, radius := 7.0, color: Color = AMBER) -> void:
	var points := PackedVector2Array([pos + Vector2(0, -radius), pos + Vector2(radius, 0), pos + Vector2(0, radius), pos + Vector2(-radius, 0), pos + Vector2(0, -radius)])
	_surface.draw_polyline(points, color, 1.4, true)

func _paint() -> void:
	if _menu == "inventory":
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor := minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)
	var origin := (viewport_size - Vector2(1280, 720) * scale_factor) * 0.5
	_draw_origin = origin
	_draw_scale = scale_factor
	if _instruments != null: _instruments.update_live_scene_map()
	_surface.draw_set_transform(origin, 0, Vector2.ONE * scale_factor)
	for i in _buttons.size():
		var button := _buttons[i]
		var base: Vector2 = button.get_meta("design_position")
		if _menu == "settlement":
			base += Vector2(240 * i, -36)
		button.position = origin + base * scale_factor
		button.scale = Vector2.ONE * scale_factor
	for control in _settings_controls:
		control.position = origin + Vector2(control.get_meta("design_position")) * scale_factor
		control.scale = Vector2.ONE * scale_factor
	var cargo := int(_state.get("supplies", 0))
	var battery := bool(_state.get("battery", false)) and not bool(_state.get("powered", false))
	var step := int(_state.get("step", 0))
	if not _menu.is_empty():
		_draw_menu(cargo, battery)
		return
	var data: Dictionary = _player.get_debug_info() if _player != null and _player.has_method("get_debug_info") else {}
	if _player != null: data["speed"] = _player.move_velocity.length()
	# One mission block replaces branding, compass, stance and duplicate inventory.
	if not _completion_seen:
		_draw_mission(cargo, battery, step)
	if _minimap_visible: _instruments.draw_map(_state)
	if _status_visible and not _guide: _instruments.draw_status(_state,data)
	_draw_footer()
	_reticle(data)
	_target(origin, scale_factor)
	_draw_extraction()
	if _guide:
		_draw_guide()
	if _completion_seen:
		_draw_completed()

func _draw_mission(cargo: int, battery: bool, step: int) -> void:
	var y := 44.0
	_scene_text(Vector2(40,y),_objective(),14)
	if _toast_remaining > 0.0 and not bool(_state.get("objective_detail_priority", false)):
		_draw_toast()
	else:
		var battery_status := "已接入" if step >= 2 else ("1/1" if battery else "0/1")
		var detail := "中继记录 %d/1" % cargo if bool(_state.get("relay_run", false)) else "物资 %d/2    电池 %s" % [cargo,battery_status]
		if bool(_state.get("survey_run", false)): detail = "观测点 %d/2" % int(_state.get("survey_count", 0))
		detail = str(_state.get("objective_detail", detail))
		_scene_text(Vector2(40,y+19),detail,11,FIELD_MUTED)

func _objective() -> String:
	if _state.has("objective_detail"): return str(_state.get("objective_zh", ""))
	if bool(_state.get("survey_run", false)):
		return str(_state.get("objective_zh", ""))
	if bool(_state.get("relay_run", false)):
		return str(_state.get("objective_zh", "启动北侧中继"))
	var labels := ["搜集物资与动力电池", "接入电池，开启通道", "前往撤离区", "回收完成"]
	return labels[clampi(int(_state.get("step", 0)), 0, 3)]

func _reticle(data: Dictionary) -> void:
	# Exploration does not need a permanent weapon-style crosshair.
	if bool(data.get("aim", false)):
		_surface.draw_circle(Vector2(640, 360), 2.0, PAPER)

func _draw_footer() -> void:
	# One compact help affordance; the detailed controls remain behind H.
	var entries := [["VIEW" if _using_pad else "TAB","背包"],["UP" if _using_pad else "H","操作"]]
	var x := 40.0
	for entry in entries:
		_surface.draw_rect(Rect2(x,678,28,17),Color(0.03,0.04,0.04,0.60))
		_surface.draw_rect(Rect2(x,678,28,17),Color(0.65,0.68,0.66,0.35),false,0.8)
		_text(Vector2(x+5,690),entry[0],9,FIELD_MUTED,true)
		_scene_text(Vector2(x+35,691),entry[1],10,FIELD_MUTED)
		x += 83

func _should_show_target() -> bool:
	# Once inside the extraction zone, the countdown replaces its locator.
	return bool(_state.get("target_visible", false)) and not bool(_state.get("completed", false)) and float(_state.get("extraction", 0.0)) <= 0.0

func _target(origin: Vector2, scale_factor: float) -> void:
	if not _should_show_target(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var world: Vector3 = _state.get("target_world",Vector3.ZERO)
	if cam.is_position_behind(world): return
	var p := (cam.unproject_position(world)-origin)/scale_factor
	p.x = clampf(p.x,40,1280-FIELD_PROMPT_SIZE.x-30)
	p.y = clampf(p.y,110,610)
	p = _safe_prompt_position(p)
	var ready := bool(_state.get("interaction_ready",false))
	var blocked: bool = _state.get("interaction_kind", "") in ["console","armor",FirearmItem.ID,FirearmItem.PULSE_ID,FirearmItem.PRISM_ID] and not ready
	var caption := str(_state.get("target_label","任务目标"))
	var distance := float(_state.get("distance",0.0))
	var progress := clampf(float(_state.get("interaction_progress",0.0)),0,1)
	var requires_release := bool(_state.get("interaction_requires_release",false))
	_surface.draw_circle(p,3.4,Color(0.06,0.07,0.07,0.45))
	_surface.draw_circle(p,1.8,FIELD_WHITE)
	if _state.get("interaction_kind", "") == "survey" and ready:
		p.x = minf(p.x, 1044.0)
		p = _safe_prompt_position(p, Vector2(190, 42), Vector2(8, -20))
		var prompt := "松开瞄准后重试" if requires_release else ("保持对准" if progress > 0.0 else ("按住 LT 对准观测点" if _using_pad else "按住右键对准观测点"))
		var anchor := p + Vector2(14, -5)
		_scene_text(anchor, prompt, 12, FIELD_WHITE)
		if progress > 0.0:
			var bar := Rect2(anchor + Vector2(0, 9), Vector2(96, 2))
			_draw_observation_hold_track(bar)
			_surface.draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), FIELD_WHITE)
		return
	if _state.get("interaction_kind", "") in ["depot_control", "ridge_signal"] and ready:
		p.x = minf(p.x, 1018.0)
		p = _safe_prompt_position(p, Vector2(204, 42), Vector2(8, -20))
		var action := str(_state.get("interaction_name", ""))
		var key := "X" if _using_pad else "E"
		var prompt := "松开后重新按住" if requires_release else ("继续按住 " + key if progress > 0.0 else "按住 %s · %s" % [key, action])
		var anchor := p + Vector2(14, -5)
		_scene_text(anchor, prompt, 12, FIELD_WHITE)
		if progress > 0.0:
			var bar := Rect2(anchor + Vector2(0, 9), Vector2(96, 2))
			if _state.get("interaction_kind", "") == "depot_control":
				_draw_observation_hold_track(bar)
			else:
				_surface.draw_rect(bar, Color(1, 1, 1, 0.24))
			_surface.draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), FIELD_WHITE)
		return
	if ready or blocked:
		var action := "接入电池" if _state.get("interaction_kind", "") == "console" else "搜集物资" if _state.get("interaction_kind", "") == "supply" else ("装备 · "+caption) if _state.get("interaction_kind", "") == "armor" else ("拾取 · "+caption) if FirearmItem.supports(str(_state.get("interaction_kind", ""))) else caption if _state.get("interaction_kind", "") == "weapon" else "拾取动力电池"
		if bool(_state.get("relay_run", false)):
			if _state.get("interaction_kind") == "console": action = "启动中继"
			elif _state.get("interaction_id") == "relay_cache": action = "取回中继记录"
		var title := caption if blocked else action
		var detail := "松开后重新按住" if requires_release else "松开取消" if progress>0 else "按住交互"
		if bool(_state.get("interaction_tap",false)):
			detail = "正在拾取" if bool(_state.get("interaction_finishing_pickup",false)) else "松开后再按一次" if requires_release else "按一下拾取"
		if blocked:
			var cell := "1/1" if bool(_state.get("battery",false)) else "0/1"
			detail = str(_state.get("interaction_name","")) if FirearmItem.supports(str(_state.get("interaction_kind", ""))) else _blocked_armor_detail() if _state.get("interaction_kind", "") == "armor" else "需要物资 %d/2 · 电池 %s" % [int(_state.get("supplies",0)),cell]
			if bool(_state.get("relay_run", false)) and _state.get("interaction_kind") == "console":
				detail = str(_state.get("interaction_name", "当前无法操作中继"))
		var holding := progress>0 and not blocked and not requires_release
		var extent := _active_prompt_size(title,detail,holding)
		p.x = clampf(p.x,40,1280-extent.x-30)
		p = _safe_prompt_position(p,extent,Vector2(8,-20))
		var anchor := p+Vector2(14,-14)
		_surface.draw_rect(Rect2(anchor-Vector2(6,6),extent),Color(0.025,0.035,0.035,0.78))
		_field_key(anchor,"X" if _using_pad else "E",false,not blocked)
		var text_pos := anchor+Vector2(27,14)
		_scene_text(text_pos,title,13)
		_scene_text(text_pos+Vector2(0,16),detail,10,Color("e8d6b9") if blocked else FIELD_MUTED)
		if holding:
			var bar := Rect2(anchor+Vector2(0,38),Vector2(extent.x-12,3))
			_surface.draw_rect(bar,Color(1,1,1,0.24))
			_surface.draw_rect(Rect2(bar.position,Vector2(bar.size.x*progress,bar.size.y)),FIELD_WHITE)

	else:
		_scene_text(p+Vector2(10,4),"%s · %.0f m" % [caption,distance],11,FIELD_MUTED)


func _blocked_armor_detail() -> String:
	# G drops the inventory-selected slot, not necessarily this world target.
	return "现有耐久不低于此件 · %s 背包" % ("Back" if _using_pad else "Tab")

func _active_prompt_size(title:String,detail:String,holding:bool)->Vector2:
	var text_width := maxf(_field_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x,_field_font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x)
	return Vector2(ceilf(text_width)+39,53 if holding else 44)

func _safe_prompt_position(candidate: Vector2,extent:Vector2=FIELD_PROMPT_SIZE,inset:Vector2=Vector2(14,-14)) -> Vector2:
	var pos := candidate
	var prompt := Rect2(pos+inset,extent)
	if _minimap_visible and prompt.intersects(_instruments.MAP_PANEL.grow(6)):
		pos.x = _instruments.MAP_PANEL.position.x-extent.x-26
	prompt = Rect2(pos+inset,extent)
	if _status_visible and prompt.intersects(_instruments.STATUS_PANEL.grow(6)):
		pos.x = _instruments.STATUS_PANEL.position.x-extent.x-26
	return pos

func _draw_toast() -> void:
	# Pickup/cancel feedback replaces the status row; no extra notification card.
	if _toast_remaining > 0.0:
		_scene_text(Vector2(40,63),_toast,11,FIELD_WHITE)

func _draw_extraction() -> void:
	var progress := clampf(float(_state.get("extraction",0)),0,1)
	if progress <= 0 or bool(_state.get("completed",false)): return
	_scene_text(Vector2(553,547),"正在撤离  %d 秒" % ceili((1-progress)*float(_state.get("extraction_seconds", 4.0))),15)
	_scene_text(Vector2(553,566),"留在区域内 · 离开取消",10,FIELD_MUTED)
	_field_progress(progress,576)

func _field_progress(progress: float, y: float) -> void:
	# Thin lower-screen bracketed progress, following observed in-game hierarchy.
	_surface.draw_rect(Rect2(553,y,174,3),Color(0.025,0.035,0.035,0.75))
	_surface.draw_rect(Rect2(554,y+1,172*progress,1.5),FIELD_WHITE)
	for x in [550.0,730.0]:
		_surface.draw_line(Vector2(x,y-2),Vector2(x,y+5),FIELD_WHITE,1.0,true)

func _draw_guide() -> void:
	_scene_text(Vector2(992,454),"操作 / CONTROLS",13)
	var rows := [["WASD","移动"],["SHIFT","疾跑"],["SPACE","跳跃 / 翻越"],["C","蹲下 / 疾跑滑铲"],["V","翻滚"],["RMB","空手聚焦 · Q 换肩"],["E","交互 · H 指南"]]
	if _using_pad:
		rows = [["LS","移动 / RS 观察"],["L3","疾跑"],["A","跳跃 / 翻越"],["Y","蹲下 / 滑铲"],["B","翻滚"],["LT","空手聚焦 / R3 换肩"],["X","交互 / UP 指南"]]
	_scene_text(Vector2(710,454),"武器",13)
	var melee_rows := [["LMB","攻击 / 开火"],["RMB","近战格挡 / 步枪瞄准"],["1–5","切换武器"],["R","步枪换弹"],["F","收起"],["T","对练开关"],["M / K","地图 / 状态"]]
	if _using_pad:
		melee_rows = [["RT","攻击"],["LT","近战格挡 / 枪械瞄准"],["VIEW","背包装备 / 收起"],["键鼠","数字键选武器"]]
	for i in melee_rows.size():
		var y := 468.0+i*26
		_field_key(Vector2(710,y),melee_rows[i][0],true)
		_scene_text(Vector2(774,y+12),melee_rows[i][1],11,FIELD_MUTED)
	for i in rows.size():
		var y := 468.0+i*26
		_field_key(Vector2(992,y),rows[i][0],true)
		_scene_text(Vector2(1044,y+12),rows[i][1],11,FIELD_MUTED)

func _draw_completed() -> void:
	# Training's exit faces a bright wall. Strengthen the existing glyph edge
	# at this step only; no backing plate or other HUD styling.
	if is_instance_valid(_mission) and _mission.scene_file_path == "res://scenes/field_run.tscn":
		_scene_text(Vector2(575,180),"撤离成功",21,FIELD_WHITE,false,2)
		_scene_text(Vector2(539,205),"Start 菜单 → 重新部署" if _using_pad else "Enter 重新部署",13,FIELD_WHITE,false,2)
		return
	_scene_text(Vector2(575,180),"撤离成功",21)
	_scene_text(Vector2(539,205),"Start 菜单 → 重新部署" if _using_pad else "物资已回收 · Enter 重新部署",11,FIELD_MUTED)

func _draw_menu(cargo: int, battery: bool) -> void:
	if _menu == "settlement":
		_draw_campaign_settlement()
		return
	# One uniform scene dimmer, never framed backplates or top-edge trim.
	_text(Vector2(92,154),"已暂停",30,PAPER,true)
	_text(Vector2(92,209),_objective(),22)
	var cell := "已接入" if bool(_state.get("powered",false)) else ("1/1" if battery else "0/1")
	var supplies := "中继记录 %d/1" % cargo if bool(_state.get("relay_run", false)) else "物资 %d/2     电池 %s" % [cargo,cell]
	if bool(_state.get("survey_run", false)): supplies = "观测点 %d/2" % int(_state.get("survey_count", 0))
	_text(Vector2(92,242),str(_state.get("objective_detail", supplies)),15,MUTED)
	_text(Vector2(92,282),("部署失败 · 本次进度保留" if _redeploy_error else "重部署会重置本局"),13,MUTED)
	_text(Vector2(802,154),"视角",19,PAPER,true)
	if _controls != null and _controls.has_method("get_settings"):
		var settings: Dictionary = _controls.get_settings()
		_text(Vector2(802,209),"鼠标灵敏度     %.1f" % (float(settings.get("mouse_sensitivity",0.0022))*1000),13,MUTED)
		_text(Vector2(802,273),"镜头距离     %.1f m" % float(settings.get("camera_distance",2.8)),13,MUTED)
	_key(Vector2(92,628),"START" if _using_pad else "ESC")
	_text(Vector2(152,648),"返回行动",13,MUTED)
	_key(Vector2(280,628),"VIEW" if _using_pad else "TAB")
	_text(Vector2(340,648),"背包",13,MUTED)

func _draw_campaign_settlement() -> void:
	if ArcCampaign.web_settlement_pending:
		_text(Vector2(92, 173), "正在保存", 30)
		return
	if ArcCampaign.last_error != OK:
		_text(Vector2(92, 173), "结算未保存", 30)
		_text(Vector2(92, 229), "保存后才发放奖励。", 17, MUTED)
		return
	var result: Dictionary = ArcCampaign.receipt
	var outcome := str(result.get("outcome", ""))
	var titles := {"extracted": "成功撤离", "abandoned": "主动放弃", "failed": "行动失败"}
	_text(Vector2(92, 173), str(titles.get(outcome, "结算已保存")), 30)
	var rewards: Dictionary = result.get("rewards", {})
	var recovered := int(rewards.get("pine_recovery_token", 0))
	var detail := "无奖励"
	if outcome == "extracted":
		var records := int(rewards.get("relay_record", 0))
		var observations := int(rewards.get("survey_report", 0))
		var dispatches := int(rewards.get("depot_manifest", 0))
		var floodway_reports := int(rewards.get("floodway_report", 0))
		var ridge_records := int(rewards.get("ridge_relay_record", 0))
		var signal_archives := int(rewards.get("ridge_signal_archive", 0))
		if signal_archives > 0:
			detail = "入库：干扰源档案 ×%d" % signal_archives
		elif ridge_records > 0:
			detail = "主线完成 · 中继记录 ×%d" % ridge_records
		elif floodway_reports > 0:
			detail = "入库：水道测线报告 ×%d" % floodway_reports
		elif dispatches > 0:
			detail = "入库：调度清单 ×%d" % dispatches
		elif observations > 0:
			detail = "入库：观测报告 ×%d" % observations
		elif records > 0:
			detail = "入库：中继记录 ×%d" % records
		else:
			detail = "入库：回收物资 ×%d" % recovered if recovered > 0 else "无重复奖励"
		if int(rewards.get(FirearmItem.PULSE_ID, 0)) > 0:
			detail = detail + " · " + FirearmItem.PULSE_NAME + " ×1" if signal_archives > 0 else "入库：" + FirearmItem.PULSE_NAME + " ×1"
	_text(Vector2(92, 229), detail, 17, MUTED)
	var next_text := _settlement_footer.replace("下一项已解锁：", "下一关 · ").replace("可选支线已解锁：", "可选支线 · ")
	if _advance_error:
		_text(Vector2(92, 267), "转场失败 · 进度已保存", 15, MUTED)
	elif _settlement_footer != SAVED_SETTLEMENT_FOOTER:
		_text(Vector2(92, 267), next_text, 15, MUTED)

func _describe_settlement_successor(mission_id: String) -> String:
	if mission_id.is_empty(): return SAVED_SETTLEMENT_FOOTER
	for entry in FieldMapCatalog.maps([mission_id]):
		if entry.get("mission_id", "") == mission_id and bool(entry.get("enabled", false)):
			var title := str(entry.get("title", ""))
			if not title.is_empty():
				return ("可选支线已解锁：" + title.trim_suffix("（支线）") if mission_id == CampaignCatalog.RIDGE_SIDE_ID
					else "下一项已解锁：" + title)
	return SAVED_SETTLEMENT_FOOTER
