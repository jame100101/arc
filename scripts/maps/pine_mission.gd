extends Node3D
## Pine Forest adapter: original mission rules, source-terrain sampled placement.
signal map_ready
signal map_failed(reason: String)
var ready_for_play := false
var placement_errors: Array[String] = []
var stage: Node3D
var spawn_point := Vector3.ZERO
var EXIT_CENTER := Vector3.ZERO
var _rifle_ground := Vector3.ZERO
signal state_changed(state: Dictionary)
signal mission_completed
signal interaction_committed(id: String)

const REACH := 2.25
const HOLD_SECONDS := 1.25
const EXTRACT_SECONDS := 4.0
const CampaignCatalog = preload("res://scripts/campaign/mission_catalog.gd")
const Layout = preload("res://scripts/game/field_layout.gd")
const ReconGuard = preload("res://scripts/enemies/pine_recon_guard.gd")
var recon_guard: Node3D
var armor: Node3D
var melee: Node3D
var firearm: Node3D
var cargo := 0
var battery := false
var powered := false
var _return_route := false
var _survey_run := false
const SURVEY_SECONDS := 1.5
const SURVEY_REACH := 3.0
const SURVEY_ALIGN := 0.998
var _survey_stations: Array[Dictionary] = []
var _survey_done: Dictionary = {}
var _survey_elapsed := 0.0
var _survey_active := ""
var _survey_requires_release := false
var _record_recovered := false
var completed := false
var extraction := 0.0
var _hold := 0.0
var _active_id := ""
var _targets: Array[Dictionary] = []
var _exit_ring: MeshInstance3D
var _exit_beacon: Node3D
const FOREST_PROP_DIR := "res://assets/props/forest_interactions/"
var _status := "RECOVER THE MANIFEST"
var _require_interact_release := false
var _press_down := false
var _pickup_id := ""
var _pickup_elapsed := 0.0
@onready var player: CharacterBody3D = $Player

class ExitDwellTick extends Node:
	var evaluate: Callable
	func _physics_process(delta: float) -> void:
		evaluate.call(delta)

func _ready() -> void:
	add_to_group("mission")
	_ensure_action("interact", KEY_E)
	_ensure_action("restart_run", KEY_ENTER)
	player.set_physics_process(false)
	stage = preload("res://scripts/maps/pine_forest_stage.gd").new()
	stage.name = "SourceForest"
	add_child(stage)
	var pine_rig := player.get_node("CameraRig") as CameraRig
	pine_rig.pine_orbit_clearance = true
	stage.camera = pine_rig.get_viewport().get_camera_3d()
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(player): return
	await get_tree().physics_frame
	if not is_inside_tree() or not is_instance_valid(player): return
	var mission_id: String = ArcCampaign.pending_forest_mission(self)
	_return_route = mission_id == CampaignCatalog.RELAY_MISSION_ID
	_survey_run = mission_id == CampaignCatalog.SURVEY_MISSION_ID
	if _return_route: _status = "ACTIVATE THE RELAY"
	if _survey_run: _status = "SURVEY TWO STATIONS"
	_build_play_space()
	if not placement_errors.is_empty():
		_reject_map()
		return
	player.teleport(spawn_point, 0.0)
	var model := player.get_node("Model") as CharacterAnimator
	model.begin_supported_spawn()
	player._spawn = player.global_transform
	armor = preload("res://scripts/game/armor_system.gd").new()
	armor.name = "FieldArmor"; add_child(armor)
	melee = preload("res://scripts/game/melee_system.gd").new()
	melee.name = "FieldMelee"; add_child(melee)
	firearm = preload("res://scripts/game/firearm_system.gd").new()
	firearm.name = "FieldFirearm"; add_child(firearm)
	_adapt_equipment()
	if not placement_errors.is_empty():
		_reject_map()
		return
	var campaign_error: Error = ArcCampaign.bind_forest(self)
	if campaign_error != OK:
		_reject_map("玩家档案未能保存，未开始行动。\n请返回主菜单重试。")
		return
	if ArcCampaign.owns(self) and not _survey_run: _spawn_recon_guard()
	_bind_forest_map.call_deferred()
	ready_for_play = placement_errors.is_empty()
	player.set_physics_process(ready_for_play)
	# The mission root runs before the player. Evaluate the exit after the
	# player's movement, so a jump on the decisive tick cannot settle a sortie.
	var exit_dwell_tick := ExitDwellTick.new()
	exit_dwell_tick.name = "ExitDwellTick"
	exit_dwell_tick.process_physics_priority = player.process_physics_priority + 1
	exit_dwell_tick.evaluate = _advance_extraction
	add_child(exit_dwell_tick)
	state_changed.emit(get_ui_state())
	map_ready.emit()

