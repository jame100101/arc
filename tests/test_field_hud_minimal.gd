extends SceneTree
## Minimal-HUD contracts plus runtime proof that the field scene cannot make sound.
class HUDProbe extends "res://scripts/ui/field_hud.gd":
	var captured: Array[String] = []
	func _text(_pos: Vector2, content: String, _size: int = 16, _color: Color = PAPER, _latin_flag := false) -> void:
		captured.append(content)
	func _soft_backing(_rect: Rect2) -> void:
		pass
var failures := 0
var assertions := 0
func check(ok: bool, label: String) -> void:
	assertions += 1
	if ok:
		print("PASS|", label)
	else:
		failures += 1
		push_error("FAIL|" + label)
func _initialize() -> void:
	run.call_deferred()
func has_audio(node: Node) -> bool:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		return true
	for child in node.get_children():
		if has_audio(child): return true
	return false
func run() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/ui/field_hud.gd")
	for removed in ["func _compass(", "func _edge_shading(", "SECTOR", "OPERATOR", "GREYBOX", "回收背包", "行动路线"]:
		check(not source.contains(removed), "Removed redundant display: " + removed)
	var probe := HUDProbe.new()
	probe._state = {"step": 0}
	probe._draw_mission(0, false, 0)
	check(probe.captured.size() == 1, "Mission block avoids duplicate cargo row while person status is visible")
	check(probe.captured[0] == "搜集物资与动力电池", "Compact mission block shows accurate initial objective")
	probe.captured.clear()
	probe._status_visible = false
	probe._state = {"step": 2}
	probe._draw_mission(2, false, 2)
	check(probe.captured == ["前往撤离区", "物资 2/2    电池 已接入"], "Powered mission preserves actual supplies and spent-cell status")
	probe.captured.clear()
	probe._on_interaction_committed("battery")
	probe._draw_mission(1, true, 0)
	check(probe.captured.size() == 2 and probe.captured[1].begins_with("动力电池"), "Pickup confirmation replaces status instead of adding another popup")
	probe.captured.clear()
	probe._draw_completed()
	check(probe.captured.size() == 2 and probe.captured[1].contains("Enter"), "Completion keeps outcome and restart control only")
	probe.free()
	var field = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(field)
	await process_frame
	await process_frame
	check(not field.has_node("FieldAudio") and not has_audio(field), "Field scene has no audio source at startup")
	var hud = field.get_node("HUD")
	for id in ["supply_a", "supply_b", "battery", "console"]:
		field.interaction_committed.emit(id)
	field.mission_completed.emit()
	field.player.landed.emit(7.0, 2)
	hud._open_menu("pause")
	check(not has_audio(field), "Pickup, power, completion, landing and menu events do not create audio")
	check(hud._buttons.size() == 2 and hud._settings_controls.size() == 2, "Simplified pause keeps both actions and real camera settings")
	hud._open_menu("inventory")
	check(hud._inventory.visible and is_instance_valid(hud._inventory.close_button) and hud._settings_controls.is_empty(), "Inventory has dedicated close action without settings clutter")
	hud._guide = true
	hud._restart()
	check(not paused and hud._menu.is_empty(), "Restart closes menus and resumes simulation")
	check(hud._toast_remaining == 0.0 and hud._toast.is_empty() and not hud._guide, "Restart clears stale pickup confirmation and optional guide")
	check(not has_audio(field), "Restart does not recreate audio")
	field.queue_free()
	await process_frame
	print("MINIMAL_UI_RESULT|assertions=%d|failures=%d" % [assertions, failures])
	quit(1 if failures else 0)
