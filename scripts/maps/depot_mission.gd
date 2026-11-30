extends Node3D

const ExitDwellTick = preload("res://scripts/game/post_movement_tick.gd")
## Small independent scene adapter. Only physically completed, bound-world
## actions reach the same durable sortie authority as the forest.
signal map_ready
signal state_changed(state: Dictionary)
signal mission_completed
signal interaction_committed(id: String)

const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const REACH := 2.1
const HOLD_SECONDS := 1.0
const EXTRACT_SECONDS := 3.0
const GATE_LIFT := 3.7
const LIFT_SPEED := 3.15

var ready_for_play := false
var powered := false
var transmitted := false
var completed := false
var extraction := 0.0
var EXIT_CENTER := Vector3.ZERO
var _spawn := Vector3.ZERO
var _exit_publish_target: Dictionary = {}
var _gate_closed_y := 0.0
var _gate_fully_open := false
var _request_release := false
var _pressed_last := false
var _active_id := ""
var _hold := 0.0
var _targets: Array[Dictionary] = []
var _gear: Array[Dictionary] = []
var _cached_state: Dictionary = {}
var armor: Node3D
var melee: Node3D
var firearm: Node3D
@onready var player: CharacterBody3D = $Player
@onready var gate: StaticBody3D = $Gate
@onready var vitals: Node = $FieldVitals

func _ready() -> void:
	add_to_group("mission")
	_ensure_action("interact", KEY_E)
	_ensure_action("restart_run", KEY_ENTER)
	_spawn = player.global_position
	_gate_closed_y = gate.position.y
	EXIT_CENTER = $ExitCenter.global_position
	_targets = [
		{"id":Catalog.DEPOT_POWER, "name":"西侧供电柜", "action":"启动闸门供电", "kind":"depot_control", "point":$PowerPoint.global_position, "taken":false},
		{"id":Catalog.DEPOT_SENT, "name":"北侧调度台", "action":"传送调度清单", "kind":"depot_control", "point":$DispatchPoint.global_position, "taken":false},
	]
	_add_field_gear()
	_request_release = Input.is_action_pressed("interact")
	var error: Error = ArcCampaign.bind_world(self)
	if error != OK:
		$FieldControls.set_menu_open(true)
		var dialog := AcceptDialog.new()
		dialog.title = "行动未开始"
		dialog.dialog_text = "无法保存本次出击。返回主菜单后再试。"
		dialog.ok_button_text = "返回主菜单"
		dialog.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(dialog)
		dialog.confirmed.connect(_return_to_menu)
		dialog.canceled.connect(_return_to_menu)
		dialog.popup_centered.call_deferred()
		return
	ready_for_play = true
	var exit_dwell_tick := ExitDwellTick.new()
	exit_dwell_tick.name = "ExitDwellTick"
	exit_dwell_tick.process_physics_priority = player.process_physics_priority + 1
	exit_dwell_tick.evaluate = _advance_extraction
	add_child(exit_dwell_tick)
	_publish({})
	map_ready.emit()

func _return_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/front_menu.tscn")

func _exit_tree() -> void:
	var session := get_node_or_null("/root/ArcCampaign")
	if session != null: session.leave_scene(self)

func _ensure_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)

func rifle_pickup_position() -> Vector3:
	return Vector3(-2.8, 0, 11.6)

func _add_field_gear() -> void:
	armor = preload("res://scripts/game/armor_system.gd").new()
	armor.name = "FieldArmor"
	add_child(armor)
	melee = preload("res://scripts/game/melee_system.gd").new()
	melee.name = "FieldMelee"
	add_child(melee)
	firearm = preload("res://scripts/game/firearm_system.gd").new()
	firearm.name = "FieldFirearm"
	add_child(firearm)
	for child in melee.get_children():
		if child is OmniLight3D or child is Label3D or (child is StaticBody3D and child in melee.training_targets) or (child is MeshInstance3D and child != melee.trail):
			child.queue_free()
	melee.training_targets.clear()
	for child in firearm.get_children():
		if child is Label3D: child.queue_free()
	for child in armor.targets:
		if child.slot != "chest":
			child.body.queue_free()
	armor.targets = armor.targets.filter(func(item: Dictionary) -> bool: return item.slot == "chest")
	for i in armor.targets.size():
		_place_item(armor.targets[i], Vector3(2.8 + i * 1.1, 0, 12.1))
	for i in melee.targets.size():
		_place_item(melee.targets[i], Vector3(-4.4 + i * 1.03, 0, 13.0))

func _place_item(item: Dictionary, point: Vector3) -> void:
	var old: Vector3 = item.body.global_position
	var old_reach: Vector3 = item.point
	item.body.global_position = point
	item.point = point + old_reach - old

func _character_can_act() -> bool:
	return is_instance_valid(vitals) and vitals.health > 0

