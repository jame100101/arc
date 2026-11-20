extends SceneTree
## Updated for the requested Wenrexa reference: clean single-pass type,
## thin outlined surfaces and gray/dark/olive native interaction states.
var failures := 0
var assertions := 0
func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok:
		failures += 1
		push_error("FAIL|" + label)
	else: print("PASS|" + label)
func section(source: String, name: String) -> String:
	return source.get_slice("func " + name + "(", 1).get_slice("\nfunc ", 0)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/field_hud.gd")
	check(section(source, "_text").count("draw_string(") == 1, "Text uses exactly one glyph pass, no dark offset shadow")
	check(not section(source,"_text").contains("draw_string_outline"), "Existing pause typography keeps its single unoutlined glyph pass")
	for name in ["_draw_menu", "_draw_toast", "_draw_completed", "_draw_guide"]:
		check(not section(source, name).contains("_line("), name + " has no decorative rules")
	check(section(source, "_key").contains("UI.BORDER, 1,14"), "Context keys use thin outlined round reference glyphs")
	var backing_source := section(source, "_soft_backing")
	check(backing_source.contains('Color("414143"),1'), "Local lettering backing has restrained one-pixel reference border")
	check(backing_source.contains("shadow_size = 0"), "Local lettering backing explicitly has no shadow")
	check(backing_source.contains("draw_style_box") and not backing_source.contains("draw_polygon"), "Local lettering backing is a flat surface, not a feathered rim")
	var theme_source := FileAccess.get_file_as_string("res://scripts/ui/wenrexa_theme.gd")
	check(theme_source.contains("COLOR=vec4(c,1.0)"), "Menu gradient is fully opaque so world edges cannot cross text")
	var field = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(field)
	await process_frame
	await process_frame
	var hud = field.get_node("HUD")
	hud._open_menu("pause")
	var bordered := true
	for button in hud._buttons:
		for state in ["normal", "hover", "pressed", "focus"]:
			var style = button.get_theme_stylebox(state)
			bordered = bordered and style is StyleBoxFlat and style.border_width_left in [1,2] and style.border_width_right in [1,2] and style.border_width_top in [1,2] and style.border_width_bottom in [1,2]
	check(bordered, "Native menu states preserve thin reference borders")
	var first_button: Button = hud._buttons[0]
	var second_button: Button = hud._buttons[1]
	var normal_style: StyleBoxFlat = first_button.get_theme_stylebox("normal")
	var focus_style: StyleBoxFlat = first_button.get_theme_stylebox("focus")
	check(focus_style.bg_color.a > 0 and focus_style.bg_color != normal_style.bg_color, "Button focus has a distinct visible background")
	var hover_style: StyleBoxFlat = first_button.get_theme_stylebox("hover")
	var pressed_style: StyleBoxFlat = first_button.get_theme_stylebox("pressed")
	check(normal_style.bg_color.a > 0 and normal_style.bg_color.a < 1 and hover_style.bg_color != normal_style.bg_color and pressed_style.bg_color != hover_style.bg_color, "Glass controls retain transparency and distinct hover and pressed states")
	first_button.grab_focus()
	var first_focus := first_button.has_focus()
	second_button.grab_focus()
	check(first_button.focus_mode == Control.FOCUS_ALL and second_button.focus_mode == Control.FOCUS_ALL and first_focus and second_button.has_focus(), "Both menu buttons retain keyboard focus access")
	var track = hud._settings_controls[0].get_theme_stylebox("slider")
	check(track.content_margin_top + track.content_margin_bottom >= 8 and track.bg_color == Color("252527"), "Sensitivity uses the dark reference track")
	check(hud._settings_controls[0].tick_count == 16 and hud._settings_controls[0].get_theme_stylebox("focus").border_width_left == 1, "Slider retains reference ticks and visible keyboard focus")
	check(section(source, "_target").contains("_field_progress(progress,628)") and section(source,"_field_progress").contains("172*progress"), "Field hold keeps real progress in a lightweight white indicator")
	check(not source.contains("func _compass(") and section(source, "_reticle").contains('if bool(data.get("aim", false)):'), "Compass removed; focus dot is contextual")
	hud._state = {"target_visible": true, "completed": false, "extraction": 0.0}
	check(hud._should_show_target(), "Target locator is visible before extraction begins")
	hud._state.extraction = 0.4
	check(not hud._should_show_target(), "Extraction countdown suppresses overlapping target locator")
	hud._state.extraction = 0.0
	hud._state.completed = true
	check(not hud._should_show_target(), "Completed mission hides its target locator")
	hud._open_menu("")
	field.queue_free()
	await process_frame
	print("CLEAN_UI_STYLE|assertions=", assertions, "|failures=", failures)
	quit(failures)
