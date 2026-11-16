extends "res://tests/camera_clearance_regressions.gd"
## Real physics queries against walls, props and tunnel roof, plus input gates.
func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts/verification")
	world = Node3D.new()
	root.add_child(world)
	body("Ground", Vector3(0,-0.5,0), Vector3(20,1,20), false, 1)
	pc = load("res://scenes/player.tscn").instantiate()
	pc.name = "Player"
	world.add_child(pc)
	pc.input_enabled = false
	rig = pc.get_node("CameraRig")
	rig.firearm_equipped = true
	var controls := FieldControls.new()
	controls.player_path = NodePath("../Player")
	controls.camera_path = NodePath("../Player/CameraRig")
	world.add_child(controls)
	await tick(5)
	pc.teleport(Vector3(0,0.01,0),0)
	rig.pitch = 0
	await tick(10)
	for side in [-1.0, 1.0]:
		rig.shoulder_side = side
		var wall := body("ShoulderWall", Vector3(side * 0.8,1.5,0), Vector3(0.3,3,10), false, 1)
		await tick(3)
		var hits := 0
		for i in 60:
			await tick(1)
			hits += camera_hits()
		check("shoulder_wall_%s" % side, hits == 0 and absf(rig.get_camera().global_position.x) < 0.45, {"camera_hits":hits,"camera_x":rig.get_camera().global_position.x})
		wall.queue_free()
		await tick(10)
	# A signed transition between two walls must never skip collision queries.
	var left := body("Left",Vector3(-0.8,1.5,0),Vector3(0.3,3,10),false,1)
	var right := body("Right",Vector3(0.8,1.5,0),Vector3(0.3,3,10),false,1)
	await tick(3)
	rig.swap_shoulder()
	var transition_hits := 0
	for i in 60:
		await tick(1)
		transition_hits += camera_hits()
	check("switch_shoulder_narrow_corridor",transition_hits == 0,{"camera_hits":transition_hits})
	left.queue_free()
	right.queue_free()
	await tick(10)
	box = body("CameraProp", Vector3(0,1.5,2.6), Vector3(2,3,1), true, 2)
	await tick(20)
	check("rifle_camera_blocks_prop",camera_hits() == 0 and rig._cur_dist < 2.1,{"camera_hits":camera_hits(),"boom":rig._cur_dist})
	box.queue_free()
	await tick(hz * 2)
	Input.action_press("aim")
	await tick(hz * 2)
	check("focus_is_smooth_and_reaches_target",absf(rig.get_camera().fov-rig.firearm_focus_fov)<0.1 and rig._cur_dist < 2.5,{"fov":rig.get_camera().fov,"boom":rig._cur_dist})
	Input.action_release("aim")
	await tick(hz * 2)
	check("focus_releases_to_field_fov",absf(rig.get_camera().fov-70)<0.1,{"fov":rig.get_camera().fov})
	var old_yaw := rig.yaw
	pc.input_enabled = true
	controls.set_menu_open(true)
	Input.action_press("look_right",1.0)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100,50)
	rig._unhandled_input(motion)
	rig.update_rig(0.1)
	check("menu_blocks_mouse_and_stick",is_equal_approx(rig.yaw,old_yaw) and not pc.input_enabled and paused,{"yaw_change":rig.yaw-old_yaw})
	Input.action_release("look_right")
	Input.action_press("jump")
	controls.set_menu_open(false)
	var edges := pc._gather_input(0.01)
	check("resume_does_not_replay_menu_jump",not edges["jump"] and pc.jump_buffer == 0.0,{"jump_buffer":pc.jump_buffer})
	Input.action_release("jump")
	Input.action_press("look_right",1.0)
	rig.update_rig(0.1)
	check("resume_restores_stick",rig.yaw < old_yaw and pc.input_enabled and not paused,{"yaw_change":rig.yaw-old_yaw})
	Input.action_release("look_right")
	old_yaw = rig.yaw
	Input.action_press("look_right",0.1)
	rig.update_rig(0.1)
	check("stick_deadzone_rejects_drift",is_equal_approx(rig.yaw,old_yaw),{"yaw_change":rig.yaw-old_yaw,"deadzone":rig.look_deadzone})
	Input.action_release("look_right")
	check("left_stick_has_move_deadzone",is_equal_approx(InputMap.action_get_deadzone("move_left"),0.2),{"deadzone":InputMap.action_get_deadzone("move_left")})
	pc.input_enabled = false
	pc.set_physics_process(false)
	pc.position = Vector3(0,0.01,0)
	pc._set_collider_height(pc.low_height)
	pc.state = PlayerController.State.SLIDE
	roof = body("LowCeiling",Vector3(0,1.55,0),Vector3(12,0.4,12),false,1)
	await tick(2)
	rig._height = rig.height_stand
	rig._fy = pc.position.y
	rig._initialized = true
	rig.pitch = 0
	rig.update_rig(1.0/float(hz))
	check("field_low_ceiling",camera_hits() == 0 and rig.global_position.y+rig.collision_radius < 1.35,{"camera_hits":camera_hits(),"pivot_top":rig.global_position.y+rig.collision_radius})
	var file := FileAccess.open("res://artifacts/verification/rifle_camera_%d.json" % hz,FileAccess.WRITE)
	var failed := 0
	for r in results:
		if not r.passed: failed += 1
	file.store_string(JSON.stringify({"physics_hz":hz,"passed":results.size()-failed,"failed":failed,"checks":results},"\t"))
	quit(1 if failed else 0)
