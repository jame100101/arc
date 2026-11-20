extends "res://tests/test_pine_relay_input.gd"
## Renderer companion to the normal-input mission test. No profile editing.

func capture_frame(filename: String) -> bool:
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var frame: Image = root.get_texture().get_image()
	if not check(frame != null and not frame.is_empty() and frame.get_size() == Vector2i(1280, 800),
		"captured native 1280x800 viewport for " + filename): return false
	var sample := frame.duplicate() as Image
	sample.resize(16, 10, Image.INTERPOLATE_LANCZOS)
	var low := 1.0
	var high := 0.0
	for x in range(sample.get_width()):
		for y in range(sample.get_height()):
			var light := sample.get_pixel(x, y).get_luminance()
			low = minf(low, light)
			high = maxf(high, light)
	if not check(high - low >= 0.04, "nonuniform rendered frame " + filename, {"luminance_spread":high-low}):
		return false
	var path := output.get_base_dir().path_join(filename + ".png")
	return check(frame.save_png(path) == OK, "saved rendered screenshot " + filename)

func return_after_settlement() -> bool:
	var button: Button
	for i in range(15):
		button = find_settlement_return()
		if button != null: break
		await frames()
	if not check(paused and button != null and button.name == "CampaignReturn" and button.is_visible_in_tree(),
		"actual M2 debrief panel visible before capture"): return false
	if not await capture_frame("02-m2-debrief"): return false
	return await super.return_after_settlement()

func run() -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless":
		check(false, "visual run requires --evidence and an active renderer")
		finish()
		return
	root.size = Vector2i(1280,800)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(campaign != null, "campaign singleton available"): finish(); return
	var menu := current_scene
	var button := menu.find_child(RELAY_NODE, true, false) as Button
	if not check(button != null and not button.disabled and await click(button), "M2 selected by normal click"): finish(); return
	if not check(str(menu.entries[menu.selected].get("id", "")) == RELAY, "M2 menu identity shown before capture"):
		finish()
		return
	var preview_texture: Texture2D = menu.preview.texture
	if not check(preview_texture != null and preview_texture.resource_path == "res://assets/ui/maps/pine_forest.png", "actual original Pine thumbnail rendered for M2"):
		finish()
		return
	if not await capture_frame("01-m2-unlocked-menu"): finish(); return
	if await deploy_relay() and await drive_relay():
		if check_relay_receipt("first successful relay record settled exactly once"):
			await return_after_settlement()
	finish()