func _spawn_recon_guard() -> void:
	# Four terrain-sampled corners verified by the independent Pine patrol.
	var points := PackedVector3Array()
	for corner: Vector2 in [Vector2(27,22), Vector2(29,22), Vector2(29,25), Vector2(27,25)]:
		var floor: Dictionary = stage.sample_ground(Vector3(corner.x, 0, corner.y))
		if floor.is_empty(): return
		points.append(floor.position)
	if is_instance_valid(recon_guard):
		recon_guard.queue_free()
		remove_child(recon_guard)
	var guard := ReconGuard.new()
	guard.name = "PineReconGuard"
	add_child(guard)
	guard.global_position = points[0] + Vector3.UP * 0.04
	if guard.setup(player, points, melee, stage.sample_ground) != OK:
		guard.queue_free()
		return
	recon_guard = guard

func _exit_tree() -> void:
	var session := get_node_or_null("/root/ArcCampaign")
	if session != null:
		session.leave_scene(self)

func _reject_map(message: String = "地图准备失败，未进入任务。\n无法确认安全落点，请返回主菜单。") -> void:
	ready_for_play = false
	player.set_physics_process(false)
	map_failed.emit(str(placement_errors))
	var layer := CanvasLayer.new(); layer.name = "MapLoadFailure"; layer.layer = 100
	layer.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(layer)
	var panel := ColorRect.new(); panel.color = Color(0.05,0.06,0.07,0.98)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); layer.add_child(panel)
	var label := Label.new(); label.name = "Reason"; label.text = message
	label.position = Vector2(80,80); label.size = Vector2(900,100)
	label.add_theme_font_override("font",load("res://assets/ui/NotoSansSC.otf")); label.add_theme_font_size_override("font_size",24); panel.add_child(label)
	var button := Button.new(); button.text = "返回主菜单"; button.position = Vector2(80,220); button.size = Vector2(280,56)
	button.add_theme_font_override("font",load("res://assets/ui/NotoSansSC.otf")); panel.add_child(button)
	button.pressed.connect(func():
		get_tree().paused = false
		var error := get_tree().change_scene_to_file("res://scenes/front_menu.tscn")
		if error != OK:
			get_tree().paused = true
			label.text = "主菜单暂不可用。请退出当前运行并检查完整工程。")
	$FieldControls.set_menu_open(true)
	button.grab_focus()

