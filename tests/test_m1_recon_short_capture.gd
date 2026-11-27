extends "res://tests/test_normal_sortie.gd"
## Brief bounded visual spot check; not the complete M1 take.
const VIEW := Vector2i(1280, 720)
const STRIDE := 6
const CAP := 36
var capture_start := -1
var captured := []
var capture_error := ""
var take := ""

func run() -> void:
	var rendered := DisplayServer.get_name() != "headless"
	if mode != "verify_recon" or output.is_empty():
		quit(2); return
	if rendered:
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--frame-dir="): take = arg.trim_prefix("--frame-dir=")
		if not take.is_absolute_path() or DirAccess.make_dir_absolute(take) != OK:
			quit(2); return
		RenderingServer.render_loop_enabled = false
	await super.run()

func check(condition: bool, description: String, detail: Dictionary = {}) -> bool:
	var passed := super.check(condition,description,detail)
	if passed and description == "guard senses and strikes through real FieldVitals":
		capture_start = Engine.get_process_frames()
		if not take.is_empty():
			process_frame.connect(_sample)
			_sample()
	return passed

func _sample() -> void:
	var offset := Engine.get_process_frames() - capture_start
	if offset % STRIDE != 0 or not capture_error.is_empty(): return
	if captured.size() >= CAP:
		capture_error = "bounded sample budget exceeded"
		return
	RenderingServer.force_draw()
	var img := root.get_texture().get_image()
	if img == null or img.is_empty() or img.get_size() != VIEW:
		capture_error = "wrong viewport"
		return
	var file := "recon-%04d.jpg" % captured.size()
	if img.save_jpg(take.path_join(file),0.92) != OK:
		capture_error = "write failed"
		return
	captured.append({"offset":offset,"file":file,"guard":str(mission.recon_guard.current_state()),
		"hits":mission.firearm.get_state().get("hits")})

func finish() -> void:
	if capture_start >= 0:
		await frames(24)
	if process_frame.is_connected(_sample):
		process_frame.disconnect(_sample)
	if not take.is_empty():
		check(capture_error.is_empty() and captured.size() >= 8,
			"bounded real viewport samples complete", {"count":captured.size(),"error":capture_error})
		var f := FileAccess.open(take.path_join("samples.json"),FileAccess.WRITE)
		if f == null: quit(2); return
		f.store_string(JSON.stringify({"sample_rate":5,"frames":captured,"errors":capture_error,"failures":failures}, "  "))
		f.close()
	super.finish()
