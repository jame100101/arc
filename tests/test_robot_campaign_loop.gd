extends "res://tests/test_normal_sortie.gd"
## Real avatar selection, M1 in-place redeploy, extraction, Return and same-profile fresh read.
const APPEARANCE := preload("res://scripts/player/appearance_catalog.gd")
const ENDO := preload("res://scripts/player/endoskeleton_shell.gd")
const FILE := "user://arc_campaign_v1.json"

func _robot_in_field(label: String) -> bool:
	var model := player.get_node("Model")
	var skeleton: Skeleton3D = model.skeleton
	var shell := skeleton.get_node_or_null("RobotShell")
	var part_count := 0
	if shell is ENDO: part_count = shell.parts.size()
	var active: Dictionary = snapshot().get("active", {})
	return check(active.get("character_id") == APPEARANCE.ROBOT and APPEARANCE.active_id() == APPEARANCE.ROBOT
		and shell is ENDO and part_count > 0 and shell.hidden_source_count > 0 and model.anim_tree.active
		and player.input_enabled and player.is_on_floor() and not paused,
		label, {"id":active.get("id"),"character":active.get("character_id"),"mechanical_parts":part_count,
			"bone_count":skeleton.get_bone_count()})

func _read_receipts() -> bool:
	var p := snapshot()
	var receipts: Dictionary = p.get("receipts", {})
	var first: Dictionary = receipts.get("sortie-1", {})
	var second: Dictionary = receipts.get("sortie-2", {})
	return check(p.get("active", {}).is_empty() and receipts.size() == 2 and p.get("character_id") == APPEARANCE.ROBOT
		and first.get("outcome") == "abandoned" and first.get("rewards", {}).is_empty()
		and second.get("outcome") == "extracted" and second.get("rewards", {}).size() == 1
		and int(second.get("rewards", {}).get("pine_recovery_token",0)) == 1
		and int(p.get("stash", {}).get("pine_recovery_token",0)) == 1 and "pine_relay" in p.get("unlocked_missions",[]),
		"two distinct receipts: unpaid abandon, one normal paid clear and next operation unlock",
		{"character":p.get("character_id"),"receipts":receipts,"stash":p.get("stash")})

func _menu_robot() -> bool:
	return check(APPEARANCE.active_id() == APPEARANCE.ROBOT and snapshot().get("character_id") == APPEARANCE.ROBOT
		and current_scene.selection_summary.text.ends_with("机械骨骼"), "real menu retains the stored mechanical selection")

func _loop() -> bool:
	if not check(snapshot().get("character_id") == APPEARANCE.HUMAN
		and APPEARANCE.active_id() == APPEARANCE.HUMAN and not FileAccess.file_exists(FILE),
		"fresh normal menu defaults to human and starts without a campaign file"): return false
	var menu := current_scene
	if not check(await click(menu.character_buttons[0]), "actual mechanical character button clicked"): return false
	if not _menu_robot() or not await deploy() or not _robot_in_field("first live M1 uses the actual mechanical shell"): return false
	if not await move_to(Vector3(17.7,0,34),"first-route supply A") or not await interact("supply_a"): return false
	if not await pause_redeploy() or not _robot_in_field("in-place Redeploy keeps the same playable mechanical appearance"): return false
	if not check(mission.cargo == 0 and not mission.battery and not mission.powered
		and snapshot().get("active",{}).get("interactions",[]).is_empty(),
		"new active mechanical sortie does not inherit old field loot or objectives"): return false
	if not await live_route() or not _read_receipts(): return false
	var paid := snapshot()
	var hash := FileAccess.get_sha256(FILE)
	if not await return_after_settlement() or not _menu_robot(): return false
	return check(snapshot() == paid and FileAccess.get_sha256(FILE) == hash, "ordinary settlement Return does not rewrite paid profile")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign authority available"): finish(); return
	if mode == "read":
		_menu_robot()
		_read_receipts()
	else:
		await _loop()
	finish()
