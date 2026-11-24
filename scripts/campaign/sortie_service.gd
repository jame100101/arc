extends RefCounted
## Runtime seam for the trusted scene adapter. Client/UI should only deploy,
## inspect and abandon. Do not forward raw input or UI values as scene evidence.
const Store = preload("res://scripts/campaign/profile_store.gd")
const Catalog = preload("res://scripts/campaign/mission_catalog.gd")
const EXTRACTED := "extracted"
const ABANDONED := "abandoned"
const FAILED := "failed"

var _store: RefCounted
var _profile: Dictionary = {}
var recovery_source := ""

func open(path: String = Store.DEFAULT_PATH) -> Error:
	_store = Store.new(path)
	_profile = {}
	var result: Dictionary = _store.load_profile()
	recovery_source = str(result.get("recovery_source", ""))
	if result.error != OK:
		return result.error
	_profile = result.profile
	# Older v1 profiles may have completed a mission before its successor shipped.
	# Reconcile only the unlocked IDs, never replay rewards or receipts.
	var next := snapshot()
	for completed in next.completed_missions:
		for successor in Catalog.get_mission(completed).get("unlocks", []):
			if not successor in next.unlocked_missions:
				next.unlocked_missions.append(successor)
	if next.unlocked_missions == _profile.unlocked_missions:
		return OK
	var source := recovery_source
	var error := _commit(next)
	recovery_source = source
	if error != OK:
		_profile = {}
	return error

func snapshot() -> Dictionary:
	return _profile.duplicate(true)

func choose_character(id: String) -> Error:
	if _profile.is_empty():
		return ERR_UNCONFIGURED
	# Match existing Appearance catalog. Debug model overrides are never stored.
	if not id in ["human", "endoskeleton"]:
		return ERR_INVALID_PARAMETER
	if _profile.character_id == id:
		return OK
	if not _profile.active.is_empty():
		return ERR_BUSY
	var next := snapshot()
	next.character_id = id
	return _commit(next)

func last_receipt() -> Dictionary:
	if _profile.is_empty():
		return {}
	var latest_serial := 0
	var latest: Dictionary = {}
	for id in _profile.receipts:
		var serial := int(id.trim_prefix("sortie-"))
		if serial > latest_serial:
			latest_serial = serial
			latest = _profile.receipts[id]
	return latest.duplicate(true)

func has_ridge_pulse_entitlement() -> bool:
	return not _profile.is_empty() and int(_profile.stash.get(Catalog.RIDGE_DURABLE_PULSE, 0)) > 0

func deploy(mission_id: String, ridge_choice := Catalog.RIDGE_LOADOUT_BASIC) -> Dictionary:
	if _profile.is_empty():
		return {"error": ERR_UNCONFIGURED}
	if not _profile.active.is_empty():
		return {"error": ERR_BUSY}
	if not mission_id in _profile.unlocked_missions or Catalog.get_mission(mission_id).is_empty():
		return {"error": ERR_DOES_NOT_EXIST}
	return _commit_deployment(snapshot(), mission_id, ridge_choice)

## Replace only an unconfirmed live sortie. An unpaid abandon and a new
## deployment become visible in the same durable generation, or neither does.
func replace_active(sortie_id: String, mission_id: String, ridge_choice := Catalog.RIDGE_LOADOUT_BASIC) -> Dictionary:
	if not _is_active(sortie_id):
		return {"error": ERR_DOES_NOT_EXIST}
	var active: Dictionary = _profile.active
	if bool(active.extraction_confirmed) or active.mission_id != mission_id:
		return {"error": ERR_UNAUTHORIZED}
	if not mission_id in _profile.unlocked_missions or Catalog.get_mission(mission_id).is_empty():
		return {"error": ERR_DOES_NOT_EXIST}
	var next := snapshot()
	next.receipts[sortie_id] = {"id": sortie_id, "mission_id": mission_id, "outcome": ABANDONED, "rewards": {}}
	return _commit_deployment(next, mission_id, ridge_choice)

func _commit_deployment(next: Dictionary, mission_id: String, ridge_choice: String) -> Dictionary:
	var serial := int(next.next_sortie)
	next.next_sortie = serial + 1
	next.active = {"id": "sortie-%d" % serial, "mission_id": mission_id, "character_id": next.character_id, "interactions": [], "extraction_confirmed": false}
	if mission_id == Catalog.RIDGE_SIDE_ID:
		next.active.ridge_loadout = (Catalog.RIDGE_DURABLE_PULSE
			if ridge_choice == Catalog.RIDGE_DURABLE_PULSE and has_ridge_pulse_entitlement()
			else Catalog.RIDGE_LOADOUT_BASIC)
	var error := _commit(next)
	return {"error": error, "sortie": _profile.active.duplicate(true) if error == OK else {}}

