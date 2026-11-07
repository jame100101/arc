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
	for target in melee.targets: check(melee.pickup_from(target),"Independent pickup fixture: "+str(target.weapon))
	await tap(KEY_TAB)
	check(paused and inv.visible and melee.main_hand=="sword" and melee.off_hand=="shield","Inventory opens on real sword and shield ownership")
	var left_index:int=inv.weapon_item_index("sword_off")
	check(left_index>=0 and not inv.items[left_index].equipped and inv.items[left_index].span==Vector2i(1,4),"Inventory mirrors an independent left-sword item and footprint")
	check(inv.weapon_slots.off._can_drop_data(Vector2.ZERO,{"inventory_item":left_index}) and not inv.weapon_slots.main._can_drop_data(Vector2.ZERO,{"inventory_item":left_index}),"Left sword drag targets off slot only")
	await tap(KEY_X)
	check(melee.dual_wield and not melee.two_handed and melee.off_hand=="sword_off","Native X equips actual left sword, never shared-grip mode")
	check(inv.weapon_slot_labels.main.text=="右手剑" and inv.weapon_slot_labels.off.text=="左手剑","Two hand slots display actual separately equipped swords")
	check(inv.weapon_index_for_hand("off")==inv.weapon_item_index("sword_off"),"Off slot resolves the separate left item ID, not a ghost main copy")
	check(not melee.items[melee._find("shield")].equipped and inv.weapon_pack_label.text.contains("18/60"),"Replacing shield preserves exact actual bag occupancy")
	await click(inv.weapon_slots.off)
	check(inv.selected_info.text.contains("独立左手剑") and inv.weapon_grip.text.contains("收起左手剑"),"Off-sword details describe independent attack and real stow action")
	await click(inv.weapon_action)
	check(melee.off_hand=="" and not melee.dual_wield and melee.main_hand=="sword","Native off-sword stow button preserves right sword")
	await tap(KEY_5)
	check(melee.dual_wield,"Paused inventory key 5 equips left sword canonically")
	await tap(KEY_4)
	check(melee.off_hand=="shield" and not melee.dual_wield and not melee.items[melee._find("sword_off")].equipped,"Native shield key swaps and stows separate left sword")
	await drag(weapon_cell("sword_off"),inv.weapon_slots.off)
	check(melee.dual_wield and not melee.items[melee._find("shield")].equipped,"Native drag equips left blade and safely stows shield")
	await click(inv.weapon_slots.off,false,MOUSE_BUTTON_RIGHT)
	check(melee.off_hand=="" and not melee.items[melee._find("sword_off")].equipped,"Native right-click off slot stows actual left sword")
	await tap(KEY_5)
	await click(weapon_cell("axe"),true)
	check(melee.main_hand=="axe" and melee.off_hand=="" and not melee.dual_wield,"Native axe double-click stows both owned swords")
	await click(inv.weapon_slots.main)
	check(inv.weapon_grip.disabled and not inv.selected_info.text.contains("双手握持"),"Axe details cannot activate or advertise removed shared grip")
	await tap(KEY_X)
	check(melee.main_hand=="axe" and not melee.dual_wield and not melee.two_handed,"X with axe does not create old two-handed mode")
	await tap(KEY_3);await tap(KEY_4)
	check(melee.main_hand=="spear" and melee.off_hand=="shield","Original spear plus shield UI remains functional")
	await drag(inv.weapon_slots.main,inv.canvas.get_node("Cell_3_9_0"))
	check(melee.main_hand=="" and melee.items[melee._find("spear")].cell==Vector2i(9,0),"Native hand-to-bag drag preserves long spear footprint")
	await tap(KEY_1);await tap(KEY_X)
	check(melee.dual_wield,"User can return to dual swords after singlehand modes")
	await tap(KEY_F)
	check(melee.main_hand=="" and melee.off_hand=="" and inv.weapon_pack_label.text.contains("26/60"),"F restores all five real weapon footprints without duplication")
	check(inv.armor_slots.size()==9 and mission.armor.get_state().equipped_count==0,"Dual inventory actions leave all nine armor slots unchanged")
	check(not inv.status_line.text.contains("双手握持") and not melee.get_state().controls.contains("单/双手"),"Player-facing help no longer advertises removed mode")
	await tap(KEY_TAB)
	check(not paused and not inv.visible and mission.player.input_enabled,"Closing inventory restores gameplay after dual equipment actions")
	print("RESULT|DUAL_SWORD_INVENTORY|checks=%d|failures=%d"%[checks,failures]);quit(1 if failures else 0)
