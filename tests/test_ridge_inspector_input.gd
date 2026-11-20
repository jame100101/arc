extends "res://tests/test_ridge_signal_input.gd"
## Isolated synthetic controls against actual ridge scene. No writes to mission/actors/profile.
const EXPECTED_SCOUT := "res://scripts/enemies/ridge_relay_guard.gd"
const EXPOSED := Vector3(8, 0, 10)
var observed_primary: Dictionary
var observed_completed: Array
var observed_stash: Dictionary

func _deploy_inspector() -> bool:
	var before := snapshot()
	observed_primary = before.get("receipts", {}).duplicate(true)
	observed_completed = before.get("completed_missions", []).duplicate(true)
	observed_stash = before.get("stash", {}).duplicate(true)
	if not await _deploy_signal(): return false
	var first: Node3D = mission.get("side_inspector")
	return check(is_instance_valid(first) and first is CharacterBody3D and not first.is_disabled()
		and not first.alert_sent and not is_instance_valid(mission.get("side_reinforcement")),
		"optional mission starts with live mobile inspector and zero reinforcements")

func _unchanged(label: String) -> bool:
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	return check(active.get("mission_id") == SIDE and active.get("id") == _sortie_id
		and active.get("interactions", []).is_empty() and not active.get("extraction_confirmed", false)
		and profile.get("receipts", {}) == observed_primary and profile.get("completed_missions", []) == observed_completed
		and profile.get("stash", {}) == observed_stash and _no_main_wave(), label,
		{"active":active, "alert": mission.get("side_inspector").alert_progress()})

func _approach_inspector() -> bool:
	if not await _grounded(Vector3(5,0,11), "east clearing approach"): return false
	return await _grounded(EXPOSED, "inspector clear sightline")

func _wait_partial(inspector: Node3D) -> bool:
	for i in 100:
		if inspector.alert_progress() >= 0.26 or paused: break
		await ticks()
	return check(not paused and not inspector.alert_sent and inspector.alert_progress() >= 0.26
		and inspector.alert_progress() < 0.85 and not is_instance_valid(mission.get("side_reinforcement")),
		"live partial alert visible before sustained threshold", {"progress":inspector.alert_progress()})

func _optional_charge_frame(inspector: Node3D) -> bool:
	if visual_dir.is_empty(): return true
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	for i in 12:
		var aim := (inspector.global_position + Vector3.UP * 0.70 - camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.32, 0.32),
			clampf(asin(aim.y) - rig.pitch, -0.24, 0.24))
		await ticks()
	if not check(inspector.alert_progress() > 0.0 and not inspector.alert_sent, "live partial alert active at visual capture"):
		return false
	return await _capture("01-ridge-inspector-charge.png")

func _ray_obstruction(inspector: CharacterBody3D) -> Node3D:
	var start := inspector.global_position + Vector3.UP * 1.05
	var end := player.global_position + Vector3.UP * 0.95
	var ray := PhysicsRayQueryParameters3D.create(start, end, 15, [inspector.get_rid()])
	ray.hit_from_inside = true
	return inspector.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")

func _cover_interrupt() -> bool:
	var inspector: CharacterBody3D = mission.get("side_inspector")
	if not await _approach_inspector() or not await _wait_partial(inspector): return false
	if not check(_ray_obstruction(inspector) == player, "independent physics ray confirms initially unobstructed contact"): return false
	# A QA-only solid in this isolated run allows a same-position, same-range
	# before/after occlusion control. No production cover coordinates are altered.
	var cover := StaticBody3D.new()
	cover.name = "IndependentQAOnlySightlineControl"
	cover.collision_layer = 1
	cover.collision_mask = 0
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0,2.4,0.16)
	collision.shape = box
	cover.add_child(collision)
	mission.add_child(cover)
	cover.global_position = (inspector.global_position + player.global_position) * 0.5 + Vector3.UP * 1.2
	await ticks(8)
	if not check(_ray_obstruction(inspector) == cover and inspector.global_position.distance_to(player.global_position) < 5.2
		and is_zero_approx(inspector.alert_progress()), "real static collider interrupts detection while player remains in range"):
		cover.queue_free()
		return false
	await ticks(50)
	if not check(_ray_obstruction(inspector) == cover and inspector.global_position.distance_to(player.global_position) < 5.2
		and is_zero_approx(inspector.alert_progress()) and not inspector.alert_sent
		and not is_instance_valid(mission.get("side_reinforcement")), "sustained in-range occlusion cannot summon a scout"):
		cover.queue_free()
		return false
	cover.queue_free()
	await ticks(4)
	if not await _wait_partial(inspector): return false
	return _unchanged("restored sight starts a new alert with no payout or side events")

