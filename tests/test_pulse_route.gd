extends "res://tests/test_ridge_signal_input.gd"
## Integration only: original display paths and ordinary synthetic key/mouse events.
const PULSE := "pulse_projector"
const PULSE_NAME := "晨星脉冲器"
const PICKUP := Vector3(-2.8,0,9.8)
const RANGE_POINT := Vector3(-4.9,0,6.0)
var ui: CanvasLayer
var gun: Node3D
var bag: Control
var camera: Camera3D

func live() -> Dictionary:
	return ui.get("_instruments").combat_values(mission.get_ui_state())

func _switch_original() -> bool:
	if gun.equipped_item_id() != "rifle": await tap_key(KEY_5)
	for frame in 150:
		if gun.equipped_item_id() == "rifle": break
		await ticks()
	await ticks(30)
	var actual := live()
	return check(gun.equipped_item_id() == "rifle" and actual.display.kind == "rifle" and actual.display.label == "训练步枪",
		"ordinary Key 5 selects original rifle", actual)

func _arm() -> bool:
	if is_instance_valid(gun) and gun.owns_rifle():
		return await _switch_original()
	return await super._arm()

func _bag_select_pulse(equip: bool) -> bool:
	await tap_key(KEY_TAB)
	await frames(5)
	if not check(paused and bag.is_visible_in_tree(), "actual Tab opens paused backpack"): return false
	var i: int = bag.weapon_item_index(PULSE)
	if not check(i >= 0, "real item appears in backpack"): return false
	var item: Dictionary = bag.items[i]
	var cell: Vector2i = item.cell
	var tile := bag.find_child("Cell_%d_%d_%d" % [item.grid,cell.x,cell.y],true,false) as Button
	if not check(item.get("name") == PULSE_NAME and item.get("weapon_id") == PULSE and tile != null and await click(tile),
		"normal cell click selects the pulse identity", {"id":item.get("weapon_id"),"span":str(item.span)}): return false
	if not check(bag.selected == i and bag.selected_info.text.contains(PULSE_NAME) and not bag.selected_info.text.contains("训练步枪"),
		"visible backpack description uses the correct item", {"text":bag.selected_info.text}): return false
	if equip and not check(await click(bag.weapon_action), "real backpack equip button clicked"): return false
	await tap_key(KEY_TAB)
	for frame in 150:
		if not paused and (not equip or gun.equipped_item_id() == PULSE): break
		await ticks()
	await ticks(30)
	return check(not paused and root.get_camera_3d() == camera and (not equip or gun.equipped_item_id() == PULSE),
		"backpack returns to same gameplay camera and pulse equipped when requested")

func _pulse_ui(ammo: int, label: String, reserve: int = 15) -> bool:
	var actual := live()
	return check(gun.equipped_item_id() == PULSE and actual.display.kind == PULSE
		and actual.display.label == PULSE_NAME and actual.display.show_ammo and actual.ammo == ammo
		and actual.capacity == 5 and actual.reserve == reserve, label, actual)

func _aim_at(at: Vector3) -> void:
	var rig: CameraRig = player.get_node("CameraRig")
	_mouse_edge(MOUSE_BUTTON_RIGHT,true)
	for i in 23:
		var aim := (at - camera.global_position).normalized()
		rig.add_look(clampf(wrapf(atan2(-aim.x,-aim.z)-rig.yaw,-PI,PI),-0.28,0.28),
			clampf(asin(aim.y)-rig.pitch,-0.22,0.22))
		await ticks()

func _press_for(n: int) -> void:
	_mouse_edge(MOUSE_BUTTON_LEFT,true)
	await ticks(n)

func _release() -> void:
	_mouse_edge(MOUSE_BUTTON_LEFT,false)
	await ticks(14)

func _charge_cover() -> bool:
	if not await _grounded(RANGE_POINT,"authored cover lane"): return false
	var cover := mission.get_node("Cover1") as StaticBody3D
	await _aim_at(cover.global_position)
	var start := int(gun.shots_fired)
	await _press_for(21)
	var progress := live()
	if not check(progress.get("charging",false) and float(progress.get("charge_ratio",0.0)) > 0.05
		and float(progress.get("charge_ratio",0.0)) < 0.90 and gun.shots_fired == start,
		"live HUD shows real partial charge without firing", progress):
		await _release()
		return false
	if not await _capture("01-ridge-pulse-charge.png"): return false
	await _release()
	await ticks(65)
	if not check(not gun.hud_snapshot().get("charging",false) and gun.shots_fired == start and live().ammo == 5,
		"early release cancels, cannot fire late or consume ammo"): return false
	await _press_for(18)
	await tap_key(KEY_TAB)
	await frames(7)
	await tap_key(KEY_TAB)
	# Continue holding the original mouse press across menu close, no new edge.
	await ticks(72)
	if not check(not paused and not gun.hud_snapshot().get("charging",false) and gun.shots_fired == start and live().ammo == 5,
		"inventory opening cancels charge and held press cannot leak across resume"):
		await _release()
		return false
	await _release()
	await _aim_at(cover.global_position)
	await _press_for(100)
	var shot: Dictionary = gun.last_hit
	var actual_wall: Variant = shot.get("collider")
	var delta := int(gun.shots_fired) - start
	await ticks(65)
	await _release()
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	return check(delta == 1 and int(gun.shots_fired) - start == 1 and live().ammo == 4
		and actual_wall == cover, "one uninterrupted extended hold commits one pulse and stops at actual authored cover",
		{"shot_delta":delta,"stayed":int(gun.shots_fired)-start,"actual_collider":str(actual_wall),"ammo":live().ammo})

