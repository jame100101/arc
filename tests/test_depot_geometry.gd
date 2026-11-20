extends SceneTree
## Isolated physics rays against the real depot scene; progression is covered separately.

var fails := 0
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var stage := load("res://scenes/maps/depot_yard.tscn").instantiate() as Node3D
	root.add_child(stage)
	await _wait_physics()
	var state := stage.get_world_3d().direct_space_state
	var base := stage.get_node("Foundation")
	var base_view := base.get_child(0) as MeshInstance3D
	_expect(base is StaticBody3D and base_view.mesh is BoxMesh and base_view.mesh.size == Vector3(36,0.5,28), "foundation contract")
	var gate := stage.get_node("Gate") as StaticBody3D
	_expect(gate.position == Vector3(0,1.9,0) and gate.collision_layer == 1, "closed gate contract")
	var blocked := 0
	for i in range(-35,36):
		var x := 0.5 * float(i)
		if not _ray(state,Vector3(x,0.75,2.0),Vector3(x,0.75,-2.0)).is_empty():
			blocked += 1
	_expect(blocked == 71, "closed partition: %d/71 cross-yard probes blocked" % blocked)
	_expect(_ray(state,Vector3(0,0.75,2),Vector3(0,0.75,-2)).get("collider") == gate, "closed central lane hits actual gate")
	var allowed_rays := 0
	for x in [-3.0,0.0,4.0]:
		if _ray(state,Vector3(x,0.2,11.5),Vector3(x,0.2,12)).is_empty():
			allowed_rays += 1
	_expect(allowed_rays == 3,"spawn equipment area probes all clear")
	for name in ["PowerPoint","DispatchPoint"]:
		var p: Vector3 = stage.get_node(name).position
		for d in [1.25,1.5]:
			var eye := Vector3(p.x,1.35,p.z+d)
			_expect(_ray(state,eye,p).is_empty(),"%s LOS from south at %.2f m" % [name,d])
	gate.position.y += 3.7
	await _wait_physics()
	for h in [0.15,0.75,1.35,1.8,2.35,3.55]:
		_expect(_ray(state,Vector3(0,h,2.0),Vector3(0,h,-2.0)).is_empty(),"open center clear at y=%.2f" % h)
	_expect(_ray(state,Vector3(0,3.85,2),Vector3(0,3.85,-2)).get("collider") == gate,"raised gate collision follows mesh")
	_expect(_ray(state,Vector3(4,.75,2),Vector3(4,.75,-2)).get("collider") == stage.get_node("DividerEast"),"opening gate doesn't clear side partition")
	for d in [Vector3(0,0,20),Vector3(0,0,-20),Vector3(20,0,10),Vector3(-20,0,-10)]:
		_expect(not _ray(state,Vector3(0,1,10 if d.z>=0 else -10),d+Vector3.UP).is_empty(),"perimeter collides "+str(d))
	var p_exit: Vector3 = stage.get_node("ExitCenter").position
	_expect(p_exit == Vector3(0,0,-11) and _ray(state,p_exit+Vector3.UP,p_exit-Vector3.UP).get("collider") == base,"exit is at walkable foundation height")
	print("DEPOT_GEOMETRY_FINAL failures=%d" % fails)
	quit(fails)

func _ray(state: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,1))

func _wait_physics() -> void:
	for i in 4:
		await physics_frame
		await process_frame

func _expect(pass_check: bool, label: String) -> void:
	print(("PASS " if pass_check else "FAIL ") + label)
	if not pass_check: fails += 1
