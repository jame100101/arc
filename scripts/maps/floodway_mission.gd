extends Node3D

const ExitDwellTick = preload("res://scripts/game/post_movement_tick.gd")
## Floodway: a continuous grounded traversal, not an interaction prompt.
signal map_ready
signal state_changed(state: Dictionary)
signal mission_completed
signal interaction_committed(id: String)

const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const REACH := 2.1
const HOLD_SECONDS := 1.0
const EXTRACT_SECONDS := 3.0
const DRY_SECONDS := 5.0
const RISING_SECONDS := 2.0
const WET_SECONDS := 4.0
const PHASE_COLORS := {"dry": Color("#72d6a7"), "rising": Color("#f3bb58"), "wet": Color("#f07665")}
const PHASE_MARKS := {"dry": "O", "rising": "!", "wet": "X"}
const ROUTES := {
	"east": [Vector3(5.5, 0.0, 5.3), Vector3(5.5, 0.0, 0.0), Vector3(5.5, 0.0, -5.3)],
	"west": [Vector3(-13.0, 1.4, 4.7), Vector3(-13.0, 1.4, 0.0), Vector3(-13.0, 1.4, -4.7)],
}

var ready_for_play := false
var phase := "dry"
var phase_remaining := DRY_SECONDS
var crossed := false
var route_kind := ""
var route_stage := 0
var _elapsed := 0.0
var _water_idle_y := 0.0
var _lens_material: StandardMaterial3D
var completed := false
var extraction := 0.0
var EXIT_CENTER := Vector3.ZERO
var _spawn := Vector3.ZERO
var _exit_publish_target: Dictionary = {}
var _request_release := false
var _pressed_last := false
var _active_id := ""
var _hold := 0.0
var _gear: Array[Dictionary] = []
var _cached_state: Dictionary = {}
var armor: Node3D
var melee: Node3D
var firearm: Node3D
@onready var player: CharacterBody3D = $Player
@onready var water: MeshInstance3D = $RunoffSurface
@onready var vitals: Node = $FieldVitals

func _ready() -> void:
	add_to_group("mission")
	_ensure_action("interact", KEY_E)
	_ensure_action("restart_run", KEY_ENTER)
	_spawn = player.global_position
	_water_idle_y = water.position.y
	_lens_material = StandardMaterial3D.new()
	_lens_material.emission_enabled = true
	$PhaseSignalSouth/Lens.material_override = _lens_material
	$PhaseSignalNorth/Lens.material_override = _lens_material
	EXIT_CENTER = $ExitCenter.global_position
	_show_phase()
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
		var item: Dictionary = melee.targets[i]
		_place_item(item, Vector3(-4.4 + i * 1.03, 0, 13.0))
		if item.id in ["weapon_sword", "weapon_axe", "weapon_spear", "weapon_shield"]:
			# Use the normal field prompt, not the duplicated training-range
			# billboards that grow into the frame on the Floodway approach.
			for child in item.body.get_children():
				if child is Label3D: child.queue_free()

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
	_tick_floodway(dt)
	if enabled and not crossed: _track_crossing()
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
		else:
			_active_id = id
	if not _active_id.is_empty():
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
	if not completed:
		if enabled and crossed and _in_exit():
			extraction = minf(1.0, extraction + dt / EXTRACT_SECONDS)
			if extraction >= 1.0:
				completed = true
				mission_completed.emit()
		else:
			extraction = 0.0
	_publish(_exit_publish_target)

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
	for item in _gear:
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

	interaction_committed.emit(str(target.id))

func _tick_floodway(dt: float) -> void:
	_elapsed = fposmod(_elapsed + dt, DRY_SECONDS + RISING_SECONDS + WET_SECONDS)
	var next_phase := "dry"
	if _elapsed < DRY_SECONDS:
		phase_remaining = DRY_SECONDS - _elapsed
	elif _elapsed < DRY_SECONDS + RISING_SECONDS:
		next_phase = "rising"
		phase_remaining = DRY_SECONDS + RISING_SECONDS - _elapsed
	else:
		next_phase = "wet"
		phase_remaining = DRY_SECONDS + RISING_SECONDS + WET_SECONDS - _elapsed
	if next_phase != phase:
		phase = next_phase
		_show_phase()
	if not crossed and phase == "wet" and route_kind == "east":
		_reset_route()
	var lift := 0.0
	if phase == "rising":
		lift = lerpf(0.0, 0.8, 1.0 - phase_remaining / RISING_SECONDS)
	elif phase == "wet":
		# A visible high-water strip during peak flow; cosmetic, no force or damage.
		lift = lerpf(0.8, 0.0, 1.0 - minf(1.0, phase_remaining / 0.85))
	water.position.y = _water_idle_y + lift
	water.visible = phase != "dry"

func _show_phase() -> void:
	var tint: Color = PHASE_COLORS[phase]
	_lens_material.albedo_color = tint
	_lens_material.emission = tint
	$PhaseSignalSouth/PhaseMark.text = PHASE_MARKS[phase]
	$PhaseSignalNorth/PhaseMark.text = PHASE_MARKS[phase]

func _reset_route() -> void:
	route_kind = ""
	route_stage = 0

