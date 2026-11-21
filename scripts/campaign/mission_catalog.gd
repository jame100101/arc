extends RefCounted
## Stable campaign identities. Map interaction IDs refer to successful existing
## interactions, not button presses, positions or UI labels.
const MISSION_ID := "pine_recovery"
const RELAY_MISSION_ID := "pine_relay"
const RELAY_CACHE := "relay_cache"
const RELAY_REWARD := "relay_record"
const SURVEY_MISSION_ID := "pine_survey"
const SURVEY_EVENTS := ["survey_north", "survey_south"]
const SURVEY_REWARD := "survey_report"
const DEPOT_MISSION_ID := "depot_dispatch"
const DEPOT_POWER := "depot_power"
const DEPOT_SENT := "depot_transmitted"
const DEPOT_REWARD := "depot_manifest"
const FLOOD_MISSION_ID := "floodway_transit"
const FLOOD_CROSSED := "floodway_crossed"
const FLOOD_REWARD := "floodway_report"
const FLOOD_SCENE := "res://scenes/maps/floodway.tscn"
const RIDGE_MISSION_ID := "ridge_relay_defense"
const RIDGE_DEFENDED := "ridge_defended"
const RIDGE_REWARD := "ridge_relay_record"
const RIDGE_SCENE := "res://scenes/maps/ridge_outpost.tscn"
const RIDGE_SIDE_ID := "ridge_signal_cache"
const RIDGE_JAMMER_DISABLED := "ridge_jammer_disabled"
const RIDGE_SIGNAL_SAMPLED := "ridge_signal_sampled"
const RIDGE_SIDE_REWARD := "ridge_signal_archive"
const RIDGE_PULSE_RECOVERED := "ridge_pulse_recovered"
const RIDGE_DURABLE_PULSE := "pulse_projector"
const RIDGE_LOADOUT_BASIC := "basic"
const FOREST_SCENE := "res://scenes/maps/pine_forest.tscn"
const DEPOT_SCENE := "res://scenes/maps/depot_yard.tscn"
const MAP_ID := "pine_forest"
const RECOVERY_EVENTS := ["supply_a", "supply_b", "battery"]
const RELAY_EVENT := "console"
const REWARD_ITEM := "pine_recovery_token"
const MAIN_MISSION_IDS := [MISSION_ID, RELAY_MISSION_ID, SURVEY_MISSION_ID, DEPOT_MISSION_ID, FLOOD_MISSION_ID, RIDGE_MISSION_ID]

static func scene_for(id: String) -> String:
	if id in [RIDGE_MISSION_ID, RIDGE_SIDE_ID]: return RIDGE_SCENE
	if id == FLOOD_MISSION_ID: return FLOOD_SCENE
	if id == DEPOT_MISSION_ID: return DEPOT_SCENE
	if id in [MISSION_ID, RELAY_MISSION_ID, SURVEY_MISSION_ID]: return FOREST_SCENE
	return ""

static func get_mission(id: String) -> Dictionary:
	if id == RIDGE_SIDE_ID:
		return {
			"id": RIDGE_SIDE_ID,
			"map_id": "ridge_outpost",
			"required_interactions": [],
			"relay_interaction": RIDGE_JAMMER_DISABLED,
			"post_relay_interactions": [RIDGE_SIGNAL_SAMPLED],
			"rewards": {RIDGE_SIDE_REWARD: 1},
			"unlocks": [],
		}
	if id == RIDGE_MISSION_ID:
		return {
			"id": RIDGE_MISSION_ID,
			"map_id": "ridge_outpost",
			"required_interactions": [RIDGE_DEFENDED],
			"relay_interaction": "",
			"post_relay_interactions": [],
			"rewards": {RIDGE_REWARD: 1},
			"unlocks": [RIDGE_SIDE_ID],
		}
	if id == FLOOD_MISSION_ID:
		return {
			"id": FLOOD_MISSION_ID,
			"map_id": "floodway",
			"required_interactions": [FLOOD_CROSSED],
			"relay_interaction": "",
			"post_relay_interactions": [],
			"rewards": {FLOOD_REWARD: 1},
			"unlocks": [RIDGE_MISSION_ID],
		}
	if id == DEPOT_MISSION_ID:
		return {
			"id": DEPOT_MISSION_ID,
			"map_id": "depot_yard",
			"required_interactions": [],
			"relay_interaction": DEPOT_POWER,
			"post_relay_interactions": [DEPOT_SENT],
			"rewards": {DEPOT_REWARD: 1},
			"unlocks": [FLOOD_MISSION_ID],
		}
	if id == SURVEY_MISSION_ID:
		return {
			"id": SURVEY_MISSION_ID,
			"map_id": MAP_ID,
			"required_interactions": SURVEY_EVENTS.duplicate(),
			"relay_interaction": "",
			"post_relay_interactions": [],
			"rewards": {SURVEY_REWARD: 1},
			"unlocks": [DEPOT_MISSION_ID],
		}
	if id == RELAY_MISSION_ID:
		return {
			"id": RELAY_MISSION_ID,
			"map_id": MAP_ID,
			"required_interactions": [],
			"relay_interaction": RELAY_EVENT,
			"post_relay_interactions": [RELAY_CACHE],
			"rewards": {RELAY_REWARD: 1},
			"unlocks": [SURVEY_MISSION_ID],
		}
	if id != MISSION_ID:
		return {}
	return {
		"id": MISSION_ID,
		"map_id": MAP_ID,
		"required_interactions": RECOVERY_EVENTS.duplicate(),
		"relay_interaction": RELAY_EVENT,
		"post_relay_interactions": [],
		"rewards": {REWARD_ITEM: 1},
		"unlocks": [RELAY_MISSION_ID],
	}