func _genuine_single_scout(scout: Node3D, inspector: Node3D) -> bool:
	if not is_instance_valid(scout) or not (scout is CharacterBody3D) or scout == inspector: return false
	var script: Script = scout.get_script()
	var matching := 0
	for node in mission.find_children("*", "CharacterBody3D", true, false):
		if node.get_script() == script and not node.is_queued_for_deletion(): matching += 1
	return script.resource_path == EXPECTED_SCOUT and matching == 1

func _alert_and_cleanup() -> bool:
	var inspector: Node3D = mission.get("side_inspector")
	if not await _approach_inspector() or not await _wait_partial(inspector): return false
	if not await _optional_charge_frame(inspector): return false
	if not _unchanged("partial inspector alert cannot affect mission objective or payout"): return false
	for i in 210:
		if inspector.alert_sent or paused: break
		await ticks()
	var scout: Node3D = mission.get("side_reinforcement")
	if not check(not paused and inspector.alert_sent and _genuine_single_scout(scout, inspector),
		"sustained real line of sight spawns exactly one existing guard-scene scout"): return false
	var id := scout.get_instance_id()
	var old_world: WeakRef = weakref(mission)
	var old_inspector: WeakRef = weakref(inspector)
	var old_scout: WeakRef = weakref(scout)
	if not await _grounded(Vector3(5,0,11), "back out of alert path"): return false
	if not await _grounded(EXPOSED, "re-enter alert range"): return false
	await ticks(150)
	if not check(not paused and _genuine_single_scout(mission.get("side_reinforcement"), inspector)
		and mission.get("side_reinforcement").get_instance_id() == id,
		"continued and renewed exposure cannot duplicate reinforcement"): return false
	if not _unchanged("reinforcement cannot create mission events or payout"): return false
	if not await abandon() or not _receipt("abandoned", 0): return false
	await frames(5)
	if not check(old_world.get_ref() == null and old_inspector.get_ref() == null and old_scout.get_ref() == null,
		"cancel freed scene, inspector and actual scout"): return false
	var old_id := _sortie_id
	if not await _deploy_inspector(): return false
	return check(old_id != _sortie_id, "redeploy receives new sortie and fresh unalerted inspector") \
		and _unchanged("redeploy has no carried optional progress or reward")

func _disable_inspector() -> bool:
	if not await _arm() or not await _approach_inspector(): return false
	var target: Node3D = mission.get("side_inspector")
	var firearm: Node3D = mission.firearm
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	var old_hits: int = int(firearm.get_state().hits)
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 4:
		for i in 14:
			var aim := (target.global_position + Vector3.UP * 0.63 - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await ticks()
		_mouse_edge(MOUSE_BUTTON_LEFT, true)
		await ticks(5)
		_mouse_edge(MOUSE_BUTTON_LEFT, false)
		await ticks(11)
		if target.is_disabled() or paused: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	if not check(not paused and target.is_disabled() and target.accepted_hits > 0
		and int(firearm.get_state().hits) > old_hits and firearm.last_hit.get("collider") == target,
		"actual LMB hits disable optional inspector", {"hits":target.accepted_hits}): return false
	await ticks(145)
	return check(not target.alert_sent and not is_instance_valid(mission.get("side_reinforcement")),
		"disabled inspector cannot signal") and _unchanged("optional inspector kill has no payout or objective event")

func run() -> void:
	root.size = Vector2i(1280,720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"optional charge frame has renderer and writable output"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if mode == "main":
		if await _deploy():
			if check(not is_instance_valid(mission.get("side_inspector")) and not is_instance_valid(mission.get("side_reinforcement")),
				"main Ridge scene keeps optional actors absent"):
				if await _defend() and _settlement(): await return_after_settlement()
		finish()
		return
	if not await _deploy_inspector(): finish(); return
	match mode:
		"cover": await _cover_interrupt()
		"alert-cleanup": await _alert_and_cleanup()
		"disable": await _disable_inspector()
		"bypass":
			var target: Node3D = mission.get("side_inspector")
			if await _run_sample(false) and await _run_exit() and _receipt("extracted",1):
				check(is_instance_valid(target) and not target.is_disabled() and not target.alert_sent,
					"normal mission can finish while leaving the side inspector alive and unalerted")
		_: check(false, "unknown inspector QA mode " + mode)
	finish()
