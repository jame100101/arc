extends "res://scripts/enemies/recon_actor.gd"
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
## Optional local encounter, away from the supply/extraction route.
const GUARD_HP := 160.0
const PULSE_DAMAGE := 95
const PULSE_RANGE := 4.2
const PULSE_WARNING := 0.72
const PULSE_RECOVERY := 1.50
const ZONE_CENTER := Vector2(28.0, 23.5)
const ZONE_RADIUS := 5.1

var _field_combat: Node
var _strike_timer := 0.0
var _recover := 0.0
var _winding := false
var _body_visual: Node3D
var _lens: StandardMaterial3D
var _last_rifle := -1
var _last_melee := -1
var accepted_hits := 0
var landed_pulses := 0

func setup(target: Node3D, points: PackedVector3Array, field_combat: Node) -> Error:
	if not is_instance_valid(field_combat) or not field_combat.has_method("receive_attack"):
		return ERR_INVALID_PARAMETER
	var error := configure(target, points)
	if error != OK: return error
	_field_combat = field_combat
	_health = GUARD_HP
	_make_body()
	state_changed.connect(func(_old: int, state: int):
		if state == Brain.State.DEAD: _fall_dark())
	return OK

func _can_see(candidate: Vector3) -> bool:
	# Both sides must be in the local encounter's playable area.
	return _inside(candidate) and _inside(global_position) and super._can_see(candidate)

func receive_hit(amount: int, serial: int, point: Vector3, context: Dictionary = {}) -> bool:
	if FirearmItem.supports(str(context.get("weapon",""))):
		if amount <= 0 or _health <= 0 or serial <= _last_rifle: return false
		_last_rifle = serial
		return _accept_hit(amount, point)
	return receive_melee_hit(amount, serial, point, context)

func receive_melee_hit(amount: int, serial: int, point: Vector3, _context: Dictionary) -> bool:
	if amount <= 0 or _health <= 0 or serial <= _last_melee: return false
	_last_melee = serial
	return _accept_hit(amount, point)

func _accept_hit(amount: int, point: Vector3) -> bool:
	accepted_hits += 1
	_field_combat.impact(point, Color("e4af66"))
	apply_abstract_damage(float(amount))
	return true

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _health <= 0.0 or not is_instance_valid(_lens): return
	var can_strike := current_state() == Brain.State.FOLLOW and _has_strike_contact()
	_recover = maxf(0.0, _recover - delta)
	if not can_strike:
		_winding = false
		_strike_timer = 0.0
	elif _recover <= 0.0:
		if not _winding:
			_winding = true
			_strike_timer = 0.0
		_strike_timer += delta
		if _strike_timer >= PULSE_WARNING:
			var result: Dictionary = _field_combat.receive_attack(PULSE_DAMAGE, global_position, 36.0)
			if int(result.get("damage", 0)) > 0 or bool(result.get("blocked", false)):
				landed_pulses += 1
				_field_combat.impact(_target.global_position + Vector3.UP, Color("ff9a56"))
			_recover = PULSE_RECOVERY
			_winding = false
			_strike_timer = 0.0
	_lens.albedo_color = Color("ff702a") if _winding else Color("b8dcd1")
	_lens.emission = Color("ff501a") if _winding else Color("3f7060")
	_lens.emission_energy_multiplier = 2.4 if _winding else 0.7

func _has_strike_contact() -> bool:
	if not is_instance_valid(_target) or not _target.input_enabled or not _inside(_target.global_position):
		return false
	if not is_instance_valid(_field_combat) or global_position.distance_to(_target.global_position) > PULSE_RANGE:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.10,
		_target.global_position + Vector3.UP * 0.95, 1 | 2 | 4, [get_rid()])
	query.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") == _target

func _inside(point: Vector3) -> bool:
	return Vector2(point.x, point.z).distance_to(ZONE_CENTER) <= ZONE_RADIUS

func _make_body() -> void:
	var hitbox := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.46
	shape.height = 1.65
	hitbox.shape = shape
	hitbox.position.y = 0.83
	add_child(hitbox)
	_body_visual = Node3D.new()
	add_child(_body_visual)
	_make_visual()

func _make_visual() -> void:
	var shell := _material(Color("5b6659"), 0.48, 0.61)
	var dark := _material(Color("272f2b"), 0.24, 0.74)
	_lens = _material(Color("b8dcd1"), 0.1, 0.28)
	_lens.emission_enabled = true
	_box(Vector3(0.67, 0.71, 0.52), Vector3(0, 0.88, 0), shell)
	_box(Vector3(0.53, 0.25, 0.46), Vector3(0, 1.34, 0), dark)
	_box(Vector3(0.36, 0.09, 0.03), Vector3(0, 1.36, -0.24), _lens)
	for side in [-1.0, 1.0]:
		_box(Vector3(0.17, 0.48, 0.40), Vector3(side * 0.36, 0.77, 0), dark)
		_box(Vector3(0.20, 0.46, 0.30), Vector3(side * 0.19, 0.39, 0), shell)
		_box(Vector3(0.23, 0.13, 0.42), Vector3(side * 0.19, 0.10, -0.04), dark)

func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = rough
	return mat

func _box(size: Vector3, offset: Vector3, mat: StandardMaterial3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = offset
	_body_visual.add_child(instance)

func _fall_dark() -> void:
	_lens.emission_enabled = false
	_lens.albedo_color = Color("423b33")
	_body_visual.rotation.x = -1.25
	_body_visual.position = Vector3(0, 0.25, 0.72)
