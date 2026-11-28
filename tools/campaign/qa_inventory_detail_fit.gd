extends SceneTree
## UI-only layout matrix with representative authored rows; no player/save changes.
const Inventory = preload("res://scripts/ui/wenrexa_inventory.gd")
const FirearmItem = preload("res://scripts/game/firearm_item.gd")
var failed := 0
var count := 0

func _initialize() -> void: run.call_deferred()

func fit(bag: Control, id: String) -> void:
	await process_frame
	var l: Label = bag.selected_info
	var all := l.get_line_count()
	var shown := l.get_visible_line_count()
	var limit := 234.0 if bag.weapon_action.visible else 253.0
	var fit_ok := l.size.x == 393.0 and l.size.y <= limit and all == shown
	fit_ok = fit_ok and (not bag.weapon_action.visible or l.position.y + l.size.y <= bag.weapon_action.position.y)
	failed += int(not fit_ok)
	count += 1
	print("FIT|", id, "|", fit_ok, "|", all, "|", shown, "|", l.get_theme_font_size("font_size"), "|", l.size)

func run() -> void:
	var bag := Inventory.new()
	root.add_child(bag)
	await process_frame
	bag.show()
	bag._show_abilities()
	await fit(bag,"abilities")
	bag.select_armor_slot("chest")
	await fit(bag,"chest-empty")
	for pair in [[FirearmItem.ID,FirearmItem.NAME],[FirearmItem.PULSE_ID,FirearmItem.PULSE_NAME],
			[FirearmItem.PRISM_ID,FirearmItem.PRISM_NAME],["spear","脉冲长矛"],["shield","棱面盾"]]:
		for equipped in [false,true]:
			var idx := bag.items.size()
			bag.items.append({"name":pair[1],"kind":pair[0],"weapon_id":pair[0],"grid":3 if not equipped else -1,
				"cell":Vector2i.ZERO,"span":Vector2i(2,4),"equipped":equipped})
			bag.select_item(idx)
			await fit(bag,str(pair[0]) + "-" + str(equipped))
			bag.items.pop_back()
	bag._sync_field_items([{"field_id":"fit_battery","name":"备用供电电池","kind":"battery","amount":1,"span":Vector2i(2,3)}])
	var id := bag.field_item_index("fit_battery")
	if id>=0:
		bag.select_item(id)
		await fit(bag,"field-battery")
	else:
		failed+=1
	print("FIT_RESULT|", count, "|", failed)
	quit(int(failed>0))
