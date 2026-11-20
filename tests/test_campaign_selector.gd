extends "res://tests/test_normal_sortie.gd"
## Presentation fixture supplies four additional choices, not live goal progression.
## All layout and input are the production menu; no fixture entries write profile.
const EXTENDED_MENU_SRC := """
extends "res://scripts/menu/front_menu.gd"
func _available_entries(unlocked: Array) -> Array:
	var items := super._available_entries(unlocked + ["pine_relay"])
	for i in range(3, 7):
		var entry: Dictionary = items[2].duplicate(true)
		entry["id"] = "qa_action_%d" % i
		entry["mission_id"] = entry.id
		entry["title"] = "松林溪谷 · 验证行动 %d" % i
		items.append(entry)
	return items

"""

func run() -> void:
	root.size = Vector2i(1280, 720)
	var variant_script := GDScript.new()
	variant_script.source_code = EXTENDED_MENU_SRC
	if not check(variant_script.reload() == OK, "Current production menu compiled with test catalog override"):
		finish()
		return
	var menu: Control = variant_script.new()
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(menu)
	await frames(6)
	var row := menu.find_child("Map_campaign", true, false) as Button
	var prev: Button = menu.mission_previous
	var next: Button = menu.mission_next
	if not check(menu.map_buttons.size() == 3 and menu.entries.size() == 7 and row != null and prev != null and next != null, "Seven entries occupy only three fixed map rows with bounded controls"):
		finish()
		return
	var gap := Rect2(96, 467, 500, 41)
	var ok := true
	var buttons: Array[Button] = [row, prev, next]
	for i in buttons.size():
		var rect := buttons[i].get_rect()
		ok = ok and gap.encloses(rect)
		for j in range(i + 1, buttons.size()):
			ok = ok and not rect.intersects(buttons[j].get_rect())
	check(ok, "Campaign controls stay inside original compact row and never overlap")
	check(await click(row) and menu.selected == 2 and menu.visible_mission_index == 2, "Pointer selects the legitimate first extra campaign mission")
	check(await click(next) and menu.selected == 3 and menu.visible_mission_index == 3 and menu.title_label.text == menu.entries[3].title, "Next pointer updates the selection and preview title")
	check(root.gui_get_focus_owner() == next, "Pressed navigation control receives keyboard focus")
	await tap_key(KEY_TAB)
	check(root.gui_get_focus_owner() == menu.character_buttons[0], "Tab goes to original character controls")
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_TAB
		event.physical_keycode = KEY_TAB
		event.shift_pressed = true
		event.pressed = down
		Input.parse_input_event(event)
		await frames(3)
	check(root.gui_get_focus_owner() == next, "Reverse tab returns to campaign control")
	await tap_key(KEY_ENTER)
	check(menu.selected == 4 and menu.visible_mission_index == 4, "Keyboard activates the focused next control")
	check(await click(menu.map_buttons[1]) and menu.selected == 1, "Original Forest button remains selectable")
	check(await click(row) and menu.selected == 4, "Returning to compact row chooses the visible entry, not a stale list index")
	for i in range(3):
		await click(next)
	check(menu.selected == 2 and menu.visible_mission_index == 2, "Last unlocked entry wraps to first")
	check(await click(prev) and menu.selected == 6 and menu.visible_mission_index == 6, "Previous wraps to last unlocked entry")
	check(root.get_node("ArcCampaign").snapshot().get("active", {}).is_empty(), "Presentation fixture does not attempt to deploy synthetic missions")
	finish()
