extends SceneTree
var mission: Node3D
var failures := 0
var assertions := 0
func _initialize() -> void:
	call_deferred("run")
func check(value: bool, label: String) -> void:
	assertions += 1
	if not value:
		failures += 1
		push_error("FAIL|" + label)
	else:
		print("PASS|" + label)
func place(pos: Vector3) -> void:
	mission.player.teleport(pos, 0.0)
	await physics_frame
	await physics_frame
func hold(seconds: float) -> void:
	for i in range(ceili(seconds * 60)):
		mission.advance_mission(1.0 / 60, true)
func run() -> void:
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	mission.set_physics_process(false)
	mission.player.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(mission.get_ui_state().step == 0, "initial objective")
	check(mission.player.global_position.distance_to(Vector3(0,0.04,12)) < 0.1, "field spawn")
	hold(2)
	check(mission.cargo == 0, "remote hold cannot loot")
	await place(Vector3(4.5,0,-14.3))
	hold(2)
	check(not mission.powered, "gate requires both supplies and cell")
	await place(Vector3(-5.3,0,5.5))
	mission.advance_mission(1.0 / 60, true)
	check(mission.cargo == 0 and mission.get_ui_state().interaction_requires_release, "held input acquired outside range cannot collect")
	mission.advance_mission(1.0 / 60, false)
	check(mission.get_ui_state().interaction_tap, "fresh supply prompt requests one press")
	var blocker := StaticBody3D.new()
	blocker.position = Vector3(-5.3,1.1,4.85)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2,2.2,0.12)
	collision.shape = shape
	blocker.add_child(collision)
	root.add_child(blocker)
	await physics_frame
	await physics_frame
	hold(2)
	check(mission.cargo == 0, "wall blocks collection despite reach")
	blocker.queue_free()
	await physics_frame
	await physics_frame
	mission.advance_mission(1.0 / 60, false)
	mission.advance_mission(1.0 / 60, true)
	check(mission.cargo == 1, "first supply acquired")
	hold(2)
	check(mission.cargo == 1, "duplicate collection prevented")
	check(mission._targets[0].visual.visible and mission._targets[0].body.collision_layer == 1 and mission._targets[0].lid.rotation.x < -1.0, "searched case remains solid with opened lid")
	await place(Vector3(7,1.5,-4.5))
	hold(1.5)
	check(mission.cargo == 1, "holding through a second pickup does not grant it")
	mission.advance_mission(1.0 / 60, false)
	mission.advance_mission(1.0 / 60, true)
	check(mission.cargo == 2, "elevated supply acquired")
	await place(Vector3(-5.5,0,-9.4))
	mission.advance_mission(1.0 / 60, false)
	mission.advance_mission(1.0 / 60, true)
	check(mission.battery, "cell acquired")
	check(mission.get_ui_state().step == 1, "power objective unlocked")
	await place(Vector3(0,0,-18))
	var query := PhysicsRayQueryParameters3D.create(Vector3(0,1,-18),Vector3(0,1,-20),1)
	check(not mission.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "closed gate physically blocks")
	await place(Vector3(4.5,0,-14.3))
	mission.advance_mission(1.0 / 60, false)
	hold(0.5)
	check(mission.get_ui_state().interaction_progress > 0.2 and not mission.powered, "console still requires a hold")
	mission.advance_mission(1.0 / 60, false)
	check(mission.get_ui_state().interaction_progress == 0.0 and not mission.powered, "console release cancels progress")
	hold(1.5)
	check(mission.powered, "console opens gate with all requirements")
	await place(Vector3(0,0,-18.4))
	var last_height: float = mission._door.position.y
	var only_rises := true
	for i in 120:
		mission.advance_mission(1.0 / 60, false)
		only_rises = only_rises and mission._door.position.y >= last_height
		last_height = mission._door.position.y
	check(only_rises, "gate only rises while player waits beside it")
	await physics_frame
	await physics_frame
	check(not mission.player.test_move(mission.player.global_transform, Vector3(0,0,-2)), "full player capsule fits under opened gate")
	check(mission.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "opened gate clears walking passage")
	await place(Vector3(0,0,-24))
	hold(1)
	check(mission.extraction > 0 and not mission.completed, "extraction requires dwell")
	await place(Vector3(0,0,-20))
	mission.advance_mission(0.01, false)
	check(mission.extraction == 0, "exit zone cancels extraction")
	await place(Vector3(0,0,-24))
	hold(4.2)
	check(mission.completed and mission.get_ui_state().step == 3, "complete loop reaches success")
	mission.restart_run()
	check(not mission.completed and not mission.powered and mission.cargo == 0 and not mission.battery, "restart clears mission state")
	check(mission.player.global_position.distance_to(mission.SPAWN) < 0.1, "restart moves player clear before gate closes")
	check(mission._targets[0].visual.visible and mission._targets[0].body.collision_layer == 1, "restart restores supplies and collision")
	print("FIELD_MISSION_RESULT|assertions=%d|failures=%d" % [assertions, failures])
	mission.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
