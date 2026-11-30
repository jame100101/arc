extends Node3D
## Small, deliberately legible whitebox retrieval/extraction mission.
signal state_changed(state: Dictionary)
signal mission_completed
signal interaction_committed(id: String)

const REACH := 2.25
const HOLD_SECONDS := 1.25
const EXTRACT_SECONDS := 4.0
const SPAWN := Vector3(0, 0.04, 12)
const EXIT_CENTER := Vector3(0, 0, -24)
const Layout = preload("res://scripts/game/field_layout.gd")
var armor: Node3D
var melee: Node3D
var firearm: Node3D
var cargo := 0
var battery := false
var powered := false
var completed := false
var extraction := 0.0
var _hold := 0.0
var _active_id := ""
var _targets: Array[Dictionary] = []
var _door: StaticBody3D
var _door_y := 1.9
var _exit_ring: MeshInstance3D
var _push_crate: RigidBody3D
var _status := "RECOVER THE MANIFEST"
var _require_interact_release := false
var _press_down := false
var _pickup_id := ""
var _pickup_elapsed := 0.0
@onready var player: CharacterBody3D = $Player

func _ready() -> void:
	add_to_group("mission")
	_ensure_action("interact", KEY_E)
	_ensure_action("restart_run", KEY_ENTER)
	var layout := Layout.new()
	add_child(layout)
	layout.build(self)
	armor = preload("res://scripts/game/armor_system.gd").new()
	armor.name = "FieldArmor"
	add_child(armor)
	melee = preload("res://scripts/game/melee_system.gd").new()
	melee.name = "FieldMelee"
	add_child(melee)
	firearm = preload("res://scripts/game/firearm_system.gd").new()
	firearm.name = "FieldFirearm"
	add_child(firearm)
	state_changed.emit(get_ui_state())

func _ensure_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if completed and event.is_action_pressed("restart_run"):
		restart_run()

func _physics_process(delta: float) -> void:
	var held := Input.is_action_pressed("interact")
	var controls := get_node_or_null("FieldControls") as FieldControls
	var tapped := controls.take_interact_press() if controls else false
	if not held: _require_interact_release = false
	var active: bool = player.input_enabled and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless")
	if not active:
		if held: _require_interact_release = true
		if _hold > 0.0 or not _pickup_id.is_empty(): cancel_interaction()
	advance_mission(delta, held and not _require_interact_release and active, tapped and not _require_interact_release and active)

func cancel_interaction() -> void:
	_clear_pickup()
	_hold = 0.0
	_active_id = ""
	_require_interact_release = Input.is_action_pressed("interact")
	state_changed.emit(get_ui_state())

## Kept independent from input sampling for deterministic mission regression tests.
func advance_mission(delta: float, held: bool, tapped := false) -> void:
	for item in _targets:
		if is_instance_valid(item.get("lid")):
			item["lid"].rotation.x = move_toward(item["lid"].rotation.x, deg_to_rad(-75.0) if item["taken"] else 0.0, delta * 4.0)
	if powered:
		_door_y = move_toward(_door_y, 6.0, delta * 2.5)
		_door.position.y = _door_y
	var target := _nearest_target()
	var id := str(target.get("id", ""))
	var pressed := (held and not _press_down) or tapped
	_press_down = held
	var usable := _can_use(target) and not completed
	var kind := str(target.get("kind", ""))
	if not _pickup_id.is_empty():
		if id != _pickup_id or not usable or _pickup_elapsed > HOLD_SECONDS + 0.9:
			_clear_pickup()
		else:
			_pickup_elapsed += delta
			melee.preview_pickup(target, clampf(_pickup_elapsed / HOLD_SECONDS, 0.0, 1.0))
			if _pickup_elapsed >= HOLD_SECONDS and melee.pickup_contact_ready():
				_commit(target)
				_pickup_id = ""
				_pickup_elapsed = 0.0
	elif pressed and usable and kind != "console":
		if kind == "weapon":
			_pickup_id = id
			_pickup_elapsed = 0.0
			melee.preview_pickup(target, 0.0)
		else:
			_commit(target)
	# A release cancels only the console. Movement, loss of reach and menus
	# still cancel a pending pickup before the grip has actually made contact.
	if not held or not usable or kind != "console" or id != _active_id:
		_hold = 0.0
		_active_id = ""
	if pressed and held and usable and kind == "console":
		_active_id = id
	if not _active_id.is_empty():
		_hold += delta
		if _hold >= HOLD_SECONDS:
			_commit(target)
			_hold = 0.0
			_active_id = ""
	if not completed:
		if powered and _door_y >= 5.8 and _character_can_act() and _in_exit():
			extraction = minf(1.0, extraction + delta / EXTRACT_SECONDS)
			if extraction >= 1.0:
				completed = true
				_status = "EXTRACTION COMPLETE"
				mission_completed.emit()
		else:
			extraction = 0.0
	state_changed.emit(get_ui_state())

