extends "res://tests/test_ridge_signal_input.gd"
## Authored Cover2 only. Probe does not trigger damage, edit map or change contact.
const Jammer = preload("res://scripts/enemies/ridge_jammer.gd")
var target: Node3D
var measures := {}
var samples: Array[Dictionary] = []
var rendered := false
var first := -1

func _observe() -> Dictionary:
	var start := target.to_global(Vector3.UP*Jammer.EMITTER_Y)
	var end := player.to_global(Vector3.UP*Jammer.PLAYER_CHEST_Y)
	var query := PhysicsRayQueryParameters3D.create(start,end,Jammer.CONTACT_MASK,[target.get_rid()])
	query.hit_from_inside = true
	var hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	var collider := hit.get("collider") as Node3D
	return {"cover":str(collider.name) if collider else "", "contact":collider==player,"distance":start.distance_to(end),
		"charge":float(target.get("_charge")),"pulses":int(target.get("landed_pulses")),
		"ring":target.get("_warning_ring").visible,"health":mission.get_player_stats().get("health"),"point":str(player.global_position)}

func _frame() -> void:
	var step := Engine.get_process_frames()
	if (step-first)%3 != 0:return
	var point := _observe()
	if rendered:
		RenderingServer.force_draw()
		var img := root.get_texture().get_image()
		if img == null or img.get_size()!=VIEW or img.save_png(output.get_base_dir().path_join("%04d.png"%samples.size()))!=OK:
			check(false,"authored cover frame missing")
	point["frame"]=step
	samples.append(point)

func _route() -> bool:
	target=mission.get("side_jammer")
	if not check(is_instance_valid(target) and not target.is_disabled(),"actual side signal unit live"):return false
	for p in [Vector3(0,0,-9.0),Vector3(13.0,0,-9.0),Vector3(13.0,0,-2.0),Vector3(10.85,0,-2.0),Vector3(10.85,0,1.5)]:
		if not await _grounded(p,"authored east cover approach"):return false
	var rig:CameraRig=player.get_node("CameraRig")
	var camera:=rig.get_camera()
	for i in 30:
		var focus:=(target.global_position+Vector3.UP*1.0-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-focus.x,-focus.z)-rig.yaw,-PI,PI),-.28,.28),clampf(asin(focus.y)-rig.pitch,-.22,.22))
		await ticks()
	var x:=_observe()
	if not check(x.cover=="Cover2" and x.distance<Jammer.PULSE_RANGE and x.charge==0.0,"grounded behind actual cover and in range",x):return false
	first=Engine.get_process_frames()
	process_frame.connect(_frame)
	return await _peek_loop()

func _peek_loop() -> bool:
	var last:=_observe()
	var open:=Vector3(10.85,0,-0.40)
	var block:=Vector3(10.85,0,1.5)
	for tag in ["first","again"]:
		if not await _grounded(open,"expose from east cover"):return false
		for i in 80:
			var state:=_observe()
			if state.charge>=.24:break
			await ticks()
		var x:=_observe()
		measures[tag]=x
		if not check(x.contact and x.distance<Jammer.PULSE_RANGE and x.charge>=.24 and x.ring,
			"live unit starts new visible charge: "+tag,x):return false
		if tag=="again":break
		if not await _grounded(block,"return behind Cover2"):return false
		last=_observe()
		if not check(last.cover=="Cover2" and last.distance<Jammer.PULSE_RANGE and last.charge==0.0 and not last.ring,
			"authored cover cancels charge and ring",last):return false
		await ticks(85)
		var late:=_observe()
		measures["covered"]=late
		if not check(late.cover=="Cover2" and late.distance<Jammer.PULSE_RANGE and late.charge==0.0 and not late.ring
			and late.pulses==last.pulses and late.health==last.health,"stay in range behind physical cover without new pulse",late):return false
	return _pending_signal([],"cover interaction does not pay or advance optional objectives")

func run() -> void:
	rendered=DisplayServer.get_name()!="headless"
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if await _deploy_signal():
		await _route()
		if process_frame.is_connected(_frame):process_frame.disconnect(_frame)
	var f:=FileAccess.open(output.get_base_dir().path_join("frames.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"rendered":rendered,"adapter":RenderingServer.get_video_adapter_name(),
		"measurements":measures,"samples":samples},"  "))
	f.close()
	finish()
