extends SceneTree
## Renders the real startup menu at two aspect ratios and checks the compact
## control group at two larger design resolutions without needing a 4K desktop.
var _dir := ""
var _baseline := false
var _failed := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): _dir = arg.trim_prefix("--dir=")
		if arg == "--baseline": _baseline = true
	_run.call_deferred()

func _run() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	for _i in 10: await process_frame
	var m := current_scene
	for size in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		root.size = size
		for _i in 8: await process_frame
		var visible: Rect2 = root.get_visible_rect()
		if not _baseline:
			var all: Array[Button] = [m.map_buttons[0], m.map_buttons[1], m.character_buttons[0], m.character_buttons[1], m.start_button, m.quit_button]
			for i in all.size():
				var a := all[i].get_global_rect()
				if not visible.encloses(a): _failed = true
				for j in range(i + 1, all.size()):
					if a.intersects(all[j].get_global_rect()): _failed = true
			if m.title_label.position.x != m.operation_line.position.x or m.description_label.position.x != m.operation_line.position.x or m.start_button.position.x != m.operation_line.position.x:
				_failed = true
			if not m.start_button.has_focus() or m.selection_summary.visible: _failed = true
		print("MENU_RECT|", size, "|", visible, "|", not _failed)
		if size.x != 1280 or _dir.is_empty() or DisplayServer.get_name() == "headless": continue
		RenderingServer.force_draw()
		var image := root.get_texture().get_image()
		if image.get_size() != size or image.save_png("%s/%dx%d.png" % [_dir, size.x, size.y]) != OK: _failed = true
	quit(1 if _failed else 0)
