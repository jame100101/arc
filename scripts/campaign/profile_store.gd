extends RefCounted
## Single writer. Same-directory replace after validation; keep previous good
## snapshot. Interrupted temp files are never promoted. No broad user:// writes.
const SCHEMA := 1
const MAX_BYTES := 4 * 1024 * 1024
const LIMIT := 2147483647
const DEFAULT_PATH := "user://arc_campaign_v1.json"
const WEB_PREVIEW_PATH := "user://arc_web_preview_v1.json"

var _path: String
var _baseline: Dictionary
var recovery_source := ""

func _init(path: String = DEFAULT_PATH) -> void:
	_path = ProjectSettings.globalize_path(path)

static func new_profile() -> Dictionary:
	var starting_mission := "depot_dispatch" if OS.has_feature("arc_web_preview") else "pine_recovery"
	return {
		"schema": SCHEMA, "generation": 0, "next_sortie": 1,
		"active": {}, "receipts": {}, "completed_missions": [],
		"unlocked_missions": [starting_mission], "stash": {},
		"loadout": {}, "growth": {}, "character_id": "human", "settings": {},
	}

func load_profile() -> Dictionary:
	recovery_source = ""
	var envelope := _read(_path)
	if envelope.error == ERR_UNAVAILABLE:
		return envelope
	if envelope.error not in [OK, ERR_FILE_CORRUPT, ERR_FILE_NOT_FOUND]:
		return envelope
	if envelope.error != OK:
		var backup := _read(_path + ".bak")
		if backup.error == ERR_UNAVAILABLE:
			return backup
		if backup.error == OK:
			recovery_source = "backup"
			envelope = backup
		elif envelope.error == ERR_FILE_NOT_FOUND and backup.error == ERR_FILE_NOT_FOUND:
			envelope = {"error": OK, "profile": new_profile()}
		else:
			return {"error": ERR_FILE_CORRUPT}
	_baseline = Dictionary(envelope.profile).duplicate(true)
	return {"error": OK, "profile": _baseline.duplicate(true), "recovery_source": recovery_source}

func write_profile(document: Dictionary) -> Error:
	if _baseline.is_empty():
		return ERR_UNCONFIGURED
	# Refuse stale writers instead of silently replacing a different snapshot.
	var current := _read(_path)
	if current.error not in [OK, ERR_FILE_CORRUPT, ERR_FILE_NOT_FOUND]:
		return current.error
	var backing_up: bool = current.error == OK
	if not backing_up:
		current = _read(_path + ".bak")
	var matched: bool = current.error == OK and current.profile == _json_roundtrip(_baseline)
	var first := (
		not FileAccess.file_exists(_path) and not FileAccess.file_exists(_path + ".bak")
		and _baseline == new_profile()
	)
	if not matched and not first:
		return ERR_BUSY
	var next := document.duplicate(true)
	next["generation"] = int(_baseline.generation) + 1
	if not _valid_profile(next):
		return ERR_INVALID_DATA
	var raw := JSON.stringify(next)
	if raw.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_OUT_OF_MEMORY
	var main_temp := _path + ".tmp"
	var error := _write_checked(main_temp, raw, next)
	if error != OK:
		return error
	if backing_up or first:
		var backup_temp := _path + ".bak.tmp"
		var backup_profile: Dictionary = current.profile if backing_up else _baseline
		error = _write_checked(backup_temp, JSON.stringify(backup_profile), backup_profile)
		if error == OK:
			error = DirAccess.rename_absolute(backup_temp, _path + ".bak")
		if error != OK:
			DirAccess.remove_absolute(main_temp)
			return error
	error = DirAccess.rename_absolute(main_temp, _path)
	if error != OK:
		DirAccess.remove_absolute(main_temp)
		return error
	_baseline = next
	recovery_source = ""
	return OK

func _write_checked(path: String, raw: String, expected: Dictionary) -> Error:
	if DirAccess.dir_exists_absolute(path):
		return ERR_CANT_CREATE
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(raw)
	file.flush()
	var error := file.get_error()
	file.close()
	if error == OK:
		var check := _read(path)
		if check.error != OK or check.profile != _json_roundtrip(expected):
			error = ERR_FILE_CANT_WRITE
	if error != OK:
		DirAccess.remove_absolute(path)
	return error

func _read(path: String) -> Dictionary:
	if DirAccess.dir_exists_absolute(path):
		return {"error": ERR_FILE_CANT_OPEN}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": FileAccess.get_open_error()}
	if file.get_length() > MAX_BYTES:
		return {"error": ERR_FILE_CORRUPT}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		return {"error": ERR_FILE_CORRUPT}
	var data: Dictionary = json.data
	var schema: Variant = data.get("schema")
	if _integer(schema, 1) and int(schema) > SCHEMA:
		return {"error": ERR_UNAVAILABLE}
	if not _valid_profile(data):
		return {"error": ERR_FILE_CORRUPT}
	return {"error": OK, "profile": data}

static func _json_roundtrip(data: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(data))

static func _integer(value: Variant, minimum: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)) and float(value) >= minimum and float(value) <= LIMIT

static func _ids(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen := {}
	for key in value:
		if not key is String or key.is_empty() or seen.has(key):
			return false
		seen[key] = true
	return true

static func _counts(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for key in value:
		if not key is String or key.is_empty() or not _integer(value[key], 0):
			return false
	return true

static func _sortie_identity(id: Variant, next_id: int) -> bool:
	if not id is String or not id.begins_with("sortie-"):
		return false
	var suffix: String = id.trim_prefix("sortie-")
	return suffix.is_valid_int() and suffix == str(int(suffix)) and int(suffix) > 0 and int(suffix) < next_id

static func _valid_profile(data: Dictionary) -> bool:
	if not _integer(data.get("schema"), 1) or int(data["schema"]) != SCHEMA:
		return false
	if not _integer(data.get("generation"), 0) or not _integer(data.get("next_sortie"), 1):
		return false
	if not _ids(data.get("completed_missions")) or not _ids(data.get("unlocked_missions")) or not _counts(data.get("stash")):
		return false
	for mission in data.completed_missions:
		if not mission in data.unlocked_missions:
			return false
	for key in ["active", "receipts", "loadout", "growth", "settings"]:
		if not data.get(key) is Dictionary:
			return false
	if not data.get("character_id") in ["human", "endoskeleton"]:
		return false
	var next_id := int(data.next_sortie)
	for id in data.receipts:
		var receipt: Variant = data.receipts[id]
		if not _sortie_identity(id, next_id) or not receipt is Dictionary:
			return false
		if receipt.get("id") != id or not receipt.get("mission_id") in data.unlocked_missions:
			return false
		if not receipt.get("outcome") in ["extracted", "failed", "abandoned"] or not _counts(receipt.get("rewards")):
			return false
		if receipt.outcome != "extracted" and not receipt.rewards.is_empty():
			return false
	var active: Dictionary = data.active
	if not active.is_empty():
		var id: Variant = active.get("id")
		if not _sortie_identity(id, next_id) or data.receipts.has(id):
			return false
		if not active.get("character_id") in ["human", "endoskeleton"]:
			return false
		if not active.get("mission_id") in data.unlocked_missions or not _ids(active.get("interactions")) or not active.get("extraction_confirmed") is bool:
			return false
	return true