func _clear_pickup() -> void:
	_pickup_id = ""
	_pickup_elapsed = 0.0
	if is_instance_valid(melee): melee.cancel_pickup_motion()

func _in_exit() -> bool:
	var p := player.global_position
	return absf(p.x - EXIT_CENTER.x) <= 2.4 and absf(p.z - EXIT_CENTER.z) <= 2.4 and absf(p.y) < 0.6

func _character_can_act() -> bool:
	var vitals := get_node_or_null("FieldVitals")
	return vitals == null or vitals.health > 0

func _can_use(target: Dictionary) -> bool:
	if not _character_can_act(): return false
	if target.is_empty() or bool(target.get("taken", false)):
		return false
	if target["kind"] == "rifle": return firearm.can_pickup(target)
	if target["kind"] == "armor": return armor.can_equip(target)
	if target["kind"] == "weapon": return melee.can_pickup(target) and melee.can_reach_pickup(target)
	return target["kind"] != "console" or (cargo == 2 and battery and not powered)

func _nearest_target() -> Dictionary:
	var result: Dictionary = {}
	var best := REACH
	var available: Array[Dictionary] = _targets.duplicate()
	if is_instance_valid(armor): available.append_array(armor.targets)
	if is_instance_valid(melee): available.append_array(melee.targets)
	if is_instance_valid(firearm):available.append_array(firearm.targets)
	for target in available:
		if target["taken"] or (target["kind"] == "console" and powered):
			continue
		var point: Vector3 = target["point"]
		var distance := (player.global_position + Vector3.UP * 1.0).distance_to(point)
		if distance < best and _line_of_sight(target):
			best = distance
			result = target
	return result

