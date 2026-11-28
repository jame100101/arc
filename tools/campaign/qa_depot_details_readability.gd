extends "res://tools/campaign/qa_depot_backpack_movie.gd"
## Optional matching-window visual QA. The underlying tests still send the usual menu and bag events.

func inspect_details(id: String) -> void:
	var bag: Control = mission.get_node("HUD").get("_inventory")
	var label: Label = bag.selected_info
	var button: Button = bag.weapon_action
	RenderingServer.force_draw()
	RenderingServer.force_draw()
	var rect := label.get_rect()
	var action := button.get_rect()
	var screen := label.get_global_rect()
	var count := label.get_line_count()
	var visible := label.get_visible_line_count()
	var action_rect := button.get_global_rect()
	var fit := rect.size == Vector2(393,234) and rect.end.y <= action.position.y and count == visible
	check(fit and label.visible and button.is_visible_in_tree(), "all wrapped detail lines are visible above the action button", {
		"state": id, "text": label.text, "screen_rect": [screen.position.x,screen.position.y,screen.size.x,screen.size.y],
		"button_rect": [action_rect.position.x,action_rect.position.y,action_rect.size.x,action_rect.size.y],
		"line_count": count, "visible": visible, "font_size": label.get_theme_font_size("font_size")})
	if not rendered: return
	var img := root.get_texture().get_image()
	var path := output.get_base_dir().path_join(id+".png")
	check(img != null and img.get_size() == root.size and img.save_png(path)==OK, "matched native window rendered " + id)

func mark(id: String) -> void:
	super.mark(id)
	if id in ["selected","equipped"]:
		inspect_details(id)

func run() -> void:
	first = Engine.get_process_frames()
	rendered = DisplayServer.get_name() != "headless"
	if output.is_empty() or (not rendered and not "--headless-check" in OS.get_cmdline_user_args()): quit(2); return
	if not check(not rendered or (root.size in [Vector2i(1280,720),Vector2i(1920,1080)] and RenderingServer.render_loop_enabled),
		"real 720p or 1080p window", {"resolution":str(root.size)}):
		finish(); return
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	mark("menu")
	# Do not collect a movie; force only the two observed post-interaction frames.
	RenderingServer.render_loop_enabled = false
	await frames(28)
	if await deploy_depot(): await perform()
	finish()
