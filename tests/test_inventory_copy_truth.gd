extends SceneTree
var failed := 0
var checked := 0
func _initialize(): run.call_deferred()
func check(ok: bool, title: String):
 checked += 1
 if not ok: failed += 1
 print(("PASS|" if ok else "FAIL|") + title)
func run():
 var inventory: Control = load("res://scripts/ui/wenrexa_inventory.gd").new()
 root.add_child(inventory)
 await process_frame
 var labels: Array[String] = []
 for node in inventory.find_children("*", "Label", true, false): labels.append(node.text)
 check(labels.has("示例等级 70"), "Reference level explicitly labeled")
 check(labels.has("示例属性"), "Reference properties explicitly labeled")
 check(not labels.has("Level 70") and not labels.has("Properties"), "Unqualified reference headings removed")
 check(labels.count("示例") >= 4, "Each currency row labeled as reference")
 check(not labels.has("1,000,000") and not labels.has("10,000"), "Unbound currency amounts not shown as player balance")
 inventory._show_abilities()
 check(not inventory.selected_info.text.contains("X 握法"), "Disabled X grip command removed")
 check(inventory.selected_info.text.contains("I / O 检查武器 / 盾牌"), "Existing inspect bindings documented")
 check(inventory.selected_info.text.contains("F 收起"), "Stow instruction retained")
 var item_count: int = inventory.items.size()
 var grid_count: int = inventory.grids.size()
 inventory.set_field_state({"supplies": 1, "battery": true, "player_stats": {"health": 127, "max_health": 1350, "energy": 42.1, "max_energy": 275}})
 check(inventory.status_line.text.contains("实际物资 1/2") and inventory.status_line.text.contains("1/1"), "Real mission counts retained")
 check(inventory.status_line.text.contains("生命 127/1350") and inventory.status_line.text.contains("体力 43/275"), "Real player values unchanged")
 check(inventory.items.size() == item_count and inventory.grids.size() == grid_count, "Reference items and grid topology unchanged")
 inventory.queue_free()
 await process_frame
 print("RESULT|INVENTORY_COPY|", checked, "|", failed)
 quit(1 if failed else 0)
