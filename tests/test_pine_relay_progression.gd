extends SceneTree
## Run "write", then "read" in separate Godot processes sharing an isolated
## XDG_DATA_HOME. This file exercises the service seam, not scene interactions.
const Service = preload("res://scripts/campaign/sortie_service.gd")
const Store = preload("res://scripts/campaign/profile_store.gd")
const RECOVERY := "pine_recovery"
const RELAY := "pine_relay"
const LOOT := "relay_record"
const PATH := "user://pine_relay_progression_test.json"
const LEGACY := "user://pine_relay_legacy_test.json"
var passes := 0
var failures := 0

func _initialize() -> void:
	match Array(OS.get_cmdline_user_args()):
		["write"]: _write()
		["read"]: _read()
		_: _check(false, "specify write or read")
	print("ARC_PINE_RELAY_SUMMARY %d PASS %d FAIL" % [passes, failures])
	quit(int(failures > 0))

func _write() -> void:
	if not _check(not FileAccess.file_exists(PATH) and not FileAccess.file_exists(LEGACY), "test home has no prior relay profiles"):
		return
	var s := Service.new()
	if not _check(s.open(PATH) == OK, "fresh profile opens"):
		return
	_check(_locked(s), "M2 locked on fresh profile")
	for outcome in ["failed", "abandoned"]:
		var id := _deploy(s, RECOVERY)
		if id.is_empty():
			return
		_check(s.settle(id, outcome).get("error") == OK and _locked(s), outcome + " M1 does not unlock M2")
	var recovery := _deploy(s, RECOVERY)
	if recovery.is_empty():
		return
	for event in ["supply_a", "supply_b", "battery", "console"]:
		_check(s.record_interaction(recovery, event) == OK, "M1 objective " + event)
	_check(s.confirm_extraction(recovery) == OK, "confirm M1 before settlement")
	_check(not RELAY in s.snapshot().unlocked_missions, "confirmation alone does not unlock M2")
	var first := s.settle(recovery, "extracted")
	_check(first.get("error") == OK and s.snapshot().unlocked_missions.count(RELAY) == 1, "M1 successful settlement unlocks M2 once")
	_check(s.settle(recovery, "extracted").get("already_settled") == true and s.snapshot().unlocked_missions.count(RELAY) == 1, "M1 duplicate receipt does not duplicate unlock")
	var id := _deploy(s, RELAY)
	if id.is_empty():
		return
	_check(s.confirm_extraction(id) != OK and s.settle(id, "extracted").get("error") != OK, "M2 extraction denied before objectives")
	_check(s.record_interaction(id, "relay_cache") != OK and s.snapshot().active.get("interactions", []).is_empty(), "M2 early cache rejected without mutation")
	_check(s.record_interaction(id, "supply_a") != OK, "M1 objective cannot be reused for M2")
	_check(s.record_interaction(id, "console") == OK and s.confirm_extraction(id) != OK, "M2 console opens cache but does not permit extraction")
	var generation: int = s.snapshot().generation
	_check(s.record_interaction(id, "console") == OK and s.snapshot().generation == generation, "M2 duplicate console is idempotent")
	_check(s.record_interaction(id, "relay_cache") == OK, "M2 cache accepted after console")
	_check(int(s.snapshot().stash.get(LOOT, 0)) == 0 and s.settle(id, "extracted").get("error") != OK, "M2 cache does not pay before extraction")
	_check(s.confirm_extraction(id) == OK and s.settle(id, "failed").get("error") != OK, "M2 confirmed extraction cannot become failure")
	var result := s.settle(id, "extracted")
	_check(result.get("error") == OK and result.get("receipt", {}).get("rewards", {}) == {LOOT: 1}, "successful M2 pays its distinct reward once")
	_check(_one_reward(s) and s.snapshot().completed_missions.count(RELAY) == 1, "persist M2 completion and one stash reward")
	_check(s.settle(id, "extracted").get("already_settled") == true and _one_reward(s), "M2 replayed receipt is idempotent")
	_seed_legacy()

func _read() -> void:
	var s := Service.new()
	if not _check(s.open(PATH) == OK and _one_reward(s) and s.snapshot().completed_missions.count(RELAY) == 1, "fresh process reloads M2 reward and completion"):
		return
	var prior := str(s.last_receipt().get("id", ""))
	_check(s.settle(prior, "extracted").get("already_settled") == true and _one_reward(s), "fresh process duplicate M2 settlement is inert")
	var id := _deploy(s, RELAY)
	if id.is_empty():
		return
	_check(id != prior and s.record_interaction(prior, "console") != OK, "new M2 run rejects previous run callback")
	_check(s.record_interaction(id, "console") == OK and s.record_interaction(id, "relay_cache") == OK and s.confirm_extraction(id) == OK, "new M2 run can reach extraction")
	var repeat := s.settle(id, "extracted")
	_check(repeat.get("error") == OK and repeat.get("receipt", {}).get("rewards", {}).is_empty() and _one_reward(s), "second physical M2 clear creates a receipt but no additional payout")
	_check_legacy()

func _seed_legacy() -> void:
	var old := Store.new_profile()
	old.generation = 12
	old.next_sortie = 2
	old.unlocked_missions = [RECOVERY]
	old.completed_missions = [RECOVERY]
	old.receipts = {"sortie-1": {"id": "sortie-1", "mission_id": RECOVERY, "outcome": "extracted", "rewards": {"pine_recovery_token": 1}}}
	old.stash = {"pine_recovery_token": 1}
	var file := FileAccess.open(LEGACY, FileAccess.WRITE)
	if not _check(file != null, "write previous version's completed M1 profile"):
		return
	file.store_string(JSON.stringify(old))
	file.close()

func _check_legacy() -> void:
	var s := Service.new()
	if not _check(FileAccess.file_exists(LEGACY) and s.open(LEGACY) == OK, "legacy completed M1 profile opens"):
		return
	var old := s.snapshot()
	_check(old.unlocked_missions.count(RELAY) == 1 and old.completed_missions == [RECOVERY], "legacy reconciliation adds only the missing M2 unlock")
	_check(_only_recovery_token(old.stash) and old.receipts.size() == 1 and s.last_receipt().get("id") == "sortie-1", "legacy reconciliation does not mint reward or add another settlement")
	var reopen := Service.new()
	_check(reopen.open(LEGACY) == OK and reopen.snapshot().get("unlocked_missions", []).count(RELAY) == 1, "repeated reconcile preserves single M2 unlock")
	var id := _deploy(reopen, RELAY)
	if id.is_empty():
		return
	_check(id == "sortie-2" and reopen.settle(id, "abandoned").get("receipt", {}).get("rewards", {}).is_empty() and _only_recovery_token(reopen.snapshot().stash), "legacy profile can deploy and abandon M2 without payout")

func _only_recovery_token(stash: Dictionary) -> bool:
	return stash.size() == 1 and int(stash.get("pine_recovery_token", 0)) == 1

func _locked(s: Service) -> bool:
	return not RELAY in s.snapshot().get("unlocked_missions", []) and s.deploy(RELAY).get("error") != OK

func _one_reward(s: Service) -> bool:
	return int(s.snapshot().get("stash", {}).get(LOOT, 0)) == 1

func _deploy(s: Service, mission: String) -> String:
	var result := s.deploy(mission)
	var id := str(result.get("sortie", {}).get("id", ""))
	_check(result.get("error") == OK and not id.is_empty(), "deploy " + mission)
	return id

func _check(ok: bool, label: String) -> bool:
	if ok:
		passes += 1
	else:
		failures += 1
	print(("PASS " if ok else "FAIL ") + label)
	return ok
