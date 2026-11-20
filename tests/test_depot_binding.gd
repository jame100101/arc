extends SceneTree
## Probe only launch identity plumbing; the route script uses actual scenes.
const CampaignCatalog = preload("res://scripts/campaign/mission_catalog.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var session := root.get_node("ArcCampaign")
	var pine := Node.new()
	var depot := Node.new()
	var range_world := Node.new()
	pine.scene_file_path = CampaignCatalog.FOREST_SCENE
	depot.scene_file_path = CampaignCatalog.DEPOT_SCENE
	range_world.scene_file_path = "res://scenes/field_run.tscn"
	var yard := CampaignCatalog.DEPOT_MISSION_ID
	var survey := CampaignCatalog.SURVEY_MISSION_ID
	_check(session.pending_mission(depot) == "" and session.bind_world(depot) == OK and not session.owns(depot), "direct scene does not bind")
	session.arm_launch(pine.scene_file_path, yard)
	_check(session.pending_mission(pine).is_empty() and session.pending_mission(depot).is_empty(), "mismatched path and ID clear token")
	session.arm_launch(depot.scene_file_path, yard)
	_check(session.pending_mission(depot) == yard and session.pending_mission(pine).is_empty() and session.pending_mission(range_world).is_empty(), "exact depot token")
	session.disarm_launch()
	_check(session.pending_mission(depot).is_empty(), "cancel clears token")
	session.arm_launch(pine.scene_file_path, survey)
	_check(session.pending_forest_mission(pine) == survey and session.pending_mission(depot).is_empty(), "exact Pine mission token stays distinct")
	session.arm_launch(range_world.scene_file_path, "")
	_check(session.pending_mission(pine).is_empty() and session.pending_mission(range_world).is_empty(), "training replaces old launch with no campaign")
	session.arm_launch(depot.scene_file_path, "nonexistent")
	_check(session.pending_mission(depot).is_empty(), "unknown mission cannot arm")
	_check(session.snapshot().is_empty() and session.receipt.is_empty(), "no profile writes during preflight")
	for world in [pine, depot, range_world]: world.free()
	print("ARC_DEPOT_BINDING %d checks %d FAIL" % [checks,failures])
	quit(0 if failures == 0 else 1)

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)