func _line_of_sight(target: Dictionary) -> bool:
	var from := player.global_position + Vector3.UP * 1.35
	var query := PhysicsRayQueryParameters3D.create(from, target["point"], 3, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.get("collider") == target["body"]

func _commit(target: Dictionary) -> void:
	# Commit is idempotent and revalidates reach + visibility at the final frame.
	if not _can_use(target) or target != _nearest_target():
		return
	if target["kind"] == "rifle":
		if firearm.pickup_from(target):interaction_committed.emit(target["id"])
		return
	if target["kind"] == "weapon":
		if melee.pickup_from(target,true): interaction_committed.emit(target["id"])
		return
	if target["kind"] == "armor":
		if armor.equip_from(target): interaction_committed.emit(target["id"])
		return
	if target["kind"] == "console":
		powered = true
		target["indicator"].get_child(0).material_override.albedo_color = Color(0.36, 0.64, 0.57)
		_status = "GATE POWERED · REACH EXTRACTION"
		_exit_ring.material_override.albedo_color = Color(0.36, 0.64, 0.57)
	else:
		target["taken"] = true
		if target["kind"] == "battery":
			battery = true
			_status = "POWER CELL SECURED"
		else:
			cargo += 1
			_status = "SUPPLIES SECURED · %d / 2" % cargo
		target["indicator"].visible = false
		if target["kind"] == "battery":
			target["visual"].visible = false
			target["body"].collision_layer = 0
	interaction_committed.emit(target["id"])

func get_ui_state() -> Dictionary:
	var target := _nearest_target() if is_instance_valid(player) else {}
	var step := 0 if cargo < 2 or not battery else (1 if not powered else (3 if completed else 2))
	var objectives := ["Recover 2 supply cases and a power cell", "Power the freight gate", "Reach extraction and hold the zone", "Extraction successful"]
	var marker: Vector3 = EXIT_CENTER + Vector3.UP
	var marker_label := "撤离区 / 04"
	if not powered:
		for candidate in _targets:
			if not candidate["taken"] and (step == 1 or candidate["kind"] != "console"):
				marker = candidate["point"]
				marker_label = _target_label(candidate["id"])
				break
	if not target.is_empty():
		marker = target["point"]
		marker_label = _target_label(target["id"])
	var label := str(target.get("label", ""))
	if target.get("kind","")=="rifle" and not firearm.can_pickup(target):label="已持有训练步枪或武器背包空间不足"
	if target.get("kind","") == "weapon":
		if not melee.can_pickup(target): label = "已持有该武器或背包空间不足"
		elif not melee.can_reach_pickup(target): label = "靠近并面向武器，站稳后拾取"
	if target.get("kind","") == "armor" and not armor.can_equip(target): label = "当前部位耐久不低于此件 · 在背包中选择部位卸下"
	if not target.is_empty() and target["kind"] == "console" and not _can_use(target):
		label = "Requires 2 supplies + power cell"
	var target_id := str(target.get("id", ""))
	var held_without_target := _press_down and _can_use(target) and not completed and target_id != _active_id and target_id != _pickup_id
	return {"objective": objectives[step], "step": step, "cargo": {"supplies": cargo, "battery": int(battery)}, "cargo_capacity": 2, "supplies": cargo, "battery": battery,
		"interaction_name": label, "interaction_progress": clampf(_hold / HOLD_SECONDS, 0, 1),
		"interaction_id": str(target.get("id", "")), "interaction_kind": str(target.get("kind", "")), "interaction_hold_seconds": HOLD_SECONDS,
		"interaction_requires_release": _require_interact_release or held_without_target,
		"interaction_tap": not target.is_empty() and target.get("kind", "") != "console",
		"interaction_finishing_pickup": not _pickup_id.is_empty() and target_id == _pickup_id,
		"interaction_ready": _can_use(target) and not completed, "target_world": marker,
		"target_label": marker_label, "target_visible": not completed, "extraction": extraction, "completed": completed,
		"distance": player.global_position.distance_to(marker) if is_instance_valid(player) else 0.0,
		"melee": melee.get_state() if is_instance_valid(melee) else {}, "armor": armor.get_state() if is_instance_valid(armor) else {}, "status": _status, "powered": powered, "interaction_key": "E", "inventory_manifest": get_inventory_manifest(), "player_stats": get_player_stats()}

func get_player_stats() -> Dictionary:
	var vitals := get_node_or_null("FieldVitals")
	return vitals.get_state() if vitals != null else {}

func get_inventory_manifest() -> Array[Dictionary]:
	# Read-only bridge: actual taken objects, with a consumed cell removed.
	var manifest: Array[Dictionary] = []
	for target in _targets:
		if target.kind == "console" or not bool(target.taken): continue
		if target.kind == "battery" and powered: continue
		manifest.append({"field_id":str(target.id),"name":_target_label(str(target.id)),"kind":str(target.kind)})
	return manifest

func _target_label(id: String) -> String:
	if id=="rifle":return "训练步枪"
	if id.begins_with("weapon_") and is_instance_valid(melee):
		return str(melee.Catalog.DATA.get(id.trim_prefix("weapon_"), {}).get("name", "武器"))
	if id.begins_with("armor_"):
		if is_instance_valid(armor):
			for item in armor.targets:
				if item.id == id: return str(armor.Catalog.DATA[item.slot].name)
		return "野战护甲"
	return {"supply_a": "物资箱 A", "supply_b": "物资箱 B", "battery": "电池", "console": "供电控制台"}.get(id, "撤离区 / 04")

func restart_run() -> void:
	# Move the player clear BEFORE closing the gate; never lower onto an actor.
	player.teleport(SPAWN, 0.0)
	_push_crate.global_position = Vector3(-2.8, 0.51, 7)
	_push_crate.rotation = Vector3.ZERO
	_push_crate.linear_velocity = Vector3.ZERO
	_push_crate.angular_velocity = Vector3.ZERO
	_push_crate.reset_physics_interpolation()
	cargo = 0
	battery = false
	powered = false
	completed = false
	extraction = 0.0
	_hold = 0.0
	_active_id = ""
	_press_down = false
	_clear_pickup()
	# Restart must not turn a held menu input into a new pickup press.
	_require_interact_release = Input.is_action_pressed("interact")
	_door_y = 1.9
	_door.position.y = _door_y
	_status = "RECOVER THE MANIFEST"
	for target in _targets:
		target["taken"] = false
		target["visual"].visible = true
		target["body"].collision_layer = 1
		target["indicator"].visible = true
		target["indicator"].get_child(0).material_override.albedo_color = Color(0.78, 0.65, 0.39)
		if is_instance_valid(target.get("lid")):
			target["lid"].rotation.x = 0.0
	_exit_ring.material_override.albedo_color = Color(0.38, 0.41, 0.41)
	var vitals := get_node_or_null("FieldVitals")
	if vitals != null: vitals.reset_for_run()
	if is_instance_valid(armor): armor.reset_for_run()
	if is_instance_valid(melee): melee.reset_for_run()
	if is_instance_valid(firearm): firearm.reset_for_run()
	state_changed.emit(get_ui_state())
