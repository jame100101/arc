extends SceneTree

const Service = preload("res://scripts/campaign/sortie_service.gd")
const Store = preload("res://scripts/campaign/profile_store.gd")
const Mission = preload("res://scripts/campaign/mission_catalog.gd")
const PATH := "user://seam_test.json"
var passes := 0
var failures := 0

func _initialize() -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args == ["write"]:
		_write_phase()
	elif args == ["read"]:
		_read_phase()
	elif args == ["recover"]:
		_recover_phase()
	else:
		_expect(false, "specify write, read or recover")
	print("ARC_CAMPAIGN_SUMMARY %d PASS %d FAIL" % [passes, failures])
	quit(int(failures != 0))

func _write_phase() -> void:
	var s := Service.new()
	_expect(s.open(PATH) == OK and s.snapshot().generation == 0, "open fresh")
	_expect(s.snapshot().character_id == "human" and s.last_receipt().is_empty(), "human default and no prior receipt")
	_expect(s.choose_character("box_robot") == ERR_INVALID_PARAMETER, "debug model is not persisted")
	_expect(s.choose_character("endoskeleton") == OK, "save gameplay appearance")
	_expect(s.deploy("training").error == ERR_DOES_NOT_EXIST, "training not a campaign sortie")
	var start := s.deploy(Mission.MISSION_ID)
	var id := str(start.get("sortie", {}).get("id", ""))
	_expect(start.error == OK and id == "sortie-1", "deploy first sortie: " + error_string(start.error))
	_expect(start.get("sortie",{}).get("character_id") == "endoskeleton" and s.choose_character("human") == ERR_BUSY, "deployment pins appearance")
	_expect(s.deploy(Mission.MISSION_ID).error == ERR_BUSY, "refuse second active sortie")
	_expect(s.record_interaction(id,"console") == ERR_UNAUTHORIZED and s.confirm_extraction(id) == ERR_UNAUTHORIZED, "refuse early relay and scene arrival")
	_expect(s.settle(id,Service.EXTRACTED).error == ERR_UNAUTHORIZED, "reject premature extracted settlement")
	_expect(s.record_interaction("sortie-999","supply_a") == ERR_DOES_NOT_EXIST and s.record_interaction(id,"rifle") == ERR_DOES_NOT_EXIST, "stale and nonobjective events ignored")
	for event in Mission.RECOVERY_EVENTS:
		_expect(s.record_interaction(id,event) == OK, "accept trusted scene adapter checkpoint " + event)
	var generation: int = s.snapshot().generation
	_expect(s.record_interaction(id,"battery") == OK and s.snapshot().generation == generation, "duplicate pickup does not write")
	_expect(s.record_interaction(id,"console") == OK, "relay gated by objectives")
	_expect(s.settle(id,Service.EXTRACTED).error == ERR_UNAUTHORIZED, "relay completion alone is not extraction")
	_expect(s.confirm_extraction(id) == OK and s.settle(id,Service.FAILED).error == ERR_UNAUTHORIZED, "confirmed extraction latches; late failure cannot replace")
	var before := s.snapshot()
	_expect(s.replace_active(id,Mission.MISSION_ID).error == ERR_UNAUTHORIZED and s.snapshot() == before,
		"atomic redeploy cannot replace confirmed settlement")
	_expect(s.replace_active("sortie-999",Mission.MISSION_ID).error == ERR_DOES_NOT_EXIST and s.snapshot() == before,
		"atomic redeploy ignores a stale sortie ID")
	var tmp := ProjectSettings.globalize_path(PATH + ".tmp")
	_expect(DirAccess.make_dir_absolute(tmp) == OK, "inject temp path failure")
	_expect(s.settle(id,Service.EXTRACTED).error != OK and s.snapshot() == before, "failed settlement retains retryable active and zero reward")
	var recovery := Service.new()
	_expect(recovery.open(PATH) == OK and recovery.snapshot() == before, "open during failed write reads previous checkpoint")
	_expect(DirAccess.remove_absolute(tmp) == OK, "release injected write blocker")
	var settle := s.settle(id,Service.EXTRACTED)
	_expect(settle.error == OK and settle.receipt.rewards.get(Mission.REWARD_ITEM) == 1, "confirmed extraction settles once")
	_expect(s.settle(id,Service.EXTRACTED).get("already_settled",false) and int(s.snapshot().stash.get(Mission.REWARD_ITEM,0)) == 1, "duplicate immediate settlement no reward")
	_expect(recovery.settle(id,Service.EXTRACTED).error == ERR_BUSY, "stale writer cannot overwrite newer successful settlement")
	var new_run := s.deploy(Mission.MISSION_ID)
	_expect(new_run.error == OK and new_run.sortie.id == "sortie-2", "deploy next sortie with stable new ID")

