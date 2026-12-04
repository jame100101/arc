extends "res://tests/test_normal_sortie.gd"

const SIZES := [Vector2i(1280,720), Vector2i(1280,800), Vector2i(1920,1080), Vector2i(2560,1440)]

func layout_at(dim: Vector2i) -> bool:
	root.size = dim
	await frames(12)
	return check(Vector2i(root.get_visible_rect().size) == dim, "viewport resized", {"desired": str(dim), "actual": str(root.get_visible_rect().size)})

func group(name: String, nodes: Array) -> bool:
	var viewport := root.get_visible_rect().grow(0.1)
	var rects: Array[Rect2] = []
	var detail := {}
	var sizes_ok := true
	for node: Variant in nodes:
		if not node is Control or not node.is_visible_in_tree():
			return check(false, name + " has a missing or invisible control")
		var box: Rect2 = node.get_global_rect()
		var label := str(node.name)
		if node is Button and not node.text.is_empty(): label += ":" + node.text
		detail[label] = str(box)
		sizes_ok = sizes_ok and box.size.x >= 1.0 and box.size.y >= 1.0 and viewport.encloses(box)
		rects.append(box)
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			sizes_ok = sizes_ok and not rects[i].grow(-0.25).intersects(rects[j].grow(-0.25))
	return check(sizes_ok, name + " within viewport, no key-control overlaps", detail)

func button_labels(buttons: Array) -> bool:
	var residual := {}
	var ok := true
	for b: Button in buttons:
		var label := b.text
		if label.is_empty(): continue
		var font := b.get_theme_font("font")
		var n := b.get_theme_font_size("font_size")
		var box := b.get_theme_stylebox("normal")
		var need := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		var slack := b.size.x - box.get_content_margin(SIDE_LEFT) - box.get_content_margin(SIDE_RIGHT) - need
		residual[str(b.name)+":"+label] = snappedf(slack, 0.01)
		ok = ok and slack >= -0.01
	return check(ok, "selected menu button text fits actual font and margins", residual)

func run() -> void:
	if not check(not output.is_empty() and change_scene_to_file(MENU) == OK and await wait_scene(MENU), "normal startup menu"): finish(); return
	var lobby := current_scene
	var train := lobby.find_child("Map_training",true,false) as Button
	var start := lobby.find_child("Start",true,false) as Button
	for dim: Vector2i in SIZES:
		if not await layout_at(dim): finish(); return
		var controls: Array = lobby.map_buttons.duplicate()
		controls.append_array(lobby.character_buttons)
		controls.append(start)
		if lobby.mission_previous != null: controls.append_array([lobby.mission_previous,lobby.mission_next])
		group("lobby " + str(dim), controls)
		button_labels(controls)
	if not check(await click(train) and await click(start) and await wait_scene("res://scenes/field_run.tscn"),
		"actual scaled menu controls start Training"): finish(); return
	await ticks(28)
	var hud := current_scene.get_node("HUD")
	for dim: Vector2i in SIZES:
		if not await layout_at(dim): finish(); return
		await tap_key(KEY_ESCAPE)
		var settings: Array = hud.get("_settings_controls")
		var shown := paused and settings.size() == 3 and hud.find_child("CameraDistance",true,false) != null
		if not check(shown, "pause camera settings open " + str(dim)): finish(); return
		group("pause settings " + str(dim), settings)
		await tap_key(KEY_ESCAPE)
		if not check(not paused, "Escape resumes " + str(dim)): finish(); return
		await tap_key(KEY_TAB)
		var inventory: Control = hud.get("_inventory")
		if not check(paused and inventory.is_visible_in_tree(), "Tab opens Backpack " + str(dim)): finish(); return
		var slots: Array = [inventory.weapon_slots.main, inventory.weapon_slots.off, inventory.armor_slots.chest]
		group("Backpack main/off/chest slots " + str(dim), slots)
		await tap_key(KEY_TAB)
		if not check(not paused and not inventory.is_visible_in_tree(), "Tab resumes " + str(dim)): finish(); return
	finish()
