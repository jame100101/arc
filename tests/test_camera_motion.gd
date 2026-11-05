extends "res://tests/run_tests.gd"
## Vertical follow must keep velocity continuous when a stair riser changes
## the target. This isolates the follow filter from gameplay collisions.
func _run() -> void:
	await tick(5)
	pc.set_physics_process(false)
	rig.set_process(false)
	var target := Node3D.new()
	target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(target)
	target.position = Vector3(0,0,5)
	rig._target = target
	rig.snap_to_target(0)
	rig.update_rig(1.0 / hz)
	var samples: Array[float] = [rig.global_position.y,rig.global_position.y]
	for i in secs(0.6):
		target.position.y = 0.18
		rig.update_rig(1.0 / hz)
		samples.append(rig.global_position.y)
	var peak := 0.0
	for i in range(2,samples.size()):
		peak = maxf(peak,absf(samples[i]-2*samples[i-1]+samples[i-2]))
	check("camera_riser_velocity_continuity",peak < 0.015*60.0/hz,"max vertical second difference %.5fm at %dHz" % [peak,hz])
	check("camera_riser_settles",absf(rig._fy-0.18)<0.003,"height error %.5fm" % absf(rig._fy-0.18))
	target.position.y = 2.0
	rig.snap_to_target(0)
	rig.update_rig(1.0 / hz)
	check("camera_reset_clears_vertical_momentum",absf(rig._fy-2.0)<0.0001 and absf(rig._fy_velocity)<0.0001,"height %.4f velocity %.4f" % [rig._fy,rig._fy_velocity])
	print("SUMMARY|hz=%d|pass=%d|fail=%d" % [hz,passes,fails])
	quit(1 if fails else 0)
