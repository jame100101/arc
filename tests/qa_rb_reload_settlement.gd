extends "res://tests/qa_rb_reload_candidate.gd"
## Temporary binding in the harness only. The campaign completes normally.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not await _deploy(): finish(); return
	var mapping := InputEventJoypadButton.new()
	mapping.button_index = JOY_BUTTON_RIGHT_SHOULDER
	InputMap.action_add_event("firearm_reload", mapping)
	if await _defend() and _settlement() and await _terminal():
		await return_after_settlement()
	finish()

func _terminal() -> bool:
	var hud := mission.get_node("HUD")
	var gun: Node = mission.firearm
	var button := find_settlement_return()
	if not check(paused and hud._menu == "settlement" and not player.input_enabled
		and is_instance_valid(button) and button.is_visible_in_tree()
		and gun.equipped and gun.ammo < 24 and gun.reserve > 0 and not gun.reloading,
		"ordinary cleared debrief retains an equipped, reloadable-size magazine",
		{"ammo":gun.ammo,"reserve":gun.reserve,"armed":gun.equipped}): return false
	var ammo: int = gun.ammo
	var reserve: int = gun.reserve
	var shots: int = gun.shots_fired
	var profile := snapshot()
	var primary := FileAccess.get_sha256(SAVE)
	var backup := FileAccess.get_sha256(SAVE + ".bak")
	var focus := root.gui_get_focus_owner()
	for _trial in 2:
		await send_rb(true)
		await ticks(110)
		await send_rb(false)
	return check(paused and not player.input_enabled and hud._menu == "settlement"
		and button == find_settlement_return() and root.gui_get_focus_owner() == focus
		and gun.ammo == ammo and gun.reserve == reserve and gun.shots_fired == shots and not gun.reloading
		and snapshot() == profile and FileAccess.get_sha256(SAVE) == primary and FileAccess.get_sha256(SAVE + ".bak") == backup,
		"held/repeated RB does not reload, navigate, exit or modify the cleared settlement",
		{"ammo":ammo,"reserve":reserve,"focus":str(focus.name) if focus else "<none>","primary":primary,"backup":backup})
