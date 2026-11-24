extends "res://tests/test_pine_relay_input.gd"
## Actual M2 selection, relay/record/camp interactions and minimap data assertions.

func run() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	if not await deploy_relay() or not await drive_relay(): finish(); return
	_mark("", "", Vector2.ZERO, "settled M2 does not show an outstanding objective")
	if check_relay_receipt("normal M2 extraction pays the one record"):
		await return_after_settlement()
	finish()

func expect_pending(required: Array, label: String) -> bool:
	match required.size():
		0:
			_mark("console", "console", Vector2(22.7, 19.5), "only the relay is actionable before activation")
		1:
			_mark(CACHE, "supply", Vector2(18.2, 31.0), "only the relay record is actionable after activation")
		2:
			_mark("extraction", "exit", Vector2(CAMP.x, CAMP.z), "camp exit is shown only after obtaining the record")
	return super.expect_pending(required, label)

func _mark(id: String, kind: String, xz: Vector2, label: String) -> void:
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
		valid = valid and mark.id == id and mark.kind == kind and bool(mark.get("active", false)) \
			and Vector2(world.x, world.z).distance_to(xz) <= 0.04 and mark.position.distance_to(expected_pixel) <= 0.2
	else:
		valid = false
	check(valid, label, {"markers": detail, "expected": id})
