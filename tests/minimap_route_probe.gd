extends RefCounted
## Read-only acceptance used by the actual campaign routes, not gameplay code.
const AREA := Rect2(1054, 76, 130, 130)
const MAP_SIZE := Vector2i(384, 384)
const RADIUS := 59.0
const FLOOD := Rect2(-21, -17, 42, 34)
const RIDGE := Rect2(-18, -17, 36, 34)

static func actor_map(mission: Node3D, player: Node3D, expected_bounds: Rect2, expected: Dictionary, chosen: String) -> Dictionary:
	var hud := mission.get_node_or_null("HUD")
	if hud == null: return {"ok": false, "reason": "missing HUD"}
	var instrument: Variant = hud.get("_instruments")
	if instrument == null: return {"ok": false, "reason": "missing instruments"}
	var viewport: SubViewport = instrument._map_viewport
	var camera: Camera3D = instrument._map_camera
	if not instrument.map_ready or not is_instance_valid(viewport) or not is_instance_valid(camera):
		return {"ok": false, "reason": "no live map viewport"}
	var player_xz := Vector2(player.global_position.x, player.global_position.z)
	var camera_xz := Vector2(camera.global_position.x, camera.global_position.z)
	var entries: Array = instrument.live_markers(mission.get_ui_state())
	var seen := {}
	var ok: bool = instrument.map_rect() == AREA and instrument.world_bounds == expected_bounds and absf(instrument.ground_height) <= 0.01
	ok = ok and viewport.size == MAP_SIZE and viewport.world_3d == mission.get_world_3d()
	ok = ok and camera.current and camera != mission.get_viewport().get_camera_3d() and camera.projection == Camera3D.PROJECTION_ORTHOGONAL
	ok = ok and camera_xz.distance_to(player_xz) <= 0.01 and instrument.world_to_map(player.global_position).distance_to(AREA.get_center()) <= 0.1
	ok = ok and instrument.world_to_map(player.global_position + Vector3.FORWARD * 4.0).y < AREA.get_center().y
	ok = ok and instrument.world_to_map(player.global_position + Vector3.RIGHT * 4.0).x > AREA.get_center().x
	for row: Dictionary in entries:
		var id := str(row.get("id", ""))
		var world: Vector3 = row.get("world", Vector3.INF)
		var pixel: Vector2 = row.get("position", Vector2.INF)
		if seen.has(id) or not expected.has(id) or not world.is_finite() or not pixel.is_finite():
			ok = false
			continue
		var xz := Vector2(world.x, world.z)
		var projected := AREA.position + camera.unproject_position(world) / Vector2(viewport.size) * AREA.size
		ok = ok and xz.distance_to(expected.get(id)) <= 0.04 and pixel.distance_to(projected) <= 0.2
		ok = ok and pixel.distance_to(AREA.get_center()) <= RADIUS + 0.05 and bool(row.get("active", false)) == (id == chosen)
		ok = ok and row.get("kind") == ("exit" if id == "extraction" else "console")
		seen[id] = {"world_xz": str(xz), "pixel": str(pixel), "active": bool(row.get("active", false))}
	ok = ok and seen.size() == expected.size()
	return {"ok": ok, "actual": seen, "expected_ids": expected.keys(), "expected_active": chosen,
		"bounds": str(instrument.world_bounds), "camera_xz": str(camera_xz), "player_xz": str(player_xz)}

static func rendered_map(mission: Node3D, live: bool, screenshot: Image) -> Dictionary:
	var hud := mission.get_node("HUD")
	var instrument: Variant = hud.get("_instruments")
	if instrument == null or not instrument.map_ready: return {"ok": false, "reason": "no ready minimap for render"}
	var visible: bool = instrument._map_image.is_visible_in_tree()
	var viewport: SubViewport = instrument._map_viewport
	if not live:
		return {"ok": not visible and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED and instrument.live_markers(mission.get_ui_state()).is_empty(),
			"visible": visible, "update_mode": viewport.render_target_update_mode}
	var raw := viewport.get_texture().get_image()
	if raw == null or raw.is_empty() or raw.get_size() != MAP_SIZE:
		return {"ok": false, "reason": "missing actual 384×384 map texture", "visible": visible}
	var sample := raw.duplicate() as Image
	sample.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	var min_luma := 1.0
	var max_luma := 0.0
	var opaque := 0
	var samples := 0
	for y in sample.get_height():
		for x in sample.get_width():
			if Vector2(x, y).distance_squared_to(Vector2(15.5, 15.5)) > 13.0 * 13.0: continue
			var color := sample.get_pixel(x, y)
			samples += 1
			if color.a >= 0.9: opaque += 1
			min_luma = minf(min_luma, color.get_luminance())
			max_luma = maxf(max_luma, color.get_luminance())
	var image_position: Vector2 = instrument._map_image.position
	var image_size: Vector2 = instrument._map_image.size
	var screen_rect := Rect2(image_position, image_size)
	var expected := Rect2(hud._draw_origin + AREA.position * hud._draw_scale, AREA.size * hud._draw_scale)
	var ok := visible and viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS and max_luma - min_luma > 0.025
	ok = ok and Rect2(Vector2.ZERO, Vector2(screenshot.get_size())).encloses(screen_rect) and screen_rect.is_equal_approx(expected)
	ok = ok and opaque > int(samples * 0.85)
	var crop := screenshot.get_region(Rect2i(screen_rect))
	var image_min := 1.0
	var image_max := 0.0
	if crop.get_width() >= 20 and crop.get_height() >= 20:
		crop.resize(32, 32, Image.INTERPOLATE_LANCZOS)
		for y in range(5, 27):
			for x in range(5, 27):
				if Vector2(x, y).distance_squared_to(Vector2(15.5, 15.5)) > 10.0 * 10.0: continue
				var luma := crop.get_pixel(x, y).get_luminance()
				image_min = minf(image_min, luma)
				image_max = maxf(image_max, luma)
	ok = ok and image_max - image_min > 0.025
	return {"ok": ok, "visible": visible, "screen_rect": str(screen_rect), "raw_luma_span": max_luma - min_luma,
		"frame_map_luma_span": image_max-image_min, "valid_sample_count": opaque, "sample_count": samples}
