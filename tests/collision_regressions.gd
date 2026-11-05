extends "res://tests/run_tests.gd"
## Additional collision/state regressions; the original 112 checks are unchanged.
## godot --headless --fixed-fps 60 -s res://tests/collision_regressions.gd -- --hz=60

func box(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var geom := BoxShape3D.new()
	geom.size = size
	shape.shape = geom
	body.add_child(shape)
	main.add_child(body)
	body.global_position = pos
	return body

func _run() -> void:
	await tick(5)
	print("INFO|collision regressions physics_hz=%d engine=%s" % [hz, Engine.get_version_info()["string"]])
	box(Vector3(80, -0.5, 0), Vector3(20, 1, 30))
	# This roof admits the low action cylinder but NOT the crouch cylinder.
	var roof := box(Vector3(80, 1.30, 0), Vector3(8, 0.44, 20))
	await tick(2)
	for action in ["roll", "slide"]:
		await place(Vector3(85.5, 0.02, 0))
		pc.teleport(Vector3(80, 0.01, 5), 0.0)
		pc._set_collider_height(pc.low_height)
		pc.is_crouched = true
		pc.state = PlayerController.State.GROUND
		await tick(2)
		if action == "roll":
			press("roll")
		else:
			pc.velocity = Vector3(0, 0, -6.8)
			press("crouch_toggle")
		await tick(2)
		release_all()
		var began := pc.state == (PlayerController.State.ROLL if action == "roll" else PlayerController.State.SLIDE)
		var max_top := 0.0
		for n in secs(2.0):
			await tick()
			max_top = maxf(max_top, pc.global_position.y + pc.current_height)
		check(action + "_low_roof_exit", began and max_top <= 1.08 and pc.is_crouched and pc.current_height <= pc.low_height + 0.001,
			"began=%s top=%.4f height=%.3f state=%s" % [began, max_top, pc.current_height, pc.get_state_name()])
		# Once the roof moves away, normal stance must recover, not stay locked low.
		roof.position.x += 30
		await tick(secs(0.3))
		check(action + "_stance_recovers", not pc.is_crouched and absf(pc.current_height - pc.stand_height) < 0.001,
			"height=%.3f crouched=%s" % [pc.current_height, pc.is_crouched])
		roof.position.x -= 30
	roof.queue_free()
	await tick(2)
	# High-speed action motion must sweep against walls, not move through them.
	for action in ["roll", "slide"]:
		await place(Vector3(L.TALL_X, 0.02, L.MANTLE_Z + 1.0))
		pc.velocity = Vector3(0, 0, -7)
		press("roll" if action == "roll" else "crouch_toggle")
		await tick(2)
		release_all()
		var min_z := pc.global_position.z
		var max_y := pc.global_position.y
		for n in secs(1.0):
			await tick()
			min_z = minf(min_z, pc.global_position.z)
			max_y = maxf(max_y, pc.global_position.y)
		check(action + "_wall_sweep", min_z >= L.MANTLE_Z + pc.body_radius - 0.02 and max_y < 0.05,
			"min_z=%.4f face=%.3f max_y=%.4f" % [min_z, L.MANTLE_Z, max_y])
	# Reset during a real mantle must cancel traversal and any queued action.
	await place(Vector3(L.MANTLE_X, 0.02, L.MANTLE_Z + 1.0))
	press("move_forward")
	await tick(secs(0.4))
	press("jump")
	for n in secs(0.3):
		await tick()
		if pc.state == PlayerController.State.TRAVERSE:
			break
	var began_traverse := pc.state == PlayerController.State.TRAVERSE
	release_all()
	var jump_event := InputEventAction.new()
	jump_event.action = "jump"
	jump_event.pressed = true
	pc._unhandled_input(jump_event)  # second jump buffered during the action
	var reset_event := InputEventAction.new()
	reset_event.action = "reset_player"
	reset_event.pressed = true
	pc._unhandled_input(reset_event)
	var cleared := pc.traverse_kind == PlayerController.Traverse.NONE and pc.jump_buffer == 0.0
	await tick(2)
	check("respawn_cancels_traverse_and_input", began_traverse and cleared and pc.state != PlayerController.State.TRAVERSE and pc.velocity.y <= 0.0,
		"began=%s kind=%d cleared=%s state=%s vy=%.3f" % [began_traverse, pc.traverse_kind, cleared, pc.get_state_name(), pc.velocity.y])
	# A new obstacle introduced after the initial path check must abort safely.
	await place(Vector3(L.MANTLE_X, 0.02, L.MANTLE_Z + 1.0))
	press("move_forward")
	await tick(secs(0.4))
	press("jump")
	for n in secs(0.3):
		await tick()
		if pc.state == PlayerController.State.TRAVERSE:
			break
	began_traverse = pc.state == PlayerController.State.TRAVERSE
	release_all()
	var blocker := box(Vector3(L.MANTLE_X, 2.2, L.MANTLE_Z + 0.8), Vector3(3, 0.2, 2))
	await tick(secs(1.5))
	check("traverse_dynamic_obstruction_aborts", began_traverse and pc.state != PlayerController.State.TRAVERSE and pc.traverse_kind == PlayerController.Traverse.NONE and pc.global_position.y < 0.1,
		"began=%s state=%s kind=%d y=%.3f" % [began_traverse, pc.get_state_name(), pc.traverse_kind, pc.global_position.y])
	blocker.queue_free()
	release_all()
	if passes + fails != 8:
		check("collision_runner_total", false, "expected 8 checks, got %d" % (passes + fails))
	print("SUMMARY|collision_hz=%d|pass=%d|fail=%d" % [hz, passes, fails])
	quit(0 if fails == 0 else 1)
