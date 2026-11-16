extends SceneTree
## Controlled manifest reorder fixture, not a route or real-device test.
var inv: Control
var checks := 0
var failures := 0
var moved := ""
func _initialize(): run.call_deferred()
func check(ok: bool, title: String):
 checks += 1
 if not ok: failures += 1
 print(("PASS|" if ok else "FAIL|") + title)
func payload(index: int) -> Dictionary:
 # Preserve the exact old index-only payload when reproducing the baseline failure.
 return inv.drag_payload(index) if inv.has_method("drag_payload") else {"inventory_item": index}
func state(cell: Vector2i, weapons := true) -> Dictionary:
 var record := {"id":"sword","kind":"sword","name":"Sword","grid":3,"cell":cell,"span":Vector2i(1,4),"equipped":false}
 return {"melee":{"items":[record] if weapons else [],"main_hand":"","off_hand":""},"inventory_manifest":[{"field_id":"supply_a","name":"Supply A","kind":"supply"}]}
func run():
 inv = load("res://scripts/ui/wenrexa_inventory.gd").new()
 root.add_child(inv)
 await process_frame
 inv.weapon_move_requested.connect(func(id: String, _grid: int, _cell: Vector2i): moved = id)
 inv.set_field_state(state(Vector2i(0,0)))
 var index: int = inv.weapon_item_index("sword")
 var data := payload(index)
 inv.set_field_state(state(Vector2i(1,0)))
 check(inv.weapon_item_index("sword") != index, "Manifest refresh really reorders weapon index")
 var field_index: int = inv.field_item_index("supply_a")
 var before: Vector2i = inv.items[field_index].cell
 var field_cell = inv.canvas.get_node("Cell_1_2_2")
 check(not field_cell._can_drop_data(Vector2.ZERO,data), "Weapon payload cannot alias quest cargo after reorder")
 field_cell._drop_data(Vector2.ZERO,data)
 check(inv.items[inv.field_item_index("supply_a")].cell == before, "Rejected drop never moves a different quest item")
 var weapon_cell = inv.canvas.get_node("Cell_3_7_0")
 check(weapon_cell._can_drop_data(Vector2.ZERO,data), "Original weapon still resolves at legal target")
 weapon_cell._drop_data(Vector2.ZERO,data)
 check(moved == "sword", "Drop emits original stable weapon ID")
 check(inv.weapon_slots.main._can_drop_data(Vector2.ZERO,data), "Hand slot resolves same weapon after reorder")
 inv.set_field_state(state(Vector2i.ZERO,false))
 check(not weapon_cell._can_drop_data(Vector2.ZERO,data), "Removed weapon payload safely rejected")
 check(not inv.weapon_slots.main._can_drop_data(Vector2.ZERO,data), "Removed weapon cannot equip unrelated item")
 check(not field_cell._can_drop_data(Vector2.ZERO,{"inventory_item":0}), "Unscoped legacy index payload rejected")
 var cargo_data := payload(inv.field_item_index("supply_a"))
 check(field_cell._can_drop_data(Vector2.ZERO,cargo_data), "Stable cargo payload remains movable")
 field_cell._drop_data(Vector2.ZERO,cargo_data)
 check(inv.items[inv.field_item_index("supply_a")].cell == Vector2i(2,2), "Only requested cargo moved")
 var sample_data := payload(0)
 var sample_target = inv.canvas.get_node("Cell_2_0_0")
 check(sample_target._can_drop_data(Vector2.ZERO,sample_data), "Sample illustration drag still supported")
 sample_target._drop_data(Vector2.ZERO,sample_data)
 check(inv.items[0].grid == 2 and inv.items[0].cell == Vector2i.ZERO, "Original sample moved without changing identity")
 var foreign := cargo_data.duplicate()
 foreign.inventory_source = -1
 check(not field_cell._can_drop_data(Vector2.ZERO,foreign), "Another inventory source is rejected")
 inv._sync_field_items([])
 check(not field_cell._can_drop_data(Vector2.ZERO,cargo_data), "Removed cargo safely rejects stale payload")
 print("DRAG_IDENTITY_RESULT|checks=%d|failures=%d" % [checks,failures])
 inv.queue_free()
 await process_frame
 quit(1 if failures else 0)
