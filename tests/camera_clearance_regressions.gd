extends SceneTree
## Regression tests for the existing CameraRig, no replacement camera or model.
var results: Array[Dictionary] = []
var world: Node3D
var pc: PlayerController
var rig: CameraRig
var box: RigidBody3D
var roof: StaticBody3D
var hz := 60

func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--hz="):
			hz = int(argument.trim_prefix("--hz="))
	Engine.physics_ticks_per_second = hz
	call_deferred("run")

func tick(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func body(label: String, pos: Vector3, size: Vector3, dynamic: bool, layer: int) -> CollisionObject3D:
	var b: CollisionObject3D = RigidBody3D.new() if dynamic else StaticBody3D.new()
	b.name = label
	b.collision_layer = layer
	b.collision_mask = 7
	world.add_child(b)
	b.global_position = pos
	if dynamic: b.freeze = true
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	return b

func camera_hits() -> int:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 0.075
	q.shape = s
	q.transform = rig.get_camera().global_transform
	q.collision_mask = 3
	q.exclude = [pc.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_shape(q).size()

func check(name: String, passed: bool, metrics: Dictionary) -> void:
	results.append({"test":name,"passed":passed,"metrics":metrics})
	print(("PASS " if passed else "FAIL ") + name + " " + JSON.stringify(metrics))

func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://artifacts/verification")
	world = Node3D.new()
	root.add_child(world)
	body("Ground", Vector3(0,-0.5,0), Vector3(20,1,20), false, 1)
	pc = load("res://scenes/player.tscn").instantiate()
	world.add_child(pc)
	pc.input_enabled = false
	rig = pc.get_node("CameraRig")
	await tick(5)
	pc.teleport(Vector3(0,0.01,0),0)
	rig.pitch = 0
	await tick(10)
	box = body("CameraProp", Vector3(0.55,1.5,3.6), Vector3(1.4,3,1.4), true, 2)
	await tick(20)
	var hits := camera_hits()
	check("camera_blocks_dynamic_prop_layer", hits == 0 and rig._cur_dist <= 2.70, {"camera_hits":hits,"boom":rig._cur_dist,"mask":rig.collision_mask})
	box.queue_free()
	await tick(90)
	check("camera_recovers_after_prop_removed", absf(rig._cur_dist-rig.distance)<0.04,{"boom":rig._cur_dist})
	# Reproduce the first frame of a slide entering a low-ceiling tunnel:
	# collider is already low while the smoothed camera pivot is still standing.
	pc.set_physics_process(false)
	pc.position = Vector3(0,0.01,0)
	pc._set_collider_height(pc.low_height)
	pc.state = PlayerController.State.SLIDE
	roof = body("LowCeiling",Vector3(0,1.55,0),Vector3(12,0.4,12),false,1)
	await tick(2)
	rig._height = rig.height_stand
	rig._fy = pc.position.y
	rig._initialized = true
	rig.pitch = 0
	rig.update_rig(1.0/float(hz))
	var immediate_hits := camera_hits()
	check("low_posture_pivot_clears_ceiling_immediately", immediate_hits == 0 and rig.global_position.y+rig.collision_radius<1.35,{"camera_hits":immediate_hits,"pivot_top":rig.global_position.y+rig.collision_radius,"ceiling_bottom":1.35})
	var file := FileAccess.open("res://artifacts/verification/camera_final_%d.json" % hz,FileAccess.WRITE)
	var failed := 0
	for r in results:
		if not r.passed: failed += 1
	file.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"physics_hz":hz,"passed":results.size()-failed,"failed":failed,"checks":results},"\t"))
	quit(1 if failed else 0)
