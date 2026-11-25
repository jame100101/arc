extends "res://tests/test_ridge_input.gd"
## Actual M6 entry and pickups; synthesize existing LT axis, not an action override.
const PROFILE := "user://arc_campaign_v1.json"

func _lt(value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_TRIGGER_LEFT
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _verify() -> bool:
	var rig: CameraRig = player.get_node("CameraRig")
	var melee: Node = mission.melee
	var gun: Node = mission.firearm
	var before := snapshot()
	var hash := FileAccess.get_sha256(PROFILE)
	var base := rig.get_camera().fov
	_lt(1.0)
	await ticks(35)
	if not check(rig.is_focusing() and not gun.equipped and melee.main_hand.is_empty()
		and melee.off_hand.is_empty() and melee.phase != "block" and rig.get_camera().fov < base,
		"actual unarmed LT focuses camera but does not enter melee block", {"fov":rig.get_camera().fov,"phase":melee.phase}): return false
	_lt(0.0)
	await ticks(10)
	var sword: Dictionary = melee.targets.filter(func(t): return t.weapon == "sword")[0]
	var p: Vector3 = sword.body.global_position
	if not await move_to(p + Vector3(0,0,-1.25),"north of authored sword",0.10): return false
	if not await move_to(p + Vector3(0,0,-0.55),"inside actual sword pickup envelope",0.08): return false
	await ticks(15)
	var nearby: Dictionary = mission.get_ui_state()
	if not check(nearby.get("interaction_id") == sword.id and nearby.get("interaction_ready"),
		"normally positioned sword shows the actual ready pickup", {"actual":nearby.get("interaction_id"),"ready":nearby.get("interaction_ready"),"player":str(player.global_position),"sword":str(p)}): return false
	push_key(KEY_E,true)
	await ticks(150)
	push_key(KEY_E,false)
	await ticks(20)
	if not check(sword.taken and melee.main_hand == "sword", "actual E pickup equips the real sword"): return false
	_lt(1.0)
	await ticks(12)
	if not check(rig.is_focusing() and melee.phase == "block" and not gun.equipped,
		"actual LT with sword starts live melee block", {"phase":melee.phase}): return false
	_lt(0.0)
	await ticks(20)
	if not check(melee.phase != "block", "LT release ends live sword block"): return false
	if not await _arm(): return false
	_lt(1.0)
	await ticks(85)
	if not check(gun.equipped and gun.pose.aiming and rig.firearm_equipped and rig.is_focusing()
		and melee.phase != "block" and rig.get_camera().fov < rig.focus_fov,
		"actual LT with rifle aims; it does not block", {"fov":rig.get_camera().fov,"phase":melee.phase}): return false
	_lt(0.0)
	await ticks(15)
	if not check(not gun.pose.aiming and not rig.is_focusing() and snapshot() == before and FileAccess.get_sha256(PROFILE) == hash,
		"release ends rifle aiming; loadout and trigger manipulation do not write campaign profile"): return false
	var source := FileAccess.get_file_as_string("res://scripts/ui/field_hud.gd")
	var guide := source.split("func _draw_guide()", true)[1].split("func _draw_completed()", true)[0]
	return check(guide.contains('["LT","近战格挡 / 枪械瞄准"]') and not guide.contains("持武器时格挡"),
		"guide states the observed controller context split")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if await _deploy(): await _verify()
	_lt(0.0)
	finish()
