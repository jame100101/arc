extends Node
## Owns one normal-menu campaign deployment. Direct test/editor scene entry remains
## sandboxed from the player profile; training never calls into this adapter.
signal settlement_changed
const Service = preload("res://scripts/campaign/sortie_service.gd")
const ProfileStore = preload("res://scripts/campaign/profile_store.gd")
const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const MISSION := Catalog.MISSION_ID
const FOREST_SCENE := Catalog.FOREST_SCENE

var _service := Service.new()
var _opened := false
var _pending_mission := ""
var _pending_ridge_choice := Catalog.RIDGE_LOADOUT_BASIC
var _bound_ridge_choice := Catalog.RIDGE_LOADOUT_BASIC
var _bound_mission := ""
var _world: Node
var _sortie_id := ""
var _objective_events: Array[String] = []
var _outcome := ""
var receipt: Dictionary = {}
var last_error := OK
var recovered_open_sortie := false
var recovered_backup := false
var web_settlement_pending := false
var _web_save_barrier = preload("res://scripts/campaign/web_save_barrier.gd").new()

func open_profile() -> Error:
	if _opened:
		return OK
	var path := ProfileStore.WEB_PREVIEW_PATH if OS.has_feature("arc_web_preview") else ProfileStore.DEFAULT_PATH
	var error: Error = _service.open(path)
	if error != OK:
		return error
	recovered_backup = _service.recovery_source == "backup"
	var active: Dictionary = _service.snapshot().get("active", {})
	if not active.is_empty():
		var result: Dictionary = _service.settle(str(active.get("id", "")), "extracted" if bool(active.get("extraction_confirmed", false)) else "abandoned")
		error = int(result.error) as Error
		if error != OK:
			return error
		receipt = result.get("receipt", {})
		recovered_open_sortie = true
	if receipt.is_empty():
		receipt = _service.last_receipt()
	_opened = true
	return OK

func choose_character(id: String) -> Error:
	var error := open_profile()
	if error != OK:
		return error
	return _service.choose_character(id)

func current_outcome() -> String:
	return _outcome

func menu_summary() -> String:
	if recovered_backup:
		return "已从备份恢复玩家档案。"
	if recovered_open_sortie and receipt.get("outcome") == "abandoned":
		return "已收尾上次未完成的行动，未发放收益。"
	var messages := {"extracted": "上次行动：成功撤离", "failed": "上次行动：失败", "abandoned": "上次行动：已放弃"}
	var last := str(messages.get(receipt.get("outcome", ""), ""))
	var conclusion := campaign_conclusion()
	if conclusion.is_empty(): return last
	return conclusion if last.is_empty() or receipt.get("outcome") == "extracted" else conclusion + "  ·  " + last

func campaign_conclusion() -> String:
	if not _opened: return ""
	var completed: Array = _service.snapshot().get("completed_missions", [])
	for id in Catalog.MAIN_MISSION_IDS:
		if id not in completed: return ""
	var total := Catalog.MAIN_MISSION_IDS.size()
	return "主线 %d/%d 已完成" % [total, total]

## Presentation only: never unlocks, selects, or deploys a map.
func settlement_successor(world: Node) -> String:
	if not owns(world) or last_error != OK or web_settlement_pending or _outcome != "extracted" or _sortie_id.is_empty():
		return ""
	if receipt.get("id") != _sortie_id or receipt.get("mission_id") != _bound_mission:
		return ""
	return committed_successor(receipt, _service.snapshot())

static func committed_successor(result: Dictionary, profile: Dictionary) -> String:
	if result.get("outcome") != "extracted" or result.get("id", "") == "":
		return ""
	# The service profile is JSON-normalized at commit; compare like for like.
	var durable: Variant = profile.get("receipts", {}).get(result.id)
	if durable != JSON.parse_string(JSON.stringify(result)):
		return ""
	var id := str(result.get("mission_id", ""))
	if id not in Catalog.MAIN_MISSION_IDS:
		return ""
	var source := Catalog.get_mission(id)
	var unlocked: Array = source.get("unlocks", [])
	var completed: Array = profile.get("completed_missions", [])
	if unlocked.size() != 1 or id not in completed:
		return ""
	var next := str(unlocked[0])
	if OS.has_feature("arc_web_preview") and next != "floodway_transit":
		return ""
	if Catalog.scene_for(next).is_empty() or next not in profile.get("unlocked_missions", []) or next in completed:
		return ""
	var earned: Dictionary = result.get("rewards", {})
	var first_clear: Dictionary = source.get("rewards", {})
	if first_clear.is_empty():
		return ""
	for item in first_clear:
		if int(first_clear[item]) <= 0 or int(earned.get(item, 0)) != int(first_clear[item]):
			return ""
	return next

