extends "res://tests/camera_clearance_regressions.gd"
## Run with ARC_CAMERA_QA_ISOLATED=1 and a fresh XDG_DATA_HOME, then with
## ARC_CAMERA_QA_RESTART=1 in a second process using the same isolated directory.
const Prefs = preload("res://scripts/game/field_preferences.gd")
const START_DISTANCE := 2.4

func run() -> void:
	var restart := OS.get_environment("ARC_CAMERA_QA_RESTART") == "1"
	if OS.get_environment("ARC_CAMERA_QA_ISOLATED") != "1" or FileAccess.file_exists(Prefs.PATH) != restart:
		push_error("Camera-distance test requires an explicit isolated preference directory.")
		quit(1)
		return
	var legacy_path := "user://camera-distance-legacy-test.cfg"
	if not restart:
		var legacy := ConfigFile.new()
		legacy.set_value("camera","mouse_sensitivity",0.0025)
		legacy.set_value("camera","invert_y",true)
		legacy.set_value("custom","preserve","unchanged")
		check("legacy_file_loads_without_distance",legacy.save(legacy_path)==OK and not Prefs.read_values(legacy_path).has("camera_distance"),{})
		check("legacy_write_does_not_create_distance",Prefs.write_values(0.0025,true,legacy_path)==OK and not Prefs.read_values(legacy_path).has("camera_distance"),{})
		check("finite_range_on_disk",Prefs.write_values(0.0025,true,legacy_path,8.0)==OK and Prefs.read_values(legacy_path).camera_distance==Prefs.DISTANCE_MAX,{})
		check("unrelated_preference_preserved",legacy.load(legacy_path)==OK and legacy.get_value("custom","preserve")=="unchanged",{})
		var before := FileAccess.get_file_as_bytes(legacy_path)
		check("nonfinite_distance_rejected",Prefs.write_values(0.0025,true,legacy_path,INF)==ERR_INVALID_PARAMETER and FileAccess.get_file_as_bytes(legacy_path)==before,{})
		DirAccess.remove_absolute(legacy_path)
	world = Node3D.new()
	root.add_child(world)
	body("Ground",Vector3(0,-0.5,0),Vector3(20,1,20),false,1)
	pc = load("res://scenes/player.tscn").instantiate()
	pc.name = "Player"
	world.add_child(pc)
	pc.input_enabled = false
	rig = pc.get_node("CameraRig")
	var controls: Node = load("res://scripts/game/field_controls.gd").new()
	controls.camera_start_distance = START_DISTANCE
	world.add_child(controls)
	await tick(5)
	pc.teleport(Vector3(0,0.01,0),0)
	rig.pitch = 0
	await tick(10)
	var initial := Prefs.DISTANCE_MAX if restart else START_DISTANCE
	check("startup_applies_persisted_or_authored_distance",is_equal_approx(controls.get_settings().camera_distance,initial) and is_equal_approx(rig._cur_dist,initial),{"actual":rig._cur_dist})
	if not restart:
		controls.set_mouse_sensitivity(0.003)
		check("sensitivity_changes_do_not_pin_authored_default",not Prefs.read_values().has("camera_distance"),{})
		var old_yaw := rig.yaw
		var old_pitch := rig.pitch
		var shoulder := rig.shoulder_side
		controls.set_camera_distance(0.0)
		check("lower_bound_and_existing_preferences",controls.get_settings().camera_distance==Prefs.DISTANCE_MIN and is_equal_approx(Prefs.read_values().mouse_sensitivity,0.003),{})
		check("slider_does_not_snap_lens",is_equal_approx(rig._cur_dist,initial) and rig._zoom_target==Prefs.DISTANCE_MIN,{})
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		rig._unhandled_input(wheel)
		check("wheel_changes_temporary_zoom_only",rig._zoom_target>Prefs.DISTANCE_MIN and Prefs.read_values().camera_distance==Prefs.DISTANCE_MIN,{})
		var wall := body("RearWall",Vector3(0,1.5,2.4),Vector3(2.5,3.0,0.3),false,1)
		await tick(6)
		controls.set_camera_distance(8.0)
		await tick(90)
		check("max_setting_respects_rear_wall",camera_hits()==0 and rig.last_obstructed and rig._cur_dist<2.4,{"actual":rig._cur_dist})
		check("distance_does_not_change_look_or_shoulder",rig.yaw==old_yaw and rig.pitch==old_pitch and rig.shoulder_side==shoulder,{})
		wall.queue_free()
		await tick(120)
		check("cleared_wall_eases_out_to_saved_max",absf(rig._cur_dist-Prefs.DISTANCE_MAX)<0.02,{"actual":rig._cur_dist})
	var failed := results.any(func(row:Dictionary) -> bool: return not row.passed)
	print("ARC_DISTANCE_QA ",JSON.stringify({"count":results.size(),"restart":restart,"failed":failed}))
	quit(1 if failed else 0)
