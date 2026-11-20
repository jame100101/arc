extends StaticBody3D
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
## Stationary signal unit. Breaking line of sight cancels its visible charge.
## Uses the field combat authority for damage, blocking, and final settlement.
signal defeated

const MAX_HP := 190
const PULSE_RANGE := 6.4
const PULSE_CHARGE_SECONDS := 1.05
const PULSE_RECOVERY_SECONDS := 1.85
const PULSE_DAMAGE := 130
const PULSE_GUARD_FORCE := 48.0
const EMITTER_Y := 1.24
const PLAYER_CHEST_Y := 0.95
const CONTACT_MASK := 1 | 2 | 4 | 8
const IDLE_TINT := Color("55d6d2")
const WARN_TINT := Color("ffb03e")
const DISABLED_TINT := Color("343b3f")

var accepted_hits := 0
var landed_pulses := 0
var _health := MAX_HP
var _target: Node3D
var _combat: Node
var _lens: StandardMaterial3D
var _warning_ring: MeshInstance3D
var _warning_material: StandardMaterial3D
var _setup_done := false
var _charge := 0.0
var _recovery := 0.0
var _last_rifle := -1
var _last_melee := -1

func _ready() -> void:
	set_physics_process(_setup_done and not is_disabled())

func setup(target: Node3D, combat: Node) -> Error:
	if _setup_done or not is_instance_valid(target) or target == self:
		return ERR_INVALID_PARAMETER
	if not is_instance_valid(combat) or not combat.has_method("receive_attack"):
		return ERR_INVALID_PARAMETER
	_target = target
	_combat = combat
	_setup_done = true
	collision_layer = 8
	collision_mask = 0
	_build_body()
	_refresh_visual()
	set_physics_process(true)
	return OK

func is_disabled() -> bool:
	return _health <= 0

func receive_hit(amount: int, serial: int, point: Vector3, context: Dictionary = {}) -> bool:
	if not FirearmItem.supports(str(context.get("weapon",""))):
		return receive_melee_hit(amount, serial, point, context)
	if not _setup_done or is_disabled() or amount <= 0 or serial <= _last_rifle:
		return false
	_last_rifle = serial
	return _apply_hit(amount, point)

func receive_melee_hit(amount: int, serial: int, point: Vector3, _context: Dictionary = {}) -> bool:
	if not _setup_done or is_disabled() or amount <= 0 or serial <= _last_melee:
		return false
	_last_melee = serial
	return _apply_hit(amount, point)

func _apply_hit(amount: int, point: Vector3) -> bool:
	accepted_hits += 1
	if is_instance_valid(_combat) and _combat.has_method("impact") and point.is_finite():
		_combat.impact(point, WARN_TINT)
	_health = maxi(0, _health - amount)
	if is_disabled():
		_charge = 0.0
		_refresh_visual()
		set_physics_process(false)
		set_deferred("collision_layer", 0)
		defeated.emit()
	return true

func _physics_process(delta: float) -> void:
	_recovery = maxf(0.0, _recovery - delta)
	if _recovery > 0.0 or not _has_contact():
		_charge = 0.0
	else:
		_charge += delta
		if _charge >= PULSE_CHARGE_SECONDS:
			var result: Dictionary = _combat.receive_attack(PULSE_DAMAGE, global_position, PULSE_GUARD_FORCE)
			if int(result.get("damage", 0)) > 0 or bool(result.get("blocked", false)):
				landed_pulses += 1
				if _combat.has_method("impact"):
					_combat.impact(_target.global_position + Vector3.UP * PLAYER_CHEST_Y, WARN_TINT)
			_charge = 0.0
			_recovery = PULSE_RECOVERY_SECONDS
	_refresh_visual()

func _has_contact() -> bool:
	if not is_instance_valid(_target) or not _target.is_inside_tree() or not is_instance_valid(_combat):
		return false
	if _target.get("input_enabled") == false:
		return false
	var source := to_global(Vector3.UP * EMITTER_Y)
	var endpoint := _target.to_global(Vector3.UP * PLAYER_CHEST_Y)
	if source.distance_squared_to(endpoint) > PULSE_RANGE * PULSE_RANGE:
		return false
	var query := PhysicsRayQueryParameters3D.create(source, endpoint, CONTACT_MASK, [get_rid()])
	query.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == _target

func _refresh_visual() -> void:
	if is_disabled():
		_lens.emission_enabled = false
		_lens.albedo_color = DISABLED_TINT
		_warning_ring.hide()
		return
	var level := clampf(_charge / PULSE_CHARGE_SECONDS, 0.0, 1.0)
	var tint := IDLE_TINT.lerp(WARN_TINT, level)
	_lens.albedo_color = tint
	_lens.emission = tint
	_lens.emission_energy_multiplier = 1.0 + level * 2.0
	_warning_ring.visible = level > 0.0
	_warning_ring.scale = Vector3(1.0 + level * 1.2, 1.0, 1.0 + level * 1.2)
	_warning_material.emission_energy_multiplier = 1.0 + level * 1.8

func _build_body() -> void:
	var body_shape := CylinderShape3D.new()
	body_shape.radius = 0.43
	body_shape.height = 1.35
	var hitbox := CollisionShape3D.new()
	hitbox.position.y = 0.675
	hitbox.shape = body_shape
	add_child(hitbox)

	var casing := _material(Color("485960"), 0.60, 0.50)
	var supports := _material(Color("26383f"), 0.48, 0.67)
	_lens = _material(IDLE_TINT, 0.2, 0.35)
	_lens.emission_enabled = true
	_warning_material = _material(WARN_TINT, 0.0, 0.70)
	_warning_material.emission_enabled = true
	_warning_material.emission = WARN_TINT
	_cylinder(0.42, 0.31, 0.19, Vector3(0, 0.13, 0), supports)
	_cylinder(0.28, 0.37, 0.67, Vector3(0, 0.52, 0), casing)
	_cylinder(0.40, 0.33, 0.24, Vector3(0, 0.90, 0), supports)
	_cylinder(0.30, 0.30, 0.11, Vector3(0, 1.065, 0), _lens)
	_cylinder(0.16, 0.25, 0.19, Vector3(0, 1.215, 0), casing)
	for i in 3:
		var foot := Vector3(0.0, 0.055, 0.32).rotated(Vector3.UP, float(i) * TAU / 3.0)
		_cylinder(0.13, 0.13, 0.11, foot, supports)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.36
	ring.outer_radius = 0.40
	ring.rings = 16
	ring.ring_segments = 6
	_warning_ring = MeshInstance3D.new()
	_warning_ring.mesh = ring
	_warning_ring.material_override = _warning_material
	_warning_ring.position.y = 1.10
	add_child(_warning_ring)

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _cylinder(top: float, bottom: float, height: float, offset: Vector3, material: StandardMaterial3D) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = height
	cylinder.radial_segments = 8
	var visual := MeshInstance3D.new()
	visual.mesh = cylinder
	visual.material_override = material
	visual.position = offset
	add_child(visual)
