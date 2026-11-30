extends Node3D

const ExitDwellTick = preload("res://scripts/game/post_movement_tick.gd")
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
## The relay site binds real enemy defeats to one active sortie.
signal map_ready
signal state_changed(state: Dictionary)
signal mission_completed
signal interaction_committed(id: String)

const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const REACH := 2.1
const HOLD_SECONDS := 1.0
const EXTRACT_SECONDS := 3.0
const Defense = preload("res://scripts/campaign/ridge_relay_objective.gd")
const Guard = preload("res://scripts/enemies/ridge_relay_guard.gd")
const RELAY_RADIUS := 3.0
const Jammer = preload("res://scripts/enemies/ridge_jammer.gd")
const Inspector = preload("res://scripts/enemies/ridge_signal_inspector.gd")
const INSPECTOR_PATROL := [Vector3(8.0, 0.0, 7.0), Vector3(10.0, 0.0, 7.0)]
const REINFORCEMENT_ENTRY := Vector3(9.5, 0.0, 6.0)
const SIDE_HOLD_SECONDS := 1.7
const JAMMER_LOCATION := Vector3(6.0, 0.0, 3.0)
const CACHE_LOCATION := Vector3(0.0, 0.8, 0.0)

var ready_for_play := false
var defense := Defense.new()
var side_contract := false
var side_jammer: StaticBody3D
var side_inspector: CharacterBody3D
var side_reinforcement: CharacterBody3D
var _side_alarm_consumed := false
var side_disabled := false
var side_sampled := false
var _side_target: Dictionary = {}
var _cache_mesh: MeshInstance3D
var _actors: Array[Node3D] = []
var defended := false
var _setup_failed := false
var _beacon_mat: StandardMaterial3D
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
var _pulse_picked_from_world := false
@onready var player: CharacterBody3D = $Player
@onready var relay_center: Vector3 = $RelayCenter.global_position
@onready var vitals: Node = $FieldVitals

func _ready() -> void:
	add_to_group("mission")
	_ensure_action("interact", KEY_E)
	_ensure_action("restart_run", KEY_ENTER)
	_spawn = player.global_position
	EXIT_CENTER = $ExitCenter.global_position
	_beacon_mat = $RelayBeacon/Lens.material_override.duplicate() as StandardMaterial3D
	$RelayBeacon/Lens.material_override = _beacon_mat
	defense.wave_requested.connect(_spawn_wave)
	defense.defense_completed.connect(_record_defense)
	defense.reset_for_sortie()
	_add_field_gear()
	_request_release = Input.is_action_pressed("interact")
	side_contract = ArcCampaign.pending_mission(self) == Catalog.RIDGE_SIDE_ID
	if side_contract:
		firearm.add_pulse_pickup(Vector3(-2.8,0,9.8))
		firearm.add_prism_pickup(Vector3(-4.5,0,10.5))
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
	if side_contract:
		_start_side()
		_issue_owned_pulse()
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
	defense.cancel_sortie()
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
		if item.id == "weapon_shield":
			# The HUD owns the shield prompt. Its duplicate range billboard
			# is close enough to cut into the left edge at both Ridge entries.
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
		if target.kind in [FirearmItem.ID, FirearmItem.PULSE_ID, FirearmItem.PRISM_ID, "armor"]:
			_commit(target)
			target = {}
		elif held or is_pickup:
			_active_id = id
	if not _active_id.is_empty() and target.kind != "ridge_signal":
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
	# The player has resolved movement for this tick, including takeoff.
	if not _character_can_act(): defense.cancel_sortie()
	if not side_contract: defense.advance(dt, _at_relay(), enabled and not _setup_failed and not completed)
	elif _active_id == Catalog.RIDGE_SIGNAL_SAMPLED:
		_advance_scanner_after_movement(dt, enabled)
	if not completed:
		if enabled and (side_sampled if side_contract else defended) and _in_exit():
			extraction = minf(1.0, extraction + dt / EXTRACT_SECONDS)
			if extraction >= 1.0:
				completed = true
				mission_completed.emit()
		else:
			extraction = 0.0
	_publish(_exit_publish_target)


