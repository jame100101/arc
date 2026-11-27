extends "res://tests/test_recon_normal_mouse_path.gd"
## Bounded down-look diagnostic; synthetic normal mouse input, no camera seam.
func _mouse_path_checks() -> bool:
	var rig: CameraRig = player.get_node("CameraRig")
	var cam := rig.get_camera()
	var model := player.get_node("Model") as CharacterAnimator
	if not check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and rig.input_enabled and cam.current, "normal captured camera"): return false
	var bone := model.skeleton.find_bone("Head")
	if not check(bone >= 0, "head joint available"): return false
	var marks: Array[float] = [-4.0, -24.0, -51.0, -59.0, -66.0, -47.0, -8.0]
	var frames_seen := 0
	for i in marks.size():
		if i == 1: _mouse_edge(MOUSE_BUTTON_RIGHT, true)
		if i == 5: _mouse_edge(MOUSE_BUTTON_RIGHT, false)
		await ticks(4)
		if not check(Input.is_action_pressed("aim") == (i >= 1 and i < 5), "ordinary RMB state", {"phase": i}): return false
		var target := deg_to_rad(marks[i])
		for j in 15:
			var delta := rig.pitch - target
			if absf(delta) < 0.003: break
			var motion := InputEventMouseMotion.new()
			var sensitivity: float = rig.mouse_sensitivity * lerpf(1.0, rig.focus_sensitivity_scale, rig.get("_focus_blend"))
			var x := 0.0 if i not in [2, 3, 4] else -10.0
			motion.relative = Vector2(x, clampf(delta / sensitivity * (-1.0 if rig.invert_y else 1.0), -65.0, 65.0))
			motion.screen_relative = motion.relative
			motion.position = Vector2(root.size) * 0.5
			motion.global_position = motion.position
			Input.parse_input_event(motion)
			Input.flush_buffered_events()
			await ticks()
			trace.append(_row(rig, cam, model, bone, i, j, motion.relative, ""))
		if not check(absf(rad_to_deg(rig.pitch) - marks[i]) < 0.3, "requested pitch reached through event", {"phase": i, "pitch": rad_to_deg(rig.pitch)}): return false
		await ticks(2)
		var file := "steep-%02d.png" % i
		RenderingServer.force_draw()
		var img := root.get_texture().get_image()
		if not check(img != null and img.get_size() == Vector2i(1280, 720) and img.save_png(stills.path_join(file)) == OK, "actual viewport saved", {"phase": i}): return false
		trace.append(_row(rig, cam, model, bone, i, -1, Vector2.ZERO, file))
		frames_seen += 1
	var f := FileAccess.open(stills.path_join("steep.json"), FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify(trace, "  "))
	f.close()
	return check(frames_seen == marks.size(), "bounded camera evidence complete")

func _row(rig: CameraRig, cam: Camera3D, model: CharacterAnimator, bone: int, phase: int, tick: int, motion: Vector2, file: String) -> Dictionary:
	var head := model.skeleton.to_global(model.skeleton.get_bone_global_pose(bone).origin)
	return {"phase": phase, "tick": tick, "pitch": rad_to_deg(rig.pitch), "yaw": rad_to_deg(rig.yaw),
		"focus": rig.is_focusing(), "boom": rig.get("_cur_dist"), "obstructed": rig.last_obstructed,
		"distance": player.global_position.distance_to(mission.recon_guard.global_position),
		"visible": model.visible, "head_pixel": str(cam.unproject_position(head)), "head_behind": cam.is_position_behind(head),
		"input": str(motion), "sample": file}
