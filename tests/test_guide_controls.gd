extends "res://tests/test_ridge_input.gd"
## Actual menu, M6 field gear and real InputEvent guide/stow actions.
func _dpad_up() -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_DPAD_UP
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await ticks(2)

func _guide_state(hud: Node, gun: Node, visible: bool, pad: bool, label: String) -> bool:
	return check(hud._guide == visible and hud._using_pad == pad and gun.equipped
		and not gun.holstering,
		label, {"guide":hud._guide,"pad":hud._using_pad,"equipped":gun.equipped})

func _probe() -> bool:
	var hud := mission.get_node("HUD")
	var gun: Node = mission.firearm
	await tap_key(KEY_H)
	if not _guide_state(hud, gun, true, false, "H opens keyboard guide and leaves rifle equipped"): return false
	await tap_key(KEY_H)
	if not _guide_state(hud, gun, false, false, "second H closes guide without stowing"): return false
	await _dpad_up()
	if not _guide_state(hud, gun, true, true, "synthetic D-pad Up opens controller guide without stowing"): return false
	await _dpad_up()
	if not _guide_state(hud, gun, false, true, "second D-pad Up closes guide without stowing"): return false
	await tap_key(KEY_F)
	await ticks(90)
	if not check(not gun.equipped and gun.owns_rifle(), "normal F actually stows without losing the rifle"): return false
	await tap_key(KEY_5)
	await ticks(60)
	if not check(gun.equipped, "actual 5 re-equips before backpack check"): return false
	await tap_key(KEY_TAB)
	var bag: Control = hud.get("_inventory")
	var slot := get_button_named("Equipment_MainHand")
	if not check(paused and bag.is_visible_in_tree() and await click(slot)
		and bag.weapon_action.text.contains("STOW"), "actual backpack main-hand slot exposes Stow button"): return false
	if not check(await click(bag.weapon_action), "actual backpack Stow button clicked"): return false
	await tap_key(KEY_TAB)
	await ticks(90)
	if not check(not gun.equipped and gun.owns_rifle() and not paused, "normal backpack Stow clears hand and keeps item"): return false
	# _draw_guide is custom canvas text; headless verifies source literals, not pixels.
	var source := FileAccess.get_file_as_string("res://scripts/ui/field_hud.gd")
	var guide := source.split("func _draw_guide()", true)[1].split("func _draw_completed()", true)[0]
	check(guide.contains("H 指南") and not guide.contains("H 收起") and guide.contains('["F","收起"]'),
		"keyboard caption states H guide and F stow")
	return check(guide.contains("UP 指南") and not guide.contains("UP 收起") and guide.contains("背包装备 / 收起"),
		"controller caption states Up guide and backpack stow")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy() and await _arm(): await _probe()
	finish()
