extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	root.size = Vector2i(1920,1080)
	var inv: Control = load("res://scripts/ui/wenrexa_inventory.gd").new()
	root.add_child(inv)
	await process_frame
	var slots := {}
	for slot in inv.ARMOR_SLOT_NAMES:
		var capacity: int = load("res://scripts/game/armor_catalog.gd").entry(slot).max_durability
		slots[slot] = {"equipped":true,"name":"野战" + str(inv.ARMOR_SLOT_NAMES[slot]),"durability":capacity,"max_durability":capacity,"absorption":0.4,"broken":false}
	inv.set_field_state({"armor":{"slots":slots,"selected_slot":"helmet","equipped_count":9,"total_durability":1620,"total_max_durability":1620,"total_absorption":0.75},"player_stats":{"health":100,"max_health":100,"energy":100,"max_energy":100}})
	inv.select_armor_slot("helmet")
	await process_frame
	var failures := 0
	for slot in inv.armor_slot_labels:
		var l: Label = inv.armor_slot_labels[slot]
		var b: Button = inv.armor_slots[slot]
		if l.position.x + l.size.x > b.size.x or l.position.y + l.size.y > b.size.y:
			print("FAIL|slot label exceeds button: %s label=%s button=%s" % [slot,l.get_rect(),b.size])
			failures += 1
	print("LAYOUT|summary=%s|details=%s|footer=%s" % [inv.armor_summary.size,inv.selected_info.size,inv.status_line.size])
	if inv.armor_summary.size.x > 634 or inv.selected_info.size.y > 234 or inv.status_line.size.x > 2264:
		failures += 1
	print("ARMOR_TEXT_FIT|failures=%d" % failures)
	quit(failures)
