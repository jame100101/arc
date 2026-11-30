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
 for label in labels:
  if label.contains("示例") or label.to_lower().contains("example"):
   check(false, "Unexpected sample label: "+label)
 check(inventory.items.is_empty(), "No fake items at startup")
 check(inventory.find_child("CurrencyCounter_*",true,false) == null, "No unbound currency balance")
 check(inventory.find_child("Equipment_Ruby_ring",true,false) == null and inventory.find_child("Equipment_Aqua_ring",true,false) == null, "No example ring slots")
 inventory._show_abilities()
 check(not inventory.selected_info.text.contains("X 握法"), "Disabled X grip command removed")
 check(inventory.selected_info.text.contains("I / O 检查武器 / 盾牌"), "Existing inspect bindings documented")
 check(inventory.selected_info.text.contains("F 收起"), "Stow instruction retained")
 var item_count: int = inventory.items.size()
 var grid_count: int = inventory.grids.size()
 inventory.set_field_state({"supplies": 1, "battery": true, "player_stats": {"health": 127, "max_health": 1350, "energy": 42.1, "max_energy": 275}})
 check(inventory.status_line.text.contains("实际物资 1/2") and inventory.status_line.text.contains("1/1"), "Real mission counts retained")
 check(inventory.details_value.text.contains("生命 127 / 1350") and inventory.details_value.text.contains("体力 43 / 275"), "Real player values unchanged")
 check(inventory.items.size() == item_count and inventory.grids.size() == grid_count, "No fake items from live stats and grid topology unchanged")
 var footer: Label = inventory.status_line
 inventory.set_field_state({})
 check(not footer.text.contains("实际物资") and not footer.text.contains("电池"), "Standalone inventory never presents an invented sortie")
 for pair in [
  [{"supplies":2,"battery":false,"powered":true}, "实际物资 2/2    电池 已接入"],
  [{"relay_run":true,"supplies":1,"battery":false,"powered":true}, "中继记录 1/1"],
  [{"survey_run":true,"survey_count":1,"supplies":0,"battery":false}, "观测点 1/2"],
  [{"objective_detail":"闸门开启中","supplies":0,"battery":false,"powered":true}, "闸门开启中"],
  [{"objective_detail":"东桥过流，不计入路线；可等退水或走西桥","supplies":0,"battery":false,"powered":false}, "东桥过流，不计入路线；可等退水或走西桥"],
  [{"objective_detail":"第 2 波 / 2 · 剩余 3 · 传输还需 10 秒","supplies":0,"battery":false,"powered":false}, "第 2 波 / 2 · 剩余 3 · 传输还需 10 秒"],
  [{"objective_detail":"在北侧撤离点停留三秒","supplies":0,"battery":false,"powered":true}, "在北侧撤离点停留三秒"],
  [{"objective_detail":"在中继区按住交互键","supplies":0,"battery":false,"powered":false}, "在中继区按住交互键"]
 ]:
  var sample: Dictionary = pair[0]
  sample["player_stats"] = {"health": 1350, "max_health": 1350, "energy": 275, "max_energy": 275}
  inventory.set_field_state(sample)
  var line := footer.text
  var measured := footer.get_theme_font("font").get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1,
   footer.get_theme_font_size("font_size")).x
  check(line.contains(pair[1]) and inventory.details_value.text.contains("生命 1350 / 1350") and inventory.details_value.text.contains("体力 275 / 275")
   and (not sample.has("objective_detail") or (not line.contains("实际物资") and not line.contains("电池")))
   and measured <= footer.size.x, "Truthful footer and measured width for " + str(pair[1]))
 inventory.show_weapon_feedback("换装验证")
 check(footer.text.begins_with("换装验证") and footer.text.contains("双击装备"), "Existing temporary weapon feedback takes precedence")
 inventory.queue_free()
 await process_frame
 print("RESULT|INVENTORY_COPY|", checked, "|", failed)
 quit(1 if failed else 0)
