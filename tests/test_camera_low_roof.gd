extends "res://tests/run_tests.gd"
## Authored training tunnel, existing input/route. A late process observer never updates the camera.
class Observer extends Node:
	var sample: Callable
	func _process(_dt: float) -> void:
		sample.call()

var _tag := ""
var _stats := {}
var _shape := SphereShape3D.new()

func _sample_roof() -> void:
	var p := pc.get_global_transform_interpolated().origin
	if p.z >= L.TUNNEL_Z0 - 0.35 or p.z <= L.TUNNEL_Z0 - L.TUNNEL_LEN + 0.35: return
	if absf(p.x-L.TUNNEL_X) > 0.4: return
	var row: Dictionary = _stats[_tag]
	row.samples += 1
	var capsule_short := pc.current_height < pc.stand_height - 0.01
	var cap: float = p.y + maxf(0.25, pc.current_height - rig.collision_radius - 0.03)
	var nominal: float = rig._fy + rig._height + rig._dip
	var space := pc.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.margin = 0.01
	query.collision_mask = rig.collision_mask
	query.exclude = [pc.get_rid()]
	query.transform = Transform3D(Basis.IDENTITY, rig.get_camera().global_position)
	if not space.intersect_shape(query,1).is_empty():
		row.overlap += 1
		print("ROOF_OVERLAP|",JSON.stringify({"scenario":_tag,"sample":row.samples,"body":str(p),"camera":str(rig.get_camera().global_position),"pivot":str(rig.global_position),"nominal":nominal,"cap":cap,"obstructed":rig.last_obstructed,"stance":pc.get_state_name(),"short":capsule_short}))
	query.transform.origin = Vector3(p.x, cap, p.z)
	if capsule_short and nominal > cap and space.intersect_shape(query,1).is_empty():
		query.motion = Vector3.UP * (nominal-cap)
		var free := space.cast_motion(query)
		if free.size() == 2 and free[0] < 1.0:
			row.blocked_upper += 1
			if not is_equal_approx(rig.global_position.y, cap): row.cap_missed += 1
	row.sliding += int(pc.state == PlayerController.State.SLIDE)
	row.crouched += int(pc.is_crouched)

func _run() -> void:
	_shape.radius = rig.collision_radius
	var observer := Observer.new()
	observer.process_priority = 100
	observer.sample = _sample_roof
	root.add_child(observer)
	for scenario in ["crouch","slide"]:
		observer.set_process(false)
		_tag = scenario
		_stats[scenario] = {"samples":0,"slide":0,"sliding":0,"crouched":0,"blocked_upper":0,"cap_missed":0,"overlap":0}
		await place(Vector3(L.TUNNEL_X,0.02,L.TUNNEL_Z0 + (9.0 if scenario == "slide" else 2.0)))
		observer.set_process(true)
		press("move_forward")
		if scenario == "slide":
			press("sprint")
			await tick(secs(1.15))
			press("crouch_toggle"); await tick(); release("crouch_toggle")
			release("sprint")
			await tick(secs(2.0))
		else:
			press("crouch")
			await tick(secs(2.0))
		release_all()
		observer.set_process(false)
		var row: Dictionary = _stats[scenario]
		check("roof_actual_" + scenario, row.samples > 0 and row.overlap == 0 and row.cap_missed == 0
			and (row.sliding > 0 if scenario == "slide" else row.crouched > 0), JSON.stringify(row))
	var total := int(_stats.crouch.blocked_upper)+int(_stats.slide.blocked_upper)
	check("roof_conditional_cap_actually_used", total > 0, JSON.stringify(_stats))
	# Deliberately place the query sphere inside the authored tunnel roof, not the player or camera.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _shape
	query.margin = 0.01
	query.collision_mask = rig.collision_mask
	query.exclude = [pc.get_rid()]
	var low := Vector3(L.TUNNEL_X, L.TUNNEL_HEIGHT + 0.05, L.TUNNEL_Z0 - L.TUNNEL_LEN * 0.5)
	query.transform.origin = low
	var space := pc.get_world_3d().direct_space_state
	var overlapped := not space.intersect_shape(query,1).is_empty()
	check("roof_initial_overlap_cannot_escape_via_cast", overlapped and (not rig.has_method("_can_raise_pivot") or not rig._can_raise_pivot(space, query, low, 1.5)), "authored roof overlaps forced diagnostic sphere start")
	print("SUMMARY|hz=%d|pass=%d|fail=%d" % [hz,passes,fails])
	quit(0 if fails == 0 else 1)
