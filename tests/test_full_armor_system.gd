extends SceneTree
## Nine-slot integration. Input is synthetic; teleports, timer fast-forward and
## direct damage injection are named deterministic fixtures, never play evidence.
const Catalog = preload("res://scripts/game/armor_catalog.gd")
const EXPECTED_BONES := {
	"helmet":["Head"], "shoulder_l":["upperarm_l"], "shoulder_r":["upperarm_r"],
	"chest":["spine_03","spine_02"],
	"glove_l":["lowerarm_l","hand_l","index_01_l","middle_01_l","ring_01_l","pinky_01_l"],
	"glove_r":["lowerarm_r","hand_r","index_01_r","middle_01_r","ring_01_r","pinky_01_r"],
	"belt":["pelvis"], "legs":["thigh_l","calf_l","thigh_r","calf_r"],
	"boots":["foot_l","ball_l","calf_l","foot_r","ball_r","calf_r"]}
var mission: Node3D
var armor: Node3D
var hud: Node
var inventory: Control
var vitals: Node
var failures := 0
var checks := 0
var feedback := ""
var captures := false
func _initialize() -> void:
	run.call_deferred()
func physics(n := 1) -> void:
	for i in n:
		await physics_frame
		await process_frame
func frames(n := 1) -> void:
	for i in n: await process_frame
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures += 1
	print(("PASS|" if value else "FAIL|") + label)
func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
func tap(code: Key) -> void:
	key(code,true)
	await frames(3)
	key(code,false)
	await frames(3)
func place(pos: Vector3) -> void:
	mission.player.teleport(pos,0.0)
	await physics(8)
func approach(item: Dictionary) -> void:
	await place(Vector3(item.point.x,item.point.y-0.25,item.point.z+0.8))
func hold() -> void:
	key(KEY_E,true)
	await physics(85)
	key(KEY_E,false)
	await physics(3)
func capture(name: String) -> void:
	if not captures or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var path := "res://../qa/fullarmor/"+name+".png"
	check(root.get_texture().get_image().save_png(path) == OK,"Rendered evidence saved: "+name)
func click_control(control: Control) -> void:
	var p: Vector2 = control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = p
	motion.global_position = p
	Input.parse_input_event(motion)
	await frames(2)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		Input.parse_input_event(event)
		await frames(3)
func target_for(slot: String) -> Dictionary:
	for item in armor.targets:
		if item.slot == slot and item.respawns: return item
	return {}
func mesh_count(node: Node) -> int:
	var count := int(node is MeshInstance3D)
	for child in node.get_children(): count += mesh_count(child)
	return count
func collision_count(node: Node) -> int:
	var count := int(node is CollisionObject3D or node is CollisionShape3D)
	for child in node.get_children(): count += collision_count(child)
	return count
func check_only_removed(slot: String, before: Dictionary) -> void:
	for other in Catalog.SLOTS:
		if other == slot:
			check(not armor.equipment[other].equipped and not armor.visuals[other].visible,"Drop hides only requested slot: "+slot)
		else:
			check(armor.equipment[other] == before[other] and armor.visuals[other].visible == before[other].equipped,"Drop preserves "+other+" while removing "+slot)
func fill_fixture() -> void:
	armor.reset_for_run()
	for slot in Catalog.SLOTS: armor.equip_from(target_for(slot))
	mission.state_changed.emit(mission.get_ui_state())
