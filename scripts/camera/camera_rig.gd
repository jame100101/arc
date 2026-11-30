class_name CameraRig
extends Node3D
## Over-the-shoulder third-person camera rig.
## Runs in _process on the *interpolated* character transform (physics
## interpolation is enabled project-wide; this node opts out of it), so the view
## is smooth at any render rate regardless of the physics tick.

@export var target_path: NodePath

@export_group("Look")
@export var mouse_sensitivity := 0.0022   ## rad per pixel (raw, no smoothing)
@export var invert_y := false
@export var pitch_min_deg := -75.0
@export var pitch_max_deg := 55.0
@export var gamepad_look_speed := 3.0     ## rad/s at full stick

@export_group("Field controls (opt-in)")
## Legacy course keeps its original framing and input behavior.
@export var field_camera_enabled := false
@export var focus_fov := 58.0
@export var focus_distance_scale := 0.86
@export var focus_sensitivity_scale := 0.72
## Rifle-only framing; unarmed observation retains the existing camera.
@export var firearm_focus_fov := 52.0
@export var firearm_focus_distance_scale := 0.64
@export var firearm_focus_shoulder := 0.70
var firearm_equipped := false
@export var shoulder_switch_rate := 9.0
@export var look_deadzone := 0.18
var input_enabled := true
var shoulder_side := 1.0
var _shoulder_blend := 1.0
var _focus_blend := 0.0

@export_group("Framing")
@export var distance := 3.6
@export var zoom_min := 1.8
@export var zoom_max := 6.0
@export var zoom_step := 0.4
@export var zoom_smooth := 10.0
@export var shoulder_offset := 0.55       ## m to the right of the character
@export var height_stand := 1.55
@export var height_crouch := 1.15
@export var height_low := 0.9
@export var height_smooth := 8.0

@export_group("Follow")
## Vertical follow rate (1/s) while grounded / airborne. Horizontal follow is rigid.
@export var follow_v_ground := 14.0
@export var follow_v_air := 4.0
@export var max_v_lag := 0.6

@export_group("Collision")
@export var collision_radius := 0.22
@export_flags_3d_physics var collision_mask := 3  # static course + movable props
@export var pull_out_rate := 5.0           ## ease-out after an obstruction clears (1/s)
## Below this boom length the character model is hidden (camera is inside it).
@export var min_distance := 0.35

@export_group("FOV")
@export var fov_base := 72.0
@export var fov_sprint_add := 6.0
@export var fov_slide_add := 4.0
@export var fov_rate := 4.0

@export_group("Landing dip")
@export var dip_impulse_per_mps := 0.3
@export var dip_impulse_max := 3.0
@export var dip_stiffness := 120.0

var yaw := 0.0
var pitch := deg_to_rad(-12.0)
var _target: Node3D
var _cam: Camera3D
var _zoom := 3.6
var _zoom_target := 3.6
var _cur_dist := 3.6
var _height := 1.55
var _fy := 0.0
var _fy_velocity := 0.0
var _dip := 0.0
var _dip_v := 0.0
var _initialized := false
var _roof_recovery_height := INF
var _sphere := SphereShape3D.new()
var last_obstructed := false
var _orbit_prev_yaw := INF
# Opt-in at the authored Pine mission. Other maps keep their existing rig behavior.
var pine_orbit_clearance := false
var _orbit_tuck_time := 0.0
var _orbit_tuck_weight := 1.0
var _tuck_previous_pivot := Vector3.INF


func _ready() -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_cam = $Camera3D
	_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_node_or_null(target_path)
	_zoom = distance
	_zoom_target = distance
	_cur_dist = distance
	_sphere.radius = collision_radius
	if _target and _target.has_signal("landed"):
		_target.landed.connect(_on_landed)
	if not DisplayServer.get_name() == "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func set_base_distance(value: float, initialize: bool = false) -> void:
	## Settings change the desired boom, not the collision-limited lens position.
	## The wheel still provides a temporary zoom within the same limits.
	distance = clampf(value, zoom_min, zoom_max)
	_zoom_target = distance
	if initialize:
		_zoom = distance
		_cur_dist = distance


func get_yaw() -> float:
	return yaw


