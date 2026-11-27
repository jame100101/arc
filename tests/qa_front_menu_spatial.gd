extends "res://tests/test_normal_sortie.gd"
## The configured entry, a normal six-clear profile and actual menu input.
const NamedMaps = preload("res://scripts/campaign/mission_catalog.gd")
var _visual := false
var _base := false

func run() -> void:
	_visual = DisplayServer.get_name() != "headless"
	_base = "--baseline" in OS.get_cmdline_user_args()
	var path := str(ProjectSettings.get_setting("application/run/main_scene"))
	root.size = Vector2i(1280,720)
	if not check(path == MENU and change_scene_to_file(path) == OK and await wait_scene(MENU), "configured front menu opens"):
		finish(); return
	campaign = root.get_node("ArcCampaign")
	var m := current_scene
	var initial := snapshot()
	if not check(initial.get("receipts", {}).size() == 6 and initial.get("active", {}).is_empty()
		and m.start_button.has_focus() and m.selected == 0, "six-clear profile opens the original training entry with focus"):
		finish(); return
	if not _base and not check(m.description_label.text.is_empty() and not m.description_label.visible
		and m.operation_line.text.is_empty() and m.status_label.text == "主线 6/6 已完成",
		"training has no redundant introduction and campaign status has one line"):
		finish(); return
	if not await _shot("training-720"): return
	if not check(await click(get_button_named("Map_pine_forest")) and m.entries[m.selected].id == "pine_forest",
		"usual pointer selects the first story operation"): finish(); return
	if not await _shot("pine-720"): return
	if not _base:
		if not check(m.operation_line.text.contains("01 / 06") and m.title_label.text == "松林溪谷"
			and m.backdrop.texture.resource_path.ends_with("pine_forest.png")
			and not m.selection_summary.visible,
			"the actual selected chapter owns the real environment illustration"): finish(); return
		for res in [Vector2i(1280,800),Vector2i(1920,1080),Vector2i(2560,1440)]:
			root.size = res
			await frames(12)
			if not _bounds(m,res): finish(); return
			if not await _shot("pine-"+str(res.y)): return
		root.size = Vector2i(1280,720)
		await frames(12)
	if not check(await click(get_button_named("Map_campaign")) and m.entries[m.selected].id == "pine_relay",
		"real chapter carousel opens on the same unlocked mission"): finish(); return
	for wanted in ["pine_survey","depot_dispatch","floodway_transit","ridge_relay_defense","ridge_signal_cache"]:
		if not check(await click(get_button_named("MissionNext")) and m.entries[m.selected].mission_id == wanted,
			"carousel advances normally to " + wanted): finish(); return
		if not _base:
			var expected := {"depot_dispatch":"depot_yard.jpg","floodway_transit":"floodway.jpg",
				"ridge_relay_defense":"ridge_outpost.png","ridge_signal_cache":"ridge_outpost.png"}.get(wanted, "pine_forest.png") as String
			if not check(m.backdrop.texture != null and m.backdrop.texture.resource_path.ends_with(expected),
				"lookup uses the correct authored map art for " + wanted): finish(); return
		if not _base and wanted == "floodway_transit":
			if not check(m.description_label.text.contains("东侧低桥等退水") and m.description_label.text.contains("北岸撤离"),
				"short copy retains the flood timing and evacuation constraints"): finish(); return
		if not await _shot(wanted): return
	if not check(snapshot() == initial, "navigation and scene art do not write or change progress"): finish(); return
	if not _base:
		if not check(m.operation_line.text.begins_with("支线") and m.title_label.text == "干扰源回收"
			and m.description_label.text.ends_with("北侧撤离。") and _bounds(m,Vector2i(1280,720)),
			"long optional label has aligned readable hierarchy"): finish(); return
		# Real confirm goes to the selected map; cancel is covered independently.
		m.start_button.grab_focus()
		await tap_key(KEY_ENTER)
		check(await wait_scene("res://scenes/maps/ridge_outpost.tscn")
			and snapshot().get("active", {}).get("mission_id") == NamedMaps.RIDGE_SIDE_ID,
			"Enter opens the actual selected optional mission")
	finish()

func _bounds(m: Node, res: Vector2i) -> bool:
	var visible := root.get_visible_rect()
	var all: Array = [m.operation_line,m.title_label,m.description_label,m.status_label,m.start_button,m.quit_button]
	all.append_array(m.map_buttons)
	all.append_array(m.character_buttons)
	all.append_array([m.mission_next,m.mission_previous])
	for i in all.size():
		if not visible.encloses(all[i].get_global_rect()):
			return check(false, "viewport clips " + str(all[i]) + " at " + str(res))
		for j in range(i+1,all.size()):
			if all[i].get_global_rect().intersects(all[j].get_global_rect()):
				return check(false, "visible elements overlap at " + str(res), {"a":str(all[i].get_global_rect()),"b":str(all[j].get_global_rect())})
	return check(m.start_button.position.x == m.title_label.position.x and m.title_label.position.x == m.description_label.position.x,
		"left control groups and right launch block fit " + str(res))

func _shot(name: String) -> bool:
	if not _visual: return true
	await frames(18)
	RenderingServer.force_draw()
	var im := root.get_texture().get_image()
	if im == null or im.get_size() != Vector2i(root.get_visible_rect().size) or im.save_png(output + "-" + name + ".png") != OK:
		check(false, "cannot capture " + name)
		finish()
		return false
	return true
