extends SceneTree
const IDS := ["training", "pine_forest", "pine_relay", "pine_survey", "depot_yard", "floodway", "ridge_outpost", "ridge_signal_cache"]
const WORDS := [[], ["物资","电池","撤离点"], ["北侧中继","记录","南营"], ["东坡","两点","北侧"], ["闸门供电","清单","北口"], ["高桥","东侧低桥","退水","北岸"], ["中继","传完","北侧"], ["干扰源","下载档案","北侧"]]
var checks := 0
var failures := 0
func _initialize() -> void:
	go.call_deferred()
func check(ok: bool, title: String) -> void:
	checks += 1
	failures += int(not ok)
	print(("PASS|" if ok else "FAIL|") + title)
func frames(count: int) -> void:
	for i in count:
		await process_frame
func press(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	for is_pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = is_pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if is_pressed else 0
		root.push_input(event)
func go() -> void:
	var target := OS.get_environment("ARC_OUTPUT")
	var candidate := OS.get_environment("ARC_CANDIDATE") == "1"
	change_scene_to_file("res://scenes/front_menu.tscn")
	await frames(5)
	var menu := current_scene
	if menu.entries.size() != IDS.size():
		push_error("Expected an earned profile with all mission rows")
		quit(1)
		return
	check(menu.selected == 0, "training default")
	for i in IDS.size():
		if i == 1:
			press(menu.map_buttons[1])
		elif i == 2:
			press(menu.map_buttons[2])
		elif i > 2:
			press(menu.mission_next)
		await frames(15)
		check(menu.selected == i and menu.entries[i].id == IDS[i], "ordinary menu input " + IDS[i])
		var label: Label = menu.description_label
		check(label.visible == (i > 0) and label.text == menu.entries[i].description, "correct visible objective " + IDS[i])
		if i > 0 and candidate:
			for word in WORDS[i]:
				check(label.text.contains(word), IDS[i] + " keeps " + word)
			check(label.get_line_count() == 1 and label.get_visible_line_count() == 1, "one visible line " + IDS[i])
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var pic := root.get_texture().get_image()
			check(pic != null and pic.save_png(target.path_join(IDS[i] + ".png")) == OK, "capture " + IDS[i])
	press(menu.mission_previous)
	await frames(2)
	check(menu.selected == 6 and not menu.loading and menu.start_button.is_visible_in_tree(), "back navigation; no inadvertent launch")
	print("MENU_OBJECTIVE_RESULT|%d|%d" % [checks, failures])
	quit(int(failures > 0))
