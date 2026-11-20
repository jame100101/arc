extends SceneTree
const S = preload("res://scripts/campaign/sortie_service.gd")
const Store = preload("res://scripts/campaign/profile_store.gd")
const C = preload("res://scripts/campaign/mission_catalog.gd")
const PATH := "user://durable_service_fixture.json"
var passed:=0
var failed:=0

func expect(ok:bool, note:String) -> void:
	print("PASS|" if ok else "FAIL|",note)
	if ok:passed+=1
	else:failed+=1

func start(service:RefCounted, mission:=C.RIDGE_SIDE_ID, choice:=C.RIDGE_LOADOUT_BASIC) -> String:
	var r:Dictionary=service.deploy(mission,choice)
	expect(r.error==OK,"deploy "+mission)
	return str(r.get("sortie",{}).get("id",""))

func objectives(service:RefCounted,id:String) -> void:
	expect(service.record_interaction(id,C.RIDGE_JAMMER_DISABLED)==OK,"record jammer")
	expect(service.record_interaction(id,C.RIDGE_SIGNAL_SAMPLED)==OK,"record scan")

func _initialize() -> void:
	var old:=Store.new_profile()
	old.completed_missions.append(C.RIDGE_MISSION_ID)
	old.unlocked_missions.append(C.RIDGE_MISSION_ID)
	old.unlocked_missions.append(C.RIDGE_SIDE_ID)
	old.stash[C.RIDGE_REWARD]=1
	var store:=Store.new(PATH)
	expect(store.load_profile().error==OK and store.write_profile(old)==OK,"old V1 fixture writes without new fields")
	var s:=S.new()
	expect(s.open(PATH)==OK and not s.snapshot().stash.has(C.RIDGE_DURABLE_PULSE),"old V1 opens without free pulse")
	var id:=start(s,C.MISSION_ID)
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==ERR_DOES_NOT_EXIST and not s.can_issue_ridge_pulse(id),"normal Pine cannot authenticate/issue Ridge gear")
	expect(s.settle(id,S.ABANDONED).error==OK,"Pine clean abandon")
	id=start(s,C.RIDGE_SIDE_ID,C.RIDGE_DURABLE_PULSE)
	expect(s.snapshot().active.get("ridge_loadout")==C.RIDGE_LOADOUT_BASIC and not s.can_issue_ridge_pulse(id),
		"unowned Pulse request normalizes to Basic")
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==ERR_UNAUTHORIZED,"early optional evidence rejected")
	objectives(s,id)
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==OK,"optional after objectives")
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==OK,"duplicate optional is idempotent")
	var failed_receipt:Dictionary=s.settle(id,S.FAILED)
	expect(failed_receipt.error==OK and failed_receipt.receipt.rewards.is_empty() and not s.snapshot().stash.has(C.RIDGE_DURABLE_PULSE),"failed with optional evidence pays none")
	id=start(s)
	objectives(s,id)
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==OK,"optional evidence on abandoned sortie")
	var abandoned:Dictionary=s.settle(id,S.ABANDONED)
	expect(abandoned.error==OK and abandoned.receipt.rewards.is_empty() and not s.snapshot().stash.has(C.RIDGE_DURABLE_PULSE),"unconfirmed abandon pays none")
	id=start(s)
	objectives(s,id)
	expect(s.confirm_extraction(id)==OK,"first confirm without gear")
	var only_archive:Dictionary=s.settle(id,S.EXTRACTED)
	expect(only_archive.error==OK and only_archive.receipt.rewards=={C.RIDGE_SIDE_REWARD:1},"first clear untouched when no gear")
	id=start(s)
	objectives(s,id)
	var tmp:=ProjectSettings.globalize_path(PATH+".tmp")
	expect(DirAccess.make_dir_absolute(tmp)==OK,"block optional write")
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)!=OK and not C.RIDGE_PULSE_RECOVERED in s.snapshot().active.interactions,"optional write failure leaves zero acquisition")
	expect(DirAccess.remove_absolute(tmp)==OK,"release optional write block")
	expect(s.record_interaction(id,C.RIDGE_PULSE_RECOVERED)==OK and s.confirm_extraction(id)==OK,"durable evidence persisted before extraction")
	expect(DirAccess.make_dir_absolute(tmp)==OK,"block final settlement write")
	var before:=s.snapshot()
	expect(s.settle(id,S.EXTRACTED).error!=OK and s.snapshot()==before,"atomic failure retains confirmed active & zero gear")
	expect(DirAccess.remove_absolute(tmp)==OK,"release atomic write block")
	var recovered:=S.new()
	expect(recovered.open(PATH)==OK and bool(recovered.snapshot().active.extraction_confirmed),"fresh service reopens confirmed active")
	var success:Dictionary=recovered.settle(id,S.EXTRACTED)
	expect(success.error==OK and success.receipt.rewards=={C.RIDGE_DURABLE_PULSE:1},"recovery settles only new gear after first clear")
	expect(recovered.settle(id,S.EXTRACTED).get("already_settled",false),"duplicate settlement returns same receipt")
	expect(recovered.snapshot().stash.get(C.RIDGE_DURABLE_PULSE)==1.0 and recovered.snapshot().stash.get(C.RIDGE_SIDE_REWARD)==1.0,"exactly one archive and one durable copy")
	var basic:=start(recovered)
	expect(recovered.snapshot().active.get("ridge_loadout")==C.RIDGE_LOADOUT_BASIC and not recovered.can_issue_ridge_pulse(basic),
		"owned profile still defaults to Basic with no issue")
	expect(recovered.settle(basic,S.ABANDONED).error==OK,"Basic is an ordinary valid run")
	var invalid:=start(recovered,C.RIDGE_SIDE_ID,"invalid")
	expect(recovered.snapshot().active.get("ridge_loadout")==C.RIDGE_LOADOUT_BASIC and not recovered.can_issue_ridge_pulse(invalid),
		"unknown stable ID normalizes to Basic")
	expect(recovered.settle(invalid,S.FAILED).error==OK and recovered.has_ridge_pulse_entitlement(),
		"failed fallback retains prior legitimate entitlement")
	var next:=start(recovered,C.RIDGE_SIDE_ID,C.RIDGE_DURABLE_PULSE)
	expect(recovered.snapshot().active.get("ridge_loadout")==C.RIDGE_DURABLE_PULSE
		and recovered.can_issue_ridge_pulse(next) and not recovered.can_issue_ridge_pulse(id),
		"only eligible explicit current choice issues owned Pulse")
	var resume:=S.new()
	expect(resume.open(PATH)==OK and resume.snapshot().active.get("ridge_loadout")==C.RIDGE_DURABLE_PULSE
		and resume.can_issue_ridge_pulse(next),"fresh service sees normalized choice and sortie in one write")
	objectives(recovered,next)
	expect(recovered.record_interaction(next,C.RIDGE_PULSE_RECOVERED)==OK and recovered.confirm_extraction(next)==OK,"already-owned extraction is valid")
	var replay:Dictionary=recovered.settle(next,S.EXTRACTED)
	expect(replay.error==OK and replay.receipt.rewards.is_empty() and recovered.snapshot().stash.get(C.RIDGE_DURABLE_PULSE)==1.0,"already-owned replay adds no gear")
	print("DURABLE_SERVICE_RESULT|",passed,"|",failed)
	quit(int(failed != 0))
