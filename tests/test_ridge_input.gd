extends "res://tests/test_normal_sortie.gd"
## Synthetic normal menu/movement/equip/fire inputs, using read-only world observations.
const RIDGE := "res://scenes/maps/ridge_outpost.tscn"
const ID := "ridge_relay_defense"
const REWARD := "ridge_relay_record"
const EVENT := "ridge_defended"
const PRIOR := ["pine_recovery", "pine_relay", "pine_survey", "depot_dispatch", "floodway_transit"]
const PRIOR_REWARDS := ["pine_recovery_token", "relay_record", "survey_report", "depot_manifest", "floodway_report"]
const VIEW := Vector2i(1280, 800)
const RELAY := Vector3(0, 0, 1.0)
const EXIT := Vector3(0, 0, -13)
var visual_dir := ""

const MinimapRouteProbe = preload("res://tests/minimap_route_probe.gd")

func _accept_minimap(bounds: Rect2, expected: Dictionary, chosen: String, label: String) -> bool:
	var result := MinimapRouteProbe.actor_map(mission, player, bounds, expected, chosen)
	return check(result.ok, "live minimap " + label, result)


func _minimap_roundtrip() -> bool:
	var hud := mission.get_node("HUD")
	var instrument: Variant = hud.get("_instruments")
	var gameplay_camera := root.get_camera_3d()
	await tap_key(KEY_M)
	await frames(4)
	if not check(not instrument._map_image.is_visible_in_tree()
		and instrument._map_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"actual M toggle hides map and disables its extra render"): return false
	await tap_key(KEY_M)
	await frames(4)
	return check(instrument._map_image.is_visible_in_tree()
		and instrument._map_viewport.render_target_update_mode == SubViewport.UPDATE_ALWAYS
		and root.get_camera_3d() == gameplay_camera
		and hud.find_children("LiveSceneMinimap", "SubViewport", true, false).size() == 1,
		"actual M restore uses one viewport and preserves gameplay camera")

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--visual-dir="): visual_dir = arg.trim_prefix("--visual-dir=")
	super._initialize()

func _earlier(profile: Dictionary) -> bool:
	for key in PRIOR:
		if not key in profile.get("completed_missions", []): return false
	for key in PRIOR_REWARDS:
		if int(profile.get("stash", {}).get(key, 0)) != 1: return false
	return true

func _deploy(receipt_count: int = 5) -> bool:
	var p := snapshot()
	if not check(_earlier(p) and ID in p.get("unlocked_missions", []) and p.get("active", {}).is_empty()
		and p.get("receipts", {}).size() == receipt_count and int(p.get("stash", {}).get(REWARD, 0)) == 0,
		"actual five predecessor clears unlock M6 without paying its reward"): return false
	var menu := current_scene
	if not check(await click(get_button_named("Map_campaign")) and menu.entries[menu.selected].get("mission_id", "") == "pine_relay",
		"real campaign carousel starts with relay"): return false
	for target in ["pine_survey", "depot_dispatch", "floodway_transit", ID]:
		if not check(await click(get_button_named("MissionNext")) and menu.entries[menu.selected].get("mission_id", "") == target,
			"real Next selects " + target): return false
	if not check(await click(menu.start_button) and await wait_scene(RIDGE), "real Start enters ridge outpost"): return false
	mission = current_scene
	player = mission.get_node("Player")
	await ticks(12)
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_relay": Vector2.ZERO},
		"ridge_relay", "main spawn displays relay only, never optional markers"): return false
	if mode == "ridge" and not await _minimap_roundtrip(): return false
	return check(player.input_enabled and player.is_on_floor() and not paused
		and absf(player.global_position.z - 12.0) < 0.55 and snapshot().get("active", {}).get("mission_id") == ID,
		"M6 owns actual grounded scene and active profile")

func _pending(events: Array, receipts: int, label: String) -> bool:
	var p := snapshot()
	var active: Dictionary = p.get("active", {})
	return check(active.get("mission_id") == ID and active.get("interactions", []) == events
		and not active.get("extraction_confirmed", false) and not mission.get("completed")
		and p.get("receipts", {}).size() == receipts and int(p.get("stash", {}).get(REWARD, 0)) == 0,
		label, {"active": active, "extraction": mission.get("extraction"), "defense": _state()})

func _state() -> Dictionary:
	var state: Dictionary = mission.get_ui_state()
	return {"wave": state.get("defense_wave", -1), "remaining": state.get("defense_remaining", -1),
		"seconds": state.get("defense_seconds", -1), "player": str(player.global_position),
		"hp": mission.get_player_stats().get("health", -1)}

