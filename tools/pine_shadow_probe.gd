extends "res://tests/test_normal_sortie.gd"
## Local diagnostics only. No runtime source changes.
var rows: Array[Dictionary] = []

func run() -> void:
	if DisplayServer.get_name() == "headless" or output.is_empty() or FileAccess.file_exists(output):
		quit(2)
		return
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary Pine menu"):
		finish()
		return
	campaign = root.get_node("ArcCampaign")
	if not await deploy():
		finish()
		return
	var sun := mission.get_node("Sun") as DirectionalLight3D
	var camera := root.get_camera_3d()
	if not check(is_instance_valid(sun) and sun.shadow_enabled and is_instance_valid(camera), "default authored shadow and real camera"):
		finish()
		return
	paused = true
	var pose := camera.global_transform
	for pass_id in 4:
		var on := pass_id in [0,3]
		sun.shadow_enabled = on
		await process_frame
		for i in 4:
			var start := Time.get_ticks_usec()
			RenderingServer.force_draw()
			var rgb := root.get_texture().get_image()
			var used := Time.get_ticks_usec()-start
			var valid := rgb != null and not rgb.is_empty() and rgb.get_size()==Vector2i(1280,720)
			if not check(valid and camera.global_transform==pose, "real fixed-camera sampled frame"):
				sun.shadow_enabled = true
				finish()
				return
			if i==1:
				rgb.save_png(output.get_base_dir().path_join("pass-%d.png" % pass_id))
			rows.append({"pass":pass_id,"shadows":on,"warmup":i==0,"us":used,"frame":i})
			print("PINE_SHADOW_PROBE|", pass_id, "|", i, "|", used)
			await process_frame
	sun.shadow_enabled = true
	var f := FileAccess.open(output+".timing.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"render_loop":false,"mode":"fixed-camera forced draw + image readback", 
			"adapter":RenderingServer.get_video_adapter_name(),"resolution":[root.size.x,root.size.y],
			"rows":rows,"scene":current_scene.scene_file_path}, "  "))
		f.close()
	check(rows.size()==16 and sun.shadow_enabled, "restored original shadow state")
	finish()
