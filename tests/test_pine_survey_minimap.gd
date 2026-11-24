extends "res://tests/test_pine_survey_input.gd"
## Actual M3 input route, with survey marker source/projection assertions only.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if not await deploy_survey(): finish(); return
	if not await drive_survey(): finish(); return
	_expect_map("", Vector2.ZERO, "completed M3 has no outstanding map objective")
	if survey_receipt("actual grounded extraction awards one survey report"):
		await return_after_settlement()
	finish()

func observe(anchor: Vector3, expected: Array, interruptions: bool) -> bool:
	if expected.size() == 1:
		_expect_map(SOUTH, Vector2(29.0, 25.0), "before optics: actionable near station instead of locked extraction")
	if not await super.observe(anchor, expected, interruptions): return false
	if expected.size() == 1:
		_expect_map(NORTH, Vector2(29.0, 22.0), "after south: north replaces the recorded station, extraction stays hidden")
	else:
		_expect_map("extraction", Vector2(EXIT.x, EXIT.z), "both actual observations unlock map extraction")
	return true

func _expect_map(id: String, xz: Vector2, label: String) -> void:
	var hud := mission.get_node("HUD")
	var instrument: Variant = hud.get("_instruments")
	var viewport: SubViewport = instrument._map_viewport
	var camera: Camera3D = instrument._map_camera
	var entries: Array = instrument.live_markers(mission.get_ui_state())
	var detail := []
	for row: Dictionary in entries:
		detail.append({"id": row.get("id"), "kind": row.get("kind"), "active": row.get("active"), "pixel": str(row.get("position"))})
	var valid: bool = instrument.map_ready and viewport.size == Vector2i(384, 384)
	if id.is_empty():
		valid = valid and entries.is_empty()
	elif entries.size() == 1:
		var mark: Dictionary = entries[0]
		var world: Vector3 = mark.world
		var expected_pixel: Vector2 = instrument.MAP_AREA.position + camera.unproject_position(world) / Vector2(viewport.size) * instrument.MAP_AREA.size
		var kind := "exit" if id == "extraction" else "console"
		valid = valid and mark.id == id and mark.kind == kind and bool(mark.get("active", false)) \
			and Vector2(world.x, world.z).distance_to(xz) <= 0.04 and mark.position.distance_to(expected_pixel) <= 0.2
	else:
		valid = false
	check(valid, label, {"markers": detail, "expected": id})
