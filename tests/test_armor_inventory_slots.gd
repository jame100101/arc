extends SceneTree
var inv: Control
var checks := 0
var failures := 0
var selected_events: Array[String] = []
var dropped_events: Array[String] = []
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|") + title)
func frames(n := 2) -> void:
	for i in n: await process_frame
func click(node: Button) -> void:
	var p := node.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await frames()
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		Input.parse_input_event(event)
		await frames()
func run() -> void:
	root.size = Vector2i(2560,1440)
	inv = load("res://scripts/ui/wenrexa_inventory.gd").new()
	root.add_child(inv)
	inv.armor_slot_selected.connect(func(slot: String): selected_events.append(slot))
	inv.armor_drop_requested.connect(func(slot: String): dropped_events.append(slot))
	await frames(4)
	check(inv.armor_slots.size() == 9 and inv.armor_slot_arts.size() == 9, "Nine real armor buttons and original icon controls")
	check(inv.armor_slot == inv.armor_slots.chest and inv.armor_slot_art == inv.armor_slot_arts.chest, "Chest compatibility aliases point to chest only")
	check(inv.items.size() == 23 and inv.cells.size() == 252, "Existing demo inventory layout and 23 items unchanged")
	check(inv.armor_drop.disabled and inv.armor_summary.text.contains("0/9"), "Empty state safe and drop disabled")
	var slots := {}
	for slot in inv.ARMOR_SLOT_NAMES:
		slots[slot] = {"equipped":true,"name":"测试" + str(inv.ARMOR_SLOT_NAMES[slot]),"durability":37,"max_durability":90,"absorption":0.05,"broken":false}
	var state := {"armor":{"slots":slots,"selected_slot":"chest","equipped_count":9,"total_durability":333,"total_max_durability":810,"total_absorption":0.45}}
	inv.set_field_state(state)
	check(inv.armor_summary.text.contains("9/9") and inv.armor_summary.text.contains("333/810") and inv.armor_summary.text.contains("45.0%"), "Summary uses authoritative aggregate state")
	for slot in inv.ARMOR_SLOT_NAMES:
		check(inv.armor_slot_arts[slot].visible and inv.armor_slot_labels[slot].text == "已装37/90", "Equipped status and durability: " + str(slot))
		await click(inv.armor_slots[slot])
		check(inv.selected_armor_slot == slot and selected_events.back() == slot and inv.selected_info.text.contains(str(slots[slot].name)), "Native click selects real slot and exact details: " + str(slot))
		check(inv.armor_drop.text.contains(str(slots[slot].name)) and not inv.armor_drop.disabled, "Drop button names only selected item: " + str(slot))
		await click(inv.armor_drop)
		check(dropped_events.back() == slot, "Drop button emits exact selected slot: " + str(slot))
	state.armor.selected_slot = "helmet"
	state.armor.slots.helmet.durability = 0
	state.armor.slots.helmet.broken = true
	state.armor.total_absorption = 0.40
	inv.set_field_state(state)
	check(inv.armor_slot_labels.helmet.text == "损坏0/90" and inv.armor_slot_arts.helmet.visible and not inv.armor_drop.disabled, "Broken armor remains visibly equipped and droppable")
	check(inv.selected_info.text.contains("不再减伤") and inv.selected_info.text.contains("40.0%"), "Selected details track durability and total reduction changes")
	state.armor.slots.helmet.equipped = false
	inv.set_field_state(state)
	check(inv.armor_drop.disabled and inv.armor_slot_labels.helmet.text == "空" and not inv.armor_slot_arts.helmet.visible, "Selected slot immediately clears after drop")
	var before := dropped_events.size()
	inv._request_armor_drop()
	check(dropped_events.size() == before, "Empty slot cannot emit drop even through repeated action")
	await click(inv.canvas.get_node("Equipment_Ruby_ring"))
	check(inv.selected_info.text.contains("示例") and inv.selected_info.text.contains("不计入 9"), "Ring click explicitly identifies sample equipment")
	state.armor.total_absorption = 0.35
	inv.set_field_state(state)
	check(inv.selected_info.text.contains("示例装备展示槽"), "Live armor refresh does not overwrite sample details")
	inv.select_item(0)
	state.armor.total_absorption = 0.3
	inv.set_field_state(state)
	check(inv.selected_info.text.begins_with("Amber tonic"), "Live armor refresh does not overwrite selected inventory item")
	inv._show_abilities()
	state.armor.total_absorption = 0.25
	inv.set_field_state(state)
	check(inv.selected_info.text.begins_with("ABILITIES"), "Live armor refresh does not overwrite ability guide")
	inv.select_armor_slot("legs")
	state.armor.selected_slot = "legs"
	state.inventory_manifest = [{"field_id":"supply_a","name":"物资 A","kind":"supply"}]
	inv.set_field_state(state)
	check(inv.selected_info.text.contains("测试护腿") and inv.field_item_count() == 1, "Manifest changes preserve real armor selection details")
	inv.hide()
	inv.show()
	check(inv.selected_info.text.contains("测试护腿"), "Close and reopen restores selected armor details")
	inv.set_field_state({"armor":{"equipped":true,"name":"旧胸甲","durability":140,"max_durability":180,"absorption":0.4}})
	inv.select_armor_slot("chest")
	check(inv.armor_slot_art.visible and inv.armor_slot_label.text.contains("140/180") and inv.selected_info.text.contains("旧胸甲"), "Legacy chest-only state remains supported")
	inv.set_field_state({})
	check(inv.armor_drop.disabled and not inv.armor_slot_art.visible and inv.armor_summary.text.contains("0/9"), "Returning to completely empty state clears stale equipment")
	check(inv.status_line.text.contains("9 个实际护甲槽"), "Footer distinguishes all nine real slots from samples")
	print("ARMOR_UI_RESULT|checks=%d|failures=%d" % [checks,failures])
	quit(1 if failures else 0)
