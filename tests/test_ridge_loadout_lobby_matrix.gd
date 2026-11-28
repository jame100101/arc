extends "res://tests/test_ridge_loadout_choice.gd"
const SIZES := [Vector2i(1280,720), Vector2i(1280,800), Vector2i(1920,1080), Vector2i(2560,1440)]
var matrix_dir := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--matrix-capture="): matrix_dir = arg.trim_prefix("--matrix-capture=")
	super._initialize()

func _matrix_shot(label: String, size: Vector2i) -> bool:
	if matrix_dir.is_empty(): return true
	RenderingServer.force_draw()
	var frame := root.get_texture().get_image()
	return check(frame != null and frame.get_size() == size and frame.save_png(matrix_dir.path_join(label+".png")) == OK,
		"actual viewport capture: " + label)

func _loadout_bounds(size: Vector2i, label: String) -> bool:
	var m := current_scene
	var b := _choice()
	var viewport := root.get_visible_rect()
	var r := b.get_global_rect()
	if not check(Vector2i(viewport.size) == size and b.is_visible_in_tree() and viewport.encloses(r)
		and b.get_minimum_size().x <= b.size.x and b.get_minimum_size().y <= b.size.y,
		"choice and full text fit " + label, {"viewport":str(viewport),"rect":str(r),"text":b.text}): return false
	var neighbors: Array = [m.status_label,m.operation_line,m.title_label,m.description_label,m.start_button,m.quit_button,m.mission_next,m.mission_previous]
	neighbors.append_array(m.character_buttons)
	neighbors.append_array(m.map_buttons)
	for node in neighbors:
		if not node.is_visible_in_tree(): continue
		var neighbor: Rect2 = node.get_global_rect()
		if not viewport.encloses(neighbor) or r.intersects(neighbor):
			return check(false, "eligible choice or neighbor clips/overlaps " + label, {"neighbor":str(node.name),"rect":str(neighbor)})
	return check(true, "choice does not overlap the visible lobby controls " + label)

func run() -> void:
	root.size = SIZES[0]
	if not matrix_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless" and not DirAccess.dir_exists_absolute(matrix_dir)
			and DirAccess.make_dir_recursive_absolute(matrix_dir) == OK,"fresh renderer/output"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU),"configured real menu opened"): finish(); return
	campaign = root.get_node("ArcCampaign")
	var original := snapshot()
	if not check(count_entitlement() == 1 and original.get("active",{}).is_empty() and not _choice_visible(),
		"earned entitlement, clear profile, and no chooser outside optional contract"): finish(); return
	if not await _select_optional() or not _label_contains(LABEL_BASIC): finish(); return
	for carry in [false,true]:
		if carry and not await _button_focus_chain(): finish(); return
		for size in SIZES:
			root.size = size
			await frames(14)
			var label := ("carry-" if carry else "basic-") + str(size.y)
			if not _loadout_bounds(size,label) or not _matrix_shot(label,size): finish(); return
		root.size = SIZES[0]
		await frames(12)
	if not check(snapshot() == original and _label_contains(LABEL_PULSE),
		"resizing and real keyboard selection did not change durable progress"): finish(); return
	if not await _launch_side(PULSE) or not await _issue_and_equip(): finish(); return
	var p := snapshot()
	if not check(p.get("receipts",{}) == original.get("receipts",{}) and p.get("stash",{}) == original.get("stash",{}),
		"carried equip does not create new ownership or settlement"): finish(); return
	await frames(18)
	_matrix_shot("carry-equipped-720",SIZES[0])
	finish()
