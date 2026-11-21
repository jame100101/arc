extends "res://tests/test_ridge_signal_input.gd"
## Exact ordinary mission input paths, with isolated IT-level save fault when requested.

const SessionSource = preload("res://scripts/campaign/campaign_session.gd")
const GENERIC := "进度已保存，可以返回菜单重新出击。"
const SIDELINE := "可选支线已解锁：山脊中继站 · 干扰源回收"

class FirstFinalCommitFault extends RefCounted:
	var inner: RefCounted
	var blocked := 0
	var result := OK
	func write_profile(doc: Dictionary) -> Error:
		var disk: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://arc_campaign_v1.json"))
		if blocked != 0 or not disk is Dictionary: return inner.write_profile(doc)
		var old: Dictionary = disk.get("active", {})
		var row: Dictionary = doc.get("receipts", {}).get(old.get("id", ""), {})
		if not old.get("extraction_confirmed", false) or old.get("mission_id") != "ridge_relay_defense" or row.get("outcome") != "extracted":
			return inner.write_profile(doc)
		var tmp := ProjectSettings.globalize_path("user://arc_campaign_v1.json.tmp")
		if DirAccess.make_dir_absolute(tmp) != OK: return ERR_CANT_CREATE
		blocked += 1
		result = inner.write_profile(doc)
		DirAccess.remove_absolute(tmp)
		return result

func _footer(text: String, id: String, label: String) -> bool:
	var hud: Node = mission.get_node("HUD")
	var footer: String = hud.get("_settlement_footer")
	var font: Font = hud.get("_field_font")
	if font == null: font = hud.get("_latin")
	var width := font.get_string_size(footer, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	return check(footer == text and campaign.settlement_successor(mission) == id and width < 550.0,
		label, {"text": footer, "width_design": width})

func _negative_in_memory() -> bool:
	var p := snapshot()
	var result: Dictionary = campaign.receipt.duplicate(true)
	var id: String = result.id
	var old := p.duplicate(true)
	old.receipts.erase(id)
	if not check(SessionSource.committed_successor(result, old).is_empty(),
			"missing committed receipt fails closed, read-only dictionary probe"): return false
	old = p.duplicate(true)
	old.unlocked_missions.erase(SIDE)
	if not check(SessionSource.committed_successor(result, old).is_empty(),
			"old profile missing successor unlock fails closed"): return false
	old = p.duplicate(true)
	old.completed_missions.append(SIDE)
	if not check(SessionSource.committed_successor(result, old).is_empty(),
			"already completed optional route is not advertised as new"): return false
	var unknown := result.duplicate(true)
	unknown.mission_id = "unmapped_old_mission"
	old = p.duplicate(true)
	old.receipts[id] = unknown
	if not check(SessionSource.committed_successor(unknown, old).is_empty(),
			"unknown old source mapping fails closed"): return false
	var rewardless := result.duplicate(true)
	rewardless.rewards = {}
	old = p.duplicate(true)
	old.receipts[id] = rewardless
	return check(SessionSource.committed_successor(rewardless, old).is_empty(),
		"even a committed rewardless main replay is not a first-clear hint")

func _main_with_optional_fault(fault: bool) -> bool:
	if not await _deploy(): return false
	if not check(campaign.settlement_successor(mission).is_empty(), "active M6 cannot recommend a route"): return false
	var proxy := FirstFinalCommitFault.new()
	if fault:
		var service: RefCounted = campaign.get("_service")
		proxy.inner = service.get("_store")
		service.set("_store", proxy)
	if not await _defend(): return false
	await frames(3)
	if fault:
		var retry := get_button_named("CampaignRetrySave")
		if not check(proxy.blocked == 1 and proxy.result == ERR_CANT_CREATE and campaign.last_error == ERR_CANT_CREATE
				and snapshot().active.get("extraction_confirmed") == true and not SIDE in snapshot().unlocked_missions and retry != null,
				"real final write blocked, original Retry Save offered without unlocked side"): return false
		if not _footer(GENERIC, "", "no next hint before commit when real Retry Save is visible"): return false
		if not check(await click(retry), "ordinary Retry Save click"): return false
		await frames(3)
	if not _settlement(): return false
	if not _footer(SIDELINE, SIDE, "actual M6 debrief labels the authentic next contract optional"): return false
	if not _negative_in_memory() or not await return_after_settlement(): return false
	return check(current_scene.entries[current_scene.selected].get("id", "") == "training"
		and current_scene.entries.any(func(entry): return entry.get("mission_id", "") == SIDE)
		and snapshot().get("active", {}).is_empty(), "unchanged training-default menu, real side reachable without auto-launch")

func _receipt(outcome: String, amount: int, gear_delta := 0) -> bool:
	return super._receipt(outcome, amount, gear_delta) and _footer(GENERIC, "",
		"optional " + outcome + " has no misleading next unlock")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal menu opened"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"ridge", "retry":
			await _main_with_optional_fault(mode == "retry")
		"failure":
			if await _deploy_signal(): await _enemy_signal_failure()
		"replay":
			if await _deploy_signal() and await _run_sample(false) and await _run_exit() and _receipt("extracted", 0):
				await return_after_settlement()
		_:
			check(false, "unknown successor evidence mode " + mode)
	finish()
