extends "res://tests/test_normal_sortie.gd"
## Genuine engine mouse event path for a bounded camera-only cloud probe.
## This is synthetic relative input, not an OS mouse or human session.
var trace: Array[Dictionary]=[]
var stills := ""
func run() -> void:
	if DisplayServer.get_name()=="headless" or mode!="verify_recon":
		quit(2); return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--stills="): stills=arg.trim_prefix("--stills=")
	if stills.is_empty() or not stills.is_absolute_path() or DirAccess.make_dir_absolute(stills)!=OK:
		quit(2); return
	RenderingServer.render_loop_enabled=false
	await super.run()

func recon_encounter() -> bool:
	var guard: Node3D = mission.get_node_or_null("PineReconGuard")
	if not check(guard != null and guard == mission.recon_guard, "normal forest deployment owns live recon guard"): return false
	var firearm: Node3D = mission.firearm
	var prompt: Dictionary = mission.get_ui_state()
	if not check(prompt.get("interaction_id") == "rifle", "actual rifle pickup prompt at spawn", {"prompt":prompt.get("interaction_id")}): return false
	await tap_key(KEY_E)
	if not check(firearm.owns_rifle(), "normal E pickup put rifle in inventory"): return false
	await tap_key(KEY_5)
	if not check(bool(firearm.get_state().equipped), "normal 5 key equipped rifle"): return false
	for step: Array in [[Vector3(17.7,0,34), "supply_a"], [Vector3(17.2,0,31), "battery"],
		[Vector3(17.8,0,27.7), "supply_b"], [Vector3(21.4,0,19.5), "console", 88]]:
		if not await move_to(step[0], "recon approach " + step[1]) or not await interact(step[1], int(step[2]) if step.size()==3 else 2): return false
	for stop: Vector3 in [Vector3(21.3,0,21),Vector3(24.7,0,22),Vector3(25.6,0,23.6)]:
		if not await move_to(stop, "recon approach " + str(stop)): return false
	var before: int = int(mission.get_player_stats().health)
	for i in 470:
		await ticks()
		if int(mission.get_player_stats().health) < before: break
	if not check(int(mission.get_player_stats().health) < before and guard.landed_pulses > 0,
		"guard senses and strikes through real FieldVitals", {"before":before,"after":mission.get_player_stats().health,"guard":str(guard.global_position),"state":guard.current_state()}): return false
	return await _mouse_path_checks()

func _mouse_path_checks() -> bool:
	var rig:CameraRig=player.get_node("CameraRig")
	var cam:=rig.get_camera()
	var model:=player.get_node("Model") as CharacterAnimator
	if not check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and rig.input_enabled and cam.current,
		"the real gameplay camera accepts captured synthetic motion"): return false
	var offsets := [Vector2.ZERO, Vector2(-115,0), Vector2(-115,0), Vector2(-115,0),
		Vector2.ZERO,Vector2(0,42),Vector2(0,42),Vector2(115,-42),Vector2(115,-42),Vector2(115,0),Vector2.ZERO]
	for i in offsets.size():
		if i==4:
			_mouse_edge(MOUSE_BUTTON_RIGHT,true)
			await frames(12)
			if not check(Input.is_action_pressed("aim") and rig.is_focusing(),"normal right mouse requests focus"): return false
		if i==10:
			_mouse_edge(MOUSE_BUTTON_RIGHT,false)
			await frames(12)
			if not check(not Input.is_action_pressed("aim"),"normal right mouse releases focus"): return false
		var offset:Vector2=offsets[i]
		var pre:=Vector2(rig.yaw,rig.pitch)
		if offset!=Vector2.ZERO:
			var motion:=InputEventMouseMotion.new()
			motion.relative=offset
			motion.screen_relative=offset
			var center:=Vector2(root.size)*.5
			motion.position=center; motion.global_position=center
			Input.parse_input_event(motion)
			Input.flush_buffered_events()
		await frames(4)
		var aft:=Vector2(rig.yaw,rig.pitch)
		if offset!=Vector2.ZERO and not check(not aft.is_equal_approx(pre),"relative motion reached normal camera handler",
			{"input":str(offset),"before":str(pre),"after":str(aft)}): return false
		var bone:=model.skeleton.find_bone("Head")
		if not check(bone>=0,"actual model Head bone available"): return false
		var world:=model.skeleton.to_global(model.skeleton.get_bone_global_pose(bone).origin)
		var shoulder:=player.global_position+Vector3.UP*1.22
		var k:=trace.size()
		var file:="mouse-%02d.png"%k
		RenderingServer.force_draw()
		var img:=root.get_texture().get_image()
		if not check(img!=null and img.get_size()==Vector2i(1280,720)
			and img.save_png(stills.path_join(file))==OK,"saved actual viewport"): return false
		trace.append({"sample":k,"input":str(offset),"yaw":rig.yaw,"pitch":rig.pitch,"boom":rig.get("_cur_dist"),
			"focused":rig.is_focusing(),"focus_blend":rig.get("_focus_blend"),"camera":str(cam.global_position),
			"actor":str(player.global_position),"guard_distance":player.global_position.distance_to(mission.recon_guard.global_position),
			"threshold":rig.min_distance,"obstructed":rig.last_obstructed,"visible":model.visible,
			"head_pixel":str(cam.unproject_position(world)),"head_behind":cam.is_position_behind(world),
			"shoulder_pixel":str(cam.unproject_position(shoulder)),"file":file})
	var receipt:=FileAccess.open(stills.path_join("mouse.json"), FileAccess.WRITE)
	if receipt==null:
		return check(false,"could not write mouse receipt")
	receipt.store_string(JSON.stringify(trace,"  "))
	receipt.close()
	return true
