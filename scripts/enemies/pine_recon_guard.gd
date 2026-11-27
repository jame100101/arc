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
var _visual_clips: AnimationPlayer
var _ground_sample: Callable
var _shell: Node3D
const CONTACT_CELL := 0.15
const CONTACT_CLEARANCE := 0.018
var _last_rifle := -1
var _last_melee := -1
var accepted_hits := 0
var landed_pulses := 0

func setup(target: Node3D, points: PackedVector3Array, field_combat: Node,
		ground_sample: Callable = Callable()) -> Error:
	if not is_instance_valid(field_combat) or not field_combat.has_method("receive_attack"):
		return ERR_INVALID_PARAMETER
	var error := configure(target, points)
	if error != OK: return error
	_field_combat = field_combat
	_ground_sample = ground_sample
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
	_update_visual_motion()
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
	if _ground_sample.is_valid() and _try_recon_shell():
		return
	_make_block_fallback()

func _try_recon_shell() -> bool:
	var rig := preload("res://assets/characters/ubc_male/ubc_male.scn").instantiate() as Node3D
	rig.name = "ReconPresentationRig"
	rig.rotation.y = PI
	# The source shell is 1.845 m; keep the head near the original 1.65 m capsule.
	rig.scale = Vector3.ONE * 0.89
	_body_visual.add_child(rig)
	var skeleton := rig.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		rig.free()
		return false
	var shell := preload("res://scripts/player/endoskeleton_shell.gd").new()
	rig.add_child(shell)
	shell.setup(skeleton)
	var head := shell.find_child("Shell_Head", true, false) as MeshInstance3D
	if head == null:
		rig.free()
		return false
	# The shell already makes each StandardMaterial override instance-local.
	# A subdued slate finish distinguishes Recon from the selectable player shell.
	for part in shell.parts:
		var piece := part.node as MeshInstance3D
		for surface in piece.mesh.get_surface_count():
			var finish := piece.get_surface_override_material(surface) as StandardMaterial3D
			if finish != null:
				finish.albedo_color *= Color(0.65, 0.75, 0.73, 1.0)

	_lens = _material(Color("b8dcd1"), 0.1, 0.28)
	_lens.emission_enabled = true
	var visor := MeshInstance3D.new()
	visor.name = "ReconFaceLight"
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.016
	mesh.height = 0.132
	visor.mesh = mesh
	visor.material_override = _lens
	head.add_child(visor)
	var cue := _body_visual.global_transform * Transform3D(
		Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 1.72, -0.112) * 0.89)
	visor.global_transform = cue

	_shell = shell
	_visual_clips = AnimationPlayer.new()
	rig.add_child(_visual_clips)
	_visual_clips.add_animation_library("", preload("res://assets/animations/ual_clips.res"))
	_visual_clips.play("idle")
	return true

func _update_visual_motion() -> void:
	if not is_instance_valid(_visual_clips): return
	var speed := Vector2(velocity.x, velocity.z).length()
	var clip := "idle" if speed < 0.15 else "walk"
	if _visual_clips.current_animation != clip:
		_visual_clips.play(clip, 0.12)
	_visual_clips.speed_scale = 1.0 if clip == "idle" else clampf(speed / WALK_SPEED, 0.7, 1.55)

func _make_block_fallback() -> void:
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
	if is_instance_valid(_visual_clips):
		_visual_clips.pause()
	_lens.emission_enabled = false
	_lens.albedo_color = Color("423b33")
	_body_visual.rotation.x = -1.25
	_body_visual.position = Vector3(0, 0.25, 0.72)
	if is_instance_valid(_shell) and _ground_sample.is_valid():
		_ground_defeated_shell()

func _ground_defeated_shell() -> void:
	# A one-time visual offset. Retain the lowest real rigid-shell vertex in
	# each small X/Z cell and query the map's terrain-only sampler at that X/Z.
	# The actor root, capsule and interaction queries do not move.
	var lowest: Dictionary = {}
	var origin := _body_visual.global_position
	for part in _shell.parts:
		var node := part.node as MeshInstance3D
		for i in node.mesh.get_surface_count():
			var vertices: PackedVector3Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			var xf := node.global_transform
			for v in vertices:
				var world := xf * v
				var key := Vector2i(floori((world.x-origin.x)/CONTACT_CELL), floori((world.z-origin.z)/CONTACT_CELL))
				if not lowest.has(key) or world.y < lowest[key].y:
					lowest[key] = world
	var correction := -INF
	for world: Vector3 in lowest.values():
		var result: Dictionary = _ground_sample.call(world)
		if not result.is_empty():
			correction = maxf(correction, result.position.y + CONTACT_CLEARANCE - world.y)
	if is_finite(correction):
		_body_visual.global_position += Vector3.UP * clampf(correction, -0.32, 0.18)

