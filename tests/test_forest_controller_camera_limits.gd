extends "res://tests/test_normal_sortie.gd"
## Existing third-person camera only. Actual event inputs, no direct view or player transform assignment.

class Observer extends Node:
	var sample: Callable
	func _process(dt: float) -> void:
		sample.call(dt)

var rig: CameraRig
var camera: Camera3D
var trace: Array[Dictionary] = []
var phase := "retain"
var file := "user://arc_campaign_v1.json"

func _axis(index: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = index
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _stick_click(pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_RIGHT_STICK
	e.pressed = pressed
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _row(dt: float) -> void:
	var basis := camera.global_basis
	trace.append({"process":Engine.get_process_frames(),"physics":Engine.get_physics_frames(),"dt":dt,
		"phase":phase,"pitch":rig.pitch,"yaw":rig.yaw,"side":rig.shoulder_side,"blend":rig._shoulder_blend,
		"camera":_xyz(camera.global_position),"basis":[_xyz(basis.x),_xyz(basis.y),_xyz(basis.z)],
		"reference":_xyz(player.get_global_transform_interpolated().origin),"body":_xyz(player.global_position),
		"boom":rig._cur_dist,"obstructed":rig.last_obstructed,"ground":player.is_on_floor()})

func _verify() -> bool:
	rig = player.get_node("CameraRig")
	camera = rig.get_camera()
	var saved := snapshot()
	var hash := FileAccess.get_sha256(file)
	var backup := FileAccess.get_sha256(file+".bak")
	var observer := Observer.new()
	observer.process_priority = 100
	observer.sample = _row
	mission.add_child(observer)
	if not check(rig.field_camera_enabled and camera.current and rig.shoulder_side == 1.0,
		"normal M1 uses the current right-shoulder field camera"): return false
	var original_yaw := rig.yaw
	var min_pitch := deg_to_rad(rig.pitch_min_deg)
	var max_pitch := deg_to_rad(rig.pitch_max_deg)
	phase = "down_limit"
	_axis(JOY_AXIS_RIGHT_Y,1.0)
	await ticks(55)
	if not check(is_equal_approx(rig.pitch,min_pitch) and is_equal_approx(rig.yaw,original_yaw),
		"actual right-stick down reaches the authored lower pitch limit and not yaw", {"degrees":rad_to_deg(rig.pitch)}): return false
	_axis(JOY_AXIS_RIGHT_Y,0.0)
	await ticks(5)
	var before_move := player.global_position
	phase = "moving_left_shoulder"
	_axis(JOY_AXIS_LEFT_Y,-1.0)
	await ticks(10)
	_stick_click(true)
	await ticks(2)
	if not check(rig.shoulder_side == -1.0 and rig._shoulder_blend > -1.0 and rig._shoulder_blend < 1.0,
		"actual R3 switches smoothly while the character is moving", {"blend":rig._shoulder_blend}): return false
	await ticks(12)
	_stick_click(false)
	await ticks(14)
	_axis(JOY_AXIS_LEFT_Y,0.0)
	await ticks(16)
	var travel := before_move.distance_to(player.global_position)
	if not check(not is_zero_approx(travel)
		and rig.shoulder_side == -1.0 and rig._shoulder_blend < 0.0 and is_equal_approx(rig.pitch,min_pitch)
		and player.is_on_floor(), "movement and held R3 do not re-toggle or leave the lower stop", {"travel_m":travel}): return false
	var swaps := 0
	var cadence := true
	var obstructions := 0
	var grounded_ticks := 0
	var worst_camera_step := 0.0
	var worst_body_step := 0.0
	var moving_index := 0
	for i in range(1,trace.size()):
		var p := trace[i-1]
		var q := trace[i]
		if q.phase != "moving_left_shoulder": continue
		moving_index += 1
		swaps += int(q.side != p.side)
		var expected := lerpf(float(p.blend),float(q.side),1.0-exp(-rig.shoulder_switch_rate*float(q.dt)))
		cadence = cadence and is_equal_approx(float(q.blend),expected) and float(q.boom)>0.0
		obstructions += int(q.obstructed)
		grounded_ticks += int(q.ground)
		worst_camera_step = maxf(worst_camera_step,_vector(q.camera).distance_to(_vector(p.camera)))
		worst_body_step = maxf(worst_body_step,_vector(q.reference).distance_to(_vector(p.reference)))
	if not check(swaps==1 and cadence and grounded_ticks>0,
		"post-camera samples follow the existing shoulder blend exactly once", {"camera_step_m":worst_camera_step,
		"reference_step_m":worst_body_step,"obstructed_samples":obstructions,"total":moving_index,"grounded":grounded_ticks}): return false
	phase = "up_limit"
	_axis(JOY_AXIS_RIGHT_Y,-1.0)
	await ticks(100)
	_axis(JOY_AXIS_RIGHT_Y,0.0)
	await ticks(5)
	if not check(is_equal_approx(rig.pitch,max_pitch) and is_equal_approx(rig.yaw,original_yaw),
		"actual right-stick up reaches and releases at authored upper pitch limit",{"degrees":rad_to_deg(rig.pitch),"boom":rig._cur_dist,"obstructed":rig.last_obstructed}): return false
	phase = "near_zoom"
	for i in 8:
		for down in [true, false]:
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_WHEEL_UP
			e.pressed = down
			Input.parse_input_event(e)
			Input.flush_buffered_events()
		await ticks()
	if not check(rig.zoom_min > 0.0 and is_equal_approx(rig._zoom_target,rig.zoom_min)
		and rig.get_camera() == camera and camera.current and rig.shoulder_side == -1.0,
		"wheel reaches the existing positive near-zoom limit without changing view class",
		{"zoom_target":rig._zoom_target,"min":rig.zoom_min}): return false
	observer.set_process(false)
	return check(snapshot()==saved and FileAccess.get_sha256(file)==hash and FileAccess.get_sha256(file+".bak")==backup,
		"camera and movement inputs do not change the active profile or write campaign bytes")

func _vector(a:Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await deploy(): await _verify()
	_stick_click(false)
	_axis(JOY_AXIS_RIGHT_Y,0.0)
	_axis(JOY_AXIS_LEFT_Y,0.0)
	var out := FileAccess.open(output+".trace.json",FileAccess.WRITE)
	if out: out.store_string(JSON.stringify(trace))
	finish()