func can_choose_ridge_pulse() -> bool:
	return _opened and _service.has_ridge_pulse_entitlement()

func arm_launch(path: String, mission_id: String = MISSION, ridge_choice := Catalog.RIDGE_LOADOUT_BASIC) -> void:
	_pending_mission = mission_id if not path.is_empty() and path == Catalog.scene_for(mission_id) else ""
	_pending_ridge_choice = (Catalog.RIDGE_DURABLE_PULSE
		if _pending_mission == Catalog.RIDGE_SIDE_ID and ridge_choice == Catalog.RIDGE_DURABLE_PULSE
		else Catalog.RIDGE_LOADOUT_BASIC)

func disarm_launch() -> void:
	_pending_mission = ""
	_pending_ridge_choice = Catalog.RIDGE_LOADOUT_BASIC

func pending_forest_mission(world: Node) -> String:
	return pending_mission(world) if world.scene_file_path == FOREST_SCENE else ""

func pending_mission(world: Node) -> String:
	return _pending_mission if not _pending_mission.is_empty() and world.scene_file_path == Catalog.scene_for(_pending_mission) else ""

func bind_forest(world: Node) -> Error:
	return bind_world(world) if world.scene_file_path == FOREST_SCENE else ERR_INVALID_PARAMETER

func bind_world(world: Node) -> Error:
	var mission_id := pending_mission(world)
	if mission_id.is_empty():
		return OK
	var intended_choice := _pending_ridge_choice
	disarm_launch()
	var error := open_profile()
	if error != OK:
		return error
	_world = world
	_bound_mission = mission_id
	_bound_ridge_choice = intended_choice
	error = redeploy(world)
	if error != OK:
		_world = null
		_bound_mission = ""
		_bound_ridge_choice = Catalog.RIDGE_LOADOUT_BASIC
		return error
	world.interaction_committed.connect(_on_objective.bind(world))
	world.mission_completed.connect(_on_extraction.bind(world))
	var vitals := world.get_node("FieldVitals")
	vitals.stats_changed.connect(_on_vitals.bind(world))
	return OK

func owns(world: Node) -> bool:
	return world != null and is_instance_valid(_world) and world == _world

func _on_objective(id: String, world: Node) -> void:
	if not owns(world) or not _outcome.is_empty() or id.is_empty() or id in _objective_events:
		return
	var mission := Catalog.get_mission(_bound_mission)
	if mission.is_empty() or (id != mission.relay_interaction and id not in mission.required_interactions and id not in mission.post_relay_interactions):
		return
	_objective_events.append(id)
	last_error = _service.record_interaction(_sortie_id, id)

func can_issue_ridge_pulse(world: Node) -> bool:
	return (owns(world) and _bound_mission == Catalog.RIDGE_SIDE_ID and _outcome.is_empty()
		and _service.can_issue_ridge_pulse(_sortie_id))

func _on_extraction(world: Node) -> void:
	if owns(world) and _outcome.is_empty():
		# Freeze actual backpack provenance on the bound world before confirmation.
		# Re-use existing retry ordering so a confirmed save never predates this event.
		if (_bound_mission == Catalog.RIDGE_SIDE_ID and world.has_method("has_recovered_pulse")
				and world.has_recovered_pulse()):
			_objective_events.append(Catalog.RIDGE_PULSE_RECOVERED)
		_outcome = "extracted"
		_commit_if_current.call_deferred(_sortie_id)

func _on_vitals(stats: Dictionary, world: Node) -> void:
	if owns(world) and _outcome.is_empty() and not bool(stats.get("alive", true)):
		_outcome = "failed"
		_commit_if_current.call_deferred(_sortie_id)

