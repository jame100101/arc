extends "res://tests/test_normal_sortie.gd"
## Separate camera diagnostic. The roof is in the authored QA course, not M1 or the menu's Training field.
const QA := "res://scenes/main.tscn"
const COURSE := preload("res://scripts/level/course_layout.gd")
const APPEARANCE := preload("res://scripts/player/appearance_catalog.gd")
const SHELL := preload("res://scripts/player/endoskeleton_shell.gd")
const FPS := 30

class Observer extends Node:
	var sample: Callable
	func _process(_dt: float) -> void:
		sample.call()

var recording := ""
var traces: Array[Dictionary] = []
var groups := {"blocked":0,"exit":0}
var armed_exit := false
var sequence_failed := false

func capture_frame(id: String) -> void:
	if sequence_failed: return
	var i: int = groups[id]
	var frame := Engine.get_process_frames()
	if i > 0 and frame != int(traces.back().process)+1:
		sequence_failed = true
		check(false, "non-contiguous rendered QA segment "+id)
		return
	groups[id] = i+1
	var cam := rig.get_camera()
	query.transform.origin = cam.global_position
	query.motion = Vector3.ZERO
	var lens_clear := player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
	check(lens_clear and player.get_node("Model").visible, "model and lens safe in "+id+" "+str(i))
	traces.append({"segment":id,"index":i,"process":frame,"physics":Engine.get_physics_frames(),"z":player.global_position.z,
		"camera":[cam.global_position.x,cam.global_position.y,cam.global_position.z],
		"pivot":[rig.global_position.x,rig.global_position.y,rig.global_position.z],
		"shoulder_length":rig.get("_cur_dist"),"model_visible":player.get_node("Model").visible,
		"capsule_height":player.current_height,"height_smoothed":rig.get("_height"),
		"radius":rig.collision_radius,"pitch":rig.pitch,"obstructed":rig.last_obstructed,"crouched":bool(player.get("is_crouched"))})
	print("ARC_FRAME|",id,"|",i,"|",frame)

var rig: CameraRig
var observer: Observer
var sphere := SphereShape3D.new()
var query := PhysicsShapeQueryParameters3D.new()
var samples := 0
var overlaps := 0
var first_frame := 0
var marks: Array[Dictionary] = []
var rendered := false

func mark(id: String) -> void:
	var f: int = Engine.get_process_frames() - first_frame
	marks.append({"id":id,"frame":f,"seconds":float(f)/FPS})
	print("ARC_MOVIE_MARK|", id, "|", f)

func sample_roof() -> void:
	var p := player.get_global_transform_interpolated().origin
	if recording == "blocked": capture_frame(recording)
	if armed_exit and (groups.exit > 0 or p.z < COURSE.TUNNEL_Z0 - COURSE.TUNNEL_LEN + 0.9) and groups.exit < 30:
		capture_frame("exit")
	if p.z > COURSE.TUNNEL_Z0 - 0.45 or p.z < COURSE.TUNNEL_Z0 - COURSE.TUNNEL_LEN + 0.45 or absf(p.x-COURSE.TUNNEL_X) > 0.45:
		return
	samples += 1
	query.transform.origin = rig.get_camera().global_position
	if not player.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		overlaps += 1

func run() -> void:
	first_frame = Engine.get_process_frames()
	rendered = DisplayServer.get_name() != "headless"
	if output.is_empty() or (not rendered and "--headless-check" not in OS.get_cmdline_user_args()):
		quit(2); return
	root.size = Vector2i(1280,720)
	await route()
	for key: Key in keys.keys(): push_key(key, false)
	if is_instance_valid(observer): observer.queue_free()
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f == null:
		quit(2); return
	f.store_string(JSON.stringify({"schema":1,"scene":QA,"rendered":rendered,"fps":FPS,"width":1280,"height":720,
		"events":marks,"sequences":groups,"frame_trace":traces,"steps":evidence,"failures":failures,"roof_samples":samples,"roof_overlaps":overlaps,
		"method":"authored QA course; synthetic mouse/keyboard; no teleport; not a campaign sortie"}, "  "))
	f.close()
	quit(0 if failures.is_empty() and marks.size() == 6 else 1)

func route() -> void:
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"normal front menu loaded"): return
	var menu := current_scene
	if not check(await click(menu.character_buttons[0]) and APPEARANCE.active_id() == APPEARANCE.ROBOT,
		"actual menu selected mechanical skeleton"): return
	mark("selected")
	RenderingServer.render_loop_enabled = false
	await frames(15)
	# Direct scene switch is intentional: this authored QA map is not an M1 objective or a menu route.
	change_scene_to_file(QA)
	if not check(await wait_scene(QA),"authored QA course loaded"): return
	player = current_scene.get_node("Player")
	rig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	var hull: Skeleton3D = player.get_node("Model").skeleton
	await ticks(12)
	if not check(hull.get_node_or_null("RobotShell") is SHELL and player.is_on_floor() and camera.current,
		"live mechanical body and ordinary shoulder camera at QA spawn"): return
	mark("qa_spawn")
	var x := COURSE.TUNNEL_X
	var z := COURSE.TUNNEL_Z0
	for point: Vector3 in [Vector3(-15,0,6),Vector3(x,0,6),Vector3(x,0,z+1.8)]:
		if not await move_to(point,"authored tunnel approach",0.34): return
	if not check(not player.is_crouched and player.is_on_floor(),"standing approach on normal input"): return
	mark("approach")
	await frames(15)
	await tap_key(KEY_C)
	await ticks(12)
	if not check(player.is_crouched,"C crouches before entering"): return
	sphere.radius = rig.collision_radius
	query.shape = sphere
	query.margin = 0.01
	query.collision_mask = rig.collision_mask
	query.exclude = [player.get_rid()]
	observer = Observer.new()
	observer.process_priority = 100
	observer.sample = sample_roof
	root.add_child(observer)
	if not await move_to(Vector3(x,0,z-2.6),"under the authored 1.35m roof",0.33): return
	if not check(player.is_crouched and not player._can_stand(),"authored roof blocks standing at centerline"): return
	mark("under_roof")
	recording = "blocked"
	await frames(2)
	await tap_key(KEY_C)
	await frames(7)
	recording = ""
	if not check(player.is_crouched and not player.crouch_toggled,"fresh stand request stays low under the roof"): return
	mark("stand_blocked")
	armed_exit = true
	if not await move_to(Vector3(x,0,z-COURSE.TUNNEL_LEN-2.0),"far side of the tunnel",0.34): return
	await ticks(25)
	if not check(not player.is_crouched and player.is_on_floor() and rig.get_camera() == camera and camera.current,
		"same current camera recovers standing after clearing roof"): return
	mark("exit_standing")
	await frames(20)
	check(groups.blocked >= 15 and groups.exit == 30 and traces.back().crouched == false,"both sampled QA segments reached the planned endings",groups)
	var last: Variant = null
	var max_step := 0.0
	for row in traces:
		if row.segment != "exit": continue
		var a: Array = row.camera
		var p := Vector3(a[0], a[1], a[2])
		if last != null: max_step = maxf(max_step, p.distance_to(last))
		last = p
	check(max_step < 0.35, "roof exit has no single-frame camera snap at fixed 30 FPS", {"maximum_metres":max_step})
	check(samples >= 10 and overlaps == 0,"no late camera sphere overlap during sampled tunnel traversal",
		{"samples":samples,"overlaps":overlaps})