func _advance_scanner_after_movement(dt: float, enabled: bool) -> void:
	# Check current reach, line of sight and floor contact before accruing or committing.
	var target := _nearest_target()
	var held := Input.is_action_pressed("interact")
	_exit_publish_target = target
	if not enabled or completed or not held or target.get("id") != _active_id or not _can_use(target):
		_active_id = ""
		_hold = 0.0
		_request_release = held
		return
	_hold += dt
	if _hold >= SIDE_HOLD_SECONDS:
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
	if side_contract and not _side_target.is_empty(): _gear.append(_side_target)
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
		FirearmItem.ID,FirearmItem.PULSE_ID,FirearmItem.PRISM_ID: return firearm.can_pickup(target)
		"weapon": return melee.can_pickup(target) and melee.can_reach_pickup(target)
		"armor": return armor.can_equip(target)
		"ridge_signal": return side_contract and side_disabled and not side_sampled and not _setup_failed and ArcCampaign.owns(self)

	return false

func _commit(target: Dictionary) -> void:
	if not _can_use(target): return
	match target.kind:
		FirearmItem.ID,FirearmItem.PULSE_ID,FirearmItem.PRISM_ID:
			if not firearm.pickup_from(target): return
			if side_contract and target.id == FirearmItem.PULSE_ID:
				_pulse_picked_from_world = true
		"weapon":
			if not melee.pickup_from(target, true): return
		"armor":
			if not armor.equip_from(target): return
		"ridge_signal":
			side_sampled = true
			target.taken = true
			_cache_mesh.hide()
			_set_beacon(Color("#75d9a7"))

	interaction_committed.emit(str(target.id))

func has_recovered_pulse() -> bool:
	return side_contract and _pulse_picked_from_world and melee._find(FirearmItem.PULSE_ID) >= 0

func _issue_owned_pulse() -> void:
	if not _setup_failed and ArcCampaign.can_issue_ridge_pulse(self):
		firearm.issue_recovered_pulse()

func _start_side() -> void:
	_reset_side_patrol()
	if is_instance_valid(side_jammer):
		side_jammer.set_physics_process(false)
		side_jammer.set_deferred("collision_layer", 0)
		side_jammer.set_deferred("collision_mask", 0)
		side_jammer.queue_free()
	if is_instance_valid(_cache_mesh):
		_cache_mesh.queue_free()
	side_disabled = false
	side_sampled = false
	var scanner := Jammer.new()
	scanner.position = JAMMER_LOCATION
	add_child(scanner)
	if scanner.setup(player, melee) != OK:
		scanner.queue_free()
		side_jammer = null
		_setup_failed = true
		_side_target = {}
		return
	side_jammer = scanner
	scanner.defeated.connect(_side_defeat.bind(scanner), CONNECT_ONE_SHOT)
	_cache_mesh = MeshInstance3D.new()
	var shape := PrismMesh.new()
	shape.size = Vector3(0.42, 0.40, 0.24)
	_cache_mesh.mesh = shape
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#6d9a96")
	material.metallic = 0.45
	material.roughness = 0.64
	_cache_mesh.material_override = material
	_cache_mesh.position = CACHE_LOCATION - Vector3.UP * 0.45
	add_child(_cache_mesh)
	_side_target = {"id":Catalog.RIDGE_SIGNAL_SAMPLED, "point": to_global(CACHE_LOCATION),
		"taken":false, "kind":"ridge_signal", "action":"下载干扰样本"}
	_set_beacon(Color("#e59569"))
	_start_side_patrol()

func _reset_side_patrol() -> void:
	for actor in [side_inspector, side_reinforcement]:
		if is_instance_valid(actor):
			actor.set_physics_process(false)
			actor.set_deferred("collision_layer", 0)
			actor.set_deferred("collision_mask", 0)
			actor.queue_free()
	side_inspector = null
	side_reinforcement = null
	_side_alarm_consumed = false

func _start_side_patrol() -> void:
	var inspector := Inspector.new()
	inspector.name = "RidgeSignalInspector"
	inspector.position = INSPECTOR_PATROL[0]
	add_child(inspector)
	var world_points := PackedVector3Array([to_global(INSPECTOR_PATROL[0]), to_global(INSPECTOR_PATROL[1])])
	if inspector.setup(player, world_points, melee) != OK:
		inspector.queue_free()
		return
	side_inspector = inspector
	inspector.reinforcement_requested.connect(_on_side_alarm.bind(inspector), CONNECT_ONE_SHOT)

