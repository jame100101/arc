extends "res://tests/test_floodway_input.gd"
var variant := "base"
var height := 720
var visual := false
var commit_count := 0

func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--height="): height = int(arg.trim_prefix("--height="))
		if arg.begins_with("--variant="): variant = arg.trim_prefix("--variant=")
	root.size = Vector2i(1280, height)
	visual = DisplayServer.get_name() != "headless"
	if visual: RenderingServer.render_loop_enabled = false
	if not check(change_scene_to_file(MENU) == OK and await wait_scene(MENU), "ordinary main menu"):
		finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not await _deploy():
		finish(); return
	var old_profile := snapshot()
	var shield: Dictionary = mission.melee.targets.filter(func(row): return row.id == "weapon_shield")[0]
	var tags: Array[Node] = shield.body.find_children("*", "Label3D", false, false)
	var has_tag: bool = tags.size() == 1 and tags[0].text.begins_with("棱面盾")
	if not check(has_tag == (variant == "base"), "only the targeted Floodway billboard differs",
		{"tag":has_tag,"body":str(shield.body.global_position),"reach":str(shield.point),"camera":str(root.get_camera_3d().global_transform)}):
		finish(); return
	_picture("spawn")
	if visual and has_tag:
		tags[0].hide()
		_picture("single-toggle")
		tags[0].show()
	mission.interaction_committed.connect(_receive)
	if not await _grounded(-1.31, 14.45, "south of shield") or not await _grounded(-1.31, 13.59, "close and facing shield"):
		finish(); return
	await ticks(18)
	var state: Dictionary = mission.get_ui_state()
	if not check(state.get("interaction_id") == "weapon_shield" and state.get("interaction_ready"), "same field HUD prompt is ready",
		{"text":state.get("interaction_label", state.get("interaction_name")),"state":state.get("target_label"),"camera":str(root.get_camera_3d().global_transform)}):
		finish(); return
	_picture("near")
	await tap_key(KEY_E)
	await ticks(86)
	check(commit_count == 1 and shield.taken and not shield.body.visible and snapshot() == old_profile,
		"one E tap acquires one shield without mission or save changes", {"commits":commit_count,"items":mission.melee.items.size()})
	_picture("after")
	finish()

func _receive(id: String) -> void:
	if id == "weapon_shield": commit_count += 1

func _picture(name: String) -> void:
	if not visual: return
	RenderingServer.force_draw()
	var im := root.get_texture().get_image()
	if im.get_size() != Vector2i(1280, height) or im.save_png(output + "-" + name + ".png") != OK:
		failures.append("bad pixels for " + name)
