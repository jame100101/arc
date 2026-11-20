extends "test_pine_survey_input.gd"
## Optional diagnostic injects one tagged physical obstacle at the first lens.
## This isolates the collision-mask guard; its layout is not actual Pine artwork.
func observe(anchor: Vector3, expected: Array, interruptions: bool) -> bool:
	if interruptions:
		var ground: Dictionary = mission.stage.sample_ground(anchor)
		if not check(not ground.is_empty(), "synthetic blocker diagnostic has valid station ground"):
			return false
		var target: Vector3 = ground.position + Vector3.UP * 1.10
		_mouse_edge(MOUSE_BUTTON_RIGHT, true)
		await aim_at(target, 42)
		if not check(progress() > 0.10 and progress() < 0.80, "unblocked focused view starts partial scan",
			{"progress":progress()}): return false
		var blocker := StaticBody3D.new()
		blocker.name = "TestOnlySurveyLOSBlocker"
		blocker.collision_layer = 1
		blocker.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = Vector3(0.18,1.5,1.5)
		blocker.add_child(shape)
		mission.add_child(blocker)
		var eye := player.global_position + Vector3.UP * 1.55
		blocker.global_position = eye.lerp(target,0.5)
		await aim_at(target, 4)
		var rig: CameraRig = player.get_node("CameraRig")
		var camera := rig.get_camera()
		var alignment := -camera.global_basis.z.normalized().dot(camera.global_position.direction_to(target))
		var purely_geometric := PhysicsRayQueryParameters3D.create(eye,target,1,[player.get_rid()])
		var hit := player.get_world_3d().direct_space_state.intersect_ray(purely_geometric)
		if not check(hit.get("collider") == blocker and rig.is_focusing() and alignment >= 0.98 and progress() <= 0.001,
			"a test-only physical blocker resets active dwell while normal RMB and lens alignment persist",
			{"collider":str(hit.get("collider")),"progress":progress(),"alignment":alignment}): return false
		await aim_at(target, 100)
		if not pending([], "continuously blocked aim cannot record a station"): return false
		blocker.queue_free()
		await aim_at(target, 42)
		if not check(progress() > 0.10 and progress() < 0.90, "removing the test-only obstacle restarts rather than restores dwell",
			{"progress":progress()}): return false
		_mouse_edge(MOUSE_BUTTON_RIGHT, false)
		await ticks(4)
	return await super.observe(anchor, expected, interruptions)