func _on_side_alarm(inspector: CharacterBody3D) -> void:
	if not side_contract or completed or _side_alarm_consumed or not ready_for_play: return
	if not is_instance_valid(inspector) or inspector != side_inspector or inspector.is_queued_for_deletion(): return
	if not ArcCampaign.owns(self) or not player.input_enabled or not _character_can_act(): return
	_side_alarm_consumed = true
	var guard := Guard.new()
	guard.name = "RidgeSideReinforcement"
	guard.position = REINFORCEMENT_ENTRY
	guard.rotation.y = PI * 0.5
	add_child(guard)
	var world_points := PackedVector3Array([to_global(Vector3(8.0, 0.0, 5.2)), to_global(REINFORCEMENT_ENTRY)])
	if guard.setup(player, world_points, melee) != OK:
		guard.queue_free()
		return
	side_reinforcement = guard

func _side_defeat(scanner: StaticBody3D) -> void:
	if not is_instance_valid(scanner) or scanner != side_jammer or scanner.is_queued_for_deletion():
		return
	if not side_contract or side_disabled or not _character_can_act() or not ArcCampaign.owns(self):
		return
	side_disabled = true
	_set_beacon(Color("#8eafca"))
	interaction_committed.emit(Catalog.RIDGE_JAMMER_DISABLED)

func _at_relay() -> bool:
	var offset := player.global_position - relay_center
	return player.is_on_floor() and absf(offset.y) < 0.40 and Vector2(offset.x, offset.z).length_squared() <= RELAY_RADIUS * RELAY_RADIUS

func _spawn_wave(attempt: int, wave: int) -> void:
	_set_beacon(Color("#f2ac63"))
	var start: Vector3 = $WaveSpawnSE.global_position if wave == 1 else $WaveSpawnNW.global_position
	var lane: Vector3 = $WaveLaneSE.global_position if wave == 1 else $WaveLaneNW.global_position
	var lateral := (lane - start).cross(Vector3.UP).normalized()
	_clear_actors()
	for slot in Defense.WAVE_COUNTS[wave - 1]:
		var guard := Guard.new()
		guard.ridge_shell = Guard.Shell.SCOUT if wave == 1 else Guard.Shell.GUARD
		var side: float = (float(slot) - (float(Defense.WAVE_COUNTS[wave - 1]) - 1.0) * 0.5) * 1.22
		guard.position = to_local(start + lateral * side)
		guard.rotation.y = atan2(start.x - lane.x, start.z - lane.z)
		add_child(guard)
		var points := PackedVector3Array([lane + lateral * side, start + lateral * side])
		if guard.setup(player, points, melee) != OK:
			guard.queue_free()
			_setup_failed = true
			defense.cancel_sortie()
			_clear_actors()
			return
		_actors.append(guard)
		guard.defeated.connect(_on_guard_defeated.bind(guard, attempt, wave, slot), CONNECT_ONE_SHOT)

func _on_guard_defeated(guard: Node3D, attempt: int, wave: int, slot: int) -> void:
	if not is_instance_valid(guard) or not guard in _actors or guard.is_queued_for_deletion():
		return
	if not _character_can_act() or not player.input_enabled or not ArcCampaign.owns(self):
		return
	defense.record_defeat(attempt, wave, slot)

func _clear_actors() -> void:
	for actor in _actors:
		if is_instance_valid(actor):
			actor.set_physics_process(false)
			actor.set_deferred("collision_layer", 0)
			actor.set_deferred("collision_mask", 0)
			actor.queue_free()
	_actors.clear()

func _record_defense(attempt: int) -> void:
	if defended or attempt != defense.attempt or not ArcCampaign.owns(self):
		return
	defended = true
	_set_beacon(Color("#75d9a7"))
	interaction_committed.emit(Catalog.RIDGE_DEFENDED)

func _set_beacon(tint: Color) -> void:
	_beacon_mat.albedo_color = tint
	_beacon_mat.emission = tint

func minimap_floor_bodies() -> Array[Node3D]:
	return [$RockBench]

func minimap_markers() -> Array[Dictionary]:
	if completed: return []
	if (side_sampled if side_contract else defended):
		return [{"id": "extraction", "kind": "exit", "world": $ExitCenter.global_position, "active": true}]
	if not side_contract:
		return [{"id": "ridge_relay", "kind": "console", "world": $RelayCenter.global_position, "active": true}]
	if side_disabled:
		return [{"id": "ridge_signal_sample", "kind": "console", "world": _side_target.point, "active": true}]
	if not is_instance_valid(side_jammer): return []
	return [{"id": "ridge_jammer", "kind": "console", "world": side_jammer.global_position, "active": true}]

