extends "res://tests/test_ridge_pad_dry_rifle.gd"

func send_rb(down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_RIGHT_SHOULDER
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await ticks(3)

func probe_dry() -> void:
	var gun: Node = mission.firearm
	var hud := mission.get_node("HUD")
	var baseline := mode == "baseline"
	if not baseline:
		var mapping := InputEventJoypadButton.new()
		mapping.button_index = JOY_BUTTON_RIGHT_SHOULDER
		InputMap.action_add_event("firearm_reload", mapping)

	var shot: int = gun.shots_fired
	await ticks(30)
	_trigger(1.0)
	await ticks(1)
	_trigger(0.0)
	await ticks(25)
	if not check(gun.ammo == 23 and gun.reserve == 96 and gun.shots_fired == shot + 1, "normal RT fires once to 23/96"): return
	var profile := snapshot()
	var primary := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE + ".bak")
	for menu: Dictionary in [{"button": JOY_BUTTON_BACK, "name": "inventory"}, {"button": JOY_BUTTON_START, "name": "pause"}]:
		await _pad(menu.button)
		if not check(paused and hud._menu == menu.name and not player.input_enabled, "controller opens " + menu.name): return
		var focus := root.gui_get_focus_owner()
		await send_rb(true)
		if not check(gun.ammo == 23 and gun.reserve == 96 and not gun.reloading and root.gui_get_focus_owner() == focus and hud._menu == menu.name, "RB in " + menu.name + " does not reload, change focus or close menu"): return
		await _pad(JOY_BUTTON_B)
		await ticks(50)
		if not check(not paused and hud._menu.is_empty() and player.input_enabled and not gun.reloading and gun.ammo == 23 and gun.reserve == 96, "held RB through resume does not reload"): return
		await send_rb(false)
	await send_rb(true)
	if not check(gun.reloading != baseline, "fresh field RB starts reload only with trial binding"): return
	await send_rb(false)
	if baseline:
		await tap_key(KEY_R)
		if not check(gun.reloading, "R remains positive control"): return
	await ticks(220)
	check(gun.ammo == 24 and gun.reserve == 95 and not gun.reloading and gun.shots_fired == shot + 1 and hud.get("_instruments").combat_values(mission.get_ui_state()).ammo == 24, "one transfer to 24/95 and HUD agrees")
	check(snapshot() == profile and FileAccess.get_sha256(SAVE) == primary and FileAccess.get_sha256(SAVE + ".bak") == backup, "no profile or save change after deployment")
