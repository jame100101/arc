extends "res://tests/test_pine_first_three.gd"
## Test seam: record the first finalized skeleton samples after the actual menu
## places and enables a Pine player. Never changes gameplay, posing or inputs.
var _bound := {}
var _spawns: Dictionary = {}
var _visual := false
var _capture_m3 := false

func run() -> void:
	if output.is_empty():
		quit(2)
		return
	_visual = DisplayServer.get_name() != "headless" and mode == "first-three"
	if _visual:
		RenderingServer.render_loop_enabled = false
		RenderingServer.frame_post_draw.connect(_pixel)
	physics_frame.connect(_watch_pine)
	await super.run()

func _watch_pine() -> void:
	if mode != "first-three" or not is_instance_valid(current_scene) or current_scene.scene_file_path != FOREST:
		return
	var stage: Node = current_scene
	if not stage.get("ready_for_play"):
		return
	var profile := snapshot()
	var active: Dictionary = profile.get("active", {})
	var id := str(active.get("mission_id", ""))
	if id.is_empty() or _bound.has(id):
		return
	var pc: CharacterBody3D = stage.get_node("Player")
	var anim: CharacterAnimator = pc.get_node("Model")
	_bound[id] = anim
	_spawns[id] = {"spawn": [pc.global_position.x, pc.global_position.y, pc.global_position.z],
		"rows": [], "landed": [], "frames": []}
	pc.landed.connect(_landed.bind(id))
	anim.skeleton.skeleton_updated.connect(_sample.bind(id, pc, anim))
	if _visual and id == Route.SURVEY:
		_capture_m3 = true
		RenderingServer.render_loop_enabled = true

func _landed(impact: float, severity: int, id: String) -> void:
	if _spawns[id].rows.size() < 28:
		_spawns[id].landed.append([Engine.get_process_frames(), Engine.get_physics_frames(), impact, severity])

func _sample(id: String, pc: CharacterBody3D, anim: CharacterAnimator) -> void:
	var rows: Array = _spawns[id].rows
	if rows.size() >= 28:
		return
	var tick := Engine.get_process_frames()
	if not rows.is_empty() and rows.back().tick == tick:
		return
	var d: Dictionary = anim.get_anim_debug()
	var pb: AnimationNodeStateMachinePlayback = anim._pb
	var fade: String = str(pb.call("get_fading_from_node")) if pb.has_method("get_fading_from_node") else ""
	var shoulder_vectors := []
	for side in ["l", "r"]:
		var shoulder := anim.get_final_bone_world("upperarm_" + side)
		var wrist := anim.get_final_bone_world("hand_" + side)
		var arm := wrist - shoulder
		shoulder_vectors.append([arm.x, arm.y, arm.z])
	rows.append({"tick":tick,"physics":Engine.get_physics_frames(),"controller":pc.get_state_name(),"floor":pc.is_on_floor(),
		"velocity_y":pc.velocity.y,"position_y":pc.global_position.y,"input":pc.input_enabled,
		"node":d.sm_node,"fade":fade,"play_position":pb.get_current_play_position(), "state":d.anim_state,
		"land":d.land_weight, "arm":shoulder_vectors})

func _pixel() -> void:
	if not _capture_m3:
		return
	var f: Array = _spawns[Route.SURVEY].frames
	if f.size() < 24:
		var im := root.get_texture().get_image()
		var tick := Engine.get_process_frames()
		if im.save_png("%s-spawn-%03d.png" % [output, f.size()]) != OK:
			failures.append("spawn PNG save failed")
		f.append(tick)
	if f.size() >= 24:
		_capture_m3 = false
		RenderingServer.render_loop_enabled = false

func finish() -> void:
	if mode == "first-three":
		var f := FileAccess.open(output + "-poses.json", FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify({"driver":DisplayServer.get_name(),"spawns":_spawns,"failures":failures}))
			f.close()
	super.finish()
