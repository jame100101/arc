extends "res://tests/test_normal_sortie.gd"
## Same live forest camera. Six draws, interleaved presentation on/off; not a mission recording.
func run() -> void:
	root.size = Vector2i(1280,720)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not await wait_scene(MENU):
		quit(2)
		return
	campaign = root.get_node_or_null("ArcCampaign")
	if not await deploy():
		quit(2)
		return
	var camera: Camera3D = player.get_node("CameraRig").get_camera()
	await frames(39)
	if not camera.current or root.size != Vector2i(1280,720):
		quit(2)
		return
	paused = true
	var results := []
	for i in 6:
		var swap: bool = [true,false,false,true,true,false][i]
		var t0 := Time.get_ticks_usec()
		RenderingServer.force_draw(swap)
		var t1 := Time.get_ticks_usec()
		var img := root.get_texture().get_image()
		var t2 := Time.get_ticks_usec()
		if img == null or img.is_empty() or img.get_size() != Vector2i(1280,720):
			quit(2)
			return
		var err := img.save_jpg(output.get_base_dir().path_join("swap-%02d.jpg" % i), 0.91)
		var t3 := Time.get_ticks_usec()
		if err != OK:
			quit(2)
			return
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(img.get_data())
		var result := {"index":i,"swap":swap,"draw_us":t1-t0,"read_us":t2-t1,"jpeg_us":t3-t2,
			"camera":str(camera.global_transform),"rgb_sha256":hash.finish().hex_encode()}
		results.append(result)
		print(JSON.stringify(result))
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_string(JSON.stringify(results, "  "))
	file.close()
	quit()
