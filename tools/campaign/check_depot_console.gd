extends "res://tests/test_depot_input.gd"
## Focused actual M4 power and dispatch sequence. Stops before extraction.
var geometry_only := false

func run() -> void:
	geometry_only = "--probe-geometry" in OS.get_cmdline_user_args()
	root.size=VIEW
	if geometry_only:
		if not check(DisplayServer.get_name()=="headless" and visual_dir.is_empty(),
			"headless geometry probe only; no pixels requested"): finish(); return
	else:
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
	var mat := lamp.get_active_material(0) as StandardMaterial3D
	var expected := Color("#81d9bf") if enabled else Color(0.3, 0.38, 0.39, 1)
	var anchored_source := mat != null and (lamp.material_override == mat if enabled else
		lamp.material_override == null and lamp.mesh.surface_get_material(0) == mat)
	var local := camera.to_local(lamp.global_position)
	var rect := camera.get_viewport().get_visible_rect()
	var pixel := camera.unproject_position(lamp.global_position)
	# Independently evaluate the perspective projection for explicit vertical FOV.
	var focal := 0.5 * rect.size.y / tan(deg_to_rad(camera.fov * 0.5))
	var analytical := rect.get_center() + Vector2(local.x, -local.y) * (focal / -local.z)
	var inside := local.z < -camera.near and not camera.is_position_behind(lamp.global_position) and Rect2(Vector2.ZERO, Vector2(VIEW)).grow(-32).has_point(pixel)
	if not check(anchored_source and mat.emission_enabled==enabled and mat.albedo_color.is_equal_approx(expected),
		"real lamp state confirms dispatch "+str(enabled),{"lamp":str(lamp.global_position),"color":str(mat.albedo_color) if mat else "",
		"emission_enabled":mat.emission_enabled if mat else null, "overridden":lamp.material_override != null,
		"screen_pixel":str(pixel),"camera":str(camera.global_transform),
		"player":str(player.global_position),"camera_fov":camera.fov,"size":str(root.size)}): return false
	return check(root.get_camera_3d()==camera and inside and pixel.distance_to(analytical)<1.5,
		"settled inspection camera projects actual lamp inside the native frame",
		{"screen_pixel":str(pixel),"analytical":str(analytical),"error":pixel.distance_to(analytical),
		"viewport":str(rect),"local":str(local),"camera":str(camera.global_transform)})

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
	await ticks(20)
	if not check(Vector2(player.velocity.x,player.velocity.z).length()<.015,"released horizontal movement settles before fixed-camera sampling",{"velocity":str(player.velocity)}): return false
	var player_xz:=Vector2(player.global_position.x,player.global_position.z)
	var camera:=Camera3D.new()
	mission.add_child(camera)
	camera.position=Vector3(4.92,1.79,-3.50)
	camera.look_at(Vector3(4.20,1.19,-5.39))
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=51.0
	camera.make_current()
	await frames(4)
	if not check(body.collision_layer==1 and target.global_position.is_equal_approx(Vector3(4,1.05,-5)),
		"actual dispatch body and interaction anchor unchanged") or not _lamp(lamp,false,camera): return false
	if not await _capture("01-console-ready.png"): return false
	# Any camera-dependent input uses the ordinary player camera, not our inspection view.
	original.make_current()
	await _hold_key(75)
	await _release_key()
	if not _pending([POWER,SEND],"actual E hold committed dispatch after Power, no reward yet"): return false
	camera.make_current()
	await frames(4)
	var final_xz:=Vector2(player.global_position.x,player.global_position.z)
	if not check(player_xz.distance_to(final_xz)<.025,"same player location and fixed camera pair") or not _lamp(lamp,true,camera): return false
	if not await _capture("02-console-sent.png"): return false
	original.make_current()
	camera.queue_free()
	return true