func get_camera() -> Camera3D:
	return _cam


func snap_to_target(new_yaw: float) -> void:
	yaw = new_yaw
	_orbit_prev_yaw = INF
	_orbit_tuck_time = 0.0
	_orbit_tuck_weight = 1.0
	_tuck_previous_pivot = Vector3.INF
	_initialized = false
	_roof_recovery_height = INF
	_fy_velocity = 0.0
	_dip = 0.0
	_dip_v = 0.0
	_cur_dist = _zoom


func set_input_enabled(enabled: bool) -> void:
	input_enabled = enabled
	if not enabled:
		_focus_blend = 0.0


func swap_shoulder() -> void:
	if field_camera_enabled and input_enabled:
		shoulder_side *= -1.0


func is_focusing() -> bool:
	return field_camera_enabled and input_enabled and Input.is_action_pressed("aim")


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled or get_tree().paused:
		return
	var sensitivity := mouse_sensitivity * lerpf(1.0, focus_sensitivity_scale, _focus_blend)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * sensitivity
		var dy: float = event.relative.y * sensitivity
		pitch -= -dy if invert_y else dy
		pitch = clampf(pitch, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_target = clampf(_zoom_target - zoom_step, zoom_min, zoom_max)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_target = clampf(_zoom_target + zoom_step, zoom_min, zoom_max)
		elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("toggle_mouse") and not field_camera_enabled:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED


func add_look(d_yaw: float, d_pitch: float) -> void:
	## For scripted showcase / tests.
	yaw += d_yaw
	pitch = clampf(pitch + d_pitch, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func _on_landed(impact: float, _sev: int) -> void:
	_dip_v -= minf(impact * dip_impulse_per_mps, dip_impulse_max)


func _process(dt: float) -> void:
	update_rig(dt)


func update_rig(dt: float) -> void:
	if _target == null:
		return
	# Gamepad / keyboard look (optional actions).
	var look := Vector2.ZERO
	if input_enabled and not get_tree().paused and InputMap.has_action("look_left"):
		look = Input.get_vector("look_left", "look_right", "look_up", "look_down", look_deadzone)
		# Quadratic response keeps small corrections precise without slowing full turns.
		if field_camera_enabled:
			look *= look.length() * lerpf(1.0, focus_sensitivity_scale, _focus_blend)
	_focus_blend = lerpf(_focus_blend, 1.0 if is_focusing() else 0.0, 1.0 - exp(-10.0 * dt))
	_shoulder_blend = lerpf(_shoulder_blend, shoulder_side, 1.0 - exp(-shoulder_switch_rate * dt))
	yaw -= look.x * gamepad_look_speed * dt
	pitch = clampf(pitch - look.y * gamepad_look_speed * dt * (-1.0 if invert_y else 1.0), deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))

	var tp := _target.get_global_transform_interpolated().origin
	var want_h := height_stand
	var on_floor := true
	var pivot_max_y := INF
	if _target is PlayerController:
		var pc := _target as PlayerController
		on_floor = pc.is_on_floor() or pc.state != PlayerController.State.AIR
		# The collision sphere must start inside the character's safe headroom.
		# cast_motion ignores initial overlap, so smoothing a standing pivot
		# into a slide/crouch tunnel can otherwise put the lens through its roof.
		if pc.current_height < pc.stand_height - 0.01:
			pivot_max_y = tp.y + maxf(0.25, pc.current_height - collision_radius - 0.03)
		if pc.current_height < pc.stand_height - 0.01:
			want_h = height_crouch if pc.current_height >= pc.crouch_height - 0.01 else height_low
		var fov_t := fov_base
		if pc.state == PlayerController.State.SLIDE:
			fov_t += fov_slide_add
		elif pc.is_sprinting and pc.get_horizontal_speed() > pc.jog_speed + 0.5:
			fov_t += fov_sprint_add
		if field_camera_enabled:
			fov_t = lerpf(fov_t, firearm_focus_fov if firearm_equipped else focus_fov, _focus_blend)
		_cam.fov = lerpf(_cam.fov, fov_t, 1.0 - exp(-fov_rate * dt))
	if not _initialized:
		_fy = tp.y
		_fy_velocity = 0.0
		_height = want_h
		_cam.fov = fov_base
		_initialized = true
	_height = lerpf(_height, want_h, 1.0 - exp(-height_smooth * dt))
	var rate := follow_v_ground if on_floor else follow_v_air
	# A first-order lerp changes camera velocity immediately at every riser.
	# Keep velocity continuous with the exact critically damped spring step.
	# The target is the interpolated capsule, so this is render-rate independent.
	var error := _fy - tp.y
	var j := (_fy_velocity + rate * error) * dt
	var decay := exp(-rate * dt)
	_fy = tp.y + (error + j) * decay
	_fy_velocity = (_fy_velocity - rate * j) * decay
	var limited := clampf(_fy, tp.y - max_v_lag, tp.y + max_v_lag)
	if limited != _fy:
		_fy_velocity = 0.0
	_fy = limited
	# Exact critically damped landing response, just like vertical follow above.
	# Semi-implicit Euler becomes unstable at large render dt (e.g. 1/12 s),
	# and clamping displacement alone leaves alternating velocity alive forever.
	_advance_landing_dip(dt)

	_zoom = lerpf(_zoom, _zoom_target, 1.0 - exp(-zoom_smooth * dt))
	var pivot := Vector3(tp.x, _fy + _height + _dip, tp.z)
	var basis := Basis.from_euler(Vector3(pitch, yaw, 0.0))
	var orbit_delta := wrapf(yaw - _orbit_prev_yaw, -PI, PI) if is_finite(_orbit_prev_yaw) else 0.0
	_orbit_prev_yaw = yaw

	var space := get_world_3d().direct_space_state
	var exclude: Array[RID] = []
	if _target is CollisionObject3D:
		exclude.append((_target as CollisionObject3D).get_rid())
	# Sweep the signed shoulder displacement so both shoulders are protected.
	var right := basis.x
	var offset := lerpf(shoulder_offset, firearm_focus_shoulder, _focus_blend) if firearm_equipped else shoulder_offset
	var shoulder := offset * (_shoulder_blend if field_camera_enabled else 1.0)
	var sh := shoulder
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sphere
	q.margin = 0.01
	q.collision_mask = collision_mask
	q.exclude = exclude
	# In open air keep the normal height spring. Apply the old low-stance
	# cap only if the sphere cannot safely rise from the capsule headroom.
	var roof_capped := false
	if pivot.y > pivot_max_y:
		var safe_start := Vector3(pivot.x, pivot_max_y, pivot.z)
		# A raised boom may place the lens above the pivot. Keep its
		# upward envelope within the same overhead clearance check.
		var boom_rise := maxf(0.0, basis.z.y * maxf(_zoom, _cur_dist))
		if not _can_raise_pivot(space, q, safe_start, pivot.y - pivot_max_y + boom_rise):
			pivot.y = pivot_max_y
			roof_capped = true
	q.transform = Transform3D(Basis.IDENTITY, pivot)
	q.motion = right * shoulder
	var r := space.cast_motion(q)
	if r.size() == 2 and r[0] < 1.0:
		sh = shoulder * r[0]
	var shoulder_pt := pivot + right * sh
	# Boom collision.
	var back := basis.z
	q.transform = Transform3D(Basis.IDENTITY, shoulder_pt)
	var scale := firearm_focus_distance_scale if firearm_equipped else focus_distance_scale
	var boom := _zoom * lerpf(1.0, scale, _focus_blend)
	q.motion = back * boom
	r = space.cast_motion(q)
	var allowed := boom
	if r.size() == 2 and r[0] < 1.0:
		# Never clamp outward past the hit: a minimum distance here would push
		# the lens back into the wall. Very close = over-the-shoulder/head view.
		allowed = boom * r[0]
	# Clearing overhead at the player does not mean the rear lens has cleared
	# the roof edge. Reuse the last low corridor only while it is collision-safe.
	# Then raise from that height at the ordinary crouch-to-stand rate.
	if roof_capped:
		_roof_recovery_height = pivot.y - tp.y
	elif is_finite(_roof_recovery_height) and on_floor and pivot.y > tp.y + _roof_recovery_height + 0.001:
		var low := Vector3(pivot.x, tp.y + _roof_recovery_height, pivot.z)
		var rise := maxf(0.0, pivot.y - low.y) * (1.0 - exp(-height_smooth * dt))
		var raised := low + Vector3.UP * rise
		var low_path := _checked_lens_path(space, q, low, right, shoulder, back, boom, dt)
		var raised_path := _checked_lens_path(space, q, raised, right, shoulder, back, boom, dt)
		var minimum := maxf(min_distance, minf(_cur_dist, low_path.y) - 0.03)
		if low_path.y >= min_distance or raised_path.y >= minimum:
			var use_raise := raised_path.y >= minimum
			pivot = raised if use_raise else low
			var chosen := raised_path if use_raise else low_path
			sh = chosen.x
			allowed = chosen.y
			shoulder_pt = pivot + right * sh
			_roof_recovery_height = pivot.y - tp.y
			if use_raise and pivot.y >= _fy + _height + _dip - 0.005:
				_roof_recovery_height = INF
		else:
			# A genuine obstruction still uses the normal snap-in and model mask.
			_roof_recovery_height = INF
	elif not on_floor or (not roof_capped and pivot.y < tp.y + _roof_recovery_height - 0.001):
		_roof_recovery_height = INF
	global_transform = Transform3D(Basis(Vector3.UP, yaw), pivot)
	last_obstructed = allowed < boom - 0.01 or absf(sh - shoulder) > 0.01
	var predicted := allowed
	var travelled := Vector3.ZERO
	if pine_orbit_clearance:
		if _tuck_previous_pivot.is_finite() and dt > 0.0:
			travelled = (pivot - _tuck_previous_pivot) / dt
			travelled.y = 0.0
			travelled = travelled.limit_length(4.5)
		_tuck_previous_pivot = pivot
	var tuck_eligible := pine_orbit_clearance and field_camera_enabled and firearm_equipped and input_enabled and on_floor \
		and not roof_capped and not is_finite(_roof_recovery_height) and pivot_max_y == INF \
		and not is_focusing() and pitch < deg_to_rad(-62.0) and absf(_shoulder_blend) > 0.92
	if tuck_eligible:
		# The interpolated pivot follows real travel, including tight movement
		# against other bodies, where the controller's desired velocity can differ.
		var planar := travelled
		_orbit_tuck_time = maxf(0.0,_orbit_tuck_time-dt)
		if _focus_blend > 0.025 and planar.length_squared() > 0.20 and absf(orbit_delta) > 1.15 * dt:
			for i in 6:
				var horizon := 0.050 * float(i + 1)
				var forecast := Basis.from_euler(Vector3(pitch, yaw + clampf(orbit_delta/dt,-6.0,6.0)*horizon, 0.0))
				for falloff in [0.0,0.65,1.0]:
					var future := _checked_lens_path(space,q,pivot+planar*horizon*falloff,forecast.x,shoulder,forecast.z,boom,dt)
					if future.y < minf(boom*0.74,1.50):
						_orbit_tuck_time = 0.18
						break
				if _orbit_tuck_time == 0.18: break
		if _orbit_tuck_time > 0.0 or _orbit_tuck_weight < 0.999:
			var goal_weight := 0.55 if _orbit_tuck_time > 0.0 else 1.0
			if _cur_dist > 1.12: goal_weight = 1.0
			var weight := move_toward(_orbit_tuck_weight,goal_weight,(9.0 if goal_weight < 1.0 else 5.0)*dt)
			var target := move_toward(_cur_dist, minf(boom,0.98), 13.0*dt) if _orbit_tuck_time > 0.0 else lerpf(_cur_dist,boom,1.0-exp(-pull_out_rate*dt))
			var route := _checked_lens_path(space,q,pivot,right,shoulder*weight,back,boom,dt)
			target = minf(target,route.y)
			if target >= min_distance and absf(route.x) > 0.10:
				var pose := pivot+right*route.x+back*target
				if _can_move_lens(space,q,_cam.global_position,pose):
					_orbit_tuck_weight = weight
					_cur_dist = target
					_cam.global_transform = Transform3D(basis,pose)
					var visible_model := _target.get_node_or_null("Model") as Node3D
					if visible_model: visible_model.visible = _cur_dist >= min_distance
					return
	else:
		_orbit_tuck_time = 0.0
		_orbit_tuck_weight = 1.0
	if field_camera_enabled and input_enabled and on_floor and not roof_capped \
		and not is_finite(_roof_recovery_height) and _focus_blend < 0.01 and absf(orbit_delta) > 0.36 * dt:
		for i in 5:
			var a := float(i+1)/5.0
			var heading := Basis.from_euler(Vector3(pitch,yaw+signf(orbit_delta)*0.50*a,0.0))
			q.transform = Transform3D(Basis.IDENTITY,pivot)
			q.motion = heading.x*shoulder
			var future := space.cast_motion(q)
			if future.size()!=2: continue
			q.transform.origin += q.motion*future[0]
			q.motion = heading.z*boom
			future = space.cast_motion(q)
			if future.size()!=2: continue
			predicted=minf(predicted,lerpf(boom,boom*future[0],1.0-a*0.82))
	if allowed < _cur_dist:
		_cur_dist = allowed                       # snap in: never show through walls
	else:
		_cur_dist = lerpf(_cur_dist, predicted, 1.0 - exp(-(42.0 if predicted < _cur_dist else pull_out_rate) * dt))
	_cam.global_transform = Transform3D(basis, shoulder_pt + back * _cur_dist)
	var model := _target.get_node_or_null("Model") as Node3D
	if model:
		model.visible = _cur_dist >= min_distance


func _can_move_lens(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, from: Vector3, to: Vector3) -> bool:
	q.transform = Transform3D(Basis.IDENTITY,from)
	q.motion = Vector3.ZERO
	if not space.intersect_shape(q,1).is_empty(): return false
	q.motion = to-from
	var sweep := space.cast_motion(q)
	if sweep.size()!=2 or sweep[0]<1.0: return false
	q.transform.origin = to
	q.motion = Vector3.ZERO
	return space.intersect_shape(q,1).is_empty()


func _checked_lens_path(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D,
		pivot: Vector3, right: Vector3, shoulder: float, back: Vector3, boom: float, dt: float) -> Vector2:
	q.transform = Transform3D(Basis.IDENTITY, pivot)
	q.motion = Vector3.ZERO
	if not space.intersect_shape(q, 1).is_empty():
		return Vector2(0.0, -1.0)
	q.motion = right * shoulder
	var sweep := space.cast_motion(q)
	if sweep.size() != 2:
		return Vector2(0.0, -1.0)
	var sh := shoulder * sweep[0]
	q.transform.origin = pivot + right * sh
	q.motion = Vector3.ZERO
	if not space.intersect_shape(q, 1).is_empty():
		return Vector2(0.0, -1.0)
	q.motion = back * boom
	sweep = space.cast_motion(q)
	if sweep.size() != 2:
		return Vector2(0.0, -1.0)
	var length := boom * sweep[0]
	# Check the camera sphere at the actual eased distance as well.
	var eased := length if length < _cur_dist else lerpf(_cur_dist, length, 1.0 - exp(-pull_out_rate * dt))
	q.transform.origin += back * eased
	q.motion = Vector3.ZERO
	if not space.intersect_shape(q, 1).is_empty():
		return Vector2(0.0, -1.0)
	return Vector2(sh, length)


func _can_raise_pivot(space: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D, low: Vector3, rise: float) -> bool:
	q.transform = Transform3D(Basis.IDENTITY, low)
	q.motion = Vector3.ZERO
	# cast_motion does not detect an overlap at the starting transform.
	if not space.intersect_shape(q, 1).is_empty():
		return false
	q.motion = Vector3.UP * rise
	var clearance := space.cast_motion(q)
	return clearance.size() == 2 and clearance[0] >= 1.0


func _advance_landing_dip(dt: float) -> void:
	var rate := sqrt(maxf(dip_stiffness, 0.0))
	var step := maxf(dt, 0.0)
	var j := (_dip_v + rate * _dip) * step
	var decay := exp(-rate * step)
	_dip = (_dip + j) * decay
	_dip_v = (_dip_v - rate * j) * decay
	var limited := clampf(_dip, -0.2, 0.2)
	if limited != _dip:
		_dip_v = 0.0
	_dip = limited
