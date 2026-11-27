extends "res://tests/test_ridge_signal_input.gd"
## Compare the real spawn, toggling only the suspected nested label in
## the baseline. Shared Ridge gear is exercised on both entry paths.
var baseline := false
var height := 720
var visual := false
var collected := 0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--height="): height = int(arg.trim_prefix("--height="))
		if arg == "--baseline": baseline = true
	root.size = Vector2i(1280, height)
	visual = DisplayServer.get_name() != "headless"
	if visual: RenderingServer.render_loop_enabled = false
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "normal front menu"):
		finish(); return
	campaign = root.get_node("ArcCampaign")
	var ready := await _deploy_signal() if mode == "shield-side" else await _deploy()
	if not ready:
		finish(); return
	var old_profile := snapshot()
	var shield: Dictionary = mission.melee.targets.filter(func(row): return row.id == "weapon_shield")[0]
	var tags: Array[Node] = shield.body.find_children("*", "Label3D", false, false)
	if not check(tags.size() == int(baseline) and (not baseline or str(tags[0].text).begins_with("棱面盾")),
		"only the expected nested shield label differs",
		{"body":str(shield.body.global_position), "reach":str(shield.point), "tags":tags.size()}):
		finish(); return
	_picture("spawn")
	if visual and baseline:
		tags[0].hide()
		_picture("toggle")
		tags[0].show()
	mission.interaction_committed.connect(_on_pickup)
	if not await move_to(Vector3(-1.31, 0, 14.45), "south of shield", 0.22) \
		or not await move_to(Vector3(-1.31, 0, 13.59), "close and facing shield", 0.20):
		finish(); return
	await ticks(18)
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_id") == "weapon_shield" and state.get("interaction_ready"),
		"real HUD E prompt still uses the shield interaction", {"target":state.get("target_label"),"id":state.get("interaction_id")}):
		finish(); return
	_picture("near")
	await tap_key(KEY_E)
	await ticks(86)
	var bag: Array = mission.melee.items
	check(collected == 1 and shield.taken and not shield.body.visible and snapshot() == old_profile
		and bag.filter(func(row): return row.get("id") == "shield").size() == 1,
		"one E pickup adds one shield without mission or save changes",
		{"commits":collected,"taken":shield.taken,"same_save":snapshot()==old_profile,"bag":bag})
	_picture("after")
	finish()

func _on_pickup(id: String) -> void:
	if id == "weapon_shield": collected += 1

func _picture(name: String) -> void:
	if not visual: return
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1280, height) or image.save_png(output + "-" + name + ".png") != OK:
		failures.append("missing full-size screenshot: " + name)