func _ground(point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(point.x,40,point.z),Vector3(point.x,-30,point.z),1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.collider.name != "OriginalTerrainCollision" or hit.normal.dot(Vector3.UP)<0.75:
		placement_errors.append("Ground unavailable/obstructed at " + str(point))
		return point
	return hit.position

func _build_play_space() -> void:
	# Positions follow the source trail already traversed by the original controller;
	# height always comes from the actual collision mesh, not a whitebox plane.
	spawn_point = _ground(Vector3(21.44,0,39.65)) + Vector3.UP*0.08
	_rifle_ground = _ground(Vector3(22.0,0,38.0))
	EXIT_CENTER = _ground(Vector3(21.44,0,39.65) if _return_route else Vector3(21.74,0,16.35))
	var props := Layout.new(); props.name = "MissionProps"; add_child(props)
	var specs := [["supply_a","supply","搜索物资箱",Vector3(19.0,0,34.0)],
		["supply_b","supply","搜索物资箱",Vector3(19.2,0,27.7)],
		["battery","battery","拾取动力电池",Vector3(18.2,0,31.0)],
		["console","console","接入电池，启动撤离信标",Vector3(22.7,0,19.5)]]
	if _return_route:
		specs = [
			["console","console","按住 E 启动中继",Vector3(22.7,0,19.5)],
			[CampaignCatalog.RELAY_CACHE,"supply","按 E 取回中继记录",Vector3(18.2,0,31.0)],
		]
	if _survey_run:
		specs = []
		_build_survey_stations(props)
	for spec in specs:
		var ground := _ground(spec[3])
		var offset := 0.325 if spec[1]=="supply" else 0.30
		props.add_target(self,spec[0],spec[1],spec[2],ground+Vector3.UP*offset)
		_attach_forest_prop(_targets[-1], offset)
	var marker := props.box("ExtractionMarker",EXIT_CENTER+Vector3.UP*0.025,Vector3(4.8,0.03,4.8),props.material(Color(0.38,0.41,0.41)),false)
	_exit_ring = marker.get_child(0)
	marker.hide()
	_exit_beacon = _spawn_forest_prop("ExtractionBeacon", props, EXIT_CENTER + Vector3(1.72, 0, 1.05))
	_set_light_power(_exit_beacon, "signal_lens", false)

func _build_survey_stations(props: Node3D) -> void:
	# Use the detailed field prop from the same forest kit, with a raised
	# optical lens. No pickup collision or supply inventory entry.
	for index in CampaignCatalog.SURVEY_EVENTS.size():
		var ground := _ground(Vector3(29.0, 0.0, 22.0 if index == 0 else 25.0))
		var model := _spawn_forest_prop("ExtractionBeacon", props, ground)
		if model == null: continue
		model.name = "SurveyNorth" if index == 0 else "SurveySouth"
		_set_light_power(model, "signal_lens", false)
		_survey_stations.append({"id": CampaignCatalog.SURVEY_EVENTS[index], "ground": ground,
			"point": ground + Vector3.UP * 1.1, "model": model})

func _next_survey_station() -> Dictionary:
	var next_station: Dictionary = {}
	var nearest := INF
	for station in _survey_stations:
		if _survey_done.has(station.id): continue
		var distance := player.global_position.distance_squared_to(station.point)
		if station.id == _survey_active or distance < nearest:
			next_station = station
			nearest = distance
			if station.id == _survey_active: break
	return next_station

# Survey points are not inventory pickups. Offer the outstanding objective
# rather than the generic supplies/extraction fallback used by M1 and M2.
func survey_minimap_markers() -> Array[Dictionary]:
	if not _survey_run or not ready_for_play or completed or not _character_can_act() or ArcCampaign.has_outcome(self):
		return []
	if _can_extract():
		return [{"id": "extraction", "kind": "exit", "world": EXIT_CENTER, "active": true}]
	var station := _next_survey_station()
	if station.is_empty(): return []
	return [{"id": station.id, "kind": "console", "world": station.point, "active": true}]

# Relay has two ordered objectives and a gated camp exit. Optional scene
# equipment is not in this marker source (it was not in the old fallback).
func relay_minimap_markers() -> Array[Dictionary]:
	if not _return_route or not ready_for_play or completed or not _character_can_act() or ArcCampaign.has_outcome(self):
		return []
	if _can_extract():
		return [{"id": "extraction", "kind": "exit", "world": EXIT_CENTER, "active": true}]
	var objective := CampaignCatalog.RELAY_CACHE if powered else CampaignCatalog.RELAY_EVENT
	for target in _targets:
		if target.id == objective and not target.taken:
			return [{"id": objective, "kind": target.kind, "world": target.point, "active": true}]
	return []

func _survey_near(station: Dictionary) -> bool:
	var offset: Vector3 = player.global_position - station.ground
	return absf(offset.y) <= 0.65 and Vector2(offset.x, offset.z).length_squared() <= SURVEY_REACH * SURVEY_REACH

func _survey_clear(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, 3, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _advance_survey(delta: float, active: bool) -> void:
	if not Input.is_action_pressed("aim"):
		_survey_requires_release = false
	var rig := player.get_node("CameraRig")
	var camera: Camera3D = rig.get_camera()
	var candidate: Dictionary = {}
	if active and not completed and _character_can_act() and not _survey_requires_release and rig.is_focusing() and is_instance_valid(camera):
		var forward := -camera.global_basis.z.normalized()
		var alignment := SURVEY_ALIGN
		for station in _survey_stations:
			if _survey_done.has(station.id) or not _survey_near(station): continue
			var dot := forward.dot(camera.global_position.direction_to(station.point))
			if dot <= alignment: continue
			if not _survey_clear(player.global_position + Vector3.UP * 1.55, station.point): continue
			if not _survey_clear(camera.global_position, station.point): continue
			alignment = dot
			candidate = station
	var id := str(candidate.get("id", ""))
	if id != _survey_active or id.is_empty():
		_survey_elapsed = 0.0
		_survey_active = id
	if id.is_empty(): return
	_survey_elapsed += clampf(delta, 0.0, 0.05)
	if _survey_elapsed < SURVEY_SECONDS: return
	_survey_done[id] = true
	_survey_active = ""
	_survey_elapsed = 0.0
	_set_light_power(candidate.model, "signal_lens", true)
	if _can_extract():
		_status = "SURVEY COMPLETE · REACH EXTRACTION"
		_activate_exit_beacon()
	interaction_committed.emit(id)

func _spawn_forest_prop(asset: String, parent: Node3D, position: Vector3) -> Node3D:
	var packed := load(FOREST_PROP_DIR + asset + ".glb") as PackedScene
	if packed == null:
		placement_errors.append("Missing forest interaction model: " + asset)
		return null
	var model := packed.instantiate() as Node3D
	parent.add_child(model)
	model.position = position
	return model

func _attach_forest_prop(target: Dictionary, offset: float) -> void:
	var asset: String = {"supply": "FieldSupplyCase", "battery": "FieldPowerCell", "console": "FieldRelayConsole"}[target.kind]
	var model := _spawn_forest_prop(asset, target.body, Vector3.DOWN * offset)
	if model == null: return
	# Original reach points and collisions remain the mission authority.
	target.visual.hide()
	target.indicator.hide()
	if is_instance_valid(target.lid): target.lid.hide()
	target["detailed_visual"] = model
	if target.kind == "supply":
		var hinge := model.find_child("LidHinge", true, false) as Node3D
		if hinge == null:
			placement_errors.append("Missing supply case hinge")
		else:
			target["lid"] = hinge
	elif target.kind == "console":
		_set_light_power(model, "indicator_lens", false)

func _set_light_power(model: Node3D, node_name: String, enabled: bool) -> void:
	if model == null: return
	var lens := model.find_child(node_name, true, false) as MeshInstance3D
	if lens == null: return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#57cbbb") if enabled else Color("#4f4c38")
	mat.roughness = 0.52
	mat.emission_enabled = enabled
	mat.emission = Color("#42cdb5")
	mat.emission_energy_multiplier = 0.8
	lens.material_override = mat

func rifle_pickup_position() -> Vector3:
	return _rifle_ground

func _adapt_equipment() -> void:
	# Keep the original authority and equipment visuals, but not its training-room
	# placements, worklights, wall labels or practice targets.
	for child in melee.get_children():
		if child is OmniLight3D or child is Label3D or (child is StaticBody3D and child in melee.training_targets) or (child is MeshInstance3D and child != melee.trail):
			child.queue_free()
	melee.training_targets.clear()
	for child in firearm.get_children():
		if child is Label3D: child.queue_free()
	var index := 0
	for item in armor.targets:
		var ground := _ground(Vector3(24.0+float(index%5)*1.35,0,42.0+float(index/5)*4.0))
		item.body.global_position = ground
		item.point = ground+Vector3.UP*0.25
		index += 1
	index = 0
	for item in melee.targets:
		var ground := _ground(Vector3(21.0+float(index)*1.6,0,44.0))
		item.body.global_position = ground
		item.point = ground+Vector3.UP*0.35
		index += 1
	# Stationary training mannequins separated from the creek mission route.
	for i in 3:
		var point := _ground([Vector3(26,0,38),Vector3(29,0,38),Vector3(31,0,36)][i])
		var target := preload("res://scripts/game/melee_target.gd").new()
		target.name = "ForestPractice%d" % (i + 1)
		target.combat = melee
		target.striker = false
		target.position = point
		target.rotation.y = -PI * 0.5
		melee.add_child(target)
		melee.training_targets.append(target)


func _bind_forest_map() -> void:
	if not is_inside_tree() or not ready_for_play: return
	var instruments = $HUD._instruments
	# HUD bound before asynchronous terrain placement created equipment.
	if not armor.feedback.is_connected($HUD._on_vitals_feedback): armor.feedback.connect($HUD._on_vitals_feedback)
	if not melee.feedback.is_connected($HUD._on_melee_feedback): melee.feedback.connect($HUD._on_melee_feedback)
	var bounds: AABB = stage.get_terrain_aabb()
	instruments.world_bounds = Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
	instruments.ground_height = spawn_point.y
	instruments.map_ready = true
	instruments.create_live_scene_map()

func _ensure_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if completed and not ArcCampaign.owns(self) and event.is_action_pressed("restart_run"):
		restart_run()

func _physics_process(delta: float) -> void:
	if not ready_for_play: return
	var held := Input.is_action_pressed("interact")
	var controls := get_node_or_null("FieldControls") as FieldControls
	var tapped := controls.take_interact_press() if controls else false
	if not held: _require_interact_release = false
	var active: bool = player.input_enabled and (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or DisplayServer.get_name() == "headless")
	if not active:
		if held: _require_interact_release = true
		if not _pickup_id.is_empty() or _hold > 0.0: cancel_interaction()

	if _survey_run:
		_advance_survey(delta, active)
	advance_mission(delta, held and not _require_interact_release and active, tapped and not _require_interact_release and active)

func cancel_interaction() -> void:
	if _survey_run:
		_survey_elapsed = 0.0
		_survey_active = ""
		_survey_requires_release = Input.is_action_pressed("aim")
	_pickup_id = ""
	_pickup_elapsed = 0.0
	_hold = 0.0
	_active_id = ""
	if is_instance_valid(melee): melee.cancel_pickup_motion()
	_require_interact_release = Input.is_action_pressed("interact")
	state_changed.emit(get_ui_state())

## Kept independent from input sampling for deterministic mission regression tests.
func advance_mission(delta: float, held: bool, tapped := false) -> void:
	for item in _targets:
		if is_instance_valid(item.get("lid")):
			item["lid"].rotation.x = move_toward(item["lid"].rotation.x, deg_to_rad(-75.0) if item["taken"] else 0.0, delta * 4.0)
	var target := _nearest_target()
	var id := str(target.get("id", ""))
	var pressed := (held and not _press_down) or tapped
	_press_down = held
	var usable := _can_use(target) and not completed
	if not _pickup_id.is_empty():
		if id != _pickup_id or not usable or _pickup_elapsed > HOLD_SECONDS + 0.9:
			_pickup_id = ""
			if is_instance_valid(melee): melee.cancel_pickup_motion()
		else:
			_pickup_elapsed += delta
			melee.preview_pickup(target, clampf(_pickup_elapsed / HOLD_SECONDS, 0.0, 1.0))
			if _pickup_elapsed >= HOLD_SECONDS and melee.pickup_contact_ready():
				_commit(target)
				_pickup_id = ""
	elif pressed and usable and target.get("kind","") != "console":
		if target.get("kind","") == "weapon":
			_pickup_id = id
			_pickup_elapsed = 0.0
			melee.preview_pickup(target, 0.0)
		else:
			_commit(target)
	# Only the existing console action keeps a hold. A press begun for
	# loot cannot also activate the console when the player changes target.
	if not held or not usable or target.get("kind","") != "console" or id != _active_id:
		_hold = 0.0
		_active_id = ""
	if pressed and held and usable and target.get("kind","") == "console":
		_active_id = id
	if not _active_id.is_empty():
		_hold += delta
		if _hold >= HOLD_SECONDS:
			_commit(target)
			_hold = 0.0
			_active_id = ""

func _advance_extraction(delta: float) -> void:
	if not ready_for_play: return
	if not completed:
		if _can_extract() and _character_can_act() and _in_exit():
			extraction = minf(1.0, extraction + delta / EXTRACT_SECONDS)
			if extraction >= 1.0:
				completed = true
				_status = "EXTRACTION COMPLETE"
				mission_completed.emit()
		else:
			extraction = 0.0
	state_changed.emit(get_ui_state())

func _can_extract() -> bool:
	if _survey_run:
		return _survey_done.size() == CampaignCatalog.SURVEY_EVENTS.size()
	return powered and (not _return_route or _record_recovered)

func _in_exit() -> bool:
	var p := player.global_position
	return player.is_on_floor() and absf(p.x - EXIT_CENTER.x) <= 2.4 and absf(p.z - EXIT_CENTER.z) <= 2.4 and absf(p.y - EXIT_CENTER.y) < 0.6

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
	if _return_route and target.get("id") == CampaignCatalog.RELAY_CACHE:
		return powered and not _record_recovered
	return target["kind"] != "console" or (not powered and (_return_route or (cargo == 2 and battery)))

func _nearest_target() -> Dictionary:
	var result: Dictionary = {}
	var best := REACH
	var available: Array[Dictionary] = _targets.duplicate()
	if is_instance_valid(armor): available.append_array(armor.targets)
	if is_instance_valid(melee): available.append_array(melee.targets)
	if is_instance_valid(firearm): available.append_array(firearm.targets)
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
		_set_light_power(target.get("detailed_visual"), "indicator_lens", true)
		target["indicator"].get_child(0).material_override.albedo_color = Color(0.36, 0.64, 0.57)
		if _return_route:
			_status = "RELAY ONLINE · RECOVER THE RECORD"
		else:
			_status = "BEACON POWERED · REACH EXTRACTION"
			_activate_exit_beacon()
	else:
		target["taken"] = true
		if _return_route and target.get("id") == CampaignCatalog.RELAY_CACHE:
			_record_recovered = true
			cargo = 1
			_status = "RECORD SECURED · RETURN TO CAMP"
			_activate_exit_beacon()
		elif target["kind"] == "battery":
			battery = true
			_status = "POWER CELL SECURED"
		else:
			cargo += 1
			_status = "SUPPLIES SECURED · %d / 2" % cargo
		target["indicator"].visible = false
		if target["kind"] == "battery":
			var detailed := target.get("detailed_visual") as Node3D
			if detailed != null: detailed.hide()
			target["visual"].visible = false
			target["body"].collision_layer = 0
	interaction_committed.emit(target["id"])

func _activate_exit_beacon() -> void:
	_set_light_power(_exit_beacon, "signal_lens", true)
	_exit_ring.material_override.albedo_color = Color(0.36, 0.64, 0.57)

func get_ui_state() -> Dictionary:
	var target := _nearest_target() if is_instance_valid(player) else {}
	var step := 0 if cargo < 2 or not battery else (1 if not powered else (3 if completed else 2))
	var objectives := ["Recover 2 supply cases and a power cell", "Power the extraction beacon", "Reach extraction and hold the zone", "Extraction successful"]
	var marker: Vector3 = EXIT_CENTER + Vector3.UP
	var marker_label := "撤离区 / 04" if not _return_route else "南侧营地"
	if _return_route:
		step = 3 if completed else (0 if not powered else (1 if not _record_recovered else 2))
		objectives = ["Activate the north relay", "Recover the relay record", "Return to camp and hold the zone", "Extraction successful"]
		if step < 2 and _targets.size() >= 2:
			var objective := _targets[step]
			marker = objective["point"]
			marker_label = _target_label(objective["id"])
	elif not powered:
		for candidate in _targets:
			if not candidate["taken"] and (step == 1 or candidate["kind"] != "console"):
				marker = candidate["point"]
				marker_label = _target_label(candidate["id"])
				break
	if not target.is_empty() and (not _return_route or _can_use(target)):
		marker = target["point"]
		marker_label = _target_label(target["id"])
	var label := str(target.get("label", "")).replace("按住 E 拾取", "按 E 拾取")
	if target.get("kind","")=="rifle" and not firearm.can_pickup(target):label="已持有训练步枪或武器背包空间不足"
	if target.get("kind","") == "weapon":
		if not melee.can_pickup(target): label = "已持有该武器或背包空间不足"
		elif not melee.can_reach_pickup(target): label = "靠近并面向武器，站稳后按 E 拾取"
	if target.get("kind","") == "armor" and not armor.can_equip(target): label = "当前部位耐久更好 · 打开背包装备栏处理"
	if not target.is_empty() and target["kind"] == "console" and not _can_use(target):
		label = "当前无法操作中继" if _return_route else "Requires 2 supplies + power cell"
	if _return_route and target.get("id") == CampaignCatalog.RELAY_CACHE and not powered:
		label = "启动北侧中继后可读取记录"
	var localized := ["搜集物资与动力电池", "接入电池，启动撤离信标", "前往撤离区", "回收完成"]
	if _return_route:
		localized = ["启动北侧中继", "沿原路取回中继记录", "返回南侧营地并停留撤离", "中继记录已撤离"]
	if _survey_run:
		var count := _survey_done.size()
		step = 3 if completed else (2 if _can_extract() else count)
		objectives = ["Survey either station", "Survey the remaining station", "Reach the north extraction", "Extraction successful"]
		localized = ["靠近东坡观测点，持续对准记录", "记录另一处东坡观测点", "前往北侧撤离区并停留", "观测记录已撤离"]
		var next_station: Dictionary = _next_survey_station() if step < 2 else {}
		if not next_station.is_empty() and (target.is_empty() or _survey_near(next_station)):
			marker = next_station.point
			marker_label = "北观测点" if next_station.id == "survey_north" else "南观测点"
			if _survey_near(next_station):
				# Use the existing world locator/progress, not the pickup prompt.
				target = {"kind": "survey", "id": next_station.id}
				label = "按住瞄准并对准观测点"
		elif target.is_empty():
			marker = EXIT_CENTER + Vector3.UP
			marker_label = "北侧撤离区"
	var surveying: bool = target.get("kind", "") == "survey"
	var target_id := str(target.get("id", ""))
	# A press started out of reach, or held through target loss, never
	# acquires this target. Tell the player why no progress starts.
	var held_without_target := (_press_down and Input.is_action_pressed("interact")
		and not target_id.is_empty() and target_id != _active_id and target_id != _pickup_id)
	return {"survey_run": _survey_run, "survey_count": _survey_done.size(), "relay_run": _return_route, "objective_zh": localized[step], "objective": objectives[step], "step": step, "cargo": {"supplies": cargo, "battery": int(battery)}, "cargo_capacity": 1 if _return_route else 2, "supplies": cargo, "battery": battery,
		"interaction_name": label, "interaction_progress": clampf(_survey_elapsed / SURVEY_SECONDS if surveying else _hold / HOLD_SECONDS, 0, 1),
		"interaction_id": target_id, "interaction_kind": str(target.get("kind", "")), "interaction_hold_seconds": SURVEY_SECONDS if surveying else HOLD_SECONDS,
		"interaction_requires_release": _survey_requires_release if surveying else (_require_interact_release or held_without_target), "interaction_tap": not surveying and not target.is_empty() and target.get("kind", "") != "console",
		"interaction_finishing_pickup": not _pickup_id.is_empty() and target.get("id","") == _pickup_id,
		"interaction_ready": (_character_can_act() if surveying else _can_use(target)) and not completed, "target_world": marker,
		"target_label": marker_label, "target_visible": not completed, "extraction": extraction, "completed": completed,
		"distance": player.global_position.distance_to(marker) if is_instance_valid(player) else 0.0,
		"melee": melee.get_state() if is_instance_valid(melee) else {}, "armor": armor.get_state() if is_instance_valid(armor) else {}, "status": _status, "powered": powered, "interaction_key": "RMB" if surveying else "E", "inventory_manifest": get_inventory_manifest(), "player_stats": get_player_stats()}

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
	if id == CampaignCatalog.RELAY_CACHE: return "中继记录"
	if _return_route and id == "console": return "北侧中继"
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
	if ArcCampaign.owns(self):
		var error: Error = ArcCampaign.redeploy(self)
		if error != OK:
			ArcCampaign.last_error = error
			ArcCampaign.settlement_changed.emit()
			return
	player.teleport(spawn_point, 0.0)
	cargo = 0
	battery = false
	powered = false
	_record_recovered = false
	completed = false
	extraction = 0.0
	_hold = 0.0
	_active_id = ""
	_press_down = false
	_pickup_id = ""
	_pickup_elapsed = 0.0
	# Restart must not turn a held menu input into a new pickup press.
	_require_interact_release = Input.is_action_pressed("interact")
	_status = "ACTIVATE THE RELAY" if _return_route else "RECOVER THE MANIFEST"
	if _survey_run:
		_status = "SURVEY TWO STATIONS"
		_survey_done.clear()
		_survey_elapsed = 0.0
		_survey_active = ""
		_survey_requires_release = Input.is_action_pressed("aim")
		for station in _survey_stations:
			_set_light_power(station.model, "signal_lens", false)
	for target in _targets:
		target["taken"] = false
		var detailed := target.get("detailed_visual") as Node3D
		if detailed != null: detailed.show()
		if target.kind == "console": _set_light_power(detailed, "indicator_lens", false)
		target["visual"].visible = detailed == null
		target["body"].collision_layer = 1
		target["indicator"].visible = detailed == null
		target["indicator"].get_child(0).material_override.albedo_color = Color(0.78, 0.65, 0.39)
		if is_instance_valid(target.get("lid")):
			target["lid"].rotation.x = 0.0
	_exit_ring.material_override.albedo_color = Color(0.38, 0.41, 0.41)
	_set_light_power(_exit_beacon, "signal_lens", false)
	var vitals := get_node_or_null("FieldVitals")
	if vitals != null: vitals.reset_for_run()
	if is_instance_valid(armor): armor.reset_for_run()
	if is_instance_valid(melee): melee.reset_for_run()
	if is_instance_valid(firearm): firearm.reset_for_run()
	if ArcCampaign.owns(self) and not _survey_run: _spawn_recon_guard()
	state_changed.emit(get_ui_state())