func record_interaction(sortie_id: String, interaction_id: String) -> Error:
	if interaction_id.is_empty() or not _is_active(sortie_id):
		return ERR_DOES_NOT_EXIST
	var active: Dictionary = _profile.active
	var mission := Catalog.get_mission(active.mission_id)
	if interaction_id in active.interactions:
		return OK
	if interaction_id == mission.relay_interaction:
		if not _has_supplies(mission, active.interactions):
			return ERR_UNAUTHORIZED
	elif interaction_id in mission.post_relay_interactions:
		if not mission.relay_interaction in active.interactions:
			return ERR_UNAUTHORIZED
	elif interaction_id == Catalog.RIDGE_PULSE_RECOVERED and active.mission_id == Catalog.RIDGE_SIDE_ID:
		# Owned scene adapter sends this after it freezes extraction provenance.
		if (not Catalog.RIDGE_JAMMER_DISABLED in active.interactions
				or not Catalog.RIDGE_SIGNAL_SAMPLED in active.interactions):
			return ERR_UNAUTHORIZED
	elif not interaction_id in mission.required_interactions:
		return ERR_DOES_NOT_EXIST
	var next := snapshot()
	next.active.interactions.append(interaction_id)
	return _commit(next)

## Trusted map adapter calls only from this sortie's bound mission_completed after
## the map validates physical extraction, held zone and live character state.
func confirm_extraction(sortie_id: String) -> Error:
	if not _is_active(sortie_id):
		return ERR_DOES_NOT_EXIST
	var active: Dictionary = _profile.active
	var mission := Catalog.get_mission(active.mission_id)
	if not _has_supplies(mission, active.interactions) or (not str(mission.relay_interaction).is_empty() and not mission.relay_interaction in active.interactions):
		return ERR_UNAUTHORIZED
	for id in mission.post_relay_interactions:
		if not id in active.interactions:
			return ERR_UNAUTHORIZED
	if active.extraction_confirmed:
		return OK
	var next := snapshot()
	next.active.extraction_confirmed = true
	return _commit(next)

func settle(sortie_id: String, outcome: String) -> Dictionary:
	if _profile.is_empty():
		return {"error": ERR_UNCONFIGURED}
	if not outcome in [EXTRACTED, ABANDONED, FAILED]:
		return {"error": ERR_INVALID_PARAMETER}
	if _profile.receipts.has(sortie_id):
		return {"error": OK, "receipt": _profile.receipts[sortie_id].duplicate(true), "already_settled": true}
	if not _is_active(sortie_id):
		return {"error": ERR_DOES_NOT_EXIST}
	var active: Dictionary = _profile.active
	if bool(active.extraction_confirmed) != (outcome == EXTRACTED):
		return {"error": ERR_UNAUTHORIZED}
	var next := snapshot()
	var receipt := {"id": sortie_id, "mission_id": active.mission_id, "outcome": outcome, "rewards": {}}
	if outcome == EXTRACTED and not active.mission_id in next.completed_missions:
		var mission := Catalog.get_mission(active.mission_id)
		receipt.rewards = mission.rewards.duplicate(true)
		next.completed_missions.append(active.mission_id)
		for id in mission.rewards:
			next.stash[id] = int(next.stash.get(id, 0)) + int(mission.rewards[id])
		for id in mission.unlocks:
			if not id in next.unlocked_missions:
				next.unlocked_missions.append(id)
	if (outcome == EXTRACTED and active.mission_id == Catalog.RIDGE_SIDE_ID
			and Catalog.RIDGE_PULSE_RECOVERED in active.interactions
			and int(next.stash.get(Catalog.RIDGE_DURABLE_PULSE, 0)) == 0):
		next.stash[Catalog.RIDGE_DURABLE_PULSE] = 1
		receipt.rewards[Catalog.RIDGE_DURABLE_PULSE] = 1
	next.receipts[sortie_id] = receipt
	next.active = {}
	var error := _commit(next)
	return {"error": error, "receipt": receipt.duplicate(true) if error == OK else {}, "already_settled": false}

func can_issue_ridge_pulse(sortie_id: String) -> bool:
	return (_is_active(sortie_id) and _profile.active.mission_id == Catalog.RIDGE_SIDE_ID
		and _profile.active.get("ridge_loadout", Catalog.RIDGE_LOADOUT_BASIC) == Catalog.RIDGE_DURABLE_PULSE
		and has_ridge_pulse_entitlement())

func _is_active(sortie_id: String) -> bool:
	return not _profile.is_empty() and _profile.active.get("id") == sortie_id

func _has_supplies(mission: Dictionary, interactions: Array) -> bool:
	for id in mission.required_interactions:
		if not id in interactions:
			return false
	return true

func _commit(next: Dictionary) -> Error:
	var error: Error = _store.write_profile(next)
	if error == OK:
		next.generation = int(_profile.generation) + 1
		_profile = JSON.parse_string(JSON.stringify(next))
		recovery_source = ""
	return error