func _pulse_jammer_contact() -> bool:
	if not await _grounded(RELAY, "authored scanner firing lane"): return false
	var target: Node3D = mission.get("side_jammer")
	if not check(is_instance_valid(target) and not target.is_disabled() and target.accepted_hits == 0,
		"live optional jammer begins undamaged"): return false
	await _aim_at(target.global_position + Vector3.UP * 0.76)
	var start := int(gun.shots_fired)
	await _press_for(82)
	await _release()
	var hit: Dictionary = gun.last_hit
	if not check(gun.shots_fired == start+1 and hit.get("collider") == target
		and target.accepted_hits == 1 and int(target.get("_health")) == 90
		and int(target.get("_last_rifle")) == int(gun.shot_serial) and int(target.get("_last_melee")) == -1,
		"normal pulse ray dealt 100 live jammer damage in ranged serial lane, melee lane untouched",
		{"health":target.get("_health"),"ranged":target.get("_last_rifle"),"melee":target.get("_last_melee"),"shot_serial":gun.shot_serial,
		"accepted_hits":target.accepted_hits,"collider":str(hit.get("collider"))}): return false
	if not _pending_signal([], "nonlethal pulse damage cannot create objective progress or payout"): return false
	await _aim_at(target.global_position + Vector3.UP * 0.76)
	await _press_for(82)
	await _release()
	_mouse_edge(MOUSE_BUTTON_RIGHT,false)
	if not check(gun.shots_fired == start+2 and target.is_disabled() and target.accepted_hits == 2
		and int(target.get("_last_rifle")) == int(gun.shot_serial) and int(target.get("_last_melee")) == -1,
		"second intentional hold disables real jammer and preserves dedicated ranged serial lane"): return false
	if not _pulse_ui(3, "two separate accepted pulse shots spend two charges") or not _pending_signal([DISABLED],
		"actual pulse defeat records only normal jammer event, no early archive"): return false
	return await _pulse_reload_hold()

func _pulse_reload_hold() -> bool:
	await ticks(35)
	var start := int(gun.shots_fired)
	await _press_for(20)
	if not check(live().charging, "ordinary held LMB begins partial charge before reload"):
		await _release()
		return false
	await tap_key(KEY_R)
	await ticks(10)
	var mid := live()
	if not check(mid.reloading and not mid.charging and mid.reload_ratio > 0.0 and mid.ammo == 3 and mid.reserve == 15,
		"ordinary R interrupts charge and shows real reload without early transfer", mid):
		await _release()
		return false
	await ticks(210)
	var result := live()
	if not check(not result.reloading and not result.charging and gun.shots_fired == start and result.ammo == 5 and result.reserve == 13,
		"reload transfers exactly two charges, held LMB across completion does not fire", result):
		await _release()
		return false
	await _release()
	await _press_for(16)
	var restarted := live()
	await _release()
	return check(restarted.charging and restarted.charge_ratio > 0.05 and gun.shots_fired == start,
		"only release/repress rearms charging after reload; short repress still cancels", restarted)

func _route() -> bool:
	gun = mission.get("firearm")
	ui = mission.get_node("HUD")
	bag = ui.get("_inventory")
	camera = root.get_camera_3d()
	if not await super._arm(): return false
	# Real original-rifle round, so both weapon pools face nontrivial retention.
	var rounds := int(live().ammo)
	await _press_for(5)
	await _release()
	await ticks(25)
	if not check(live().ammo == rounds-1 and live().reserve == 96, "actual original shot before switching",live()): return false
	if not await _grounded(PICKUP,"authored pulse pickup"): return false
	var target: Dictionary = mission.get_ui_state()
	if not check(target.get("interaction_ready",false) and str(target.get("interaction_name","")).contains(PULSE_NAME),
		"live pickup prompt addresses the pulse projector", {"id":target.get("interaction_id"),"name":target.get("interaction_name")}): return false
	await tap_key(KEY_E)
	await ticks(15)
	if not await _bag_select_pulse(true) or not _pulse_ui(5,"live pulse HUD identity and initial ammo 5 / 15"): return false
	if mode == "damage": return await _pulse_jammer_contact()
	if not await _charge_cover() or not _pending_signal([], "pulse pickup, use and world cover cannot pay or advance objective"): return false
	if not await _switch_original(): return false
	if not check(live().ammo == rounds-1 and live().reserve == 96, "reselect original retains independent 23 / 96 pool",live()): return false
	if not await _bag_select_pulse(true) or not _pulse_ui(4,"reselect pulse retains independent 4 / 15 pool"): return false
	if not await _switch_original(): return false
	if not await _run_sample(false) or not await _run_exit() or not _receipt("extracted",1,1): return false
	return await return_after_settlement()

func run() -> void:
	root.size = VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"optional pulse frame owns a renderer and writable output"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "normal campaign authority available"): finish(); return
	if mode == "main":
		if await _deploy():
			var rifle: Node = mission.get("firearm")
			var found := false
			for target: Dictionary in rifle.targets:
				if str(target.get("id","")) == PULSE or str(target.get("item_id","")) == PULSE: found = true
			check(not found, "main Ridge does not gain optional pulse pickup")
	else:
		if await _deploy_signal(): check(await _route(),"pulse end-to-end route reached final acceptance gate")
	finish()
