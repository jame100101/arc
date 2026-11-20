extends CharacterBody3D
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
## An unarmed patrol unit. It stops to broadcast, never chases or deals damage.
signal defeated
signal reinforcement_requested

const MAX_HP := 125
const WALK_SPEED := 1.35
const ALERT_RANGE := 5.2
const ALERT_SECONDS := 2.2
const SOLID_MASK := 1 | 2
const LOS_MASK := SOLID_MASK | 4 | 8
const SENSOR_Y := 1.05
const IDLE := Color("#63d9cf")
const WARNING := Color("#ffbc55")
const SPENT := Color("#806a56")
const DARK := Color("#394648")

var accepted_hits := 0
var alert_sent := false
var _health := MAX_HP
var _target: Node3D
var _combat: Node
var _patrol := PackedVector3Array()
var _next := 0
var _alert_elapsed := 0.0
var _last_rifle := -1
var _last_melee := -1
var _lamp: StandardMaterial3D
var _ring: MeshInstance3D

func setup(target: Node3D, points: PackedVector3Array, combat: Node) -> Error:
	if target == self or not is_instance_valid(target) or not is_instance_valid(combat):
		return ERR_INVALID_PARAMETER
	if not _patrol.is_empty() or points.size() < 2 or not combat.has_method("impact"):
		return ERR_INVALID_PARAMETER
	for point in points:
		if not point.is_finite(): return ERR_INVALID_DATA
	_target = target
	_combat = combat
	_patrol = points.duplicate()
	collision_layer = 8
	collision_mask = SOLID_MASK
	floor_snap_length = 0.20
	_build_body()
	return OK

func alert_progress() -> float:
	return clampf(_alert_elapsed / ALERT_SECONDS, 0.0, 1.0)

func is_disabled() -> bool:
	return _health <= 0

func receive_hit(amount: int, serial: int, point: Vector3, context: Dictionary = {}) -> bool:
	if not FirearmItem.supports(str(context.get("weapon",""))):
		return receive_melee_hit(amount, serial, point, context)
	if _patrol.is_empty() or is_disabled() or amount <= 0 or serial <= _last_rifle: return false
	_last_rifle = serial
	return _accept_hit(amount, point)

func receive_melee_hit(amount: int, serial: int, point: Vector3, _context: Dictionary = {}) -> bool:
	if _patrol.is_empty() or is_disabled() or amount <= 0 or serial <= _last_melee: return false
	_last_melee = serial
	return _accept_hit(amount, point)

func _accept_hit(amount: int, point: Vector3) -> bool:
	accepted_hits += 1
	_alert_elapsed = 0.0
	_health = maxi(0, _health - amount)
	if is_instance_valid(_combat) and point.is_finite():
		_combat.impact(point, WARNING)
	_refresh_visual()
	if is_disabled():
		velocity = Vector3.ZERO
		set_physics_process(false)
		set_deferred("collision_layer", 0)
		set_deferred("collision_mask", 0)
		defeated.emit()
	return true

func _physics_process(delta: float) -> void:
	if _patrol.is_empty() or is_disabled(): return
	var advance := Vector3.ZERO
	if not alert_sent and _has_contact():
		_alert_elapsed += delta
		if _alert_elapsed >= ALERT_SECONDS:
			# Consume the attempt before the synchronous signal can trigger any callback.
			_alert_elapsed = 0.0
			alert_sent = true
			reinforcement_requested.emit()
	else:
		_alert_elapsed = 0.0
		var offset := _patrol[_next] - global_position
		offset.y = 0.0
		if offset.length_squared() <= 0.18 * 0.18:
			_next = (_next + 1) % _patrol.size()
		else:
			var desired := offset.normalized()
			var next_point := global_position + desired * 0.25
			var floor := _ray(next_point + Vector3.UP * 0.28, next_point - Vector3.UP * 0.55, SOLID_MASK)
			if not floor.is_empty() and (floor.normal as Vector3).dot(Vector3.UP) >= cos(floor_max_angle):
				advance = desired * WALK_SPEED
				var yaw := atan2(-desired.x, -desired.z)
				rotation.y = rotate_toward(rotation.y, yaw, delta * 4.0)
	velocity.x = advance.x
	velocity.z = advance.z
	velocity.y = minf(velocity.y, 0.0) if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()
	_refresh_visual()

func _has_contact() -> bool:
	if not is_instance_valid(_target) or not _target.is_inside_tree() or _target.get("input_enabled") == false: return false
	var source := global_position + Vector3.UP * SENSOR_Y
	var chest := _target.global_position + Vector3.UP * 0.95
	if source.distance_squared_to(chest) > ALERT_RANGE * ALERT_RANGE: return false
	return _ray(source, chest, LOS_MASK).get("collider") == _target

func _ray(origin: Vector3, endpoint: Vector3, mask: int) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(origin, endpoint, mask, [get_rid()])
	query.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(query)

func _refresh_visual() -> void:
	var progress := alert_progress()
	_lamp.albedo_color = DARK if is_disabled() else SPENT if alert_sent else IDLE.lerp(WARNING, progress)
	_lamp.emission = _lamp.albedo_color
	_lamp.emission_enabled = not is_disabled()
	_lamp.emission_energy_multiplier = 0.55 if alert_sent else 1.0 + progress * 2.2
	_ring.visible = progress > 0.0 and not is_disabled() and not alert_sent
	_ring.scale = Vector3(1.0 + progress * 1.3, 1.0, 1.0 + progress * 1.3)

func _build_body() -> void:
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.29
	capsule.radius = 0.38
	var hitbox := CollisionShape3D.new()
	hitbox.position.y = 0.645
	hitbox.shape = capsule
	add_child(hitbox)

	var paint := _material(Color("#6b7275"))
	var rubber := _material(Color("#292f32"))
	_lamp = _material(IDLE)
	_lamp.emission_enabled = true
	# Wheel pods and a slender vertical scanner read differently from both
	# the humanoid recon and the stationary octagonal jammer.
	for side in [-1.0, 1.0]:
		_box(Vector3(0.19, 0.24, 0.60), Vector3(side * 0.22, 0.13, 0), rubber)
	_box(Vector3(0.51, 0.35, 0.53), Vector3(0, 0.36, 0), paint)
	_box(Vector3(0.12, 0.55, 0.13), Vector3(0, 0.76, 0), rubber)
	_box(Vector3(0.30, 0.15, 0.15), Vector3(0, 1.07, -0.04), _lamp)
	var band := TorusMesh.new()
	band.inner_radius = 0.24
	band.outer_radius = 0.28
	band.rings = 14
	band.ring_segments = 6
	var warning := _material(WARNING)
	warning.emission_enabled = true
	warning.emission = WARNING
	_ring = MeshInstance3D.new()
	_ring.position.y = 1.12
	_ring.mesh = band
	_ring.material_override = warning
	add_child(_ring)
	_refresh_visual()

func _material(tint: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.40
	mat.roughness = 0.57
	return mat

func _box(size: Vector3, at: Vector3, mat: StandardMaterial3D) -> void:
	var body := BoxMesh.new()
	body.size = size
	var visible_part := MeshInstance3D.new()
	visible_part.mesh = body
	visible_part.material_override = mat
	visible_part.position = at
	add_child(visible_part)
