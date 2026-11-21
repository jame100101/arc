extends "res://tests/test_ridge_signal_input.gd"

var visual_meshes := {}
var stable := {}
var raw_props := {}
var probe_json := ""

func run() -> void:
	if mode != "art-visual":
		await super.run()
		return
	root.size = VIEW
	if not check(not visual_dir.is_empty() and DisplayServer.get_name() != "headless"
		and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
		"art mode requires active native renderer and directory"): finish(); return
	RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	await _deploy_signal()
	finish()

func _deploy_signal(select_pulse := false) -> bool:
	if not await super._deploy_signal(select_pulse): return false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-json="): probe_json = arg.substr(13)
	_check_map()
	if not visual_dir.is_empty() and failures.is_empty():
		var original: Camera3D = root.get_camera_3d()
		var camera := Camera3D.new()
		camera.fov = 54.0
		mission.add_child(camera)
		camera.position = Vector3(5.1,1.63,.34)
		camera.look_at(Vector3(3.55,.77,-2.45))
		camera.make_current()
		if await _capture("00-ridge-relay-prop.png"):
			camera.position = Vector3(-3.88,1.72,11.6)
			camera.look_at(Vector3(-7.9,1.52,7.8))
			await _capture("00-ridge-shed-prop.png")
		original.make_current()
		camera.queue_free()
	return check(failures.is_empty(), "focused visual geometry and world contracts")

func _walk(n: Node, colliders: Dictionary) -> void:
	var rel: String = str(mission.get_path_to(n))
	if n is CollisionObject3D and n is StaticBody3D:
		colliders[rel] = [n.collision_layer, n.collision_mask, str(n.global_transform)]
	if n is CollisionShape3D and n.get_parent() is StaticBody3D:
		var shape := n.shape as Shape3D
		var size := str(shape.size) if shape is BoxShape3D else ""
		colliders[rel] = [str(n.transform), n.disabled, shape.get_class() if shape != null else "empty", size]
	if n is MeshInstance3D and (rel.begins_with("ServiceShed/") or rel.begins_with("RelayBeacon/")):
		var b := n.get_aabb() as AABB
		var m := n.get_active_material(0) as Material
		var a := n.global_transform * b as AABB
		if not check(b.has_volume() and b.position.is_finite() and b.end.is_finite() and m != null,
			"mesh and material bounds valid: " + rel): return
		visual_meshes[rel] = [str(n.transform),str(a.position),str(a.end), str(m.albedo_color) if m is BaseMaterial3D else m.get_class()]
		raw_props[rel] = a
	for child in n.get_children(): _walk(child,colliders)

func _physics_hit(start: Vector3, end: Vector3) -> Array:
	var query := PhysicsRayQueryParameters3D.create(start,end,1)
	var space: PhysicsDirectSpaceState3D = mission.get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	return [] if hit.is_empty() else [str(mission.get_path_to(hit.collider)),str(hit.position.snapped(Vector3.ONE*0.001))]

func _check_map() -> void:
	var colliders := {}
	_walk(mission,colliders)
	var rays := [
		_physics_hit(Vector3(3.55,.66,.50), Vector3(3.55,.66,-4.0)),
		_physics_hit(Vector3(-11.4,1.55,12),Vector3(-11.4,1.55,7)),
		_physics_hit(Vector3(9,1.05,7),Vector3(10.6,.95,2.3)),
		_physics_hit(Vector3(0,.85,10),Vector3(0,.85,-13)),
	]
	var map_floors: Array[Node3D] = mission.minimap_floor_bodies()
	var marks := []
	for mark: Dictionary in mission.minimap_markers():
		marks.append([mark.get("id"),mark.get("kind"),str(mark.get("world")),mark.get("active")])
	stable = {"colliders":colliders, "rays":rays, "map_floor_paths":map_floors.map(func(n): return str(mission.get_path_to(n))),
		"initial_marks":marks, "interaction":mission.get_ui_state().get("interaction_id")}
	check(not rays[0].is_empty() and rays[0][0] == "RelayBeacon/Unit", "existing relay unit collision survives")
	check(not rays[1].is_empty() and rays[1][0] == "ServiceShed", "existing service shed collision survives")
	check(not rays[2].is_empty() and str(rays[2][0]).begins_with("Cover2"), "authored Cover2 still interrupts the established line of sight")
	check(rays[3].is_empty(), "unchanged center route unobstructed at standing chest height")
	check(stable.map_floor_paths == ["RockBench"] and marks.size() == 1 and marks[0][0] == "ridge_jammer",
		"minimap still uses real RockBench and authored initial jammer")
	for path: String in raw_props:
		var b: AABB = raw_props[path]
		if path.begins_with("ServiceShed/") and path != "ServiceShed/Model":
			var envelope := AABB(Vector3(-15.2,-0.05,4.9),Vector3(7.6,3.50,5.75))
			check(envelope.encloses(b), "shed detail stays inside existing footprint envelope: "+path)
		if path.begins_with("RelayBeacon/Unit/") and path != "RelayBeacon/Unit/Model":
			var envelope := AABB(Vector3(3.0,-.01,-2.8),Vector3(1.1,1.53,.74))
			check(envelope.encloses(b),"relay detail remains in near-prop envelope: "+path)
	if not probe_json.is_empty():
		var file := FileAccess.open(probe_json, FileAccess.WRITE)
		if file != null: file.store_string(JSON.stringify({"stable":stable,"geometry":visual_meshes},"  ",true))
