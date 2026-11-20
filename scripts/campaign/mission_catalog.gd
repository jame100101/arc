extends RefCounted
## Stable campaign identities. Map interaction IDs refer to successful existing
## interactions, not button presses, positions or UI labels.
const MISSION_ID := "pine_recovery"
const MAP_ID := "pine_forest"
const RECOVERY_EVENTS := ["supply_a", "supply_b", "battery"]
const RELAY_EVENT := "console"
const REWARD_ITEM := "pine_recovery_token"

static func get_mission(id: String) -> Dictionary:
	if id != MISSION_ID:
		return {}
	return {
		"id": MISSION_ID,
		"map_id": MAP_ID,
		"required_interactions": RECOVERY_EVENTS.duplicate(),
		"relay_interaction": RELAY_EVENT,
		"rewards": {REWARD_ITEM: 1},
		"unlocks": [],
	}
