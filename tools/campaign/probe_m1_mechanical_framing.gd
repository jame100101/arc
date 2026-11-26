extends "res://tools/campaign/capture_m1_mechanical_route.gd"
## Geometry only: projects the rigid shell's foot bounds and triangle vertices.
## Inside bounds may still be occluded by body, ground, weapons or foreground.
class Observer extends Node:
	var sample: Callable
	func _process(_dt: float) -> void:
		sample.call()

var observer: Observer
var remaining := 0
var segment := ""
var results := {}
var feet: Array[MeshInstance3D] = []
var vertices: Array[PackedVector3Array] = []
var camera: Camera3D
const SAMPLE_COUNT := 12

func mark(id: String) -> void:
	super.mark(id)
	if id not in ["standing", "rifle_aim"]: return
	if not is_instance_valid(observer):
		var rig: CameraRig = player.get_node("CameraRig")
		camera = rig.get_camera()
		var skeleton: Skeleton3D = player.get_node("Model").skeleton
		var shell := skeleton.get_node_or_null("RobotShell")
		if not check(shell != null, "live mechanical shell for framing probe"): return
		for part: Dictionary in shell.parts:
			var node: MeshInstance3D = part.node
			if String(node.name) in ["Shell_foot_l", "Shell_foot_r"]:
				feet.append(node)
				var unique := {}
				for vertex: Vector3 in node.mesh.get_faces(): unique[vertex] = true
				vertices.append(PackedVector3Array(unique.keys()))
		if not check(feet.size() == 2 and vertices[0].size() > 0 and vertices[1].size() > 0,
			"two production foot meshes resolved", {"vertices":vertices.map(func(points):return points.size())}): return
		observer = Observer.new()
		observer.process_priority = 200
		observer.sample = _sample
		root.add_child(observer)
	segment = id
	remaining = SAMPLE_COUNT
	results[id] = {"sampled":0, "entirely_below":0, "inconclusive":0, "bottom_margin_px":null,
		"mesh_entirely_below":0, "mesh_vertex_in_view_frames":0, "mesh_bottom_margin_px":null}

func _sample() -> void:
	if remaining <= 0 or not is_instance_valid(camera): return
	remaining -= 1
	var row: Dictionary = results[segment]
	row.sampled += 1
	var viewport := camera.get_viewport().get_visible_rect()
	if not camera.current or viewport.size != Vector2(FRAME_SIZE):
		row.inconclusive += 1
		return
	var margin := INF
	var mesh_margin := INF
	var vertex_in_view := false
	for i in feet.size():
		var foot := feet[i]
		if not is_instance_valid(foot) or not foot.is_visible_in_tree():
			row.inconclusive += 1
			return
		var box := foot.get_aabb()
		for index in 8:
			var world := foot.global_transform * box.get_endpoint(index)
			if camera.is_position_behind(world):
				row.inconclusive += 1
				return
			var point := camera.unproject_position(world)
			margin = minf(margin, point.y - viewport.end.y)
		var local_to_world := foot.global_transform
		for vertex: Vector3 in vertices[i]:
			var world := local_to_world * vertex
			if camera.is_position_behind(world):
				row.inconclusive += 1
				return
			var point := camera.unproject_position(world)
			mesh_margin = minf(mesh_margin, point.y - viewport.end.y)
			vertex_in_view = vertex_in_view or viewport.has_point(point)
	if mesh_margin > 0.0: row.mesh_entirely_below += 1
	if vertex_in_view: row.mesh_vertex_in_view_frames += 1
	row.mesh_bottom_margin_px = mesh_margin if row.mesh_bottom_margin_px == null else minf(mesh_margin,float(row.mesh_bottom_margin_px))
	if margin > 0.0: row.entirely_below += 1
	row.bottom_margin_px = margin if row.bottom_margin_px == null else minf(margin,float(row.bottom_margin_px))

func finish() -> void:
	if is_instance_valid(observer): observer.queue_free()
	for k: String in ["standing","rifle_aim"]:
		var row: Dictionary = results.get(k,{})
		check(row.get("sampled",0) == SAMPLE_COUNT and row.get("inconclusive",0) == 0,
			"shoe geometry projection samples: "+k,row)
	super.finish()
