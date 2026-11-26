extends "res://tools/campaign/capture_m1_mechanical_route.gd"
## Geometry only: projects the actual rigid shell's foot bounds in the current camera.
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
		if not check(feet.size() == 2, "two production foot bounds resolved"): return
		observer = Observer.new()
		observer.process_priority = 200
		observer.sample = _sample
		root.add_child(observer)
	segment = id
	remaining = SAMPLE_COUNT
	results[id] = {"sampled":0, "entirely_below":0, "inconclusive":0, "bottom_margin_px":null}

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
	for foot: MeshInstance3D in feet:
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
	if margin > 0.0: row.entirely_below += 1
	row.bottom_margin_px = margin if row.bottom_margin_px == null else minf(margin,float(row.bottom_margin_px))

func finish() -> void:
	if is_instance_valid(observer): observer.queue_free()
	for k: String in ["standing","rifle_aim"]:
		var row: Dictionary = results.get(k,{})
		check(row.get("sampled",0) == SAMPLE_COUNT and row.get("inconclusive",0) == 0,
			"shoe-bounds projection samples: "+k,row)
	super.finish()
