extends "res://tests/test_ridge_input.gd"
const DIRECTIONS := {SIDE_LEFT:JOY_BUTTON_DPAD_LEFT, SIDE_TOP:JOY_BUTTON_DPAD_UP,
	SIDE_RIGHT:JOY_BUTTON_DPAD_RIGHT, SIDE_BOTTOM:JOY_BUTTON_DPAD_DOWN}
func _pad(code: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await ticks(2)

func _navigate(goal: Control, bag: Control, label: String) -> bool:
	var start := root.gui_get_focus_owner()
	if not is_instance_valid(start) or not is_instance_valid(goal): return check(false, "invalid controls for " + label)
	var visited := {start:[]}
	var queue: Array[Control] = [start]
	while not queue.is_empty():
		var current: Control = queue.pop_front()
		if current == goal: break
		for direction in DIRECTIONS:
			var next := current.find_valid_focus_neighbor(direction)
			if not is_instance_valid(next) or not bag.is_ancestor_of(next) or visited.has(next): continue
			visited[next] = visited[current] + [DIRECTIONS[direction]]
			queue.append(next)
	if not check(visited.has(goal), "existing D-pad focus graph can reach " + label,
		{"from":str(start.name),"goal":str(goal.name),"steps":visited.get(goal, []),"visited":visited.size()}): return false
	for button: JoyButton in visited[goal]:
		await _pad(button)
	return check(root.gui_get_focus_owner() == goal, "real D-pad events reach " + label,
		{"steps":visited[goal],"focus":str(root.gui_get_focus_owner().name) if root.gui_get_focus_owner() else ""})

func _probe() -> bool:
	var hud := mission.get_node("HUD")
	var gun: Node = mission.firearm
	var p := snapshot()
	var file := "user://arc_campaign_v1.json"
	var hash := FileAccess.get_sha256(file)
	var backup := FileAccess.get_sha256(file + ".bak")
	var old_mag := int(gun.get_state().ammo)
	var old_reserve := int(gun.get_state().reserve)
	await _pad(JOY_BUTTON_BACK)
	var bag: Control = hud.get("_inventory")
	var focus := root.gui_get_focus_owner()
	if not check(paused and hud._using_pad and bag.is_visible_in_tree() and is_instance_valid(focus)
		and bag.is_ancestor_of(focus), "View opens actual backpack and gives it focus"): return false
	var main := get_button_named("Equipment_MainHand")
	if not await _navigate(main, bag, "main-hand equipment"): return false
	await _pad(JOY_BUTTON_A)
	if not check(bag.weapon_action.is_visible_in_tree() and not bag.weapon_action.disabled
		and bag.weapon_action.text.contains("STOW"), "pad A on occupied slot exposes the existing Stow action"): return false
	if not await _navigate(bag.weapon_action, bag, "visible Stow action"): return false
	await _pad(JOY_BUTTON_A)
	if not check(paused and (not gun.equipped or gun.holstering), "Stow begins or completes before controller closes the backpack"): return false
	await _pad(JOY_BUTTON_B)
	await ticks(85)
	if not check(not paused and player.input_enabled and not bag.is_visible_in_tree()
		and not gun.equipped and gun.owns_rifle() and not gun.holstering
		and int(gun.get_state().ammo) == old_mag and int(gun.get_state().reserve) == old_reserve,
		"pad A stows the rifle and B resumes; ownership and ammo stay intact", {"equipped":gun.equipped,"owned":gun.owns_rifle(),"mag":gun.get_state().ammo,"reserve":gun.get_state().reserve}): return false
	return check(snapshot() == p and FileAccess.get_sha256(file) == hash and FileAccess.get_sha256(file + ".bak") == backup,
		"controller backpack leaves exact campaign save and active sortie unchanged")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy() and await _arm(): await _probe()
	finish()