func run() -> void:
	root.size = Vector2i(1920,1080)
	captures = "--capture" in OS.get_cmdline_user_args()
	Engine.physics_ticks_per_second = 60
	mission = load("res://scenes/field_run.tscn").instantiate()
	root.add_child(mission)
	current_scene = mission
	armor = mission.armor
	hud = mission.get_node("HUD")
	inventory = hud._inventory
	vitals = mission.get_node("FieldVitals")
	armor.feedback.connect(func(message: String): feedback = message)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await physics(15)
	check(Catalog.SLOTS.size() == 9 and armor.equipment.size() == 9 and armor.visuals.size() == 9,"Exactly nine independent real armor slots")
	check(armor.targets.size() == 10,"Ten fixed spawns include two chests and eight other slots")
	check(mission._targets.size() == 4 and mission.cargo == 0 and not mission.battery and not mission.powered,"Mission targets and initial objective remain unchanged")
	var original_map: Array = []
	for item in mission._targets: original_map.append([item.id,item.point,item.taken])
	var initial_state: Dictionary = armor.get_state()
	check(initial_state.slots.size() == 9 and initial_state.equipped_count == 0 and initial_state.total_durability == 0,"Empty aggregate state exposes all nine slots")
	check(initial_state.damage_scope == "shared_fall_damage_only","State explicitly limits protection to shared fall damage")
	var skeleton: Skeleton3D = mission.player.get_node("Model").skeleton
	var roots: Array[int] = []
	var total_capacity := 0
	var total_ratio := 0.0
	for slot in Catalog.SLOTS:
		var visual: Node3D = armor.visuals[slot]
		var item: Dictionary = target_for(slot)
		check(not item.is_empty() and item.visual.visible and not item.taken and item.durability == Catalog.DATA[slot].max_durability,"Full visible fixed pickup: "+slot)
		check(not visual.visible and visual.get_parent() == skeleton and not roots.has(visual.get_instance_id()),"Distinct hidden skeleton-mounted visual: "+slot)
		roots.append(visual.get_instance_id())
		check(visual.get_child_count() == EXPECTED_BONES[slot].size(),"Expected independent articulation count: "+slot)
		var actual: Array[String] = []
		for attachment in visual.get_children():
			check(attachment is BoneAttachment3D and attachment.get_bone_idx() >= 0 and mesh_count(attachment)>0,"Resolved bone with real geometry: "+slot+"/"+str(attachment.name))
			actual.append(str(attachment.bone_name))
		for bone in EXPECTED_BONES[slot]: check(actual.has(bone),"Required actual character bone: "+slot+"/"+bone)
		check(collision_count(visual) == 0 and collision_count(item.visual) == 0,"Armor adds no movement-blocking collider: "+slot)
		total_capacity += Catalog.DATA[slot].max_durability
		total_ratio += Catalog.DATA[slot].absorption
	check(total_capacity == 750 and is_equal_approx(total_ratio,0.70),"Catalog totals 750 finite durability and nominal 70% protection")
	check(armor.mesh_root == armor.visuals.chest,"Legacy chest visual alias is retained without shoulder attachments")
	# Every real pickup is exercised through the normal E hold, not equip_from.
	for index in Catalog.SLOTS.size():
		var slot: String = Catalog.SLOTS[index]
		var item: Dictionary = target_for(slot)
		await approach(item)
		check(mission.get_ui_state().interaction_id == item.id,"Normal nearest-target interaction reaches "+slot)
		await hold()
		check(armor.equipment[slot].equipped and armor.equipment[slot].durability == Catalog.DATA[slot].max_durability and armor.visuals[slot].visible,"Real E auto-equips full "+slot)
		check(item.taken and not item.visual.visible and armor.selected_slot == slot,"Pickup consumed once and selected: "+slot)
		check(not armor.equip_from(item),"Consumed pickup rejects duplicate equip: "+slot)
		var same := {"slot":slot,"taken":false,"durability":Catalog.DATA[slot].max_durability}
		check(not armor.can_equip(same),"Duplicate full piece cannot replace same full slot: "+slot)
		check(armor.get_state().equipped_count == index+1,"Equipping "+slot+" preserves previous independent equipment")
	check(mission.get_inventory_manifest().is_empty() and mission.cargo == 0 and not mission.battery and not mission.powered,"Armor does not count as mission cargo or mutate gate state")
	for i in mission._targets.size():
		check(original_map[i] == [mission._targets[i].id,mission._targets[i].point,mission._targets[i].taken],"Map objective remains unchanged: "+mission._targets[i].id)
	var state: Dictionary = armor.get_state()
	check(state.equipped_count == 9 and state.total_durability == 750 and state.total_max_durability == 750 and is_equal_approx(state.total_absorption,0.70),"Full-set aggregate accurately reflects all pieces")
	armor.set_selected_slot("not_a_slot")
	check(armor.selected_slot == "boots","Invalid slot selection leaves current selection intact")
	check(not armor.drop_equipped("not_a_slot"),"Unknown slot cannot create a ground drop")
	# Real backpack slot clicks and selected-slot drop, both left/right and boots.
	await tap(KEY_TAB)
	check(paused and inventory.visible and hud._menu == "inventory","Backpack opens with pause and isolated player input")
	check(inventory.armor_slots.size() == 9,"Backpack provides nine actual interactive armor slots")
	for slot in Catalog.SLOTS:
		await click_control(inventory.armor_slots[slot])
		check(inventory.selected_armor_slot == slot and armor.selected_slot == slot,"Synthetic backpack click selects "+slot)
		check(inventory.armor_slot_arts[slot].visible and inventory.armor_slot_labels[slot].text.contains(str(Catalog.DATA[slot].max_durability)),"Backpack shows equipped icon and real durability: "+slot)
		check(not inventory.armor_drop.disabled,"Selected equipped slot enables drop: "+slot)
	await capture("full_armor_backpack")
	var frozen_remaining: float = target_for("boots").remaining
	await frames(40)
	check(is_equal_approx(target_for("boots").remaining,frozen_remaining),"Inventory pause freezes respawn countdown")
	var before: Dictionary = armor.equipment.duplicate(true)
	await click_control(inventory.armor_drop)
	await physics(4)
	check(not paused and not inventory.visible and hud._menu.is_empty(),"Successful backpack drop closes menu and resumes coherently")
	check_only_removed("boots",before)
	check(armor.targets.size() == 11 and armor.targets.back().slot == "boots","Backpack drop creates selected boots, not chest")
	await hold()
	check(armor.equipment.boots.equipped and armor.targets.size() == 10,"Real E re-picks backpack-dropped boots")
	# G uses selection rather than legacy default chest; every dropped slot retains wear.
	for slot in Catalog.SLOTS:
		await place(Vector3(0,0,14))
		armor.equipment[slot].durability = Catalog.DATA[slot].max_durability-7
		armor.set_selected_slot(slot)
		before = armor.equipment.duplicate(true)
		await tap(KEY_G)
		await physics(3)
		check_only_removed(slot,before)
		var dropped: Dictionary = armor.targets.back()
		check(dropped.slot == slot and not dropped.respawns and dropped.durability == Catalog.DATA[slot].max_durability-7,"G drop preserves exact slot and wear: "+slot)
		await hold()
		check(armor.equipment[slot].equipped and armor.equipment[slot].durability == Catalog.DATA[slot].max_durability-7 and armor.visuals[slot].visible,"Real E re-picks worn "+slot)
		check(armor.targets.size() == 10,"Picked-up transient drop removed exactly once: "+slot)
	# Failed backpack drop in air must not discard armor or corrupt menu/player state.
	mission.player.teleport(Vector3(0,5,14),0.0)
	await physics(1)
	await tap(KEY_TAB)
	await click_control(inventory.armor_slots.helmet)
	var targets_before: int = armor.targets.size()
	await click_control(inventory.armor_drop)
	check(armor.equipment.helmet.equipped and armor.visuals.helmet.visible and armor.targets.size() == targets_before,"Midair backpack drop fails without destroying or duplicating armor")
	check((paused and inventory.visible and hud._menu == "inventory" and not mission.player.input_enabled) or (not paused and not inventory.visible and hud._menu.is_empty() and mission.player.input_enabled),"Failed midair drop leaves a coherent menu, pause and input state")
	check(feedback.contains("落地"),"Midair failure gives ground-required feedback")
	if paused: await tap(KEY_TAB)
	await place(Vector3(0,0,14))
	# Exact timer contract, isolated from normal ticks while paused.
	await tap(KEY_ESCAPE)
	var first: Dictionary = target_for("helmet")
	first.taken = true
	first.visual.visible = false
	first.durability = 1
	first.remaining = 25.0
	armor._physics_process(24.99)
	check(first.taken and not first.visual.visible,"Fixed spawn stays consumed before 25 active seconds")
	armor._physics_process(0.02)
	check(not first.taken and first.visual.visible and first.durability == 90,"Fixed spawn restores correct per-slot durability after 25 active seconds")
	await tap(KEY_ESCAPE)
	# Better replacements must be isolated to their own slot, across all nine kinds.
	fill_fixture()
	for slot in Catalog.SLOTS:
		var maximum: int = Catalog.DATA[slot].max_durability
		armor.equipment[slot].durability = maximum-1
		var replacement: Dictionary = target_for(slot)
		replacement.taken = false
		replacement.visual.visible = true
		replacement.durability = maximum
		var before_replace: Dictionary = armor.equipment.duplicate(true)
		check(armor.can_equip(replacement) and armor.equip_from(replacement),"Better piece replaces worn same-slot equipment: "+slot)
		check(armor.equipment[slot].durability == maximum and armor.selected_slot == slot,"Replacement restores correct capacity and selects "+slot)
		var others_unchanged := true
		for other in Catalog.SLOTS:
			if other != slot and before_replace[other] != armor.equipment[other]: others_unchanged = false
		check(others_unchanged,"Replacing "+slot+" leaves all other slots unchanged")
	# Damage model: nominal global fall reduction, finite per-piece wear, no hit locations.
	fill_fixture()
	check(armor.absorb_damage(0)==0 and armor.absorb_damage(-10)==0 and armor.get_state().total_durability==750,"Zero and negative damage never repair or consume armor")
	var absorbed: int = armor.absorb_damage(200)
	check(absorbed == 140 and armor.get_state().total_durability == 610,"200 damage consumes exactly 140 across full nominal 70% set")
	for slot in Catalog.SLOTS:
		check(armor.equipment[slot].durability == Catalog.DATA[slot].max_durability-roundi(200*Catalog.DATA[slot].absorption),"Independent finite damage share: "+slot)
	fill_fixture()
	vitals.health = 100
	vitals._on_landed(7.75,1)
	check(vitals.health == 70 and armor.get_state().total_durability == 680,"Actual landing path applies full-set 70% absorption for 100 damage")
	fill_fixture()
	check(armor.absorb_damage(100000) == 750 and armor.get_state().total_durability == 0,"Extreme damage absorption caps at 750 total remaining durability")
	check(armor.absorb_damage(100) == 0 and is_zero_approx(armor.get_state().total_absorption),"Completely broken set provides zero further protection")
	for slot in Catalog.SLOTS: check(armor.get_state().slots[slot].broken and armor.visuals[slot].visible,"Broken piece remains visibly equipped: "+slot)
	mission.state_changed.emit(mission.get_ui_state())
	await tap(KEY_TAB)
	await click_control(inventory.armor_slots.chest)
	check(inventory.selected_info.text.contains("已损坏") and inventory.selected_info.text.contains("0%"),"Backpack exposes broken armor and zero active protection")
	await capture("full_armor_broken")
	await tap(KEY_TAB)
	fill_fixture()
	vitals.health = 100
	vitals._on_landed(100.0,1)
	check(vitals.health == 0 and not mission.player.input_enabled and not mission._character_can_act(),"Extreme fall remains fatal with complete armor")
	check(armor.get_state().total_durability == 0,"Fatal fall consumes only available finite durability")
	for slot in Catalog.SLOTS: check(not armor.drop_equipped(slot),"Incapacitated player cannot drop "+slot)
	await approach(target_for("helmet"))
	await hold()
	check(armor.get_state().total_durability == 0,"Incapacitated player cannot restore armor through E pickup")
	mission.restart_run()
	await physics(5)
	check(armor.targets.size() == 10 and armor.get_state().equipped_count == 0 and armor.get_state().total_durability == 0 and armor.selected_slot == "chest","Restart resets complete equipment and selection")
	check(vitals.health == vitals.max_health and mission.player.input_enabled,"Restart restores health and player control")
	for item in armor.targets: check(item.respawns and not item.taken and item.visual.visible and item.durability == Catalog.DATA[item.slot].max_durability,"Restart restores full fixed pickup: "+item.id)
	for slot in Catalog.SLOTS: check(not armor.visuals[slot].visible,"Restart hides worn visual: "+slot)
	# A new pickup remains cancellable on leaving range, and no partial slot state leaks.
	await approach(target_for("helmet"))
	key(KEY_E,true)
	await physics(20)
	check(mission._hold>0,"Helmet begins a normal hold")
	await place(Vector3(0,0,14))
	key(KEY_E,false)
	await physics(3)
	check(mission._hold == 0 and not armor.equipment.helmet.equipped,"Leaving pickup scope cancels hold without equipping")
	# Restart must purge any uncollected temporary items, not just fixed equipment.
	await approach(target_for("helmet"))
	await hold()
	await tap(KEY_G)
	await physics(2)
	check(armor.targets.size() == 11,"Transient pickup exists before restart purge")
	mission.restart_run()
	await physics(3)
	check(armor.targets.size() == 10 and armor.get_state().equipped_count == 0,"Restart purges uncollected dropped equipment")
	print("FULL_ARMOR_SUMMARY|checks=%d|failures=%d" % [checks,failures])
	quit(1 if failures else 0)
