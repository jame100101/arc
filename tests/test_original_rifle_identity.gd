extends "res://tests/test_normal_sortie.gd"
## Real forest pickup and physical event flow; read-only assertions.
const RIFLE_LABEL := "训练步枪"
var hud: CanvasLayer
var gun: Node3D
var inventory: Control
var camera: Camera3D
var geometry := {}

func live() -> Dictionary:
	return hud.get("_instruments").combat_values(mission.get_ui_state())

func layout() -> Dictionary:
	var d := {"canvas":str(inventory.canvas.get_global_rect()),
		"slot":str(inventory.weapon_slots["main"].get_global_rect()),"map":str(hud.get("_instruments").MAP_PANEL),
		"status":str(hud.get("_instruments").STATUS_PANEL)}
	for grid: Dictionary in inventory.grids:
		d[str(grid.name)] = [str(grid.origin),str(grid.dim)]
	return d

func event_fire() -> void:
	for edge in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if edge else 0
		ev.pressed = edge
		Input.parse_input_event(ev)
		await ticks(5 if edge else 32)

func verify_active(ammo: int, reserve: int, label: String) -> bool:
	var status := live()
	var show: Dictionary = status.display
	return check(status.equipped and status.rifle and status.ammo == ammo and status.reserve == reserve and status.capacity == 24
		and show.kind == "rifle" and show.label == RIFLE_LABEL and str(show.slot) == "5" and show.show_ammo
		and mission.get_ui_state().get("melee", {}).get("main_hand") == "rifle",
		label, {"display":show,"ammo":status.ammo,"reserve":status.reserve})

func test_rifle() -> bool:
	hud = mission.get_node("HUD")
	gun = mission.get("firearm")
	inventory = hud.get("_inventory")
	camera = root.get_camera_3d()
	var before: Dictionary = mission.get_ui_state()
	if not check(before.get("interaction_id") == "rifle" and before.get("interaction_kind") == "rifle"
		and before.get("interaction_ready") and before.get("interaction_name") == "训练步枪 · 按 E 拾取" and before.get("target_label") == RIFLE_LABEL
		and not gun.owns_rifle(), "authored forest rifle prompt names original item", {"label":before.get("interaction_name")}): return false
	await tap_key(KEY_E)
	await ticks(8)
	if not check(gun.owns_rifle() and not gun.equipped and str(hud.get("_toast")).contains("训练步枪 / 已入背包 · 5 装备"),
		"E picked up original rifle and HUD displays original receipt copy", {"toast":hud.get("_toast")}): return false
	await tap_key(KEY_TAB)
	await frames(4)
	var index: int = inventory.weapon_item_index("rifle")
	if not check(inventory.is_visible_in_tree() and paused and index >= 0, "real Tab opens paused backpack with rifle entry"): return false
	geometry = layout()
	print("QA_RIFLE_GEOMETRY|", JSON.stringify(geometry))
	var record: Dictionary = inventory.items[index]
	var cell: Vector2i = record.cell
	var button := inventory.find_child("Cell_%d_%d_%d" % [record.grid,cell.x,cell.y],true,false) as Button
	if not check(record.get("weapon_id") == "rifle" and record.get("name") == RIFLE_LABEL and not record.get("equipped")
		and button != null and await click(button), "actual click selects original backpack item",
		{"id":record.get("weapon_id"),"span":str(record.span),"grid":record.grid}): return false
	if not check(inventory.selected == index and inventory.selected_info.text.contains("训练步枪 · 武器背包")
		and inventory.selected_info.text.contains("双手步枪") and inventory.selected_info.text.contains("弹药不随装备切换补充"),
		"real backpack details preserve original label, grip and ammunition caveat", {"copy":inventory.selected_info.text}): return false
	await tap_key(KEY_TAB)
	if not check(not paused and root.get_camera_3d() == camera, "closing backpack preserves active gameplay camera"): return false
	await tap_key(KEY_5)
	await ticks(32)
	if not verify_active(24,96,"physical 5 selects original rifle; live HUD 24 / 96"): return false
	await tap_key(KEY_TAB)
	await frames(4)
	if not check(inventory.weapon_slot_arts["main"].get_meta("weapon_kind") == "rifle" and inventory.weapon_slot_arts["main"].visible
		and inventory.weapon_slot_labels["main"].text == "已装备" and inventory.weapon_slots["main"].tooltip_text.begins_with(RIFLE_LABEL)
		and layout() == geometry, "actual main slot mirrors original rifle, same backpack geometry",{"art":inventory.weapon_slot_arts["main"].get_meta("weapon_kind"),"visible":inventory.weapon_slot_arts["main"].visible,"label":inventory.weapon_slot_labels["main"].text,"tip":inventory.weapon_slots["main"].tooltip_text,"layout":layout()}): return false
	await tap_key(KEY_TAB)
	await ticks(28)
	var shots: int = gun.shots_fired
	await event_fire()
	if not check(gun.shots_fired == shots + 1 and root.get_camera_3d() == camera, "one raw LMB emits one production shot with the same active camera",{"before":shots,"after":gun.shots_fired,"camera_same":root.get_camera_3d()==camera}): return false
	if not verify_active(23,96,"live HUD decrements after actual shot"): return false
	await tap_key(KEY_R)
	await ticks(8)
	var reloading := live()
	if not check(reloading.reloading and reloading.reload_ratio > 0 and reloading.ammo == 23
		and reloading.reserve == 96, "raw R shows live reload progress without early rounds", reloading): return false
	await ticks(225)
	if not verify_active(24,95,"completed reload transfers exactly one round from reserve"): return false
	await event_fire()
	if not verify_active(23,95,"live second shot leaves 23 / 95 before stow"): return false
	await ticks(24)
	await tap_key(KEY_F)
	await ticks(225)
	var hidden := live()
	if not check(not gun.equipped and not hidden.equipped and not hidden.display.show_ammo and hidden.ammo == 0
		and not hidden.reloading and root.get_camera_3d() == camera,
		"physical F stows rifle, hides ammo and keeps camera"): return false
	await tap_key(KEY_5)
	await ticks(35)
	return verify_active(23,95,"physical 5 reselects same rifle and retained rounds without refilling") \
		and check(root.get_camera_3d() == camera and player.input_enabled, "normal active camera and controls retained")

func run() -> void:
	root.size = Vector2i(1280,800)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "normal campaign authority available"): finish(); return
	if await deploy(): check(await test_rifle(), "original rifle identity route reached its final gate")
	finish()