func cancel_interaction() -> void:
	_request_release = Input.is_action_pressed("interact")
	# Sample the current level; menus suspend the normal physics history.
	_pressed_last = _request_release
	_hold = 0.0
	_active_id = ""
	if is_instance_valid(melee): melee.cancel_pickup_motion()
	if ready_for_play: _publish({})

func _physics_process(delta: float) -> void:
	if not ready_for_play: return
	var dt := clampf(delta, 0.0, 0.05)
	var held := Input.is_action_pressed("interact")
	var controls := get_node_or_null("FieldControls") as FieldControls
	var tapped := controls.take_interact_press() if controls else false
	var pressed := (held and not _pressed_last) or tapped
	_pressed_last = held
	if not held: _request_release = false
	var enabled: bool = player.input_enabled and _character_can_act() and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless")
	if powered and not _gate_fully_open:
		gate.position.y = move_toward(gate.position.y, _gate_closed_y + GATE_LIFT, dt * LIFT_SPEED)
		_gate_fully_open = is_equal_approx(gate.position.y, _gate_closed_y + GATE_LIFT)
	var target := _nearest_target()
	var usable := enabled and not completed and _can_use(target)
	var id := str(target.get("id", ""))
	# A tap starts contact-timed loot; mission objectives keep their held input.
	var is_pickup: bool = target.get("kind", "") == "weapon"
	if not usable or id != _active_id or (not held and not is_pickup) or (is_pickup and _hold > HOLD_SECONDS + 0.9):
		if not _active_id.is_empty() and is_instance_valid(melee): melee.cancel_pickup_motion()
		_hold = 0.0
		_active_id = ""
	if pressed and usable and not _request_release and _active_id.is_empty():
		if target.kind in ["rifle", "armor"]:
			_commit(target)
			target = {}
		elif held or is_pickup:
			_active_id = id
	if not _active_id.is_empty() and target.kind != "depot_control":
		_hold += dt
		if target.kind == "weapon":
			melee.preview_pickup(target, clampf(_hold / HOLD_SECONDS, 0.0, 1.0))
		if _hold >= HOLD_SECONDS and (target.kind != "weapon" or melee.pickup_contact_ready()):
			_commit(target)
			target = {}
			cancel_interaction()
	_exit_publish_target = target

func _advance_extraction(delta: float) -> void:
	if not ready_for_play: return
	var dt := clampf(delta, 0.0, 0.05)
	var enabled: bool = player.input_enabled and _character_can_act() and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless")
	if _active_id in [Catalog.DEPOT_POWER, Catalog.DEPOT_SENT]:
		_advance_control_after_movement(dt, enabled)
	if not completed:
		if enabled and transmitted and _in_exit():
			extraction = minf(1.0, extraction + dt / EXTRACT_SECONDS)
			if extraction >= 1.0:
				completed = true
				mission_completed.emit()
		else:
			extraction = 0.0
	_publish(_exit_publish_target)


func _advance_control_after_movement(dt: float, enabled: bool) -> void:
	# Accrue only while the current player pose is grounded and in reach.
	var target := _nearest_target()
	var held := Input.is_action_pressed("interact")
	_exit_publish_target = target
	if not enabled or completed or not held or target.get("id") != _active_id or not _can_use(target):
		_active_id = ""
		_hold = 0.0
		_request_release = held
		return
	_hold += dt
	if _hold >= HOLD_SECONDS:
		_commit(target)
		_exit_publish_target = {}
		cancel_interaction()

func _in_exit() -> bool:
	var offset := player.global_position - EXIT_CENTER
	return absf(offset.x) <= 1.75 and absf(offset.z) <= 1.75 and absf(offset.y) < 0.55 and player.is_on_floor()

