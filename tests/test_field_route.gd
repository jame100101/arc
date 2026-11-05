extends SceneTree
## Full whitebox route via real movement/interaction actions, no mission-state writes.
var mission: Node3D
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func tick(n := 1) -> void:
	for i in n:
		await physics_frame
		await process_frame
func release_motion() -> void:
	for a in ["move_left", "move_right", "move_forward", "move_back"]:
		Input.action_release(a)
func walk_to(goal: Vector3, label: String) -> void:
	for i in 1200:
		var difference: Vector3 = goal - mission.player.global_position
		difference.y = 0
		if difference.length() < 0.22:
			release_motion()
			await tick(12)
			print("ROUTE|%s|%s" % [label, mission.player.global_position])
			return
		release_motion()
		var dir := difference.normalized()
		if absf(dir.x) > 0.04:
			Input.action_press("move_right" if dir.x > 0 else "move_left", absf(dir.x))
		if absf(dir.z) > 0.04:
			Input.action_press("move_back" if dir.z > 0 else "move_forward", absf(dir.z))
		await tick()
	release_motion()
	failures += 1
	push_error("ROUTE STUCK|%s|%s" % [label, mission.player.global_position])
func interact() -> void:
	Input.action_press("interact")
	await tick(90)
	Input.action_release("interact")
	await tick(3)
func run() -> void:
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await tick(12)
	await walk_to(Vector3(-5.3,0,5.5), "Supply A approach")
	await interact()
	await walk_to(Vector3(0,0,2), "Central lane")
	await walk_to(Vector3(5.4,0,1), "Stair foot")
	await walk_to(Vector3(5.4,1.5,-4.5), "Stair ascent")
	await walk_to(Vector3(7,1.5,-4.5), "Supply B approach")
	await interact()
	await walk_to(Vector3(5.4,1.5,-4.5), "Stair top")
	await walk_to(Vector3(5.4,0,1), "Stair descent")
	await walk_to(Vector3(0,0,1), "Return lane")
	await walk_to(Vector3(0,0,-9.4), "Battery lane")
	await walk_to(Vector3(-5.5,0,-9.4), "Battery approach")
	await interact()
	await walk_to(Vector3(0,0,-13), "Gate lane")
	await walk_to(Vector3(4.5,0,-14.3), "Console approach")
	await interact()
	await walk_to(Vector3(0,0,-16.5), "Gate approach")
	await tick(120)
	await walk_to(Vector3(0,0,-24), "Extraction zone")
	await tick(270)
	if not mission.completed:
		failures += 1
		push_error("ROUTE DID NOT COMPLETE|" + str(mission.get_ui_state()))
	print("FIELD_ROUTE_RESULT|failures=%d|completed=%s" % [failures, mission.completed])
	mission.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
