extends SceneTree
## Model old M2-complete profiles and adversarial service ordering. Physical
## survey correctness is covered separately by test_pine_survey_input.
const Service = preload("res://scripts/campaign/sortie_service.gd")
const Store = preload("res://scripts/campaign/profile_store.gd")
const MISSION := "pine_survey"
const REPORT := "survey_report"
const NORTH := "survey_north"
const SOUTH := "survey_south"
const PATH := "user://isolated_survey_service.json"
var failures := 0
var passes := 0

func _initialize() -> void:
	_verify()
	print("ARC_PINE_SURVEY_SERVICE %d PASS %d FAIL" % [passes, failures])
	quit(int(failures > 0))

func _verify() -> void:
	var s := Service.new()
	if not _check(s.open(PATH) == OK, "fresh profile"): return
	_check(s.deploy(MISSION).get("error") != OK, "new profile cannot deploy M3")
	var legacy := Store.new_profile()
	legacy.next_sortie = 3
	legacy.generation = 4
	legacy.completed_missions = ["pine_recovery", "pine_relay"]
	legacy.unlocked_missions = legacy.completed_missions.duplicate()
	legacy.receipts = {
		"sortie-1": {"id":"sortie-1", "mission_id":"pine_recovery", "outcome":"extracted", "rewards":{"pine_recovery_token":1}},
		"sortie-2": {"id":"sortie-2", "mission_id":"pine_relay", "outcome":"extracted", "rewards":{"relay_record":1}}}
	legacy.stash = {"pine_recovery_token":1, "relay_record":1}
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if not _check(file != null, "legacy fixture written"): return
	file.store_string(JSON.stringify(legacy))
	file.close()
	if not _check(s.open(PATH) == OK, "prior M2 profile opens"): return
	var migrated := s.snapshot()
	_check(migrated.unlocked_missions.count(MISSION) == 1 and _prior_stash(migrated.stash) and migrated.receipts.size() == 2, "only unlock reconciled")
	_check(s.open(PATH) == OK and s.snapshot().generation == migrated.generation, "legacy upgrade idempotent")
	var id := str(s.deploy(MISSION).get("sortie", {}).get("id",""))
	if not _check(not id.is_empty(), "M3 deploys"): return
	_check(s.record_interaction(id, "") != OK and s.record_interaction(id,"console") != OK and s.record_interaction(id,"relay_cache") != OK, "old and empty events rejected")
	_check(s.confirm_extraction(id) != OK and s.settle(id,"extracted").get("error") != OK, "no extraction with no stations")
	_check(s.record_interaction(id,SOUTH) == OK and s.confirm_extraction(id) != OK, "south can be first but cannot extract alone")
	var generation: int = s.snapshot().generation
	_check(s.record_interaction(id,SOUTH) == OK and s.snapshot().generation == generation, "repeat station does not mutate or count")
	var failed := s.settle(id,"failed")
	_check(failed.get("error") == OK and failed.get("receipt",{}).get("rewards",{}) == {} and _prior_stash(s.snapshot().stash), "partial failure gives no payout")
	var retry := str(s.deploy(MISSION).get("sortie",{}).get("id",""))
	if not _check(not retry.is_empty() and retry != id and s.record_interaction(id,NORTH) != OK and s.snapshot().active.interactions.is_empty(), "retry rejects callback from former sortie and starts with no marks"): return
	_check(s.record_interaction(retry,NORTH) == OK and s.confirm_extraction(retry) != OK, "north can also be first; no carryover")
	_check(s.record_interaction(retry,SOUTH) == OK and s.confirm_extraction(retry) == OK, "two marks permit trusted extraction")
	var result := s.settle(retry,"extracted")
	_check(result.get("error") == OK and result.get("receipt",{}).get("rewards",{}) == {REPORT:1}, "correct one-time reward")
	_check(s.settle(retry,"extracted").get("already_settled",false) and int(s.snapshot().stash.get(REPORT,0)) == 1, "duplicate settlement inert")
	var reload := Service.new()
	_check(reload.open(PATH) == OK and int(reload.snapshot().stash.get(REPORT,0)) == 1 and reload.snapshot().completed_missions.count(MISSION) == 1, "independent store reload sees one report")

func _check(ok: bool, label: String) -> bool:
	if ok: passes += 1
	else: failures += 1
	print(("PASS " if ok else "FAIL ") + label)
	return ok

func _prior_stash(stash: Dictionary) -> bool:
	return stash.size() == 2 and int(stash.get("pine_recovery_token",0)) == 1 and int(stash.get("relay_record",0)) == 1