func _read_phase() -> void:
	var s := Service.new()
	_expect(s.open(PATH) == OK and s.recovery_source.is_empty(), "fresh process reopens primary")
	_expect(s.snapshot().active.get("id") == "sortie-2", "fresh process recovers interrupted sortie marker")
	_expect(s.snapshot().character_id == "endoskeleton" and s.last_receipt().get("id") == "sortie-1", "appearance and latest receipt reopen while next sortie active")
	var receipt := s.settle("sortie-1",Service.EXTRACTED)
	_expect(receipt.error == OK and receipt.already_settled and int(s.snapshot().stash.get(Mission.REWARD_ITEM,0)) == 1, "duplicate after engine restart pays zero additional reward")
	var abandoned := s.settle("sortie-2",Service.ABANDONED)
	_expect(abandoned.error == OK and abandoned.receipt.rewards.is_empty(), "abandon recovered sortie with no payout")
	_expect(s.choose_character("human") == OK, "appearance can change between sorties")
	var next := s.deploy(Mission.MISSION_ID)
	_expect(next.error == OK and next.sortie.id == "sortie-3", "re-deploy after abandon")
	var failed := s.settle("sortie-3",Service.FAILED)
	_expect(failed.error == OK and failed.receipt.rewards.is_empty(), "failure produces no payout")
	var repeat := s.deploy(Mission.MISSION_ID)
	var id := str(repeat.get("sortie", {}).get("id",""))
	for event in Mission.RECOVERY_EVENTS:
		s.record_interaction(id,event)
	s.record_interaction(id,"console")
	s.confirm_extraction(id)
	var extracted := s.settle(id,Service.EXTRACTED)
	_expect(extracted.error == OK and extracted.receipt.rewards.is_empty(), "repeat completion has receipt but no first-clear payout")

func _recover_phase() -> void:
	var s := Service.new()
	_expect(s.open(PATH) == OK and s.snapshot().receipts.get("sortie-3",{}).get("outcome") == "failed", "fresh process retains failed receipt")
	_expect(s.snapshot().character_id == "human" and s.last_receipt().get("id") == "sortie-4", "fresh process gets most recent settled sortie")
	var file := FileAccess.open(PATH,FileAccess.WRITE)
	file.store_string("{ damaged")
	file.close()
	var recovery := Service.new()
	_expect(recovery.open(PATH) == OK and recovery.recovery_source == "backup", "corrupt primary falls back explicitly to preceding verified backup")
	_expect(recovery.snapshot().active.get("id") == "sortie-4" and recovery.snapshot().active.get("extraction_confirmed"), "backup restores armed settlement checkpoint")
	var result := recovery.settle("sortie-4",Service.EXTRACTED)
	_expect(result.error == OK and result.receipt.rewards.is_empty() and int(recovery.snapshot().stash.get(Mission.REWARD_ITEM,0)) == 1, "backup can atomically repair and settle without minting")
	var repaired := Service.new()
	_expect(repaired.open(PATH) == OK and repaired.recovery_source.is_empty(), "reopen repaired primary")
	var newer := repaired.snapshot()
	newer.schema = Store.SCHEMA + 1
	file = FileAccess.open(PATH,FileAccess.WRITE)
	file.store_string(JSON.stringify(newer))
	file.close()
	var unknown := Service.new()
	_expect(unknown.open(PATH) == ERR_UNAVAILABLE and unknown.deploy(Mission.MISSION_ID).error == ERR_UNCONFIGURED, "future schema never falls back to old backup")
	for suffix in ["", ".bak"]:
		file = FileAccess.open(PATH + suffix,FileAccess.WRITE)
		file.store_string("{ broken " + suffix)
		file.close()
	var corrupt := Service.new()
	_expect(corrupt.open(PATH) == ERR_FILE_CORRUPT and corrupt.deploy(Mission.MISSION_ID).error == ERR_UNCONFIGURED, "both corrupt refuse to reset or overwrite")

func _expect(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("PASS " + label)
	else:
		failures += 1
		print("FAIL " + label)