func _grounded(point: Vector3, label: String) -> bool:
	if not await move_to(point, label, 0.24): return false
	return check(player.is_on_floor(), "grounded at " + label, {"point": str(player.global_position)})

func _arm() -> bool:
	if not await _grounded(Vector3(-2.55, 0, 11.15), "south rifle pickup"): return false
	var firearm: Node3D = mission.firearm
	if not check(mission.get_ui_state().get("interaction_id") == "rifle",
		"ordinary pickup prompt", {"actual": mission.get_ui_state().get("interaction_id")}): return false
	await tap_key(KEY_E)
	if not check(firearm.owns_rifle(), "ordinary E acquired rifle"): return false
	await tap_key(KEY_5)
	return check(bool(firearm.get_state().equipped), "ordinary 5 equipped rifle")

func _fire_at(guard: Node3D) -> bool:
	var firearm: Node3D = mission.firearm
	var rig: CameraRig = player.get_node("CameraRig")
	var camera := rig.get_camera()
	var old_hits: int = int(firearm.get_state().hits)
	_mouse_edge(MOUSE_BUTTON_RIGHT, true)
	for shot in 8:
		for i in 15:
			var aim := (guard.global_position + Vector3.UP * 0.88 - camera.global_position).normalized()
			var target_yaw := atan2(-aim.x, -aim.z)
			# Engine camera seam only; raw LMB triggers the production camera+muzzle ray.
			rig.add_look(clampf(wrapf(target_yaw - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await ticks()
		_mouse_edge(MOUSE_BUTTON_LEFT, true)
		await ticks(5)
		_mouse_edge(MOUSE_BUTTON_LEFT, false)
		await ticks(11)
		if guard.current_state() == guard.Brain.State.DEAD or paused: break
	_mouse_edge(MOUSE_BUTTON_RIGHT, false)
	if paused: return check(false, "relay actor stopped fire via actual outcome", _state())
	return check(guard.current_state() == guard.Brain.State.DEAD and guard.accepted_hits >= 2
		and int(firearm.get_state().hits) > old_hits and firearm.last_hit.get("collider") == guard,
		"ordinary LMB makes real rifle hits and defeats one generated scout",
		{"hits_before": old_hits, "hits_after": firearm.get_state().hits, "scout_hits": guard.accepted_hits,
		 "scout_pos": str(guard.global_position), "player": _state()})

func _wave(index: int, count: int) -> bool:
	for i in 380:
		if paused or int(_state().wave) >= index: break
		await ticks()
	var actors: Array = mission.get("_actors").duplicate()
	if not check(not paused and int(_state().wave) == index and int(_state().remaining) == count
		and actors.size() == count, "actual wave %d spawned %d live scouts" % [index, count], _state()): return false
	if index == 1 and not _accept_minimap(MinimapRouteProbe.RIDGE, {"ridge_relay": Vector2.ZERO},
		"ridge_relay", "live main wave keeps relay active as map follows actor"): return false
	if index == 1 and not visual_dir.is_empty():
		var focus: Node3D = actors[0]
		var rig: CameraRig = player.get_node("CameraRig")
		var camera := rig.get_camera()
		for i in 30:
			var aim := (focus.global_position + Vector3.UP - camera.global_position).normalized()
			rig.add_look(clampf(wrapf(atan2(-aim.x, -aim.z) - rig.yaw, -PI, PI), -0.28, 0.28),
				clampf(asin(aim.y) - rig.pitch, -0.22, 0.22))
			await ticks()
		var point := focus.global_position + Vector3.UP
		if not check(not camera.is_position_behind(point)
			and root.get_visible_rect().has_point(camera.unproject_position(point)),
			"the first real wave actor is inside the rendered camera frame"): return false
		if not await _capture("01-ridge-defense.png"): return false
	for actor in actors:
		if not await _fire_at(actor): return false
	return check(int(_state().remaining) == 0, "actual deaths exhausted wave %d roster" % index, _state())

func _pause_leave_probe() -> bool:
	if not await _grounded(RELAY, "relay ring"): return false
	await ticks(60)
	var state := _state()
	if not check(int(state.wave) == 1 and float(state.seconds) > 0.5, "relay ticks only after actual presence", state): return false
	await tap_key(KEY_ESCAPE)
	if not check(paused, "physical Escape paused live M6"): return false
	var frozen := _state()
	await frames(90)
	if not check(_state() == frozen, "pause freezes actual relay and wave state", _state()): return false
	await tap_key(KEY_ESCAPE)
	if not check(not paused and player.input_enabled, "physical Escape resumes same relay"): return false
	if not await _grounded(Vector3(0, 0, 5.7), "south of relay ring"): return false
	if not check(float(_state().seconds) <= 0.001 and int(_state().wave) == 1,
		"leaving relay resets continuous timer but not the roster", _state()): return false
	if not _pending([], 5, "partial relay attempt has no reward or objective"): return false
	if not await pause_redeploy(): return false
	return check(int(_state().wave) == 0 and float(_state().seconds) <= 0.001
		and mission.get("_actors").is_empty(), "redeploy clears actual actors, waves and timer", _state()) \
		and _pending([], 6, "new sortie is empty and did not pay predecessor")

class BlockFailureReceiptOnce extends RefCounted:
	var inner: RefCounted
	var sortie_id := ""
	var attempts := 0
	var result := OK
	func write_profile(doc: Dictionary) -> Error:
		var pending: Dictionary = doc.get("receipts", {}).get(sortie_id, {})
		if attempts > 0 or pending.get("outcome") != "failed":
			return inner.write_profile(doc)
		var obstruction := ProjectSettings.globalize_path("user://arc_campaign_v1.json.tmp")
		if DirAccess.make_dir_absolute(obstruction) != OK: return ERR_CANT_CREATE
		attempts += 1
		result = inner.write_profile(doc)
		DirAccess.remove_absolute(obstruction)
		return result

var retry_failure_receipt: Dictionary = {}

func _enemy_failure() -> bool:
	var active_id := str(snapshot().get("active", {}).get("id", ""))
	if not await _grounded(RELAY, "relay ring facing live scouts"): return false
	var engaged: Array = mission.get("_actors").duplicate()
	var hp := int(_state().hp)
	var weakest := hp
	var fault: BlockFailureReceiptOnce
	var at_risk := snapshot()
	var save_hash := FileAccess.get_sha256("user://arc_campaign_v1.json")
	var backup_hash := FileAccess.get_sha256("user://arc_campaign_v1.json.bak")
	var service: RefCounted = campaign.get("_service")
	if mode == "failure-save-clear":
		fault = BlockFailureReceiptOnce.new()
		fault.inner = service.get("_store")
		fault.sortie_id = active_id
		service.set("_store", fault)
	push_key(KEY_SHIFT, true)
	for i in 4800:
		if paused: break
		# Actual non-attacking movement returns to the relay after scout knockback.
		var drift := (RELAY - player.global_position).rotated(Vector3.UP, -player.get_camera_yaw())
		push_key(KEY_A, drift.x < -0.24)
		push_key(KEY_D, drift.x > 0.24)
		push_key(KEY_W, drift.z < -0.24)
		push_key(KEY_S, drift.z > 0.24)
		await ticks()
		weakest = mini(weakest, int(_state().hp))
	for key: Key in MOVE: push_key(key, false)
	push_key(KEY_SHIFT, false)
	if fault != null:
		service.set("_store", fault.inner)
		var retry := get_button_named("CampaignRetrySave")
		if not check(paused and weakest == 0 and not player.input_enabled and fault.attempts == 1
			and fault.result == ERR_CANT_CREATE and campaign.last_error == ERR_CANT_CREATE
			and campaign.current_outcome() == "failed" and retry != null
			and get_button_named("CampaignReturn") == null and snapshot() == at_risk
			and FileAccess.get_sha256("user://arc_campaign_v1.json") == save_hash
			and FileAccess.get_sha256("user://arc_campaign_v1.json.bak") == backup_hash,
			"natural defeat plus a blocked failure receipt keeps the last durable files and exposes Retry Save",
			{"hp":weakest,"attempts":fault.attempts,"error":fault.result}): return false
		if not check(await click(retry),"ordinary Retry Save clicked only after the known obstruction is gone"): return false
		await frames(6)
		if not check(paused and not player.input_enabled and get_button_named("CampaignRetrySave") == null
			and get_button_named("CampaignReturn") != null and int(snapshot().get("generation")) == int(at_risk.generation) + 1,
			"failure retry writes one generation and returns to the terminal debrief, not the live world"): return false
	var before: Dictionary = snapshot()
	var prior: Dictionary = before.get("receipts", {}).get(active_id, {})
	var landed := 0
	for actor in engaged:
		if is_instance_valid(actor): landed += int(actor.landed_pulses)
	if not check(paused and weakest < hp and prior.get("outcome") == "failed"
		and prior.get("mission_id") == ID and prior.get("rewards", {}).is_empty()
		and before.get("active", {}).is_empty() and _earlier(before)
		and not ID in before.get("completed_missions", [])
		and int(before.get("stash", {}).get(REWARD, 0)) == 0,
		"live scouts defeated player, producing durable failed receipt without payout",
		{"hp": hp, "lowest": weakest, "landed_pulses": landed, "receipt": prior, "last_state": _state()}):
		return false
	if mode == "failure-save-clear":
		retry_failure_receipt = prior.duplicate(true)
	if not await _capture("03-ridge-failure.png") or not await return_after_settlement() or not await _deploy(6): return false
	return check(int(_state().hp) == hp and int(_state().wave) == 0 and float(_state().seconds) <= 0.001
		and str(snapshot().get("active", {}).get("id", "")) != active_id and mission.get("_actors").is_empty(),
		"actual return and fresh M6 deployment reset life, actors, waves and timer", _state()) \
		and _pending([], 6, "retry earns nothing and keeps previous failed receipt")

var dwell_edges: Array[Dictionary] = []
var last_dwell := 0.0
func _observe_dwell(state: Dictionary) -> void:
	var p := float(state.get("extraction", 0))
	var edge := ""
	if p > 0.0 and last_dwell == 0.0: edge = "start"
	elif p == 0.0 and last_dwell > 0.0: edge = "reset"
	elif p >= 1.0 and last_dwell < 1.0: edge = "complete"
	if not edge.is_empty():
		var offset := player.global_position - EXIT
		dwell_edges.append({"edge":edge, "physics":Engine.get_physics_frames(), "progress":p,
			"from":last_dwell, "on_floor":player.is_on_floor(), "enabled":player.input_enabled,
			"inside":absf(offset.x) <= 1.75 and absf(offset.z) <= 1.75 and absf(offset.y) < .55,
			"position":str(player.global_position)})
	last_dwell = p

func _dwell_restart() -> bool:
	if not await _grounded(Vector3(0,0,-9.9), "outside the north exit"): return false
	if not check(float(mission.get("extraction")) == 0.0, "outside the boundary has zero accrual"): return false
	mission.state_changed.connect(_observe_dwell)
	if not await _grounded(EXIT, "first actual exit entry"): return false
	if not check(dwell_edges.size() == 1 and dwell_edges[0].edge == "start"
		and dwell_edges[0].inside and dwell_edges[0].on_floor and dwell_edges[0].enabled
		and is_equal_approx(float(dwell_edges[0].progress), 1.0 / 180.0),
		"observed first positive tick on grounded entry", {"edges":dwell_edges.duplicate(true)}): return false
	if not await _grounded(Vector3(0,0,-9.9), "walked back across the boundary"): return false
	if not check(dwell_edges.size() == 2 and dwell_edges[1].edge == "reset"
		and not dwell_edges[1].inside and dwell_edges[1].on_floor and float(dwell_edges[1].progress) == 0.0
		and float(dwell_edges[1].from) > 0.08 and float(dwell_edges[1].from) < 0.95,
		"one physical exit resets a partial countdown, without waiting", {"edges":dwell_edges.duplicate(true)}): return false
	if not _pending([EVENT], 5, "interrupted countdown never pays"): return false
	if not await _grounded(EXIT, "second actual exit entry"): return false
	if not check(dwell_edges.size() == 3 and dwell_edges[2].edge == "start"
		and dwell_edges[2].inside and dwell_edges[2].on_floor
		and is_equal_approx(float(dwell_edges[2].progress), 1.0 / 180.0),
		"second entry starts from zero, not previously earned time", {"edges":dwell_edges.duplicate(true)}): return false
	for i in 207:
		if paused: break
		await ticks()
	var duration := int(dwell_edges[3].physics - dwell_edges[2].physics + 1) if dwell_edges.size() == 4 else -1
	return check(paused and bool(mission.get("completed")) and dwell_edges.size() == 4
		and dwell_edges[3].edge == "complete" and dwell_edges[3].inside and dwell_edges[3].on_floor
		and duration in [180,181],
		"full reaccrual takes 180 or 181 qualifying 60 Hz ticks", {"ticks":duration,"edges":dwell_edges.duplicate(true)})

var pause_dwell_samples: Array[float] = []

func _observe_pause_dwell(state: Dictionary) -> void:
	var progress := float(state.get("extraction", 0.0))
	if pause_dwell_samples.is_empty() or progress != pause_dwell_samples[-1]:
		pause_dwell_samples.append(progress)

func _dwell_pause() -> bool:
	for point in [Vector3(0,0,-9.9), EXIT]:
		if not await _grounded(point, "pause test north exit"): return false
	var hud := mission.get_node("HUD")
	for i in 90:
		if float(mission.get("extraction")) >= 0.35: break
		await ticks()
	await tap_key(KEY_ESCAPE)
	var frozen := float(mission.get("extraction"))
	var profile_before := snapshot().duplicate(true)
	if not check(paused and hud.get("_menu") == "pause" and frozen >= 0.20 and frozen <= 0.70,
		"ordinary Escape pauses an active extraction countdown", {"fraction":frozen,"paused":paused,"menu":hud.get("_menu")}): return false
	var at_pause := Engine.get_physics_frames()
	await ticks(200)
	var elapsed := Engine.get_physics_frames() - at_pause
	if not check(paused and elapsed >= 200 and float(mission.get("extraction")) == frozen
		and snapshot() == profile_before and not mission.get("completed"),
		"paused engine ticks do not advance, reset or pay the extraction",
		{"ticks":elapsed,"before":frozen,"after":mission.get("extraction")}): return false
	var resume: Button
	for node in hud.find_children("*", "Button", true, false):
		if node.is_visible_in_tree() and node.text.contains("RESUME"):
			resume = node
			break
	pause_dwell_samples = [frozen]
	mission.state_changed.connect(_observe_pause_dwell)
	if not check(await click(resume) and not paused and player.input_enabled
		and snapshot() == profile_before, "visible Resume restores control to the same unpaid sortie"): return false
	for i in 190:
		if paused: break
		await ticks()
	mission.state_changed.disconnect(_observe_pause_dwell)
	var cadence := true
	for i in range(1, pause_dwell_samples.size()):
		var expected := minf(1.0, pause_dwell_samples[i - 1] + 1.0 / 180.0)
		if not is_equal_approx(pause_dwell_samples[i], expected): cadence = false
	var remaining := ceili((1.0 - frozen) * 180.0)
	var actual := pause_dwell_samples.size() - 1
	return check(paused and bool(mission.get("completed")) and cadence
		and actual in [remaining - 1, remaining, remaining + 1] and pause_dwell_samples[-1] == 1.0,
		"only the remaining normal dwell increments earn settlement",
		{"start":frozen,"first_active":pause_dwell_samples[1] if actual > 0 else -1.0,
		 "expected_steps":remaining,"actual_steps":actual})


func _defend() -> bool:
	if not await _arm() or not await _grounded(RELAY, "relay ring"): return false
	if not await _wave(1, 2) or not await _wave(2, 3): return false
	for i in 1250:
		if bool(mission.get("defended")) or paused: break
		await ticks()
	if not check(not paused and bool(mission.get("defended")) and float(_state().seconds) >= 17.99,
		"five game rifle defeats plus grounded relay interval actually finish defense", _state()): return false
	var expected_prior := 6 if mode == "failure-save-clear" else 5
	if not _pending([EVENT], expected_prior, "defense commit grants objective but no reward before exit"): return false
	if not _accept_minimap(MinimapRouteProbe.RIDGE, {"extraction": Vector2(0, -13)},
		"extraction", "completed defense exposes north exit only"): return false
	if mode == "dwell-pause": return await _dwell_pause()
	if mode == "dwell": return await _dwell_restart()
	for point in [Vector3(0,0,-7), EXIT]:
		if not await _grounded(point, "north exit approach"): return false
	await ticks(48)
	var fraction := float(mission.get("extraction"))
	if not check(not paused and fraction > 0.08 and fraction < 0.95,
		"real extraction starts a dwell and not instantaneous settlement", {"dwell": fraction}): return false
	if mode == "grounded" and not await interrupt_exit_dwell_with_jump(1.75, 0.55): return false
	for i in 207:
		if paused: break
		await ticks()
	return check(paused and bool(mission.get("completed")), "success came from standing at actual exit")

func _settlement() -> bool:
	var p := snapshot()
	var receipts: Dictionary = p.get("receipts", {})
	var count := 0
	for row: Dictionary in receipts.values():
		if row.get("mission_id") == ID and row.get("outcome") == "extracted" \
			and row.get("rewards", {}).size() == 1 and int(row.get("rewards", {}).get(REWARD, 0)) == 1:
			count += 1
	var after_failure := mode in ["failure-save-clear", "failure-save-read"]
	var expected := 7 if after_failure else 6
	if after_failure:
		var failure: Dictionary = receipts.get("sortie-6", {})
		if not check(failure.get("mission_id") == ID and failure.get("outcome") == "failed" and failure.get("rewards", {}).is_empty()
			and (retry_failure_receipt.is_empty() or failure == retry_failure_receipt)
			and receipts.get("sortie-7", {}).get("outcome") == "extracted",
			"retained prior failed receipt is unpaid, and only the later distinct sortie extracted"): return false
	return check(_earlier(p) and p.get("active", {}).is_empty() and receipts.size() == expected and count == 1
		and ID in p.get("completed_missions", []) and int(p.get("stash", {}).get(REWARD, 0)) == 1,
		"one real M6 clear preserves prior receipts and stores exactly one reward",
		{"count": count, "stash": p.get("stash"), "receipts": receipts.size()})

func _capture(file: String) -> bool:
	if visual_dir.is_empty(): return true
	await frames(4)
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	var shot := root.get_texture().get_image()
	if not check(shot != null and not shot.is_empty() and shot.get_size() == VIEW,
		"native 1280×800 frame captured: " + file): return false
	if file in ["01-ridge-defense.png", "02-ridge-settlement.png", "01-signal-cache.png", "02-signal-settlement.png"]:
		var map_result := MinimapRouteProbe.rendered_map(mission, file.begins_with("01-"), shot)
		if not check(map_result.ok, "Ridge minimap render gate: " + file, map_result): return false
	var path := visual_dir.path_join(file)
	var sample := shot.duplicate() as Image
	sample.resize(16, 10, Image.INTERPOLATE_LANCZOS)
	var low := 1.0
	var high := 0.0
	for x in sample.get_width():
		for y in sample.get_height():
			var value := sample.get_pixel(x, y).get_luminance()
			low = minf(low, value)
			high = maxf(high, value)
	var saved := shot.save_png(path)
	var reread := Image.new()
	return check(high - low >= 0.04 and saved == OK and reread.load(path) == OK and reread.get_size() == VIEW,
		"verified rendered frame bytes: " + file, {"save_error": saved, "luminance": high-low})

func finish() -> void:
	for key: Key in keys.keys(): push_key(key, false)
	if not output.is_empty():
		var file := FileAccess.open(output, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify({"mode": mode, "steps": evidence, "failures": failures,
				"method": "real menu, movement, pickup, equip, firearm ray and extraction; synthetic inputs with camera seam; no forced success or enemy damage calls"}, "  "))
			file.close()
	print("RIDGE_INPUT_RESULT|%d steps|%d failures" % [evidence.size(), failures.size()])
	quit(0 if failures.is_empty() else 1)

func run() -> void:
	root.size = Vector2i(1280,720) if visual_dir.is_empty() else VIEW
	if not visual_dir.is_empty():
		if not check(DisplayServer.get_name() != "headless"
			and DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(visual_dir)) == OK,
			"visual evidence has active renderer and output directory"): finish(); return
		RenderingServer.render_loop_enabled = false
	change_scene_to_file(MENU)
	if not check(await wait_scene(MENU), "normal front menu loaded"): finish(); return
	campaign = root.get_node_or_null("ArcCampaign")
	if not check(is_instance_valid(campaign), "campaign singleton available"): finish(); return
	match mode:
		"locked":
			check(not ID in snapshot().get("unlocked_missions", [])
				and not current_scene.entries.any(func(entry): return entry.get("mission_id", "") == ID),
				"without M5 settlement M6 is not selectable")
		"ridge", "dwell", "dwell-pause", "grounded":
			if await _deploy() and await _defend() and _settlement():
				if not await _capture("02-ridge-settlement.png"): finish(); return
				await return_after_settlement()
		"interrupt":
			if await _deploy(): await _pause_leave_probe()
		"failure":
			if await _deploy(): await _enemy_failure()
		"failure-save-clear":
			if await _deploy() and await _enemy_failure() and await _defend() and _settlement():
				await return_after_settlement()
		"read", "failure-save-read":
			_settlement()
		_:
			check(false, "unknown ridge mode " + mode)
	finish()
