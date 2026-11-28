extends "res://tests/test_recon_normal_mouse_path.gd"
## Bounded move, aim, and turn through normal mouse/key events; no camera seam.
var images := 0
var peak_boom_step := 0.0
var hidden := 0
var n := 0
var previous_boom := -1.0
var first_heading := 0.0
var previous_floor_pos := Vector3.ZERO
var max_motion := 0.0
var prior_lens := Vector3.ZERO
var overlap_count := 0
var active_needle_frames := 0

func _relative(offset: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = offset
	e.screen_relative = offset
	e.position = Vector2(root.size)/2
	e.global_position = e.position
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _identify_stop(rig: CameraRig) -> Dictionary:
	var state := rig.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = rig.get("_sphere")
	q.margin = 0.01
	q.collision_mask = rig.collision_mask
	q.exclude = [player.get_rid()]
	var origin := rig.global_position
	var basis := rig.get_camera().global_basis
	var focus := float(rig.get("_focus_blend"))
	var shoulder := lerpf(rig.shoulder_offset, rig.firearm_focus_shoulder, focus) if rig.firearm_equipped else rig.shoulder_offset
	q.transform = Transform3D(Basis.IDENTITY, origin)
	q.motion = basis.x * shoulder * float(rig.get("_shoulder_blend"))
	var cast := state.cast_motion(q)
	if cast.size() != 2: return {}
	var shoulder_vector := q.motion * cast[0]
	q.transform.origin = origin + shoulder_vector
	var scale := rig.firearm_focus_distance_scale if rig.firearm_equipped else rig.focus_distance_scale
	var length := float(rig.get("_zoom")) * lerpf(1.0, scale, focus)
	q.motion = basis.z * length
	cast = state.cast_motion(q)
	if cast.size() != 2 or cast[0] >= 1.0: return {}
	var result := {"replayed_safe":cast[0]*length,"replayed_unsafe":cast[1]*length,"blockers":[]}
	# Cast API returns fractions; look a small bounded distance past the unsafe fraction
	# only for read-only collider identity. Never move a real body, camera or mask.
	for advance in [0.005,0.030,0.070]:
		var p := q.transform.origin
		var distance := minf(length, cast[1]*length + advance)
		q.transform.origin = p + basis.z * distance
		for hit in state.intersect_shape(q,8):
			var ob: Object = hit.get("collider")
			if ob is Node3D and ob is CollisionObject3D:
				var record := {"path":str((ob as Node).get_path()),"layer":(ob as CollisionObject3D).collision_layer,
					"shape":hit.get("shape",-1),"past_unsafe_m":advance}
				if not record in result.blockers: result.blockers.append(record)
		q.transform.origin = p
	return result

func _observe(rig: CameraRig, model: Node3D, phase: String, px: Vector2) -> void:
	var current := float(rig.get("_cur_dist"))
	var delta := absf(current - previous_boom) if previous_boom >= 0.0 else 0.0
	peak_boom_step = maxf(peak_boom_step, delta)
	previous_boom = current
	var position := player.global_position
	max_motion = maxf(max_motion, Vector2(position.x-previous_floor_pos.x,position.z-previous_floor_pos.z).length())
	if not model.visible: hidden += 1
	var file := ""
	if (n >= 56 and n <= 67) or n % 13 == 0 or (not model.visible and (hidden == 1 or hidden % 7 == 0)) or delta > 0.40:
		if images < 24:
			RenderingServer.force_draw()
			var im := root.get_texture().get_image()
			file = "motion-%03d.jpg" % n
			if im == null or im.get_size() != Vector2i(1280,720) or im.save_jpg(stills.path_join(file),0.94) != OK:
				check(false,"actual rendering failed")
			images += 1
	var lens := rig.get_camera().global_position
	var moved := lens.distance_to(prior_lens) if n > 0 else 0.0
	prior_lens = lens
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape=rig.get("_sphere")
	q.margin=0.01
	q.collision_mask=rig.collision_mask
	q.exclude=[player.get_rid()]
	q.transform=Transform3D(Basis.IDENTITY,lens)
	var clear := rig.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
	var stage := mission.get_node("SourceForest")
	var needle_strength: float = float(stage.get("_needle_clearance") if "_needle_clearance" in stage else 0.0)
	overlap_count += int(not clear)
	active_needle_frames += int(needle_strength > 0.5)
	trace.append({"lens":str(lens),"lens_step":moved,"lens_clear":clear,"needle_strength":needle_strength,"sample":n,"phase":phase,"pitch":rad_to_deg(rig.pitch),"yaw":rad_to_deg(rig.yaw),
		"blend":rig.get("_focus_blend"),"boom":current,"boom_delta":delta,"hidden":not model.visible,
		"obstructed":rig.last_obstructed,"floor":player.is_on_floor(),"pos":str(position),"key_a":bool(keys.get(KEY_A,false)),
		"key_d":bool(keys.get(KEY_D,false)),"guard_distance":position.distance_to(mission.recon_guard.global_position),
		"aim":rig.is_focusing(),"blocker_read":_identify_stop(rig) if not model.visible or delta > 0.40 else {}, "input":str(px),"file":file,"hp":mission.get_player_stats().health})
	n += 1

func _mouse_path_checks() -> bool:
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	var model := player.get_node("Model") as CharacterAnimator
	if not check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and rig.input_enabled and camera.current,
		"actual normal captured mouse path"): return false
	previous_floor_pos = player.global_position
	first_heading = rig.yaw
	_observe(rig,model,"before",Vector2.ZERO)
	_mouse_edge(MOUSE_BUTTON_RIGHT,true)
	for i in 31:
		var aim: Vector3 = (mission.recon_guard.global_position + Vector3.UP*0.88 - camera.global_position).normalized()
		var sensitivity: float = rig.mouse_sensitivity * lerpf(1.0,rig.focus_sensitivity_scale,float(rig.get("_focus_blend")))
		var motion := Vector2(clampf(-wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI)/sensitivity,-105.0,105.0),
			clampf((rig.pitch-asin(aim.y))/sensitivity*(-1.0 if rig.invert_y else 1.0),-85.0,85.0))
		_relative(motion)
		await ticks()
		_observe(rig,model,"normal_aim",motion)
	if not check(absf(wrapf(rig.yaw-first_heading,-PI,PI)) > 0.10 and rig.is_focusing(),
		"normal relative events turned the live camera in ADS"): return false
	var firearm: Node3D = mission.firearm
	var shots: int = int(firearm.get_state().shots)
	_mouse_edge(MOUSE_BUTTON_LEFT,true)
	for i in 3:
		await ticks()
		_observe(rig,model,"shot",Vector2.ZERO)
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	for i in 18:
		await ticks()
		_observe(rig,model,"shot_settle",Vector2.ZERO)
	check(int(firearm.get_state().shots) - shots in [0,1],"one ordinary trigger does not produce multiple shots",{"delta":int(firearm.get_state().shots)-shots})
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	for i in 54:
		push_key(KEY_D,i < 24)
		push_key(KEY_A,i >= 24 and i < 46)
		var motion := Vector2(43.0 if i < 18 else (-34.0 if i < 40 else 24.0), 1.0 if i < 18 else -0.5)
		_relative(motion)
		await ticks()
		_observe(rig,model,"moving_after_release",motion)
	push_key(KEY_A,false)
	push_key(KEY_D,false)
	var f := FileAccess.open(stills.path_join("motion.json"),FileAccess.WRITE)
	if f == null: return false
	f.store_string(JSON.stringify({"samples":trace,"hidden":hidden,"max_boom_step_m":peak_boom_step,
		"total_images":images,"max_ground_movement_m":max_motion},"  "))
	f.close()
	if "--require-clearance" in OS.get_cmdline_user_args():
		check(hidden == 0 and overlap_count == 0 and active_needle_frames > 5
			and float(trace[0].needle_strength) == 0.0 and float(trace[-1].needle_strength) < 0.001,
			"Pine clears the matched camera route and restores normal needle visibility",
			{"hidden":hidden,"overlap":overlap_count,"needle_window":active_needle_frames})
	return check(n == 107 and images >= 7 and max_motion > 0.20 and not rig.is_focusing() and not paused,
		"complete live normal input sequence with movement and no pause", {"hidden":hidden,"peak_boom_step":peak_boom_step,"motion":max_motion})