func _track_crossing() -> void:
	var point := player.global_position
	if route_stage == 0:
		if not player.is_on_floor(): return
		for kind: String in ["west", "east"]:
			# Use a full dry start window; an already in-progress east attempt
			# may clear during the visible amber warning before flow arrives.
			if kind == "east" and phase != "dry": continue
			var route: Array = ROUTES[kind]
			if _at_gate(point, route[0]):
				route_kind = kind
				route_stage = 1
				return
		return
	var route: Array = ROUTES[route_kind]
	var corridor: Vector3 = route[1]
	if absf(point.x - corridor.x) > 1.85 or absf(point.y - corridor.y) > 0.48 or point.z > route[0].z + 0.9 or point.z < route[2].z - 0.9 or not player.is_on_floor():
		_reset_route()
		return
	if _at_gate(point, route[route_stage]):
		route_stage += 1
		if route_stage == 3:
			crossed = true
			interaction_committed.emit(Catalog.FLOOD_CROSSED)

func _at_gate(point: Vector3, center: Vector3) -> bool:
	return absf(point.x - center.x) <= 1.75 and absf(point.z - center.z) <= 0.72 and absf(point.y - center.y) <= 0.45

func minimap_floor_bodies() -> Array[Node3D]:
	return [$BankSouth, $BankNorth]

func _prefers_east_crossing() -> bool:
	# An ongoing east attempt may finish in amber. A new one can only start
	# during the dry window, regardless of which bank the player is nearer.
	return route_kind == "east" or (route_kind.is_empty() and phase == "dry" and player.global_position.x > 2.0)

func minimap_markers() -> Array[Dictionary]:
	if completed: return []
	if crossed:
		return [{"id": "extraction", "kind": "exit", "world": $ExitCenter.global_position, "active": true}]
	var east: Array[Marker3D] = [$EastEntry, $EastMid, $EastFar]
	var west: Array[Marker3D] = [$WestEntry, $WestMid, $WestFar]
	var east_active := _prefers_east_crossing()
	return [
		{"id": "east_crossing", "kind": "console", "world": east[mini(route_stage, 2) if route_kind == "east" else 0].global_position, "active": east_active},
		{"id": "west_crossing", "kind": "console", "world": west[mini(route_stage, 2) if route_kind == "west" else 0].global_position, "active": not east_active},
	]

func _publish(target: Dictionary) -> void:
	var step := 2 if completed else 1 if crossed else 0
	var objectives := ["沿西侧高桥或东侧低桥穿越泄洪渠", "穿越已记录，前往北岸出口", "撤离完成"]
	var phase_detail := str({"dry":"东桥退水，可从南侧起步", "rising":"东桥水位上涨，不要进入", "wet":"东桥过流，不计入路线；可等退水或走西桥"}[phase])
	if phase == "rising" and route_kind == "east":
		phase_detail = "东桥水位上涨，已上桥就尽快通过"
	var detail := "撤离完成" if completed else "北岸出口内停留撤离" if crossed else phase_detail
	var marker: Vector3 = EXIT_CENTER + Vector3.UP if crossed else ROUTES.west[0] + Vector3.UP
	var label := "北岸出口" if crossed else "西侧高桥 · 常开"
	if not crossed and _prefers_east_crossing():
		marker = ROUTES.east[mini(route_stage, 2)] + Vector3.UP
		label = "东侧低桥"
	elif not crossed and route_kind == "west":
		marker = ROUTES.west[mini(route_stage, 2)] + Vector3.UP
	var ready := _can_use(target) and not completed
	if not target.is_empty():
		marker = target.point
		label = _target_label(str(target.id))
	var kind := str(target.get("kind", ""))
	var action := str(target.get("action", target.get("label", "")))
	_cached_state = {
		"step":step, "objective_zh":objectives[step], "objective_detail":detail,
		"objective_detail_priority": phase == "rising" and not crossed and not completed,
		"cargo":{"supplies":0, "battery":0}, "supplies":0, "battery":false,
		"powered":crossed, "phase":phase, "phase_remaining":phase_remaining, "crossed":crossed, "route_kind":route_kind, "route_stage":route_stage, "extraction":extraction, "extraction_seconds":EXTRACT_SECONDS, "completed":completed,
		"interaction_kind":kind, "interaction_id":str(target.get("id", "")), "interaction_name":action,
		"interaction_requires_release":_request_release, "interaction_tap":kind in ["rifle","armor","weapon"],
		"interaction_finishing_pickup":kind == "weapon" and not _active_id.is_empty(),
		"interaction_progress":clampf(_hold / HOLD_SECONDS, 0.0, 1.0), "interaction_ready":ready,
		"target_world":marker, "target_label":label, "target_visible":not completed,
		"distance":player.global_position.distance_to(marker), "status":detail,
		"inventory_manifest":[], "player_stats":get_player_stats(),
		"melee":melee.get_state(), "armor":armor.get_state(),
	}
	state_changed.emit(_cached_state)

func get_ui_state() -> Dictionary:
	return _cached_state

func get_player_stats() -> Dictionary:
	return vitals.get_state() if is_instance_valid(vitals) else {}

func _target_label(id: String) -> String:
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
	_elapsed = 0.0
	phase = "dry"
	phase_remaining = DRY_SECONDS
	crossed = false
	_reset_route()
	completed = false
	extraction = 0.0
	water.position.y = _water_idle_y
	water.hide()
	_show_phase()
	vitals.reset_for_run()
	armor.reset_for_run()
	melee.reset_for_run()
	firearm.reset_for_run()
	cancel_interaction()
