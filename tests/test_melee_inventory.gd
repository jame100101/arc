extends SceneTree
## Canonical-state UI contract, occupancy, real slot routing, and legacy armor.
var inv: Control
var checks := 0
var failures := 0
var equipped: Array[String] = []
var stowed: Array[String] = []
var moves: Array[Dictionary] = []
var grip_count := 0
var state: Dictionary
func _initialize() -> void: run.call_deferred()
func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|")+title)
func frames(count := 2) -> void:
	for i in count: await process_frame
func fixture() -> Dictionary:
	var records: Array = []
	var spans := {"sword":Vector2i(1,4),"axe":Vector2i(2,3),"spear":Vector2i(1,6),"shield":Vector2i(2,3)}
	var positions := {"sword":Vector2i(0,0),"axe":Vector2i(2,0),"spear":Vector2i(4,0),"shield":Vector2i(6,0)}
	for kind in ["sword","axe","spear","shield"]:
		records.append({"id":kind,"kind":kind,"name":str(inv.WEAPON_NAMES[kind]),"span":spans[kind],"grid":3,"cell":positions[kind],"equipped":false})
	return {"melee":{"items":records,"main_hand":"","off_hand":"","two_handed":false,"phase":"idle"}}
func run() -> void:
	root.size = Vector2i(1920,1080)
	inv = load("res://scripts/ui/wenrexa_inventory.gd").new()
	root.add_child(inv)
	await frames(4)
	inv.weapon_equip_requested.connect(func(kind: String): equipped.append(kind))
	inv.weapon_stow_requested.connect(func(hand: String): stowed.append(hand))
	inv.weapon_move_requested.connect(func(id: String, grid: int, cell: Vector2i): moves.append({"id":id,"grid":grid,"cell":cell}))
	inv.weapon_grip_requested.connect(func(): grip_count += 1)
	check(inv.items.size() == 23, "No invented weapon items before canonical state arrives")
	check(inv.armor_slots.size() == 9 and inv.cells.size() == 252 and inv.grids.size() == 6, "Original nine armor slots and reference grid layout preserved")
	state = fixture()
	inv.set_field_state(state)
	check(inv.items.size() == 27 and inv.weapon_pack_label.text.contains("22/60"), "Four canonical weapons occupy 22 real backpack cells")
	var sword: int = inv.weapon_item_index("sword")
	var axe: int = inv.weapon_item_index("axe")
	var spear: int = inv.weapon_item_index("spear")
	var shield: int = inv.weapon_item_index("shield")
	for spec in [[sword,Vector2i(1,4)],[axe,Vector2i(2,3)],[spear,Vector2i(1,6)],[shield,Vector2i(2,3)]]:
		check(inv.items[spec[0]].span == spec[1], "Canonical footprint: "+str(inv.items[spec[0]].kind))
	check(inv.item_at(3,Vector2i(0,3)) == sword and inv.item_at(3,Vector2i(4,5)) == spear, "Every occupied cell resolves to its actual weapon")
	check(not inv.can_place(axe,3,Vector2i(3,2)), "Overlap with spear rejected")
	check(not inv.can_place(spear,3,Vector2i(9,1)), "Long spear out of bounds rejected")
	check(not inv.can_place(shield,3,Vector2i(9,3)) and not inv.can_place(shield,3,Vector2i(-1,0)), "Horizontal and negative bounds rejected")
	check(not inv.can_place(0,3,Vector2i(9,5)) and not inv.can_place(sword,1,Vector2i.ZERO), "Weapon and sample containers cannot desynchronize canonical occupancy")
	check(inv.can_place(axe,3,Vector2i(8,3)), "Two-by-three weapon fits six genuinely free cells")
	var old_cell: Vector2i = inv.items[axe].cell
	check(inv.move_item(axe,3,Vector2i(8,3)), "Valid weapon move emits request")
	check(moves.size() == 1 and moves[0] == {"id":"axe","grid":3,"cell":Vector2i(8,3)}, "Move request carries stable ID and exact placement")
	check(inv.items[axe].cell == old_cell, "UI does not invent optimistic weapon state")
	state.melee.items[1].cell = Vector2i(8,3)
	inv.set_field_state(state)
	check(inv.item_at(3,Vector2i(9,5)) == axe and inv.item_at(3,Vector2i(2,0)) == -1, "Authoritative move refresh releases old cells and claims entire footprint")
	inv.select_item(sword)
	check(inv.weapon_action.visible and not inv.armor_drop.visible and inv.selected_info.text.contains("1 × 4"), "Weapon selection exposes real actions and footprint")
	inv.weapon_action.pressed.emit()
	check(equipped.back() == "sword", "Equip button emits actual weapon kind")
	var spear_cell: Control = inv.canvas.get_node("Cell_3_4_0")
	var double_click := InputEventMouseButton.new()
	double_click.pressed = true; double_click.button_index = MOUSE_BUTTON_LEFT; double_click.double_click = true
	spear_cell.gui_input.emit(double_click)
	check(equipped.back() == "spear", "Native cell double-click routes equip")
	var main_slot: Control = inv.weapon_slots.main
	var off_slot: Control = inv.weapon_slots.off
	check(main_slot._can_drop_data(Vector2.ZERO,{"inventory_item":axe}) and not main_slot._can_drop_data(Vector2.ZERO,{"inventory_item":shield}), "Main hand accepts weapon but rejects shield")
	check(off_slot._can_drop_data(Vector2.ZERO,{"inventory_item":shield}) and not off_slot._can_drop_data(Vector2.ZERO,{"inventory_item":sword}), "Offhand accepts shield but rejects primary weapon")
	main_slot._drop_data(Vector2.ZERO,{"inventory_item":axe})
	check(equipped.back() == "axe", "Drag onto main slot emits real equip")
	state.melee.main_hand = "sword"; state.melee.off_hand = "shield"
	state.melee.items[0].equipped = true; state.melee.items[0].grid = -1
	state.melee.items[3].equipped = true; state.melee.items[3].grid = -1
	inv.set_field_state(state)
	check(inv.item_at(3,Vector2i(0,0)) == -1 and inv.item_at(3,Vector2i(6,0)) == -1 and inv.weapon_pack_label.text.contains("12/60"), "Equipped weapons free real backpack cells")
	check(inv.weapon_slot_arts.main.visible and inv.weapon_slot_arts.off.visible and inv.weapon_index_for_hand("main") == sword, "Authoritative hands display equipped sword and shield")
	check(not main_slot._can_drop_data(Vector2.ZERO,{"inventory_item":sword}), "Dropping equipped weapon back on its same slot cannot accidentally stow it")
	check(inv.weapon_slot_arts.main.get_meta("weapon_kind") == "sword" and inv.weapon_slot_arts.off.get_meta("weapon_kind") == "shield", "Hand artwork uses local weapon silhouettes rather than sample atlas")
	inv.select_weapon_slot("off"); inv.weapon_action.pressed.emit()
	check(stowed.back() == "off", "Selected shield stow targets only offhand")
	inv.select_weapon_slot("main"); inv.weapon_grip.pressed.emit()
	check(grip_count == 1 and not inv.weapon_grip.disabled, "Sword exposes grip toggle")
	check(inv.move_item(sword,3,Vector2i(0,0)) and moves.back().id == "sword", "Equipped-slot drag may request exact free bag placement")
	state.melee.two_handed = true; state.melee.off_hand = ""
	state.melee.items[3].equipped = false; state.melee.items[3].grid = 3
	inv.set_field_state(state)
	check(inv.weapon_slot_labels.off.text == "协同握持" and inv.weapon_slot_arts.off.get_meta("weapon_kind") == "sword", "Two-handed state shows actual offhand assistance, not phantom shield")
	inv.select_weapon_slot("off")
	check(not inv.weapon_action.disabled and inv.weapon_action.text.contains("释放副手"), "Assisting hand offers return to one-handed grip")
	inv.weapon_action.pressed.emit()
	check(grip_count == 2, "Assisting hand releases through authoritative grip action")
	state.melee.two_handed = false; state.melee.main_hand = "spear"
	state.melee.items[0].equipped = false; state.melee.items[0].grid = 3
	state.melee.items[2].equipped = true; state.melee.items[2].grid = -1
	inv.set_field_state(state); inv.select_weapon_slot("main")
	check(inv.weapon_grip.disabled and inv.selected_info.text.contains("仅单手"), "Spear UI enforces one-handed-only contract")
	inv.select_armor_slot("chest")
	check(inv.armor_drop.visible and not inv.weapon_action.visible and inv.armor_slots.size() == 9, "Armor selection restores unchanged armor actions")
	check(inv.move_item(16,4,Vector2i(2,1)), "Original multi-cell sample drag survives in nonweapon backpack")
	check(not inv.move_item(16,4,Vector2i(5,5)), "Original sample bounds checks survive")
	check(inv.quick_transfer(0) and inv.items[0].grid == 1, "Original sample quick-transfer survives")
	inv.set_field_state(state)
	inv.select_item(axe)
	await frames(4)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://artifacts/melee")
		check(root.get_texture().get_image().save_png("res://artifacts/melee/weapon_inventory.png") == OK,"Rendered weapon inventory capture")
	inv.set_field_state({})
	check(inv.items.size() == 23 and inv.weapon_index_for_hand("main") == -1 and not inv.weapon_slot_arts.main.visible, "Cleared canonical state removes weapons without touching original samples")
	print("MELEE_INVENTORY_RESULT|checks=%d|failures=%d" % [checks,failures])
	quit(1 if failures else 0)
