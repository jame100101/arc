extends "res://tests/test_normal_sortie.gd"
## Normal source M1, actual input. Sample after existing CameraRig._process; no look or pose assignment.

class LateCameraProbe extends Node:
	var sample: Callable
	func _process(dt: float) -> void:
		sample.call(dt)

var measured: Array[Dictionary] = []
var rig: CameraRig
var camera: Camera3D
var phase := "settle"

func _row(dt: float) -> void:
	measured.append({"frame":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),
		"dt":dt,"phase":phase,"camera":_xyz(camera.global_position),"pivot":_xyz(rig.global_position),
		"camera_basis":[_xyz(camera.global_basis.x),_xyz(camera.global_basis.y),_xyz(camera.global_basis.z)],
		"reference":_xyz(player.get_global_transform_interpolated().origin),"body":_xyz(player.global_position),
		"body_height":player.current_height,"nominal_y":rig._fy+rig._height+rig._dip,"dip":rig._dip,
		"height":rig._height,"fov":camera.fov,"yaw":rig.yaw,"pitch":rig.pitch,"boom":rig._cur_dist,
		"obstructed":rig.last_obstructed,"ground":player.is_on_floor(),"state":player.get_state_name()})

func _xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _normal_m1_probe() -> void:
	rig = player.get_node("CameraRig")
	camera = rig.get_camera()
	await ticks(25)
	var observer := LateCameraProbe.new()
	observer.process_priority = 100
	observer.sample = _row
	mission.add_child(observer)
	await ticks(10)
	phase = "crouch"
	push_key(KEY_C,true)
	await ticks(18)
	push_key(KEY_C,false)
	await ticks(18)
	phase = "stand"
	push_key(KEY_C,true)
	await ticks(15)
	push_key(KEY_C,false)
	await ticks(20)
	observer.set_process(false)
	var actual := measured.filter(func(row): return row.phase == "crouch" and float(row.body_height) < player.stand_height-0.01)
	var baseline := measured.filter(func(row): return row.phase == "settle")
	if not check(not actual.is_empty() and not baseline.is_empty(), "normal C input lowers actual capsule and captured stable baseline"): return
	var latched: Dictionary = actual[0]
	var i := measured.find(latched)
	var prev: Dictionary = measured[i-1]
	var same_ref := absf(float(latched.reference[1])-float(prev.reference[1])) < 0.00001
	var gap := float(latched.nominal_y)-float(latched.pivot[1])
	var delta := float(latched.camera[1])-float(prev.camera[1])
	var overhead_height := maxf(float(latched.nominal_y),float(prev.nominal_y))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(float(latched.pivot[0]),float(latched.pivot[1]),float(latched.pivot[2])),
		Vector3(float(latched.pivot[0]),overhead_height,float(latched.pivot[2])),rig.collision_mask,[player.get_rid()])
	var ceiling: Dictionary = mission.get_world_3d().direct_space_state.intersect_ray(ray)
	check(bool(latched.ground) and same_ref and is_equal_approx(float(latched.boom),float(prev.boom))
		and not latched.obstructed and ceiling.is_empty(), "normal open-air transition has stationary grounded reference and no camera obstruction",
		{"prev":prev,"now":latched,"ceiling_clear":ceiling.is_empty()})
	# In open air safe-height clipping is not needed: camera pivot should follow its existing continuous spring target.
	check(is_zero_approx(gap), "no crouch pivot clamp without an overhead obstruction",
		{"clamp_gap_m":gap,"camera_dy_m":delta,"from":prev,"to":latched})
	var unchanged_look := true
	for row in measured:
		unchanged_look = unchanged_look and is_equal_approx(float(row.yaw),float(prev.yaw)) and is_equal_approx(float(row.pitch),float(prev.pitch))
	check(unchanged_look, "no camera-look change during sampled interval")
	var save := FileAccess.open(output + ".camera.json",FileAccess.WRITE)
	if save: save.store_string(JSON.stringify(measured))

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "actual menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await deploy(): await _normal_m1_probe()
	finish()