func _commit_if_current(id: String) -> void:
	if id == _sortie_id and is_instance_valid(_world):
		_commit_outcome()

func _commit_outcome(notify: bool = true) -> Error:
	if _outcome.is_empty() or _sortie_id.is_empty():
		return ERR_UNCONFIGURED
	if receipt.get("id") == _sortie_id:
		return OK
	var error := OK
	if _outcome == "extracted":
		# Recover from any earlier transient write failure in original game-event order.
		for id in _objective_events:
			error = _service.record_interaction(_sortie_id, id)
			if error != OK:
				break
		if error == OK:
			error = _service.confirm_extraction(_sortie_id)
	if error == OK:
		var result: Dictionary = _service.settle(_sortie_id, _outcome)
		error = int(result.get("error", ERR_BUG)) as Error
		if error == OK:
			receipt = result.get("receipt", {})
	last_error = error
	if error == OK and _needs_web_settlement_confirmation():
		_begin_web_settlement_confirmation()
	if notify:
		settlement_changed.emit()
	return last_error

func _needs_web_settlement_confirmation() -> bool:
	return OS.has_feature("web") and OS.has_feature("arc_web_preview")

func _begin_web_settlement_confirmation() -> void:
	web_settlement_pending = true
	last_error = OK
	var path := ProfileStore.WEB_PREVIEW_PATH
	var raw := FileAccess.get_file_as_string(path)
	if not _web_save_barrier.start(path, raw, _finish_web_settlement_confirmation.bind(_sortie_id)):
		web_settlement_pending = false
		last_error = ERR_FILE_CANT_WRITE

func _finish_web_settlement_confirmation(confirmed: bool, sortie_id: String) -> void:
	if not web_settlement_pending or sortie_id != _sortie_id or receipt.get("id") != sortie_id:
		return
	web_settlement_pending = false
	last_error = OK if confirmed else ERR_FILE_CANT_WRITE
	settlement_changed.emit()

func retry_settlement() -> Error:
	if not _sortie_id.is_empty() and receipt.get("id") == _sortie_id:
		if web_settlement_pending:
			return ERR_BUSY
		# Browser retry only rechecks persistence; an existing receipt never pays twice.
		if _needs_web_settlement_confirmation() and last_error != OK:
			_begin_web_settlement_confirmation()
		else:
			last_error = OK
		settlement_changed.emit()
		return last_error
	return _commit_outcome()

func leave(world: Node, notify: bool = true) -> Error:
	if not owns(world):
		return OK
	if _outcome.is_empty():
		_outcome = "abandoned"
	if not receipt.is_empty():
		if web_settlement_pending:
			return ERR_BUSY
		return last_error if _needs_web_settlement_confirmation() else OK
	return _commit_outcome(notify)

func redeploy(world: Node) -> Error:
	if not owns(world):
		return ERR_UNAUTHORIZED
	var result: Dictionary
	if not _sortie_id.is_empty() and _outcome.is_empty():
		result = _service.replace_active(_sortie_id, _bound_mission, _bound_ridge_choice)
	else:
		if not _sortie_id.is_empty():
			var terminal_error := leave(world, false)
			if terminal_error != OK:
				return terminal_error
		result = _service.deploy(_bound_mission, _bound_ridge_choice)
	var error := int(result.get("error", ERR_BUG)) as Error
	if error != OK:
		return error
	_sortie_id = str(result.sortie.id)
	_bound_ridge_choice = str(result.sortie.get("ridge_loadout", Catalog.RIDGE_LOADOUT_BASIC))
	_objective_events.clear()
	_outcome = ""
	last_error = OK
	receipt = {}
	recovered_open_sortie = false
	recovered_backup = false
	return OK

func leave_scene(world: Node) -> void:
	if owns(world):
		_world = null
		_bound_mission = ""
		_bound_ridge_choice = Catalog.RIDGE_LOADOUT_BASIC
		_sortie_id = ""
		_objective_events.clear()
		_outcome = ""

func has_outcome(world: Node) -> bool:
	return owns(world) and not _outcome.is_empty()

func snapshot() -> Dictionary:
	return _service.snapshot() if _opened else {}
