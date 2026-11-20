extends CharacterBody3D
## Subsystem adapter only. Supply a capsule, appearance and vetted patrol route.
signal state_changed(previous: int, current: int)
signal alerted
signal defeated

const Brain = preload("res://scripts/enemies/recon_brain.gd")
const SOLID_MASK := 1 | 2
const RECON_LAYER := 8
const EYE_HEIGHT := 1.10
const TARGET_HEIGHT := 0.90
const VIEW_RANGE := 13.0
const VIEW_DOT := 0.50
const MAX_HEALTH := 20.0
const WALK_SPEED := 1.65
const FOLLOW_SPEED := 2.50
const TURN_SPEED := 2.60
const GRAVITY := 9.8

var _brain: RefCounted = Brain.new()
var _target: Node3D
var _health := MAX_HEALTH
var _heading := Vector3.FORWARD
var _configured := false
var _scan_sign := 1.0
var _scan_angle := 0.0
var _scan_center := Vector3.FORWARD

func configure(target: Node3D, points: PackedVector3Array) -> Error:
	if not is_instance_valid(target) or target == self or points.is_empty() or _configured:
		return ERR_INVALID_PARAMETER
	for point in points:
		if not point.is_finite():
			return ERR_INVALID_DATA
	_target = target
	_brain.configure(points)
	collision_layer = RECON_LAYER
	collision_mask = SOLID_MASK
	floor_snap_length = 0.20
	var aim := -global_basis.z
	_heading = Vector3(aim.x, 0.0, aim.z).normalized()
	if _heading.is_zero_approx():
		_heading = Vector3.FORWARD
	_configured = true
	return OK

func current_state() -> int:
	return _brain.state

func apply_abstract_damage(amount: float) -> void:
	if not _configured or not is_finite(amount) or amount <= 0.0 or _health <= 0.0:
		return
	_health = maxf(0.0, _health - amount)
	if _health > 0.0:
		return
	var previous: int = _brain.state
	_brain.defeat()
	set_physics_process(false)
	velocity = Vector3.ZERO
	# Deferred mutation is safe if damage was emitted from a physics callback.
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	state_changed.emit(previous, _brain.state)
	defeated.emit()

func _physics_process(delta: float) -> void:
	if not _configured:
		return
	var observed := Vector3.ZERO
	var visible := false
	if is_instance_valid(_target) and not _target.is_queued_for_deletion():
		var candidate := _target.global_position
		visible = _can_see(candidate)
		if visible:
			observed = candidate
	var previous: int = _brain.state
	_brain.update(delta, global_position, visible, observed)
	if previous != _brain.state:
		if _brain.state == Brain.State.SEARCH:
			_scan_center = _heading
			_scan_angle = 0.0
			_scan_sign = 1.0
		state_changed.emit(previous, _brain.state)
		if _brain.state == Brain.State.ALERT:
			alerted.emit()
		if _brain.state == Brain.State.DEAD:
			return
	var desired := Vector3.ZERO
	if _brain.has_destination:
		var point: Vector3 = _brain.destination
		desired = _flat(point - global_position).normalized()
		_turn_toward(desired, delta)
	elif visible:
		_turn_toward(_flat(observed - global_position).normalized(), delta)
	elif _brain.state == Brain.State.SEARCH:
		_scan_angle += _scan_sign * TURN_SPEED * delta
		if absf(_scan_angle) >= 0.9:
			_scan_angle = clampf(_scan_angle, -0.9, 0.9)
			_scan_sign *= -1.0
		_turn_toward(_scan_center.rotated(Vector3.UP, _scan_angle), delta)
	var speed := FOLLOW_SPEED if _brain.state == Brain.State.FOLLOW else WALK_SPEED
	# Do not take a step into missing ground. Movement is swept by Godot; this
	# is not pathfinding and cannot route around trees, cliffs or closed props.
	if desired.dot(_heading) >= 0.80 and _walkable_below(global_position + desired * maxf(0.32, speed * delta)):
		velocity.x = desired.x * speed
		velocity.z = desired.z * speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = minf(velocity.y, 0.0) if is_on_floor() else velocity.y - GRAVITY * delta
	move_and_slide()

func _can_see(candidate: Vector3) -> bool:
	var offset := candidate - global_position
	if not offset.is_finite() or offset.length_squared() > VIEW_RANGE * VIEW_RANGE:
		return false
	var flat := _flat(offset)
	if not flat.is_zero_approx() and flat.normalized().dot(_heading) < VIEW_DOT:
		return false
	var hit := _ground_or_prop_ray(global_position + Vector3.UP * EYE_HEIGHT, candidate + Vector3.UP * TARGET_HEIGHT)
	return hit.is_empty()

func _walkable_below(point: Vector3) -> bool:
	var hit := _ground_or_prop_ray(point + Vector3.UP * 0.28, point + Vector3.DOWN * 0.55)
	return not hit.is_empty() and (hit.normal as Vector3).dot(Vector3.UP) >= cos(floor_max_angle)

func _ground_or_prop_ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, SOLID_MASK, [get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)

func _turn_toward(desired: Vector3, delta: float) -> void:
	if desired.is_zero_approx():
		return
	var current := atan2(-_heading.x, -_heading.z)
	var wanted := atan2(-desired.x, -desired.z)
	var turn := clampf(angle_difference(current, wanted), -TURN_SPEED * delta, TURN_SPEED * delta)
	_heading = Vector3.FORWARD.rotated(Vector3.UP, current + turn)
	global_rotation.y = current + turn

func _flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0.0, value.z)
