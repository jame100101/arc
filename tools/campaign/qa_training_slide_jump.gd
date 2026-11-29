extends SceneTree
## Optional ordinary Training-entry slide-jump regression. No gameplay values are set.
var checks: Array[Dictionary] = []
var jumps: Array[String] = []
var player: CharacterBody3D
var shot_dir := ""
var frames := 0
var frame_names: Array[String] = []
var metrics := {}

func _initialize() -> void:
	call_deferred("_run")

func _wait(count: int = 1) -> void:
	for i in range(count):
		await process_frame

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _click(node: Control) -> void:
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = node.get_global_rect().get_center()
		e.global_position = e.position
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		root.push_input(e)
		await _wait()

func _step() -> void:
	await process_frame
	frames += 1
	if not shot_dir.is_empty() and frames % 2 == 0:
		await RenderingServer.frame_post_draw
		var basename := "%04d.png" % int(frames * 0.5)
		var err := root.get_texture().get_image().save_png(shot_dir.path_join(basename))
		frame_names.append(basename if err == OK else "error:%s" % str(err))

func _check(label: String, ok: bool) -> bool:
	checks.append({"name":label,"pass":ok})
	return ok

func _finish() -> void:
	var ok := checks.all(func(row: Dictionary) -> bool: return row.pass)
	var outcome := {"checks":checks,"display":DisplayServer.get_name(),"screen":str(root.size),
		"metrics":metrics,"jumps":jumps,"sample_frames":frame_names}
	var result := JSON.stringify(outcome)
	var dest := OS.get_environment("ARC_TRAIN_SLIDE_RECEIPT")
	if not dest.is_empty():
		var f := FileAccess.open(dest, FileAccess.WRITE)
		if f != null: f.store_line(result)
	print("ARC_SLIDE_JUMP ",result)
	quit(0 if ok else 1)

func _run() -> void:
	if not _check("isolated profile opt-in", OS.get_environment("ARC_TRAIN_SLIDE_ISOLATED") == "1"):
		_finish()
		return
	shot_dir = OS.get_environment("ARC_TRAIN_SLIDE_FRAMES")
	if not _check("render and folder required for snapshots", shot_dir.is_empty() or (DisplayServer.get_name() != "headless" and DirAccess.dir_exists_absolute(shot_dir))):
		_finish()
		return
	Input.use_accumulated_input = false
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	await _wait(8)
	var map := current_scene.find_child("Map_training",true,false) as Button
	var start := current_scene.find_child("Start",true,false) as Button
	if not _check("normal lobby controls", map != null and start != null):
		_finish()
		return
	await _click(map)
	await _click(start)
	for i in range(450):
		if current_scene != null and current_scene.scene_file_path == "res://scenes/field_run.tscn":
			break
		OS.delay_msec(10)
		await _wait()
	if not _check("entered live Training from lobby", current_scene != null and current_scene.scene_file_path == "res://scenes/field_run.tscn"):
		_finish()
		return
	await _wait(30)
	player = current_scene.get_node("Player")
	player.connect("jumped", func(kind:String): jumps.append(kind))
	if not _check("standing stable on floor", player.is_on_floor() and player.get_state_name() == "GROUND"):
		_finish()
		return
	var begin := player.global_position
	for i in range(8): await _step()
	_key(KEY_W,true)
	_key(KEY_SHIFT,true)
	for i in range(65):
		await _step()
		if player.get_horizontal_speed() >= 6.5 and player.is_sprinting:
			break
	metrics["sprint_speed"] = player.get_horizontal_speed()
	if not _check("ordinary W and Shift reach sprint speed", player.is_sprinting and player.get_horizontal_speed() >= 6.5):
		_finish()
		return
	metrics["pre_slide_frame"] = frames
	_key(KEY_C,true)
	await _step()
	_key(KEY_C,false)
	for i in range(7):
		await _step()
	var capsule: float = player.current_height
	metrics["slide_height"] = capsule
	metrics["slide_speed"] = player.get_horizontal_speed()
	metrics["slide_before_jump_frame"] = frames
	if not _check("single C enters slide with lower capsule", player.get_state_name() == "SLIDE" and capsule < 0.8 * player.stand_height):
		_finish()
		return
	_key(KEY_SPACE,true)
	await _step()
	_key(KEY_SPACE,false)
	_key(KEY_SHIFT,false)
	for i in range(3): await _step()
	metrics["rise_velocity"] = player.velocity.y
	if not _check("single Space produces slide_jump from actual slide", jumps == ["slide_jump"] and player.get_state_name() == "AIR" and player.velocity.y > 0.0):
		_finish()
		return
	var high := player.global_position.y
	for i in range(100):
		await _step()
		high = maxf(high,player.global_position.y)
		if player.is_on_floor() and player.get_state_name() == "GROUND":
			break
	metrics["land_frame"] = frames
	metrics["peak_rise"] = high - begin.y
	_check("land on ground with no extra jump", player.is_on_floor() and player.get_state_name() == "GROUND" and jumps == ["slide_jump"] and high > begin.y + 0.35)
	var landed := player.global_position
	for i in range(15): await _step()
	metrics["post_landing_movement"] = landed.distance_to(player.global_position)
	metrics["total_distance"] = begin.distance_to(player.global_position)
	_check("ordinary W still moves after landing and standing height restored", landed.distance_to(player.global_position) > 0.5 and is_equal_approx(player.current_height,player.stand_height))
	_key(KEY_W,false)
	for i in range(12): await _step()
	_check("requested source frames landed without capture errors", shot_dir.is_empty() or (frame_names.size() >= 30 and frame_names.all(func(s: String) -> bool: return not s.begins_with("error"))))
	_finish()
