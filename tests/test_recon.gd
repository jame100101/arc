extends SceneTree
const Brain = preload("res://scripts/enemies/recon_brain.gd")
const Actor = preload("res://scripts/enemies/recon_actor.gd")
const S = Brain.State
var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_brain()
	await _test_physics()
	print("ARC_RECON_SUMMARY %d PASS %d FAIL" % [passed, failed])
	quit(int(failed != 0))

func _test_brain() -> void:
	var b := Brain.new()
	b.configure(PackedVector3Array([Vector3.ZERO, Vector3(0,0,-2)]))
	b.update(0.1, Vector3.ZERO, false, Vector3.ZERO)
	check(b.state == S.PATROL and b.waypoint_index == 1 and b.has_destination, "patrol selects next configured waypoint")
	var seen := Vector3(0, 0, -4)
	for i in 5: b.update(0.1, Vector3.ZERO, true, seen)
	check(b.state == S.SUSPICIOUS, "brief contact only creates suspicion")
	for i in 5: b.update(0.1, Vector3.ZERO, false, Vector3(49,0,-2))
	check(b.state == S.RETURN and b.last_seen == seen, "brief blocked sight decays and does not leak position")
	for i in 7: b.update(0.1, Vector3.ZERO, true, seen)
	check(b.state == S.ALERT, "sustained sight alerts")
	for i in 4: b.update(0.1, Vector3.ZERO, true, seen)
	check(b.state == S.FOLLOW, "alert pause leads to follow")
	for i in 6: b.update(0.1, Vector3.ZERO, false, Vector3(49,0,-2))
	check(b.state == S.SEARCH and b.destination == seen, "loss searches last visible location")
	b.update(0.1, Vector3.ZERO, true, seen)
	check(b.state == S.FOLLOW, "search reacquires")
	for i in 38: b.update(0.1, Vector3.ZERO, false, Vector3.ZERO)
	check(b.state == S.RETURN, "search times out and returns")
	b.update(0.1, Vector3(0,0,-2), false, Vector3.ZERO)
	check(b.state == S.PATROL, "rejoin resumes waypoint patrol")
	b.defeat()
	b.update(1.0, Vector3.ZERO, true, seen)
	check(b.state == S.DEAD and not b.has_destination, "defeat is terminal")

func _test_physics() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var actor := Actor.new()
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.22
	shape.height = 1.3
	capsule.shape = shape
	capsule.position.y = 0.65
	actor.add_child(capsule)
	actor.position.y = 0.04
	world.add_child(actor)
	var target := CharacterBody3D.new()
	target.collision_layer = 4
	target.position = Vector3(0, 0, -5)
	world.add_child(target)
	var floor := _box(world, Vector3(0,-0.1,-3), Vector3(9,0.2,12), 257)
	var wall := _box(world, Vector3(0,1.3,-2), Vector3(3,2.6,0.3), 2)
	var alerts := [0]
	var deaths := [0]
	actor.alerted.connect(func(): alerts[0] += 1)
	actor.defeated.connect(func(): deaths[0] += 1)
	check(actor.configure(target, PackedVector3Array([Vector3.ZERO, Vector3(0,0,-3)])) == OK, "actor binds real fixture successfully")
	await frames(105)
	check(actor.current_state() == S.PATROL and alerts[0] == 0, "real prop ray blocks all suspicion")
	check(actor.global_position.z > -1.85 and actor.global_position.z < -1.35, "capsule slides to obstruction without traversing it")
	check(absf(actor.global_position.y) < 0.04 and actor.is_on_floor(), "real layer-257 floor supports actor")
	wall.queue_free()
	await frames(88)
	check(alerts[0] == 1 and actor.current_state() == S.FOLLOW and actor.global_position.z < -2.4, "clear LOS reveals target, alerts once and moves with collision")
	var seen_z := actor.global_position.z
	wall = _box(world, Vector3(0,1.3,-4.2), Vector3(3,2.6,0.24), 2)
	await frames(50)
	check(actor.current_state() == S.SEARCH and actor.global_position.z > -4.25, "real re-occlusion enters search without pursuing through a wall")
	check(actor.global_position.z <= seen_z + 0.10, "search stops or approaches remembered location")
	await frames(190)
	check(actor.current_state() in [S.RETURN,S.PATROL], "bounded search stops and returns")
	target.queue_free()
	await frames(12)
	check(actor.current_state() in [S.RETURN,S.PATROL], "removed target cannot trigger another alert")
	actor.apply_abstract_damage(5.0)
	check(actor.current_state() != S.DEAD, "nonlethal abstract damage keeps state")
	actor.apply_abstract_damage(15.0)
	actor.apply_abstract_damage(20.0)
	var stopped := actor.global_position
	await frames(6)
	check(actor.current_state() == S.DEAD and deaths[0] == 1 and actor.global_position.is_equal_approx(stopped), "fatal abstract damage stops movement and emits defeated once")
	check(actor.collision_layer == 0 and actor.collision_mask == 0 and is_instance_valid(floor), "deferred death clears only actor collision")
	world.queue_free()
	await process_frame

func _box(world: Node3D, center: Vector3, extent: Vector3, layer: int) -> StaticBody3D:
	var collider := StaticBody3D.new()
	collider.collision_layer = layer
	var shape := BoxShape3D.new()
	shape.size = extent
	var child := CollisionShape3D.new()
	child.shape = shape
	collider.add_child(child)
	collider.position = center
	world.add_child(collider)
	return collider

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(value: bool, label: String) -> void:
	if value: passed += 1
	else: failed += 1
	print(("PASS " if value else "FAIL ") + label)