func _nearest_target() -> Dictionary:
	var result: Dictionary = {}
	var best := REACH
	_gear.clear()
	_gear.append_array(armor.targets)
	_gear.append_array(melee.targets)
	_gear.append_array(firearm.targets)
	var available := _targets + _gear
	for item in available:
		if item.taken: continue
		var point: Vector3 = item.point
		var distance := (player.global_position + Vector3.UP).distance_to(point)
		if distance >= best: continue
		var query := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * 1.35, point, 3, [player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == item.get("body"):
			result = item
			best = distance
	return result

func _can_use(target: Dictionary) -> bool:
	if target.is_empty() or target.taken or not player.is_on_floor() or not _character_can_act(): return false
	match target.kind:
		"rifle": return firearm.can_pickup(target)
		"weapon": return melee.can_pickup(target) and melee.can_reach_pickup(target)
		"armor": return armor.can_equip(target)
	if target.id == Catalog.DEPOT_POWER: return not powered
	if target.id == Catalog.DEPOT_SENT: return powered and _gate_fully_open and not transmitted
	return false

func _commit(target: Dictionary) -> void:
	if not _can_use(target): return
	match target.kind:
		"rifle":
			if not firearm.pickup_from(target): return
		"weapon":
			if not melee.pickup_from(target, true): return
		"armor":
			if not armor.equip_from(target): return
		"depot_control":
			target.taken = true
			if target.id == Catalog.DEPOT_POWER:
				powered = true
				_light("PowerLamp", true)
			else:
				transmitted = true
				_light("DispatchLamp", true)
				_light("ExitLamp", true)
	interaction_committed.emit(str(target.id))

func _light(path: String, enabled: bool) -> void:
	var lamp := get_node_or_null(path) as MeshInstance3D
	if lamp == null: return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#81d9bf") if enabled else Color("#a7793c")
	mat.emission_enabled = enabled
	mat.emission = Color("#5ad7af")
	lamp.material_override = mat

# Depot has two ordered controls and a gated exit, not the training map's
# parallel pickup list. Supply only the currently valid authored objective.
func minimap_markers() -> Array[Dictionary]:
	if not ready_for_play or completed or not _character_can_act() or ArcCampaign.has_outcome(self):
		return []
	if transmitted:
		return [{"id": "extraction", "kind": "exit", "world": EXIT_CENTER, "active": true}]
	if not powered:
		return [{"id": Catalog.DEPOT_POWER, "kind": "console", "world": $PowerPoint.global_position, "active": true}]
	if _gate_fully_open:
		return [{"id": Catalog.DEPOT_SENT, "kind": "console", "world": $DispatchPoint.global_position, "active": true}]
	# The existing objective says the physical gate is still opening.
	return []

func _publish(target: Dictionary) -> void:
	var step := 3 if completed else 2 if transmitted else 1 if powered else 0
	var objectives := ["到西侧供电柜启动闸门", "穿过闸门，传送货运清单", "前往北环出口并停留", "撤离完成"]
	var detail := ["闸门未供电", "闸门已开启" if _gate_fully_open else "闸门开启中", "调度清单已传送", "撤离完成"]
	var goal: Dictionary = _targets[mini(step, 1)]
	var marker: Vector3 = EXIT_CENTER + Vector3.UP if step >= 2 else goal.point
	var label := "北环出口" if step >= 2 else str(goal.name)
	var ready := _can_use(target) and not completed
	if not target.is_empty():
		marker = target.point
		label = _target_label(str(target.id))
	var kind := str(target.get("kind", ""))
	var action := str(target.get("action", target.get("label", "")))
	# The gate only starts on a fresh press. A hold acquired elsewhere
	# or interrupted by leaving the control cannot resume automatically.
	var inactive_control_hold := kind == "depot_control" and ready and _pressed_last and _active_id != str(target.get("id", ""))
	_cached_state = {
		"step":step, "objective_zh":objectives[step], "objective_detail":detail[step],
		"cargo":{"supplies":0, "battery":0}, "supplies":0, "battery":false,
		"powered":powered, "extraction":extraction, "extraction_seconds":EXTRACT_SECONDS, "completed":completed,
		"interaction_kind":kind, "interaction_id":str(target.get("id", "")), "interaction_name":action,
		"interaction_requires_release":_request_release or inactive_control_hold, "interaction_tap":kind in ["rifle","armor","weapon"],
		"interaction_finishing_pickup":kind == "weapon" and not _active_id.is_empty(),
		"interaction_progress":clampf(_hold / HOLD_SECONDS, 0.0, 1.0), "interaction_ready":ready,
		"target_world":marker, "target_label":label, "target_visible":not completed,
		"distance":player.global_position.distance_to(marker), "status":detail[step],
		"inventory_manifest":[], "player_stats":get_player_stats(),
		"melee":melee.get_state(), "armor":armor.get_state(),
	}
	state_changed.emit(_cached_state)

func get_ui_state() -> Dictionary:
	return _cached_state

func get_player_stats() -> Dictionary:
	return vitals.get_state() if is_instance_valid(vitals) else {}

func _target_label(id: String) -> String:
	for item in _targets:
		if item.id == id: return item.name
	if id == "rifle": return "训练步枪"
	if id.begins_with("weapon_"): return str(melee.Catalog.DATA.get(id.trim_prefix("weapon_"), {}).get("name", "武器"))
	for item in armor.targets:
		if item.id == id: return str(armor.Catalog.DATA[item.slot].name)
	return "野战装备"

func _unhandled_input(event: InputEvent) -> void:
	if completed and not ArcCampaign.owns(self) and event.is_action_pressed("restart_run"):
		restart_run()

func restart_run() -> void:
	if not ready_for_play: return
	if ArcCampaign.owns(self):
		var error: Error = ArcCampaign.redeploy(self)
		if error != OK:
			ArcCampaign.last_error = error
			ArcCampaign.settlement_changed.emit()
			return
	player.teleport(_spawn, 0.0)
	gate.position.y = _gate_closed_y
	powered = false
	_gate_fully_open = false
	transmitted = false
	completed = false
	extraction = 0.0
	for target in _targets: target.taken = false
	for lamp in ["PowerLamp","DispatchLamp","ExitLamp"]: _light(lamp, false)
	vitals.reset_for_run()
	armor.reset_for_run()
	melee.reset_for_run()
	firearm.reset_for_run()
	cancel_interaction()
