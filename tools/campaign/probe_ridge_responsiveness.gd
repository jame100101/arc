extends "res://tests/test_ridge_signal_input.gd"
## Standalone capture-only benchmark. No gameplay settings or test save writes
## beyond those caused by the original menu/scene on an isolated earned profile.
const PROBE_SIZE := Vector2i(960, 540)
const POST_READY_LIMIT_MS := 10000
const REQUIRED_DRAWS := 8
const STABLE_MOVE_TICKS := 28
var output_dir := ""
var headless_check := false
var draw_count := 0
var ready_ms := 0
var started_ms := 0
var progress: Array[Dictionary] = []

func run() -> void:
	started_ms = Time.get_ticks_msec()
	headless_check = "--headless-check" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
	if output.is_empty() or output_dir.is_empty() or (DisplayServer.get_name() == "headless") != headless_check:
		push_error("Set --evidence and --output-dir; normal mode requires active renderer.")
		quit(2)
		return
	root.size = PROBE_SIZE
	if not headless_check:
		RenderingServer.frame_post_draw.connect(_on_draw)
	if not check(RenderingServer.render_loop_enabled or headless_check, "ordinary render loop is enabled"):
		finish(); return
	_mark("startup")
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "real campaign singleton in normal menu"):
		finish(); return
	var seed := snapshot()
	if not check(_verified_seed(seed), "exactly six legitimately earned campaign receipts, no optional payout"):
		finish(); return
	var menu := current_scene
	if not check(await click(get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"real campaign button selects initial carousel entry"):
		finish(); return
	for id in ["pine_survey", "depot_dispatch", "floodway_transit", ID, SIDE]:
		if not check(await click(get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id", "") == id,
			"real Next selects " + id):
			finish(); return
	_mark("before_start")
	if not check(await click(menu.start_button), "ordinary Start requested the selected authored Ridge contract"):
		finish(); return
	var scene_wait_start := Time.get_ticks_msec()
	var next_wait_log := 0
	while Time.get_ticks_msec() - scene_wait_start < 12000:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == RIDGE and current_scene.get("ready_for_play") == true: break
		if Time.get_ticks_msec() >= next_wait_log:
			_mark("await_ridge_process")
			next_wait_log = Time.get_ticks_msec() + 750
		await process_frame
	if not check(is_instance_valid(current_scene) and current_scene.scene_file_path == RIDGE and current_scene.get("ready_for_play") == true,
		"exact authored Ridge scene ready"):
		finish(); return
	mission = current_scene
	player = mission.get_node("Player")
	var active: Dictionary = snapshot().get("active", {})
	var camera := root.get_camera_3d()
	var ready_draws := draw_count
	ready_ms = Time.get_ticks_msec()
	_mark("ridge_ready")
	if not check(is_instance_valid(camera) and camera == player.get_node("CameraRig").get_camera() and active.get("mission_id") == SIDE
		and not str(active.get("id", "")).is_empty() and mission.get("side_contract") and _no_main_wave(),
		"normal player camera and real owned Ridge optional sortie"):
		finish(); return
	var starting_physics := Engine.get_physics_frames()
	var starting_process := Engine.get_process_frames()
	for i in 24:
		_mark("await_physics_%02d" % [i + 1])
		await physics_frame
		_mark("await_process_%02d" % [i + 1])
		await process_frame
		_mark("completed_pair_%02d" % [i + 1])
		if not headless_check and Time.get_ticks_msec() - ready_ms > POST_READY_LIMIT_MS:
			check(false, "post-ready wait exceeded ten seconds before 24 sample pairs")
			finish(); return
	if not check(player.input_enabled and player.is_on_floor() and not paused and absf(player.global_position.z - 12.0) < 0.55,
		"actual grounded spawn and gameplay input enabled"):
		finish(); return
	if not check(Engine.get_physics_frames() - starting_physics >= 24 and Engine.get_process_frames() - starting_process >= 24,
		"real elapsed engine increments verified"):
		finish(); return
	if not headless_check and not check(draw_count - ready_draws >= REQUIRED_DRAWS and Time.get_ticks_msec() - ready_ms <= POST_READY_LIMIT_MS,
		"24 await pairs and at least eight normal post-draw signals in ten seconds", {"draw_delta": draw_count - ready_draws}):
		finish(); return
	_mark("validated_post_ready")
	var frame_a: Image
	if not headless_check:
		frame_a = await _native_frame("01-ridge-start.png")
		if frame_a == null: finish(); return
	var place := player.global_position
	push_key(KEY_W, true)
	for i in STABLE_MOVE_TICKS:
		if i % 6 == 0: _mark("movement_await_%02d" % i)
		await physics_frame
		await process_frame
	push_key(KEY_W, false)
	await physics_frame
	await process_frame
	var moved: Vector3 = player.global_position - place
	_mark("movement_complete")
	if not check(mission == current_scene and camera == root.get_camera_3d() and player.is_on_floor()
		and Vector2(moved.x, moved.z).length() >= 0.55,
		"ordinary W moved live character in the same visible scene and camera", {"delta": str(moved)}):
		finish(); return
	if not headless_check:
		var frame_b := await _native_frame("02-ridge-moved.png")
		if frame_b == null: finish(); return
		var difference := _interior_delta(frame_a, frame_b)
		check(difference >= 0.008, "native interior materially changed on real movement", {"mean_rgb_delta":difference})
	_mark("probe_terminated")
	finish()

func _verified_seed(p: Dictionary) -> bool:
	if not _base_m6(p) or not p.get("active", {}).is_empty() or not SIDE in p.get("unlocked_missions", []):
		return false
	if int(p.get("stash", {}).get(ARCHIVE, 0)) != 0 or SIDE in p.get("completed_missions", []):
		return false
	var checked := []
	var receipts: Dictionary = p.get("receipts", {})
	if receipts.size() != 6: return false
	for receipt in receipts.values():
		var id: String = receipt.get("mission_id", "")
		if id in checked or (id != ID and not id in PRIOR) or receipt.get("outcome") != "extracted": return false
		checked.append(id)
	return true

func _on_draw() -> void:
	draw_count += 1

func _mark(phase: String) -> void:
	var sample := {"phase":phase,"wall_ms":Time.get_ticks_msec()-started_ms,"process":Engine.get_process_frames(),
		"physics":Engine.get_physics_frames(),"post_draw":draw_count}
	if ready_ms > 0: sample["since_ready_ms"] = Time.get_ticks_msec()-ready_ms
	progress.append(sample)
	print("RIDGE_PROBE|", JSON.stringify(sample))

func _native_frame(name: String) -> Image:
	_mark("await_native_draw_" + name)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if not check(img != null and not img.is_empty() and img.get_size() == PROBE_SIZE,
		"unscaled native viewport sample " + name):
		return null
	var interior := _sample_interior(img)
	var low := 1.0
	var high := 0.0
	for y in interior.get_height():
		for x in interior.get_width():
			var l := interior.get_pixel(x,y).get_luminance()
			low = minf(low,l)
			high = maxf(high,l)
	if not check(high-low >= 0.08 and img.save_png(output_dir.path_join(name)) == OK,
		"measurably nonblank native interior sample " + name, {"luma_range":high-low}):
		return null
	return img

func _sample_interior(img: Image) -> Image:
	var reduced := img.get_region(Rect2i(170,105,570,315))
	reduced.resize(64,36,Image.INTERPOLATE_BILINEAR)
	return reduced

func _interior_delta(a: Image, b: Image) -> float:
	var aa := _sample_interior(a)
	var bb := _sample_interior(b)
	var delta := 0.0
	for y in aa.get_height():
		for x in aa.get_width():
			var da := aa.get_pixel(x,y)
			var db := bb.get_pixel(x,y)
			delta+=absf(da.r-db.r)+absf(da.g-db.g)+absf(da.b-db.b)
	return delta/float(aa.get_width()*aa.get_height()*3)

func finish() -> void:
	for k: Key in keys.keys(): push_key(k, false)
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		quit(2); return
	var rendered := not headless_check and failures.is_empty()
	file.store_string(JSON.stringify({"schema":1,"renderer_samples_verified":rendered,
		"method":"ordinary game synthetic keyboard/mouse events; not hardware throughput or a full sortie",
		"engine":Engine.get_version_info().get("string",""),"headless_only":headless_check,"progress":progress,
		"steps":evidence,"failures":failures}, "  "))
	file.close()
	print("RIDGE_PROBE_RESULT|", "HEADLESS" if headless_check else "RENDERED", "|", evidence.size(), "|", failures.size())
	quit(int(not failures.is_empty()))
