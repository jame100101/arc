extends RefCounted
## Shared synthetic aiming/input for normal-source Ridge acceptance routes.

static func fire_at(t: Variant, guard: Node3D, state: Callable) -> bool:
	var firearm: Node3D = t.mission.firearm
	var rig: CameraRig = t.player.get_node("CameraRig")
	var camera := rig.get_camera()
	var old_hits: int = int(firearm.get_state().hits)
	t._mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 8:
		for i in 15:
			var aim := (guard.global_position + Vector3.UP * 0.88 - camera.global_position).normalized()
			var target_yaw := atan2(-aim.x, -aim.z)
			# Engine camera seam only; raw LMB triggers the production camera+muzzle ray.
			rig.add_look(clampf(wrapf(target_yaw - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await t.ticks()
		t._mouse_edge(MOUSE_BUTTON_LEFT, true)
		await t.ticks(5)
		t._mouse_edge(MOUSE_BUTTON_LEFT, false)
		await t.ticks(11)
		if guard.current_state() == guard.Brain.State.DEAD or t.paused: break
	t._mouse_edge(MOUSE_BUTTON_RIGHT, false)
	if t.paused: return t.check(false, "relay actor stopped fire via actual outcome", state.call())
	return t.check(guard.current_state() == guard.Brain.State.DEAD and guard.accepted_hits >= 2
		and int(firearm.get_state().hits) > old_hits and firearm.last_hit.get("collider") == guard,
		"ordinary LMB makes real rifle hits and defeats one generated scout",
		{"hits_before": old_hits, "hits_after": firearm.get_state().hits, "scout_hits": guard.accepted_hits,
		 "scout_pos": str(guard.global_position), "player": state.call()})

