extends SceneTree
## Count accepted UI instances at their insertion point. Uses normal map entry
## and the HUD's input path; neither timing nor object identity is inferred.
var built := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	var release := event.duplicate() as InputEventKey
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame
	await process_frame

func run() -> void:
	change_scene_to_file("res://scenes/field_run.tscn")
	await process_frame
	await process_frame
	var hud := current_scene.get_node("HUD")
	var controls: Node = current_scene.get_node("FieldControls")
	var surface := hud.get_node("FieldInstruments") as Control
	surface.child_entered_tree.connect(func(child: Node):
		if child.name == &"CameraDistance":
			built += 1)
	await key(KEY_ESCAPE)
	check(built == 1, "Opening pause constructs the camera slider once (actual %d)" % built)
	check(paused and controls.menu_open and surface.get_node_or_null("CameraDistance") is HSlider,
		"Pause shows settings with gameplay paused")
	var owner := root.gui_get_focus_owner() as Button
	check(owner != null and owner.text == "继续行动", "Default focus remains on Resume")
	await key(KEY_TAB)
	check(paused and controls.menu_open and hud.get_node("WenrexaInventory").visible
		and surface.get_node_or_null("CameraDistance") == null, "Tab switches pause to backpack")
	await key(KEY_TAB)
	check(not paused and not controls.menu_open and not hud.get_node("WenrexaInventory").visible,
		"Closing backpack resumes gameplay")
	await key(KEY_ESCAPE)
	check(built == 2, "Reopening pause adds one new slider (actual %d)" % built)
	await key(KEY_ESCAPE)
	check(not paused and surface.get_node_or_null("CameraDistance") == null,
		"Closing pause removes settings and resumes gameplay")
	quit(1 if failures else 0)
