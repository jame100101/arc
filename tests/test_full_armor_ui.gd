extends "res://tests/test_full_armor_system.gd"
## Render-backend smoke test. Full set is a direct fixture, then actual synthetic
## native button clicks verify UI routing, selected drop, and broken/empty states.
func run() -> void:
	root.size = Vector2i(1280,720)
	Engine.physics_ticks_per_second = 60
	captures = true
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	armor = mission.armor
	hud = mission.get_node("HUD")
	inventory = hud._inventory
	vitals = mission.get_node("FieldVitals")
	await physics(8)
	fill_fixture()
	await tap(KEY_TAB)
	check(paused and inventory.visible,"Rendered backpack pauses gameplay")
	for slot in Catalog.SLOTS:
		await click_control(inventory.armor_slots[slot])
		check(inventory.selected_armor_slot == slot and armor.selected_slot == slot,"Rendered native button selects "+slot)
		check(inventory.armor_slot_arts[slot].visible and not inventory.armor_drop.disabled,"Rendered selected slot has icon and enabled drop: "+slot)
	await capture("full_armor_backpack_720")
	await click_control(inventory.armor_drop)
	await physics(2)
	check(not armor.equipment.boots.equipped and armor.equipment.chest.equipped,"Rendered drop removes selected boots and preserves chest")
	check(not paused and not inventory.visible,"Rendered successful drop restores gameplay")
	await tap(KEY_TAB)
	check(inventory.armor_drop.disabled and not inventory.armor_slot_arts.boots.visible,"Rendered dropped selection shows empty slot and disabled action")
	await capture("full_armor_empty_boots_720")
	await tap(KEY_TAB)
	fill_fixture()
	armor.absorb_damage(100000)
	mission.state_changed.emit(mission.get_ui_state())
	await tap(KEY_TAB)
	await click_control(inventory.armor_slots.chest)
	check(inventory.selected_info.text.contains("已损坏") and inventory.selected_info.text.contains("0%"),"Rendered broken armor shows zero protection")
	await capture("full_armor_broken_720")
	await tap(KEY_TAB)
	print("FULL_ARMOR_UI_SUMMARY|checks=%d|failures=%d|display=%s" % [checks,failures,DisplayServer.get_name()])
	quit(1 if failures else 0)