func _publish(target: Dictionary) -> void:
	var step := 3 if completed else 2 if defended else 1 if defense.started else 0
	var objectives := ["进入中继区即开始传输", "守住中继区，清除两波巡逻机器人", "传输完成，前往北侧撤离点", "撤离完成"]
	var remaining := maxi(0, ceili(Defense.RELAY_SECONDS - defense.relay_seconds))
	var details := ["", "第 %d 波 / 2 · 剩余 %d · 传输还需 %d 秒" % [defense.wave, defense.remaining_enemies(), remaining], "在北侧撤离点停留三秒", "撤离完成"]
	if _setup_failed: details[1] = "遭遇未能启动，请暂停并重新部署"
	var marker: Vector3 = EXIT_CENTER + Vector3.UP if step >= 2 else relay_center + Vector3.UP
	var label := "北侧撤离点" if step >= 2 else "山脊中继区"
	if side_contract:
		step = 3 if completed else 2 if side_sampled else 1 if side_disabled else 0
		objectives = ["停用干扰装置", "返回中继区下载样本", "样本已下载，前往北侧撤离点", "撤离完成"]
		details = ["装置会蓄能，借遮挡打断它", "在中继区按住交互键", "在北侧撤离点停留三秒", "撤离完成"]
		if _setup_failed: details[0] = "装置未能启动，请重新部署"
		marker = EXIT_CENTER + Vector3.UP if step >= 2 else to_global(CACHE_LOCATION if side_disabled else JAMMER_LOCATION + Vector3.UP)
		label = "北侧撤离点" if step >= 2 else "中继样本" if side_disabled else "干扰装置"
	var ready := _can_use(target) and not completed
	if not target.is_empty() and not (target.get("kind") == "ridge_signal" and not side_disabled):
		marker = target.point
		label = _target_label(str(target.id))
	var kind := str(target.get("kind", ""))
	# Reaching the scanner with a held but unowned press cannot start it.
	# Publish the existing release cue without changing the input gate.
	var inactive_scanner_hold := kind == "ridge_signal" and ready and _pressed_last and _active_id != str(target.get("id", ""))
	var action := str(target.get("action", target.get("label", "")))
	_cached_state = {
		"step":step, "objective_zh":objectives[step], "objective_detail":details[step],
		"cargo":{"supplies":0, "battery":0}, "supplies":0, "battery":false,
		"powered":defended, "defense_wave":defense.wave, "defense_remaining":defense.remaining_enemies(), "defense_seconds":defense.relay_seconds, "side_contract":side_contract, "side_disabled":side_disabled, "side_sampled":side_sampled, "extraction":extraction, "extraction_seconds":EXTRACT_SECONDS, "completed":completed,
		"interaction_kind":kind, "interaction_id":str(target.get("id", "")), "interaction_name":action,
		"interaction_requires_release":_request_release or inactive_scanner_hold, "interaction_tap":kind in [FirearmItem.ID, FirearmItem.PULSE_ID, FirearmItem.PRISM_ID, "armor", "weapon"],
		"interaction_finishing_pickup":kind == "weapon" and not _active_id.is_empty(),
		"interaction_progress":clampf(_hold / (SIDE_HOLD_SECONDS if kind == "ridge_signal" else HOLD_SECONDS), 0.0, 1.0), "interaction_ready":ready,
		"target_world":marker, "target_label":label, "target_visible":not completed,
		"distance":player.global_position.distance_to(marker), "status":details[step],
		"inventory_manifest":[], "player_stats":get_player_stats(),
		"melee":melee.get_state(), "armor":armor.get_state(),
	}
	state_changed.emit(_cached_state)

func get_ui_state() -> Dictionary:
	return _cached_state

func get_player_stats() -> Dictionary:
	return vitals.get_state() if is_instance_valid(vitals) else {}

func _target_label(id: String) -> String:
	if id == Catalog.RIDGE_SIGNAL_SAMPLED: return "中继样本"
	if FirearmItem.supports(id): return FirearmItem.item_name(id)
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
	defense.cancel_sortie()
	_clear_actors()
	defense.reset_for_sortie()
	defended = false
	_setup_failed = false
	_set_beacon(Color("#8eafca"))
	completed = false
	extraction = 0.0
	vitals.reset_for_run()
	armor.reset_for_run()
	melee.reset_for_run()
	firearm.reset_for_run()
	_pulse_picked_from_world = false
	if side_contract:
		_start_side()
		_issue_owned_pulse()
	cancel_interaction()
