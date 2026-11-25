extends "res://tests/test_pad_backpack_stow.gd"
## Normal M6 mouse/keyboard deployment, pickup and equip. Controller-only
## from the first shot to dry bag roundtrip; keyboard R is a positive control.
const SAVE := "user://arc_campaign_v1.json"

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "ordinary front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if await _deploy() and await _arm(): await probe_dry()
	finish()

func _trigger(value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_RIGHT
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func probe_dry() -> void:
	var gun: Node = mission.firearm
	var hud := mission.get_node("HUD")
	var bag: Control = hud.get("_inventory")
	var p := snapshot()
	var primary := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE + ".bak")
	var first: int = gun.shots_fired
	if not check(gun.ammo == 24 and gun.reserve == 96 and gun.equipped,
		"ordinary acquired rifle starts at 24/96"): return
	await ticks(30)
	_trigger(1.0)
	for _i in 500:
		if gun.ammo == 0: break
		await ticks()
	_trigger(0.0)
	await ticks(12)
	if not check(gun.ammo == 0 and gun.reserve == 96 and gun.shots_fired == first+24,
		"actual synthetic RT consumes all 24 rounds, leaving full reserve", {"shots":gun.shots_fired-first}): return
	_trigger(1.0)
	await ticks(220)
	_trigger(0.0)
	var shown: Dictionary = hud.get("_instruments").combat_values(mission.get_ui_state())
	if not check(gun.shots_fired == first+24 and not gun.reloading and gun.ammo == 0
		and gun.reserve == 96 and shown.ammo == 0 and shown.reserve == 96,
		"fresh RT and a sustained hold at zero do not auto-reload or create more shots", {"hud":shown}): return
	var mapped: Array[InputEvent] = InputMap.action_get_events("firearm_reload")
	var joy_binding := mapped.any(func(event: InputEvent) -> bool:
		return event is InputEventJoypadButton or event is InputEventJoypadMotion)
	if not check(not joy_binding and mapped.any(func(event: InputEvent) -> bool:
		return event is InputEventKey and (event.physical_keycode == KEY_R or event.keycode == KEY_R)),
		"actual loaded reload action has keyboard R and no controller binding", {"events":str(mapped)}): return
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_DPAD_UP)
	await _pad(JOY_BUTTON_BACK)
	if not check(paused and bag.is_visible_in_tree() and hud._using_pad, "normal controller View opens active pack"): return
	var main := get_button_named("Equipment_MainHand")
	if not await _navigate(main,bag,"main-hand equipment at zero"): return
	await _pad(JOY_BUTTON_A)
	var inventory_reload := false
	for control in bag.find_children("*","Button",true,false):
		if not control.is_visible_in_tree() or control.disabled: continue
		var label: String = control.text.to_lower()
		inventory_reload = inventory_reload or label.contains("reload") or label.contains("换弹") or label.contains("装填")
	if not check(not inventory_reload and bag.weapon_action.is_visible_in_tree()
		and bag.weapon_action.text.contains("STOW"), "occupied weapon exposes Stow but no visible enabled reload action",
		{"weapon_action":bag.weapon_action.text}): return
	await _pad(JOY_BUTTON_B)
	await ticks(20)
	if not check(not paused and player.input_enabled and not gun.reloading and gun.ammo == 0 and gun.reserve == 96,
		"controller pack return does not silently refill or advance the sortie"): return
	await tap_key(KEY_R)
	if not check(gun.reloading and gun.hud_snapshot().reload_ratio > 0.0,
		"switching back to keyboard R starts the ordinary empty reload"): return
	await ticks(220)
	check(gun.ammo == 24 and gun.reserve == 72 and gun.shots_fired == first+24 and not gun.reloading
		and snapshot() == p and FileAccess.get_sha256(SAVE) == primary
		and FileAccess.get_sha256(SAVE + ".bak") == backup,
		"keyboard fallback transfers exactly one empty magazine and leaves campaign files unchanged",
		{"ammo":gun.ammo,"reserve":gun.reserve,"primary":primary,"backup":backup})
