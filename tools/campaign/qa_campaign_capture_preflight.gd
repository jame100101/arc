extends "res://tests/qa_campaign_all_direct.gd"
## Capture preflight only: one unseeded run, no cuts between mission gameplay.
## Sparse optional stills size the capture workload, not an acceptance movie.
const CHAPTERS := 6
const STEP_RATE := 60
var started_us := 0
var started_frame := 0
var phase_us := 0
var phase_frame := 0
var delta_off_rate := 0
var part := 1
var visual := false
var rows: Array[Dictionary] = []
var stills: Array[Dictionary] = []

func run() -> void:
	if mode != "main-six" or output.is_empty() or not get_cmdline_args_safe():
		push_error("Use --fixed-fps 60 -- --mode=main-six --evidence=NEW_DIR/result.json")
		quit(2)
		return
	visual = DisplayServer.get_name() != "headless"
	if visual:
		RenderingServer.render_loop_enabled = false
	process_frame.connect(_check_step)
	started_us = Time.get_ticks_usec()
	started_frame = Engine.get_process_frames()
	_begin_part()
	await super.run()

func get_cmdline_args_safe() -> bool:
	return DirAccess.dir_exists_absolute(output.get_base_dir()) \
		and not FileAccess.file_exists(output) and not FileAccess.file_exists(output + ".timing.json")

func _check_step() -> void:
	if absf(root.get_process_delta_time() - 1.0 / STEP_RATE) > 0.00001:
		delta_off_rate += 1

func _begin_part() -> void:
	phase_us = Time.get_ticks_usec()
	phase_frame = Engine.get_process_frames()

func _take_still(label: String) -> void:
	if not visual: return
	var before := Time.get_ticks_usec()
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	var file := output.get_base_dir().path_join("m%d-%s.png" % [part, label])
	var result := ERR_CANT_CREATE
	if img != null and not img.is_empty() and not FileAccess.file_exists(file):
		result = img.save_png(file)
	stills.append({"chapter": part, "kind": label, "elapsed_us": Time.get_ticks_usec() - before,
		"bytes": FileAccess.get_size(file) if result == OK else 0, "error": result,
		"process_frame": Engine.get_process_frames(), "file": file.get_file()})
	check(result == OK, "capture preflight saved checkout render: m%d %s" % [part, label])

func _record(outcome: String) -> void:
	rows.append({"chapter": part, "outcome": outcome, "process_frames": Engine.get_process_frames() - phase_frame,
		"wall_us": Time.get_ticks_usec() - phase_us})

func _advance(id: String, path: String, ordinal: int) -> bool:
	_record("settled")
	_take_still("settlement")
	if not await super._advance(id, path, ordinal): return false
	part = ordinal
	_begin_part()
	_take_still("arrived")
	return failures.is_empty()

func return_after_settlement() -> bool:
	if part == CHAPTERS:
		_record("settled")
		_take_still("settlement")
	return await super.return_after_settlement()

func finish() -> void:
	check(delta_off_rate == 0, "preflight actual process delta stays at fixed 60 Hz", {"off_step": delta_off_rate})
	var f := FileAccess.open(output + ".timing.json", FileAccess.WRITE)
	if f == null:
		push_error("Could not write campaign capture preflight timing")
		quit(2)
		return
	f.store_string(JSON.stringify({
		"scope": "capture preflight; synthetic input, fixed simulation steps, never human-paced or native acceptance",
		"driver": DisplayServer.get_name(), "adapter": RenderingServer.get_video_adapter_name(),
		"resolution": [root.size.x, root.size.y], "fixed_step_rate": STEP_RATE,
		"whole_process_frames": Engine.get_process_frames() - started_frame,
		"whole_wall_us": Time.get_ticks_usec() - started_us, "stages": rows, "stills": stills,
		"front_menu_visits": _front_visits, "failed_checks": failures.size()
	}, "  "))
	f.close()
	super.finish()
