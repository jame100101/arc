extends "res://tests/test_ridge_input.gd"

var profiles: Array = []

func _first_actor() -> Node3D:
	for i in 380:
		if paused or int(_state().wave) >= 1: break
		await ticks()
	var actors: Array = mission.get("_actors")
	return actors.front() if not actors.is_empty() else null

func _sweeps(from: Vector3, to: Vector3, guard: Node3D) -> bool:
	var shell: Node3D = guard.get("_body_visual")
	for mesh in shell.get_children():
		var inst := mesh as MeshInstance3D
		if not inst: continue
		var faces := inst.mesh.get_faces()
		var a := inst.to_local(from)
		var b := inst.to_local(to)
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2]) != null:
				return true
	return false

func _sample(guard: Node3D, y: float) -> Dictionary:
	var camera: Camera3D = player.get_node("CameraRig").get_camera()
	var firearm: Node3D = mission.firearm
	var point := guard.to_global(Vector3(0,y,0))
	var view := camera.global_position
	var muzzle: Vector3 = firearm.pose.muzzle_world
	var extend := point + (point-view).normalized()*1.1
	var camera_hit: Dictionary = firearm._ray(view,extend,11)
	var at: Vector3 = camera_hit.get("position",point)
	var shot_end := at + (at-muzzle).normalized()*1.1
	var muzzle_hit: Dictionary = firearm._ray(muzzle,at+(at-muzzle).normalized()*0.03,11)
	return {"height": y, "view_collider":camera_hit.get("collider")==guard,
		"muzzle_collider":muzzle_hit.get("collider")==guard,
		"view_mesh_on_center_span":_sweeps(view,extend,guard),
		"muzzle_mesh_on_center_span":_sweeps(muzzle,shot_end,guard),
		"camera_position":str(view),"muzzle_position":str(muzzle),"position":str(guard.global_position)}

func _record(guard: Node3D, wave: int) -> bool:
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	_mouse_edge(MOUSE_BUTTON_RIGHT,true)
	for i in 30:
		var aim := (guard.global_position+Vector3.UP*1.2-camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI),-0.28,0.28),
			clampf(asin(aim.y)-rig.pitch,-0.22,0.22))
		await ticks()
	# This is a read-only geometric probe on living targets. The standard route
	# still tests actual LMB and reward separately.
	var chest := _sample(guard,0.94)
	var neck := _sample(guard,1.20)
	profiles.append({"wave":wave,"chest":chest,"neck":neck})
	print("RIDGE_NECK|",JSON.stringify(profiles.back()))
	if DisplayServer.get_name()!="headless":
		RenderingServer.force_draw()
		var img:=root.get_texture().get_image()
		check(img!=null and img.save_png(output.get_base_dir().path_join("neck-%d.png"%wave))==OK,
			"original shoulder frame of neck")
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	return check(chest.view_collider and chest.muzzle_collider and chest.view_mesh_on_center_span,
		"actual chest ray baseline volume agrees")

func _fire_at(guard: Node3D) -> bool:
	if profiles.size() < int(_state().wave):
		if not await _record(guard,int(_state().wave)):return false
	return await super._fire_at(guard)

func run() -> void:
	root.size=VIEW
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"real menu"):finish();return
	campaign=root.get_node_or_null("ArcCampaign")
	if await _deploy() and await _defend() and _settlement():
		await return_after_settlement()
	finish()
