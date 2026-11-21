extends "res://tests/test_depot_input.gd"
## Focused actual M4 power and dispatch sequence. Stops before extraction.
func run() -> void:
	root.size=VIEW
	if not check(DisplayServer.get_name()!="headless" and not visual_dir.is_empty()
		and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir))==OK,
		"native Depot console evidence requires active renderer and directory"): finish(); return
	RenderingServer.render_loop_enabled=false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal front menu ready"): finish(); return
	campaign=root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign),"campaign singleton available"): finish(); return
	if await deploy_depot(): await _console_route()
	finish()

func _lamp(lamp: MeshInstance3D, enabled: bool, camera: Camera3D) -> bool:
	var mat := lamp.material_override as StandardMaterial3D
	var expected := Color("#81d9bf") if enabled else Color("#a7793c")
	return check(mat != null and mat.emission_enabled==enabled and mat.albedo_color.is_equal_approx(expected),
		"real lamp state confirms dispatch "+str(enabled),{"lamp":str(lamp.global_position),"color":str(mat.albedo_color) if mat else "",
		"screen_pixel":str(camera.unproject_position(lamp.global_position)),"camera":str(camera.global_transform),
		"player":str(player.global_position),"camera_fov":camera.fov,"size":str(root.size)})

func _console_route() -> bool:
	if not await move_to(Vector3(0,0,6.25),"south transfer lane",.30): return false
	if not await move_to(POWER_APPROACH,"actual power switch",.30) or not _prompt(POWER): return false
	var gate: Node3D=mission.get_node("Gate")
	var original_height:=gate.global_position.y
	await _hold_key(75)
	await _release_key()
	await ticks(65)
	if not _pending([POWER],"original Power event only before dispatch") or not check(gate.global_position.y-original_height>=3.2,
		"original gate opened physically"): return false
	if not await move_to(Vector3(0,0,6.25),"return to transfer lane",.30): return false
	if not await move_to(Vector3(0,0,-3.75),"original raised gate passage",.30): return false
	if not await move_to(SEND_APPROACH,"real north dispatch interaction",.30) or not _prompt(SEND): return false
	var body: StaticBody3D=mission.get_node("DispatchConsole")
	var target: Marker3D=mission.get_node("DispatchPoint")
	var lamp: MeshInstance3D=mission.get_node("DispatchLamp")
	var original := root.get_camera_3d()
	var player_xz:=Vector2(player.global_position.x,player.global_position.z)
	var camera:=Camera3D.new()
	mission.add_child(camera)
	camera.position=Vector3(4.92,1.79,-3.50)
	camera.look_at(Vector3(4.0,1.11,-5.39))
	camera.fov=51.0
	camera.make_current()
	if not check(body.collision_layer==1 and target.global_position.is_equal_approx(Vector3(4,1.05,-5)),
		"actual dispatch body and interaction anchor unchanged") or not _lamp(lamp,false,camera): return false
	if not await _capture("01-console-ready.png"): return false
	# Any camera-dependent input uses the ordinary player camera, not our inspection view.
	original.make_current()
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER,SEND],"actual E hold committed dispatch after Power, no reward yet"): return false
	camera.make_current()
	var final_xz:=Vector2(player.global_position.x,player.global_position.z)
	if not check(player_xz.distance_to(final_xz)<.025,"same player location and fixed camera pair") or not _lamp(lamp,true,camera): return false
	if not await _capture("02-console-sent.png"): return false
	original.make_current()
	camera.queue_free()
	return true
