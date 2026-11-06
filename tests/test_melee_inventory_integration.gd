extends SceneTree
## Real mission authority + native inventory input. Direct pickup calls below
## are named fixtures, not evidence of traversing to the pickup stations.
var mission: Node3D
var inv: Control
var hud: Node
var melee: Node
var checks := 0
var failures := 0
func _initialize() -> void: run.call_deferred()
func frames(n := 3) -> void:
	for i in n: await process_frame
func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS|" if ok else "FAIL|")+title)
func tap(code: Key) -> void:
	for down in [true,false]:
		var e := InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.pressed = down
		Input.parse_input_event(e); await frames()
func click(control: Control, twice := false, which := MOUSE_BUTTON_LEFT) -> void:
	var p := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new(); motion.position = p; motion.global_position = p
	Input.parse_input_event(motion); await frames()
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.position = p; e.global_position = p; e.button_index = which
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down and which == MOUSE_BUTTON_LEFT else 0
		e.pressed = down; e.double_click = twice and down
		Input.parse_input_event(e); await frames()
func drag(source: Control, target: Control) -> void:
	var start := source.get_global_rect().get_center(); var end := target.get_global_rect().get_center()
	var press := InputEventMouseButton.new(); press.position = start; press.global_position = start
	press.button_index = MOUSE_BUTTON_LEFT; press.button_mask = MOUSE_BUTTON_MASK_LEFT; press.pressed = true
	Input.parse_input_event(press); await frames()
	var previous := start
	for i in range(1,9):
		var motion := InputEventMouseMotion.new(); motion.position = start.lerp(end,float(i)/8.0); motion.global_position = motion.position
		motion.relative = motion.position-previous; motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		previous = motion.position; Input.parse_input_event(motion); await frames(2)
	var release := InputEventMouseButton.new(); release.position = end; release.global_position = end
	release.button_index = MOUSE_BUTTON_LEFT; release.pressed = false
	Input.parse_input_event(release); await frames(4)
func weapon_cell(kind: String) -> Control:
	var index: int = inv.weapon_item_index(kind)
	var cell: Vector2i = inv.items[index].cell
	return inv.canvas.get_node("Cell_3_%d_%d" % [cell.x,cell.y])
func run() -> void:
	root.size = Vector2i(1920,1080)
	mission = load("res://scenes/field_run.tscn").instantiate(); root.add_child(mission); current_scene = mission
	await frames(15)
	hud = mission.get_node("HUD"); inv = hud._inventory; melee = mission.melee
	for target in melee.targets: check(melee.pickup_from(target),"Canonical pickup fixture: "+str(target.weapon))
	await tap(KEY_TAB)
	check(paused and inv.visible and melee.main_hand == "sword" and melee.off_hand == "shield", "Inventory opens with real equipped sword/shield state")
	check(inv.weapon_index_for_hand("main") >= 0 and inv.weapon_index_for_hand("off") >= 0,"HUD routes real state into both hand slots")
	await click(weapon_cell("axe"),true)
	check(melee.main_hand == "axe" and not melee.items[melee._find("sword")].equipped,"Native double-click equips actual axe and stows original sword")
	await click(inv.weapon_slots.main)
	await click(inv.weapon_grip)
	check(melee.two_handed and melee.off_hand == "" and inv.weapon_slot_labels.off.text == "协同握持", "Native grip button switches actual 2H mode and stows shield")
	check(inv.status_line.text.contains("双手握持"),"Melee feedback remains visible while inventory is paused")
	await click(weapon_cell("spear"),true)
	check(melee.main_hand == "spear" and not melee.two_handed and inv.weapon_grip.disabled, "Native spear equip restores 1H and disables forbidden 2H")
	await drag(weapon_cell("shield"),inv.weapon_slots.off)
	check(melee.off_hand == "shield" and inv.weapon_slot_labels.off.text == "已装备", "Native shield drag equips actual offhand")
	await drag(inv.weapon_slots.main,inv.canvas.get_node("Cell_3_9_0"))
	check(melee.main_hand == "" and melee.items[melee._find("spear")].cell == Vector2i(9,0) and not melee.items[melee._find("spear")].equipped, "Native hand-to-bag drag stows exact spear footprint through canonical API")
	await drag(weapon_cell("axe"),inv.canvas.get_node("Cell_3_8_2"))
	check(melee.items[melee._find("axe")].cell != Vector2i(8,2), "Native overlapping weapon drag leaves canonical placement unchanged")
	await drag(weapon_cell("sword"),inv.weapon_slots.main)
	check(melee.main_hand == "sword", "Native sword drag into main slot equips canonical sword")
	await click(inv.weapon_slots.off,false,MOUSE_BUTTON_RIGHT)
	check(melee.off_hand == "" and not melee.items[melee._find("shield")].equipped,"Native offhand right-click stows only shield")
	await click(inv.weapon_slots.main)
	await click(inv.weapon_action)
	check(melee.main_hand == "" and inv.weapon_pack_label.text.contains("22/60"),"Native stow button restores all weapon occupancy")
	await tap(KEY_2); await tap(KEY_X)
	check(melee.main_hand == "axe" and melee.two_handed,"Number and X hotkeys operate canonically inside paused inventory")
	await tap(KEY_4)
	check(melee.off_hand == "shield" and not melee.two_handed,"Shield hotkey correctly returns to one-handed grip in inventory")
	await tap(KEY_F)
	check(melee.main_hand == "" and melee.off_hand == "" and inv.weapon_pack_label.text.contains("22/60"),"F stows both hands through canonical API while menu stays open")
	check(inv.armor_slots.size() == 9 and mission.armor.get_state().equipped_count == 0,"Melee inventory actions do not mutate nine-armor authority")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("res://artifacts/melee")
		root.get_texture().get_image().save_png("res://artifacts/melee/weapon_inventory_native.png")
	await tap(KEY_TAB)
	check(not paused and not inv.visible and mission.player.input_enabled,"Closing inventory restores gameplay input after weapon actions")
	print("MELEE_INVENTORY_INTEGRATION|checks=%d|failures=%d" % [checks,failures])
	quit(1 if failures else 0)
