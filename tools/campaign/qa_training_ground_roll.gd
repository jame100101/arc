extends SceneTree
## Optional ordinary Training-entry ground roll regression. No gameplay values are set.
var checks: Array[Dictionary] = []
const Appearance = preload("res://scripts/player/appearance_catalog.gd")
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
	var dest := OS.get_environment("ARC_TRAIN_ROLL_RECEIPT")
	if not dest.is_empty():
		var f := FileAccess.open(dest, FileAccess.WRITE)
		if f != null: f.store_line(result)
	print("ARC_TRAINING_ROLL ",result)
	quit(0 if ok else 1)

func _run() -> void:
	if not _check("isolated profile opt-in", OS.get_environment("ARC_TRAIN_ROLL_ISOLATED") == "1"):
		_finish()
		return
	shot_dir = OS.get_environment("ARC_TRAIN_ROLL_FRAMES")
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
	var mechanical := OS.get_environment("ARC_TRAIN_ROLL_MECHANICAL") == "1"
	if mechanical:
		var buttons: Array = current_scene.get("character_buttons")
		if not _check("mechanical character selected in the real lobby", buttons.size() == 2):
			_finish()
			return
		await _click(buttons[0])
	metrics["appearance"] = Appearance.active_id()
	if not _check("requested character is active", Appearance.active_id() == (Appearance.ROBOT if mechanical else Appearance.HUMAN)):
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

	var origin: Vector3 = player.global_position
	for i in range(8): await _step()
	_key(KEY_W,true)
	for i in range(12): await _step()
	var before: Vector3 = player.global_position
	_key(KEY_V,true)
	var roll_samples := 0
	var transitions := 0
	var low: float = player.current_height
	var prior := false
	var off_floor := 0
	var after := before
	for i in range(74):
		await _step()
		var active: bool = player.get_state_name() == "ROLL"
		if active:
			roll_samples += 1
			low = minf(low, player.current_height)
			if not player.is_on_floor(): off_floor += 1
		if active and not prior: transitions += 1
		if not active and prior: after = player.global_position
		prior = active
		if i == 51: _key(KEY_W,false)
	_key(KEY_V,false)
	metrics["roll_samples"] = roll_samples
	metrics["roll_entries"] = transitions
	metrics["roll_height"] = low
	metrics["roll_distance"] = before.distance_to(after)
	metrics["off_floor_samples"] = off_floor
	_check("one held V does not repeat after cooldown", transitions == 1 and roll_samples >= 34 and roll_samples <= 40)
	_check("roll stays on floor and advances at least two meters", off_floor == 0 and before.distance_to(after) >= 2.0)
	_check("lowered capsule restores standing height", low < 0.8 * player.stand_height and is_equal_approx(player.current_height,player.stand_height))
	_check("roll returns to ordinary Ground without jump", player.get_state_name() == "GROUND" and jumps.is_empty())
	var resumed: Vector3 = player.global_position
	_key(KEY_W,true)
	for i in range(18): await _step()
	_key(KEY_W,false)
	metrics["resumed_distance"] = resumed.distance_to(player.global_position)
	metrics["total_distance"] = origin.distance_to(player.global_position)
	_check("normal walking resumes after the held roll", resumed.distance_to(player.global_position) > 0.5)
	_check("requested frame sequence completed", shot_dir.is_empty() or (frame_names.size() >= 50 and frame_names.all(func(s: String) -> bool: return not s.begins_with("error"))))
	_finish()
