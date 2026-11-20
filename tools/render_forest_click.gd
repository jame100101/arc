extends SceneTree
## ARC visual acceptance: actual Pine Forest scene, actual player and synthetic input.
## The route never writes mission state or teleports the player.
var mission: Node3D
var player: CharacterBody3D
var frames_seen := 0
var captures: Array[Dictionary] = []
var failures: Array[String] = []
const MOVE := ["move_left", "move_right", "move_forward", "move_back"]
func _initialize() -> void:
	run.call_deferred()
func frame(count: int = 1) -> void:
	for i in count:
		await process_frame
		if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
		frames_seen += 1
func release() -> void:
	for action in MOVE:
		Input.action_release(action)
func waypoint(goal: Vector3) -> bool:
	for i in 475:
		var offset := goal - player.global_position
		offset.y = 0.0
		release()
		if offset.length() < 0.28:
			await frame(8)
			return true
		var local: Vector3 = offset.normalized().rotated(Vector3.UP, -player.get_camera_yaw())
		if absf(local.x) > 0.03:
			Input.action_press("move_right" if local.x > 0 else "move_left", absf(local.x))
		if absf(local.z) > 0.03:
			Input.action_press("move_back" if local.z > 0 else "move_forward", absf(local.z))
		await frame()
	release()
	failures.append("route stalled: %s" % goal)
	return false
func snapshot(title: String) -> void:
	var state: Dictionary = mission.get_ui_state()
	captures.append({"name": title, "frame": frames_seen, "position": str(player.global_position), "cargo": mission.cargo, "battery": mission.battery, "powered": mission.powered, "status": state.get("status", "")})
	print("CAPTURE|", title, "|", frames_seen)
func tap_pickup(id: String) -> bool:
	var target: Dictionary = mission._nearest_target()
	if target.get("id", "") != id:
		failures.append("expected %s, got %s" % [id, target.get("id", "")])
		return false
	var before: int = mission.cargo
	var was_battery: bool = mission.battery
	await frame(18)
	snapshot(id + "_prompt")
	Input.action_press("interact")
	await physics_frame
	await process_frame
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw
	frames_seen += 1
	Input.action_release("interact")
	await frame(15)
	snapshot(id + "_picked_up")
	if mission.cargo == before and mission.battery == was_battery:
		failures.append("single tap did not pick up %s" % id)
		return false
	return true
func tap_action(action: String) -> void:
	var event := InputEventAction.new()
	event.action=action
	event.pressed=true
	Input.parse_input_event(event)
	await frame()
	var release_event := InputEventAction.new()
	release_event.action=action
	release_event.pressed=false
	Input.parse_input_event(release_event)
func demonstrate_targets() -> void:
	var rif: Node = mission.firearm
	var pickup: Dictionary = mission._nearest_target()
	if pickup.get("id","") != "rifle":
		failures.append("spawn rifle not in reach")
		return
	snapshot("rifle_pickup_prompt")
	await tap_action("interact")
	await frame(8)
	if not rif.owns_rifle():
		failures.append("rifle not picked up by tap")
		return
	await tap_action("weapon_rifle")
	await frame(10)
	if not rif.equipped:
		failures.append("rifle did not equip")
		return
	var targets := get_nodes_in_group("melee_targets")
	var target: Node3D
	for entry in targets:
		if not mission.is_ancestor_of(entry) or entry.is_queued_for_deletion():
			continue
		if target==null or player.global_position.distance_to(entry.global_position)<player.global_position.distance_to(target.global_position):
			target=entry
	if target==null:
		failures.append("no stationary forest practice target")
		return
	var rig: CameraRig = player.get_node("CameraRig")
	Input.action_press("aim")
	for i in 22:
		var view := rig.get_camera()
		var direction := (target.global_position + Vector3.UP * 1.19 - view.global_position).normalized()
		var desired_yaw := atan2(-direction.x,-direction.z)
		var desired_pitch := asin(direction.y)
		rig.add_look(clampf(wrapf(desired_yaw-rig.yaw,-PI,PI),-0.16,0.16),clampf(desired_pitch-rig.pitch,-0.10,0.10))
		await frame()
	snapshot("forest_practice_targets")
	var before: int = target.health
	Input.action_press("melee_attack")
	for i in 17:
		var view := rig.get_camera()
		var direction := (target.global_position + Vector3.UP * 1.19 - view.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-direction.x,-direction.z)-rig.yaw,-PI,PI),-0.10,0.10),clampf(asin(direction.y)-rig.pitch,-0.07,0.07))
		await frame()
		if target.health<before:
			snapshot("forest_target_hit")
			captures[-1]["target_health_before"]=before
			captures[-1]["target_health_after"]=target.health
			break
	Input.action_release("melee_attack")
	Input.action_release("aim")
	if target.health>=before:
		failures.append("practice target was not hit in rendered run")
	await frame(8)
	for i in 15:
		rig.add_look(clampf(wrapf(-rig.yaw,-PI,PI),-0.16,0.16),clampf(-rig.pitch,-0.10,0.10))
		await frame()
func run() -> void:
	mission = load("res://scenes/maps/pine_forest.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	player = mission.get_node("Player")
	await frame(24)
	if not mission.ready_for_play:
		failures.append("map readiness failed")
		finish()
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	snapshot("forest_default")
	await frame(8)
	await demonstrate_targets()
	if not await waypoint(Vector3(17.7, 0, 34)) or not await tap_pickup("supply_a"):
		finish()
		return
	if not await waypoint(Vector3(17.2, 0, 31)) or not await tap_pickup("battery"):
		finish()
		return
	await frame(25)
	finish()
func finish() -> void:
	release()
	Input.action_release("interact")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="):
			var file := FileAccess.open(arg.trim_prefix("--evidence="), FileAccess.WRITE)
			if file != null:
				file.store_string(JSON.stringify({"captures": captures, "failures": failures, "frames": frames_seen, "method": "production scene, scripted inputs, no harness teleports or state writes"}, "  "))
	print("FOREST_CAPTURE|", failures)
	quit(0 if failures.is_empty() else 1)
